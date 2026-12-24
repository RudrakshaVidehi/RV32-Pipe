# Design Decisions

This expands on the short table in [`DECISION_LOG.md`](../DECISION_LOG.md) to explain *why* the processor is built the way it is and what trade-offs came with each choice.

## 1. Keep Vivado-managed source paths (no duplicate `rtl/` copy)

The project started inside Vivado under `RV32-Pipe.srcs/sources_1/new/`, `RV32-Pipe.srcs/sim_1/new/`, and `RV32-Pipe.srcs/constrs_1/new/`. Keeping those exact paths means `RV32-Pipe.xpr`, `scripts/regression.py`, and `scripts/build_fpga.tcl` all compile the exact same files with zero risk of a copied `rtl/` folder drifting out of sync.

## 2. Resolve branches and jumps in EX

Resolving control flow in `EX` instead of `ID` means `branch_control` and `JALR` share the existing `forwarding_unit` and `alu_input_mux` outputs rather than needing a second forwarding network into `ID`. The trade-off is a 2-cycle flush penalty on taken branches/jumps instead of 1 cycle — and, as [`critical_paths.rpt`](results/critical_paths.rpt) shows, the branch comparison into `ID/EX` synchronous reset is now the tightest setup path (`+0.033 ns` slack at 100 MHz).

## 3. Forward non-load EX/MEM results and final MEM/WB results

Forwarding `mem_address` (from `EX/MEM`) covers ALU ops, `LUI`, `AUIPC`, and jump return addresses (`PC + 4` is muxed before `EX/MEM`), while `!ex_mem_mem_to_reg` prevents forwarding a load's memory address by mistake. `MEM/WB` forwards the final `wb_data` mux output so loads resolve immediately after their 1-cycle stall.

## 4. External WB→ID bypass

Rather than adding internal write-through forwarding inside `register_file.sv` (which would complicate the original standalone module), `riscv_cpu.sv` bypasses `wb_data` right at `id_ex_register`'s inputs when `wb_write && wb_rd == id_rs1` (or `id_rs2`). That keeps `register_file.sv` simple while handling same-edge read-after-write.

## 5. Combinational memory reads (distributed RAM over BRAM)

Both `instruction_memory` (`USE_IMAGE = 1`) and `data_memory` use combinational reads so the classic five-stage textbook timing works without a sixth stage or stall handshake. On Artix-7, Vivado synthesizes `data_memory` (256 words) into 128 LUTs of distributed RAM (`0` BRAM tiles). That is completely reasonable for 1 KB, though larger memories would need synchronous BRAM and a different stage timing.

## 6. Latch and halt on faults instead of CSRs/traps

Implementing full privileged RISC-V traps (`mtvec`, `mepc`, `mcause`, `mstatus`, `MRET`, CSR instructions) was outside the scope of this project. Latching `halted`, `halt_reason`, and `halt_pc` prevents wrong-path side effects while keeping the design focused and debuggable on LEDs and the 7-segment display. `FENCE` (`funct3 = 0`) is safely treated as a NOP because there is one hart, no cache, and ordered local memory.

## 7. Clock enables instead of divided clocks on FPGA

In `top_nexys_a7.sv`, free-running mode (`SW15`), single-step mode (`BTNC`), and post-halt drain all share the single 100 MHz `CLK100MHZ` clock via `step_enable`. Pushbuttons go through 2-FF synchronizers (`ASYNC_REG = "TRUE"`) and 10 ms debouncers, and `CPU_RESETN` uses async-assert / sync-deassert. Avoiding gated/divided clocks keeps static timing clean (0 `no_clock`, 0 `multiple_clock`, 0 unconstrained internal endpoints).

## 8. Debug register port + hex display + status LEDs

Adding a third combinational read port (`debug_addr` / `debug_data`) to `register_file.sv` lets the Nexys A7 switches (`SW[4:0]`) inspect any architectural register in hex on the 8-digit display without pausing or adding a UART controller. The trade-off is that `register_file` maps to flip-flops (1,446 FFs total in the design) instead of distributed RAM.

## 9. Separate `build/` output directory

Both `scripts/regression.py` and `scripts/build_fpga.tcl` write logs, `.wdb` waveforms, `.dcp` checkpoints, and `.bit` bitstreams into `build/` (ignored by `.gitignore`), keeping generated Vivado files out of version control while selected summary reports stay checked into `docs/results/`.
