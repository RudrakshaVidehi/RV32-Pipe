# Verification Report

Vivado and XSim 2026.1 were used targeting `xc7a100tcsg324-1`. The project [`RV32-Pipe.xpr`](../RV32-Pipe.xpr) opens with `top_nexys_a7` as design top, `riscv_cpu_tb` as simulation top, and recognizes `nexys_a7.xdc` and `programs/demo.mem` in the project file sets.

## Simulation Results (17/17 Passing)

Running `python scripts/regression.py` compiled, elaborated, and simulated all 17 testbenches with **zero warnings or errors** in `compile.txt`, `elaborate.txt`, and `simulate.txt`. Summary log: [`results/xsim-summary.txt`](results/xsim-summary.txt).

| Testbench | `$finish` time | Cases verified | Untested / unit-vs-CPU gap | Result |
| --- | ---: | --- | --- | --- |
| `pc_tb` | `56 ns` | Reset, `+4` increment, hold (`pc_enable=0`), branch target load, increment after target | Simultaneous `reset` + `pc_enable` | PASS |
| `instruction_memory_tb` | `80 ns` | Fixed 7-instruction demo ROM (`USE_IMAGE=0`), default NOP | Image mode (`USE_IMAGE=1`) covered by `riscv_cpu_tb` / `top_nexys_a7_tb` | PASS |
| `register_file_tb` | `32 ns` | Write/read `x1` & `x2`, `x0` reads `0` | Sync `reset` clearing regs and `debug_addr`/`debug_data` (covered in `riscv_cpu_tb` / `top_nexys_a7_tb`) | PASS |
| `decoder_tb` | `120 ns` | `ADD`, `SUB`, `AND`, `ADDI`, `LW`, `SW`, `BEQ`, `BNE`, `JAL`, bad branch/LW `funct3`, unsupported opcode | Shifts, `SLTU`/`SLTI`/`SLTIU`, `LB`/`LH`/`LBU`/`LHU`, `SB`/`SH`, `BLT`/`BGE`/`BLTU`/`BGEU`, `JALR`, `LUI`/`AUIPC`, `FENCE`/`ECALL`/`EBREAK` (covered in `riscv_cpu_tb`) | PASS |
| `imm_gen_tb` | `70 ns` | I (+/−), S, B (+/−), J (+), default opcode | Negative J-type offset, `JALR`, U-type (`LUI`/`AUIPC` covered in `riscv_cpu_tb`) | PASS |
| `alu_tb` | `120 ns` | `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLT` (signed & wraparound) | `SLTU`, `SLL`, `SRL`, `SRA`, unused control codes (4 ops covered in `riscv_cpu_tb`) | PASS |
| `data_memory_tb` | `62 ns` | Word write/read, separate addresses, read disabled, unaligned word write/read | Byte/halfword lanes, sign/zero extension, out-of-range `access_fault` (covered in `riscv_cpu_tb`) | PASS |
| `if_id_register_tb` | `46 ns` | Reset, transfer, hold, flush, second reset | `flush` while `enable=0` | PASS |
| `id_ex_register_tb` | `46 ns` | Reset, transfer, hold, flush, second reset | `flush` while `enable=0` | PASS |
| `ex_mem_register_tb` | `46 ns` | Reset, transfer, hold, flush, second reset | `flush` while `enable=0` | PASS |
| `mem_wb_register_tb` | `46 ns` | Reset, transfer, hold, flush, second reset | `flush` while `enable=0` | PASS |
| `hazard_detection_tb` | `70 ns` | No load, `rs1` match, `rs2` match, no match, `x0` load, both match, unused `rs2` no stall | Unused `rs1` | PASS |
| `forwarding_unit_tb` | `90 ns` | None, EX/MEM `rs1`/`rs2`, MEM/WB `rs1`/`rs2`, priority, `x0` blocked, EX/MEM load blocked, MEM/WB load allowed | — | PASS |
| `alu_input_mux_tb` | `80 ns` | Reg data, EX/MEM A/B, MEM/WB A/B, immediate, fwd A + imm B, return to reg data | `alu_src=1` with `forward_b!=0` (store data forwarding covered in `riscv_cpu_tb`) | PASS |
| `branch_control_tb` | `70 ns` | No branch, `BEQ`/`BNE` equal & not equal, zero operands, branch disabled | `BLT`, `BGE`, `BLTU`, `BGEU` (covered in `riscv_cpu_tb`) | PASS |
| `riscv_cpu_tb` | `2340 ns` | See breakdown below | Directed tests only; no random/fuzz or `riscv-arch-test` | PASS |
| `top_nexys_a7_tb` | `2170 ns` | Pause at PC=0, short `BTNC` pulse filtered, hold = 1 step, `demo.mem` (`x10=55`, `x11=56`, pass/halt/reason LEDs), `BTNU` reset | 7-segment anode/cathode waveform not asserted in TB; `DEBOUNCE_CYCLES` overridden to `3` | PASS |

### What `riscv_cpu_tb` Tests

1. **ALU, immediates, upper immediates, `FENCE`, `x0`:** `ADDI` to `x0` ignored, all 10 R-type ops, all 9 I-type ALU/shift ops (signed/unsigned compares, negative immediates, arithmetic shifts), `LUI`, `AUIPC`, back-to-back double dependency (`x23` → `x23` → `x24`), `FENCE`, `EBREAK`.
2. **Memory widths, forwarding, load-use stalls:** Forwarded `SW` data, `SB`/`SH`/`LB`/`LBU`/`LH`/`LHU`/`LW`, exact stall count (`3`: load-to-ALU, load-to-store, load-to-branch), zero false stalls for `ADDI` immediate bits overlapping `rs2` and `LW x0`.
3. **Control flow & `step_enable`:** Taken and not-taken cases for all 6 branches (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`) verifying wrong-path `ADDI` and `SW` do not commit, `JAL` & `JALR` link values + forwarding, odd `JALR` target bit-0 clearing, pausing via `step_enable = 0`, exact redirect count (`8`).
4. **Warm reset & faults:** Misaligned `SW` (reason `5`, younger `ADDI` annulled, older RAM preserved across warm reset), out-of-range `LW` at byte `1024` (reason `5`), misaligned `JAL` target (reason `4`, `rd` not written), aligned `JAL` to unmapped ROM byte `512` (`x1 = 4` commits, fault at `PC = 512` reason `4`), illegal `32'hffffffff` (reason `1`), and `ECALL` (reason `2`).

### Inspecting Pipeline Waveforms

After running `python scripts/regression.py riscv_cpu_tb`, open `build/regression/riscv_cpu_tb/cpu.wdb` in Vivado and expand `/riscv_cpu_tb/dut`. Useful signals:
- Stage tracking: `fetch_pc`, `fetch_instruction`, `id_instruction`, `ex_instruction`, `mem_instruction`, `wb_instruction` and `*_valid`
- Forwarding & ALU: `forward_a`, `forward_b`, `alu_a`, `alu_b`, `alu_result`
- Control & hazards: `stall`, `flush`, `branch_taken`, `redirect`, `halted`, `halt_reason`, `halt_pc`
- Memory & WB: `mem_load`, `mem_store`, `mem_address`, `mem_write_data`, `mem_read_data`, `wb_write`, `wb_rd`, `wb_data`

## FPGA Implementation (`xc7a100tcsg324-1`)

All 42 used pin mappings in [`nexys_a7.xdc`](../RV32-Pipe.srcs/constrs_1/new/nexys_a7.xdc) match Digilent's Nexys A7-100T master XDC (`RUN_MODE` mapped to `SW15`). Synthesis, optimization, placement, routing, and bitstream generation succeeded with zero routing errors and zero failing timing endpoints at 100 MHz (`10.000 ns`).

| Metric | Synthesis | Post-route | Available | Report |
| --- | ---: | ---: | ---: | --- |
| Slice LUTs | 1,593 (2.51%) | 1,577 (2.49%) | 63,400 | [`utilization.rpt`](results/utilization.rpt) |
| — LUT as Logic | 1,465 (2.31%) | 1,449 (2.29%) | 63,400 | [`utilization.rpt`](results/utilization.rpt) |
| — LUT as Distributed RAM | 128 (0.67%) | 128 (0.67%) | 19,000 | [`utilization.rpt`](results/utilization.rpt) |
| Slice Registers (FFs) | 1,446 (1.14%) | 1,446 (1.14%) | 126,800 | [`utilization.rpt`](results/utilization.rpt) |
| Latches | 0 | 0 | 126,800 | [`utilization.rpt`](results/utilization.rpt) |
| F7 / F8 Muxes | 395 / 164 | 395 / 164 | 31,700 / 15,850 | [`utilization.rpt`](results/utilization.rpt) |
| Block RAM Tiles | 0 | 0 | 135 | [`utilization.rpt`](results/utilization.rpt) |
| DSPs | 0 | 0 | 240 | [`utilization.rpt`](results/utilization.rpt) |
| Bonded IOB | 42 (20.00%) | 42 (20.00%) | 210 | [`synthesis_utilization.rpt`](results/synthesis_utilization.rpt) |
| Worst Setup Slack (WNS) | — | **`+0.033 ns`** | 0 failing / 5,479 | [`timing_summary.rpt`](results/timing_summary.rpt) |
| Worst Hold Slack (WHS) | — | **`+0.122 ns`** | 0 failing / 5,479 | [`timing_summary.rpt`](results/timing_summary.rpt) |
| Worst Pulse-Width Slack | — | **`+3.750 ns`** | 0 failing / 1,575 | [`timing_summary.rpt`](results/timing_summary.rpt) |

### Critical Path & Warnings

- **Worst setup path** ([`critical_paths.rpt`](results/critical_paths.rpt)): `cpu/decode_execute/rs2_out_reg[4]/C` → `cpu/decode_execute/rs2_out_reg[2]/R`. Data path delay is `9.483 ns` (`2.520 ns` logic = `26.57%`, `6.963 ns` routing = `73.43%`), 11 logic levels (`CARRY4=2, LUT2=1, LUT3=1, LUT5=2, LUT6=5`). Margin is tight (`+0.033 ns`), so re-run implementation after any RTL or constraint edits.
- **Route status** ([`route_status.rpt`](results/route_status.rpt)): 3,969 logical nets, 2,425 routable nets fully routed, 0 routing errors.
- **DRC** ([`drc.rpt`](results/drc.rpt)): 0 errors, 1 warning (`CFGBVS-1` for unspecified `CFGBVS` and `CONFIG_VOLTAGE`, which are absent from Digilent's master XDC).
- **Timing exceptions:** Asynchronous human inputs (`CPU_RESETN`, `BTNC`, `BTNU`, `RUN_MODE`, `SW[*]`) and LED/display outputs (`LED[*]`, `AN[*]`, `CA`–`CG`, `DP`) have explicit `set_false_path` constraints; `timing_summary.rpt` reports 0 unconstrained internal endpoints.
- **Synthesis warnings:** As noted previously, synthesis reported 3 noncritical warnings (including `DP` intentionally tied high / inactive).

## Physical Validation

Vivado Hardware Manager started successfully via [`scripts/check_hardware.tcl`](../scripts/check_hardware.tcl) and reported `NO_JTAG_TARGET`. The bitstream has therefore **not** been programmed onto or verified on a physical Nexys A7-100T. See [fpga.md](fpga.md) for board bring-up steps once hardware is available.

## Reports & Artifacts

- [XSim regression summary](results/xsim-summary.txt)
- [Synthesis utilization](results/synthesis_utilization.rpt)
- [Post-route utilization](results/utilization.rpt)
- [Timing summary](results/timing_summary.rpt)
- [Critical paths](results/critical_paths.rpt)
- [Route status](results/route_status.rpt)
- [DRC report](results/drc.rpt)
- [Latest GitHub release (bitstream & `cpu.wdb`)](https://github.com/RudrakshaVidehi/RV32-Pipe/releases/latest)
