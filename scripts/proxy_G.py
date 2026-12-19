#!/usr/bin/env python3
# proxy_G.py <builddir> <dir> : shift-invariant size proxy for one directory. Links (in memory)
# the SHF_ALLOC PROGBITS sections of the objects directly in <dir> that go into vmlinux (members
# of <dir>/built-in.a and <dir>/lib.a) at a fixed base address, resolves relocations (symbols
# defined there -> their laid-out address; undefined -> a fixed hash address outside, so changes
# elsewhere in the kernel never affect it), then compresses with the same 7z BCJ+LZMA2 params as
# scripts/xzopt_F. Prints "<xz> <raw>".
import struct, subprocess, sys, os, tempfile, zlib
B, D = sys.argv[1], sys.argv[2]
objs = []
for a in ("built-in.a", "lib.a"):
    p = os.path.join(D, a)
    if os.path.exists(os.path.join(B, p)):
        for m in subprocess.run(["ar", "t", p], cwd=B, capture_output=True, text=True).stdout.split():
            if os.path.dirname(m) == D and m not in objs: objs.append(m)
BASE = 0xffffffff81000000
pos = BASE; layout = []; gsym = {}
for m in objs:
    d = open(os.path.join(B, m), "rb").read()
    shoff, = struct.unpack_from("<Q", d, 0x28)
    shentsize, shnum, shstrndx = struct.unpack_from("<HHH", d, 0x3a)
    sh = [struct.unpack_from("<IIQQQQIIQQ", d, shoff + i * shentsize) for i in range(shnum)]
    secs = {}
    for i, s in enumerate(sh):
        if s[1] == 1 and s[2] & 2:
            al = max(s[8], 1); pos = (pos + al - 1) // al * al
            secs[i] = [pos, bytearray(d[s[4]:s[4] + s[5]])]; pos += s[5]
    layout.append((m, d, sh, secs))
    for s in sh:
        if s[1] != 2: continue
        strtab = sh[s[6]][4]
        for k in range(s[5] // 24):
            st_name, st_info, _, st_shndx, st_value, _ = struct.unpack_from("<IBBHQQ", d, s[4] + k * 24)
            if st_info >> 4 and st_shndx in secs:
                e = d.index(b"\0", strtab + st_name); gsym[d[strtab + st_name:e]] = secs[st_shndx][0] + st_value
blob = bytearray()
for m, d, sh, secs in layout:
    for s in sh:
        if s[1] != 4 or s[7] not in secs: continue
        symtab = sh[s[6]]; strtab = sh[symtab[6]][4]; P0, buf = secs[s[7]]
        for k in range(s[5] // 24):
            off, info, add = struct.unpack_from("<QQq", d, s[4] + k * 24)
            t = info & 0xffffffff; si = info >> 32
            st_name, st_info, _, st_shndx, st_value, _ = struct.unpack_from("<IBBHQQ", d, symtab[4] + si * 24)
            if st_shndx in secs: S = secs[st_shndx][0] + st_value
            else:
                e = d.index(b"\0", strtab + st_name); n = d[strtab + st_name:e]
                S = gsym.get(n) or (0xffffffff82000000 + (zlib.crc32(n if n else m.encode() + bytes([st_shndx & 255])) & 0xfffff0))
            P = P0 + off
            if t in (1,): v = struct.pack("<Q", (S + add) & (2**64 - 1))
            elif t in (10, 11): v = struct.pack("<I", (S + add) & 0xffffffff)
            elif t in (2, 4, 9, 41, 42): v = struct.pack("<I", (S + add - P) & 0xffffffff)
            elif t == 24: v = struct.pack("<Q", (S + add - P) & (2**64 - 1))
            else: continue
            buf[off:off + len(v)] = v
    for i in sorted(secs): blob += secs[i][1]
with tempfile.TemporaryDirectory() as t:
    open(t + "/in", "wb").write(blob)
    subprocess.run(["7z", "a", "-txz", "-mf=BCJ", "-m0=LZMA2:d=32m:fb=273:lc=4:lp=0:pb=1:mf=bt2:mc=1000",
                    "-mmt=1", t + "/o.xz", t + "/in"], capture_output=True, check=True)
    print(os.path.getsize(t + "/o.xz"), len(blob))
