#!/usr/bin/env bash
# Rebuild the reference data and simulate. Needs Python with numpy, and Icarus Verilog.
# Four runs go in parallel: normal, merged-stage variants, restart, and fault
# injection, which must fail.
set -e
cd "$(dirname "$0")"
PATH="$PATH:${IVERILOG_BIN:-$HOME/miniforge3/Library/bin}"
${PYTHON:-python} model/cordic_model.py > /dev/null
mkdir -p build
iverilog -g2005-sv -Wall -Wno-timescale -I rtl -o build/tb.vvp tb/tb_selftest.v rtl/*.v
iverilog -g2005-sv -Wall -Wno-timescale -Ptb_selftest.VARIANTS=1 -I rtl -o build/tbv.vvp tb/tb_selftest.v rtl/*.v
vvp -n build/tbv.vvp > build/variants.log & V=$!
vvp -n build/tb.vvp > build/sim.log & A=$!
vvp -n build/tb.vvp +restart > build/restart.log & R=$!
vvp -n build/tb.vvp +corrupt > build/fault.log & F=$!
a=0; v=0; r=0; f=0
wait $V || v=$?
wait $A || a=$?
wait $R || r=$?
wait $F || f=$?
for t in sim variants restart fault; do echo "--- $t"; cat build/$t.log; done
[ $a = 0 ] && [ $v = 0 ] && [ $r = 0 ] && [ $f != 0 ]
grep -q '^PASS' build/sim.log && grep -q '^PASS' build/variants.log && grep -q '^PASS' build/restart.log && grep -q '^FAIL' build/fault.log
echo "ALL CHECKS OK (the fault run is expected to fail)"
