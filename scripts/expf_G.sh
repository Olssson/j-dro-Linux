#!/bin/bash
# expf_G.sh <builddir> [VAR=value ...]: incremental full rebuild with scripts/dirflags_G.txt
# ($DIRFLAGS) + extra GF_ overrides; prints xz and bzImage sizes.
H=$(cd "$(dirname "$0")" && pwd)
S=${SRC:-/tmp/claude-0/s/581983649477/scratchpad/linux-6.18.67}
DF=${DIRFLAGS:-$H/dirflags_G.txt}
export KBUILD_BUILD_TIMESTAMP="Thu Jan  1 00:00:00 UTC 2026" KBUILD_BUILD_VERSION=1 KBUILD_BUILD_USER=u KBUILD_BUILD_HOST=h
B=$(realpath -m "$1"); shift
mapfile -t STUB < <("$H/mkstub_F.sh")
GF=('CFLAGS_KERNEL=$(GF_$(obj)) $(GF_ALL)')
while read -r d f; do [ -n "$d" ] && [ "${d#\#}" = "$d" ] && GF+=("GF_$d=$f"); done < "$DF"
make -s -C "$S" O="$B" XZ="$H/xzopt_F" -j${JOBS:-4} bzImage "${STUB[@]}" "${GF[@]}" "$@" > "$B/exp.log" 2>&1 || { tail -5 "$B/exp.log"; echo FAIL; exit 1; }
echo "$(stat -c %s $B/arch/x86/boot/compressed/vmlinux.bin.xz) $(stat -c %s $B/arch/x86/boot/bzImage)"
