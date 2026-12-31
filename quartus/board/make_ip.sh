#!/usr/bin/env bash
# Create the three vendor IP variants. The generated files are not in the repository.
set -e
cd "$(dirname "$0")"; mkdir -p ip
B=${QUARTUS_SOPC:-/c/altera_pro/26.1/quartus/sopc_builder/bin}
mk(){ n=$1; c=$2; shift 2; "$B/ip-deploy" --component-name=$c --output-name=$n --output-directory=ip \
  --family="Agilex 3" --part=A3CY100BM16AE7S "$@"; }
mk rrip altera_s10_user_rst_clkgate
mk pll150 altera_iopll --component-parameter=gui_reference_clock_frequency=25.0 \
  --component-parameter=gui_number_of_clocks=1 --component-parameter=gui_output_clock_frequency0=150.0 \
  --component-parameter=gui_use_locked=1
mk issp altera_in_system_sources_probes --component-parameter=gui_use_auto_index=true \
  --component-parameter=instance_id=UDC --component-parameter=probe_width=101 \
  --component-parameter=source_width=1 --component-parameter=create_source_clock=true \
  --component-parameter=create_source_clock_enable=false
