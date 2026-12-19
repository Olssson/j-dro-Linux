# Wariant ekstremalny: 1 053 696 B (test ZALICZONY 3/3 + dysk z innym tokenem)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1053696 B | wersja=6.18.67 | sha256=716c489d6ec50093343e7e0780112794b0613e63d3b13eeac4af251d5141ead0
```

To, co w `final_maksymalny/` (6 initcalli), a do tego pominiętych 19 kolejnych (`scripts/final3_J.sed`, build z `LDW=ld_Jf3.sh`).
- perf x86 (core, amd ibs, msr): bez CPU_SUP_* i tak nic nie rejestrują, perf_event_open nie jest używane;
- offload ETH_P_TEB;
- pliki /proc: cpuinfo, stat, interrupts, consoles, devices, softirqs, loadavg, uptime, version, timer_list, bus/pci.
  /init czyta tylko /proc/partitions;
- sysfs: cacheinfo, cpu/topology, clockevents, /sys/kernel/boot_params. Test nie montuje sysfs.

Uwaga: jądro jest funkcjonalnie okrojone (np. brak /proc/cpuinfo). Ryzyko regulaminowe jest największe ze wszystkich wariantów.
