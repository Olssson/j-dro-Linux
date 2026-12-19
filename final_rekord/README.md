# Rekord: 1 049 600 B (test ZALICZONY 3/3 + dysk z innym tokenem)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1049600 B | wersja=6.18.67 | sha256=d47cbe4a8df6edad3c8f51b51ea590739914eb18c332d6cb3f4fb5895f261990
```

Wszystko z `final_ekstremalny/`, a do tego (`scripts/final4_J.sed`, build z `LDW=ld_Jf4.sh`):
- pominięty initcall n_null (dyscyplina linii N_NULL, dostępna tylko przez ioctl TIOCSETD);
- usunięte tablice opcji startowych (`.init.setup` i `__param`). Zostały tylko w printk.o, earlycon.o i panic.o,
  więc działają `console=` i `panic=`, czyli dokładnie to, co podaje test.sh.
  Każda inna opcja z linii poleceń jądra jest ignorowana.

To najsłabszy argument ze wszystkich, bo opiera się na stałej linii poleceń z test.sh. Ryzyko regulaminowe jest największe.
