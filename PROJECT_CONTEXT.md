# Project context

The objective is a working educational RV32I pipeline with reproducible checks and a Nexys A7-100T demo. The original 15 modules and their original project paths remain. `riscv_cpu.sv` connects them and `top_nexys_a7.sv` adds the clock enables, controls and display. The old fixed ROM remains available for the original instruction memory test.

- Original audit: [docs/audit.md](docs/audit.md).
- Current architecture: [docs/architecture.md](docs/architecture.md).
- Commands: `python scripts/regression.py` and `& "$env:VIVADO_BIN/vivado.bat" -mode batch -nojournal -nolog -source scripts/build_fpga.tcl`.
- Results and known gaps: [docs/verification.md](docs/verification.md).
- Board bring-up: [docs/fpga.md](docs/fpga.md).

Hardware validation requires a connected Nexys A7-100T. The required physical checks are programming through JTAG, verifying reset and single-step operation, and reading the demo result from LEDs and the seven-segment display.
