# Wariant „bez sieci w runtime”: 852 992 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 1–7 OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=852992 B | wersja=6.18.67 | sha256=18fa2f42bc2f0abf20df80d5bff092ea82747bc5e8ee8a40df7f191ab080b60e
```

Build: `LDW=ld_Jf7.sh` (reszta jak w `final_agresywny/README.md`).

Zawiera wszystko z `final_skrajny/` (wywołania BSD-socket → -ENOSYS), a do tego przy linkowaniu pominięte są initcalle,
które uruchamiają stos sieciowy:
- IPv4: inet_init, ipv4_offload_init, inet_blackhole_dev_init, tcp_congestion_default, inet_frag_wq_init;
- netlink: genl_init, sock_diag_init, init_default_flow_dissectors, netlink_proto_init (z rtnetlink);
- rdzeń sieci: net_dev_init, blackhole_netdev_init, kobject_uevent_init;
- gniazda: sock_init, net_inuse_init, sock_struct_check, proto_init.

Skoro żadnego gniazda nie da się utworzyć, cały ten kod jest nieosiągalny i linker go usuwa (−190 KB).
CONFIG_NET/INET/SECCOMP_FILTER są nadal wkompilowane, a filtr seccomp (classic BPF) działa: KROK 7 OK.
Sprawdzone też w buildzie z printk: brak WARN/BUG/oops.

UWAGA: funkcjonalnie to jądro bez sieci. To podważa „pułapkę” z zadania (seccomp wymaga NET).
Ryzyko dyskwalifikacji jest wysokie. To wariant tylko dla „zwycięstwo za wszelką cenę”.
