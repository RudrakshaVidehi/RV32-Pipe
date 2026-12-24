# Pipeline Stages and Registers

All five stages run off the same rising edge of `clk`, gated by `active = step_enable && !reset`. Every pipeline register carries two extra metadata fields — `valid_out` and `instruction_out` — which make bubbles unambiguous in control logic and easy to read in XSim waveforms.

## Stage Responsibilities

### 1. IF — Instruction Fetch
- **`pc`** holds the current 32-bit fetch address (`fetch_pc`). On reset it goes to `0`.
- **`instruction_memory`** reads `fetch_instruction` combinationally from `ROM_WORDS` (default 128 words = 512 B).
- **`fetch_enable`** is `active && !halted && !stop_now && (!stall || redirect)`.
  - On a normal cycle: PC increments by `4`.
  - On a taken branch/jump in EX: `redirect` overrides `stall` so PC jumps to `redirect_target`.
  - On a load-use stall (with no EX redirect): PC holds its value.
  - On a fault or after `halted`: PC stops advancing.

### 2. ID — Instruction Decode
- **`decoder`** turns `id_instruction` into datapath control signals, `uses_rs1`/`uses_rs2` hints for hazard detection, and `illegal`/`ecall`/`ebreak` flags.
- **`imm_gen`** builds the 32-bit sign-extended immediate for I, S, B, J, and U formats.
- **`register_file`** reads `id_rs1_data` and `id_rs2_data` combinationally (`x0` always returns `0`).
- **WB→ID bypass** in `riscv_cpu.sv` overrides `id_rs1_data`/`id_rs2_data` with `wb_data` whenever `wb_write && wb_rd == id_rs1` (or `id_rs2`), covering same-edge register write and decode latch.
- **`hazard_detection`** asserts `stall` if EX holds a valid load (`ex_valid && ex_load`) writing a non-zero register that this ID instruction actually uses.
- **`id_stop`** checks out-of-range or misaligned `id_pc`, then `id_illegal`, `id_ecall`, and `id_ebreak`. It travels into `ex_stop` on a small flip-flop in `riscv_cpu.sv` (cleared whenever `bubble_ex` is asserted so wrong-path instructions never trigger false halts).

### 3. EX — Execute
- **`forwarding_unit`** picks `2'b10` (EX/MEM non-load), `2'b01` (MEM/WB), or `2'b00` (ID/EX) for both source operands.
- **`alu_input_mux`** outputs `forwarded_rs1`, `forwarded_rs2` (kept separate for store data and branch comparison), and `alu_b` (`ex_imm` if `ex_alu_src` else `forwarded_rs2`).
- **U-type override:** `riscv_cpu.sv` drives `alu_a` with `ex_pc` for `AUIPC` (`7'h17`), `32'd0` for `LUI` (`7'h37`), and `forwarded_rs1` otherwise.
- **`alu`** executes all 10 RV32I ALU operations.
- **`branch_control`** compares `forwarded_rs1` and `forwarded_rs2` for all 6 branch types (`funct3`), gated by `ex_valid && ex_branch`.
- **Redirect and link:**
  - `redirect = branch_taken || (ex_valid && ex_jump)`
  - `JALR` target: `(forwarded_rs1 + ex_imm) & 32'hfffffffe` (clears bit 0 per RV32I spec)
  - `JAL` / branch target: `ex_pc + ex_imm`
  - `ex_result = ex_jump ? ex_pc + 4 : alu_result` (so jump return addresses can forward cleanly from `EX/MEM`!)
- **`ex_fault`** checks `redirect && redirect_target[1:0] != 0` (`STOP_INSTRUCTION_ADDRESS = 4`), otherwise forwards `ex_stop`.

### 4. MEM — Memory Access
- **`data_memory`** handles `LB`, `LH`, `LW`, `LBU`, `LHU`, `SB`, `SH`, `SW` using `mem_instruction[14:12]` (`funct3`).
- Reads are combinational, so `mem_read_data` is ready to be latched into `MEM/WB` at the end of the MEM cycle.
- Writes happen on the rising edge when `active && mem_valid && mem_store && !access_fault`.
- Misaligned or out-of-range accesses raise `mem_fault`, which blocks the write, zeroes `mem_read_data`, sets `stop_now`, flushes `MEM/WB` (plus younger stages), and latches `halt_reason = 5` with `halt_pc = mem_pc`.

### 5. WB — Write Back
- `wb_data = wb_mem_to_reg ? wb_load_data : wb_result`
- `wb_write = active && wb_valid && wb_reg_write && wb_rd != 0`
- Feeds both `register_file` (written on the rising edge) and the two bypass paths (MEM/WB→EX forwarding and WB→ID bypass).

## Pipeline Registers

All four registers use synchronous active-high `reset` and `flush` (clearing `valid_out <= 0`, `instruction_out <= 32'h00000013`, and all data/control outputs to `0`). When `enable` is low (and neither `reset` nor `flush` is high), all outputs hold their previous values.

| Register | Control wiring in `riscv_cpu.sv` | Signals carried |
| --- | --- | --- |
| **`IF/ID`** (`if_id_register.sv`) | `enable = fetch_enable`<br>`flush = active && !halted && (redirect || stop_now)` | `valid` (always `1` on enable), `pc`, `instruction` |
| **`ID/EX`** (`id_ex_register.sv`) | `enable = active`<br>`flush = bubble_ex = active && (stall || flush || halted)` | `valid`, `instruction`, `pc`, `reg_data1`, `reg_data2`, `immediate`, `rs1`, `rs2`, `rd`, `reg_write`, `alu_src`, `alu_control[3:0]`, `mem_read`, `mem_write`, `mem_to_reg`, `branch`, `branch_ne` (tied `0`), `jump` |
| **`EX/MEM`** (`ex_mem_register.sv`) | `enable = active`<br>`flush = active && (halted || stop_now)` | `valid`, `instruction`, `pc`, `alu_result` (also holds `PC+4` for jumps and address for loads/stores), `reg_data2` (`forwarded_rs2`), `rd`, `reg_write`, `mem_read`, `mem_write`, `mem_to_reg` |
| **`MEM/WB`** (`mem_wb_register.sv`) | `enable = active`<br>`flush = active && mem_fault` | `valid`, `instruction`, `pc`, `alu_result`, `mem_data`, `rd`, `reg_write`, `mem_to_reg` |

Notice how each stage's `flush` condition gets narrower as you move right:
- A branch redirect flushes `IF/ID` and `ID/EX` (two younger instructions).
- An EX fault (`stop_now`) flushes `IF/ID`, `ID/EX`, and `EX/MEM` so the faulting instruction does not reach MEM, while older instructions in MEM/WB finish.
- A MEM fault (`mem_fault`) flushes `MEM/WB` as well so the faulting load/store never commits to WB, while the already-older instruction in WB commits on that same edge.
