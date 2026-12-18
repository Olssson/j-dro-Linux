#!/bin/bash
# Prints make command-line variable assignments (one per line) that add per-object
# flags (scripts/stubflags_F/<stem>.txt, found by greedy search for minimal size) ONLY to
# the x86 decompressor objects in arch/x86/boot/compressed, without editing kernel files.
# CFLAGS_<stem>.o is keyed by basename only, so each value is a recursively expanded
# $(if ...) on $(obj); for other dirs it yields the value their own Makefile would set
# (only lib/string.o has one: -ffreestanding), since a command-line variable overrides it.
D="$(dirname "$0")/stubflags_F"
for n in misc cmdline error cpuflags ident_map_64 idt_64 pgtable_64 string; do
  other=; [ $n = string ] && other=-ffreestanding
  echo "CFLAGS_$n.o=\$(if \$(filter arch/x86/boot/compressed,\$(obj)),$(cat "$D/$n.txt"),$other)"
done
