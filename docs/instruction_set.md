# Instruction Set and Control Encoding

`RV32-Pipe` implements the 40 base integer instructions of the RV32I specification, with simplified single-hart handling for `FENCE` (NOP) and `ECALL`/`EBREAK` (halt and latch PC/reason). There are no CSRs, trap handlers, `FENCE.I`, or `M`/`A`/`F`/`D`/`C` extensions.

All decoding logic is in [`decoder.sv`](../RV32-Pipe.srcs/sources_1/new/decoder.sv), immediate generation in [`imm_gen.sv`](../RV32-Pipe.srcs/sources_1/new/imm_gen.sv), ALU operations in [`alu.sv`](../RV32-Pipe.srcs/sources_1/new/alu.sv), branch comparisons in [`branch_control.sv`](../RV32-Pipe.srcs/sources_1/new/branch_control.sv), and byte/halfword/word memory formatting in [`data_memory.sv`](../RV32-Pipe.srcs/sources_1/new/data_memory.sv).

## Supported Instructions

| Instruction | Opcode | `funct3` | `funct7` / match | Format | Operation | Status |
| --- | --- | --- | --- | --- | --- | --- |
| `ADD` | `7'h33` | `3'd0` | `7'h00` | R | `rd = rs1 + rs2` | Implemented & tested (`alu_tb`, `decoder_tb`, `riscv_cpu_tb`) |
| `SUB` | `7'h33` | `3'd0` | `7'h20` | R | `rd = rs1 - rs2` | Implemented & tested (`alu_tb`, `decoder_tb`, `riscv_cpu_tb`) |
| `SLL` | `7'h33` | `3'd1` | `7'h00` | R | `rd = rs1 << rs2[4:0]` | Implemented & tested (`riscv_cpu_tb`) |
| `SLT` | `7'h33` | `3'd2` | `7'h00` | R | `rd = ($signed(rs1) < $signed(rs2))` | Implemented & tested (`alu_tb`, `riscv_cpu_tb`) |
| `SLTU` | `7'h33` | `3'd3` | `7'h00` | R | `rd = (rs1 < rs2)` (unsigned) | Implemented & tested (`riscv_cpu_tb`) |
| `XOR` | `7'h33` | `3'd4` | `7'h00` | R | `rd = rs1 ^ rs2` | Implemented & tested (`alu_tb`, `riscv_cpu_tb`) |
| `SRL` | `7'h33` | `3'd5` | `7'h00` | R | `rd = rs1 >> rs2[4:0]` | Implemented & tested (`riscv_cpu_tb`) |
| `SRA` | `7'h33` | `3'd5` | `7'h20` | R | `rd = $signed(rs1) >>> rs2[4:0]` | Implemented & tested (`riscv_cpu_tb`) |
| `OR` | `7'h33` | `3'd6` | `7'h00` | R | `rd = rs1 \| rs2` | Implemented & tested (`alu_tb`, `riscv_cpu_tb`) |
| `AND` | `7'h33` | `3'd7` | `7'h00` | R | `rd = rs1 & rs2` | Implemented & tested (`alu_tb`, `decoder_tb`, `riscv_cpu_tb`) |
| `ADDI` | `7'h13` | `3'd0` | imm | I | `rd = rs1 + imm` | Implemented & tested (`decoder_tb`, `riscv_cpu_tb`) |
| `SLLI` | `7'h13` | `3'd1` | `7'h00` | I | `rd = rs1 << shamt` | Implemented & tested (`riscv_cpu_tb`) |
| `SLTI` | `7'h13` | `3'd2` | imm | I | `rd = ($signed(rs1) < $signed(imm))` | Implemented & tested (`riscv_cpu_tb`) |
| `SLTIU` | `7'h13` | `3'd3` | imm | I | `rd = (rs1 < imm)` (unsigned) | Implemented & tested (`riscv_cpu_tb`) |
| `XORI` | `7'h13` | `3'd4` | imm | I | `rd = rs1 ^ imm` | Implemented & tested (`riscv_cpu_tb`) |
| `SRLI` | `7'h13` | `3'd5` | `7'h00` | I | `rd = rs1 >> shamt` | Implemented & tested (`riscv_cpu_tb`) |
| `SRAI` | `7'h13` | `3'd5` | `7'h20` | I | `rd = $signed(rs1) >>> shamt` | Implemented & tested (`riscv_cpu_tb`) |
| `ORI` | `7'h13` | `3'd6` | imm | I | `rd = rs1 \| imm` | Implemented & tested (`riscv_cpu_tb`) |
| `ANDI` | `7'h13` | `3'd7` | imm | I | `rd = rs1 & imm` | Implemented & tested (`riscv_cpu_tb`) |
| `LB` | `7'h03` | `3'd0` | imm | I | Sign-extended byte load | Implemented & tested (`riscv_cpu_tb`) |
| `LH` | `7'h03` | `3'd1` | imm | I | Sign-extended halfword load (even addr) | Implemented & tested (`riscv_cpu_tb`) |
| `LW` | `7'h03` | `3'd2` | imm | I | Word load (4-byte aligned) | Implemented & tested (`decoder_tb`, `data_memory_tb`, `riscv_cpu_tb`) |
| `LBU` | `7'h03` | `3'd4` | imm | I | Zero-extended byte load | Implemented & tested (`riscv_cpu_tb`) |
| `LHU` | `7'h03` | `3'd5` | imm | I | Zero-extended halfword load (even addr) | Implemented & tested (`riscv_cpu_tb`) |
| `SB` | `7'h23` | `3'd0` | imm | S | Store low 8 bits to selected byte lane | Implemented & tested (`riscv_cpu_tb`) |
| `SH` | `7'h23` | `3'd1` | imm | S | Store low 16 bits (even addr) | Implemented & tested (`riscv_cpu_tb`) |
| `SW` | `7'h23` | `3'd2` | imm | S | Store 32-bit word (4-byte aligned) | Implemented & tested (`decoder_tb`, `data_memory_tb`, `riscv_cpu_tb`) |
| `BEQ` | `7'h63` | `3'd0` | imm | B | Branch if `rs1 == rs2` | Implemented & tested (`branch_control_tb`, `decoder_tb`, `riscv_cpu_tb`) |
| `BNE` | `7'h63` | `3'd1` | imm | B | Branch if `rs1 != rs2` | Implemented & tested (`branch_control_tb`, `decoder_tb`, `riscv_cpu_tb`) |
| `BLT` | `7'h63` | `3'd4` | imm | B | Branch if `$signed(rs1) < $signed(rs2)` | Implemented & tested (`riscv_cpu_tb`) |
| `BGE` | `7'h63` | `3'd5` | imm | B | Branch if `$signed(rs1) >= $signed(rs2)` | Implemented & tested (`riscv_cpu_tb`) |
| `BLTU` | `7'h63` | `3'd6` | imm | B | Branch if `rs1 < rs2` (unsigned) | Implemented & tested (`riscv_cpu_tb`) |
| `BGEU` | `7'h63` | `3'd7` | imm | B | Branch if `rs1 >= rs2` (unsigned) | Implemented & tested (`riscv_cpu_tb`) |
| `JAL` | `7'h6f` | — | imm | J | `rd = PC + 4`; `PC = PC + imm` | Implemented & tested (`decoder_tb`, `riscv_cpu_tb`) |
| `JALR` | `7'h67` | `3'd0` | imm | I | `rd = PC + 4`; `PC = (rs1 + imm) & ~1` | Implemented & tested (`riscv_cpu_tb`) |
| `LUI` | `7'h37` | — | imm | U | `rd = {imm[31:12], 12'b0}` (`alu_a = 0`) | Implemented & tested (`riscv_cpu_tb`) |
| `AUIPC` | `7'h17` | — | imm | U | `rd = PC + {imm[31:12], 12'b0}` (`alu_a = PC`) | Implemented & tested (`riscv_cpu_tb`) |
| `FENCE` | `7'h0f` | `3'd0` | — | I | NOP (single hart, ordered local memory) | Implemented & tested (`riscv_cpu_tb`) |
| `ECALL` | `7'h73` | `3'd0` | `32'h00000073` | I | Halt with `halt_reason = 2` | Implemented & tested (`riscv_cpu_tb`) |
| `EBREAK` | `7'h73` | `3'd0` | `32'h00100073` | I | Halt with `halt_reason = 3` | Implemented & tested (`riscv_cpu_tb`, `top_nexys_a7_tb`) |

## ALU Control Encoding (`alu_control[3:0]`)

| Code | Operation | Expression in `alu.sv` |
| --- | --- | --- |
| `4'd0` | `ADD` | `a + b` |
| `4'd1` | `SUB` | `a - b` |
| `4'd2` | `AND` | `a & b` |
| `4'd3` | `OR` | `a \| b` |
| `4'd4` | `XOR` | `a ^ b` |
| `4'd5` | `SLT` | `($signed(a) < $signed(b)) ? 32'd1 : 32'd0` |
| `4'd6` | `SLTU` | `{31'b0, a < b}` |
| `4'd7` | `SLL` | `a << b[4:0]` |
| `4'd8` | `SRL` | `a >> b[4:0]` |
| `4'd9` | `SRA` | `$signed(a) >>> b[4:0]` |
| `4'd10`–`4'd15` | Unused | `32'd0` |

## Decoder Control Signals

| Opcode group | `uses_rs1` | `uses_rs2` | `alu_src` | `reg_write` | `mem_read` / `mem_to_reg` | `mem_write` | `branch` | `jump` |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| R-type (`7'h33`) | 1 | 1 | 0 | 1 | 0 | 0 | 0 | 0 |
| I-type ALU (`7'h13`) | 1 | 0 | 1 | 1 | 0 | 0 | 0 | 0 |
| Loads (`7'h03`) | 1 | 0 | 1 | 1 | 1 | 0 | 0 | 0 |
| Stores (`7'h23`) | 1 | 1 | 1 | 0 | 0 | 1 | 0 | 0 |
| Branches (`7'h63`) | 1 | 1 | 0 | 0 | 0 | 0 | 1 | 0 |
| `JAL` (`7'h6f`) | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 1 |
| `JALR` (`7'h67`) | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 1 |
| `LUI` / `AUIPC` (`7'h37`/`7'h17`) | 0 | 0 | 1 | 1 | 0 | 0 | 0 | 0 |
| `FENCE` (`7'h0f`, `funct3=0`) | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `ECALL` / `EBREAK` (`7'h73`) | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

## Illegal-Instruction Checks

`decoder.sv` sets `illegal = 1` (causing `halt_reason = 1` once it reaches EX) for:
- R-type with `funct7` other than `7'h00`, except `7'h20` for `SUB` (`funct3=0`) and `SRA` (`funct3=5`).
- Immediate shifts (`SLLI`/`SRLI`/`SRAI`) with `funct7` other than `7'h00` (or `7'h20` for `SRAI`).
- Loads with `funct3` equal to `3`, `6`, or `7`.
- Stores with `funct3 > 2`.
- Branches with `funct3` equal to `2` or `3`.
- `JALR` with `funct3 != 0`.
- `FENCE` with `funct3 != 0` (so `FENCE.I` is flagged illegal).
- `SYSTEM` (`7'h73`) instructions other than exact `32'h00000073` (`ECALL`) or `32'h00100073` (`EBREAK`).
- Any unrecognized opcode.

## Immediate Formats (`imm_gen.sv`)

| Format | Opcodes | Bit assembly |
| --- | --- | --- |
| I-type | `7'h13`, `7'h67`, `7'h03` | `{{20{inst[31]}}, inst[31:20]}` |
| S-type | `7'h23` | `{{20{inst[31]}}, inst[31:25], inst[11:7]}` |
| B-type | `7'h63` | `{{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0}` |
| J-type | `7'h6f` | `{{11{inst[31]}}, inst[31], inst[19:12], inst[20], inst[30:21], 1'b0}` |
| U-type | `7'h37`, `7'h17` | `{inst[31:12], 12'b0}` |
