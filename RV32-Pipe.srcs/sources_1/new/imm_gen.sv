
module imm_gen (
    input  logic [31:0] instruction,
    output logic [31:0] immediate
);

    logic [6:0] opcode;

    always_comb begin

        opcode = instruction[6:0];

        // Default immediate
        immediate = 32'd0;

        case (opcode)

            // I-type: ADDI, ANDI, ORI, XORI, LW
            7'b0010011,
            7'b1100111,
            7'b0000011: begin
                immediate = {{20{instruction[31]}},
                             instruction[31:20]};
            end

            // S-type: SW
            7'b0100011: begin
                immediate = {{20{instruction[31]}},
                             instruction[31:25],
                             instruction[11:7]};
            end

            // B-type: BEQ, BNE
            7'b1100011: begin
                immediate = {{19{instruction[31]}},
                             instruction[31],
                             instruction[7],
                             instruction[30:25],
                             instruction[11:8],
                             1'b0};
            end

            // J-type: JAL
            7'b1101111: begin
                immediate = {{11{instruction[31]}},
                             instruction[31],
                             instruction[19:12],
                             instruction[20],
                             instruction[30:21],
                             1'b0};
            end

            7'h37, 7'h17: immediate = {instruction[31:12], 12'b0};

            default: begin
                immediate = 32'd0;
            end

        endcase
    end

endmodule
