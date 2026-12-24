
`timescale 1ns / 1ps

module decoder_tb;

    logic [31:0] instruction;

    logic reg_write;
    logic alu_src;
    logic [3:0] alu_control;
    logic mem_read;
    logic mem_write;
    logic mem_to_reg;
    logic branch;
    logic branch_ne;
    logic jump;

    decoder dut (
        .uses_rs1(), .uses_rs2(), .jalr(), .auipc(), .lui(), .illegal(), .ecall(), .ebreak(),
        .instruction(instruction),
        .reg_write(reg_write),
        .alu_src(alu_src),
        .alu_control(alu_control),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .mem_to_reg(mem_to_reg),
        .branch(branch),
        .branch_ne(branch_ne),
        .jump(jump)
    );

    initial begin

        // Test 1: ADD
        instruction = 32'h002081B3;
        #10;
        if (reg_write !== 1 || alu_control !== 4'b0000)
            $fatal(1, "FAIL: ADD");
        $display("PASS: ADD");

        // Test 2: SUB
        instruction = 32'h40118233;
        #10;
        if (reg_write !== 1 || alu_control !== 4'b0001)
            $fatal(1, "FAIL: SUB");
        $display("PASS: SUB");

        // Test 3: AND
        instruction = 32'h0020F2B3;
        #10;
        if (reg_write !== 1 || alu_control !== 4'b0010)
            $fatal(1, "FAIL: AND");
        $display("PASS: AND");

        // Test 4: ADDI
        instruction = 32'h00A00093;
        #10;
        if (reg_write !== 1 || alu_src !== 1 ||
            alu_control !== 4'b0000)
            $fatal(1, "FAIL: ADDI");
        $display("PASS: ADDI");

        // Test 5: LW
        instruction = 32'h0000A283;
        #10;
        if (reg_write !== 1 || mem_read !== 1 ||
            mem_to_reg !== 1 || mem_write !== 0)
            $fatal(1, "FAIL: LW");
        $display("PASS: LW");

        // Test 6: SW
        instruction = 32'h0050A023;
        #10;
        if (mem_write !== 1 || mem_read !== 0 ||
            reg_write !== 0)
            $fatal(1, "FAIL: SW");
        $display("PASS: SW");

        // Test 7: BEQ
        instruction = 32'h00208463;
        #10;
        if (branch !== 1 || branch_ne !== 0 ||
            reg_write !== 0)
            $fatal(1, "FAIL: BEQ");
        $display("PASS: BEQ");

        // Test 8: BNE
        instruction = 32'h00209463;
        #10;
        if (branch !== 1 || branch_ne !== 1 ||
            reg_write !== 0)
            $fatal(1, "FAIL: BNE");
        $display("PASS: BNE");

        // Test 9: JAL
        instruction = 32'h008000EF;
        #10;
        if (jump !== 1 || reg_write !== 1)
            $fatal(1, "FAIL: JAL");
        $display("PASS: JAL");

        // Test 10: Invalid branch funct3
        instruction = 32'h0020A463;
        #10;
        if (branch !== 0 || reg_write !== 0 ||
            mem_write !== 0 || jump !== 0)
            $fatal(1, "FAIL: Invalid branch");
        $display("PASS: Invalid branch");

        // Test 11: Invalid LW funct3
        instruction = 32'h0000B283;
        #10;
        if (reg_write !== 0 || mem_read !== 0 ||
            mem_to_reg !== 0)
            $fatal(1, "FAIL: Invalid LW");
        $display("PASS: Invalid LW");

        // Test 12: Unsupported opcode
        instruction = 32'hFFFFFFFF;
        #10;
        if (reg_write !== 0 || alu_src !== 0 ||
            mem_read !== 0 || mem_write !== 0 ||
            mem_to_reg !== 0 || branch !== 0 ||
            branch_ne !== 0 || jump !== 0)
            $fatal(1, "FAIL: Unsupported instruction");
        $display("PASS: Unsupported instruction");

        $display("ALL DECODER TESTS PASSED");
        $finish;

    end

endmodule
