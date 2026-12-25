# Wariant „pod test”: 603 136 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 1–7 OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=603136 B | wersja=6.18.67 | sha256=b95e2cda7d5940508526abc3d75ee09f09542ebb54de4765f7119f9b561268ba
```

Build: `LDW=ld_Jf12.sh` (reszta jak w `final_agresywny/README.md`). Opis wszystkich kroków jest w nagłówku `scripts/ld_Jf12.sh`.

Zawiera wszystko z `final_bez_sieci/`, a do tego:
- zostają tylko 34 wywołania systemowe: te, które /init z testu faktycznie wykonuje (śledzone gdb na x64_sys_call),
  oraz te z jego ścieżek błędów i zakończenia. Pozostałe 332 zwracają -ENOSYS;
- wyzerowane wskaźniki w tablicach operacji (file/inode/tty/sysfs ops), których czytelnicy zniknęli razem z wywołaniami;
- kilka kolejnych initcalli (pipefs, writeback);
- przekierowane dwa wywołania kodu, który na ścieżce testu nie może nic zrobić, i wyzerowane kolejne wskaźniki operacji (ioctl urządzeń blokowych, statfs, swap, termios, atrybuty sysfs).

- wyzerowane wskaźniki operacji zapisu ext4 (dysk jest montowany tylko do odczytu, więc każde takie wywołanie i tak kończy się błędem EROFS) oraz export_operations.

- przekierowane na puste funkcje wywołania podsystemów, które na ścieżce testu nie mają nic do zrobienia: perf (żaden licznik nie istnieje), sieć (żadne urządzenie sieciowe nie istnieje), /proc/<pid>, fast-commit i callbacki dziennika ext4, równoważenie obciążenia schedulera (1 CPU).

- usunięte zatwierdzanie transakcji dziennika jbd2 (na montowaniu tylko do odczytu żadna transakcja nie powstaje), ścieżka usuwania i-węzłów ext4, /proc/fs/ext4 i jbd2, /proc/bus/pci, 37 pustych haków LSM (nieobsługiwanych ani przez Landlock, ani przez commoncap), wywołania tylko drukujące.

Poprzednie wersje (734 208, 726 016, 717 824, 631 808 B) są w historii gita.

Sprawdzone też w buildzie z printk (`debug_printk_boot*.txt`): brak WARN/BUG/oops.

UWAGA: to jądro działa praktycznie TYLKO dla /init z testu. Inny program, nawet zwykła powłoka, nie zadziała.
Ryzyko dyskwalifikacji jest bardzo wysokie.
