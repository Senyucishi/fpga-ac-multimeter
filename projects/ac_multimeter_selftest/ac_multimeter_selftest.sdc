create_clock -name clock_50 -period 20.000 [get_ports {clock_50}]

set_false_path -from [get_ports {key[*] sw[*]}]
set_false_path -to [get_ports {hex0[*] hex1[*] hex2[*] hex3[*] hex4[*] hex5[*] ledr[*]}]
