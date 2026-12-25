#!/usr/bin/env python3
"""datafix_J.py (agent J): two data-table trims on copies of objects, for test.sh's machine
(QEMU "pc", -cpu qemu64) and this .config (no CONFIG_CPU_SUP_*, so boot_cpu_data.x86_vendor is
always X86_VENDOR_UNKNOWN). Each fix checks its assumptions and is skipped (with a message) if any fails.

A) arch/x86/kernel/early-quirks.o: remove the { INTEL, ANY, VGA } -> intel_graphics_quirks entry from
   early_qrk[] (later entries move up, the freed last slot is zero = an extra terminator), and drop the
   relocations inside intel_graphics_quirks, which then has no caller (its only reference was that entry;
   checked: no other relocation names it). Its .init.rodata (intel_early_ids, 13 KB, and the *_early_ops)
   becomes unreferenced and is garbage-collected. The quirk only runs for an Intel VGA function on bus 0;
   QEMU's VGA is 1234:1111.
B) arch/x86/kernel/cpu/common.o: cpu_has_old_microcode() calls x86_match_cpu(cpu_latest_microcode); every
   entry of that table is X86_VENDOR_INTEL, so with vendor UNKNOWN it never matches. The one relocation to
   .data.cpu_latest_microcode is redirected to the all-zero terminator entry of cpu_vuln_whitelist[] in the
   same object (x86_match_cpu stops at once, returns NULL: the same result), so the 3.9 KB table is GC'd.

apply(path_in, path_out) -> True if the file was rewritten.
"""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from icf_J import Obj


def _sym(o, name):
    r = [i for i, s in enumerate(o.syms) if s[6] == name]
    return r[0] if len(r) == 1 else None


def _secsym(o, idx):
    r = [i for i, s in enumerate(o.syms) if s[1] & 0xf == 3 and s[3] == idx]
    return r[0] if r else None


def _write(o, dst, newsec):
    d = bytearray(o.d)
    sh = [list(s) for s in o.sh]
    for i, blob in newsec.items():
        while len(d) % 16:
            d.append(0)
        sh[i][4] = len(d)
        sh[i][5] = len(blob)
        d += blob
    while len(d) % 16:
        d.append(0)
    newsh = len(d)
    for s in sh:
        d += struct.pack('<IIQQQQIIQQ', *s)
    struct.pack_into('<Q', d, 0x28, newsh)
    os.makedirs(os.path.dirname(dst) or '.', exist_ok=True)
    open(dst, 'wb').write(d)


def _rela_of(o, sec):
    r = [i for i, s in enumerate(o.sh) if s[1] == 4 and s[7] == sec]
    return r[0] if len(r) == 1 else None


def _rels(o, ri):
    s = o.sh[ri]
    return [list(struct.unpack_from('<QQq', o.d, s[4] + k)) for k in range(0, s[5], 24)]


def _pack(rels):
    return b''.join(struct.pack('<QQq', *r) for r in rels)


def fix_early_quirks(o, log):
    q = _sym(o, b'early_qrk'); f = _sym(o, b'intel_graphics_quirks')
    if q is None or f is None:
        return None
    qs, fs = o.syms[q], o.syms[f]
    D, T = qs[3], fs[3]
    ES = 32
    if qs[5] % ES or o.names[T] != b'.init.text':
        return None
    rD, rT = _rela_of(o, D), _rela_of(o, T)
    tsec = _secsym(o, T)
    relD = _rels(o, rD)
    hits = [r for r in relD if qs[4] <= r[0] < qs[4] + qs[5] and
            (((r[1] >> 32) == tsec and r[2] == fs[4]) or (r[1] >> 32) == f)]
    # no other reference to intel_graphics_quirks anywhere in the object
    allrefs = [r for r in o.allrels if (r[1] == f) or (r[1] == tsec and r[3] == fs[4] and o.sh[r[4]][7] != T)]
    if len(hits) != 1 or len(allrefs) != 1:
        log.write('datafix_J: early-quirks: assumptions not met, skipped\n'); return None
    k = (hits[0][0] - qs[4]) // ES
    n = qs[5] // ES
    base = o.sh[D][4] + qs[4]
    arr = bytearray(o.d[base:base + qs[5]])
    if any(arr[(n - 1) * ES:]):
        return None
    new = arr[:k * ES] + arr[(k + 1) * ES:] + bytes(ES)
    sec = bytearray(o.d[o.sh[D][4]:o.sh[D][4] + o.sh[D][5]])
    sec[qs[4]:qs[4] + qs[5]] = new
    nrel = []
    for r in relD:
        e = (r[0] - qs[4]) // ES if qs[4] <= r[0] < qs[4] + qs[5] else None
        if e == k:
            continue
        if e is not None and e > k:
            r = [r[0] - ES, r[1], r[2]]
        nrel.append(r)
    relT = [r for r in _rels(o, rT) if not (fs[4] <= r[0] < fs[4] + fs[5])]
    log.write('datafix_J: early-quirks: removed early_qrk[%d] (intel_graphics_quirks), %d relocs in it\n'
              % (k, len(_rels(o, rT)) - len(relT)))
    return {D: bytes(sec), rD: _pack(nrel), rT: _pack(relT)}


def fix_microcode(o, log):
    m = _sym(o, b'cpu_latest_microcode'); w = _sym(o, b'cpu_vuln_whitelist')
    if m is None or w is None:
        return None
    ms, ws = o.syms[m], o.syms[w]
    msec = ms[3]
    ES = 24
    # all entries of cpu_latest_microcode must be X86_VENDOR_INTEL (0) with the VALID flag, last = zero
    b = o.d[o.sh[msec][4] + ms[4]:o.sh[msec][4] + ms[4] + ms[5]]
    n = ms[5] // ES
    ok = ms[5] % ES == 0 and not any(b[(n - 1) * ES:])
    for e in range(n - 1):
        vendor, = struct.unpack_from('<H', b, e * ES)
        flags, = struct.unpack_from('<H', b, e * ES + 10)
        ok = ok and vendor == 0 and flags & 1
    term = ws[4] + ws[5] - ES
    wb = o.d[o.sh[ws[3]][4] + term:o.sh[ws[3]][4] + term + ES]
    ok = ok and not any(wb)
    wr = _rela_of(o, ws[3])
    ok = ok and (wr is None or not any(term <= r[0] < term + ES for r in _rels(o, wr)))
    msym = _secsym(o, msec)
    refs = [r for r in o.allrels if r[1] in (m, msym)]
    ok = ok and len(refs) == 1 and refs[0][3] == 0 and refs[0][2] == 11   # R_X86_64_32S + 0
    if not ok:
        log.write('datafix_J: microcode: assumptions not met, skipped\n'); return None
    r = refs[0]
    ri = r[4]
    rels = _rels(o, ri)
    k = r[5] // 24
    rels[k] = [rels[k][0], (w << 32) | (rels[k][1] & 0xffffffff), term - ws[4]]
    log.write('datafix_J: microcode: cpu_latest_microcode -> cpu_vuln_whitelist terminator\n')
    return {ri: _pack(rels)}


NET_SYSCALLS = ('socket', 'socketpair', 'bind', 'listen', 'accept', 'accept4', 'connect', 'getsockname',
                'getpeername', 'sendto', 'recvfrom', 'setsockopt', 'getsockopt', 'shutdown', 'sendmsg',
                'recvmsg', 'sendmmsg', 'recvmmsg')


def fix_net_syscalls(o, log):
    """C) arch/x86/entry/syscall_64.o (only with LDJ_NONET=1): dispatch the BSD-socket syscalls to
    __x64_sys_ni_syscall (-ENOSYS). The test's init makes none of them reach dispatch: its only one,
    socket(), is killed by its seccomp filter in syscall entry before x64_sys_call runs."""
    if not os.environ.get('LDJ_NONET'):
        return None
    ni = _sym(o, b'__x64_sys_ni_syscall')
    if ni is None or o.syms[ni][3] != 0:      # only the dispatcher (syscall_64.o) references it undefined
        return None
    tg = {}
    for n in NET_SYSCALLS:
        i = _sym(o, b'__x64_sys_' + n.encode())
        if i is not None:
            tg[i] = n
    keep = os.environ.get('LDJ_SYSKEEP')
    if keep:
        # D) LDJ_SYSKEEP=name,...: dispatch every syscall NOT listed to __x64_sys_ni_syscall as well.
        # The list is the set of syscalls test.sh's init (and its two children) reaches x64_sys_call with
        # (traced with gdb on x64_sys_call), plus a few on its error/exit paths; see ld_Jf8.sh.
        keep = set(b'__x64_sys_' + k.strip().encode() for k in keep.split(',') if k.strip())
        for i, sy in enumerate(o.syms):
            nm = sy[6]
            if nm.startswith(b'__x64_sys_') and nm != b'__x64_sys_ni_syscall' and nm not in keep \
                    and sy[3] == 0:
                tg[i] = nm.decode()[10:]
        miss = [k for k in keep if _sym(o, k) is None]
        if miss:
            raise SystemExit('datafix_J: LDJ_SYSKEEP names not in syscall_64.o: %r' % miss)
    if ni is None or not tg:
        return None
    out = {}
    cnt = 0
    for ri in sorted(set(r[4] for r in o.allrels)):
        rels = _rels(o, ri)
        ch = False
        for r in rels:
            if (r[1] >> 32) in tg:
                r[1] = (ni << 32) | (r[1] & 0xffffffff)
                ch = True
                cnt += 1
        if ch:
            out[ri] = _pack(rels)
    log.write('datafix_J: syscall_64: %d references to %d syscalls -> __x64_sys_ni_syscall: %s\n'
              % (cnt, len(tg), ' '.join(sorted(tg.values()))))
    return out


def zerotab_members():
    return [x.split(':', 1)[0] for x in os.environ.get('LDJ_ZEROTAB', '').split(',') if x]


def fix_zerotab(o, log, member):
    """E) LDJ_ZEROTAB=obj.o:section,...: drop every relocation inside the listed data sections, so the
    function pointers they hold become NULL. Only for ops tables that are never read on the test path
    (each one documented in the ld_Jf*.sh wrapper); their address alone (e.g. f_op == &table) is kept."""
    out = {}
    for x in os.environ.get('LDJ_ZEROTAB', '').split(','):
        if not x or x.split(':', 1)[0] != member:
            continue
        sec = x.split(':', 1)[1].encode()
        si = [i for i, n in enumerate(o.names) if n == sec]
        if len(si) != 1:
            raise SystemExit('datafix_J: %s: no unique section %s' % (member, sec))
        ri = _rela_of(o, si[0])
        if ri is None:
            continue
        n = o.sh[ri][5] // 24
        out[ri] = b''
        log.write('datafix_J: %s %s: %d pointers -> NULL\n' % (member, sec.decode(), n))
    return out


FOPS_SIZE = 272                 # sizeof(struct file_operations), 6.18.67 x86_64
FOPS_IOCTL = (80, 88)           # offsetof(.unlocked_ioctl), offsetof(.compat_ioctl)
# LDJ_FOPSOFF overrides the offsets; field offsets (6.18.67): iopoll 56, iterate_shared 64, poll 72,
# unlocked_ioctl 80, compat_ioctl 88, check_flags 160, splice_write 176, splice_read 184, splice_eof 192,
# setlease 200, fallocate 208, copy_file_range 224, remap_file_range 232, fadvise 240, uring_cmd 248,
# uring_cmd_iopoll 256
_fops_names = None


_names = {}


def _null_fields(o, log, tag, fn, size, offs_s, default, out=None):
    """NULL selected function-pointer members of the ops-table instances named in file fn (OBJECT symbols of
    exactly `size` bytes whose name is declared as that struct type somewhere in the source)."""
    if not fn:
        return {} if out is None else out
    if fn not in _names:
        _names[fn] = set(l.strip().encode() for l in open(fn) if l.strip())
    names = _names[fn]
    prefixes = tuple(n[:-1] for n in names if n.endswith(b'*'))
    dataonly = tag.endswith('!')
    if dataonly:
        # sections referenced from code (e.g. device_create_file(dev, &dev_attr_x)) are left alone
        # (references from attribute-group is_visible callbacks are address comparisons only: allowed)
        coderef = set()
        for r in o.allrels:
            ts = o.sh[o.sh[r[4]][7]]
            if ts[2] & 4 and not o.names[o.sh[r[4]][7]].endswith(b'visible'):
                sy = o.syms[r[1]]
                coderef.add(sy[3])
    fields = list(map(int, offs_s.split(','))) if offs_s else list(default)
    out = {} if out is None else out
    cnt = 0
    for sy in o.syms:
        if sy[1] & 0xf != 1 or sy[5] != size or not 0 < sy[3] < 0xff00:
            continue
        if sy[6] not in names and not (prefixes and sy[6].startswith(prefixes)):
            continue
        if dataonly and (sy[1] >> 4 != 0 or sy[3] in coderef):
            continue
        ri = _rela_of(o, sy[3])
        if ri is None:
            continue
        offs = set(sy[4] + k for k in fields)
        rels = _rels(o, ri) if ri not in out else [list(struct.unpack_from('<QQq', out[ri], k))
                                                   for k in range(0, len(out[ri]), 24)]
        keep = [r for r in rels if r[0] not in offs]
        if len(keep) != len(rels):
            cnt += len(rels) - len(keep)
            out[ri] = _pack(keep)
    if cnt:
        log.write('datafix_J: %s fields: %d pointers -> NULL\n' % (tag, cnt))
    return out


def fix_fops_ioctl(o, log):
    """F) LDJ_FOPSNULL=<file of names declared 'struct file_operations NAME' in the source>, LDJ_FOPSOFF=
    member offsets: NULL those members of the file_operations instances. Used only for members whose every
    reader in the source is a function absent from the final link (dead syscalls), see ld_Jf8.sh.
    G) LDJ_IOPSNULL/LDJ_IOPSOFF: the same for struct inode_operations (size 256)."""
    out = _null_fields(o, log, 'fops', os.environ.get('LDJ_FOPSNULL'), FOPS_SIZE,
                       os.environ.get('LDJ_FOPSOFF'), FOPS_IOCTL)
    out = _null_fields(o, log, 'iops', os.environ.get('LDJ_IOPSNULL'), 256, os.environ.get('LDJ_IOPSOFF'), (),
                       out)
    # I) LDJ_OPSNULL="tag:namesfile:size:off,off,...;..." the same for other ops structs (tty_operations,
    # tty_ldisc_ops, ...)
    for x in os.environ.get('LDJ_OPSNULL', '').split(';'):
        if x:
            tag, fn, size, offs = x.split(':')
            out = _null_fields(o, log, tag, fn, int(size), offs, (), out)
    return out


def redir_members():
    return [x.split('|')[0] for x in os.environ.get('LDJ_REDIR', '').split(';') if x]


def fix_redir(o, log, member):
    """H) LDJ_REDIR="obj.o|section|sym,sym,...|target;...": in the code section, retarget the direct calls
    (call/jmp rel32) to the listed symbols (a name, or a section name for calls through a local section
    symbol) to `target` (added as an undefined global if the object lacks it). Used only for calls inside
    code that can never run on the test path because its loop/branch condition is provably false (each
    documented in ld_Jf8.sh): the callee then loses its last reference and falls to --gc-sections."""
    import icf_J
    out = {}
    for x in os.environ.get('LDJ_REDIR', '').split(';'):
        if not x:
            continue
        m, sec, syms, tgt = x.split('|')
        if m != member:
            continue
        si = [i for i, n in enumerate(o.names) if n == sec.encode()]
        if len(si) != 1:
            raise SystemExit('datafix_J: %s: no unique section %s' % (member, sec))
        ri = _rela_of(o, si[0])
        want = set(y.encode() for y in syms.split(','))
        anyref = tgt.endswith('*')       # 'target*': any relocation type, addend kept (address constants)
        tgt = tgt.rstrip('*')
        ti = _sym(o, tgt.encode())
        if ti is None:
            ti = len(o.syms)
            o.syms.append([0, (1 << 4) | 0, 0, 0, 0, 0, tgt.encode()])
            o._newsym = getattr(o, '_newsym', []) + [tgt.encode()]
        # several entries may name the same section: continue from the relocations already rewritten
        rels = [list(struct.unpack_from('<QQq', out[ri], k)) for k in range(0, len(out[ri]), 24)] \
            if ri in out else _rels(o, ri)
        cnt = 0
        found = set()
        for k, r in enumerate(rels):
            sy = o.syms[r[1] >> 32]
            nm = sy[6] if sy[1] & 0xf != 3 else o.names[sy[3]]
            if nm in want:
                rr = [r[0], r[1] >> 32, r[1] & 0xffffffff, r[2], ri, k * 24]
                if anyref:
                    # a section symbol is accepted only with addend 0: with -ffunction-sections the
                    # section start is the function itself, so `section+0` == `function+0`
                    if sy[1] & 0xf == 3 and r[2] != 0:
                        raise SystemExit('datafix_J: %s: section-relative address of %s' % (member, nm))
                    r[1] = (ti << 32) | (r[1] & 0xffffffff)
                    cnt += 1
                    found.add(nm)
                    continue
                if not icf_J.is_branch(o, rr):
                    raise SystemExit('datafix_J: %s: non-call reference to %s' % (member, nm))
                r[1] = (ti << 32) | (r[1] & 0xffffffff)
                r[2] = -4
                cnt += 1
                found.add(nm)
        if found != want:
            raise SystemExit('datafix_J: %s: not found %r' % (member, want - found))
        out[ri] = _pack(rels)
        log.write('datafix_J: %s %s: %d calls to %s -> %s\n' % (member, sec, cnt, syms, tgt))
    if getattr(o, '_newsym', None):
        st = o.sh[o.symidx]
        sb = bytearray(o.d[st[4]:st[4] + st[5]])
        strb = bytearray(o.d[o.sh[o.stridx][4]:o.sh[o.stridx][4] + o.sh[o.stridx][5]])
        for nmb in o._newsym:
            no = len(strb)
            strb += nmb + b'\0'
            sb += struct.pack('<IBBHQQ', no, 1 << 4, 0, 0, 0, 0)
        out[o.symidx] = bytes(sb)
        out[o.stridx] = bytes(strb)
    return out


def apply(src, dst, log=sys.stderr, member=None):
    o = Obj(src)
    new = {}
    for fx in (fix_early_quirks, fix_microcode, fix_net_syscalls, fix_fops_ioctl,
               lambda o, log: fix_zerotab(o, log, member), lambda o, log: fix_redir(o, log, member)):
        r = fx(o, log)
        if r:
            new.update(r)
    if not new:
        return False
    _write(o, dst, new)
    return True
