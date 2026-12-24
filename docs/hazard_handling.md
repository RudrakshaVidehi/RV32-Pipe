# Hazard Handling, Stalls, and Flushes

In a 5-stage pipeline, instructions overlap in time. That creates three classic hazards — all handled in hardware by `hazard_detection.sv`, `forwarding_unit.sv`, and the stall/flush logic in `riscv_cpu.sv`.

## 1. Data Hazards (RAW)

A read-after-write (RAW) hazard happens when an instruction tries to read a register whose newest value has not yet been written back to `register_file`.

- **1-cycle or 2-cycle gap after an ALU/U-type/jump instruction:** Resolved with **zero stalls** by `forwarding_unit.sv` (from `EX/MEM` or `MEM/WB`). See [forwarding.md](forwarding.md).
- **3-cycle gap:** Resolved by the **WB→ID bypass** in `riscv_cpu.sv` (lines 101–102) when WB writes on the exact same rising edge that ID latches the consumer into `ID/EX`.

## 2. Load-Use Hazards

A load instruction reads data memory during `MEM`, which is one cycle too late to forward into `EX` for the immediately following instruction.

```asm
lw  x6, 0(x0)       # In EX on cycle N, MEM on cycle N+1
add x7, x6, x3      # In ID on cycle N — needs x6 in EX!
```

`hazard_detection.sv` checks:

```systemverilog
if (id_ex_mem_read && id_ex_rd != 5'd0) begin
    if (if_id_uses_rs1 && id_ex_rd == if_id_rs1) stall = 1;
    if (if_id_uses_rs2 && id_ex_rd == if_id_rs2) stall = 1;
end
```

In `riscv_cpu.sv`, those inputs are gated with validity:
- `id_ex_mem_read` = `ex_valid && ex_load`
- `if_id_uses_rs1` = `id_valid && id_uses_rs1`
- `if_id_uses_rs2` = `id_valid && id_uses_rs2`

### Why `uses_rs1` / `uses_rs2` matters

For I-type instructions like `ADDI x10, x0, 9`, bits `[24:20]` (which line up with the `rs2` field) are actually part of the immediate (`9`). Without checking `if_id_uses_rs2`, a preceding `LW x9, 4(x0)` would trigger a **false stall**. `decoder.sv` sets `uses_rs1` and `uses_rs2` accurately per instruction type, and `riscv_cpu_tb.sv` explicitly verifies this case (lines 141–142) along with `LW x0` (lines 143–144).

### What happens on a stall cycle

1. `fetch_enable` goes low (unless `redirect` overrides it), so **`pc`** and **`if_id_register`** hold their values.
2. `bubble_ex` goes high, flushing **`id_ex_register`** into a NOP bubble (`valid_out = 0`).
3. The load advances from `EX` → `MEM`, reads `data_memory`, and latches the loaded value into `MEM/WB`.
4. On the next cycle, the stalled instruction enters `EX` and receives the load data through `MEM/WB` forwarding (`forward_a/b = 2'b01`).

Load-to-ALU, load-to-store (store data), and load-to-branch all take **one stall cycle** and are counted explicitly in `riscv_cpu_tb.sv` (`stalls == 3`).

## 3. Control Hazards (Branches and Jumps)

Branches (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`) and jumps (`JAL`, `JALR`) resolve in `EX`, after `forwarding_unit` has supplied the newest operand values.

By the time a branch or jump is in `EX`, two younger instructions are already inside `IF` and `ID` (`IF/ID`). If the control transfer is taken:
- `redirect` asserts (`branch_taken || (ex_valid && ex_jump)`).
- `fetch_enable` stays high even if `stall` was asserted (`!stall || redirect`), because the stalled younger instruction in `ID` is on the wrong path anyway.
- `pc` loads `redirect_target`.
- `flush` asserts, clearing both `IF/ID` and `ID/EX` to NOP bubbles (`valid_out = 0`).

**Penalty:** 2 cycles on a taken branch or jump; 0 cycles on a not-taken branch. No branch prediction is implemented (effectively predict-not-taken).

### Preventing wrong-path side effects

- Bubbles have `valid_out = 0`, which gates `mem_read`, `mem_write`, `wb_write`, `ex_branch`, `ex_jump`, and forwarding eligibility.
- `ex_stop` is cleared on `bubble_ex` so an illegal instruction or `EBREAK` sitting on the wrong path cannot halt the processor.
- `riscv_cpu_tb.sv` places a `SW` and an `ADDI` right after taken branches and jumps and checks that neither commits.

## 4. Priority Between Stall, Redirect, and Fault

| Condition | `pc` | `IF/ID` | `ID/EX` | `EX/MEM` | `MEM/WB` |
| --- | --- | --- | --- | --- | --- |
| Normal (`active`) | `PC + 4` | Latch `IF` | Latch `ID` | Latch `EX` | Latch `MEM` |
| Load-use `stall` only | Hold | Hold | Flush (bubble) | Latch `EX` | Latch `MEM` |
| Taken branch/jump (`redirect`) | `redirect_target` | Flush | Flush | Latch `EX` | Latch `MEM` |
| `EX` fault (`ex_fault != 0`) | Hold | Flush | Flush | Flush | Latch `MEM` |
| `MEM` fault (`mem_fault`) | Hold | Flush | Flush | Flush | Flush |
| After `halted` | Hold | Hold (invalid) | Flush | Flush | Latch `MEM` (drain) |
| `step_enable == 0` | Hold | Hold | Hold | Hold | Hold |
