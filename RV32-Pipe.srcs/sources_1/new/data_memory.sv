module data_memory #(
    parameter integer WORDS = 256
)(
    input  logic clk, mem_read, mem_write,
    input  logic [31:0] address, write_data,
    input  logic [2:0] funct3,
    output logic [31:0] read_data,
    output logic access_fault
);
    localparam integer INDEX_BITS = WORDS > 1 ? $clog2(WORDS) : 1;
    logic [31:0] memory [0:WORDS-1];
    wire [INDEX_BITS-1:0] index = address[INDEX_BITS+1:2];
    wire in_range = address < 4 * WORDS;
    wire [4:0] shift = {address[1:0], 3'b000};
    logic aligned;
    logic [31:0] read_word, shifted;
    logic [3:0] byte_enable;

    // Power-on contents on FPGA. A warm CPU reset leaves RAM unchanged.
    initial
        for (int i = 0; i < WORDS; i++) memory[i] = 0;

    always_comb begin
        case (funct3)
            0, 4: aligned = 1;
            1, 5: aligned = !address[0];
            2: aligned = address[1:0] == 0;
            default: aligned = 0;
        endcase
        access_fault = (mem_read || mem_write) &&
                       (!in_range || !aligned || (mem_write && funct3 > 2));
        case (funct3)
            0: byte_enable = 4'b0001 << address[1:0];
            1: byte_enable = 4'b0011 << address[1:0];
            2: byte_enable = 4'b1111;
            default: byte_enable = 0;
        endcase
    end

    wire [31:0] shifted_write = write_data << shift;
    for (genvar lane = 0; lane < 4; lane++) begin : write_lane
        always_ff @(posedge clk)
            if (mem_write && !access_fault && byte_enable[lane])
                memory[index][8*lane +: 8] <= shifted_write[8*lane +: 8];
    end

    always_comb begin
        read_word = memory[index];
        shifted = read_word >> shift;
        read_data = 0;
        if (mem_read && !access_fault) begin
            case (funct3)
                0: read_data = {{24{shifted[7]}}, shifted[7:0]};
                1: read_data = {{16{shifted[15]}}, shifted[15:0]};
                2: read_data = read_word;
                4: read_data = {24'b0, shifted[7:0]};
                5: read_data = {16'b0, shifted[15:0]};
                default: read_data = 0;
            endcase
        end
    end
endmodule
