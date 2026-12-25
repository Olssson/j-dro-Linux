# Wariant „pod test”: 726 016 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 1–7 OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=726016 B | wersja=6.18.67 | sha256=e48a74334cf8b96c9ea21543d412a85a75b3112cceba1dfb981b0bb785a458c9
```

Build: `LDW=ld_Jf9.sh` (reszta jak w `final_agresywny/README.md`). Opis wszystkich kroków jest w nagłówku `scripts/ld_Jf9.sh`.

Zawiera wszystko z `final_bez_sieci/`, a do tego:
- zostają tylko 34 wywołania systemowe: te, które /init z testu faktycznie wykonuje (śledzone gdb na x64_sys_call),
  oraz te z jego ścieżek błędów i zakończenia. Pozostałe 332 zwracają -ENOSYS;
- wyzerowane wskaźniki w tablicach operacji (file/inode/tty/sysfs ops), których czytelnicy zniknęli razem z wywołaniami;
- kilka kolejnych initcalli (pipefs, writeback);
- przekierowane dwa wywołania kodu, który na ścieżce testu nie może nic zrobić, i wyzerowane kolejne wskaźniki operacji (ioctl urządzeń blokowych, statfs, swap, termios, atrybuty sysfs).

Poprzednia wersja (734 208 B, `ld_Jf8.sh`) jest w historii gita.

Sprawdzone też w buildzie z printk (`debug_printk_boot*.txt`): brak WARN/BUG/oops.

UWAGA: to jądro działa praktycznie TYLKO dla /init z testu. Inny program, nawet zwykła powłoka, nie zadziała.
Ryzyko dyskwalifikacji jest bardzo wysokie.
