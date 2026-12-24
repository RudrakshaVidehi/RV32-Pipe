module top_nexys_a7 #(
    parameter integer DEBOUNCE_CYCLES = 1_000_000,
    parameter PROGRAM_IMAGE = "demo.mem"
)(
    input  logic CLK100MHZ, CPU_RESETN, BTNC, BTNU, RUN_MODE,
    input  logic [4:0] SW,
    output logic [15:0] LED,
    output logic CA, CB, CC, CD, CE, CF, CG, DP,
    output logic [7:0] AN
);
    localparam integer COUNT_BITS = DEBOUNCE_CYCLES > 1 ? $clog2(DEBOUNCE_CYCLES) : 1;
    (* ASYNC_REG = "TRUE" *) logic [1:0] reset_sync = 2'b11;
    (* ASYNC_REG = "TRUE" *) logic [7:0] controls_meta = 0, controls_sync = 0;
    always_ff @(posedge CLK100MHZ or negedge CPU_RESETN)
        if (!CPU_RESETN) reset_sync <= 2'b11;
        else reset_sync <= {reset_sync[0], 1'b0};
    always_ff @(posedge CLK100MHZ) begin
        controls_meta <= {BTNC, BTNU, RUN_MODE, SW};
        controls_sync <= controls_meta;
    end

    logic [1:0] stable_buttons = 0;
    logic previous_step = 0;
    for (genvar b = 0; b < 2; b++) begin : debounce
        logic [COUNT_BITS-1:0] count = 0;
        always_ff @(posedge CLK100MHZ) begin
            if (reset_sync[1]) begin
                count <= 0;
                stable_buttons[b] <= 0;
            end else if (controls_sync[b+6] == stable_buttons[b]) begin
                count <= 0;
            end else if (count == COUNT_BITS'(DEBOUNCE_CYCLES-1)) begin
                stable_buttons[b] <= controls_sync[b+6];
                count <= 0;
            end else begin
                count <= count + 1'b1;
            end
        end
    end
    always_ff @(posedge CLK100MHZ)
        previous_step <= stable_buttons[1];

    wire reset = reset_sync[1] || stable_buttons[0];
    wire step_pulse = stable_buttons[1] && !previous_step;
    logic [31:0] register_value, fetch_pc, wb_data;
    logic halted, stall, wb_write;
    logic [2:0] halt_reason;
    logic [4:0] wb_rd;
    logic pass = 0;
    riscv_cpu #(.PROGRAM_IMAGE(PROGRAM_IMAGE)) cpu (
        .clk(CLK100MHZ), .reset, .step_enable(controls_sync[5] || step_pulse || halted),
        .debug_reg_addr(controls_sync[4:0]), .debug_reg_data(register_value),
        .fetch_pc, .fetch_instruction(), .stall, .flush(), .branch_taken(),
        .halted, .halt_reason, .halt_pc(), .wb_write, .wb_rd, .wb_data
    );

    always_ff @(posedge CLK100MHZ)
        if (reset) pass <= 0;
        else if (wb_write && wb_rd == 31 && wb_data == 1) pass <= 1;

    // Most significant LEDs report status. The low eight show the byte PC.
    assign LED = {pass, halted, halt_reason, controls_sync[5], stall, reset, fetch_pc[7:0]};
    assign DP = 1'b1;

    logic [18:0] refresh = 0;
    wire [2:0] digit = refresh[18:16];
    wire [3:0] hex_digit = register_value[{digit, 2'b00} +: 4];
    always_ff @(posedge CLK100MHZ)
        refresh <= refresh + 1'b1;

    // Active-low common anodes and segments. Blank briefly between digits.
    always_comb begin
        AN = refresh[15:8] == 0 ? 8'hff : ~(8'b1 << digit);
        case (hex_digit)
            4'h0: {CA,CB,CC,CD,CE,CF,CG} = 7'b0000001;
            4'h1: {CA,CB,CC,CD,CE,CF,CG} = 7'b1001111;
            4'h2: {CA,CB,CC,CD,CE,CF,CG} = 7'b0010010;
            4'h3: {CA,CB,CC,CD,CE,CF,CG} = 7'b0000110;
            4'h4: {CA,CB,CC,CD,CE,CF,CG} = 7'b1001100;
            4'h5: {CA,CB,CC,CD,CE,CF,CG} = 7'b0100100;
            4'h6: {CA,CB,CC,CD,CE,CF,CG} = 7'b0100000;
            4'h7: {CA,CB,CC,CD,CE,CF,CG} = 7'b0001111;
            4'h8: {CA,CB,CC,CD,CE,CF,CG} = 7'b0000000;
            4'h9: {CA,CB,CC,CD,CE,CF,CG} = 7'b0000100;
            4'ha: {CA,CB,CC,CD,CE,CF,CG} = 7'b0001000;
            4'hb: {CA,CB,CC,CD,CE,CF,CG} = 7'b1100000;
            4'hc: {CA,CB,CC,CD,CE,CF,CG} = 7'b0110001;
            4'hd: {CA,CB,CC,CD,CE,CF,CG} = 7'b1000010;
            4'he: {CA,CB,CC,CD,CE,CF,CG} = 7'b0110000;
            4'hf: {CA,CB,CC,CD,CE,CF,CG} = 7'b0111000;
            default: {CA,CB,CC,CD,CE,CF,CG} = 7'b1111111;
        endcase
    end
endmodule
