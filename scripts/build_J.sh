#!/bin/bash
# build_I.sh <builddir> <fragment>...   (agent J: build_I.sh + LDW=ld wrapper (default ld_J.sh), SKIPCFG=1 skips config; was agent I; build_G.sh + stub --gc-sections via LD=ld_H.sh, mkstub_H.sh)
# Per-directory flags: make command-line var CFLAGS_KERNEL='$(GF_$(obj))' (recursively expanded
# in each sub-make's c_flags via modkern_cflags, only for built-in vmlinux objects; appended after
# KCFLAGS) plus GF_<dir>=<flags> for each line "<dir> <flags>" of $DIRFLAGS
# (default scripts/dirflags_G.txt). No kernel file is modified.
# Also fixes KBUILD_BUILD_{USER,HOST,TIMESTAMP,VERSION} to short strings (shorter banner).
# env: KCFLAGS, JOBS, SRC, ZESTAW, DIRFLAGS
H=$(cd "$(dirname "$0")" && pwd)
S=${SRC:-/tmp/claude-0/s/581983649477/scratchpad/linux-6.18.67}
Z=${ZESTAW:-/tmp/claude-0/s/581983649477/scratchpad/zad/zestaw}
DF=${DIRFLAGS:-$H/dirflags_G.txt}
export KBUILD_BUILD_TIMESTAMP="${KBUILD_BUILD_TIMESTAMP-Thu Jan  1 00:00:00 UTC 2026}" KBUILD_BUILD_VERSION=1 KBUILD_BUILD_USER=u KBUILD_BUILD_HOST=h
B=$(realpath -m "$1"); shift
mkdir -p "$B"
mapfile -t STUB < <("$H/mkstub_H.sh")
GF=('CFLAGS_KERNEL=$(GF_$(obj)) $(GF_ALL)')
while read -r d f; do [ -n "$d" ] && [ "${d#\#}" = "$d" ] && GF+=("GF_$d=$f"); done < "$DF"
MK=(make -s -C "$S" O="$B" XZ="$H/xzopt_F" LD="$H/${LDW:-ld_J.sh}")
set -e
[ -n "$SKIPCFG" ] || { "${MK[@]}" tinyconfig >/dev/null
"$S/scripts/kconfig/merge_config.sh" -m -O "$B" "$B/.config" "$@" >/dev/null
"${MK[@]}" olddefconfig >/dev/null; }
set +e
"${MK[@]}" -j${JOBS:-4} bzImage "${STUB[@]}" "${GF[@]}" > "$B/build.log" 2>&1 || { tail -20 "$B/build.log"; echo BUILD-FAILED; exit 1; }
"$Z/test.sh" "$B/arch/x86/boot/bzImage" > "$B/test.log" 2>&1 && R=PASS || R=FAIL
echo "$R $(stat -c %s "$B/arch/x86/boot/bzImage") $(stat -c %s "$B/arch/x86/boot/compressed/vmlinux.bin.xz") $B"
[ $R = PASS ] || tail -15 "$B/test.log"
