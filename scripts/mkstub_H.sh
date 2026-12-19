#!/bin/bash
# mkstub_F.sh + -ffunction-sections -fdata-sections for the x86 decompressor stub objects
# (so ld_H.sh's --gc-sections can drop unused functions/data). Other dirs unchanged.
D="$(dirname "$0")/stubflags_F"
for n in misc cmdline error cpuflags ident_map_64 idt_64 pgtable_64 string; do
  other=; [ $n = string ] && other=-ffreestanding
  echo "CFLAGS_$n.o=\$(if \$(filter arch/x86/boot/compressed,\$(obj)),$(cat "$D/$n.txt") -ffunction-sections -fdata-sections,$other)"
done
