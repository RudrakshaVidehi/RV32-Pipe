
`timescale 1ns / 1ps

module mem_wb_register_tb;

    logic clk, reset, enable, flush;

    logic [31:0] pc_in;
    logic [31:0] alu_result_in;
    logic [31:0] mem_data_in;
    logic [4:0] rd_in;

    logic reg_write_in;
    logic mem_to_reg_in;

    logic [31:0] pc_out;
    logic [31:0] alu_result_out;
    logic [31:0] mem_data_out;
    logic [4:0] rd_out;

    logic reg_write_out;
    logic mem_to_reg_out;

    mem_wb_register dut (
        .valid_in(1'b1), .instruction_in(32'h00000013), .valid_out(), .instruction_out(),
        .clk(clk),
        .reset(reset),
        .enable(enable),
        .flush(flush),

        .pc_in(pc_in),
        .alu_result_in(alu_result_in),
        .mem_data_in(mem_data_in),
        .rd_in(rd_in),

        .reg_write_in(reg_write_in),
        .mem_to_reg_in(mem_to_reg_in),

        .pc_out(pc_out),
        .alu_result_out(alu_result_out),
        .mem_data_out(mem_data_out),
        .rd_out(rd_out),

        .reg_write_out(reg_write_out),
        .mem_to_reg_out(mem_to_reg_out)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin

        // Initial values
        reset = 1;
        enable = 0;
        flush = 0;

        pc_in = 0;
        alu_result_in = 0;
        mem_data_in = 0;
        rd_in = 0;

        reg_write_in = 0;
        mem_to_reg_in = 0;

        // Test 1: Reset
        @(posedge clk);
        #1;

        if (pc_out !== 0 ||
            alu_result_out !== 0 ||
            mem_data_out !== 0 ||
            rd_out !== 0 ||
            reg_write_out !== 0 ||
            mem_to_reg_out !== 0)
            $fatal(1, "FAIL: Reset");

        $display("PASS: Reset");

        // Test 2: Transfer data and control signals
        @(negedge clk);
        reset = 0;
        enable = 1;

        pc_in = 32'd100;
        alu_result_in = 32'd30;
        mem_data_in = 32'd200;
        rd_in = 5'd5;

        reg_write_in = 1;
        mem_to_reg_in = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 100 ||
            alu_result_out !== 30 ||
            mem_data_out !== 200 ||
            rd_out !== 5 ||
            reg_write_out !== 1 ||
            mem_to_reg_out !== 1)
            $fatal(1, "FAIL: Data transfer");

        $display("PASS: Data and control transfer");

        // Test 3: Hold data when enable is zero
        @(negedge clk);
        enable = 0;

        pc_in = 32'd300;
        alu_result_in = 32'd999;
        mem_data_in = 32'd888;
        rd_in = 5'd9;

        reg_write_in = 0;
        mem_to_reg_in = 0;

        @(posedge clk);
        #1;

        if (pc_out !== 100 ||
            alu_result_out !== 30 ||
            mem_data_out !== 200 ||
            rd_out !== 5 ||
            reg_write_out !== 1 ||
            mem_to_reg_out !== 1)
            $fatal(1, "FAIL: Hold data");

        $display("PASS: Hold data");

        // Test 4: Flush
        @(negedge clk);
        flush = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 0 ||
            alu_result_out !== 0 ||
            mem_data_out !== 0 ||
            rd_out !== 0 ||
            reg_write_out !== 0 ||
            mem_to_reg_out !== 0)
            $fatal(1, "FAIL: Flush");

        $display("PASS: Flush");

        // Test 5: Reset again
        @(negedge clk);
        flush = 0;
        reset = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 0 ||
            alu_result_out !== 0 ||
            mem_data_out !== 0 ||
            rd_out !== 0 ||
            reg_write_out !== 0 ||
            mem_to_reg_out !== 0)
            $fatal(1, "FAIL: Reset again");

        $display("PASS: Reset again");

        $display("ALL MEM/WB REGISTER TESTS PASSED");
        $finish;

    end

endmodule
