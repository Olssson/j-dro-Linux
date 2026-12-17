# Wynik: najmniejsze jądro 6.18.67 (x86_64)

- `bzImage`: **1 287 168 B**, test.sh: ZALICZONY (3/3 przebiegi + dysk z innym tokenem)
- SHA-256: patrz `bzImage.sha256`
- `config`: pełny `.config` (`# CONFIG_MODULES is not set`)

Wiersz na forum:
```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1287168 B | wersja=6.18.67 | sha256=79918ca319979e0515402e425f674a1780971d0c4ac856ecd76ac5bc7e679482
```

## Jak odtworzyć (Ubuntu 24.04, gcc 13.3, xz 5.4)
```
tar xf linux-6.18.67.tar.xz        # czysty tarball z kernel.org
SRC=$PWD/linux-6.18.67 ZESTAW=/sciezka/do/zestaw \
KCFLAGS="$(cat scripts/kcflags.txt)" MKEXTRA="XZ=$PWD/scripts/xzopt" JOBS=4 \
scripts/bt2.sh build configs/base.fragment configs/trim1.fragment configs/agentA.fragment \
  configs/agentB.fragment configs/agentC.fragment configs/agentD.fragment
```
Uwaga: kompilacja nie jest bit-w-bit powtarzalna (znacznik czasu, wersja gcc) –
do zgłoszenia trzeba zachować DOKŁADNIE ten plik `bzImage`.

## Co zrobiono (skrót na wykład)
1. Start: `tinyconfig` + minimum: initrd (bez dekompresorów, cpio jest nieskompresowany),
   ELF, TTY + 8250 console, PROC_FS, PCI + VIRTIO_PCI + VIRTIO_BLK, EXT4, Landlock, seccomp.
2. Pułapki „pośrednie”:
   - `SECCOMP_FILTER` zależy od `NET` (filtr seccomp to klasyczny BPF z net/core/filter.c);
   - `SECURITY` (wymagane przez Landlock) zależy od `SYSFS` i `MULTIUSER`;
   - w 6.18.67 `NET` bez `INET` nie linkuje się (`reqsk_fastopen_remove` → `__reqsk_free`
     z net/ipv4), nie pomaga nawet clang LTO – więc `INET=y` jest konieczne.
3. Odchudzanie: bez IPv6, bez printk, bez BUG, BASE_SMALL, PROCESSOR_SELECT bez żadnego
   CPU_SUP_* (qemu64 działa), PROC_SYSCTL off (jedyne co włącza SYSCTL), virtio tylko modern,
   bez input/serio/VT/HID/PTY, bez partycji, bez I/O schedulerów, XZ.
4. Toolchain: gcc 13 (-Oz + wyłączenie optymalizacji powiększających kod, `scripts/kcflags.txt`)
   wygrywa z clang/LTO (+150–200 KB); xz z BCJ x86 i lc=4,lp=0,pb=0 (`scripts/xzopt`).
5. bzImage rośnie skokami po 4 KiB (setup.bin wyrównany do 4K, .data dekompresora wyrównane do 4K).
