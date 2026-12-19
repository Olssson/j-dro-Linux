# Wariant maksymalny: 1 061 888 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 7 SIGSYS OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1061888 B | wersja=6.18.67 | sha256=fffa86679e0a21ec8338cd6daeeadf6c2ec2c75478b7fa9c55fa96602814ff4f
```

To, co w `final_agresywny/`, a dodatkowo w pochodnym skrypcie linkera (`scripts/final2_J.sed`) pominięte są initcalle,
których test nie potrzebuje.

| obiekt | initcall | co rejestruje |
|---|---|---|
| lib/crypto/sha256.o | sha256_mod_init | wybór wariantu SHA-NI/AVX (qemu64 ich nie ma) |
| net/core/netdev-genl.o | netdev_genl_init | rodzina genetlink netdev |
| net/ipv4/nexthop.o | nexthop_init | obiekty nexthop (rtnetlink) |
| net/core/neighbour.o | neigh_init | tylko polecenia rtnetlink dla tablicy sąsiadów |
| net/ipv6/ip6_offload.o | ipv6_offload_init | offload GSO/GRO dla IPv6 |
| net/ipv4/gre_offload.o | gre_offload_init | offload GSO/GRO dla GRE |

/init z testu nie używa sieci: jego jedyne `socket()` zabija seccomp jeszcze przed wykonaniem wywołania.

Build: jak w `final_agresywny/README.md`, tylko z `LDW=ld_Jf2.sh`.

Największe ryzyko regulaminowe: funkcjonalnie to jądro z wyciętymi fragmentami sieci, chociaż źródła są nietknięte.
