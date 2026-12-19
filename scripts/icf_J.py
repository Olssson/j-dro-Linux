#!/usr/bin/env python3
"""icf_J.py (agent J): conservative identical-code folding for GNU ld, done on copies of objects.

fold(members, outdir, lds_text) -> {member: path of rewritten copy}

Candidates: .text.* sections (SHF_ALLOC|SHF_EXECINSTR, not in a group) that define exactly one
function symbol, at offset 0, not weak, and whose every relocation targets a GLOBAL symbol (by name),
so equal (bytes, relocations) means equal behaviour. Sections are grouped by that key.
A member D of a group is folded into the group's canonical member C only if D's address is never
taken: every relocation anywhere that refers to D (by its name, its symbol or its section symbol)
must be the rel32 operand of a direct call/jmp/jcc aimed at D's first byte (R_X86_64_PLT32, or
R_X86_64_PC32 with addend -4 in executable code right after an E8/E9/0F 8x opcode). (Table entries, function
pointers, -u roots and names used in the linker script all disqualify.) So no pointer comparison
can observe the fold.
Folding D:  global D -> D's symbol becomes UNDEF in its object, and a global hidden alias named D is
            added to C's object at C's start;  local D -> relocations to it are redirected to a new
            undefined symbol __icf_J_<n>, defined (global hidden) at C's start in C's object.
D's section is then unreferenced and removed by --gc-sections.
"""
import os, re, struct, sys, hashlib, collections

R_PLT32 = 4
R_PC32 = 2


class Obj:
    def __init__(self, path):
        self.path = path
        d = self.d = open(path, 'rb').read()
        e_shoff, = struct.unpack_from('<Q', d, 0x28)
        e_shentsize, e_shnum, e_shstrndx = struct.unpack_from('<HHH', d, 0x3a)
        self.sh = [list(struct.unpack_from('<IIQQQQIIQQ', d, e_shoff + i * e_shentsize)) for i in range(e_shnum)]
        so = self.sh[e_shstrndx][4]
        self.names = [d[so + s[0]:d.index(b'\0', so + s[0])] for s in self.sh]
        self.symidx = next(i for i, s in enumerate(self.sh) if s[1] == 2)
        st = self.sh[self.symidx]
        self.stridx = st[6]
        strt = self.sh[self.stridx][4]
        self.syms = []
        for k in range(0, st[5], 24):
            s = list(struct.unpack_from('<IBBHQQ', d, st[4] + k))
            s.append(d[strt + s[0]:d.index(b'\0', strt + s[0])])
            self.syms.append(s)   # name_off, info, other, shndx, value, size, name
        self.rels = {}            # target section idx -> list of [off, symidx, type, addend, relsec, k]
        self.allrels = []
        for i, s in enumerate(self.sh):
            if s[1] != 4:
                continue
            for k in range(0, s[5], 24):
                off, info, add = struct.unpack_from('<QQq', d, s[4] + k)
                r = [off, info >> 32, info & 0xffffffff, add, i, k]
                self.rels.setdefault(s[7], []).append(r)
                self.allrels.append(r)
        self.grouped = set()
        for i, s in enumerate(self.sh):
            if s[1] == 17:  # SHT_GROUP
                for k in range(4, s[5], 4):
                    self.grouped.add(struct.unpack_from('<I', d, s[4] + k)[0])
        self.newsyms = []
        self.relmod = {}          # (relsec, k) -> (symidx, addend)
        self.symmod = {}          # symidx -> new sym tuple
        self.dirty = False

    def addsym(self, name, bind, typ, shndx, value, size, other):
        self.newsyms.append((name, bind, typ, shndx, value, size, other))
        self.dirty = True
        return len(self.syms) + len(self.newsyms) - 1

    def write(self, dst):
        d = bytearray(self.d)
        sh = [list(s) for s in self.sh]
        new = {}
        # relocations
        relsecs = {}
        for (rs, k), (si, add) in self.relmod.items():
            relsecs.setdefault(rs, []).append((k, si, add))
        for rs, lst in relsecs.items():
            b = bytearray(d[sh[rs][4]:sh[rs][4] + sh[rs][5]])
            for k, si, add in lst:
                off, info, _ = struct.unpack_from('<QQq', b, k)
                struct.pack_into('<QQq', b, k, off, (si << 32) | (info & 0xffffffff), add)
            new[rs] = bytes(b)
        # symbols + strings
        st = sh[self.symidx]
        sb = bytearray(d[st[4]:st[4] + st[5]])
        for si, s in self.symmod.items():
            struct.pack_into('<IBBHQQ', sb, si * 24, *s)
        strb = bytearray(d[sh[self.stridx][4]:sh[self.stridx][4] + sh[self.stridx][5]])
        for name, bind, typ, shndx, value, size, other in self.newsyms:
            no = len(strb)
            strb += name + b'\0'
            sb += struct.pack('<IBBHQQ', no, (bind << 4) | typ, other, shndx, value, size)
        new[self.symidx] = bytes(sb)
        new[self.stridx] = bytes(strb)
        for i, blob in new.items():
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


def is_branch(o, r):
    """relocation r is the rel32 operand of a direct call/jmp/jcc in executable code"""
    if r[2] == R_PLT32:
        return True
    if r[2] != R_PC32 or r[3] != -4:
        return False
    ts = o.sh[o.sh[r[4]][7]]
    if ts[1] != 1 or not ts[2] & 4 or r[0] < 2:
        return False
    b1, b0 = o.d[ts[4] + r[0] - 2], o.d[ts[4] + r[0] - 1]
    return b0 in (0xe8, 0xe9) or (b1 == 0x0f and 0x80 <= b0 <= 0x8f)


def fold(members, outdir, lds_text, log=sys.stderr):
    objs = [Obj(m) for m in members]
    lds_words = set(re.findall(rb'[A-Za-z_][A-Za-z0-9_]*', lds_text))
    gdef = collections.defaultdict(list)       # global name -> [(obj, symidx)]
    for oi, o in enumerate(objs):
        for si, s in enumerate(o.syms):
            if s[1] >> 4 in (1, 2) and s[3] != 0:
                gdef[s[6]].append((oi, si))
    # candidates
    cand = {}                                  # (oi, secidx) -> key
    fsym = {}                                  # (oi, secidx) -> symidx of the function
    for oi, o in enumerate(objs):
        persec = collections.defaultdict(list)
        for si, s in enumerate(o.syms):
            if 0 < s[3] < 0xff00 and s[1] & 0xf != 3:
                persec[s[3]].append(si)
        for i, s in enumerate(o.sh):
            n = o.names[i]
            if not n.startswith(b'.text.') or n.startswith(b'.text..') or n in (b'.text.startup', b'.text.exit') \
                    or re.match(rb'\.text\.[at]san\.', n) or s[1] != 1 or (s[2] & 6) != 6 or i in o.grouped:
                continue
            ss = persec.get(i, [])
            if len(ss) != 1:
                continue
            fs = o.syms[ss[0]]
            if fs[1] & 0xf != 2 or fs[4] != 0 or fs[1] >> 4 == 2 or fs[6] in lds_words:
                continue
            if fs[1] >> 4 == 1 and len(gdef[fs[6]]) != 1:
                continue
            ok = True
            h = hashlib.sha1(o.d[s[4]:s[4] + s[5]])
            for r in sorted(o.rels.get(i, []), key=lambda r: r[0]):
                t = o.syms[r[1]]
                if t[1] >> 4 not in (1, 2) or not t[6]:
                    ok = False
                    break
                h.update(b'%d %d %s %d;' % (r[0], r[2], t[6], r[3]))
            if ok:
                cand[(oi, i)] = h.digest() + struct.pack('<Q', s[5])
                fsym[(oi, i)] = ss[0]
    # address-taken analysis
    bad = set()
    byname = {}
    for (oi, i), si in fsym.items():
        s = objs[oi].syms[si]
        if s[1] >> 4 == 1:
            byname[s[6]] = (oi, i)
    for oi, o in enumerate(objs):
        for r in o.allrels:
            t = o.syms[r[1]]
            if t[3] == 0:                         # undefined -> by name
                key = byname.get(t[6])
            elif 0 < t[3] < 0xff00:
                key = (oi, t[3]) if (oi, t[3]) in cand else None
            else:
                key = None
            if key is None:
                continue
            tgt = (t[4] if t[3] else 0) + r[3] + 4
            if tgt != 0 or not is_branch(o, r):
                bad.add(key)
    groups = collections.defaultdict(list)
    for k, v in cand.items():
        groups[v].append(k)
    nalias = 0
    saved = 0
    folded = 0
    for key, mem in groups.items():
        if len(mem) < 2:
            continue
        canon = next((m for m in mem if m in bad), mem[0])
        fold_these = [m for m in mem if m != canon and m not in bad]
        if not fold_these:
            continue
        co, ci = canon
        C = objs[co]
        csym = C.syms[fsym[canon]]
        csize = C.sh[ci][5]
        alias = None
        for (oi, i) in fold_these:
            o = objs[oi]
            ds = fsym[(oi, i)]
            dsym = o.syms[ds]
            if dsym[1] >> 4 == 1:
                # global D: undefine it here, define it at C
                o.symmod[ds] = (dsym[0], (1 << 4) | 0, 0, 0, 0, 0)
                o.dirty = True
                C.addsym(dsym[6], 1, 2, ci, 0, csize, 2)
            else:
                if alias is None:
                    if csym[1] >> 4 == 1:
                        alias = csym[6]
                    else:
                        alias = b'__icf_J_%d' % nalias
                        nalias += 1
                        C.addsym(alias, 1, 2, ci, 0, csize, 2)
                u = o.addsym(alias, 1, 0, 0, 0, 0, 0)
                for r in o.allrels:
                    t = o.syms[r[1]]
                    if r[1] == ds or (t[3] == i and t[1] & 0xf == 3):
                        o.relmod[(r[4], r[5])] = (u, t[4] + r[3])
            log.write('icf_J: fold %s:%s -> %s:%s\n' % (o.path, o.names[i].decode(), C.path, C.names[ci].decode()))
            saved += o.sh[i][5]
            folded += 1
    out = {}
    for o in objs:
        if o.dirty:
            p = os.path.join(outdir, o.path)
            o.write(p)
            out[o.path] = p
    log.write('icf_J: folded %d sections, %d bytes, %d objects rewritten\n' % (folded, saved, len(out)))
    return out
