#!/bin/bash
# exp_J.sh <name> "<extra KCFLAGS>" [dirflags file]   (agent J) from-scratch build with the current best
# GC setup (LDJ_PRUNE=1, sha_J.sed, --sort-section=alignment) + extra global flags; logs to agentJ/log.txt
H=$(cd "$(dirname "$0")" && pwd)
W=/tmp/claude-0/s/581983649477/scratchpad/agentJ
cd "$H/.."
export DIRFLAGS=${3:-scripts/dirflags_I.txt} KCFLAGS="$(cat scripts/kcflags_E.txt) $2" JOBS=${JOBS:-4} \
  SRC=/tmp/claude-0/s/581983649477/scratchpad/fresh/linux-6.18.67 ZESTAW=/tmp/claude-0/s/581983649477/scratchpad/zad/zestaw \
  LDJ_EXTRA=${LDJ_EXTRA---sort-section=alignment} LDJ_SED=${LDJ_SED-$H/sha_J.sed} LDJ_PRUNE=${LDJ_PRUNE-1}
B=$W/e_$1
rm -rf "$B"
r=$(scripts/build_J.sh "$B" configs/base.fragment configs/trim1.fragment configs/agentA.fragment configs/agentB.fragment configs/agentC.fragment configs/agentD.fragment | head -1)
echo "$(date +%T) exp $1 [$2] ${3:-} : $r | $($W/x/slack.sh $B 2>/dev/null)" | tee -a $W/log.txt
[ -n "$KEEPB" ] || rm -rf "$B"
