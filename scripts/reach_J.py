#!/usr/bin/env python3
"""reach_J.py (agent J): section-level reachability model of the final vmlinux link.
usage: cd <builddir>; reach_J.py [archive=prune_J.a]
Builds the graph (object section -> sections referenced by its relocations, global symbols resolved
across objects), with roots = KEEP()'d input sections of vmlinux.gc_I.lds (approximation: by section
name pattern) + -u symbols. Then, for every root section that belongs to an initcall/setup/param/
pci_fixup table, reports the bytes (text+data) that are reachable ONLY through it ("exclusive"),
and the largest live sections. Analysis only; not used by the build."""
import re, struct, subprocess, sys, fnmatch, collections
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
import prune_J

ar = sys.argv[1] if len(sys.argv) > 1 else 'prune_J.a'
members = subprocess.run(['ar', 't', ar], capture_output=True, text=True).stdout.split()
members += ['.vmlinux.export.o', 'init/version-timestamp.o']
lds = open('vmlinux.gc_I.lds').read()
excl = {}
for fl, sec in re.findall(r'EXCLUDE_FILE\(([^)]*)\) (\S+?)\)', lds):
    excl[sec] = set(re.findall(r'\*(\S+\.o)', fl))
lds = re.sub(r'EXCLUDE_FILE\([^)]*\) ', '', lds)
keep_pats = set()
for m in re.finditer(r'KEEP\(\*\(([^)]*)\)', lds):
    for p in m.group(1).replace('SORT(', '').split():
        keep_pats.add(p)
keep_pats = sorted(keep_pats)

nodes = []          # (obj, secname, size, flags)
nid = {}
edges = []
gsym = {}
undef = []          # (node, symname)
for o in members:
    d = open(o, 'rb').read()
    _, _, sh, names = prune_J.sections(d)
    base = len(nodes)
    for i, s in enumerate(sh):
        nodes.append((o, names[i].decode(), s[5] if s[1] != 8 else s[5], s[2]))
        edges.append([])
    symtab = next(i for i, s in enumerate(sh) if s[1] == 2)
    so, ss, strt = sh[symtab][4], sh[symtab][5], sh[sh[symtab][6]][4]
    syms = []
    for k in range(0, ss, 24):
        st_name, st_info, st_other, st_shndx, st_value, st_size = struct.unpack_from('<IBBHQQ', d, so + k)
        nm = d[strt + st_name:d.index(b'\0', strt + st_name)].decode()
        syms.append((nm, st_info >> 4, st_shndx))
        if st_info >> 4 in (1, 2) and 0 < st_shndx < 0xff00:
            gsym.setdefault(nm, base + st_shndx)
    for i, s in enumerate(sh):
        if s[1] != 4 or not (sh[s[7]][2] & 2):
            continue
        src = base + s[7]
        for k in range(0, s[5], 24):
            info, = struct.unpack_from('<Q', d, s[4] + k + 8)
            nm, bind, shn = syms[info >> 32]
            if 0 < shn < 0xff00:
                edges[src].append(base + shn)
            elif shn == 0 and nm:
                undef.append((src, nm))
for src, nm in undef:
    if nm in gsym:
        edges[src].append(gsym[nm])
roots = []
for i, (o, n, sz, fl) in enumerate(nodes):
    if re.sub(r'^(prune_J|icf_J)/', '', o) in excl.get(n, ()):
        continue
    if fl & 2 and any(fnmatch.fnmatchcase(n, p) for p in keep_pats):
        roots.append(i)
for u in ['jiffies_64', 'current_task', 'cpu_current_top_of_stack', 'startup_64']:
    if u in gsym:
        roots.append(gsym[u])
# sections never collected by the script (non-wildcard named output sections) are treated as roots
always = re.compile(r'^\.(text|init\.text|head\.text|entry\.text|noinstr\.text|sched\.text|ref\.text|data\.\.page_aligned|data\.\.percpu.*|init\.data|init\.rodata|data|bss|rodata)$')


def live(rs, skip=None):
    seen = bytearray(len(nodes))
    st = [r for r in rs if r != skip]
    for r in st:
        seen[r] = 1
    while st:
        x = st.pop()
        for y in edges[x]:
            if not seen[y] and y != skip:
                seen[y] = 1
                st.append(y)
    return seen


def sz(seen):
    return sum(nodes[i][2] for i in range(len(nodes)) if seen[i] and nodes[i][3] & 2 and not nodes[i][1].startswith('.discard'))


L = live(roots)
total = sz(L)
print('model live bytes', total)
tabs = [r for r in roots if re.match(r'\.(initcall|init\.setup|con_initcall|pci_fixup)|__param|__earlycon|\.lsm_info|\.early_lsm', nodes[r][1])]
res = []
for r in tabs:
    res.append((total - sz(live(roots, r)), nodes[r][0], nodes[r][1]))
res.sort(reverse=True)
print('--- bytes reachable only through one table section (object, table):')
for x in res[:int(__import__("os").environ.get("NRES","40"))]:
    print('%7d %s %s' % x)
print('--- largest live sections:')
big = sorted((nodes[i][2], nodes[i][0], nodes[i][1]) for i in range(len(nodes)) if L[i] and nodes[i][3] & 2)
for x in big[-30:]:
    print('%7d %s %s' % x)
# WHY="sym1,sym2": print one root->section chain for each symbol's defining section
import os as _os
for _w in filter(None, _os.environ.get('WHY', '').split(',')):
    tgt = gsym.get(_w)
    if tgt is None:
        cands = [i for i, nd in enumerate(nodes) if nd[1].endswith('.' + _w)]
        tgt = cands[0] if cands else None
    if tgt is None:
        print('WHY', _w, 'not found'); continue
    par = {r: None for r in roots}
    st = list(roots)
    while st and tgt not in par:
        x = st.pop(0)
        for y in edges[x]:
            if y not in par:
                par[y] = x; st.append(y)
    ch = []; x = tgt
    while x is not None and x in par:
        ch.append('%s:%s' % (nodes[x][0], nodes[x][1])); x = par[x]
    print('WHY', _w, ' <- '.join(ch) if tgt in par else 'not reachable')
