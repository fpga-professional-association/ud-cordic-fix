# Read before the IP files, so the PLL's SDC finds its reference clock defined.
create_clock -name CLK_25M_C -period 40.000 [get_ports CLK_25M_C]

# JTAG: 24 MHz is the fastest TCK of the common USB cables. Delays leave margin
# for the cable and the board; they are generic, not measured on this board.
create_clock -name altera_reserved_tck -period 41.667 [get_ports altera_reserved_tck]
set_clock_groups -asynchronous -group [get_clocks altera_reserved_tck]
set_input_delay  -clock altera_reserved_tck -clock_fall 3 [get_ports {altera_reserved_tdi altera_reserved_tms}]
set_output_delay -clock altera_reserved_tck -clock_fall 3 [get_ports altera_reserved_tdo]

derive_clock_uncertainty

# LED1 is a slow indicator.
set_false_path -to [get_ports LED1]
