create_clock -name clock_50 -period 20.000 [get_ports {clock_50}]

# Buttons and EOC are synchronized in RTL. ADC data is held by OE
# and is captured 25 FPGA cycles after OE is asserted.
set_false_path -from [get_ports {key[*] adc_v_eoc adc_i_eoc adc_v_data[*] adc_i_data[*]}]

# The panel outputs are read by the user.
set_false_path -to [get_ports {hex0[*] hex1[*] hex2[*] hex3[*] hex4[*] hex5[*] ledr[*]}]
