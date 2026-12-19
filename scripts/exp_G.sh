#!/bin/bash
# exp_G.sh <builddir> [VAR=value ...] : incremental rebuild of an existing build_F dir with
# per-directory flags: CFLAGS_KERNEL='$(GF_$(obj))' plus 'GF_<dir>=<flags>' assignments.
# Prints size of vmlinux.bin.xz and bzImage. env KCFLAGS must match the original build.
H=$(cd "$(dirname "$0")" && pwd)
S=${SRC:-/tmp/claude-0/s/581983649477/scratchpad/linux-6.18.67}
B=$(realpath -m "$1"); shift
mapfile -t STUB < <("$H/mkstub_F.sh")
make -s -C "$S" O="$B" XZ="$H/xzopt_F" -j${JOBS:-4} bzImage "${STUB[@]}" 'CFLAGS_KERNEL=$(GF_$(obj))' "$@" > "$B/exp.log" 2>&1 || { tail -5 "$B/exp.log"; echo FAIL; exit 1; }
echo "$(stat -c %s $B/arch/x86/boot/compressed/vmlinux.bin.xz) $(stat -c %s $B/arch/x86/boot/bzImage)"
