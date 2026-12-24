
`timescale 1ns / 1ps

module data_memory_tb;

    logic clk;
    logic mem_read;
    logic mem_write;
    logic [31:0] address;
    logic [31:0] write_data;
    logic [31:0] read_data;

    data_memory dut (
        .access_fault(),
        .clk(clk),
        .funct3(3'b010),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .address(address),
        .write_data(write_data),
        .read_data(read_data)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        mem_read = 0;
        mem_write = 0;
        address = 0;
        write_data = 0;

        // Test 1: Write 100 at address 0
        @(negedge clk);
        mem_write = 1;
        address = 0;
        write_data = 100;

        @(posedge clk);
        #1;

        // Read from address 0
        @(negedge clk);
        mem_write = 0;
        mem_read = 1;
        address = 0;
        #1;

        if (read_data !== 32'd100)
            $fatal(1, "FAIL: Read after writing 100");
        $display("PASS: Write and read at address 0");

        // Test 2: Write 200 at address 4
        @(negedge clk);
        mem_read = 0;
        mem_write = 1;
        address = 4;
        write_data = 200;

        @(posedge clk);
        #1;

        // Read from address 4
        @(negedge clk);
        mem_write = 0;
        mem_read = 1;
        address = 4;
        #1;

        if (read_data !== 32'd200)
            $fatal(1, "FAIL: Read after writing 200");
        $display("PASS: Write and read at address 4");

        // Test 3: Check that address 0 still contains 100
        address = 0;
        #1;

        if (read_data !== 32'd100)
            $fatal(1, "FAIL: First memory value changed");
        $display("PASS: Different memory addresses store different data");

        // Test 4: Read disabled
        mem_read = 0;
        #1;

        if (read_data !== 32'd0)
            $fatal(1, "FAIL: Read disabled");
        $display("PASS: Read disabled gives zero");

        // Test 5: Unaligned write should be ignored
        @(negedge clk);
        mem_write = 1;
        address = 1;
        write_data = 999;

        @(posedge clk);
        #1;

        // Check that address 0 was not changed
        @(negedge clk);
        mem_write = 0;
        mem_read = 1;
        address = 0;
        #1;

        if (read_data !== 32'd100)
            $fatal(1, "FAIL: Unaligned write changed memory");
        $display("PASS: Unaligned write is ignored");

        // Check unaligned read
        address = 1;
        #1;

        if (read_data !== 32'd0)
            $fatal(1, "FAIL: Unaligned read");
        $display("PASS: Unaligned read gives zero");

        $display("ALL DATA MEMORY BASIC TESTS PASSED");
        $finish;
    end

endmodule
