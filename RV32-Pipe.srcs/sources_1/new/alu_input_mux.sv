
module alu_input_mux (
    // Original data from ID/EX register
    input logic [31:0] reg_data1,
    input logic [31:0] reg_data2,

    // Immediate value
    input logic [31:0] immediate,

    // Results from later pipeline stages
    input logic [31:0] ex_mem_result,
    input logic [31:0] mem_wb_result,

    // Forwarding selection signals
    input logic [1:0] forward_a,
    input logic [1:0] forward_b,

    // Select register data or immediate for ALU input B
    input logic alu_src,

    // Final ALU inputs
    output logic [31:0] alu_a,
    output logic [31:0] alu_b,
    output logic [31:0] forwarded_b
);

    logic [31:0] forwarded_a;

    always_comb begin

        // Select the correct value for ALU input A
        case (forward_a)
            2'b00: forwarded_a = reg_data1;
            2'b10: forwarded_a = ex_mem_result;
            2'b01: forwarded_a = mem_wb_result;
            default: forwarded_a = reg_data1;
        endcase

        // Select the correct value for ALU input B
        case (forward_b)
            2'b00: forwarded_b = reg_data2;
            2'b10: forwarded_b = ex_mem_result;
            2'b01: forwarded_b = mem_wb_result;
            default: forwarded_b = reg_data2;
        endcase

        // ALU input A always uses the selected register data
        alu_a = forwarded_a;

        // ALU input B uses register data or immediate value
        if (alu_src)
            alu_b = immediate;
        else
            alu_b = forwarded_b;

    end

endmodule
