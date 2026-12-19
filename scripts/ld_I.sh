#!/bin/bash
# LD wrapper (agent I) = ld_H.sh + emulated LD_DEAD_CODE_DATA_ELIMINATION for the final vmlinux link.
# - x86 decompressor stub link (-o arch/x86/boot/compressed/vmlinux): --gc-sections -u kernel_info (as ld_H.sh).
# - final vmlinux link (the one using --script=.../arch/x86/kernel/vmlinux.lds, not -r):
#   objects are compiled with -ffunction-sections -fdata-sections (GF_ALL in dirflags_I.txt).
#   The generated vmlinux.lds is NOT modified; a derived copy (vmlinux.gc_I.lds in the build dir)
#   is passed instead, with
#     * TEXT_MAIN/DATA_MAIN/BSS_MAIN widened exactly like include/asm-generic/vmlinux.lds.h does
#       under CONFIG_LD_DEAD_CODE_DATA_ELIMINATION (.text.[0-9a-zA-Z_]* etc.), so there are no orphans;
#     * KEEP() around the x86 tables that nothing references by relocation (they are only walked
#       through linker-script start/end symbols): .x86_cpu_dev.init .altinstructions .apicdrivers
#       .smp_locks __tracepoints* sched classes .altinstr_aux.
#   and --gc-sections is added, with -u roots for the symbols the script aliases.
#   Removed sections are listed in vmlinux.gc_I.txt (--print-gc-sections).
# env LDI_NOGC=1: only the script widening (no --gc-sections).
prev=; lds=; rel=; out=
for a in "$@"; do
  [ "$prev" = -o ] && out=$a
  [ "$a" = -r ] && rel=1
  case "$a" in --script=*arch/x86/kernel/vmlinux.lds) lds=${a#--script=};; esac
  prev=$a
done
if [ "${out%arch/x86/boot/compressed/vmlinux}" != "$out" ]; then
  exec ld "$@" --gc-sections -u kernel_info
fi
if [ -n "$lds" ] && [ -z "$rel" ]; then
  new=$(dirname "$out")/vmlinux.gc_I.lds
  sed -e 's/\*(\.text \.text\.fixup)/*(.text .text.fixup .text.[0-9a-zA-Z_]*)/' \
      -e 's/\*(\.data \.data\.rel \.data\.rel\.local)/*(.data .data.[0-9a-zA-Z_]* .data.rel.* .data..L* .data..compoundliteral*)/' \
      -e 's/\*(\.bss)/*(.bss .bss.[0-9a-zA-Z_]* .bss..L* .bss..compoundliteral*)/' \
      -e 's/\*(\(\.x86_cpu_dev\.init\|\.altinstructions\|\.altinstr_replacement\|\.altinstr_aux\|\.apicdrivers\|\.smp_locks\|__tracepoints\|__tracepoints_strings\|__[a-z]*_sched_class\))/KEEP(*(\1))/g' \
      "$lds" > "$new"
  args=()
  for a in "$@"; do
    case "$a" in --script=*arch/x86/kernel/vmlinux.lds) args+=("--script=$new");; *) args+=("$a");; esac
  done
  [ -n "$LDI_NOGC" ] && exec ld "${args[@]}"
  ld "${args[@]}" --gc-sections --print-gc-sections -u jiffies_64 -u current_task \
     -u cpu_current_top_of_stack -u startup_64 2> >(tee "$(dirname "$out")/vmlinux.gc_I.txt" | grep -v "removing unused section" >&2)
  r=$?
  wait
  exit $r
fi
exec ld "$@"
