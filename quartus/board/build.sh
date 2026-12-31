#!/usr/bin/env bash
# Full board build: quartus/board/output_files/cordic.sof. Does not program anything.
set -e
cd "$(dirname "$0")"; L=../../build; mkdir -p $L
[ -f ip/pll150.ip ] || bash make_ip.sh
PATH="$PATH:${QUARTUS_BIN:-/c/altera_pro/26.1/quartus/bin64}"
quartus_ipgenerate cordic -c cordic --generate_project_ip_files --synthesis=verilog > $L/board_ip.log 2>&1
for t in syn fit sta asm; do quartus_$t cordic -c cordic > $L/board_$t.log 2>&1; done
