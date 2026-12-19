# Wariant agresywny: 1 078 272 B (test ZALICZONY 3/3 + dysk z innym tokenem)

```
wyzwanie-jadro | test=ZALICZONY | rozmiar=1078272 B | wersja=6.18.67 | sha256=132cb5142deeabe54d4b351d22f091aa22be35d5144524e00e6df3feb00cc999
```

To, co w `final/` (GC linkera), a do tego trzy kroki przy linkowaniu, które przepisują KOPIE plików .o w katalogu budowania.
Źródła jądra pozostają nietknięte.
1. `prune_J.py`/`gcfix_J.py`: z tablic `__ex_table`, `.altinstructions`, `.static_call_sites` i `runtime_*` usuwane są wpisy
   wskazujące na martwy kod. Linkowanie jest powtarzane aż do punktu stałego (tak jak LD_DEAD_CODE_DATA_ELIMINATION z SHF_LINK_ORDER).
2. `final_J.sed`:
   - `.altinstr_replacement`/`.altinstr_aux` bez KEEP;
   - pominięty initcall wyboru wariantu SHA-256 (qemu64 nie ma SHA-NI/AVX2), po czym linker usuwa cały kod sha256;
   - SORT_BY_ALIGNMENT dla .data.
3. `icf_J.py`: zachowawcze scalanie identycznych funkcji (Identical Code Folding), tylko gdy są wywoływane bezpośrednio (call/jmp).

Build (cwd = repo):
```
LDW=ld_Jf.sh DIRFLAGS=scripts/dirflags_I.txt KCFLAGS="$(cat scripts/kcflags_E.txt)" JOBS=4 SRC=... ZESTAW=... \
scripts/build_J.sh build configs/base.fragment configs/trim1.fragment configs/agentA.fragment configs/agentB.fragment configs/agentC.fragment configs/agentD.fragment
```
Ryzyko regulaminowe większe niż w `final/`: zmieniane są pliki pośrednie budowania i pominięty jest jeden initcall.
