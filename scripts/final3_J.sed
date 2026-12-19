# final3_J.sed (agent J): final2_J.sed + EXCLUDE_FILE for: x86 perf core/ibs/msr PMU inits, eth TEB offload, /proc files cpuinfo stat interrupts consoles devices softirqs loadavg uptime version timer_list bus/pci, sysfs-only cacheinfo topology clockevents boot_params (see ld_Jf3.sh)
s/KEEP(\*(\.altinstr_replacement))/*(.altinstr_replacement)/
s/KEEP(\*(\.altinstr_aux))/*(.altinstr_aux)/
s/\*(\.data \.data\.\[0-9a-zA-Z_\]\* /*(SORT_BY_ALIGNMENT(.data) SORT_BY_ALIGNMENT(.data.[0-9a-zA-Z_]*) /
s#KEEP(\*(\.initcallearly\.init))#KEEP(*(EXCLUDE_FILE( *arch/x86/events/core.o) .initcallearly.init))#
s#KEEP(\*(\.initcall3\.init))#KEEP(*(EXCLUDE_FILE( *arch/x86/kernel/ksysfs.o) .initcall3.init))#
s#KEEP(\*(\.initcall4\.init))#KEEP(*(EXCLUDE_FILE( *lib/crypto/sha256.o *net/core/netdev-genl.o *net/ipv4/nexthop.o *net/core/neighbour.o) .initcall4.init))#
s#KEEP(\*(\.initcall5\.init))#KEEP(*(EXCLUDE_FILE( *net/ipv6/ip6_offload.o *net/ethernet/eth.o *fs/proc/cpuinfo.o *fs/proc/stat.o *fs/proc/interrupts.o *fs/proc/consoles.o *fs/proc/devices.o *fs/proc/softirqs.o *fs/proc/loadavg.o *fs/proc/uptime.o *fs/proc/version.o) .initcall5.init))#
s#KEEP(\*(\.initcall6\.init))#KEEP(*(EXCLUDE_FILE( *net/ipv4/gre_offload.o *arch/x86/events/amd/ibs.o *arch/x86/events/msr.o *kernel/time/timer_list.o *drivers/pci/proc.o *drivers/base/cacheinfo.o *drivers/base/topology.o *kernel/time/clockevents.o) .initcall6.init))#
