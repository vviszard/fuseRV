`timescale 1ns/1ps

module rv32i_top #(
    parameter bit    ENABLE_SILENT_STORE = 1'b0,
    parameter bit    ENABLE_NARROW_ALU   = 1'b0,
    parameter bit    ENABLE_FUSION       = 1'b0,
    parameter string IMEM_INIT_FILE      = "",
    parameter int    IMEM_WORDS          = 1024,
    parameter int    DMEM_WORDS          = 1024
) (
    input  logic        clk,
    input  logic        rst_n,            // Active-low synchronous reset

    // Verification & Halt Observability
    output logic [31:0] dbg_pc,
    output logic [31:0] dbg_instr,
    output logic        halt_flag,        // Asserted when SW writes 32'd1 to 0x000000FC

    // Hardware Performance & Optimization Counters
    output logic [31:0] cnt_cycles,
    output logic [31:0] cnt_silent_stores,
    output logic [31:0] cnt_narrow_ops,
    output logic [31:0] cnt_fused_ops
);

    localparam logic [31:0]            HALT_ADDR      = 32'h0000_00FC;
    localparam logic [31:0]            HALT_DATA      = 32'h0000_0001;
    localparam int                     IMEM_ADDR_W    = $clog2(IMEM_WORDS);
    localparam logic [IMEM_ADDR_W-1:0] IMEM_LAST_WORD = IMEM_ADDR_W'(IMEM_WORDS - 1);

    // PC & Instruction Fetch Signals
    logic [31:0] pc;
    logic [31:0] pc_next;
    logic [31:0] pc_plus_4;
    logic [31:0] pc_plus_8;
    logic [31:0] pc_target;
    logic [31:0] jalr_target;
    logic [31:0] instr0;
    logic [31:0] instr1;

    // Control Path Signals
    logic        reg_write;
    logic        mem_write;
    logic [1:0]  alu_src_a;
    logic [1:0]  alu_src_b;
    logic [1:0]  result_src;
    logic [2:0]  imm_src;
    logic [3:0]  alu_ctrl;
    logic [1:0]  pc_src;
    logic        fused_op;

    // Data Path Signals
    logic [31:0] rs1_data;
    logic [31:0] rs2_data;
    logic [31:0] imm_ext;
    logic [31:0] imm1_ext_i;
    logic        br_eq;
    logic        br_lt;
    logic        br_ltu;
    logic [31:0] alu_a;
    logic [31:0] alu_b;
    logic [31:0] alu_result;
    logic        alu_zero;
    logic        narrow_op_hit;
    logic [31:0] dmem_read_data;
    logic        silent_store_hit;
    logic [31:0] writeback_data;

    // Write Gating & Halt Trigger
    logic        regfile_we;
    logic        dmem_we;
    logic        halt_trigger;

    assign regfile_we   = reg_write && rst_n && !halt_flag;
    assign dmem_we      = mem_write && rst_n && !halt_flag;
    assign halt_trigger = dmem_we && (alu_result == HALT_ADDR) && (rs2_data == HALT_DATA);

    // PC Register
    pc_reg u_pc_reg (
        .clk     (clk),
        .rst_n   (rst_n),
        .en      (!halt_flag),
        .pc_next (pc_next),
        .pc      (pc)
    );

    // Instruction Memory
    imem #(
        .ENABLE_FUSION  (ENABLE_FUSION),
        .IMEM_INIT_FILE (IMEM_INIT_FILE),
        .IMEM_WORDS     (IMEM_WORDS)
    ) u_imem (
        .pc     (pc),
        .instr0 (instr0),
        .instr1 (instr1)
    );

    // Control Unit (Main Decoder + ALU Decoder + Branch Decision)
    control_unit #(
        .ENABLE_FUSION (ENABLE_FUSION)
    ) u_control_unit (
        .instr0       (instr0),
        .instr1       (instr1),
        .is_last_word (pc[IMEM_ADDR_W+1:2] == IMEM_LAST_WORD),
        .br_eq        (br_eq),
        .br_lt        (br_lt),
        .br_ltu       (br_ltu),
        .reg_write    (reg_write),
        .mem_write    (mem_write),
        .alu_src_a    (alu_src_a),
        .alu_src_b    (alu_src_b),
        .result_src   (result_src),
        .imm_src      (imm_src),
        .alu_ctrl     (alu_ctrl),
        .pc_src       (pc_src),
        .fused_op     (fused_op)
    );

    // Register File
    regfile u_regfile (
        .clk      (clk),
        .we       (regfile_we),
        .rs1_addr (instr0[19:15]),
        .rs2_addr (instr0[24:20]),
        .rd_addr  (instr0[11:7]),
        .rd_data  (writeback_data),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    // Immediate Generator
    imm_gen u_imm_gen (
        .instr   (instr0),
        .imm_src (imm_src),
        .imm_ext (imm_ext)
    );

    // Dedicated Branch Comparator
    branch_comp u_branch_comp (
        .rs1_data (rs1_data),
        .rs2_data (rs2_data),
        .br_eq    (br_eq),
        .br_lt    (br_lt),
        .br_ltu   (br_ltu)
    );

    // ALU Operand Muxes & ALU (includes Phase 5 LUI+ADDI fusion operand routing)
    assign imm1_ext_i = {{20{instr1[31]}}, instr1[31:20]};

    always_comb begin
        alu_a = rs1_data;
        case (alu_src_a)
            2'b00:   alu_a = rs1_data;
            2'b01:   alu_a = pc;
            2'b10:   alu_a = imm_ext;
            default: alu_a = rs1_data;
        endcase
    end

    always_comb begin
        alu_b = rs2_data;
        case (alu_src_b)
            2'b00:   alu_b = rs2_data;
            2'b01:   alu_b = imm_ext;
            2'b10:   alu_b = imm1_ext_i;
            default: alu_b = rs2_data;
        endcase
    end

    alu #(
        .ENABLE_NARROW_ALU (ENABLE_NARROW_ALU)
    ) u_alu (
        .a             (alu_a),
        .b             (alu_b),
        .alu_ctrl      (alu_ctrl),
        .result        (alu_result),
        .zero          (alu_zero),
        .narrow_op_hit (narrow_op_hit)
    );

    // Data Memory
    dmem #(
        .ENABLE_SILENT_STORE (ENABLE_SILENT_STORE),
        .DMEM_WORDS          (DMEM_WORDS)
    ) u_dmem (
        .clk              (clk),
        .mem_write        (dmem_we),
        .addr             (alu_result),
        .write_data       (rs2_data),
        .read_data        (dmem_read_data),
        .silent_store_hit (silent_store_hit)
    );

    // Writeback Mux
    always_comb begin
        writeback_data = 32'h0000_0000;
        case (result_src)
            2'b00:   writeback_data = alu_result;
            2'b01:   writeback_data = dmem_read_data;
            2'b10:   writeback_data = pc_plus_4;
            2'b11:   writeback_data = imm_ext;
            default: writeback_data = 32'h0000_0000;
        endcase
    end

    // PC Next-State Logic
    assign pc_plus_4   = pc + 32'd4;
    assign pc_plus_8   = pc + 32'd8;
    assign pc_target   = pc + imm_ext;
    assign jalr_target = {alu_result[31:1], 1'b0};

    always_comb begin
        pc_next = pc_plus_4;
        case (pc_src)
            2'b00:   pc_next = pc_plus_4;
            2'b01:   pc_next = pc_target;
            2'b10:   pc_next = jalr_target;
            2'b11:   pc_next = pc_plus_8;
            default: pc_next = pc_plus_4;
        endcase
    end

    // Halt Latch & Hardware Performance Counters
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            halt_flag         <= 1'b0;
            cnt_cycles        <= 32'd0;
            cnt_silent_stores <= 32'd0;
            cnt_narrow_ops    <= 32'd0;
            cnt_fused_ops     <= 32'd0;
        end else if (!halt_flag) begin
            if (halt_trigger) begin
                halt_flag <= 1'b1;
            end

            cnt_cycles <= cnt_cycles + 32'd1;

            if (ENABLE_SILENT_STORE && silent_store_hit) begin
                cnt_silent_stores <= cnt_silent_stores + 32'd1;
            end
            if (ENABLE_NARROW_ALU && narrow_op_hit) begin
                cnt_narrow_ops <= cnt_narrow_ops + 32'd1;
            end
            if (ENABLE_FUSION && fused_op) begin
                cnt_fused_ops <= cnt_fused_ops + 32'd1;
            end
        end
    end

    // Debug Observability
    assign dbg_pc    = pc;
    assign dbg_instr = instr0;

endmodule
