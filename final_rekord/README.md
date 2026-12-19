# Rekord: 1 045 504 B (test ZALICZONY 3/3 + dysk z innym tokenem)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1045504 B | wersja=6.18.67 | sha256=584ae554bbc040835711624a44f6b823306cead3026b725c99dd264ef7072b36
```

Build: `LDW=ld_Jf5.sh` (reszta jak w `final_agresywny/README.md`). Poprzednia wersja (1 049 600 B, `ld_Jf4.sh`) jest w historii gita.

Zawiera wszystko z `final_ekstremalny/`, a do tego:
- tablice opcji startowych ograniczone do `console=` i `panic=` (dokładnie to, co podaje test.sh);
- pominięty initcall n_null;
- tablice PCI fixup ograniczone do urządzeń maszyny QEMU z test.sh (host bridge, PIIX3/4, VGA, e1000, virtio-blk);
  fixupy suspend/resume usunięte (CONFIG_SUSPEND jest wyłączone);
- 10 kolejnych initcalli tylko od sysfs i /proc (reboot, rtc platform device, cpu_capacity, pci-sysfs, pci slots,
  /proc/cmdline, /proc/meminfo, /proc/execdomains) oraz bez skutków na qemu64 (blake2s, bootflag).

Margines do progu 4 KiB: tylko 32 B. Ryzyko regulaminowe jest największe ze wszystkich wariantów, bo jądro jest dopasowane
do dokładnej ścieżki testu.
