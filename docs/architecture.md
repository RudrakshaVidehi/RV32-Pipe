# Datapath and memory map

All five stages advance on the same rising edge when the clock enable is high. The pipeline registers also carry instruction words and valid bits for waveform inspection.

| Stage | RTL and responsibilities |
| --- | --- |
| IF | `pc`, `instruction_memory`, `if_id_register`. Fetch aligned 32-bit instructions, increment by four or use the EX redirect. |
| ID | `decoder`, `imm_gen`, `register_file`, `hazard_detection`, `id_ex_register`. Read two operands, generate immediate and control fields, and identify actual source dependencies. A WB-to-ID bypass covers simultaneous read and write. |
| EX | `forwarding_unit`, `alu_input_mux`, `alu`, `branch_control`, `ex_mem_register`. Calculate results and addresses. Branches use the forwarded registers. JALR clears target bit zero and both jumps write the instruction PC plus four. |
| MEM | `data_memory`, `mem_wb_register`. Read the selected byte, halfword or word and perform sign or zero extension. Stores update only their selected lanes. |
| WB | `riscv_cpu` selects load data or the result carried through EX/MEM. The register file suppresses writes to x0. |

## Dependencies and flushes

EX/MEM takes priority over MEM/WB if both contain eligible writes to the same register. A load address in EX/MEM is excluded from forwarding. A true load-use dependency stalls fetch/decode for one cycle, so the consumer receives the load result from MEM/WB. The forwarded second register is kept before the immediate multiplexer for stores and branch comparisons. Taken control transfers clear IF/ID and ID/EX. Invalid pipeline entries cannot write registers or RAM.

## Addressing and reset

Default memory spaces are separate, little-endian and byte addressed.

| Space | Byte range | Timing |
| --- | --- | --- |
| Instruction ROM | `0x000`–`0x1ff` (128 words) | Combinational read in IF. FPGA demo loaded from `programs/demo.mem`. |
| Data RAM | `0x000`–`0x3ff` (256 words) | Combinational read in MEM and rising-edge write with byte lanes. |

Full addresses are checked before an array access can become visible to the processor. Halfwords require even addresses, and words and taken instruction targets require four-byte alignment. Byte accesses can use any lane. Data RAM initializes to zero on configuration and retains its contents through warm CPU reset. Reset clears architectural registers, pipeline validity, PC and halt status.

Faults stop the pipeline in program order. The older MEM fault wins over a simultaneous EX fault, and already older writebacks can drain. EBREAK is the demo's normal terminator. Halt reasons are 1 for illegal instruction, 2 for ECALL, 3 for EBREAK, 4 for a misaligned instruction target or an instruction fetch outside ROM, and 5 for invalid or misaligned data access. There is no exception vector, automatic handler or restart mechanism beyond reset.

The asynchronous reads permit this five-stage design to use ordinary lookup tables and distributed RAM. A synchronous block RAM read would require changes to fetch or load staging. The board uses clock enables for all execution modes.
