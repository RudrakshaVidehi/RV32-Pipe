module riscv_cpu #(
    parameter integer ROM_WORDS = 128,
    parameter integer RAM_WORDS = 256,
    parameter PROGRAM_IMAGE = ""
)(
    input  logic clk, reset, step_enable,
    input  logic [4:0] debug_reg_addr,
    output logic [31:0] debug_reg_data, fetch_pc, fetch_instruction,
    output logic stall, flush, branch_taken,
    output logic halted,
    output logic [2:0] halt_reason,
    output logic [31:0] halt_pc,
    output logic wb_write,
    output logic [4:0] wb_rd,
    output logic [31:0] wb_data
);
    localparam [2:0] STOP_ILLEGAL = 1, STOP_ECALL = 2, STOP_EBREAK = 3,
                     STOP_INSTRUCTION_ADDRESS = 4, STOP_DATA_ADDRESS = 5;
    logic id_valid, ex_valid, mem_valid, wb_valid;
    logic [31:0] id_pc, ex_pc, mem_pc, wb_pc;
    logic [31:0] id_instruction, ex_instruction, mem_instruction, wb_instruction;
    wire [4:0] id_rs1 = id_instruction[19:15];
    wire [4:0] id_rs2 = id_instruction[24:20];
    wire [4:0] id_rd = id_instruction[11:7];
    logic [4:0] ex_rs1, ex_rs2, ex_rd, mem_rd;
    logic [31:0] id_rs1_data, id_rs2_data, id_imm;
    logic [31:0] ex_rs1_data, ex_rs2_data, ex_imm;
    logic id_uses_rs1, id_uses_rs2, id_illegal, id_ecall, id_ebreak;
    logic id_reg_write, id_alu_src, id_load, id_store, id_mem_to_reg, id_branch, id_jump;
    logic ex_reg_write, ex_alu_src, ex_load, ex_store, ex_mem_to_reg, ex_branch, ex_jump;
    logic mem_reg_write, mem_load, mem_store, mem_to_reg;
    logic wb_reg_write, wb_mem_to_reg;
    logic [3:0] id_alu_control, ex_alu_control;
    logic [1:0] forward_a, forward_b;
    logic [31:0] forwarded_rs1, forwarded_rs2, alu_a, alu_b, alu_result;
    logic [31:0] ex_result, redirect_target;
    logic [31:0] mem_address, mem_write_data, mem_read_data, wb_result, wb_load_data;

    logic redirect, mem_fault;
    logic [2:0] id_stop, ex_stop, ex_fault;
    wire active = step_enable && !reset;
    wire stop_now = mem_fault || (ex_valid && ex_fault != 0);
    wire fetch_enable = active && !halted && !stop_now && (!stall || redirect);
    assign flush = active && !halted && (redirect || stop_now);
    assign wb_write = active && wb_valid && wb_reg_write && wb_rd != 0;
    assign wb_data = wb_mem_to_reg ? wb_load_data : wb_result;

    // IF: an EX redirect takes precedence over holding the front end.
    pc program_counter (
        .clk, .reset, .pc_enable(fetch_enable), .pc_select(redirect),
        .branch_target(redirect_target), .pc_out(fetch_pc)
    );
    instruction_memory #(.USE_IMAGE(1), .WORDS(ROM_WORDS), .IMAGE(PROGRAM_IMAGE)) imem (
        .address(fetch_pc), .instruction(fetch_instruction)
    );
    if_id_register fetch_decode (
        .clk, .reset, .enable(fetch_enable), .flush,
        .pc_in(fetch_pc), .instruction_in(fetch_instruction),
        .pc_out(id_pc), .instruction_out(id_instruction), .valid_out(id_valid)
    );

    // ID: the explicit WB bypass covers a same-edge register read and write.
    decoder decode (
        .instruction(id_instruction), .reg_write(id_reg_write), .alu_src(id_alu_src),
        .alu_control(id_alu_control), .mem_read(id_load), .mem_write(id_store),
        .mem_to_reg(id_mem_to_reg), .branch(id_branch), .branch_ne(), .jump(id_jump),
        .uses_rs1(id_uses_rs1), .uses_rs2(id_uses_rs2), .jalr(), .auipc(), .lui(),
        .illegal(id_illegal), .ecall(id_ecall), .ebreak(id_ebreak)
    );
    imm_gen immediates (.instruction(id_instruction), .immediate(id_imm));
    register_file registers (
        .clk, .reset, .reg_write(wb_write), .write_addr(wb_rd), .write_data(wb_data),
        .read_addr1(id_rs1), .read_addr2(id_rs2),
        .read_data1(id_rs1_data), .read_data2(id_rs2_data),
        .debug_addr(debug_reg_addr), .debug_data(debug_reg_data)
    );
    hazard_detection hazards (
        .id_ex_mem_read(ex_valid && ex_load), .id_ex_rd(ex_rd),
        .if_id_rs1(id_rs1), .if_id_rs2(id_rs2),
        .if_id_uses_rs1(id_valid && id_uses_rs1), .if_id_uses_rs2(id_valid && id_uses_rs2),
        .stall
    );

    always_comb begin
        id_stop = 0;
        if (id_pc >= 4 * ROM_WORDS || id_pc[1:0] != 0) id_stop = STOP_INSTRUCTION_ADDRESS;
        else if (id_illegal) id_stop = STOP_ILLEGAL;
        else if (id_ecall) id_stop = STOP_ECALL;
        else if (id_ebreak) id_stop = STOP_EBREAK;
    end

    wire bubble_ex = active && (stall || flush || halted);
    always_ff @(posedge clk)
        if (reset || bubble_ex) ex_stop <= 0;
        else if (active) ex_stop <= id_stop;

    id_ex_register decode_execute (
        .clk, .reset, .enable(active), .flush(bubble_ex),
        .valid_in(id_valid), .instruction_in(id_instruction),
        .pc_in(id_pc),
        .reg_data1_in(wb_write && wb_rd == id_rs1 ? wb_data : id_rs1_data),
        .reg_data2_in(wb_write && wb_rd == id_rs2 ? wb_data : id_rs2_data),
        .immediate_in(id_imm), .rs1_in(id_rs1), .rs2_in(id_rs2), .rd_in(id_rd),
        .reg_write_in(id_reg_write), .alu_src_in(id_alu_src), .alu_control_in(id_alu_control),
        .mem_read_in(id_load), .mem_write_in(id_store), .mem_to_reg_in(id_mem_to_reg),
        .branch_in(id_branch), .branch_ne_in(1'b0), .jump_in(id_jump),
        .valid_out(ex_valid), .instruction_out(ex_instruction), .pc_out(ex_pc),
        .reg_data1_out(ex_rs1_data), .reg_data2_out(ex_rs2_data),
        .immediate_out(ex_imm), .rs1_out(ex_rs1), .rs2_out(ex_rs2), .rd_out(ex_rd),
        .reg_write_out(ex_reg_write), .alu_src_out(ex_alu_src), .alu_control_out(ex_alu_control),
        .mem_read_out(ex_load), .mem_write_out(ex_store), .mem_to_reg_out(ex_mem_to_reg),
        .branch_out(ex_branch), .branch_ne_out(), .jump_out(ex_jump)
    );

    // EX: the forwarded operands also feed the branch, JALR and store paths.
    forwarding_unit forwarding (
        .id_ex_rs1(ex_rs1), .id_ex_rs2(ex_rs2),
        .ex_mem_reg_write(mem_valid && mem_reg_write), .ex_mem_rd(mem_rd),
        .ex_mem_mem_to_reg(mem_to_reg),
        .mem_wb_reg_write(wb_valid && wb_reg_write), .mem_wb_rd(wb_rd),
        .forward_a, .forward_b
    );
    alu_input_mux operands (
        .reg_data1(ex_rs1_data), .reg_data2(ex_rs2_data), .immediate(ex_imm),
        .ex_mem_result(mem_address), .mem_wb_result(wb_data),
        .forward_a, .forward_b, .alu_src(ex_alu_src),
        .alu_a(forwarded_rs1), .alu_b, .forwarded_b(forwarded_rs2)
    );
    assign alu_a = ex_instruction[6:0] == 7'h17 ? ex_pc :
                   ex_instruction[6:0] == 7'h37 ? 32'd0 : forwarded_rs1;
    alu execution (.a(alu_a), .b(alu_b), .alu_control(ex_alu_control), .result(alu_result));
    branch_control branches (
        .branch(ex_valid && ex_branch), .funct3(ex_instruction[14:12]),
        .reg_data1(forwarded_rs1), .reg_data2(forwarded_rs2), .branch_taken
    );
    assign redirect = branch_taken || (ex_valid && ex_jump);
    assign redirect_target = ex_instruction[6:0] == 7'h67 ?
                             (forwarded_rs1 + ex_imm) & 32'hfffffffe : ex_pc + ex_imm;
    assign ex_result = ex_jump ? ex_pc + 4 : alu_result;
    assign ex_fault = redirect && redirect_target[1:0] != 0 ?
                      STOP_INSTRUCTION_ADDRESS : ex_stop;

    // A fault suppresses the faulting instruction and younger instructions.
    // Older instructions already in MEM/WB may finish, including after halted goes high.
    always_ff @(posedge clk) begin
        if (reset) begin
            halted <= 0;
            halt_reason <= 0;
            halt_pc <= 0;
        end else if (active && !halted && stop_now) begin
            halted <= 1;
            halt_reason <= mem_fault ? STOP_DATA_ADDRESS : ex_fault;
            halt_pc <= mem_fault ? mem_pc : ex_pc;
        end
    end

    ex_mem_register execute_memory (
        .clk, .reset, .enable(active), .flush(active && (halted || stop_now)),
        .valid_in(ex_valid), .instruction_in(ex_instruction), .pc_in(ex_pc),
        .alu_result_in(ex_result), .reg_data2_in(forwarded_rs2), .rd_in(ex_rd),
        .reg_write_in(ex_reg_write), .mem_read_in(ex_load), .mem_write_in(ex_store),
        .mem_to_reg_in(ex_mem_to_reg),
        .valid_out(mem_valid), .instruction_out(mem_instruction), .pc_out(mem_pc),
        .alu_result_out(mem_address), .reg_data2_out(mem_write_data), .rd_out(mem_rd),
        .reg_write_out(mem_reg_write), .mem_read_out(mem_load), .mem_write_out(mem_store),
        .mem_to_reg_out(mem_to_reg)
    );

    // MEM/WB: asynchronous load data becomes available for the following WB cycle.
    data_memory #(.WORDS(RAM_WORDS)) dmem (
        .clk, .mem_read(mem_valid && mem_load), .mem_write(active && mem_valid && mem_store),
        .address(mem_address), .write_data(mem_write_data), .funct3(mem_instruction[14:12]),
        .read_data(mem_read_data), .access_fault(mem_fault)
    );
    mem_wb_register memory_writeback (
        .clk, .reset, .enable(active), .flush(active && mem_fault),
        .valid_in(mem_valid), .instruction_in(mem_instruction), .pc_in(mem_pc),
        .alu_result_in(mem_address), .mem_data_in(mem_read_data), .rd_in(mem_rd),
        .reg_write_in(mem_reg_write), .mem_to_reg_in(mem_to_reg),
        .valid_out(wb_valid), .instruction_out(wb_instruction), .pc_out(wb_pc),
        .alu_result_out(wb_result), .mem_data_out(wb_load_data), .rd_out(wb_rd),
        .reg_write_out(wb_reg_write), .mem_to_reg_out(wb_mem_to_reg)
    );
endmodule
