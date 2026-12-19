#!/bin/bash
# LD wrapper (agent J, final setup) = ld_J.sh with:
#   LDJ_PRUNE=1  drop __ex_table/.altinstructions/.static_call_sites entries of GC'd code (gcfix_J.py, prune_J.py)
#   LDJ_ICF=1    conservative identical-code folding of never-address-taken functions (icf_J.py)
#   LDJ_SED=final_J.sed  derived-lds tweaks: no KEEP for .altinstr_replacement/.altinstr_aux,
#                no KEEP for lib/crypto/sha256.o's initcall (it only selects SHA-NI/AVX code; nothing calls sha256),
#                SORT_BY_ALIGNMENT for .data/.data.* input sections.
H=$(cd "$(dirname "$0")" && pwd)
export LDJ_PRUNE=1 LDJ_ICF=1 LDJ_SED="$H/final_J.sed" LDJ_EXTRA= LDJ_R= LDJ_LLD=
exec "$H/ld_J.sh" "$@"
