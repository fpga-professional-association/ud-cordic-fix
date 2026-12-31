create_clock -name clk -period 2.500 [get_ports clk]
derive_clock_uncertainty
# Virtual pins, not board I/O. The path from pin to wrapper register is not measured.
set_false_path -from [get_ports {x[*] y[*] theta[*]}]
set_false_path -to   [get_ports {xo[*] yo[*]}]
