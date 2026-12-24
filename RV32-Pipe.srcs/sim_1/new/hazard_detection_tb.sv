`timescale 1ns / 1ps

module hazard_detection_tb;

    logic id_ex_mem_read;
    logic [4:0] id_ex_rd;

    logic [4:0] if_id_rs1;
    logic [4:0] if_id_rs2;

    logic if_id_uses_rs1;
    logic if_id_uses_rs2;

    logic stall;

    hazard_detection dut (
        .id_ex_mem_read(id_ex_mem_read),
        .id_ex_rd(id_ex_rd),
        .if_id_rs1(if_id_rs1),
        .if_id_rs2(if_id_rs2),
        .if_id_uses_rs1(if_id_uses_rs1),
        .if_id_uses_rs2(if_id_uses_rs2),
        .stall(stall)
    );

    initial begin

        // Test 1: No memory read
        id_ex_mem_read = 0;
        id_ex_rd = 5'd5;
        if_id_rs1 = 5'd5;
        if_id_rs2 = 5'd2;
        if_id_uses_rs1 = 1;
        if_id_uses_rs2 = 1;
        #10;

        if (stall !== 0)
            $fatal(1, "FAIL: No memory read");

        $display("PASS: No memory read");

        // Test 2: Hazard through rs1
        id_ex_mem_read = 1;
        id_ex_rd = 5'd5;
        if_id_rs1 = 5'd5;
        if_id_rs2 = 5'd2;
        if_id_uses_rs1 = 1;
        if_id_uses_rs2 = 1;
        #10;

        if (stall !== 1)
            $fatal(1, "FAIL: Hazard through rs1");

        $display("PASS: Hazard through rs1");

        // Test 3: Hazard through rs2
        id_ex_mem_read = 1;
        id_ex_rd = 5'd5;
        if_id_rs1 = 5'd1;
        if_id_rs2 = 5'd5;
        if_id_uses_rs1 = 1;
        if_id_uses_rs2 = 1;
        #10;

        if (stall !== 1)
            $fatal(1, "FAIL: Hazard through rs2");

        $display("PASS: Hazard through rs2");

        // Test 4: No matching register
        id_ex_mem_read = 1;
        id_ex_rd = 5'd5;
        if_id_rs1 = 5'd1;
        if_id_rs2 = 5'd2;
        if_id_uses_rs1 = 1;
        if_id_uses_rs2 = 1;
        #10;

        if (stall !== 0)
            $fatal(1, "FAIL: No matching register");

        $display("PASS: No matching register");

        // Test 5: Destination is x0
        id_ex_mem_read = 1;
        id_ex_rd = 5'd0;
        if_id_rs1 = 5'd0;
        if_id_rs2 = 5'd2;
        if_id_uses_rs1 = 1;
        if_id_uses_rs2 = 1;
        #10;

        if (stall !== 0)
            $fatal(1, "FAIL: Destination x0");

        $display("PASS: Destination x0");

        // Test 6: Both sources match
        id_ex_mem_read = 1;
        id_ex_rd = 5'd7;
        if_id_rs1 = 5'd7;
        if_id_rs2 = 5'd7;
        if_id_uses_rs1 = 1;
        if_id_uses_rs2 = 1;
        #10;

        if (stall !== 1)
            $fatal(1, "FAIL: Both sources match");

        $display("PASS: Both sources match");

        // Test 7: rs2 matches but is not used
        id_ex_mem_read = 1;
        id_ex_rd = 5'd5;
        if_id_rs1 = 5'd1;
        if_id_rs2 = 5'd5;
        if_id_uses_rs1 = 1;
        if_id_uses_rs2 = 0;
        #10;

        if (stall !== 0)
            $fatal(1, "FAIL: Unused rs2 caused stall");

        $display("PASS: Unused rs2 does not cause stall");

        $display("ALL HAZARD DETECTION TESTS PASSED");
        $finish;

    end

endmodule
