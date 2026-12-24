
module branch_control (
    input logic branch,
    input logic [2:0] funct3,

    input logic [31:0] reg_data1,
    input logic [31:0] reg_data2,

    output logic branch_taken
);

    always_comb begin
        branch_taken = 0;
        if (branch) begin
            case (funct3)
                0: branch_taken = reg_data1 == reg_data2;
                1: branch_taken = reg_data1 != reg_data2;
                4: branch_taken = $signed(reg_data1) < $signed(reg_data2);
                5: branch_taken = $signed(reg_data1) >= $signed(reg_data2);
                6: branch_taken = reg_data1 < reg_data2;
                7: branch_taken = reg_data1 >= reg_data2;
                default: branch_taken = 0;
            endcase
        end
    end
endmodule
