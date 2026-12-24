open_hw_manager
connect_hw_server
set targets [get_hw_targets -quiet]
foreach target $targets {
    current_hw_target $target
    open_hw_target
    foreach device [get_hw_devices -quiet] { puts "JTAG_DEVICE=$device" }
    close_hw_target
}
if {[llength $targets] == 0} { puts "NO_JTAG_TARGET" }
disconnect_hw_server
close_hw_manager
