
`timescale 1ns / 1ps

module instruction_memory_tb;

    logic [31:0] address;
    logic [31:0] instruction;

    instruction_memory dut (
        .address(address),
        .instruction(instruction)
    );

    initial begin

        // Test 1: Address 0
        address = 32'd0;
        #10;

        if (instruction !== 32'h00A00093)
            $fatal(1, "FAIL: Address 0");

        $display("PASS: Address 0 - ADDI x1, x0, 10");

        // Test 2: Address 4
        address = 32'd4;
        #10;

        if (instruction !== 32'h01400113)
            $fatal(1, "FAIL: Address 4");

        $display("PASS: Address 4 - ADDI x2, x0, 20");

        // Test 3: Address 8
        address = 32'd8;
        #10;

        if (instruction !== 32'h002081B3)
            $fatal(1, "FAIL: Address 8");

        $display("PASS: Address 8 - ADD x3, x1, x2");

        // Test 4: Address 12
        address = 32'd12;
        #10;

        if (instruction !== 32'h40118233)
            $fatal(1, "FAIL: Address 12");

        $display("PASS: Address 12 - SUB x4, x3, x1");

        // Test 5: Address 16
        address = 32'd16;
        #10;

        if (instruction !== 32'h0020F2B3)
            $fatal(1, "FAIL: Address 16");

        $display("PASS: Address 16 - AND x5, x1, x2");

        // Test 6: Address 20
        address = 32'd20;
        #10;

        if (instruction !== 32'h0020E333)
            $fatal(1, "FAIL: Address 20");

        $display("PASS: Address 20 - OR x6, x1, x2");

        // Test 7: Address 24
        address = 32'd24;
        #10;

        if (instruction !== 32'h0020C3B3)
            $fatal(1, "FAIL: Address 24");

        $display("PASS: Address 24 - XOR x7, x1, x2");

        // Test 8: Unused address returns NOP
        address = 32'd100;
        #10;

        if (instruction !== 32'h00000013)
            $fatal(1, "FAIL: Default instruction");

        $display("PASS: Unused address returns NOP");

        $display("------------------------------");
        $display("ALL INSTRUCTION MEMORY TESTS PASSED");
        $display("------------------------------");

        $finish;

    end

endmodule
