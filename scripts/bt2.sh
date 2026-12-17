#!/bin/bash
# Usage: bt.sh <builddir> <fragment>... ; env: LLVM=1 to use clang, JOBS=n
# Builds tinyconfig + fragments in <builddir>, runs test.sh, prints size.

S=${SRC:-/tmp/claude-0/s/581983649477/scratchpad/linux-6.18.67}
Z=${ZESTAW:-/tmp/claude-0/s/581983649477/scratchpad/zad/zestaw}
B=$(realpath -m "$1"); shift
mkdir -p "$B"
MK="make -s -C $S O=$B ${LLVM:+LLVM=1} $MKEXTRA"
set -e
$MK tinyconfig >/dev/null
$S/scripts/kconfig/merge_config.sh -m -O "$B" "$B/.config" "$@" >/dev/null
$MK olddefconfig >/dev/null
set +e
# report fragment options that did not stick
for f in "$@"; do grep -E '^(CONFIG_|# CONFIG_)' "$f" | while read -r l; do
  o=$(echo "$l" | sed -E 's/^# (CONFIG_[A-Za-z0-9_]+).*/\1/; s/^(CONFIG_[A-Za-z0-9_]+)=.*/\1/')
  if [[ $l == \#* ]]; then grep -q "^$o=" "$B/.config" && echo "NOT-UNSET: $o"; else grep -qxF "$l" "$B/.config" || echo "NOT-SET: $l"; fi
done; done
$MK -j${JOBS:-4} bzImage > "$B/build.log" 2>&1 || { tail -20 "$B/build.log"; echo BUILD-FAILED; exit 1; }
grep -q '^# CONFIG_MODULES is not set' "$B/.config" || echo "WARNING: MODULES!"
"$Z/test.sh" "$B/arch/x86/boot/bzImage" > "$B/test.log" 2>&1 && R=PASS || R=FAIL
echo "$R $(stat -c %s "$B/arch/x86/boot/bzImage") $B"
[ $R = PASS ] || tail -15 "$B/test.log"
