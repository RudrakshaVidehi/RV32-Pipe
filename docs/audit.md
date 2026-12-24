# Starting project audit

The project had a Vivado 2026.1 project targeting xc7a100tcsg324-1, generated cache and simulation directories, 15 RTL sources in `RV32-Pipe.srcs/sources_1/new` and 15 matching testbenches in `RV32-Pipe.srcs/sim_1/new`. The design top was register_file and the simulation top was pc_tb. There were no board constraints or project documents.

| Pipeline area | Existing modules | Original limitation |
| --- | --- | --- |
| Fetch | pc, instruction_memory, if_id_register | Fixed arithmetic ROM |
| Decode | decoder, imm_gen, register_file, id_ex_register | Partial instruction decode, no explicit reset for register contents |
| Execute | alu, alu_input_mux, forwarding_unit, hazard_detection, branch_control, ex_mem_register | Missing shift and unsigned operations, BEQ/BNE only |
| Memory and writeback | data_memory, mem_wb_register | Word access only, upper addresses aliased |
| Integration | None | No CPU or board top, pin constraints, or CPU testbench |

Baseline XSim ran 13 testbenches to completion. The forwarding and hazard testbench files had Markdown fences on their first and last lines. Both compiled as invalid SystemVerilog. Baseline synthesis passed for register_file. No duplicate RTL module names were found. Generated simulator files are build products and are excluded from the regression inputs.

Work order: repair bench syntax, extend existing modules, wire the five stages, verify the pipeline, add the board inputs/display and official constraints, then run the FPGA implementation.
