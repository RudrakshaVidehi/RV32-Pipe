# Project Status

Snapshot of what is actually finished, verified, and still pending in **RV32-Pipe** as of the latest reports in `docs/results/`.

## Summary

| Area | Status | Evidence |
| --- | --- | --- |
| 15 base datapath & control modules | Implemented & unit-tested | `RV32-Pipe.srcs/sources_1/new/`, `docs/results/xsim-summary.txt` |
| Full RV32I base instruction decoding & execution (excl. CSRs/traps/`FENCE.I`) | Implemented & verified in directed CPU tests | `decoder.sv`, `riscv_cpu_tb.sv` |
| Integrated 5-stage CPU (`riscv_cpu.sv`) | Implemented & verified in simulation | `riscv_cpu_tb.sv` PASS (`2340 ns`) |
| Board wrapper (`top_nexys_a7.sv`) & XDC | Implemented & verified in simulation | `top_nexys_a7_tb.sv` PASS (`2170 ns`) |
| Vivado synthesis (`xc7a100tcsg324-1`) | Completed (3 noncritical warnings noted in `docs/verification.md`) | `docs/results/synthesis_utilization.rpt` |
| Place, route & timing closure (100 MHz) | Completed (`WNS +0.033 ns`, `WHS +0.122 ns`) | `docs/results/timing_summary.rpt`, `docs/results/route_status.rpt` |
| DRC & bitstream generation | Completed (0 errors, 1 `CFGBVS-1` warning) | `docs/results/drc.rpt`, GitHub release bitstream |
| Physical Nexys A7-100T board testing | **Not done** (no JTAG target connected) | `scripts/check_hardware.tcl` reported `NO_JTAG_TARGET` |
| RISC-V compliance suite (`riscv-arch-test`) | **Not done** | Only directed tests exist right now |
| Screenshots in repo | **Not added yet** | Checklist below |

## Known Technical Items to Watch

1. **Tight setup slack (`+0.033 ns`):** Critical path runs from `ex_rs2[4]` through forwarding, `alu_input_mux`, `branch_control`, and `flush` into `id_ex_register` synchronous reset. Any RTL change needs a fresh timing check.
2. **Unit testbench lag:** `alu_tb`, `decoder_tb`, `imm_gen_tb`, `data_memory_tb`, `branch_control_tb`, and `register_file_tb` still only cover the earlier smaller feature subset. Newer instructions and fault cases are currently covered in `riscv_cpu_tb`, not in standalone unit benches.
3. **DRC warning `CFGBVS-1`:** `CFGBVS` and `CONFIG_VOLTAGE` are not set in `nexys_a7.xdc` because they are omitted from the Digilent master XDC.
4. **Unused `branch_ne` port:** `decoder.sv` still drives `branch_ne` and `id_ex_register.sv` carries it, though `riscv_cpu.sv` ties it low because `branch_control.sv` decodes all 6 branch types directly from `funct3`.
5. **Minor outdated comments in `imm_gen.sv`:** Comments on lines 18, 26, 33, and 43 list the earlier smaller instruction subset, though the logic correctly generates all 5 RV32I immediate formats.

## Screenshots Still to Capture

I did not fabricate or add placeholder images. Once captured from Vivado (or from the physical board), place them in `screenshots/` subfolders and link them from `README.md`:

- **Vivado project (`screenshots/vivado_project/`):**
  - `project_summary.png` — Project Summary showing `xc7a100tcsg324-1`, Vivado 2026.1, and `top_nexys_a7`
  - `design_sources_hierarchy.png` — Sources pane showing `top_nexys_a7` → `riscv_cpu` → 15 submodules and `riscv_cpu_tb`
- **RTL schematic (`screenshots/rtl_design/`):**
  - `elaborated_schematic_cpu.png` — Elaborated RTL schematic of `riscv_cpu`
- **Simulation console / waveforms (`screenshots/simulation/` and `screenshots/waveforms/`):**
  - `regression_terminal_output.png` — Output of `python scripts/regression.py` showing 17/17 PASS
  - `cpu_pipeline_hazard_wave.png` — XSim waveform from `build/regression/riscv_cpu_tb/cpu.wdb` zoomed on a forwarding event and a load-use stall
  - `cpu_branch_flush_wave.png` — XSim waveform showing a taken branch asserting `redirect` / `flush` and clearing `valid_out` in `IF/ID` and `ID/EX`
  - `demo_top_wave.png` — XSim waveform from `scripts/demo_wave.tcl` showing `x10 = 55`, `x11 = 56`, `pass = 1`, `halted = 1`
- **Synthesis / implementation (`screenshots/synthesis/`):**
  - `timing_summary_gui.png` — Routed Timing Summary showing `WNS +0.033 ns` and `WHS +0.122 ns`
  - `utilization_summary_gui.png` — Post-route Utilization table
  - `device_floorplan.png` — Placed/routed Artix-7 device view
- **Hardware (after board test):**
  - `nexys_a7_demo_x10_55.jpg` — Photo of the Nexys A7-100T displaying `00000037` with LED15/LED14 lit and `SW[4:0] = 01010`
