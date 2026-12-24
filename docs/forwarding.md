# Data Forwarding and Bypass Paths

`RV32-Pipe` avoids most data stalls by forwarding results straight from later pipeline registers to `EX` instead of waiting for `WB` to finish writing `register_file`. The logic is split between [`forwarding_unit.sv`](../RV32-Pipe.srcs/sources_1/new/forwarding_unit.sv), [`alu_input_mux.sv`](../RV32-Pipe.srcs/sources_1/new/alu_input_mux.sv), and the WB→ID bypass inside [`riscv_cpu.sv`](../RV32-Pipe.srcs/sources_1/new/riscv_cpu.sv).

## Selection Encoding

Both `forward_a` (for `ex_rs1`) and `forward_b` (for `ex_rs2`) use the same 2-bit encoding:

| `forward_a` / `forward_b` | Source | Value passed |
| --- | --- | --- |
| `2'b00` | `ID/EX` | `ex_rs1_data` / `ex_rs2_data` (original register read or WB→ID bypass) |
| `2'b10` | `EX/MEM` | `mem_address` (ALU result, `LUI`, `AUIPC`, or jump `PC + 4`) |
| `2'b01` | `MEM/WB` | `wb_data` (final writeback mux: load data or ALU/link result) |

## Priority and Safety Rules

For each source register (`rs1` and `rs2` independently):

1. **Check `EX/MEM` first (newest producer):**
   - `ex_mem_reg_write` (gated with `mem_valid` in `riscv_cpu.sv`)
   - `!ex_mem_mem_to_reg` (must **not** be a load — otherwise `mem_address` is the memory address, not the loaded data!)
   - `ex_mem_rd != 5'd0` (never forward `x0`)
   - `ex_mem_rd == id_ex_rsX`
   - → select `2'b10`.
2. **Otherwise check `MEM/WB`:**
   - `mem_wb_reg_write` (gated with `wb_valid` in `riscv_cpu.sv`)
   - `mem_wb_rd != 5'd0`
   - `mem_wb_rd == id_ex_rsX`
   - → select `2'b01`.
3. **Default:** `2'b00`.

### Note on unused source fields in EX

`forwarding_unit.sv` does not take `ex_uses_rs1` or `ex_uses_rs2`. That is safe because:
- `LUI` and `AUIPC` override `alu_a` with `0` or `ex_pc` right after `alu_input_mux`.
- I-type ALU, loads, stores, and `U`-type instructions set `ex_alu_src = 1`, so `alu_b` picks `ex_imm` rather than `forwarded_rs2`.
- `branch_control` only checks `forwarded_rs1`/`forwarded_rs2` when `ex_branch = 1`.
- Store data only writes memory when `mem_store = 1`.

## Why `forwarded_b` Is Exported Separately

In [`alu_input_mux.sv`](../RV32-Pipe.srcs/sources_1/new/alu_input_mux.sv):

```systemverilog
alu_a = forwarded_a;
alu_b = alu_src ? immediate : forwarded_b;
```

Keeping `forwarded_b` as its own output matters for **stores** (`SW`, `SH`, `SB`) and **branches**:
- A store sets `alu_src = 1` so the ALU computes `base + offset` (`rs1 + imm`). At the exact same time, it still needs the **forwarded** `rs2` value for the data written into memory (`ex_mem_register.reg_data2_in = forwarded_rs2`).
- A branch sets `branch_control.reg_data1 = forwarded_rs1` and `reg_data2 = forwarded_rs2`.
- `JALR` uses `forwarded_rs1` to calculate `(rs1 + imm) & ~1`.

## Worked Examples

### Back-to-back ALU dependency (`EX/MEM` forwarding)

```asm
addi x1, x0, 10     # Cycle 3: in EX/MEM (mem_address = 10, mem_rd = 1)
add  x2, x1, x1     # Cycle 3: in EX (ex_rs1 = 1, ex_rs2 = 1)
```

On cycle 3, `forward_a = 2'b10` and `forward_b = 2'b10`. `alu` receives `10` and `10`, outputting `20` with zero stalls.

### Double dependency (newest value wins)

```asm
addi x23, x0, 10    # Older write -> in MEM/WB (value 10)
addi x23, x23, 1    # Newer write -> in EX/MEM (value 11)
add  x24, x23, x23  # In EX -> needs 11, not 10
```

Both `EX/MEM` and `MEM/WB` match `x23`. Because `EX/MEM` is checked first, `forward_a = forward_b = 2'b10`, producing `x24 = 22` (verified in `riscv_cpu_tb.sv` lines 112–114).

### Jump return address forwarding

Because `ex_result = ex_jump ? ex_pc + 4 : alu_result` is computed before entering `EX/MEM`, a `JAL` or `JALR` return address is already sitting in `mem_address` and forwards just like an ALU result (verified in `riscv_cpu_tb.sv` lines 167–174).

### Same-cycle WB→ID bypass

```asm
addi x1, x0, 5      # Cycle 4: in WB (wb_write = 1, wb_rd = 1, wb_data = 5)
nop                 # Cycle 4: in MEM
nop                 # Cycle 4: in EX
add  x2, x1, x0     # Cycle 4: in ID — latching operands into ID/EX
```

Because `register_file` writes on the rising edge, `read_data1` is still stale during cycle 4. Lines 101–102 of `riscv_cpu.sv` bypass `wb_data` straight into `id_ex_register.reg_data1_in` so `add` enters EX with `5` on cycle 5.
