
`timescale 1ns / 1ps

module alu_input_mux_tb;

    logic [31:0] reg_data1;
    logic [31:0] reg_data2;
    logic [31:0] immediate;

    logic [31:0] ex_mem_result;
    logic [31:0] mem_wb_result;

    logic [1:0] forward_a;
    logic [1:0] forward_b;

    logic alu_src;

    logic [31:0] alu_a;
    logic [31:0] alu_b;

    alu_input_mux dut (
        .forwarded_b(),
        .reg_data1(reg_data1),
        .reg_data2(reg_data2),
        .immediate(immediate),
        .ex_mem_result(ex_mem_result),
        .mem_wb_result(mem_wb_result),
        .forward_a(forward_a),
        .forward_b(forward_b),
        .alu_src(alu_src),
        .alu_a(alu_a),
        .alu_b(alu_b)
    );

    initial begin

        // Initial values
        reg_data1 = 32'd10;
        reg_data2 = 32'd20;
        immediate = 32'd5;

        ex_mem_result = 32'd30;
        mem_wb_result = 32'd40;

        forward_a = 2'b00;
        forward_b = 2'b00;
        alu_src = 0;

        // Test 1: Original register data
        #10;

        if (alu_a !== 32'd10 || alu_b !== 32'd20)
            $fatal(1, "FAIL: Original register data");

        $display("PASS: Original register data");

        // Test 2: Forward source A from EX/MEM
        forward_a = 2'b10;
        #10;

        if (alu_a !== 32'd30)
            $fatal(1, "FAIL: EX/MEM forwarding for A");

        $display("PASS: EX/MEM forwarding for A");

        // Test 3: Forward source B from EX/MEM
        forward_a = 2'b00;
        forward_b = 2'b10;
        #10;

        if (alu_b !== 32'd30)
            $fatal(1, "FAIL: EX/MEM forwarding for B");

        $display("PASS: EX/MEM forwarding for B");

        // Test 4: Forward source A from MEM/WB
        forward_a = 2'b01;
        forward_b = 2'b00;
        #10;

        if (alu_a !== 32'd40)
            $fatal(1, "FAIL: MEM/WB forwarding for A");

        $display("PASS: MEM/WB forwarding for A");

        // Test 5: Forward source B from MEM/WB
        forward_a = 2'b00;
        forward_b = 2'b01;
        #10;

        if (alu_b !== 32'd40)
            $fatal(1, "FAIL: MEM/WB forwarding for B");

        $display("PASS: MEM/WB forwarding for B");

        // Test 6: Select immediate for ALU input B
        forward_b = 2'b00;
        alu_src = 1;
        #10;

        if (alu_b !== 32'd5)
            $fatal(1, "FAIL: Immediate selection");

        $display("PASS: Immediate selection");

        // Test 7: Forwarding A and immediate B together
        forward_a = 2'b10;
        alu_src = 1;
        #10;

        if (alu_a !== 32'd30 || alu_b !== 32'd5)
            $fatal(1, "FAIL: Forwarding A with immediate B");

        $display("PASS: Forwarding A with immediate B");

        // Test 8: Return to original register data
        forward_a = 2'b00;
        alu_src = 0;
        #10;

        if (alu_a !== 32'd10 || alu_b !== 32'd20)
            $fatal(1, "FAIL: Return to original data");

        $display("PASS: Return to original data");

        $display("ALL ALU INPUT MUX TESTS PASSED");
        $finish;

    end

endmodule
