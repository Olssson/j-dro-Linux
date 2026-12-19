#!/usr/bin/env python3
"""gcfix_J.py (agent J): final vmlinux link with --gc-sections where the tables
__ex_table / .altinstructions / .static_call_sites no longer keep dead code alive.

usage: gcfix_J.py <gc-list-file> -- <ld args...>   (cwd = build dir; args contain vmlinux.a)

Without source changes the kernel tables are KEEP()'d as whole input sections, so a dead
function that has an exception-table entry, an alternative or an inline static call site
stays alive. Here the objects of vmlinux.a that have such tables are copied to prune_J/
(prune_J.py) with only the entries whose site section is live, and the link is iterated to
the least fixpoint:
  E0 = {}  ->  link -> live set L0 ; E(k+1) = entries whose site is in L(k) ; stop when E stable.
At the fixpoint every entry whose site is live is present (and the entries' other references,
fixup code, replacement code, static_call keys, are therefore live too), every entry whose
site was garbage-collected is absent. That is exactly what CONFIG_LD_DEAD_CODE_DATA_ELIMINATION
achieves with SHF_LINK_ORDER on other architectures.
"""
import os, re, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prune_J

gclist = sys.argv[1]
args = sys.argv[sys.argv.index('--') + 1:]
ai = args.index('vmlinux.a')
members = subprocess.run(['ar', 't', 'vmlinux.a'], capture_output=True, text=True, check=True).stdout.split()
src = {m: m for m in members}
if os.environ.get('LDJ_ICF'):
    # conservative identical code folding of never-address-taken functions (icf_J.py)
    import icf_J, shutil
    shutil.rmtree('icf_J', ignore_errors=True)
    lds = next(a for a in args if a.startswith('--script='))[len('--script='):]
    with open('icf_J.txt', 'w') as lf:
        src.update(icf_J.fold(members, 'icf_J', open(lds, 'rb').read(), lf))
if os.environ.get('LDJ_DATAFIX'):
    # test-machine data-table trims (datafix_J.py)
    import datafix_J
    for m in members:
        if m in ('arch/x86/kernel/early-quirks.o', 'arch/x86/kernel/cpu/common.o', 'arch/x86/entry/syscall_64.o') \
                or m in datafix_J.zerotab_members() or m in datafix_J.redir_members() or os.environ.get('LDJ_FOPSNULL') \
                or os.environ.get('LDJ_IOPSNULL') or os.environ.get('LDJ_OPSNULL'):
            if datafix_J.apply(src[m], 'datafix_J/' + m, member=m):
                src[m] = 'datafix_J/' + m
tab = [m for m in members if prune_J.has_tables(src[m])]
P = 'prune_J/'
for m in tab:
    os.makedirs(os.path.dirname(P + m) or '.', exist_ok=True)
    prune_J.prune(src[m], P + m, None)
if os.path.exists('prune_J.a'):
    os.remove('prune_J.a')
subprocess.run(['ar', 'cDPrST', 'prune_J.a'] + [P + m if m in tab else src[m] for m in members], check=True)
args[ai] = 'prune_J.a'
rx = re.compile(r"removing unused section '([^']*)' in file '([^']*)'")
LD = ['ld']
if os.environ.get('LDJ_LLD'):
    # experimental: ld.lld for the final link (LDJ_LLD="extra lld args", e.g. --icf=all)
    LD = ['ld.lld'] + os.environ['LDJ_LLD'].split()
    args = [a for a in args if a != '--no-warn-rwx-segments']
    rx = re.compile(r"removing unused section prune_J\.a\(([^)]*)\):\((.*)\)$")

dead = None          # None = everything dead (iteration 0)
prev = None
it = 0
while True:
    tot_kept = tot = 0
    for m in tab:
        dm = None if dead is None else dead.get(m, {})
        k, t = prune_J.prune(src[m], P + m, dm)
        tot_kept += k
        tot += t
    it += 1
    sys.stderr.write('gcfix_J: iteration %d: %d/%d table entries kept\n' % (it, tot_kept, tot))
    if tot_kept == prev:
        break
    prev = tot_kept
    r = subprocess.run(LD + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    r.stderr = r.stdout
    if r.returncode:
        sys.stderr.write(r.stderr)
        sys.exit(r.returncode)
    dead = {}
    for line in r.stderr.splitlines():
        mm = rx.search(line)
        if mm:
            f, sn = (mm.group(2), mm.group(1)) if LD[0] == 'ld' else (mm.group(1), mm.group(2))
            for pre in (P, 'icf_J/', 'datafix_J/'):
                if f.startswith(pre):
                    f = f[len(pre):]
            d = dead.setdefault(f, {})
            n = sn.encode()
            d[n] = d.get(n, 0) + 1
# the last link already used exactly the fixpoint objects (entries unchanged since then)
with open(gclist, 'w') as fo:
    fo.write(r.stderr)
sys.stderr.write(''.join(l + '\n' for l in r.stderr.splitlines() if 'removing unused section' not in l))
