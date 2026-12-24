# Run with Vivado in batch mode from any directory.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file join $root build fpga]
file mkdir $out
set_param general.maxThreads 2
read_verilog -sv [lsort [glob -directory [file join $root RV32-Pipe.srcs sources_1 new] *.sv]]
read_xdc [list [file join $root RV32-Pipe.srcs constrs_1 new nexys_a7.xdc]]
# Resolve the ROM image relative to the working directory during synthesis.
file copy -force [file join $root programs demo.mem] [file join $out demo.mem]
cd $out
synth_design -top top_nexys_a7 -part xc7a100tcsg324-1
report_utilization -file [file join $out synthesis_utilization.rpt]
opt_design
place_design
route_design
report_route_status -file [file join $out route_status.rpt]
report_utilization -file [file join $out utilization.rpt]
report_timing_summary -report_unconstrained -file [file join $out timing_summary.rpt]
report_timing -delay_type max -max_paths 5 -file [file join $out critical_paths.rpt]
report_drc -file [file join $out drc.rpt]
write_checkpoint -force [file join $out top_nexys_a7_routed.dcp]
set setup_slack [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set hold_slack [get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]
puts "FPGA_TIMING setup_slack_ns=$setup_slack hold_slack_ns=$hold_slack"
if {$setup_slack eq "" || $hold_slack eq "" || $setup_slack < 0 || $hold_slack < 0} {
    error "Timing closure failed. See timing_summary.rpt."
}
write_bitstream -force [file join $out top_nexys_a7.bit]
puts "FPGA_BUILD_OK"
