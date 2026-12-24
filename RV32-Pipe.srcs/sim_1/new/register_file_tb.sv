`timescale 1ns / 1ps

module register_file_tb;

    logic clk;
    logic reg_write;
    logic [4:0] read_addr1, read_addr2, write_addr;
    logic [31:0] write_data;
    logic [31:0] read_data1, read_data2;

    register_file dut (
        .debug_data(),
        .clk(clk),
        .reset(1'b0),
        .debug_addr(5'd0),
        .reg_write(reg_write),
        .read_addr1(read_addr1),
        .read_addr2(read_addr2),
        .write_addr(write_addr),
        .write_data(write_data),
        .read_data1(read_data1),
        .read_data2(read_data2)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        reg_write = 0;
        read_addr1 = 0;
        read_addr2 = 0;
        write_addr = 0;
        write_data = 0;

        // Write 10 into x1
        @(negedge clk);
        reg_write = 1;
        write_addr = 1;
        write_data = 10;

        // Write 20 into x2
        @(negedge clk);
        write_addr = 2;
        write_data = 20;

        // Stop writing and read x1, x2
        @(negedge clk);
        reg_write = 0;
        read_addr1 = 1;
        read_addr2 = 2;
        #1;

        if (read_data1 !== 10 || read_data2 !== 20)
            $fatal(1, "FAIL: x1=%0d, x2=%0d", read_data1, read_data2);

        // x0 must always read as zero
        read_addr1 = 0;
        #1;

        if (read_data1 !== 0)
            $fatal(1, "FAIL: x0 is not zero");

        $display("PASS: Register file basic tests passed.");
        $finish;
    end

endmodule