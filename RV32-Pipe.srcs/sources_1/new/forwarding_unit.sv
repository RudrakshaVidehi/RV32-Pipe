
module forwarding_unit (

    // Source registers used by EX stage
    input logic [4:0] id_ex_rs1,
    input logic [4:0] id_ex_rs2,

    // EX/MEM stage information
    input logic ex_mem_reg_write,
    input logic [4:0] ex_mem_rd,
    input logic ex_mem_mem_to_reg,

    // MEM/WB stage information
    input logic mem_wb_reg_write,
    input logic [4:0] mem_wb_rd,

    // Forwarding selections
    output logic [1:0] forward_a,
    output logic [1:0] forward_b
);

    always_comb begin

        // Default: use original register data
        forward_a = 2'b00;
        forward_b = 2'b00;

        // Forward source register 1
        if (ex_mem_reg_write &&
            !ex_mem_mem_to_reg &&
            ex_mem_rd != 5'd0 &&
            ex_mem_rd == id_ex_rs1) begin

            forward_a = 2'b10;
        end
        else if (mem_wb_reg_write &&
                 mem_wb_rd != 5'd0 &&
                 mem_wb_rd == id_ex_rs1) begin

            forward_a = 2'b01;
        end

        // Forward source register 2
        if (ex_mem_reg_write &&
            !ex_mem_mem_to_reg &&
            ex_mem_rd != 5'd0 &&
            ex_mem_rd == id_ex_rs2) begin

            forward_b = 2'b10;
        end
        else if (mem_wb_reg_write &&
                 mem_wb_rd != 5'd0 &&
                 mem_wb_rd == id_ex_rs2) begin

            forward_b = 2'b01;
        end

    end

endmodule