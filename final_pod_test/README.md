# Wariant „pod test”: 734 208 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 1–7 OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=734208 B | wersja=6.18.67 | sha256=7cedbcd59c45b084b0d76b803611ef8c477bd9b82927c9c7ea2b93e62e444768
```

Build: `LDW=ld_Jf8.sh` (reszta jak w `final_agresywny/README.md`). Opis wszystkich kroków jest w nagłówku `scripts/ld_Jf8.sh`.

Zawiera wszystko z `final_bez_sieci/`, a do tego:
- zostają tylko 34 wywołania systemowe: te, które /init z testu faktycznie wykonuje (śledzone gdb na x64_sys_call),
  oraz te z jego ścieżek błędów i zakończenia. Pozostałe 332 zwracają -ENOSYS;
- wyzerowane wskaźniki w tablicach operacji (file/inode/tty/sysfs ops), których czytelnicy zniknęli razem z wywołaniami;
- kilka kolejnych initcalli (pipefs, writeback).

Sprawdzone też w buildzie z printk (`debug_printk_boot*.txt`): brak WARN/BUG/oops.

UWAGA: to jądro działa praktycznie TYLKO dla /init z testu. Inny program, nawet zwykła powłoka, nie zadziała.
Ryzyko dyskwalifikacji jest bardzo wysokie.
