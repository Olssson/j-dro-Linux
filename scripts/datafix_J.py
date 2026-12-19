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
    tg = {}
    for n in NET_SYSCALLS:
        i = _sym(o, b'__x64_sys_' + n.encode())
        if i is not None:
            tg[i] = n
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
    log.write('datafix_J: syscall_64: %d socket-syscall references -> __x64_sys_ni_syscall\n' % cnt)
    return out


def apply(src, dst, log=sys.stderr):
    o = Obj(src)
    new = {}
    for fx in (fix_early_quirks, fix_microcode, fix_net_syscalls):
        r = fx(o, log)
        if r:
            new.update(r)
    if not new:
        return False
    _write(o, dst, new)
    return True
