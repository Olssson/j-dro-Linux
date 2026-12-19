#!/bin/bash
# LD wrapper (agent H): passes everything to GNU ld unchanged, except the link of the x86
# decompressor stub (-o arch/x86/boot/compressed/vmlinux), which gets --gc-sections
# (unused stub functions/data are dropped; the stub objects are built with
# -ffunction-sections -fdata-sections by mkstub_H.sh). kernel_info is kept as a GC root
# because arch/x86/boot/Makefile reads its address from nm (ZO_kernel_info).
prev=
for a in "$@"; do
  if [ "$prev" = -o ] && [ "${a%arch/x86/boot/compressed/vmlinux}" != "$a" ]; then
    exec ld "$@" --gc-sections -u kernel_info
  fi
  prev=$a
done
exec ld "$@"
