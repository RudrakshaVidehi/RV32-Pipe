
`timescale 1ns / 1ps

module id_ex_register_tb;

    logic clk, reset, enable, flush;

    logic [31:0] pc_in;
    logic [31:0] reg_data1_in, reg_data2_in;
    logic [31:0] immediate_in;
    logic [4:0] rs1_in, rs2_in, rd_in;

    logic reg_write_in, alu_src_in;
    logic [3:0] alu_control_in;
    logic mem_read_in, mem_write_in, mem_to_reg_in;
    logic branch_in, branch_ne_in, jump_in;

    logic [31:0] pc_out;
    logic [31:0] reg_data1_out, reg_data2_out;
    logic [31:0] immediate_out;
    logic [4:0] rs1_out, rs2_out, rd_out;

    logic reg_write_out, alu_src_out;
    logic [3:0] alu_control_out;
    logic mem_read_out, mem_write_out, mem_to_reg_out;
    logic branch_out, branch_ne_out, jump_out;

    id_ex_register dut (
        .valid_in(1'b1), .instruction_in(32'h00000013), .valid_out(), .instruction_out(),
        .clk(clk),
        .reset(reset),
        .enable(enable),
        .flush(flush),

        .pc_in(pc_in),
        .reg_data1_in(reg_data1_in),
        .reg_data2_in(reg_data2_in),
        .immediate_in(immediate_in),

        .rs1_in(rs1_in),
        .rs2_in(rs2_in),
        .rd_in(rd_in),

        .reg_write_in(reg_write_in),
        .alu_src_in(alu_src_in),
        .alu_control_in(alu_control_in),
        .mem_read_in(mem_read_in),
        .mem_write_in(mem_write_in),
        .mem_to_reg_in(mem_to_reg_in),
        .branch_in(branch_in),
        .branch_ne_in(branch_ne_in),
        .jump_in(jump_in),

        .pc_out(pc_out),
        .reg_data1_out(reg_data1_out),
        .reg_data2_out(reg_data2_out),
        .immediate_out(immediate_out),

        .rs1_out(rs1_out),
        .rs2_out(rs2_out),
        .rd_out(rd_out),

        .reg_write_out(reg_write_out),
        .alu_src_out(alu_src_out),
        .alu_control_out(alu_control_out),
        .mem_read_out(mem_read_out),
        .mem_write_out(mem_write_out),
        .mem_to_reg_out(mem_to_reg_out),
        .branch_out(branch_out),
        .branch_ne_out(branch_ne_out),
        .jump_out(jump_out)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin

        // Give all inputs initial values
        reset = 1;
        enable = 0;
        flush = 0;

        pc_in = 0;
        reg_data1_in = 0;
        reg_data2_in = 0;
        immediate_in = 0;

        rs1_in = 0;
        rs2_in = 0;
        rd_in = 0;

        reg_write_in = 0;
        alu_src_in = 0;
        alu_control_in = 0;
        mem_read_in = 0;
        mem_write_in = 0;
        mem_to_reg_in = 0;
        branch_in = 0;
        branch_ne_in = 0;
        jump_in = 0;

        // Test 1: Reset
        @(posedge clk);
        #1;

        if (pc_out !== 0 ||
            reg_data1_out !== 0 ||
            reg_data2_out !== 0 ||
            immediate_out !== 0 ||
            reg_write_out !== 0 ||
            mem_write_out !== 0 ||
            branch_out !== 0 ||
            jump_out !== 0)
            $fatal(1, "FAIL: Reset");

        $display("PASS: Reset");

        // Test 2: Transfer data and control signals
        @(negedge clk);
        reset = 0;
        enable = 1;

        pc_in = 32'd100;
        reg_data1_in = 32'd10;
        reg_data2_in = 32'd20;
        immediate_in = 32'd5;

        rs1_in = 5'd1;
        rs2_in = 5'd2;
        rd_in = 5'd3;

        reg_write_in = 1;
        alu_src_in = 1;
        alu_control_in = 4'b0000;
        mem_read_in = 1;
        mem_write_in = 0;
        mem_to_reg_in = 1;
        branch_in = 0;
        branch_ne_in = 0;
        jump_in = 0;

        @(posedge clk);
        #1;

        if (pc_out !== 100 ||
            reg_data1_out !== 10 ||
            reg_data2_out !== 20 ||
            immediate_out !== 5 ||
            rs1_out !== 1 ||
            rs2_out !== 2 ||
            rd_out !== 3 ||
            reg_write_out !== 1 ||
            alu_src_out !== 1 ||
            alu_control_out !== 4'b0000 ||
            mem_read_out !== 1 ||
            mem_write_out !== 0 ||
            mem_to_reg_out !== 1)
            $fatal(1, "FAIL: Data transfer");

        $display("PASS: Data and control transfer");

        // Test 3: Hold old data when enable is zero
        @(negedge clk);
        enable = 0;
        pc_in = 200;
        reg_data1_in = 99;
        rd_in = 5'd9;
        reg_write_in = 0;

        @(posedge clk);
        #1;

        if (pc_out !== 100 ||
            reg_data1_out !== 10 ||
            rd_out !== 3 ||
            reg_write_out !== 1)
            $fatal(1, "FAIL: Hold data");

        $display("PASS: Hold data");

        // Test 4: Flush clears data and control signals
        @(negedge clk);
        flush = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 0 ||
            reg_data1_out !== 0 ||
            reg_data2_out !== 0 ||
            immediate_out !== 0 ||
            rd_out !== 0 ||
            reg_write_out !== 0 ||
            mem_read_out !== 0 ||
            mem_write_out !== 0 ||
            branch_out !== 0 ||
            branch_ne_out !== 0 ||
            jump_out !== 0)
            $fatal(1, "FAIL: Flush");

        $display("PASS: Flush");

        // Test 5: Reset clears data and control signals
        @(negedge clk);
        flush = 0;
        reset = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 0 ||
            rd_out !== 0 ||
            reg_write_out !== 0 ||
            mem_write_out !== 0)
            $fatal(1, "FAIL: Reset again");

        $display("PASS: Reset again");

        $display("ALL ID/EX REGISTER TESTS PASSED");
        $finish;

    end

endmodule
