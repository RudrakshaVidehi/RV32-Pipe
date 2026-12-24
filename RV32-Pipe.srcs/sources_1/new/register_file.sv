module register_file (
    input  logic        clk, reset,
    input  logic [4:0] debug_addr,
    output logic [31:0] debug_data,
    input  logic        reg_write,
    input  logic [4:0]  read_addr1,
    input  logic [4:0]  read_addr2,
    input  logic [4:0]  write_addr,
    input  logic [31:0] write_data,
    output logic [31:0] read_data1,
    output logic [31:0] read_data2
);

    logic [31:0] registers [0:31];

    always_ff @(posedge clk) begin
        if (reset) begin
            for (int i = 0; i < 32; i++) registers[i] <= 0;
        end else if (reg_write && write_addr != 5'd0)
            registers[write_addr] <= write_data;
    end

    always_comb begin
        debug_data = debug_addr == 0 ? 32'd0 : registers[debug_addr];
        read_data1 = (read_addr1 == 5'd0) ? 32'd0 : registers[read_addr1];
        read_data2 = (read_addr2 == 5'd0) ? 32'd0 : registers[read_addr2];
    end

endmodule