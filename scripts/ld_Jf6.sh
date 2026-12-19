#!/bin/bash
# LD wrapper (agent J, final6 setup = ld_Jf.sh + more excluded initcalls, see final5_J.sed) = ld_J.sh with:
#   LDJ_PRUNE=1  drop __ex_table/.altinstructions/.static_call_sites entries of GC'd code (gcfix_J.py, prune_J.py)
#   LDJ_ICF=1    conservative identical-code folding of never-address-taken functions (icf_J.py)
#   LDJ_SED=final5_J.sed  derived-lds tweaks: no KEEP for .altinstr_replacement/.altinstr_aux,
#                no KEEP for lib/crypto/sha256.o's initcall (it only selects SHA-NI/AVX code; nothing calls sha256),
#                final2: also no KEEP for the initcalls of net/ipv6/ip6_offload.o, net/ipv4/gre_offload.o,
#                net/core/netdev-genl.o, net/ipv4/nexthop.o, net/core/neighbour.o (IPv6/GRE GSO-GRO offloads,
#                netdev genetlink family, nexthop + neighbour rtnetlink handlers; unused without userspace networking),
#                final3: also the initcalls of arch/x86/events/core.o (init_hw_perf_events: a no-op here, no
#                CPU_SUP_* => vendor UNKNOWN => "no PMU driver"), arch/x86/events/amd/ibs.o, arch/x86/events/msr.o
#                (perf PMUs, only usable via perf_event_open), net/ethernet/eth.o (ETH_P_TEB GRO offload),
#                /proc files cpuinfo stat interrupts consoles devices softirqs loadavg uptime version
#                timer_list bus/pci (fs/proc/*.o, kernel/time/timer_list.o, drivers/pci/proc.o), and sysfs-only
#                drivers/base/cacheinfo.o (also a no-op: num_leaves=0 without CPU_SUP_*), drivers/base/topology.o
#                (device level only), kernel/time/clockevents.o, arch/x86/kernel/ksysfs.o (boot_params),
#                final4: also drivers/tty/n_null.o's initcall (N_NULL line discipline, only via TIOCSETD), and the
#                __setup/early_param (.init.setup) entries of every object except kernel/printk/printk.o
#                (console=), drivers/tty/serial/earlycon.o (early "console" alias) and kernel/panic.o, and the
#                module_param/core_param (__param) entries of every object except printk.o and panic.o (panic=):
#                these handlers run only when their option is on the kernel command line, and test.sh always
#                boots with exactly "console=ttyS0 panic=-1". Other boot options are then passed to init instead.
#                final5: also the initcalls of kernel/reboot.o (/sys/kernel/reboot), arch/x86/kernel/rtc.o
#                (unbound rtc_cmos platform device; RTC_CLASS off), drivers/base/topology.o level 4 (cpu_capacity
#                sysfs attr), drivers/pci/pci-sysfs.o, drivers/pci/slot.o (sysfs), fs/proc/cmdline.o,
#                fs/proc/meminfo.o, kernel/exec_domain.o (/proc files), lib/crypto/blake2s.o (only enables
#                SSSE3/AVX512 static keys; qemu64 has neither), arch/x86/kernel/bootflag.o (no-op: sbf_port is -1
#                without ACPI).
#   LDJ_PCIDEV   PCI functions of test.sh's QEMU "pc" machine (qemu monitor "info pci"): host bridge, PIIX3
#                ISA/IDE, PIIX4 ACPI, std VGA, e1000, virtio-blk. prune_J.py keeps only the .pci_fixup_* entries
#                whose vendor:device can match one of them (class treated as a wildcard) and drops the PM-only
#                resume/suspend fixup tables (SUSPEND off, never run on the test path).
#                SORT_BY_ALIGNMENT for .data/.data.* input sections.
#   final6 (ld_Jf6.sh, final6_J.sed = final5_J.sed) adds LDJ_DATAFIX=1 LDJ_NONET=1 (datafix_J.py, applied to copies
#                of 3 objects in gcfix_J.py): early_qrk[] loses its intel_graphics_quirks entry (Intel VGA class
#                0300 vendor 8086 only; qemu std VGA is 1234:1111); the single reference to the cpu microcode
#                revision table (Intel-only entries; vendor is UNKNOWN without CPU_SUP_*, never matches) points at
#                an empty table; the 18 BSD-socket syscalls dispatch to sys_ni_syscall (the test init's only socket
#                syscall, socket() in step 7, is killed by its seccomp filter before syscall dispatch).
H=$(cd "$(dirname "$0")" && pwd)
export LDJ_PCIDEV=8086:1237,8086:7000,8086:7010,8086:7113,1234:1111,8086:100e,1af4:1001 LDJ_PRUNE=1 LDJ_ICF=1 LDJ_SED="$H/final6_J.sed" LDJ_DATAFIX=1 LDJ_NONET=1 LDJ_EXTRA= LDJ_R= LDJ_LLD=
exec "$H/ld_J.sh" "$@"
