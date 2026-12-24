module decoder (
    input  logic [31:0] instruction,
    output logic reg_write, alu_src,
    output logic [3:0] alu_control,
    output logic mem_read, mem_write, mem_to_reg, branch, branch_ne, jump,
    output logic uses_rs1, uses_rs2, jalr, auipc, lui, illegal,
    output logic ecall, ebreak
);
    wire [6:0] opcode = instruction[6:0];
    wire [2:0] funct3 = instruction[14:12];
    wire [6:0] funct7 = instruction[31:25];

    always_comb begin
        reg_write = 0;
        alu_src = 0;
        alu_control = 0;
        mem_read = 0;
        mem_write = 0;
        branch = 0;
        jump = 0;
        uses_rs1 = 0;
        uses_rs2 = 0;
        jalr = 0;
        auipc = 0;
        lui = 0;
        illegal = 0;
        ecall = 0;
        ebreak = 0;

        case (opcode)
            7'h33, 7'h13: begin
                // Immediate ALU instructions use funct7 only for shift encodings.
                if (opcode == 7'h33 || funct3 == 1 || funct3 == 5)
                    illegal = funct7 != 0 &&
                              !(funct7 == 7'h20 &&
                                (funct3 == 5 || (opcode == 7'h33 && funct3 == 0)));
                if (!illegal) begin
                    uses_rs1 = 1;
                    uses_rs2 = opcode == 7'h33;
                    alu_src = !uses_rs2;
                    reg_write = 1;
                    case (funct3)
                        0: alu_control = uses_rs2 && instruction[30] ? 4'd1 : 4'd0;
                        1: alu_control = 4'd7;
                        2: alu_control = 4'd5;
                        3: alu_control = 4'd6;
                        4: alu_control = 4'd4;
                        5: alu_control = instruction[30] ? 4'd9 : 4'd8;
                        6: alu_control = 4'd3;
                        7: alu_control = 4'd2;
                    endcase
                end
            end
            7'h03: begin
                illegal = !(funct3 <= 2 || funct3 == 4 || funct3 == 5);
                if (!illegal) begin
                    uses_rs1 = 1;
                    alu_src = 1;
                    reg_write = 1;
                    mem_read = 1;
                end
            end
            7'h23: begin
                illegal = funct3 > 2;
                if (!illegal) begin
                    uses_rs1 = 1;
                    uses_rs2 = 1;
                    alu_src = 1;
                    mem_write = 1;
                end
            end
            7'h63: begin
                illegal = funct3 == 2 || funct3 == 3;
                if (!illegal) begin
                    uses_rs1 = 1;
                    uses_rs2 = 1;
                    branch = 1;
                    alu_control = 4'd1;
                end
            end
            7'h6f: begin
                jump = 1;
                reg_write = 1;
            end
            7'h67: begin
                illegal = funct3 != 0;
                if (!illegal) begin
                    jump = 1;
                    jalr = 1;
                    uses_rs1 = 1;
                    reg_write = 1;
                end
            end
            7'h37, 7'h17: begin
                lui = opcode == 7'h37;
                auipc = !lui;
                reg_write = 1;
                alu_src = 1;
            end
            7'h0f: illegal = funct3 != 0; // FENCE with ordered, single-core local memory
            7'h73: begin
                ecall = instruction == 32'h00000073;
                ebreak = instruction == 32'h00100073;
                illegal = !(ecall || ebreak);
            end
            default: illegal = 1;
        endcase
        mem_to_reg = mem_read;
        branch_ne = branch && funct3 == 1;
    end
endmodule
