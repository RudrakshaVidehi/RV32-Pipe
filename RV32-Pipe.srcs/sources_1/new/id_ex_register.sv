
module id_ex_register (
    input logic clk,
    input logic reset,
    input logic enable,
    input logic flush,
    input logic valid_in,
    input logic [31:0] instruction_in,
    output logic valid_out,
    output logic [31:0] instruction_out,

    // PC values
    input logic [31:0] pc_in,

    // Register data
    input logic [31:0] reg_data1_in,
    input logic [31:0] reg_data2_in,

    // Immediate value
    input logic [31:0] immediate_in,

    // Register numbers
    input logic [4:0] rs1_in,
    input logic [4:0] rs2_in,
    input logic [4:0] rd_in,

    // Control signals
    input logic reg_write_in,
    input logic alu_src_in,
    input logic [3:0] alu_control_in,
    input logic mem_read_in,
    input logic mem_write_in,
    input logic mem_to_reg_in,
    input logic branch_in,
    input logic branch_ne_in,
    input logic jump_in,

    // PC output
    output logic [31:0] pc_out,

    // Register data outputs
    output logic [31:0] reg_data1_out,
    output logic [31:0] reg_data2_out,

    // Immediate output
    output logic [31:0] immediate_out,

    // Register number outputs
    output logic [4:0] rs1_out,
    output logic [4:0] rs2_out,
    output logic [4:0] rd_out,

    // Control signal outputs
    output logic reg_write_out,
    output logic alu_src_out,
    output logic [3:0] alu_control_out,
    output logic mem_read_out,
    output logic mem_write_out,
    output logic mem_to_reg_out,
    output logic branch_out,
    output logic branch_ne_out,
    output logic jump_out
);

    always_ff @(posedge clk) begin

        if (reset || flush) begin
            valid_out <= 0;
            instruction_out <= 32'h00000013;
            pc_out <= 32'd0;

            reg_data1_out <= 32'd0;
            reg_data2_out <= 32'd0;
            immediate_out <= 32'd0;

            rs1_out <= 5'd0;
            rs2_out <= 5'd0;
            rd_out <= 5'd0;

            reg_write_out <= 0;
            alu_src_out <= 0;
            alu_control_out <= 4'b0000;
            mem_read_out <= 0;
            mem_write_out <= 0;
            mem_to_reg_out <= 0;
            branch_out <= 0;
            branch_ne_out <= 0;
            jump_out <= 0;
        end

        else if (enable) begin
            valid_out <= valid_in;
            instruction_out <= instruction_in;
            pc_out <= pc_in;

            reg_data1_out <= reg_data1_in;
            reg_data2_out <= reg_data2_in;
            immediate_out <= immediate_in;

            rs1_out <= rs1_in;
            rs2_out <= rs2_in;
            rd_out <= rd_in;

            reg_write_out <= reg_write_in;
            alu_src_out <= alu_src_in;
            alu_control_out <= alu_control_in;
            mem_read_out <= mem_read_in;
            mem_write_out <= mem_write_in;
            mem_to_reg_out <= mem_to_reg_in;
            branch_out <= branch_in;
            branch_ne_out <= branch_ne_in;
            jump_out <= jump_in;
        end

    end

endmodule
