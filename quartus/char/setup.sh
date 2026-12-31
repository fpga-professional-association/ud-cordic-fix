#!/usr/bin/env bash
# setup.sh <design 0..4, see rtl/char_wrap.v>: synthesise one rotator into build/char_<design>
set -e
D=$1; R=$(cd "$(dirname "$0")/../.." && pwd); W=$R/build/char_$D
mkdir -p "$W"; cd "$W"
echo 'PROJECT_REVISION = "char"' > char.qpf
cat > char.qsf <<Q
set_global_assignment -name FAMILY "Agilex 3"
set_global_assignment -name DEVICE A3CY100BM16AE7S
set_global_assignment -name TOP_LEVEL_ENTITY char_wrap
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name MIN_CORE_JUNCTION_TEMP 0
set_global_assignment -name MAX_CORE_JUNCTION_TEMP 100
set_global_assignment -name PWRMGT_VOLTAGE_OUTPUT_FORMAT "LINEAR FORMAT"
set_global_assignment -name PWRMGT_LINEAR_FORMAT_N "-12"
set_global_assignment -name VERILOG_FILE ../../rtl/char_wrap.v
set_global_assignment -name VERILOG_FILE ../../rtl/ud_cordic.v
set_global_assignment -name VERILOG_FILE ../../rtl/ud_stage.v
set_global_assignment -name VERILOG_FILE ../../rtl/ud_stage_merged.v
set_global_assignment -name VERILOG_FILE ../../rtl/conv_cordic.v
set_global_assignment -name VERILOG_FILE ../../rtl/trivial_rot.v
set_global_assignment -name SDC_FILE ../../quartus/char/char.sdc
set_global_assignment -name AUTO_DSP_RECOGNITION OFF
set_global_assignment -name AUTO_SHIFT_REGISTER_RECOGNITION OFF
set_global_assignment -name NUM_PARALLEL_PROCESSORS 4
set_parameter -name DESIGN $D
set_instance_assignment -name VIRTUAL_PIN ON -to x[*]
set_instance_assignment -name VIRTUAL_PIN ON -to y[*]
set_instance_assignment -name VIRTUAL_PIN ON -to theta[*]
set_instance_assignment -name VIRTUAL_PIN ON -to xo[*]
set_instance_assignment -name VIRTUAL_PIN ON -to yo[*]
Q
quartus_syn char -c char > syn.log 2>&1 || { grep -E "^Error" syn.log | head; exit 1; }
