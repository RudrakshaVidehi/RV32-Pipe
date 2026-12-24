# Verification report

Vivado and XSim 2026.1 were used for the `xc7a100tcsg324-1` target. The original XPR re-opened with this device, `top_nexys_a7` as design top, `riscv_cpu_tb` as simulation top, and with the XDC and demo ROM recognized as XDC and Memory File inputs.

## Simulation

The final regression passed all 17 testbenches with no compile, elaboration or simulation warnings reported in the per-bench logs. The original 15 module tests passed following repair of the Markdown fences and updates for the extended interfaces. The CPU and board tests ran separately.

| Test | Observed result |
| --- | --- |
| Integer and immediate ALU instructions, LUI, AUIPC, FENCE and x0 | All specified register values matched, including signed and unsigned comparisons, negative immediates and arithmetic shifts. |
| Memory widths and forwarding | Byte/halfword signs, masks and full-word reads matched. Three genuine load-use cases stalled once each. Immediate bits and x0 generated no false stalls. |
| Control flow | Both outcomes for all six branches matched. Wrong-path stores and register writes did not commit. JAL and JALR link values and odd JALR input masking matched. |
| Clock enable and reset | Pausing held PC and writeback count. Warm reset cleared CPU state and retained data RAM. |
| Faults | Illegal opcode, ECALL, EBREAK, misaligned data store, out-of-range data read, misaligned jump and out-of-range instruction fetch produced the expected halt PC and reason. |
| Nexys A7 demo and input timing | A short button impulse was filtered. Holding the button advanced one clock. The ROM produced x10=55, x11=56 and the pass and halt LEDs. Button reset cleared status. |

See [regression summary](results/xsim-summary.txt) and [CPU waveform database](https://github.com/RudrakshaVidehi/RV32-Pipe/releases/latest). For the pipeline, expand `riscv_cpu_tb/dut` in the XSim scope. Add `fetch_pc`, `fetch_instruction`, `id_instruction`, `ex_instruction`, `mem_instruction`, `wb_instruction` and the corresponding validity signals. Inspect `forward_a`, `forward_b`, `alu_a`, `alu_b`, `alu_result`, `stall`, `flush`, `branch_taken`, `mem_load`, `mem_store`, `mem_address`, `mem_write_data`, `mem_read_data`, `wb_write`, `wb_rd` and `wb_data` to trace a dependency. Invalid stage entries are bubbles.

These are directed tests, including mixed programs. Full architectural certification and physical board observations remain outside this simulation evidence.

## FPGA implementation

Digilent’s official Nexys A7-100T master constraints matched all 42 used pin mappings, including physical SW15 as RUN_MODE. Synthesis, optimization, placement, routing and bitstream generation completed successfully. The routed design met the 10.000 ns system-clock constraint with zero failing setup, hold or pulse-width endpoints and zero unconstrained internal endpoints.

| Post-route metric | Observed |
| --- | ---: |
| Slice lookup tables (LUTs) | 1,577 / 63,400 (2.49%) |
| Slice registers | 1,446 / 126,800 (1.14%) |
| Block RAM tiles | 0 / 135 |
| Digital signal processing blocks (DSPs) | 0 / 240 |
| Worst setup slack | +0.033 ns |
| Worst hold slack | +0.122 ns |
| Worst pulse-width slack | +3.750 ns |

The critical setup path ran from an EX source-register index flop back to an ID/EX synchronous clear through forwarding and control logic. Its data path was 9.483 ns, including 6.963 ns in routing. The setup margin is small, so rerun implementation after RTL or constraint changes.

Vivado reported three noncritical synthesis warnings, including the intentionally inactive decimal-point output driven high. The post-route design-rule check reported one noncritical warning, CFGBVS-1, for unspecified configuration-bank voltage properties. These properties are absent from the Digilent master XDC and were left unset pending a verified board-level configuration reference. Bitstream generation completed with zero DRC errors. Asynchronous board inputs and human-facing LED/display outputs have explicit timing exceptions. See the full reports for both constrained and unconstrained paths.

- [Programming bitstream](https://github.com/RudrakshaVidehi/RV32-Pipe/releases/latest)
- [Synthesis utilization](results/synthesis_utilization.rpt)
- [Routed utilization](results/utilization.rpt)
- [Timing summary](results/timing_summary.rpt)
- [Critical paths](results/critical_paths.rpt)
- [Route status](results/route_status.rpt)
- [Design-rule check](results/drc.rpt)

## Physical validation

Vivado Hardware Manager started successfully and reported no connected JTAG target. The board was therefore not programmed or observed in hardware. Follow [the board demonstration](fpga.md) for those final checks.
