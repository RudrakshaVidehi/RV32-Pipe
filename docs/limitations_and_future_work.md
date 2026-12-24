# Limitations and Future Work

This page separates what is honestly incomplete today from realistic next steps.

## Current Limitations

- **No physical FPGA test yet:** The bitstream builds cleanly for `xc7a100tcsg324-1`, and `top_nexys_a7_tb` passes in simulation, but no Nexys A7-100T was connected over JTAG when I ran `scripts/check_hardware.tcl`. Real-board behavior (debouncing, display brightness/ghosting, LEDs) is still unverified.
- **Directed tests only:** All 17 testbenches pass, and `riscv_cpu_tb` tests all 40 base RV32I instructions plus hazards/faults, but there is no randomized/fuzz testbench or official `riscv-arch-test` compliance run.
- **Unit testbench lag:** Six original module benches (`alu_tb`, `decoder_tb`, `imm_gen_tb`, `data_memory_tb`, `branch_control_tb`, `register_file_tb`) still only check the narrower original feature subset. Newer instructions and fault logic are currently verified only through `riscv_cpu_tb`.
- **Tight 100 MHz setup margin:** Post-route `WNS` is `+0.033 ns` on the EX branch → `ID/EX` synchronous reset path. Small RTL changes can easily push timing negative if not checked.
- **Small local memories (distributed RAM):** 512 B instruction ROM and 1 KB data RAM with combinational reads. No caches, bus protocol, or external memory controller.
- **No privileged architecture or peripherals:** No CSRs (`Zicsr`), interrupts, trap handlers, `FENCE.I`, timers, UART, or GPIO memory-mapped I/O.
- **No ISA extensions:** RV32I base only — no `M` (multiply/divide), `A` (atomics), `F`/`D`, or `C` (compressed).
- **XDC DRC warning (`CFGBVS-1`):** `CFGBVS` and `CONFIG_VOLTAGE` properties are left unset because Digilent's master XDC omits them.
- **Minor cleanup items:** `branch_ne` is still carried through `decoder.sv` / `id_ex_register.sv` even though `riscv_cpu.sv` ties it to `0`, and `imm_gen.sv` still has older comments above updated opcode cases.

## Realistic Roadmap

### Near term
1. **Program and verify on Nexys A7-100T hardware:** Follow [fpga.md](fpga.md), test single-step and run modes, verify `x10 = 55` (`00000037`) and `x11 = 56` (`00000038`), and capture a board photo.
2. **Capture Vivado screenshots:** Fill in the checklist in [`PROJECT_STATUS.md`](../PROJECT_STATUS.md#screenshots-still-to-capture) and add them under `screenshots/`.
3. **Update standalone unit testbenches:** Add tests for shifts, `SLTU`, byte/halfword/bounds memory faults, all 6 branch types, `LUI`/`AUIPC`/`JALR`/`FENCE`/`ECALL`/`EBREAK`, and `register_file` reset/debug reads.
4. **Resolve `CFGBVS-1` in `nexys_a7.xdc`:** Confirm bank-0 voltage from the Nexys A7-100T reference manual and set `CFGBVS` and `CONFIG_VOLTAGE`.

### Medium term
5. **Run `riscv-arch-test`:** Hook up an official RV32I compliance runner to catch subtle edge cases beyond directed tests.
6. **Improve timing slack:** Reduce logic/routing depth on the EX branch → `ID/EX` reset path (e.g., cleaner flush fanout or evaluating `redirect` earlier/differently) for comfortable margin at 100 MHz.
7. **Synchronous BRAM memories & memory-mapped UART:** Move past distributed RAM so larger C programs (compiled with `riscv32-unknown-elf-gcc`) can run and print output over USB-UART.

### Longer term
8. **Basic branch prediction:** Add a small 2-bit BHT or BTB to cut the 2-cycle taken-branch penalty and measure CPI on loop benchmarks.
9. **CSRs & trap support:** Add minimal machine-mode CSRs (`mstatus`, `mtvec`, `mepc`, `mcause`) to handle `ECALL`/faults properly instead of halting.
10. **RV32M extension:** Add iterative or pipelined multiply/divide units once timing margin is improved.
