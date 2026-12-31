# Read the self-test result over JTAG. Run after the board has been programmed:
#   quartus_stp -t read_result.tcl
set hw [lindex [get_hardware_names] 0]
set dev [lindex [get_device_names -hardware_name $hw] 0]
start_insystem_source_probe -hardware_name $hw -device_name $dev
write_source_data -instance_index 0 -value 1
after 1
write_source_data -instance_index 0 -value 0   ;# the falling edge restarts the test
after 50
set p [read_probe_data -instance_index 0]
end_insystem_source_probe
foreach {name hi lo} {locked 100 100 done 99 99 pass 98 96 sig_conv 95 64 sig_fix 63 32 sig_ud 31 0} {
    puts [format "%-9s %s" $name [string range $p [expr {100 - $hi}] [expr {100 - $lo}]]]
}
