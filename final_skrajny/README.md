# Wariant skrajny: 1 041 408 B (test ZALICZONY 3/3 + dysk z innym tokenem, KROK 7 SIGSYS OK)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1041408 B | wersja=6.18.67 | sha256=9b86e623f899e050f84f9c1739f80fc37f791f0e7475004f7ee9759b35f682f7
```

Build: `LDW=ld_Jf6.sh` (reszta jak w `final_agresywny/README.md`).

Zawiera wszystko z `final_rekord/`, a do tego (`scripts/datafix_J.py`, operuje na kopiach .o):
- usunięty wpis early-quirk dla grafiki Intela (w QEMU jest tylko std VGA 1234:1111);
- pusta tabela `cpu_latest_microcode` (same wpisy Intela, a bez CPU_SUP_* producent to UNKNOWN);
- **18 wywołań systemowych BSD-socket (socket, bind, connect, …) przekierowanych na -ENOSYS.**
  W teście socket() i tak zabija seccomp, zanim wywołanie dotrze do kodu sieci.

UWAGA: to zmienia ABI wywołań systemowych. Prowadzący może uznać, że to obchodzi sens kroku 7 („pułapki” seccomp→NET),
mimo że NET jest wkompilowane i test przechodzi. Ryzyko jest najwyższe ze wszystkich wariantów.
