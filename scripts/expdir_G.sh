#!/bin/bash
# expdir_G.sh <builddir> <dir> <flags> : rebuild only <dir>/ with GF_<dir>=<flags>, print proxy
H=$(cd "$(dirname "$0")" && pwd)
S=${SRC:-/tmp/claude-0/s/581983649477/scratchpad/linux-6.18.67}
B=$(realpath -m "$1")
export KBUILD_BUILD_TIMESTAMP="Thu Jan  1 00:00:00 UTC 2026" KBUILD_BUILD_VERSION=1 KBUILD_BUILD_USER=u KBUILD_BUILD_HOST=h
make -s -C "$S" O="$B" -j${JOBS:-2} "$2/" 'CFLAGS_KERNEL=$(GF_$(obj))' "GF_$2=$3" > "$B/expd.log" 2>&1 || { echo FAIL; exit 1; }
python3 "$H/proxy_G.py" "$B" "$2"
