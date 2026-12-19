#!/bin/bash
# LD wrapper (agent J) = ld_I.sh + experiment hooks (all off by default => identical to ld_I.sh):
#   LDJ_R="args"      extra args for the `ld -r -o vmlinux.o` link
#   LDJ_SED=file      extra sed script applied to the derived vmlinux.gc_I.lds
#   LDJ_EXTRA="args"  extra args for the final vmlinux link
#   LDJ_PRUNE=1       final link via gcfix_J.py (drops __ex_table/.altinstructions/.static_call_sites
#                     entries of garbage-collected code, iterating the link to a fixpoint)
# The final-link argument list is saved to vmlinux.ldargs_J in the build dir.
H=$(cd "$(dirname "$0")" && pwd)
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
if [ -n "$rel" ] && [ "$out" = vmlinux.o ]; then
  exec ld "$@" $LDJ_R
fi
if [ -n "$lds" ] && [ -z "$rel" ]; then
  new=$(dirname "$out")/vmlinux.gc_I.lds
  sed -e 's/\*(\.text \.text\.fixup)/*(.text .text.fixup .text.[0-9a-zA-Z_]*)/' \
      -e 's/\*(\.data \.data\.rel \.data\.rel\.local)/*(.data .data.[0-9a-zA-Z_]* .data.rel.* .data..L* .data..compoundliteral*)/' \
      -e 's/\*(\.bss)/*(.bss .bss.[0-9a-zA-Z_]* .bss..L* .bss..compoundliteral*)/' \
      -e 's/\*(\(\.x86_cpu_dev\.init\|\.altinstructions\|\.altinstr_replacement\|\.altinstr_aux\|\.apicdrivers\|\.smp_locks\|__tracepoints\|__tracepoints_strings\|__[a-z]*_sched_class\))/KEEP(*(\1))/g' \
      "$lds" > "$new"
  [ -n "$LDJ_SED" ] && sed -i -f "$LDJ_SED" "$new"
  args=()
  for a in "$@"; do
    case "$a" in
      --script=*arch/x86/kernel/vmlinux.lds) args+=("--script=$new");;
      *) args+=("$a");;
    esac
  done
  printf '%q ' "${args[@]}" > "$(dirname "$out")/vmlinux.ldargs_J"
  [ -n "$LDI_NOGC" ] && exec ld "${args[@]}"
  if [ -n "$LDJ_PRUNE" ]; then
    exec python3 "$H/gcfix_J.py" "$(dirname "$out")/vmlinux.gc_I.txt" -- "${args[@]}" --gc-sections --print-gc-sections \
      -u jiffies_64 -u current_task -u cpu_current_top_of_stack -u startup_64 $LDJ_EXTRA
  fi
  ld "${args[@]}" --gc-sections --print-gc-sections -u jiffies_64 -u current_task \
     -u cpu_current_top_of_stack -u startup_64 $LDJ_EXTRA 2> >(tee "$(dirname "$out")/vmlinux.gc_I.txt" | grep -v "removing unused section" >&2)
  r=$?
  wait
  exit $r
fi
exec ld "$@"
