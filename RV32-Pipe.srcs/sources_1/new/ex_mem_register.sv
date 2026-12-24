
module ex_mem_register (
    input logic clk,
    input logic reset,
    input logic enable,
    input logic flush,
    input logic valid_in,
    input logic [31:0] instruction_in,
    output logic valid_out,
    output logic [31:0] instruction_out,

    // Program Counter
    input logic [31:0] pc_in,

    // ALU result and memory write data
    input logic [31:0] alu_result_in,
    input logic [31:0] reg_data2_in,

    // Destination register
    input logic [4:0] rd_in,

    // Control signals
    input logic reg_write_in,
    input logic mem_read_in,
    input logic mem_write_in,
    input logic mem_to_reg_in,

    // Outputs
    output logic [31:0] pc_out,
    output logic [31:0] alu_result_out,
    output logic [31:0] reg_data2_out,
    output logic [4:0] rd_out,

    output logic reg_write_out,
    output logic mem_read_out,
    output logic mem_write_out,
    output logic mem_to_reg_out
);

    always_ff @(posedge clk) begin

        if (reset || flush) begin
            valid_out <= 0;
            instruction_out <= 32'h00000013;
            pc_out <= 32'd0;
            alu_result_out <= 32'd0;
            reg_data2_out <= 32'd0;
            rd_out <= 5'd0;

            reg_write_out <= 0;
            mem_read_out <= 0;
            mem_write_out <= 0;
            mem_to_reg_out <= 0;
        end

        else if (enable) begin
            valid_out <= valid_in;
            instruction_out <= instruction_in;
            pc_out <= pc_in;
            alu_result_out <= alu_result_in;
            reg_data2_out <= reg_data2_in;
            rd_out <= rd_in;

            reg_write_out <= reg_write_in;
            mem_read_out <= mem_read_in;
            mem_write_out <= mem_write_in;
            mem_to_reg_out <= mem_to_reg_in;
        end

    end

endmodule
