
module instruction_memory #(
    parameter bit USE_IMAGE = 0,
    parameter integer WORDS = 128,
    parameter IMAGE = ""
) (
    input  logic [31:0] address,
    output logic [31:0] instruction
);

    if (USE_IMAGE) begin : program_rom
        localparam integer INDEX_BITS = WORDS > 1 ? $clog2(WORDS) : 1;
        logic [31:0] words [0:WORDS-1];
        initial begin
            for (int i = 0; i < WORDS; i++) words[i] = 0;
            if (IMAGE != "") $readmemh(IMAGE, words);
        end
        always_comb begin
            instruction = 0;
            if (address < 4 * WORDS && address[1:0] == 0)
                instruction = words[address[INDEX_BITS+1:2]];
        end
    end else begin : original_demo
    always_comb begin

        // Default instruction: NOP
        instruction = 32'h00000013;

        // Instructions are stored at byte addresses
        case (address)

            // ADDI x1, x0, 10
            32'd0:  instruction = 32'h00A00093;

            // ADDI x2, x0, 20
            32'd4:  instruction = 32'h01400113;

            // ADD x3, x1, x2
            32'd8:  instruction = 32'h002081B3;

            // SUB x4, x3, x1
            32'd12: instruction = 32'h40118233;

            // AND x5, x1, x2
            32'd16: instruction = 32'h0020F2B3;

            // OR x6, x1, x2
            32'd20: instruction = 32'h0020E333;

            // XOR x7, x1, x2
            32'd24: instruction = 32'h0020C3B3;

            // All other addresses return NOP
            default: instruction = 32'h00000013;

        endcase

    end

    end
endmodule
