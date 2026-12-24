
`timescale 1ns / 1ps

module branch_control_tb;

    logic branch;
    logic branch_ne;

    logic [31:0] reg_data1;
    logic [31:0] reg_data2;

    logic branch_taken;

    branch_control dut (
        .branch(branch),
        .funct3({2'b00, branch_ne}),
        .reg_data1(reg_data1),
        .reg_data2(reg_data2),
        .branch_taken(branch_taken)
    );

    initial begin

        // Test 1: No branch instruction
        branch = 0;
        branch_ne = 0;
        reg_data1 = 32'd10;
        reg_data2 = 32'd10;
        #10;

        if (branch_taken !== 0)
            $fatal(1, "FAIL: No branch");

        $display("PASS: No branch");

        // Test 2: BEQ with equal values
        branch = 1;
        branch_ne = 0;
        reg_data1 = 32'd10;
        reg_data2 = 32'd10;
        #10;

        if (branch_taken !== 1)
            $fatal(1, "FAIL: BEQ equal");

        $display("PASS: BEQ equal");

        // Test 3: BEQ with different values
        reg_data1 = 32'd10;
        reg_data2 = 32'd20;
        #10;

        if (branch_taken !== 0)
            $fatal(1, "FAIL: BEQ not equal");

        $display("PASS: BEQ not equal");

        // Test 4: BNE with different values
        branch_ne = 1;
        reg_data1 = 32'd10;
        reg_data2 = 32'd20;
        #10;

        if (branch_taken !== 1)
            $fatal(1, "FAIL: BNE not equal");

        $display("PASS: BNE not equal");

        // Test 5: BNE with equal values
        reg_data1 = 32'd15;
        reg_data2 = 32'd15;
        #10;

        if (branch_taken !== 0)
            $fatal(1, "FAIL: BNE equal");

        $display("PASS: BNE equal");

        // Test 6: Both values are zero
        branch_ne = 0;
        reg_data1 = 32'd0;
        reg_data2 = 32'd0;
        #10;

        if (branch_taken !== 1)
            $fatal(1, "FAIL: BEQ zero values");

        $display("PASS: BEQ zero values");

        // Test 7: Branch disabled after a previous branch
        branch = 0;
        branch_ne = 1;
        reg_data1 = 32'd10;
        reg_data2 = 32'd20;
        #10;

        if (branch_taken !== 0)
            $fatal(1, "FAIL: Branch disabled");

        $display("PASS: Branch disabled");

        $display("ALL BRANCH CONTROL TESTS PASSED");
        $finish;

    end

endmodule
