#!/usr/bin/env python3
"""prune_J.py (agent J): copy an ELF64 x86 relocatable object, keeping in the tables
   __ex_table (12 B entries), .altinstructions (14 B), .static_call_sites (8 B), runtime_ptr_* / runtime_shift_* (4 B)
only the entries whose *site* (the relocation at entry offset 0: insn / instr_offset / addr)
lies in a section that is NOT in the given dead set. Their .rela tables are rewritten
accordingly (r_offset shifted). Nothing else in the object changes: new section contents
are appended to the end of the file and the section headers are updated.

Library use (from ldfix_J.py):  prune(src, dst, dead_names) -> (kept, total)
  dead_names: set of section names of src that the linker removed (--print-gc-sections),
              or None = "everything dead" (drop all entries).
An entry whose site relocation is missing, or whose site section name is ambiguous
(several sections with that name, not all removed), is kept (conservative).
"""
import struct, sys

TABLES = {b'__ex_table': 12, b'.altinstructions': 14, b'.static_call_sites': 8}


import os
# LDJ_PCIDEV="vvvv:dddd,..." (hex): the complete list of PCI functions of the target machine. Then the
# .pci_fixup_{early,header,final,enable} tables keep only entries whose vendor and device match one of
# them (or are PCI_ANY_ID; the class is not checked = treated as matching), and the
# .pci_fixup_{resume,resume_early,suspend,suspend_late} tables (PM transitions only) are emptied.
PCIDEV = [tuple(int(x, 16) for x in d.split(':')) for d in os.environ.get('LDJ_PCIDEV', '').split(',') if d]
PCI_RUN = (b'.pci_fixup_early', b'.pci_fixup_header', b'.pci_fixup_final', b'.pci_fixup_enable')
PCI_PM = (b'.pci_fixup_resume', b'.pci_fixup_resume_early', b'.pci_fixup_suspend', b'.pci_fixup_suspend_late')


def pci_keep(name, ent):
    if name in PCI_PM:
        return False
    v, d = struct.unpack_from('<HH', ent, 0)
    return any((v == 0xffff or v == dv) and (d == 0xffff or d == dd) for dv, dd in PCIDEV)


def tsize(name):
    """entry size of a prunable table section, or None. runtime_ptr_*/runtime_shift_* are the
    x86 runtime-const fixup tables (s32 offsets to patch sites, see asm/runtime-const.h)."""
    if name in TABLES:
        return TABLES[name]
    if PCIDEV and (name in PCI_RUN or name in PCI_PM):
        return 16
    if name.startswith(b'runtime_ptr_') or name.startswith(b'runtime_shift_'):
        return 4
    return None


def sections(d):
    e_shoff, = struct.unpack_from('<Q', d, 0x28)
    e_shentsize, e_shnum, e_shstrndx = struct.unpack_from('<HHH', d, 0x3a)
    sh = []
    for i in range(e_shnum):
        sh.append(list(struct.unpack_from('<IIQQQQIIQQ', d, e_shoff + i * e_shentsize)))
    so = sh[e_shstrndx][4]

    def nm(off):
        return bytes(d[so + off:d.index(b"\0", so + off)])
    names = [nm(s[0]) for s in sh]
    return e_shoff, e_shentsize, sh, names


def has_tables(path):
    d = open(path, 'rb').read()
    _, _, sh, names = sections(d)
    return any(tsize(n) and sh[i][5] for i, n in enumerate(names))


def prune(src, dst, dead):
    d = bytearray(open(src, 'rb').read())
    e_shoff, e_shentsize, sh, names = sections(d)
    symtab = next(i for i, s in enumerate(sh) if s[1] == 2)
    so, ss = sh[symtab][4], sh[symtab][5]
    symsec = [struct.unpack_from('<H', d, so + k + 6)[0] for k in range(0, ss, 24)]
    cnt = {}
    for n in names:
        cnt[n] = cnt.get(n, 0) + 1

    def sec_dead(idx):
        if dead is None:
            return True
        n = names[idx]
        return n in dead and dead[n] >= cnt[n]
    kept = tot = 0
    new = {}
    for ti, tn in enumerate(names):
        es = tsize(tn)
        if not es or sh[ti][1] != 1:
            continue
        size = sh[ti][5]
        assert size % es == 0, (src, tn)
        ri = [i for i, s in enumerate(sh) if s[1] == 4 and s[7] == ti]
        assert len(ri) == 1, (src, tn)
        ri = ri[0]
        rels = [struct.unpack_from('<QQq', d, sh[ri][4] + k) for k in range(0, sh[ri][5], 24)]
        byent = {}
        for r in rels:
            byent.setdefault(r[0] // es, []).append(r)
        data = bytes(d[sh[ti][4]:sh[ti][4] + size])
        nd, nr = bytearray(), bytearray()
        for e in range(size // es):
            tot += 1
            rs = byent.get(e, [])
            site = [r for r in rs if r[0] == e * es]
            keep = True
            if tn in PCI_RUN or tn in PCI_PM:
                keep = pci_keep(tn, data[e * es:(e + 1) * es])
            elif site:
                sidx = symsec[site[0][1] >> 32]
                if 0 < sidx < len(sh) and sec_dead(sidx):
                    keep = False
            if not keep:
                continue
            kept += 1
            delta = len(nd) - e * es
            nd += data[e * es:(e + 1) * es]
            for r in rs:
                nr += struct.pack('<QQq', r[0] + delta, r[1], r[2])
        new[ti] = bytes(nd)
        new[ri] = bytes(nr)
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
    open(dst, 'wb').write(d)
    return kept, tot


if __name__ == '__main__':
    print(prune(sys.argv[1], sys.argv[2], None if len(sys.argv) < 4 else {}))
