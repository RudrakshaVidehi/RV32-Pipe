# Architecture and Module Reference

`RV32-Pipe` is a five-stage, single-hart, 32-bit RV32I processor implemented in SystemVerilog. The core lives in [`riscv_cpu.sv`](../RV32-Pipe.srcs/sources_1/new/riscv_cpu.sv) and connects the original 15 building-block modules. [`top_nexys_a7.sv`](../RV32-Pipe.srcs/sources_1/new/top_nexys_a7.sv) wraps the core with clock-enable controls, debouncing, synchronizers, LEDs, and the 7-segment display driver for the Digilent Nexys A7-100T.

## Datapath Overview

```mermaid
flowchart LR
    subgraph IF["IF"]
        PC["pc"] --> IMEM["instruction_memory"]
    end
    IFID["IF/ID"]
    PC --> IFID
    IMEM --> IFID

    subgraph ID["ID"]
        DEC["decoder"]
        IMM["imm_gen"]
        RF["register_file"]
        HAZ["hazard_detection"]
        BYP["WB→ID bypass"]
        RF --> BYP
        DEC --> HAZ
    end
    IFID --> DEC
    IFID --> IMM
    IFID --> RF
    IFID --> HAZ

    IDEX["ID/EX"]
    DEC --> IDEX
    IMM --> IDEX
    BYP --> IDEX

    subgraph EX["EX"]
        FWD["forwarding_unit"]
        MUX["alu_input_mux"]
        UIMUX["LUI/AUIPC alu_a mux"]
        ALU["alu"]
        BR["branch_control + JALR target"]
        MUX --> UIMUX --> ALU
        MUX --> BR
    end
    IDEX --> FWD
    IDEX --> MUX

    EXMEM["EX/MEM"]
    ALU --> EXMEM
    MUX -. "forwarded_rs2" .-> EXMEM

    subgraph MEM["MEM"]
        DMEM["data_memory"]
    end
    EXMEM --> DMEM

    MEMWB["MEM/WB"]
    EXMEM --> MEMWB
    DMEM --> MEMWB

    subgraph WB["WB"]
        WBMUX["wb_mem_to_reg mux"]
    end
    MEMWB --> WBMUX

    WBMUX -. "wb_write / wb_rd / wb_data" .-> RF
    WBMUX -. "WB→ID bypass" .-> BYP
    WBMUX -. "fwd 2'b01" .-> MUX
    EXMEM -. "non-load fwd 2'b10" .-> MUX
    BR -. "redirect / flush" .-> PC
    BR -. "flush" .-> IFID
    BR -. "flush" .-> IDEX
    HAZ -. "stall" .-> PC
    HAZ -. "stall" .-> IFID
    HAZ -. "bubble" .-> IDEX
```

## Memory Map and Reset

Both memories are separate (Harvard style), little-endian, and byte addressed:

| Space | Default size | Byte range | Read timing | Write timing |
| --- | --- | --- | --- | --- |
| Instruction ROM (`instruction_memory`) | 128 words (512 B) | `0x000`–`0x1ff` | Combinational in IF | Read-only (loaded from `PROGRAM_IMAGE` via `$readmemh`) |
| Data RAM (`data_memory`) | 256 words (1 KB) | `0x000`–`0x3ff` | Combinational in MEM | Rising edge with byte-lane enables |

- **Alignment:** Words and taken instruction targets must be 4-byte aligned (`[1:0] == 0`). Halfwords must be 2-byte aligned (`[0] == 0`). Byte accesses work at any address.
- **Bounds checking:** `address < 4 * WORDS` is checked before memory data becomes visible. Out-of-range reads return `0` and assert fault signals.
- **Reset:** Active-high synchronous `reset` clears `pc`, all 32 entries of `register_file`, all four pipeline registers (`valid_out <= 0`, `instruction_out <= 32'h00000013`), and the halt latch. Data RAM is zeroed at configuration (`initial`) and kept unchanged across warm CPU reset (verified in `riscv_cpu_tb.sv`).

## Fault and Halt Model

Instead of implementing privileged CSRs and an exception vector, the core halts in program order and reports the faulting instruction PC and reason:

| `halt_reason` | Meaning | Detected in | `halt_pc` |
| --- | --- | --- | --- |
| `0` | Running (not halted) | — | `0` |
| `1` | Illegal instruction (bad opcode/`funct3`/`funct7`) | ID → EX (`ex_stop`) | Faulting instruction PC |
| `2` | `ECALL` | ID → EX (`ex_stop`) | `ECALL` PC |
| `3` | `EBREAK` (normal demo terminator) | ID → EX (`ex_stop`) | `EBREAK` PC |
| `4` | Out-of-range instruction fetch or misaligned redirect target | ID (`id_pc`) or EX (`redirect_target`) | Bad fetch PC or jumping instruction PC |
| `5` | Out-of-range or misaligned data load/store | MEM (`access_fault`) | Load/store instruction PC |

If a `MEM` fault and an `EX` fault happen in the same cycle, `MEM` wins because it is the older instruction. Older instructions already ahead of the faulting instruction can still drain through `WB` (which is why `top_nexys_a7.sv` keeps `cpu.step_enable` high when `halted` is asserted).

## Module-by-Module Reference

All RTL lives in [`RV32-Pipe.srcs/sources_1/new/`](../RV32-Pipe.srcs/sources_1/new/). Testbenches live in [`RV32-Pipe.srcs/sim_1/new/`](../RV32-Pipe.srcs/sim_1/new/).

### Fetch Stage

| Module | Purpose | Key I/O | Logic & connections | Limitations / status |
| --- | --- | --- | --- | --- |
| [`pc.sv`](../RV32-Pipe.srcs/sources_1/new/pc.sv) | Program counter | In: `clk`, `reset`, `pc_enable`, `pc_select`, `branch_target[31:0]`<br>Out: `pc_out[31:0]` | Sync reset to `0`. When `pc_enable` is high, loads `branch_target` if `pc_select`, else `pc_out + 4`. Feeds `instruction_memory` and `if_id_register`. | No built-in alignment mask; checked in `riscv_cpu.sv`. **Verified:** [`pc_tb.sv`](../RV32-Pipe.srcs/sim_1/new/pc_tb.sv) & `riscv_cpu_tb`. |
| [`instruction_memory.sv`](../RV32-Pipe.srcs/sources_1/new/instruction_memory.sv) | Program ROM | Params: `USE_IMAGE`, `WORDS`, `IMAGE`<br>In: `address[31:0]`<br>Out: `instruction[31:0]` | `USE_IMAGE=1` loads hex file via `$readmemh` and bounds-checks (`address < 4*WORDS && address[1:0]==0`). `USE_IMAGE=0` keeps the fixed 7-instruction ROM for unit testing. | Read-only combinational lookup; outputs `0` (not NOP) out of range in image mode (caught by `id_stop`). **Verified:** [`instruction_memory_tb.sv`](../RV32-Pipe.srcs/sim_1/new/instruction_memory_tb.sv) (`USE_IMAGE=0`) & `riscv_cpu_tb`/`top_nexys_a7_tb` (`USE_IMAGE=1`). |
| [`if_id_register.sv`](../RV32-Pipe.srcs/sources_1/new/if_id_register.sv) | IF/ID pipeline reg | In: `clk`, `reset`, `enable`, `flush`, `pc_in`, `instruction_in`<br>Out: `valid_out`, `pc_out`, `instruction_out` | Sync reset/flush sets `valid_out=0`, `pc_out=0`, `instruction_out=32'h00000013`. Otherwise latches on `enable` with `valid_out=1`. | No `valid_in` input; relies on `fetch_enable` gating in `riscv_cpu.sv`. **Verified:** [`if_id_register_tb.sv`](../RV32-Pipe.srcs/sim_1/new/if_id_register_tb.sv) & `riscv_cpu_tb`. |

### Decode Stage

| Module | Purpose | Key I/O | Logic & connections | Limitations / status |
| --- | --- | --- | --- | --- |
| [`decoder.sv`](../RV32-Pipe.srcs/sources_1/new/decoder.sv) | Main control decoder | In: `instruction[31:0]`<br>Out: `reg_write`, `alu_src`, `alu_control[3:0]`, `mem_read`, `mem_write`, `mem_to_reg`, `branch`, `branch_ne`, `jump`, `uses_rs1`, `uses_rs2`, `jalr`, `auipc`, `lui`, `illegal`, `ecall`, `ebreak` | Combinational decode of all RV32I opcodes with `funct3`/`funct7` legality checks. Drives `id_ex_register` and `hazard_detection`. | `branch_ne` is computed but unused by `riscv_cpu.sv` (kept for original unit tests). `FENCE.I` and CSRs flagged `illegal`. **Verified:** [`decoder_tb.sv`](../RV32-Pipe.srcs/sim_1/new/decoder_tb.sv) (subset) & `riscv_cpu_tb` (full). |
| [`imm_gen.sv`](../RV32-Pipe.srcs/sources_1/new/imm_gen.sv) | Immediate generator | In: `instruction[31:0]`<br>Out: `immediate[31:0]` | Extracts and sign-extends I, S, B, J, and U-type immediates based on opcode. Defaults to `0`. | Inline comments still mention the earlier narrower subset. **Verified:** [`imm_gen_tb.sv`](../RV32-Pipe.srcs/sim_1/new/imm_gen_tb.sv) (I/S/B/J) & `riscv_cpu_tb` (incl. `JALR`, U-type). |
| [`register_file.sv`](../RV32-Pipe.srcs/sources_1/new/register_file.sv) | 32×32 register file | In: `clk`, `reset`, `reg_write`, `read_addr1/2`, `write_addr`, `write_data`, `debug_addr`<br>Out: `read_data1/2`, `debug_data` | Sync reset clears all 32 registers. Writes ignore `x0`. Three combinational read ports (two pipeline, one board debug) hardwire `x0` to `0`. | No internal write-through bypass (handled externally in `riscv_cpu.sv`). Uses FFs instead of distributed RAM due to sync reset and 3 read ports. **Verified:** [`register_file_tb.sv`](../RV32-Pipe.srcs/sim_1/new/register_file_tb.sv) (basic) & `riscv_cpu_tb`/`top_nexys_a7_tb`. |
| [`hazard_detection.sv`](../RV32-Pipe.srcs/sources_1/new/hazard_detection.sv) | Load-use detector | In: `id_ex_mem_read`, `id_ex_rd`, `if_id_rs1/2`, `if_id_uses_rs1/2`<br>Out: `stall` | Asserts `stall` only when a non-zero `id_ex_rd` load matches a source register that the ID instruction actually reads. | Only covers 1-cycle load-use stalls (other RAW hazards handled by forwarding). **Verified:** [`hazard_detection_tb.sv`](../RV32-Pipe.srcs/sim_1/new/hazard_detection_tb.sv) & `riscv_cpu_tb`. |
| [`id_ex_register.sv`](../RV32-Pipe.srcs/sources_1/new/id_ex_register.sv) | ID/EX pipeline reg | In/Out: `valid`, `instruction`, `pc`, `reg_data1/2`, `immediate`, `rs1/rs2/rd`, and all EX/MEM/WB control signals | Sync reset/flush injects a NOP bubble (`valid_out=0`). Holds on `enable=0`. | `branch_ne` port is unused in `riscv_cpu.sv`. **Verified:** [`id_ex_register_tb.sv`](../RV32-Pipe.srcs/sim_1/new/id_ex_register_tb.sv) & `riscv_cpu_tb`. |

### Execute Stage

| Module | Purpose | Key I/O | Logic & connections | Limitations / status |
| --- | --- | --- | --- | --- |
| [`forwarding_unit.sv`](../RV32-Pipe.srcs/sources_1/new/forwarding_unit.sv) | Bypass selector | In: `id_ex_rs1/2`, `ex_mem_reg_write`, `ex_mem_rd`, `ex_mem_mem_to_reg`, `mem_wb_reg_write`, `mem_wb_rd`<br>Out: `forward_a[1:0]`, `forward_b[1:0]` | `2'b10` selects EX/MEM (non-load only), `2'b01` selects MEM/WB, `2'b00` selects ID/EX. Blocks `x0` and blocks EX/MEM loads. | Does not take `ex_uses_rs1`/`rs2` (harmless because downstream muxes ignore unused forwarded operands). **Verified:** [`forwarding_unit_tb.sv`](../RV32-Pipe.srcs/sim_1/new/forwarding_unit_tb.sv) & `riscv_cpu_tb`. |
| [`alu_input_mux.sv`](../RV32-Pipe.srcs/sources_1/new/alu_input_mux.sv) | Operand/fwd mux | In: `reg_data1/2`, `immediate`, `ex_mem_result`, `mem_wb_result`, `forward_a/b`, `alu_src`<br>Out: `alu_a`, `alu_b`, `forwarded_b` | Applies forwarding first, outputs `forwarded_b` separately (for stores and branches), then muxes `immediate` onto `alu_b` if `alu_src=1`. | `LUI`/`AUIPC` override of `alu_a` happens just outside in `riscv_cpu.sv`. **Verified:** [`alu_input_mux_tb.sv`](../RV32-Pipe.srcs/sim_1/new/alu_input_mux_tb.sv) & `riscv_cpu_tb`. |
| [`alu.sv`](../RV32-Pipe.srcs/sources_1/new/alu.sv) | 32-bit ALU | In: `a[31:0]`, `b[31:0]`, `alu_control[3:0]`<br>Out: `result[31:0]` | Combinational `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLT`, `SLTU`, `SLL`, `SRL`, `SRA`. Shifts mask to `b[4:0]`. | Unused control codes `10`–`15` return `0`. **Verified:** [`alu_tb.sv`](../RV32-Pipe.srcs/sim_1/new/alu_tb.sv) (6 basic ops) & `riscv_cpu_tb` (all 10 ops). |
| [`branch_control.sv`](../RV32-Pipe.srcs/sources_1/new/branch_control.sv) | Branch comparator | In: `branch`, `funct3[2:0]`, `reg_data1`, `reg_data2`<br>Out: `branch_taken` | Evaluates `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU` using forwarded operands when `branch` is high. | On critical setup path (`critical_paths.rpt`) because it feeds `redirect` → `flush` → `id_ex_register` sync reset. **Verified:** [`branch_control_tb.sv`](../RV32-Pipe.srcs/sim_1/new/branch_control_tb.sv) (`BEQ`/`BNE`) & `riscv_cpu_tb` (all 6). |
| [`ex_mem_register.sv`](../RV32-Pipe.srcs/sources_1/new/ex_mem_register.sv) | EX/MEM pipeline reg | In/Out: `valid`, `instruction`, `pc`, `alu_result`, `reg_data2` (store data), `rd`, `reg_write`, `mem_read`, `mem_write`, `mem_to_reg` | Holds EX result (or `PC + 4` for jumps) and forwarded store data. Sync reset/flush clears to NOP. | — **Verified:** [`ex_mem_register_tb.sv`](../RV32-Pipe.srcs/sim_1/new/ex_mem_register_tb.sv) & `riscv_cpu_tb`. |

### Memory and Writeback Stages

| Module | Purpose | Key I/O | Logic & connections | Limitations / status |
| --- | --- | --- | --- | --- |
| [`data_memory.sv`](../RV32-Pipe.srcs/sources_1/new/data_memory.sv) | Byte-lane RAM | Param: `WORDS`<br>In: `clk`, `mem_read`, `mem_write`, `address`, `write_data`, `funct3`<br>Out: `read_data`, `access_fault` | 4 byte-lane `always_ff` write enables. Combinational read with sign/zero extension for `LB`/`LH`/`LW`/`LBU`/`LHU`. Checks alignment and bounds. | Small distributed-RAM array (1 KB default); combinational read would need redesign for BRAM. **Verified:** [`data_memory_tb.sv`](../RV32-Pipe.srcs/sim_1/new/data_memory_tb.sv) (word/align) & `riscv_cpu_tb` (all widths + bounds). |
| [`mem_wb_register.sv`](../RV32-Pipe.srcs/sources_1/new/mem_wb_register.sv) | MEM/WB pipeline reg | In/Out: `valid`, `instruction`, `pc`, `alu_result`, `mem_data`, `rd`, `reg_write`, `mem_to_reg` | Passes load data or ALU/link result to WB mux and MEM/WB forwarding path. | — **Verified:** [`mem_wb_register_tb.sv`](../RV32-Pipe.srcs/sim_1/new/mem_wb_register_tb.sv) & `riscv_cpu_tb`. |

### Top-Level Integration and Board Wrapper

| Module | Purpose | Key I/O | Logic & connections | Limitations / status |
| --- | --- | --- | --- | --- |
| [`riscv_cpu.sv`](../RV32-Pipe.srcs/sources_1/new/riscv_cpu.sv) | 5-stage RV32I core | Params: `ROM_WORDS`, `RAM_WORDS`, `PROGRAM_IMAGE`<br>In: `clk`, `reset`, `step_enable`, `debug_reg_addr`<br>Out: `debug_reg_data`, `fetch_pc`, `fetch_instruction`, `stall`, `flush`, `branch_taken`, `halted`, `halt_reason`, `halt_pc`, `wb_write`, `wb_rd`, `wb_data` | Instantiates all 15 modules, adds WB→ID bypass, `LUI`/`AUIPC` mux, `JAL`/`JALR` target/link logic, WB mux, and program-order fault halting. | Directed verification only (no formal suite). Tight `+0.033 ns` slack at 100 MHz. **Verified:** [`riscv_cpu_tb.sv`](../RV32-Pipe.srcs/sim_1/new/riscv_cpu_tb.sv). |
| [`top_nexys_a7.sv`](../RV32-Pipe.srcs/sources_1/new/top_nexys_a7.sv) | Nexys A7-100T wrapper | Params: `DEBOUNCE_CYCLES`, `PROGRAM_IMAGE`<br>In: `CLK100MHZ`, `CPU_RESETN`, `BTNC`, `BTNU`, `RUN_MODE` (`SW15`), `SW[4:0]`<br>Out: `LED[15:0]`, `CA`–`CG`, `DP`, `AN[7:0]` | 2-FF synchronizers (`ASYNC_REG="TRUE"`), 10 ms button debouncers, single-step edge detector, pass latch (`x31 == 1`), 8-digit active-low hex display mux with inter-digit blanking. | Synthesized/routed/bitstream generated; physical board test still pending. **Verified in sim:** [`top_nexys_a7_tb.sv`](../RV32-Pipe.srcs/sim_1/new/top_nexys_a7_tb.sv). |
