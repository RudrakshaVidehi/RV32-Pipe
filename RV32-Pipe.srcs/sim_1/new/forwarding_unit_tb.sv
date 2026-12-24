`timescale 1ns / 1ps

module forwarding_unit_tb;

    logic [4:0] id_ex_rs1;
    logic [4:0] id_ex_rs2;

    logic ex_mem_reg_write;
    logic [4:0] ex_mem_rd;
    logic ex_mem_mem_to_reg;

    logic mem_wb_reg_write;
    logic [4:0] mem_wb_rd;

    logic [1:0] forward_a;
    logic [1:0] forward_b;

    forwarding_unit dut (
        .id_ex_rs1(id_ex_rs1),
        .id_ex_rs2(id_ex_rs2),
        .ex_mem_reg_write(ex_mem_reg_write),
        .ex_mem_rd(ex_mem_rd),
        .ex_mem_mem_to_reg(ex_mem_mem_to_reg),
        .mem_wb_reg_write(mem_wb_reg_write),
        .mem_wb_rd(mem_wb_rd),
        .forward_a(forward_a),
        .forward_b(forward_b)
    );

    initial begin

        // Test 1: No forwarding
        id_ex_rs1 = 5'd1;
        id_ex_rs2 = 5'd2;
        ex_mem_reg_write = 0;
        ex_mem_rd = 5'd3;
        ex_mem_mem_to_reg = 0;
        mem_wb_reg_write = 0;
        mem_wb_rd = 5'd4;
        #10;

        if (forward_a !== 2'b00 || forward_b !== 2'b00)
            $fatal(1, "FAIL: No forwarding");

        $display("PASS: No forwarding");

        // Test 2: Forward from EX/MEM to source 1
        ex_mem_reg_write = 1;
        ex_mem_rd = 5'd1;
        ex_mem_mem_to_reg = 0;
        #10;

        if (forward_a !== 2'b10)
            $fatal(1, "FAIL: EX/MEM to source 1");

        $display("PASS: EX/MEM to source 1");

        // Test 3: Forward from EX/MEM to source 2
        ex_mem_rd = 5'd2;
        #10;

        if (forward_b !== 2'b10)
            $fatal(1, "FAIL: EX/MEM to source 2");

        $display("PASS: EX/MEM to source 2");

        // Test 4: Forward from MEM/WB to source 1
        ex_mem_reg_write = 0;
        mem_wb_reg_write = 1;
        mem_wb_rd = 5'd1;
        #10;

        if (forward_a !== 2'b01)
            $fatal(1, "FAIL: MEM/WB to source 1");

        $display("PASS: MEM/WB to source 1");

        // Test 5: Forward from MEM/WB to source 2
        mem_wb_rd = 5'd2;
        #10;

        if (forward_b !== 2'b01)
            $fatal(1, "FAIL: MEM/WB to source 2");

        $display("PASS: MEM/WB to source 2");

        // Test 6: EX/MEM takes priority over MEM/WB
        ex_mem_reg_write = 1;
        ex_mem_rd = 5'd1;
        ex_mem_mem_to_reg = 0;
        mem_wb_reg_write = 1;
        mem_wb_rd = 5'd1;
        #10;

        if (forward_a !== 2'b10)
            $fatal(1, "FAIL: EX/MEM priority");

        $display("PASS: EX/MEM priority");

        // Test 7: Never forward register x0
        id_ex_rs1 = 5'd0;
        ex_mem_rd = 5'd0;
        mem_wb_rd = 5'd0;
        #10;

        if (forward_a !== 2'b00)
            $fatal(1, "FAIL: x0 forwarding");

        $display("PASS: x0 forwarding blocked");

        // Test 8: Do not forward a load address from EX/MEM
        id_ex_rs1 = 5'd3;
        ex_mem_rd = 5'd3;
        ex_mem_mem_to_reg = 1;
        ex_mem_reg_write = 1;
        mem_wb_reg_write = 0;
        #10;

        if (forward_a !== 2'b00)
            $fatal(1, "FAIL: Load address forwarded");

        $display("PASS: Load address forwarding blocked");

        // Test 9: Load data can be forwarded from MEM/WB
        mem_wb_reg_write = 1;
        mem_wb_rd = 5'd3;
        #10;

        if (forward_a !== 2'b01)
            $fatal(1, "FAIL: Load data from MEM/WB");

        $display("PASS: Load data selected from MEM/WB");

        $display("ALL FORWARDING UNIT TESTS PASSED");
        $finish;

    end

endmodule
