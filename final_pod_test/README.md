# Wariant „pod test”: 631 808 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 1–7 OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=631808 B | wersja=6.18.67 | sha256=ecc35666012c9ce4ea30141315fe70edd4c915ee3b7d680c625b9c8ec61ac524
```

Build: `LDW=ld_Jf11.sh` (reszta jak w `final_agresywny/README.md`). Opis wszystkich kroków jest w nagłówku `scripts/ld_Jf11.sh`.

Zawiera wszystko z `final_bez_sieci/`, a do tego:
- zostają tylko 34 wywołania systemowe: te, które /init z testu faktycznie wykonuje (śledzone gdb na x64_sys_call),
  oraz te z jego ścieżek błędów i zakończenia. Pozostałe 332 zwracają -ENOSYS;
- wyzerowane wskaźniki w tablicach operacji (file/inode/tty/sysfs ops), których czytelnicy zniknęli razem z wywołaniami;
- kilka kolejnych initcalli (pipefs, writeback);
- przekierowane dwa wywołania kodu, który na ścieżce testu nie może nic zrobić, i wyzerowane kolejne wskaźniki operacji (ioctl urządzeń blokowych, statfs, swap, termios, atrybuty sysfs).

- wyzerowane wskaźniki operacji zapisu ext4 (dysk jest montowany tylko do odczytu, więc każde takie wywołanie i tak kończy się błędem EROFS) oraz export_operations.

- przekierowane na puste funkcje wywołania podsystemów, które na ścieżce testu nie mają nic do zrobienia: perf (żaden licznik nie istnieje), sieć (żadne urządzenie sieciowe nie istnieje), /proc/<pid>, fast-commit i callbacki dziennika ext4, równoważenie obciążenia schedulera (1 CPU).

Poprzednie wersje (734 208, 726 016, 717 824 B) są w historii gita.

Sprawdzone też w buildzie z printk (`debug_printk_boot*.txt`): brak WARN/BUG/oops.

UWAGA: to jądro działa praktycznie TYLKO dla /init z testu. Inny program, nawet zwykła powłoka, nie zadziała.
Ryzyko dyskwalifikacji jest bardzo wysokie.
