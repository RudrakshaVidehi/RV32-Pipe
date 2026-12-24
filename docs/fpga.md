# Nexys A7-100T demonstration

The board top is `top_nexys_a7` for the `xc7a100tcsg324-1`. The constraints cover the used 100 MHz clock, reset, buttons, switches, LEDs and active-low seven-segment display. The `RUN_MODE` port is wired to physical SW15. [Digilent Nexys A7-100T master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-A7-100T-Master.xdc)

1. Connect the Nexys A7-100T to the PC using its USB-JTAG port and turn on the board.
2. In Vivado open **Hardware Manager → Open Target → Auto Connect**. Check that the device is an XC7A100T.
3. Select **Program Device** and use `build/fpga/top_nexys_a7.bit` from a local build or download it from [the project release](https://github.com/RudrakshaVidehi/RV32-Pipe/releases/latest). This programs volatile FPGA configuration, which clears at power-off.
4. Set SW15 low. Press the red CPU reset button or press and hold BTNU briefly. Press BTNC once per pipeline clock while SW15 is low. Holding BTNC generates one step.
5. Set SW15 high to run to the demo breakpoint. LED15 and LED14 should both light for pass and halt. LEDs 13–11 should read binary `011` (EBREAK).
6. Select x10 using switches SW4–SW0 = `01010`. The display should read `00000037` (55). Select x11 with `01011` to see `00000038` (56). x31 should show `00000001`.

LED10 shows the synchronized run switch, LED9 reflects a load-use stall, LED8 reflects reset, and LED7–LED0 show the low byte of the fetch PC. A stall can be visible during single stepping. The final displayed PC can be ahead of the terminating instruction because younger instructions have been fetched. After a halt, the board keeps the clock enable asserted so the older results can finish writing back.

`programs/demo.S` documents the program and `programs/demo.mem` is the ROM image actually used during build. The board testbench runs the same image, checks both result registers and verifies that a short button pulse is filtered.


## Simulate the board demo

Run these PowerShell commands from the repository root. Set `VIVADO_BIN` as shown in the README first.

```powershell
python scripts/regression.py top_nexys_a7_tb
$demoTcl = (Resolve-Path scripts/demo_wave.tcl).Path.Replace([char]92, [char]47)
Push-Location build/regression/top_nexys_a7_tb
try {
    & "$env:VIVADO_BIN/xsim.bat" top_nexys_a7_tb -gui -tclbatch $demoTcl
} finally {
    Pop-Location
}
```

XSim pauses after showing x10=55 and x11=56 in the Tcl Console. The waveform shows the PC, writeback data, register selection and pass/halt status.
