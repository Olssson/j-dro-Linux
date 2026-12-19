#!/bin/bash
# experiment wrapper (agent J): ld_Jf6.sh settings with LDJ_SED taken from $LDJ_SEDX
H=$(cd "$(dirname "$0")" && pwd)
export LDJ_PCIDEV=8086:1237,8086:7000,8086:7010,8086:7113,1234:1111,8086:100e,1af4:1001 LDJ_PRUNE=1 LDJ_ICF=1 LDJ_SED="${LDJ_SEDX:-$H/final6_J.sed}" LDJ_DATAFIX=1 LDJ_NONET=${LDJ_NONET-1} LDJ_EXTRA=${LDJ_EXTRA-} LDJ_R= LDJ_LLD=
exec "$H/ld_J.sh" "$@"
