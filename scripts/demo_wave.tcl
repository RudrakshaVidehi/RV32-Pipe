# Board demo on the same ROM and interactive clock controls tested in regression.
set bench /top_nexys_a7_tb
add_wave $bench/CPU_RESETN $bench/BTNC $bench/RUN_MODE $bench/SW $bench/LED
add_wave $bench/dut/fetch_pc $bench/dut/step_pulse $bench/dut/stall
add_wave $bench/dut/wb_write $bench/dut/wb_rd $bench/dut/wb_data
add_wave $bench/dut/register_value $bench/dut/pass $bench/dut/halted $bench/dut/halt_reason
# Pause just after the testbench selects and verifies the displayed result.
run 2000 ns
puts "NEXYS_DEMO x10=[get_value -radix unsigned $bench/dut/register_value] pass=[get_value $bench/dut/pass] halted=[get_value $bench/dut/halted]"
run 65 ns
puts "NEXYS_DEMO x11=[get_value -radix unsigned $bench/dut/register_value]"
