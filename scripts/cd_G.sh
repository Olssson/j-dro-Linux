#!/bin/bash
# cd_G.sh <builddir> <candfile> <dirflagsfile> : sequential greedy on the REAL metric (xz size of
# the whole image, incremental build). candfile lines: "<dir> SET <flags>" (replace that dir's
# flags) or "<dir> ADD <flag>" / "<dir> DEL <flag>". Accepted changes are written to dirflagsfile.
H=$(cd "$(dirname "$0")" && pwd)
B=$1; C=$2; F=$3; L=$B.cdlog
touch "$F"
best=$(DIRFLAGS=$F "$H/expf_G.sh" "$B" | cut -d' ' -f1); echo "START $best" >> $L
while read -r d op rest; do
  [ -z "$d" ] && continue
  cur=$(awk -v d="$d" '$1==d{$1="";sub(/^ /,"");print}' "$F")
  case $op in
    SET) new="$rest";;
    ADD) case " $cur " in *" $rest "*) continue;; esac; new="$cur $rest";;
    DEL) new=$(echo " $cur " | sed "s| $rest | |");;
  esac
  new=$(echo $new)
  [ "$new" = "$cur" ] && continue
  r=$(DIRFLAGS=$F "$H/expf_G.sh" "$B" "GF_$d=$new" | tail -1 | cut -d' ' -f1)
  if [ "$r" != FAIL ] && [ "$r" -lt "$best" ]; then
    echo "ACC $d $op [$rest] $r $((r-best))" >> $L; best=$r
    { grep -v "^$d " "$F"; echo "$d $new"; } > "$F.tmp"; mv "$F.tmp" "$F"
  else echo "rej $d $op [$rest] $r" >> $L; fi
done < "$C"
echo "END $best" >> $L
DIRFLAGS=$F "$H/expf_G.sh" "$B" > /dev/null
