module hazard_detection (
    input logic id_ex_mem_read,
    input logic [4:0] id_ex_rd,

    input logic [4:0] if_id_rs1,
    input logic [4:0] if_id_rs2,

    input logic if_id_uses_rs1,
    input logic if_id_uses_rs2,

    output logic stall
);

    always_comb begin
        stall = 0;

        if (id_ex_mem_read && id_ex_rd != 5'd0) begin

            if (if_id_uses_rs1 && id_ex_rd == if_id_rs1)
                stall = 1;

            if (if_id_uses_rs2 && id_ex_rd == if_id_rs2)
                stall = 1;

        end
    end

endmodule