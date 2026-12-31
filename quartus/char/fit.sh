#!/usr/bin/env bash
# fit.sh <design> <seed>: place, route and time one seed in its own copy of the project
set -e
D=$1; S=$2; R=$(cd "$(dirname "$0")/../.." && pwd); W=$R/build/char_${D}_s$S
# Finished seeds are kept; delete build/char_<d>_s<s> to redo one.
if grep -q "0 errors" "$W/sta.log" 2>/dev/null; then echo "already done"; exit 0; fi
rm -rf "$W"; cp -r "$R/build/char_$D" "$W"; cd "$W"
echo "set_global_assignment -name SEED $S" >> char.qsf
quartus_fit char -c char > fit.log 2>&1 || { grep -E "^Error" fit.log | head; exit 1; }
quartus_sta char -c char > sta.log 2>&1 || { grep -E "^Error" sta.log | head; exit 1; }
