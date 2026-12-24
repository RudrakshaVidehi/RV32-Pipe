
module pc (
    input  logic        clk,
    input  logic        reset,
    input  logic        pc_enable,
    input  logic        pc_select,
    input  logic [31:0] branch_target,
    output logic [31:0] pc_out
);

    always_ff @(posedge clk) begin

        if (reset) begin
            pc_out <= 32'd0;
        end

        else if (pc_enable) begin

            if (pc_select)
                pc_out <= branch_target;
            else
                pc_out <= pc_out + 32'd4;

        end

    end

endmodule
