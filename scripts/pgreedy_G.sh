#!/bin/bash
# pgreedy_G.sh <builddir> <queuefile> : per-directory greedy over scripts/cands_G.txt using the
# shift-invariant proxy (expdir_G.sh). Takes dirs from a shared queue file (flock). Logs to <builddir>.plog
H=$(cd "$(dirname "$0")" && pwd)
B=$1; Q=$2; L=$B.plog; TH=${TH:-8}
while :; do
  d=$(flock "$Q" sh -c 'l=$(head -1 "$0"); sed -i 1d "$0"; echo "$l"' "$Q")
  [ -z "$d" ] && break
  cur=""
  best=$("$H/expdir_G.sh" "$B" "$d" "" | cut -d' ' -f1)
  echo "BASE $d $best" >> $L; b0=$best
  while IFS= read -r f; do
    r=$("$H/expdir_G.sh" "$B" "$d" "$cur $f" | cut -d' ' -f1)
    if [ "$r" != FAIL ] && [ $r -lt $((best-TH)) ]; then
      echo "ACC $d [$f] $r $((r-best))" >> $L; best=$r; cur="$cur $f"
    else echo "rej $d [$f] $r" >> $L; fi
  done < "$H/cands_G.txt"
  echo "DONE $d $((best-b0)) flags=[$cur]" >> $L
  "$H/expdir_G.sh" "$B" "$d" "" > /dev/null
done
