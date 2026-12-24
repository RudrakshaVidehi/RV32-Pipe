# RV32-Pipe

RV32-Pipe is a five-stage, 32-bit RISC-V processor in SystemVerilog. The project targets the Digilent Nexys A7-100T (Artix-7 `xc7a100tcsg324-1`) and uses Vivado and XSim 2026.1. The demo adds the integers 1 through 10, verifies a store/load dependency, and displays architectural state on the board.

## Try the demo

[Download the Nexys A7-100T bitstream and CPU waveform](https://github.com/RudrakshaVidehi/RV32-Pipe/releases/latest). The board demonstration is described in [the FPGA guide](docs/fpga.md#nexys-a7-100t-demonstration), which also explains how to run the demo in Vivado without a board.

## Architecture

```mermaid
flowchart LR
    IF["IF · Instruction Fetch<br/>PC and program ROM"] --> FD["IF/ID"]
    FD --> ID["ID · Instruction Decode<br/>Decoder, immediates and register file"]
    ID --> DE["ID/EX"]
    DE --> EX["EX · Execute<br/>Forwarding, ALU and branch target"]
    EX --> EM["EX/MEM"]
    EM --> MEM["MEM · Memory Access<br/>Byte-lane RAM"]
    MEM --> MW["MEM/WB"]
    MW --> WB["WB · Write Back<br/>ALU, load or jump link"]
    EX -. redirect and flush .-> IF
    EM -. non-load result .-> EX
    WB -. writeback forwarding .-> EX
    WB -. write and same-cycle bypass .-> ID
    ID -. load-use hold .-> IF
```

- **Integer and immediate** — ADD, SUB, AND, OR, XOR, SLT, SLTU, SLL, SRL, SRA, ADDI, SLTI, SLTIU, ANDI, ORI, XORI, SLLI, SRLI, SRAI.
- **Memory** — LB, LH, LW, LBU, LHU, SB, SH, SW.
- **Control flow** — BEQ, BNE, BLT, BGE, BLTU, BGEU, JAL, JALR.
- **Upper immediates** — LUI and AUIPC.
- **System behavior** — FENCE is a no-op with this core's single-hart, ordered local memory. ECALL and EBREAK stop fetch and latch a reason and program counter. Older instructions can finish. There is no privileged trap handler or control and status register (CSR) interface.

The execute stage forwards the newest available result from EX/MEM or MEM/WB to the Arithmetic Logic Unit (ALU), branch comparator, JALR target calculation and store data. If decode needs a pending load result, it holds the Program Counter (PC) and IF/ID for one cycle and inserts a bubble in ID/EX. Taken branches and jumps resolve in EX and discard both younger instructions. See [Architecture and memory map](docs/architecture.md) for reset, fault and timing details. The instruction semantics follow the [RISC-V RV32I specification](https://docs.riscv.org/reference/isa/unpriv/rv32.html).

## Verify and build

Install Python 3 and AMD Vivado 2026.1 with Artix-7 device support and an active license for that release. From the repository root in PowerShell, point `VIVADO_BIN` to your Vivado installation:

```powershell
$env:VIVADO_BIN = 'C:\AMD\2026.1\Vivado\bin'  # Adjust this path.
python scripts/regression.py
& "$env:VIVADO_BIN/vivado.bat" -mode batch -nojournal -nolog -source scripts/build_fpga.tcl
```

Use `python scripts/regression.py riscv_cpu_tb` for the CPU bench only. Use `--bin` to supply the installation path as an argument and `--jobs 1` to reduce memory usage. The regression writes one compile, elaboration and simulator log per bench. Open `build/regression/riscv_cpu_tb/cpu.wdb` in Vivado for the logged pipeline waveforms. In the project GUI, the configured simulation top is `riscv_cpu_tb` and the design top is `top_nexys_a7`. Reopen the project if it was already open when these files were updated.

See [Verification results](docs/verification.md) and [Programming and demonstration](docs/fpga.md).

## Repository layout

| Location | Contents |
| --- | --- |
| `RV32-Pipe.xpr` | Existing Vivado project and file sets |
| `RV32-Pipe.srcs/sources_1/new/` | CPU components, integrated CPU and board top |
| `RV32-Pipe.srcs/sim_1/new/` | Unit, CPU and board testbenches |
| `RV32-Pipe.srcs/constrs_1/new/nexys_a7.xdc` | Nexys A7-100T pin and timing constraints |
| `programs/` | Demo assembly and initialized ROM image |
| `scripts/` | XSim regression, waveform capture and FPGA build |
| `build/` | Generated reports, waveforms, checkpoint and bitstream |

## Scope

A single hart runs from a small local ROM and RAM. There are no interrupts, OS support, memory-mapped peripherals, caches, privileged CSRs, compressed instructions, atomics or multiplication/division extensions. Faults stop the core and expose a reason on the debug interface. The verification uses directed tests and the demo program. It does not establish formal ISA compliance or hardware operation.


## License

This project is available under the [MIT License](LICENSE). Vivado and its license are provided separately by AMD.
