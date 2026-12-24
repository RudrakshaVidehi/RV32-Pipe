
`timescale 1ns / 1ps

module if_id_register_tb;

    logic clk;
    logic reset;
    logic enable;
    logic flush;

    logic [31:0] pc_in;
    logic [31:0] instruction_in;

    logic [31:0] pc_out;
    logic [31:0] instruction_out;

    if_id_register dut (
        .valid_out(),
        .clk(clk),
        .reset(reset),
        .enable(enable),
        .flush(flush),
        .pc_in(pc_in),
        .instruction_in(instruction_in),
        .pc_out(pc_out),
        .instruction_out(instruction_out)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        reset = 1;
        enable = 0;
        flush = 0;
        pc_in = 0;
        instruction_in = 32'h00000013;

        // Test 1: Reset
        @(posedge clk);
        #1;

        if (pc_out !== 32'd0 ||
            instruction_out !== 32'h00000013)
            $fatal(1, "FAIL: Reset");

        $display("PASS: Reset");

        // Test 2: Transfer data
        @(negedge clk);
        reset = 0;
        enable = 1;
        pc_in = 32'd100;
        instruction_in = 32'h00A00093;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd100 ||
            instruction_out !== 32'h00A00093)
            $fatal(1, "FAIL: Data transfer");

        $display("PASS: Data transfer");

        // Test 3: Hold old data when enable is off
        @(negedge clk);
        enable = 0;
        pc_in = 32'd200;
        instruction_in = 32'h01400113;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd100 ||
            instruction_out !== 32'h00A00093)
            $fatal(1, "FAIL: Hold data");

        $display("PASS: Hold data");

        // Test 4: Flush
        @(negedge clk);
        flush = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd0 ||
            instruction_out !== 32'h00000013)
            $fatal(1, "FAIL: Flush");

        $display("PASS: Flush");

        // Test 5: Reset again
        @(negedge clk);
        flush = 0;
        reset = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd0 ||
            instruction_out !== 32'h00000013)
            $fatal(1, "FAIL: Reset again");

        $display("PASS: Reset again");

        $display("ALL IF/ID REGISTER TESTS PASSED");
        $finish;
    end

endmodule
