#!/bin/bash
# greedy_G.sh <builddir> <dir>... : per-directory greedy flag search (first-improvement)
# over scripts/cands_G.txt; other dirs stay at baseline. Logs to <builddir>.log
H=$(cd "$(dirname "$0")" && pwd)
B=$1; shift
L=$B.log
export KBUILD_BUILD_TIMESTAMP="Thu Jan  1 00:00:00 UTC 2026" KBUILD_BUILD_VERSION=1 KBUILD_BUILD_USER=u KBUILD_BUILD_HOST=h
TH=${TH:-12}
for d in "$@"; do
  cur=""
  best=$("$H/exp_G.sh" "$B" | cut -d' ' -f1)
  echo "BASE $d $best" >> $L
  while IFS= read -r f; do
    r=$("$H/exp_G.sh" "$B" "GF_$d=$cur $f" | tail -1 | cut -d' ' -f1)
    if [ "$r" != FAIL ] && [ $r -lt $((best-TH)) ]; then
      echo "ACC $d [$f] $r $((r-best))" >> $L; best=$r; cur="$cur $f"
    else echo "rej $d [$f] $r" >> $L; fi
  done < "$H/cands_G.txt"
  echo "DONE $d best=$best flags=[$cur]" >> $L
done
"$H/exp_G.sh" "$B" > /dev/null
