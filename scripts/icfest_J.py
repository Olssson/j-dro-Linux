#!/usr/bin/env python3
"""icfest_J.py (agent J, analysis only): estimate bytes of live identical .text.* function sections
(same bytes, same relocations by (offset,type,symbol name,addend)) across vmlinux objects.
usage: cd <builddir>; icfest_J.py   (uses prune_J.a members and vmlinux.gc_I.txt)"""
import re, struct, subprocess, sys, hashlib, collections, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prune_J
dead = set()
for l in open('vmlinux.gc_I.txt'):
    m = re.search(r"removing unused section '([^']*)' in file '([^']*)'", l)
    if m: dead.add((re.sub(r'^(prune_J|icf_J)/','',m.group(2)), m.group(1)))
members = subprocess.run(['ar', 't', 'prune_J.a'], capture_output=True, text=True).stdout.split()
groups = collections.defaultdict(list)
for o in members:
    d = open(o, 'rb').read()
    _, _, sh, names = prune_J.sections(d)
    symtab = next(i for i, s in enumerate(sh) if s[1] == 2)
    so, ss, strt = sh[symtab][4], sh[symtab][5], sh[sh[symtab][6]][4]
    syms = []
    for k in range(0, ss, 24):
        st_name, st_info, st_other, st_shndx, st_value, st_size = struct.unpack_from('<IBBHQQ', d, so + k)
        nm = d[strt + st_name:d.index(b'\0', strt + st_name)]
        if st_info & 0xf == 3: nm = b'SEC:' + names[st_shndx]
        syms.append((nm, st_info >> 4))
    rel = {}
    for i, s in enumerate(sh):
        if s[1] == 4: rel[s[7]] = i
    for i, s in enumerate(sh):
        n = names[i].decode()
        if not n.startswith('.text.') or (re.sub(r'^(prune_J|icf_J)/','',o), n) in dead: continue
        body = d[s[4]:s[4] + s[5]]
        h = hashlib.sha1(body)
        if i in rel:
            r = sh[rel[i]]
            for k in range(0, r[5], 24):
                off, info, add = struct.unpack_from('<QQq', d, r[4] + k)
                h.update(b'%d %d %s %d;' % (off, info & 0xffffffff, syms[info >> 32][0], add))
        groups[h.hexdigest()].append((s[5], o, n))
tot = 0
rows = []
for k, v in groups.items():
    if len(v) > 1:
        tot += v[0][0] * (len(v) - 1)
        rows.append((v[0][0] * (len(v) - 1), len(v), v[0][2]))
rows.sort(reverse=True)
print('foldable bytes (exact name-level match):', tot)
for r in rows[:25]: print(r)
