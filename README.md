# RV32-Pipe

A 32-bit, 5-stage pipelined RISC-V (RV32I) processor written in SystemVerilog and built with AMD/Xilinx Vivado 2026.1, targeting the Digilent Nexys A7-100T (`xc7a100tcsg324-1`).

`SystemVerilog` · `RTL Design` · `RISC-V` · `RV32I` · `Computer Architecture` · `FPGA` · `Pipelining` · `Hazard Detection` · `Data Forwarding` · `Xilinx Vivado`

---

## Overview

RISC-V is an open instruction set architecture whose base 32-bit integer subset (`RV32I`) defines 32 general-purpose registers (`x0` hardwired to zero), fixed 32-bit instruction encodings, and straightforward load/store semantics. Because of that simplicity, it is a great target for learning how a real pipelined CPU works in RTL.

Pipelining overlaps instruction execution across multiple stages so the processor can keep several instructions in flight during the same clock cycle instead of waiting for one instruction to finish before starting the next. That increases throughput, but it also introduces data hazards (when a younger instruction needs a result not yet written back), load-use hazards (when a load's value arrives a cycle too late for EX forwarding), and control hazards (when branches or jumps invalidate instructions that were already fetched).

**RV32-Pipe** started as a set of 15 separate SystemVerilog building blocks with standalone testbenches in Vivado. From there I repaired the broken testbench files, expanded the datapath to cover the full RV32I base instruction set, wired the five stages together in [`riscv_cpu.sv`](RV32-Pipe.srcs/sources_1/new/riscv_cpu.sv), added a Nexys A7-100T wrapper in [`top_nexys_a7.sv`](RV32-Pipe.srcs/sources_1/new/top_nexys_a7.sv), verified everything with a 17-bench XSim regression, and closed timing at 100 MHz through bitstream generation.

> **Current status:** All 17 XSim testbenches pass with zero warnings/errors, and the Nexys A7-100T design passes synthesis, routing, DRC (1 noncritical `CFGBVS-1` warning), and timing (`+0.033 ns` setup slack). The bitstream has **not** yet been programmed onto physical hardware because no JTAG board target was connected when I checked. See [PROJECT_STATUS.md](PROJECT_STATUS.md) for the full breakdown.

---

## Architecture

The diagram below reflects the actual RTL connections in [`riscv_cpu.sv`](RV32-Pipe.srcs/sources_1/new/riscv_cpu.sv).

```mermaid
flowchart LR
    subgraph IF["IF · Instruction Fetch"]
        PC["pc<br/>(PC + 4 / redirect)"]
        IMEM["instruction_memory<br/>(128-word ROM)"]
        PC --> IMEM
    end

    IFID["IF/ID<br/>Register"]
    IMEM --> IFID
    PC --> IFID

    subgraph ID["ID · Instruction Decode"]
        DEC["decoder"]
        IMM["imm_gen"]
        RF["register_file<br/>(x0–x31 + debug port)"]
        HAZ["hazard_detection<br/>(load-use stall)"]
        WBBYP["WB→ID<br/>bypass mux"]
    end

    IFID --> DEC
    IFID --> IMM
    IFID --> RF
    IFID --> HAZ
    DEC --> HAZ
    RF --> WBBYP

    IDEX["ID/EX<br/>Register"]
    DEC --> IDEX
    IMM --> IDEX
    WBBYP --> IDEX

    subgraph EX["EX · Execute"]
        FWD["forwarding_unit"]
        AMUX["alu_input_mux<br/>+ LUI/AUIPC mux"]
        ALU["alu"]
        BR["branch_control<br/>+ JALR target"]
    end

    IDEX --> FWD
    IDEX --> AMUX
    AMUX --> ALU
    AMUX --> BR
    ALU --> EXMEM["EX/MEM<br/>Register"]
    AMUX -. "forwarded rs2<br/>(store data)" .-> EXMEM

    subgraph MEM["MEM · Memory Access"]
        DMEM["data_memory<br/>(256-word RAM,<br/>byte lanes)"]
    end

    EXMEM --> DMEM

    MEMWB["MEM/WB<br/>Register"]
    EXMEM --> MEMWB
    DMEM --> MEMWB

    subgraph WB["WB · Write Back"]
        WBMUX["WB mux<br/>(ALU/link vs load)"]
    end

    MEMWB --> WBMUX

    %% Control & Feedback Paths
    WBMUX -. "wb_write, wb_rd, wb_data" .-> RF
    WBMUX -. "same-cycle bypass" .-> WBBYP
    WBMUX -. "MEM/WB fwd (01)" .-> AMUX
    EXMEM -. "EX/MEM non-load fwd (10)" .-> AMUX
    BR -. "redirect_target, flush" .-> PC
    BR -. "flush" .-> IFID
    BR -. "flush / bubble" .-> IDEX
    HAZ -. "stall (hold PC & IF/ID)" .-> PC
    HAZ -. "stall" .-> IFID
    HAZ -. "bubble" .-> IDEX
```

For the full module-by-module walkthrough, port descriptions, memory map, and fault handling model, see [docs/architecture.md](docs/architecture.md).

---

## Five Pipeline Stages

All pipeline registers update on the rising edge of `clk` when `step_enable` is asserted (and `reset` is low). Each register also carries the 32-bit instruction word and a `valid` bit so bubbles are easy to spot in waveforms and cannot accidentally write registers or memory.

| Stage | Modules | What happens here |
| --- | --- | --- |
| **IF** | `pc`, `instruction_memory`, `if_id_register` | Fetches a 32-bit word from the 128-word combinational ROM. Advances by `PC + 4` unless EX redirects control flow or ID holds the front end on a load-use stall. |
| **ID** | `decoder`, `imm_gen`, `register_file`, `hazard_detection`, `id_ex_register` | Decodes the opcode/`funct3`/`funct7`, generates the sign-extended immediate, reads `rs1`/`rs2`, checks for illegal/system instructions and out-of-range PC, applies the same-cycle WB→ID bypass, and checks load-use hazards. |
| **EX** | `forwarding_unit`, `alu_input_mux`, `alu`, `branch_control`, `ex_mem_register` | Selects forwarded operands from EX/MEM or MEM/WB, handles `LUI`/`AUIPC` ALU-A override, runs ALU ops, evaluates all six branches, calculates `JAL`/`JALR` targets and `PC + 4` link values, and checks target alignment. |
| **MEM** | `data_memory`, `mem_wb_register` | Reads/writes the 256-word byte-addressable RAM with little-endian byte lanes and sign/zero extension. Flags misaligned or out-of-range accesses as faults. |
| **WB** | WB mux in `riscv_cpu.sv` | Chooses between the loaded value (`wb_mem_to_reg`) and the ALU/link result carried through EX/MEM. Drives `wb_write`, `wb_rd`, and `wb_data` back to `register_file` (which ignores writes to `x0`). |

See [docs/pipeline_stages.md](docs/pipeline_stages.md) for the exact signals carried by `IF/ID`, `ID/EX`, `EX/MEM`, and `MEM/WB`.

---

## Hazard Handling

When instructions run back-to-back in a pipeline, three kinds of hazards show up:

1. **RAW data hazards (ALU → ALU, ALU → store, ALU → branch/JALR):**
   ```asm
   addi x1, x0, 10
   add  x2, x1, x1
   ```
   Without forwarding, `add` would read a stale `x1` from the register file before `addi` writes back in WB. With `forwarding_unit`, `x1` is already sitting in `EX/MEM` (`mem_address`) when `add` enters EX, so `forward_a` and `forward_b` both select `2'b10` and pass `10` directly into the ALU with no stall.

2. **Load-use hazards:**
   A load instruction does not have its data until the `MEM` stage, so `forwarding_unit` explicitly blocks forwarding from `EX/MEM` when `ex_mem_mem_to_reg` is high (otherwise it would forward the memory *address*, not the loaded *data*). If the instruction in ID actually reads `rs1` or `rs2` (`if_id_uses_rs1`/`if_id_uses_rs2`) matching a non-zero `ex_rd` of a valid load in EX, `hazard_detection` asserts `stall`: `pc` and `if_id_register` hold for one cycle, and `id_ex_register` receives a bubble. On the next cycle, the load is in `MEM/WB` and its data is forwarded cleanly to EX (`2'b01`).

3. **Control hazards (branches and jumps):**
   Branches and jumps resolve in EX using forwarded register values. When taken, `redirect` overrides `stall` on `fetch_enable`, loads `redirect_target` into the PC, and flushes the two younger instructions in `IF/ID` and `ID/EX`.

A fourth path — the **WB→ID bypass** in `riscv_cpu.sv` — handles the edge case where an instruction in WB writes a register on the same rising edge that an instruction in ID reads it into `ID/EX`.

More detail and edge cases are in [docs/hazard_handling.md](docs/hazard_handling.md) and [docs/forwarding.md](docs/forwarding.md).

---

## Supported Instructions

Every instruction listed below is checked directly against [`decoder.sv`](RV32-Pipe.srcs/sources_1/new/decoder.sv), [`imm_gen.sv`](RV32-Pipe.srcs/sources_1/new/imm_gen.sv), [`alu.sv`](RV32-Pipe.srcs/sources_1/new/alu.sv), [`branch_control.sv`](RV32-Pipe.srcs/sources_1/new/branch_control.sv), [`data_memory.sv`](RV32-Pipe.srcs/sources_1/new/data_memory.sv), and [`riscv_cpu_tb.sv`](RV32-Pipe.srcs/sim_1/new/riscv_cpu_tb.sv).

| Instructions | Type | Function | Implemented | Verified |
| --- | --- | --- | --- | --- |
| `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLT`, `SLTU`, `SLL`, `SRL`, `SRA` | R-type | Register-register arithmetic, logic, comparisons, shifts | Yes | Yes (`riscv_cpu_tb`; subset in `alu_tb`, `decoder_tb`) |
| `ADDI`, `ANDI`, `ORI`, `XORI`, `SLTI`, `SLTIU`, `SLLI`, `SRLI`, `SRAI` | I-type | Register-immediate ALU and shift operations | Yes | Yes (`riscv_cpu_tb`; `ADDI` in `decoder_tb`) |
| `LB`, `LH`, `LW`, `LBU`, `LHU` | I-type | Signed/unsigned byte, halfword, word loads | Yes | Yes (`riscv_cpu_tb`; `LW` in `data_memory_tb`, `decoder_tb`) |
| `SB`, `SH`, `SW` | S-type | Byte, halfword, word stores with lane enables | Yes | Yes (`riscv_cpu_tb`; `SW` in `data_memory_tb`, `decoder_tb`) |
| `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU` | B-type | Signed and unsigned conditional branches (EX stage) | Yes | Yes (`riscv_cpu_tb`; `BEQ`/`BNE` in `branch_control_tb`, `decoder_tb`) |
| `JAL`, `JALR` | J-type / I-type | Unconditional jump with `PC + 4` link (`JALR` masks bit 0) | Yes | Yes (`riscv_cpu_tb`; `JAL` in `decoder_tb`) |
| `LUI`, `AUIPC` | U-type | Load upper immediate / add upper immediate to PC | Yes | Yes (`riscv_cpu_tb`) |
| `FENCE` (`funct3 = 0`) | I-type | Treated as NOP (single hart, ordered local memory) | Yes | Yes (`riscv_cpu_tb`) |
| `ECALL`, `EBREAK` | System | Halts fetch and latches reason (`2` / `3`) and PC; older ops drain | Yes (halt only) | Yes (`riscv_cpu_tb`) |

**Not implemented:** CSR instructions (`Zicsr`), privileged trap handlers/interrupts, `FENCE.I`, `M` (multiply/divide), `A` (atomics), `F`/`D` (floating point), and `C` (compressed). Invalid encodings and unsupported `funct3`/`funct7` combinations assert `illegal` and halt the core with reason `1`. See [docs/instruction_set.md](docs/instruction_set.md) for the full decoder and ALU control tables.

---

## Design and Implementation Notes

- **Combinational vs sequential logic:** Datapath logic (`decoder`, `imm_gen`, `alu`, `branch_control`, `forwarding_unit`, `hazard_detection`, `alu_input_mux`) uses `always_comb`. State elements (`pc`, `register_file`, pipeline registers, halt latch, board synchronizers/debouncers) use `always_ff @(posedge clk)`.
- **Reset behavior:** Synchronous active-high `reset` clears PC, register file contents, all four pipeline registers (`valid_out <= 0`, `instruction_out <= 32'h00000013`), and halt status. Data RAM is initialized to zero on configuration (`initial`) and kept unchanged across warm CPU reset.
- **Memory organization:** Separate little-endian byte-addressed spaces — 128-word instruction ROM (`0x000`–`0x1ff`) and 256-word data RAM (`0x000`–`0x3ff`). Both use combinational reads so the pipeline stays at five stages without an extra memory-wait stage. On Artix-7, Vivado implements the data RAM using 128 LUTs of distributed RAM (`0` BRAM tiles).
- **Fault model (no trap handler):** Rather than adding CSRs and a trap vector, faults stop the core in program order. A `MEM` data fault takes priority over a simultaneous `EX` fault. Halt reasons on `halt_reason[2:0]`: `1` = illegal instruction, `2` = `ECALL`, `3` = `EBREAK`, `4` = misaligned target or out-of-range instruction fetch, `5` = misaligned or out-of-range data access.
- **Board wrapper:** [`top_nexys_a7.sv`](RV32-Pipe.srcs/sources_1/new/top_nexys_a7.sv) adds two-FF synchronizers (`ASYNC_REG = "TRUE"`), 10 ms button debouncers (`DEBOUNCE_CYCLES = 1_000_000`), single-step edge detection on `BTNC`, run switch `SW15` (`RUN_MODE`), register inspection via `SW[4:0]` on the 8-digit 7-segment display, and status LEDs.

---

## Verification Summary

All 17 SystemVerilog testbenches were run using [`scripts/regression.py`](scripts/regression.py) in Vivado XSim 2026.1 with **zero compile, elaboration, or simulation warnings**. Summary log: [`docs/results/xsim-summary.txt`](docs/results/xsim-summary.txt).

| Testbench | Scope | Key cases checked | Result |
| --- | --- | --- | --- |
| [`pc_tb`](RV32-Pipe.srcs/sim_1/new/pc_tb.sv) | Unit | Reset, `+4` increment, hold (`pc_enable = 0`), branch target | PASS (`56 ns`) |
| [`instruction_memory_tb`](RV32-Pipe.srcs/sim_1/new/instruction_memory_tb.sv) | Unit | Fixed 7-instruction mode (`USE_IMAGE = 0`), default NOP | PASS (`80 ns`) |
| [`register_file_tb`](RV32-Pipe.srcs/sim_1/new/register_file_tb.sv) | Unit | Write/read `x1`, `x2`; `x0` stays zero | PASS (`32 ns`) |
| [`decoder_tb`](RV32-Pipe.srcs/sim_1/new/decoder_tb.sv) | Unit | `ADD`, `SUB`, `AND`, `ADDI`, `LW`, `SW`, `BEQ`, `BNE`, `JAL`, illegal cases | PASS (`120 ns`) |
| [`imm_gen_tb`](RV32-Pipe.srcs/sim_1/new/imm_gen_tb.sv) | Unit | I (+/−), S, B (+/−), J, default opcode | PASS (`70 ns`) |
| [`alu_tb`](RV32-Pipe.srcs/sim_1/new/alu_tb.sv) | Unit | `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLT` (incl. signed & wraparound) | PASS (`120 ns`) |
| [`data_memory_tb`](RV32-Pipe.srcs/sim_1/new/data_memory_tb.sv) | Unit | Word write/read, read disabled, unaligned write/read blocked | PASS (`62 ns`) |
| [`if_id_register_tb`](RV32-Pipe.srcs/sim_1/new/if_id_register_tb.sv) | Unit | Reset, transfer, hold, flush, second reset | PASS (`46 ns`) |
| [`id_ex_register_tb`](RV32-Pipe.srcs/sim_1/new/id_ex_register_tb.sv) | Unit | Reset, transfer, hold, flush, second reset | PASS (`46 ns`) |
| [`ex_mem_register_tb`](RV32-Pipe.srcs/sim_1/new/ex_mem_register_tb.sv) | Unit | Reset, transfer, hold, flush, second reset | PASS (`46 ns`) |
| [`mem_wb_register_tb`](RV32-Pipe.srcs/sim_1/new/mem_wb_register_tb.sv) | Unit | Reset, transfer, hold, flush, second reset | PASS (`46 ns`) |
| [`hazard_detection_tb`](RV32-Pipe.srcs/sim_1/new/hazard_detection_tb.sv) | Unit | `rs1`/`rs2` match, `x0`, both match, unused `rs2` no false stall | PASS (`70 ns`) |
| [`forwarding_unit_tb`](RV32-Pipe.srcs/sim_1/new/forwarding_unit_tb.sv) | Unit | EX/MEM, MEM/WB, priority, `x0` blocked, EX/MEM load blocked | PASS (`90 ns`) |
| [`alu_input_mux_tb`](RV32-Pipe.srcs/sim_1/new/alu_input_mux_tb.sv) | Unit | Register data, EX/MEM & MEM/WB fwd, immediate mux | PASS (`80 ns`) |
| [`branch_control_tb`](RV32-Pipe.srcs/sim_1/new/branch_control_tb.sv) | Unit | `BEQ`, `BNE`, zero operands, branch disabled | PASS (`70 ns`) |
| [`riscv_cpu_tb`](RV32-Pipe.srcs/sim_1/new/riscv_cpu_tb.sv) | Integrated CPU | All RV32I ops, forwarding, 3 load-use stalls, no false stalls, all 6 branches (taken/not), `JAL`/`JALR`, `step_enable` pause, warm reset RAM retention, all 5 halt reasons | PASS (`2340 ns`) |
| [`top_nexys_a7_tb`](RV32-Pipe.srcs/sim_1/new/top_nexys_a7_tb.sv) | Board top | Debounce filter, single-step hold, demo ROM (`x10=55`, `x11=56`), pass/halt/reason LEDs, button reset | PASS (`2170 ns`) |

> Note: Several standalone module testbenches still cover the earlier smaller feature subset (for example `alu_tb` does not separately test `SLTU`/`SLL`/`SRL`/`SRA`, and `branch_control_tb` only covers `BEQ`/`BNE`). Those newer operations are currently verified through `riscv_cpu_tb` rather than unit tests. See [docs/verification.md](docs/verification.md) for the full gap list.

### FPGA Implementation (`xc7a100tcsg324-1`, Vivado 2026.1)

Post-route metrics from the checked-in reports in [`docs/results/`](docs/results/):

| Metric | Value | Report |
| --- | ---: | --- |
| Slice LUTs | 1,577 / 63,400 (2.49%) — 1,449 logic, 128 distributed RAM | [`utilization.rpt`](docs/results/utilization.rpt) |
| Slice Registers (FFs) | 1,446 / 126,800 (1.14%) — 0 latches | [`utilization.rpt`](docs/results/utilization.rpt) |
| Block RAM / DSPs | 0 / 135 BRAM, 0 / 240 DSP | [`utilization.rpt`](docs/results/utilization.rpt) |
| Bonded IOBs | 42 / 210 (20.00%) | [`utilization.rpt`](docs/results/utilization.rpt) |
| Route Status | 2,425 / 2,425 routable nets routed, 0 errors | [`route_status.rpt`](docs/results/route_status.rpt) |
| Worst Setup Slack (WNS) | `+0.033 ns` (100 MHz / `10.000 ns` period, 0 failing / 5,479 endpoints) | [`timing_summary.rpt`](docs/results/timing_summary.rpt) |
| Worst Hold Slack (WHS) | `+0.122 ns` (0 failing / 5,479 endpoints) | [`timing_summary.rpt`](docs/results/timing_summary.rpt) |
| Worst Pulse-Width Slack | `+3.750 ns` (0 failing / 1,575 endpoints) | [`timing_summary.rpt`](docs/results/timing_summary.rpt) |
| DRC | 0 errors, 1 warning (`CFGBVS-1`) | [`drc.rpt`](docs/results/drc.rpt) |

**Physical board status:** Not yet tested on hardware. When I ran `scripts/check_hardware.tcl`, Vivado Hardware Manager reported no connected JTAG target.

---

## Screenshots and Evidence

There are currently no image screenshots committed to this repository — I did not want to add placeholder or fake captures. The actual text evidence checked into the repo is under [`docs/results/`](docs/results/) (`xsim-summary.txt`, `synthesis_utilization.rpt`, `utilization.rpt`, `timing_summary.rpt`, `critical_paths.rpt`, `route_status.rpt`, `drc.rpt`).

Pre-built artifacts (bitstream and CPU waveform database) are also linked from the [latest GitHub release](https://github.com/RudrakshaVidehi/RV32-Pipe/releases/latest).

A checklist of the exact Vivado screenshots to capture and add under `screenshots/` is tracked in [PROJECT_STATUS.md](PROJECT_STATUS.md#screenshots-still-to-capture).

---

## How to Reproduce

### Requirements
- AMD/Xilinx **Vivado 2026.1** with Artix-7 (`xc7a100tcsg324-1`) device support
- **Python 3** (for the batch regression script)

### Option 1: Batch regression and FPGA build (PowerShell)

Run from the repository root and adjust `VIVADO_BIN` to match your installation:

```powershell
$env:VIVADO_BIN = 'C:\AMD\2026.1\Vivado\bin'

# Run all 17 XSim testbenches (logs written to build/regression/)
python scripts/regression.py

# Or run a single testbench
python scripts/regression.py riscv_cpu_tb

# Run synthesis, implementation, reports, and bitstream generation (outputs in build/fpga/)
& "$env:VIVADO_BIN/vivado.bat" -mode batch -nojournal -nolog -source scripts/build_fpga.tcl
```

Pass `--bin <path>` to `scripts/regression.py` to specify Vivado directly, or `--jobs 1` to reduce memory use.

### Option 2: Open in Vivado GUI

1. Open [`RV32-Pipe.xpr`](RV32-Pipe.xpr) in Vivado 2026.1.
2. In **Sources**, design top is set to `top_nexys_a7` and simulation top is set to `riscv_cpu_tb`.
3. To inspect another module testbench, right-click it under **Simulation Sources** and select **Set as Top**, then run **Run Simulation → Run Behavioral Simulation**.
4. To inspect pipeline signals from the batch regression, open `build/regression/riscv_cpu_tb/cpu.wdb` in Vivado and expand `/riscv_cpu_tb/dut`.
5. For the interactive board-demo waveform (`x10 = 55`, `x11 = 56`), see [docs/fpga.md](docs/fpga.md#simulate-the-board-demo).

---

## Development Notes and What I Learned

Everything below comes directly from the repo history and [`docs/audit.md`](docs/audit.md) / [`docs/results/critical_paths.rpt`](docs/results/critical_paths.rpt):

- **Catching bad testbench syntax early:** The initial `forwarding_unit_tb.sv` and `hazard_detection_tb.sv` files had stray Markdown code fences (` ``` `) on their first and last lines, so they failed compilation in XSim before I cleaned them up.
- **Designing around real timing paths:** Checking [`critical_paths.rpt`](docs/results/critical_paths.rpt) after routing showed that my tightest setup path (`+0.033 ns` slack) starts at `ex_rs2[4]` in `ID/EX`, goes through `forwarding_unit`, `alu_input_mux`, and the `branch_control` comparator carry chain, and drives the synchronous reset (`R`) pin of `ID/EX` via `flush`. About `73.4%` (`6.963 ns`) of the `9.483 ns` delay is routing rather than logic. Even though 100 MHz passes, the margin is small and worth revisiting before adding more logic to EX.
- **Avoiding false stalls and wrong forwarding:** Writing directed tests in `riscv_cpu_tb.sv` forced me to double-check corner cases — like `ADDI` immediate bits overlapping `rs2`, `x0` as a load destination, forwarding store data after `alu_src = 1` muxing, and blocking `EX/MEM` forwarding for loads.
- **Keeping one copy of RTL:** I kept all `.sv` and `.xdc` files under `RV32-Pipe.srcs/` instead of duplicating them into a separate `rtl/` folder so `RV32-Pipe.xpr`, `scripts/regression.py`, and `scripts/build_fpga.tcl` always compile the exact same files.

---

## Limitations and Future Work

**Done:**
- 5-stage RV32I pipeline with forwarding, load-use stalling, EX branch resolution, flush, and fault halting
- Directed CPU regression (all 40 base RV32I encodings) + 15 module testbenches + Nexys A7 top testbench
- 100 MHz synthesis, placement, routing, and bitstream generation for `xc7a100tcsg324-1`

**Not done yet / future work:**
- **Physical board verification:** Program `top_nexys_a7.bit` onto a Nexys A7-100T via JTAG and verify `BTNC` single-stepping, `SW15` run mode, LEDs, and 7-segment output (`00000037` / `00000038`).
- **Expanded unit testbenches:** Update `alu_tb`, `decoder_tb`, `imm_gen_tb`, `data_memory_tb`, `branch_control_tb`, and `register_file_tb` so every new operation and fault case is checked both standalone and in `riscv_cpu_tb`.
- **Formal / compliance testing:** Run the official RISC-V architectural test suite (`riscv-arch-test`) rather than relying only on directed tests.
- **Timing headroom:** Improve the `+0.033 ns` setup slack (e.g., pipeline/simplify the EX branch-flush control path or register `forward` select logic).
- **XDC cleanup:** Add verified `CFGBVS` and `CONFIG_VOLTAGE` properties to clear the `CFGBVS-1` DRC warning.
- **Architecture extensions:** Synchronous BRAM memories, UART/GPIO memory-mapped peripherals, CSRs and trap handling, basic branch prediction, and RV32M (multiply/divide).

More detail: [docs/limitations_and_future_work.md](docs/limitations_and_future_work.md).

---

## Repository Layout

| Path | Description |
| --- | --- |
| [`RV32-Pipe.xpr`](RV32-Pipe.xpr) | Vivado 2026.1 project (`top_nexys_a7` design top, `riscv_cpu_tb` sim top) |
| [`RV32-Pipe.srcs/sources_1/new/`](RV32-Pipe.srcs/sources_1/new/) | Single source of truth for all 17 SystemVerilog RTL files |
| [`RV32-Pipe.srcs/sim_1/new/`](RV32-Pipe.srcs/sim_1/new/) | All 17 unit, CPU, and board testbenches |
| [`RV32-Pipe.srcs/constrs_1/new/nexys_a7.xdc`](RV32-Pipe.srcs/constrs_1/new/nexys_a7.xdc) | Pin and timing constraints matching Digilent's Nexys A7-100T master XDC |
| [`programs/`](programs/) | Demo assembly (`demo.S`) and hex ROM image (`demo.mem`) |
| [`scripts/`](scripts/) | `regression.py`, `build_fpga.tcl`, `check_hardware.tcl`, waveform scripts |
| [`docs/`](docs/) | Architecture, pipeline stages, hazards, forwarding, ISA, verification, design decisions, FPGA guide, audit |
| [`docs/results/`](docs/results/) | Checked-in XSim summary and Vivado synth/route/timing/DRC reports |
| [`PROJECT_STATUS.md`](PROJECT_STATUS.md) | Snapshot of completed work, open items, and manual screenshot checklist |
| [`DECISION_LOG.md`](DECISION_LOG.md) | Short summary table of key engineering decisions |
| `build/` | Generated locally by scripts (ignored by `.gitignore`) |

> I intentionally kept RTL inside `RV32-Pipe.srcs/sources_1/new/` rather than duplicating it into a separate `rtl/` folder so there is zero risk of Vivado and the documentation drifting out of sync.

---

## Documentation Index

- [Architecture & Module Reference](docs/architecture.md)
- [Pipeline Stages & Registers](docs/pipeline_stages.md)
- [Hazard Handling, Stalls & Flushes](docs/hazard_handling.md)
- [Data Forwarding & Bypass Paths](docs/forwarding.md)
- [Instruction Set & Control Encoding](docs/instruction_set.md)
- [Verification Report & Coverage Gaps](docs/verification.md)
- [Design Decisions](docs/design_decisions.md)
- [Limitations & Future Work](docs/limitations_and_future_work.md)
- [Nexys A7-100T Demo & Programming Guide](docs/fpga.md)
- [Starting Project Audit](docs/audit.md)

## License

Licensed under the [MIT License](LICENSE). AMD Vivado is licensed separately by AMD.
