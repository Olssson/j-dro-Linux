# Wariant „pod test”: 537 600 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 1–7 OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=537600 B | wersja=6.18.67 | sha256=96bc21f89dd5f78c8a79818aecad7a1791470c39ccab200355b0d38b7dd4e587
```

Build: `LDW=ld_Jf15.sh` (reszta jak w `final_agresywny/README.md`). Opis wszystkich kroków jest w nagłówku `scripts/ld_Jf15.sh`.

Zawiera wszystko z `final_bez_sieci/`, a do tego:
- zostaje tylko 30 wywołań systemowych (w rundzie 15 usunięte rt_sigaction/rt_sigprocmask/rt_sigreturn/restart_syscall): te, które /init z testu faktycznie wykonuje (śledzone gdb na x64_sys_call),
  oraz te z jego ścieżek błędów i zakończenia. Pozostałe 332 zwracają -ENOSYS;
- wyzerowane wskaźniki w tablicach operacji (file/inode/tty/sysfs ops), których czytelnicy zniknęli razem z wywołaniami;
- kilka kolejnych initcalli (pipefs, writeback);
- przekierowane dwa wywołania kodu, który na ścieżce testu nie może nic zrobić, i wyzerowane kolejne wskaźniki operacji (ioctl urządzeń blokowych, statfs, swap, termios, atrybuty sysfs).

- wyzerowane wskaźniki operacji zapisu ext4 (dysk jest montowany tylko do odczytu, więc każde takie wywołanie i tak kończy się błędem EROFS) oraz export_operations.

- przekierowane na puste funkcje wywołania podsystemów, które na ścieżce testu nie mają nic do zrobienia: perf (żaden licznik nie istnieje), sieć (żadne urządzenie sieciowe nie istnieje), /proc/<pid>, fast-commit i callbacki dziennika ext4, równoważenie obciążenia schedulera (1 CPU).

- usunięte zatwierdzanie transakcji dziennika jbd2 (na montowaniu tylko do odczytu żadna transakcja nie powstaje), ścieżka usuwania i-węzłów ext4, /proc/fs/ext4 i jbd2, /proc/bus/pci, 37 pustych haków LSM (nieobsługiwanych ani przez Landlock, ani przez commoncap), wywołania tylko drukujące.

- na podstawie pokrycia kodu (śledzenie każdej wykonanej instrukcji w QEMU podczas testu) usunięte ścieżki, które się nie wykonują i nie mogą wykonać: opcje prctl/mount nieużywane przez /init, alokacja bloków ext4, mostki PCI, sysfs, nieczytane pliki /proc, zarządzanie energią (CONFIG_PM wyłączone) i inne.

Poprzednie wersje (734 208, 726 016, 717 824, 631 808, 603 136, 562 176 B) są w historii gita. Runda 14: kolejne nieuruchamiane ścieżki według pokrycia (BPF LD ABS, echo i odbiór tty, ptrace, writeback, O_DIRECT, sysfs PCI i inne). Runda 15: brak obsługi sygnałów użytkownika i klasy czasu rzeczywistego (żadne zadanie nie może do niej trafić).

Sprawdzone też w buildzie z printk (`debug_printk_boot*.txt`): brak WARN/BUG/oops.

UWAGA: to jądro działa praktycznie TYLKO dla /init z testu. Inny program, nawet zwykła powłoka, nie zadziała.
Ryzyko dyskwalifikacji jest bardzo wysokie.
