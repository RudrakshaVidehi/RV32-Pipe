`timescale 1ns / 1ps
module riscv_cpu_tb;
    logic clk = 0, reset = 1, step_enable = 1;
    always #5 clk = ~clk;
    logic [4:0] debug_reg_addr = 0;
    wire [31:0] debug_reg_data, fetch_pc, halt_pc;
    wire wb_write, stall, flush, halted;
    wire [2:0] halt_reason;
    integer cursor, stalls, redirects, writes;
    riscv_cpu dut (
        .fetch_instruction(), .branch_taken(), .wb_rd(), .wb_data(),
        .clk, .reset, .step_enable, .debug_reg_addr, .debug_reg_data,
        .fetch_pc, .stall, .flush, .halted, .halt_reason, .halt_pc, .wb_write
    );

    always @(posedge clk) begin
        if (reset) begin
            stalls <= 0;
            redirects <= 0;
            writes <= 0;
        end else if (step_enable) begin
            if (stall) stalls <= stalls + 1;
            if (flush && dut.redirect && !dut.stop_now) redirects <= redirects + 1;
            if (wb_write) writes <= writes + 1;
        end
    end

    task automatic emit(input logic [31:0] insn);
        if (cursor >= 128) $fatal(1, "FAIL: ROM overflow");
        dut.imem.program_rom.words[cursor] = insn;
        cursor++;
    endtask
    function automatic logic [31:0] ri(input logic [6:0] op,
        input logic [2:0] f, input logic [4:0] rd, a, input integer imm);
        return {imm[11:0], a, f, rd, op};
    endfunction
    function automatic logic [31:0] rr(input logic [6:0] f7,
        input logic [2:0] f, input logic [4:0] rd, a, b);
        return {f7, b, a, f, rd, 7'h33};
    endfunction
    function automatic logic [31:0] store(input logic [2:0] f,
        input logic [4:0] a, b, input integer imm);
        return {imm[11:5], b, a, f, imm[4:0], 7'h23};
    endfunction
    function automatic logic [31:0] branch(input logic [2:0] f,
        input logic [4:0] a, b, input integer imm);
        return {imm[12], imm[10:5], b, a, f, imm[4:1], imm[11], 7'h63};
    endfunction
    function automatic logic [31:0] jal(input logic [4:0] rd, input integer imm);
        return {imm[20], imm[10:1], imm[11], imm[19:12], rd, 7'h6f};
    endfunction

    task automatic new_program;
        @(negedge clk);
        reset = 1;
        step_enable = 1;
        cursor = 0;
        repeat (2) @(negedge clk);
        if (fetch_pc !== 0 || halted !== 0) $fatal(1, "FAIL: reset state");
    endtask
    task automatic run_to_halt(input logic [2:0] expected_reason, input integer expected_pc);
        reset = 0;
        for (int cycle = 0; cycle < 300 && !halted; cycle++) @(negedge clk);
        if (halted !== 1 || halt_reason !== expected_reason || halt_pc !== expected_pc)
            $fatal(1, "FAIL: halt=%b reason=%0d PC=%h expected reason=%0d PC=%h",
                   halted, halt_reason, halt_pc, expected_reason, expected_pc);
        repeat (3) @(negedge clk);
    endtask
    task automatic check_reg(input logic [4:0] reg_number, input logic [31:0] expected);
        debug_reg_addr = reg_number;
        @(negedge clk);
        if (debug_reg_data !== expected)
            $fatal(1, "FAIL: x%0d = %h expected %h", reg_number, debug_reg_data, expected);
    endtask
    task automatic check_branch(input logic [2:0] f, input logic [4:0] a, b,
                                input bit taken);
        emit(branch(f, a, b, 12));
        // A taken branch must annul both the register update and the store.
        emit(ri(7'h13, 0, 25, 25, taken ? 64 : 1));
        emit(store(2, 0, taken ? 1 : 0, 16));
    endtask

    initial begin : scenarios
        int link_a, link_b, auipc_pc, saved_writes;
        logic [31:0] saved_pc;
        new_program();
        // ALU and immediate operations, with dependencies and newest-value priority.
        emit(ri(7'h13, 0, 0, 0, 9));
        emit(ri(7'h13, 0, 1, 0, -8));
        emit(ri(7'h13, 0, 2, 0, 3));
        emit(rr(0, 0, 3, 1, 2));                    // ADD -5
        emit(rr(7'h20, 0, 4, 3, 2));               // SUB -8
        emit(rr(0, 7, 5, 4, 2));                    // AND 0
        emit(rr(0, 6, 6, 4, 2));                    // OR -5
        emit(rr(0, 4, 7, 6, 2));                    // XOR -8
        emit(rr(0, 2, 8, 7, 2));                    // SLT 1
        emit(rr(0, 3, 9, 7, 2));                    // SLTU 0
        emit(rr(0, 1, 10, 2, 2));                   // SLL 24
        emit(rr(0, 5, 11, 7, 2));                   // SRL 0x1fffffff
        emit(rr(7'h20, 5, 12, 7, 2));              // SRA -1
        emit(ri(7'h13, 2, 13, 1, -1));              // SLTI 1
        emit(ri(7'h13, 3, 14, 2, -1));              // SLTIU 1
        emit(ri(7'h13, 7, 15, 1, 15));              // ANDI 8
        emit(ri(7'h13, 6, 16, 2, 8));               // ORI 11
        emit(ri(7'h13, 4, 17, 16, -1));             // XORI ~11
        emit(ri(7'h13, 1, 18, 2, 4));               // SLLI 48
        emit(ri(7'h13, 5, 19, 1, 4));               // SRLI 0x0fffffff
        emit(ri(7'h13, 5, 20, 1, 1028));            // SRAI -1
        emit(32'h12345ab7);                        // LUI x21
        auipc_pc = cursor * 4;
        emit(32'hfffffb17);                        // AUIPC x22, -4096
        emit(ri(7'h13, 0, 23, 0, 10));
        emit(ri(7'h13, 0, 23, 23, 1));
        emit(rr(0, 0, 24, 23, 23));
        emit(32'h0ff0000f);                        // FENCE
        emit(32'h00100073);                        // EBREAK
        run_to_halt(3, (cursor-1)*4);
        check_reg(0, 0); check_reg(1, -8); check_reg(2, 3);
        check_reg(3, -5); check_reg(4, -8); check_reg(5, 0);
        check_reg(6, -5); check_reg(7, -8); check_reg(8, 1);
        check_reg(9, 0); check_reg(10, 24); check_reg(11, 32'h1fffffff);
        check_reg(12, -1); check_reg(13, 1); check_reg(14, 1);
        check_reg(15, 8); check_reg(16, 11); check_reg(17, ~32'd11);
        check_reg(18, 48); check_reg(19, 32'h0fffffff); check_reg(20, -1);
        check_reg(21, 32'h12345000); check_reg(22, auipc_pc-4096);
        check_reg(23, 11); check_reg(24, 22);

        new_program();
        emit(ri(7'h13, 0, 1, 0, -128));
        emit(store(2, 0, 1, 0));                    // Forward to store data.
        emit(store(0, 0, 1, 1));
        emit(store(1, 0, 1, 2));
        emit(ri(7'h03, 0, 2, 0, 1));               // LB
        emit(ri(7'h03, 4, 3, 0, 1));               // LBU
        emit(ri(7'h03, 1, 4, 0, 2));               // LH
        emit(ri(7'h03, 5, 5, 0, 2));               // LHU
        emit(ri(7'h03, 2, 6, 0, 0));               // LW
        emit(rr(0, 0, 7, 6, 3));                    // one load-use stall
        emit(ri(7'h03, 2, 8, 0, 0));
        emit(store(2, 0, 8, 4));                    // one load-to-store stall
        emit(ri(7'h03, 2, 9, 0, 4));
        emit(ri(7'h13, 0, 10, 0, 9));               // no stall: 9 is immediate
        emit(ri(7'h03, 2, 0, 0, 4));
        emit(rr(0, 0, 11, 0, 0));                   // no stall: x0
        emit(ri(7'h03, 2, 12, 0, 4));
        emit(branch(0, 12, 9, 8));                  // one load-to-branch stall
        emit(ri(7'h13, 0, 10, 0, -1));
        emit(32'h00100073);
        run_to_halt(3, (cursor-1)*4);
        check_reg(1, -128); check_reg(2, -128); check_reg(3, 128);
        check_reg(4, -128); check_reg(5, 65408); check_reg(6, 32'hff808080);
        check_reg(7, 32'hff808100); check_reg(9, 32'hff808080);
        check_reg(10, 9); check_reg(11, 0);
        if (stalls != 3 || redirects != 1 || dut.dmem.memory[1] !== 32'hff808080)
            $fatal(1, "FAIL: memory or stall/redirect counts (%0d/%0d)", stalls, redirects);

        new_program();
        emit(ri(7'h13, 0, 1, 0, -1));
        emit(ri(7'h13, 0, 2, 0, 1));
        check_branch(0, 2, 2, 1); check_branch(0, 1, 2, 0);
        check_branch(1, 1, 2, 1); check_branch(1, 2, 2, 0);
        check_branch(4, 1, 2, 1); check_branch(4, 2, 1, 0);
        check_branch(5, 2, 1, 1); check_branch(5, 1, 2, 0);
        check_branch(6, 2, 1, 1); check_branch(6, 1, 2, 0);
        check_branch(7, 1, 2, 1); check_branch(7, 2, 1, 0);
        link_a = 4*(cursor+1);
        emit(jal(26, 8));
        emit(store(2, 0, 1, 16));
        emit(ri(7'h13, 0, 27, 26, 1));
        emit(ri(7'h13, 0, 28, 0, 4*(cursor+3)+1)); // odd target is rounded down
        link_b = 4*(cursor+1);
        emit(ri(7'h67, 0, 29, 28, 0));
        emit(store(2, 0, 1, 16));
        emit(ri(7'h13, 0, 30, 29, 1));
        emit(32'h00100073);
        reset = 0;
        repeat (8) @(negedge clk);
        step_enable = 0;
        saved_pc = fetch_pc;
        saved_writes = writes;
        repeat (5) @(negedge clk);
        if (fetch_pc !== saved_pc || writes != saved_writes)
            $fatal(1, "FAIL: pipeline changed while step_enable was low");
        step_enable = 1;
        run_to_halt(3, (cursor-1)*4);
        check_reg(25, 6); check_reg(26, link_a); check_reg(27, link_a+1);
        check_reg(29, link_b); check_reg(30, link_b+1);
        if (redirects != 8 || dut.dmem.memory[4] !== 0)
            $fatal(1, "FAIL: branch count or wrong-path store");

        new_program();
        emit(ri(7'h13, 0, 1, 0, 77));
        emit(store(2, 0, 1, 1));                    // misaligned store
        emit(ri(7'h13, 0, 2, 0, 44));               // younger, must annul
        run_to_halt(5, 4);
        check_reg(1, 77); check_reg(2, 0);
        if (dut.dmem.memory[0] !== 32'hff808080) $fatal(1, "FAIL: alias or reset RAM");

        new_program();
        emit(ri(7'h03, 2, 3, 0, 1024));            // first byte outside RAM
        run_to_halt(5, 0); check_reg(3, 0);
        new_program();
        emit(jal(1, 2));                            // misaligned instruction target
        run_to_halt(4, 0); check_reg(1, 0);
        new_program();
        emit(jal(1, 512));                          // legal jump to unmapped ROM
        run_to_halt(4, 512); check_reg(1, 4);
        new_program();
        emit(32'hffffffff);
        run_to_halt(1, 0);
        new_program();
        emit(32'h00000073);
        run_to_halt(2, 0);
        $display("PASS: RV32I directed CPU regression");
        $finish;
    end

    initial begin
        repeat (4000) @(posedge clk);
        $fatal(1, "FAIL: CPU testbench watchdog");
    end
endmodule
