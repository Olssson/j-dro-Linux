# final2_J.sed (agent J): final_J.sed + EXCLUDE_FILE for the initcalls of ip6_offload, gre_offload, netdev-genl, nexthop, neighbour
s/KEEP(\*(\.altinstr_replacement))/*(.altinstr_replacement)/
s/KEEP(\*(\.altinstr_aux))/*(.altinstr_aux)/
s/\*(\.data \.data\.\[0-9a-zA-Z_\]\* /*(SORT_BY_ALIGNMENT(.data) SORT_BY_ALIGNMENT(.data.[0-9a-zA-Z_]*) /
s#KEEP(\*(\.initcall4\.init))#KEEP(*(EXCLUDE_FILE( *lib/crypto/sha256.o *net/core/netdev-genl.o *net/ipv4/nexthop.o *net/core/neighbour.o) .initcall4.init))#
s#KEEP(\*(\.initcall5\.init))#KEEP(*(EXCLUDE_FILE( *net/ipv6/ip6_offload.o) .initcall5.init))#
s#KEEP(\*(\.initcall6\.init))#KEEP(*(EXCLUDE_FILE( *net/ipv4/gre_offload.o) .initcall6.init))#
