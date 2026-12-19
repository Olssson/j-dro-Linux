#!/bin/bash
# LD wrapper (agent J, final2 setup = ld_Jf.sh + more excluded initcalls, see final3_J.sed) = ld_J.sh with:
#   LDJ_PRUNE=1  drop __ex_table/.altinstructions/.static_call_sites entries of GC'd code (gcfix_J.py, prune_J.py)
#   LDJ_ICF=1    conservative identical-code folding of never-address-taken functions (icf_J.py)
#   LDJ_SED=final3_J.sed  derived-lds tweaks: no KEEP for .altinstr_replacement/.altinstr_aux,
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
#                SORT_BY_ALIGNMENT for .data/.data.* input sections.
H=$(cd "$(dirname "$0")" && pwd)
export LDJ_PRUNE=1 LDJ_ICF=1 LDJ_SED="$H/final3_J.sed" LDJ_EXTRA= LDJ_R= LDJ_LLD=
exec "$H/ld_J.sh" "$@"
