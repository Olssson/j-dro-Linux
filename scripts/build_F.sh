#!/bin/bash
# build_F.sh <builddir> <fragment>...   (agent F; same flow as bt2.sh)
# Adds: XZ=scripts/xzopt_F (7-Zip LZMA2 encoder, pb=1) and per-object CFLAGS for the
# x86 decompressor stub only (scripts/mkstub_F.sh, flags in scripts/stubflags_F.txt).
# env: KCFLAGS (kernel flags, e.g. "$(cat scripts/kcflags.txt)"), JOBS, SRC, ZESTAW
H=$(cd "$(dirname "$0")" && pwd)
S=${SRC:-/tmp/claude-0/s/581983649477/scratchpad/linux-6.18.67}
Z=${ZESTAW:-/tmp/claude-0/s/581983649477/scratchpad/zad/zestaw}
B=$(realpath -m "$1"); shift
mkdir -p "$B"
mapfile -t STUB < <("$H/mkstub_F.sh")
MK=(make -s -C "$S" O="$B" XZ="$H/xzopt_F")
set -e
"${MK[@]}" tinyconfig >/dev/null
"$S/scripts/kconfig/merge_config.sh" -m -O "$B" "$B/.config" "$@" >/dev/null
"${MK[@]}" olddefconfig >/dev/null
set +e
"${MK[@]}" -j${JOBS:-4} bzImage "${STUB[@]}" > "$B/build.log" 2>&1 || { tail -20 "$B/build.log"; echo BUILD-FAILED; exit 1; }
"$Z/test.sh" "$B/arch/x86/boot/bzImage" > "$B/test.log" 2>&1 && R=PASS || R=FAIL
echo "$R $(stat -c %s "$B/arch/x86/boot/bzImage") $B"
[ $R = PASS ] || tail -15 "$B/test.log"
