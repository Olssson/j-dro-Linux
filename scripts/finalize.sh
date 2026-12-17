#!/bin/bash
# Usage: finalize.sh <builddir>  -- copies a PASSING build's bzImage+.config into final/, re-runs test 3x
set -e
B=$(realpath "$1"); R=/home/user/j-dro-Linux; Z=${ZESTAW:-/tmp/claude-0/s/581983649477/scratchpad/zad/zestaw}
grep -q '^# CONFIG_MODULES is not set' "$B/.config"
grep -q 'Linux/x86 6.18.67 Kernel Configuration' "$B/.config"
for i in 1 2 3; do "$Z/test.sh" "$B/arch/x86/boot/bzImage" | grep -E '^TEST:|wyzwanie-jadro'; done
mkdir -p "$R/final"
cp "$B/arch/x86/boot/bzImage" "$R/final/bzImage"; cp "$B/.config" "$R/final/config"
sha256sum "$R/final/bzImage" | tee "$R/final/bzImage.sha256"
