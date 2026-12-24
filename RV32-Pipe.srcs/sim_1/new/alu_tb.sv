
`timescale 1ns / 1ps

module alu_tb;

    logic [31:0] a, b;
    logic [3:0]  alu_control;
    logic [31:0] result;

    // Connect testbench to ALU
    alu dut (
        .a(a),
        .b(b),
        .alu_control(alu_control),
        .result(result)
    );

    initial begin

        // Initialize inputs
        a = 0;
        b = 0;
        alu_control = 0;
        #10;

        // TEST 1: ADD - 10 + 20 = 30
        a = 32'd10;
        b = 32'd20;
        alu_control = 4'b0000;
        #10;

        if (result !== 32'd30)
            $fatal(1, "FAIL: ADD");
        $display("PASS: ADD");

        // TEST 2: SUB - 20 - 10 = 10
        a = 32'd20;
        b = 32'd10;
        alu_control = 4'b0001;
        #10;

        if (result !== 32'd10)
            $fatal(1, "FAIL: SUB");
        $display("PASS: SUB");

        // TEST 3: AND - 12 & 10 = 8
        a = 32'd12;
        b = 32'd10;
        alu_control = 4'b0010;
        #10;

        if (result !== 32'd8)
            $fatal(1, "FAIL: AND");
        $display("PASS: AND");

        // TEST 4: OR - 12 | 10 = 14
        a = 32'd12;
        b = 32'd10;
        alu_control = 4'b0011;
        #10;

        if (result !== 32'd14)
            $fatal(1, "FAIL: OR");
        $display("PASS: OR");

        // TEST 5: XOR - 12 ^ 10 = 6
        a = 32'd12;
        b = 32'd10;
        alu_control = 4'b0100;
        #10;

        if (result !== 32'd6)
            $fatal(1, "FAIL: XOR");
        $display("PASS: XOR");

        // TEST 6: SLT - 10 < 20 = 1
        a = 32'd10;
        b = 32'd20;
        alu_control = 4'b0101;
        #10;

        if (result !== 32'd1)
            $fatal(1, "FAIL: SLT basic");
        $display("PASS: SLT basic");

        // EDGE TEST 1: ADD zero - 0 + 25 = 25
        a = 32'd0;
        b = 32'd25;
        alu_control = 4'b0000;
        #10;

        if (result !== 32'd25)
            $fatal(1, "FAIL: ADD zero case");
        $display("PASS: ADD zero case");

        // EDGE TEST 2: SUB equal operands - 25 - 25 = 0
        a = 32'd25;
        b = 32'd25;
        alu_control = 4'b0001;
        #10;

        if (result !== 32'd0)
            $fatal(1, "FAIL: SUB equal operands");
        $display("PASS: SUB equal operands");

        // EDGE TEST 3: Signed SLT - (-5 < 3) = 1
        a = -32'sd5;
        b = 32'd3;
        alu_control = 4'b0101;
        #10;

        if (result !== 32'd1)
            $fatal(1, "FAIL: SLT negative vs positive");
        $display("PASS: SLT negative vs positive");

        // EDGE TEST 4: Signed SLT - (3 < -5) = 0
        a = 32'd3;
        b = -32'sd5;
        alu_control = 4'b0101;
        #10;

        if (result !== 32'd0)
            $fatal(1, "FAIL: SLT positive vs negative");
        $display("PASS: SLT positive vs negative");

        // EDGE TEST 5: 32-bit wraparound
        // 0xFFFFFFFF + 1 = 0 (lower 32 bits)
        a = 32'hFFFFFFFF;
        b = 32'd1;
        alu_control = 4'b0000;
        #10;

        if (result !== 32'd0)
            $fatal(1, "FAIL: ADD 32-bit wraparound");
        $display("PASS: ADD 32-bit wraparound");

        // All tests completed
        $display("--------------------------------");
        $display("ALL ALU BASIC AND EDGE TESTS PASSED");
        $display("--------------------------------");

        $finish;

    end

endmodule
