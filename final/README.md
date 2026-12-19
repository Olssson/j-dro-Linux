# Wynik: najmniejsze jądro 6.18.67 (x86_64)

- `bzImage`: **1 094 656 B**, test.sh: ZALICZONY (3/3 przebiegi + dysk z innym tokenem)
- SHA-256: patrz `bzImage.sha256`
- `config`: pełny `.config` (`# CONFIG_MODULES is not set`)

Wiersz na forum:
```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1094656 B | wersja=6.18.67 | sha256=0ce68b2d383e34a09ac013580a48f7db7f5de7d4b7494f48ceabd9f817a71b9d
```

## Jak odtworzyć (Ubuntu 24.04, gcc 13.3, 7-Zip 23.01: apt install 7zip)
```
tar xf linux-6.18.67.tar.xz        # czysty tarball z kernel.org
SRC=$PWD/linux-6.18.67 ZESTAW=/sciezka/do/zestaw \
DIRFLAGS=scripts/dirflags_I.txt KCFLAGS="$(cat scripts/kcflags_E.txt)" JOBS=4 \
scripts/build_I.sh build configs/base.fragment configs/trim1.fragment configs/agentA.fragment \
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
4. Toolchain: gcc 13 (-Oz + wyłączenie optymalizacji powiększających kod, `scripts/kcflags_E.txt`)
   wygrywa z clang/LTO (+150–200 KB); xz z BCJ x86 i lc=4,lp=0,pb=0 (`scripts/xzopt`).
5. bzImage rośnie skokami po 4 KiB (setup.bin wyrównany do 4K, .data dekompresora wyrównane do 4K).
6. Dekompresor w bzImage (arch/x86/boot/compressed) ma w Makefile na sztywno -O2; zmienne
   `CFLAGS_<plik>.o` podane w wierszu poleceń make (scripts/mkstub_F.sh) kompilują go z -Oz
   (−6 KB). Payload kodowany 7-Zipem (standardowy .xz: BCJ x86 + LZMA2, lc=4 lp=0 pb=1).
7. Flagi gcc per katalog (bez zmian w źródłach): w wierszu make `CFLAGS_KERNEL='$(GF_$(obj)) $(GF_ALL)'`
   + `GF_<katalog>=...` (scripts/dirflags_G2.txt; m.in. `-fmerge-all-constants` globalnie) – ok. −2,8 KB xz.
   build_G/H ustawia też stałe KBUILD_BUILD_USER/HOST/VERSION/TIMESTAMP (krótszy banner, powtarzalność).
8. Dekompresor: `-ffunction-sections -fdata-sections` + wrapper `LD=scripts/ld_H.sh`, który tylko przy
   linkowaniu arch/x86/boot/compressed/vmlinux dodaje `--gc-sections -u kernel_info` – usuwa nieużywane
   funkcje (string/cmdline/cpuflags/ident_map), −1,8 KB kodu nieskompresowanego → przejście progu 4 KiB.
   Ten build jest bit-w-bit powtarzalny na tej samej maszynie (sprawdzone: identyczny sha256 z dwóch budowań).
9. Główne jądro: emulacja CONFIG_LD_DEAD_CODE_DATA_ELIMINATION (x86 jej nie ma):
   `-ffunction-sections -fdata-sections` (GF_ALL w dirflags_I.txt) + wrapper `LD=scripts/ld_I.sh`,
   który przy końcowym linkowaniu vmlinux używa pochodnej kopii wygenerowanego vmlinux.lds
   (wzorce .text.* / .data.* / .bss.* jak w vmlinux.lds.h przy DCE, KEEP() dla tablic x86
   chodzonych tylko przez symbole start/end: altinstructions, x86_cpu_dev, apicdrivers, smp_locks,
   sched classes, tracepoints) i `--gc-sections`. Usunięto ~3400 nieużywanych funkcji: −125 KB xz.
   Źródła jądra (tarball) nietknięte; zmienione są tylko opcje budowania/linkowania.

Wariant zachowawczy (bez kopii skryptu linkera, tylko flagi): `final_ostrozny/` – 1 217 536 B,
build: `build_H.sh` z `dirflags_G2.txt`.
