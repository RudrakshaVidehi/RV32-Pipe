
module if_id_register (
    input logic clk,
    input logic reset,
    input logic enable,
    input logic flush,
    output logic valid_out,

    input logic [31:0] pc_in,
    input logic [31:0] instruction_in,

    output logic [31:0] pc_out,
    output logic [31:0] instruction_out
);

    always_ff @(posedge clk) begin
        if (reset) begin
            valid_out <= 0;
            pc_out <= 32'd0;
            instruction_out <= 32'h00000013;
        end
        else if (flush) begin
            valid_out <= 0;
            pc_out <= 32'd0;
            instruction_out <= 32'h00000013;
        end
        else if (enable) begin
            valid_out <= 1;
            pc_out <= pc_in;
            instruction_out <= instruction_in;
        end
    end

endmodule
