
`timescale 1ns / 1ps

module imm_gen_tb;

    logic [31:0] instruction;
    logic [31:0] immediate;

    imm_gen dut (
        .instruction(instruction),
        .immediate(immediate)
    );

    initial begin

        // Test 1: ADDI x1, x0, 10
        instruction = 32'h00A00093;
        #10;

        if (immediate !== 32'd10)
            $fatal(1, "FAIL: I-type positive immediate");

        $display("PASS: I-type positive immediate");

        // Test 2: ADDI x1, x0, -5
        instruction = 32'hFFB00093;
        #10;

        if (immediate !== 32'hFFFFFFFB)
            $fatal(1, "FAIL: I-type negative immediate");

        $display("PASS: I-type negative immediate");

        // Test 3: SW x1, 8(x2)
        instruction = 32'h00112423;
        #10;

        if (immediate !== 32'd8)
            $fatal(1, "FAIL: S-type immediate");

        $display("PASS: S-type immediate");

        // Test 4: BEQ x1, x2, +8
        instruction = 32'h00208463;
        #10;

        if (immediate !== 32'd8)
            $fatal(1, "FAIL: B-type positive offset");

        $display("PASS: B-type positive offset");

        // Test 5: BEQ with -4 offset
        instruction = 32'hFE208EE3;
        #10;

        if (immediate !== 32'hFFFFFFFC)
            $fatal(1, "FAIL: B-type negative offset");

        $display("PASS: B-type negative offset");

        // Test 6: JAL x1, +8
        instruction = 32'h008000EF;
        #10;

        if (immediate !== 32'd8)
            $fatal(1, "FAIL: J-type positive offset");

        $display("PASS: J-type positive offset");

        // Test 7: Unsupported opcode
        instruction = 32'hFFFFFFFF;
        #10;

        if (immediate !== 32'd0)
            $fatal(1, "FAIL: Unsupported opcode");

        $display("PASS: Unsupported opcode default");

        $display("------------------------------");
        $display("ALL IMM_GEN TESTS PASSED");
        $display("------------------------------");

        $finish;

    end

endmodule
