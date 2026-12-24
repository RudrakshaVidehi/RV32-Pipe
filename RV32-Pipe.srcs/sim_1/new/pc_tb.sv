
`timescale 1ns / 1ps

module pc_tb;

    logic clk;
    logic reset;
    logic pc_enable;
    logic pc_select;
    logic [31:0] branch_target;
    logic [31:0] pc_out;

    pc dut (
        .clk(clk),
        .reset(reset),
        .pc_enable(pc_enable),
        .pc_select(pc_select),
        .branch_target(branch_target),
        .pc_out(pc_out)
    );

    // Generate clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin

        // Initialize inputs
        reset = 1;
        pc_enable = 0;
        pc_select = 0;
        branch_target = 0;

        // Test 1: Reset PC
        @(posedge clk);
        #1;

        if (pc_out !== 32'd0)
            $fatal(1, "FAIL: PC reset");

        $display("PASS: PC reset");

        // Test 2: Increment PC from 0 to 4
        @(negedge clk);
        reset = 0;
        pc_enable = 1;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd4)
            $fatal(1, "FAIL: PC increment to 4");

        $display("PASS: PC increment to 4");

        // Test 3: Increment PC from 4 to 8
        @(posedge clk);
        #1;

        if (pc_out !== 32'd8)
            $fatal(1, "FAIL: PC increment to 8");

        $display("PASS: PC increment to 8");

        // Test 4: Hold PC when disabled
        @(negedge clk);
        pc_enable = 0;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd8)
            $fatal(1, "FAIL: PC hold");

        $display("PASS: PC hold");

        // Test 5: Jump to target address
        @(negedge clk);
        pc_enable = 1;
        pc_select = 1;
        branch_target = 32'd100;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd100)
            $fatal(1, "FAIL: PC branch target");

        $display("PASS: PC branch target");

        // Test 6: Continue from target address
        @(negedge clk);
        pc_select = 0;

        @(posedge clk);
        #1;

        if (pc_out !== 32'd104)
            $fatal(1, "FAIL: PC increment after target");

        $display("PASS: PC increment after target");

        $display("------------------------------");
        $display("ALL PC TESTS PASSED");
        $display("------------------------------");

        $finish;

    end

endmodule
