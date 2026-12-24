# Decision log

| Decision | Reason and consequence |
| --- | --- |
| Keep Vivado-managed source paths | Preserves the original project and module tests. New code and pin constraints are listed in the existing project. |
| Resolve control flow in EX | The branch comparator and JALR see forwarded register values. Taken transfers annul two younger stages. |
| Forward non-load EX/MEM results and final MEM/WB results | Supports dependent ALU, store, branch and jump instructions. A true load-use dependency still needs one bubble. |
| Bypass WB to ID on the write edge | Handles the case where the producer exits the pipeline as the consumer enters EX. |
| Use asynchronous on-chip memory reads | Fits the stage timing without a sixth stage or a memory handshake. Small memories are appropriate for distributed RAM or LUT logic. |
| Latch and stop on faults | Prevents speculative side effects without adding a privileged execution environment. FENCE has no work to do in the ordered local memory system. |
| Use board clock enables and input synchronizers | Run and single-step share the 100 MHz clock. Pushbuttons are debounced and the reset release is synchronized. |
| Use register-select switches and hex display | Makes the full 32-bit register value observable on the board. Status LEDs show pass, halt and other state. |
| Capture XSim waveforms and build in a separate output directory | Keeps generated files separate from the source project and makes checks reproducible. |
