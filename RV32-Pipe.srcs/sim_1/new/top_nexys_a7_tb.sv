`timescale 1ns / 1ps
module top_nexys_a7_tb;
    logic CLK100MHZ = 0, CPU_RESETN = 0, BTNC = 0, BTNU = 0, RUN_MODE = 0;
    logic [4:0] SW = 10;
    wire [15:0] LED;
    always #5 CLK100MHZ = ~CLK100MHZ;
    top_nexys_a7 #(.DEBOUNCE_CYCLES(3)) dut (
        .CA(), .CB(), .CC(), .CD(), .CE(), .CF(), .CG(), .DP(), .AN(),
        .CLK100MHZ, .CPU_RESETN, .BTNC, .BTNU, .RUN_MODE, .SW, .LED
    );

    task automatic cycles(input int n);
        repeat (n) @(negedge CLK100MHZ);
    endtask
    initial begin
        cycles(4);
        CPU_RESETN = 1;
        cycles(10);
        if (dut.fetch_pc !== 0) $fatal(1, "FAIL: paused board PC");
        BTNC = 1; cycles(1); BTNC = 0; cycles(8);
        if (dut.fetch_pc !== 0) $fatal(1, "FAIL: button pulse should be filtered");
        BTNC = 1; cycles(20);
        if (dut.fetch_pc !== 4) $fatal(1, "FAIL: hold should produce one step");
        BTNC = 0; cycles(8);
        RUN_MODE = 1;
        cycles(150);
        if (dut.register_value !== 55 || !LED[15] || !LED[14] || LED[13:11] !== 3)
            $fatal(1, "FAIL: demo x10=%h LEDs=%h", dut.register_value, LED);
        SW = 11; cycles(6);
        if (dut.register_value !== 56) $fatal(1, "FAIL: demo x11");
        RUN_MODE = 0; BTNU = 1; cycles(10);
        if (dut.fetch_pc !== 0 || LED[15] || LED[14]) $fatal(1, "FAIL: board reset");
        $display("PASS: Nexys A7 controls and demo ROM");
        $finish;
    end
endmodule
