`timescale 1ns/1ps

module tb_diff_rand;

    localparam int CLK_PERIOD = 10;
    localparam int MAX_CYCLES = 5000;
    localparam int NUM_SEEDS  = 6;
    localparam int IMEM_WORDS = 1024;
    localparam int DMEM_WORDS = 1024;

    localparam logic [31:0] NOP_INSTR = 32'h0000_0013;

    // RV32I Opcodes
    localparam logic [6:0] OP_RTYPE  = 7'b0110011;
    localparam logic [6:0] OP_ITYPE  = 7'b0010011;
    localparam logic [6:0] OP_LOAD   = 7'b0000011;
    localparam logic [6:0] OP_STORE  = 7'b0100011;
    localparam logic [6:0] OP_BRANCH = 7'b1100011;
    localparam logic [6:0] OP_LUI    = 7'b0110111;
    localparam logic [6:0] OP_AUIPC  = 7'b0010111;

    localparam logic [31:0] SEEDS [0:NUM_SEEDS-1] = '{
        32'h1357_2468,
        32'hA5A5_5A5A,
        32'hCAFE_BABE,
        32'hDEAD_BEEF,
        32'h2468_ACE0,
        32'h9E37_79B9
    };

    logic        clk;
    logic        rst_n;

    // Baseline DUT (0, 0, 0) signals
    logic [31:0] base_dbg_pc;
    logic [31:0] base_dbg_instr;
    logic        base_halt_flag;
    logic [31:0] base_cnt_cycles;
    logic [31:0] base_cnt_silent_stores;
    logic [31:0] base_cnt_narrow_ops;
    logic [31:0] base_cnt_fused_ops;

    // Optimized DUT (1, 1, 1) signals
    logic [31:0] opt_dbg_pc;
    logic [31:0] opt_dbg_instr;
    logic        opt_halt_flag;
    logic [31:0] opt_cnt_cycles;
    logic [31:0] opt_cnt_silent_stores;
    logic [31:0] opt_cnt_narrow_ops;
    logic [31:0] opt_cnt_fused_ops;

    // Program buffer & branch backpatch tables
    logic [31:0] prog [0:IMEM_WORDS-1];
    bit          is_pair_second [0:IMEM_WORDS-1];
    int          br_pos  [0:63];
    int          br_skip [0:63];
    logic [2:0]  br_f3   [0:63];
    logic [4:0]  br_rs1  [0:63];
    logic [4:0]  br_rs2  [0:63];

    int          mismatches;
    int          total_base_cycles;
    int          total_opt_cycles;
    int          total_silent_stores;
    int          total_narrow_ops;
    int          total_fused_ops;
    int          total_static_instrs;

    rv32i_top #(
        .ENABLE_SILENT_STORE (1'b0),
        .ENABLE_NARROW_ALU   (1'b0),
        .ENABLE_FUSION       (1'b0),
        .IMEM_WORDS          (IMEM_WORDS),
        .DMEM_WORDS          (DMEM_WORDS)
    ) dut_base (
        .clk               (clk),
        .rst_n             (rst_n),
        .dbg_pc            (base_dbg_pc),
        .dbg_instr         (base_dbg_instr),
        .halt_flag         (base_halt_flag),
        .cnt_cycles        (base_cnt_cycles),
        .cnt_silent_stores (base_cnt_silent_stores),
        .cnt_narrow_ops    (base_cnt_narrow_ops),
        .cnt_fused_ops     (base_cnt_fused_ops)
    );

    rv32i_top #(
        .ENABLE_SILENT_STORE (1'b1),
        .ENABLE_NARROW_ALU   (1'b1),
        .ENABLE_FUSION       (1'b1),
        .IMEM_WORDS          (IMEM_WORDS),
        .DMEM_WORDS          (DMEM_WORDS)
    ) dut_opt (
        .clk               (clk),
        .rst_n             (rst_n),
        .dbg_pc            (opt_dbg_pc),
        .dbg_instr         (opt_dbg_instr),
        .halt_flag         (opt_halt_flag),
        .cnt_cycles        (opt_cnt_cycles),
        .cnt_silent_stores (opt_cnt_silent_stores),
        .cnt_narrow_ops    (opt_cnt_narrow_ops),
        .cnt_fused_ops     (opt_cnt_fused_ops)
    );

    rv32i_assertions #(
        .ENABLE_SILENT_STORE (1'b1),
        .ENABLE_NARROW_ALU   (1'b1),
        .ENABLE_FUSION       (1'b1),
        .IMEM_WORDS          (IMEM_WORDS)
    ) u_opt_assertions (
        .clk               (clk),
        .rst_n             (rst_n),
        .pc                (dut_opt.pc),
        .halt_flag         (opt_halt_flag),
        .cnt_cycles        (opt_cnt_cycles),
        .cnt_silent_stores (opt_cnt_silent_stores),
        .cnt_narrow_ops    (opt_cnt_narrow_ops),
        .cnt_fused_ops     (opt_cnt_fused_ops),
        .regfile_we        (dut_opt.regfile_we),
        .dmem_we           (dut_opt.dmem_we),
        .x0_reg            (dut_opt.u_regfile.regs[0]),
        .dmem_mem_write    (dut_opt.u_dmem.mem_write),
        .dmem_addr         (dut_opt.alu_result),
        .dmem_write_data   (dut_opt.rs2_data),
        .dmem_read_data    (dut_opt.dmem_read_data),
        .dmem_eff_we       (dut_opt.u_dmem.eff_we),
        .silent_store_hit  (dut_opt.silent_store_hit),
        .narrow_op_hit     (dut_opt.narrow_op_hit),
        .alu_result        (dut_opt.alu_result),
        .fused_op          (dut_opt.fused_op),
        .instr0            (dut_opt.instr0),
        .instr1            (dut_opt.instr1)
    );

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end

    // Deterministic Xorshift32 PRNG
    function automatic logic [31:0] next_rng(inout logic [31:0] state);
        logic [31:0] x;
        x = state;
        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);
        state = x;
        return x;
    endfunction

    // RV32I Instruction Encoders
    function automatic logic [31:0] enc_r(
        input logic [6:0] funct7,
        input logic [4:0] rs2,
        input logic [4:0] rs1,
        input logic [2:0] funct3,
        input logic [4:0] rd
    );
        return {funct7, rs2, rs1, funct3, rd, OP_RTYPE};
    endfunction

    function automatic logic [31:0] enc_i(
        input logic [11:0] imm12,
        input logic [4:0]  rs1,
        input logic [2:0]  funct3,
        input logic [4:0]  rd,
        input logic [6:0]  opcode
    );
        return {imm12, rs1, funct3, rd, opcode};
    endfunction

    function automatic logic [31:0] enc_s(
        input logic [11:0] imm12,
        input logic [4:0]  rs2,
        input logic [4:0]  rs1,
        input logic [2:0]  funct3
    );
        return {imm12[11:5], rs2, rs1, funct3, imm12[4:0], OP_STORE};
    endfunction

    function automatic logic [31:0] enc_b(
        input int         byte_off,
        input logic [4:0] rs2,
        input logic [4:0] rs1,
        input logic [2:0] funct3
    );
        logic [12:0] imm13;
        imm13 = 13'(byte_off);
        return {imm13[12], imm13[10:5], rs2, rs1, funct3, imm13[4:1], imm13[11], OP_BRANCH};
    endfunction

    function automatic logic [31:0] enc_u(
        input logic [19:0] imm20,
        input logic [4:0]  rd,
        input logic [6:0]  opcode
    );
        return {imm20, rd, opcode};
    endfunction

    // Register selection helpers (x1..x6 reserved as safe DMEM base/offset pointers)
    function automatic logic [4:0] pick_gp_rd(input logic [31:0] r, input bit allow_x0);
        int unsigned sel;
        if (allow_x0 && ((r[7:4] % 10) == 0)) begin
            return 5'd0;
        end
        sel = 7 + (r % 25); // x7..x31
        return sel[4:0];
    endfunction

    function automatic logic [4:0] pick_ptr_reg(input logic [31:0] r);
        case (r % 3)
            0:       return 5'd1; // 0x00
            1:       return 5'd2; // 0x40
            default: return 5'd3; // 0x80
        endcase
    endfunction

    function automatic logic [4:0] pick_sub_ptr_reg(input logic [31:0] r);
        return r[0] ? 5'd3 : 5'd2; // 0x80 or 0x40 so ptr - offset >= 0
    endfunction

    function automatic logic [4:0] pick_off_reg(input logic [31:0] r);
        case (r % 4)
            0:       return 5'd0; // +0
            1:       return 5'd4; // +4
            2:       return 5'd5; // +8
            default: return 5'd6; // +12
        endcase
    endfunction

    function automatic logic [4:0] pick_nonzero_off_reg(input logic [31:0] r);
        case (r % 3)
            0:       return 5'd4; // 4
            1:       return 5'd5; // 8
            default: return 5'd6; // 12
        endcase
    endfunction

    function automatic logic [11:0] pick_sw_imm12(input logic [31:0] r);
        int unsigned idx;
        idx = r % 6; // 0, 4, 8, 12, 16, 20
        return 12'(idx * 4);
    endfunction

    task automatic build_program(input logic [31:0] seed_val, output int static_count);
        logic [31:0] rng;
        logic [31:0] rv;
        logic [31:0] rv2;
        int          idx;
        int          num_br;
        int          body_end;
        int          rem;
        int unsigned cat;
        logic [4:0]  rd0;
        logic [4:0]  rd1;
        logic [4:0]  rs1;
        logic [4:0]  rs2;
        logic [4:0]  ptr_r;
        logic [4:0]  off_r;
        logic [11:0] imm12;
        logic [19:0] imm20;
        logic [4:0]  last_sw_base;
        logic [4:0]  last_sw_rs2;
        logic [11:0] last_sw_imm12;
        logic [2:0]  f3_sel;
        logic [6:0]  f7_sel;
        int          src_i;
        int          tgt_i;
        int          b_off;

        rng    = seed_val;
        idx    = 0;
        num_br = 0;

        for (int i = 0; i < IMEM_WORDS; i = i + 1) begin
            prog[i]           = NOP_INSTR;
            is_pair_second[i] = 1'b0;
        end

        // Preamble: initialize aligned DMEM base pointers (x1..x3), aligned offsets (x4..x6),
        // 16-bit signed overflow boundary values (+32767, -32768), wide constants, and initial stores.
        prog[idx] = enc_i(12'd0,   5'd0, 3'b000, 5'd1, OP_ITYPE); idx = idx + 1; // x1 = 0x00
        prog[idx] = enc_i(12'd64,  5'd0, 3'b000, 5'd2, OP_ITYPE); idx = idx + 1; // x2 = 0x40
        prog[idx] = enc_i(12'd128, 5'd0, 3'b000, 5'd3, OP_ITYPE); idx = idx + 1; // x3 = 0x80
        prog[idx] = enc_i(12'd4,   5'd0, 3'b000, 5'd4, OP_ITYPE); idx = idx + 1; // x4 = 4
        prog[idx] = enc_i(12'd8,   5'd0, 3'b000, 5'd5, OP_ITYPE); idx = idx + 1; // x5 = 8
        prog[idx] = enc_i(12'd12,  5'd0, 3'b000, 5'd6, OP_ITYPE); idx = idx + 1; // x6 = 12

        prog[idx] = enc_u(20'h00008, 5'd7, OP_LUI);                         idx = idx + 1; // x7 = 0x00008000
        prog[idx] = enc_i(12'hFFF,   5'd7, 3'b000, 5'd7, OP_ITYPE);
        is_pair_second[idx] = 1'b1;                                         idx = idx + 1; // x7 = +32767
        prog[idx] = enc_u(20'hFFFF8, 5'd8, OP_LUI);                         idx = idx + 1; // x8 = -32768
        prog[idx] = enc_i(12'd1,     5'd0, 3'b000, 5'd9, OP_ITYPE);         idx = idx + 1; // x9 = +1
        prog[idx] = enc_i(12'hFFF,   5'd0, 3'b000, 5'd10, OP_ITYPE);        idx = idx + 1; // x10 = -1
        prog[idx] = enc_u(20'h12345, 5'd11, OP_LUI);                        idx = idx + 1;
        prog[idx] = enc_i(12'h678,   5'd11, 3'b000, 5'd11, OP_ITYPE);
        is_pair_second[idx] = 1'b1;                                         idx = idx + 1; // x11 = 0x12345678
        prog[idx] = enc_u(20'h80001, 5'd12, OP_LUI);                        idx = idx + 1; // x12 = 0x80001000

        // Seed DMEM slots and verify an immediate silent store
        prog[idx] = enc_s(12'd0, 5'd7,  5'd1, 3'b010);                      idx = idx + 1;
        prog[idx] = enc_s(12'd4, 5'd8,  5'd1, 3'b010);                      idx = idx + 1;
        prog[idx] = enc_s(12'd0, 5'd11, 5'd2, 3'b010);                      idx = idx + 1;
        prog[idx] = enc_s(12'd0, 5'd11, 5'd2, 3'b010);
        is_pair_second[idx] = 1'b1;                                         idx = idx + 1;

        last_sw_base  = 5'd2;
        last_sw_rs2   = 5'd11;
        last_sw_imm12 = 12'd0;

        // Randomized body up to word 236 (total ~238 words <= 256)
        while (idx < 236) begin
            rem = 236 - idx;
            rv  = next_rng(rng);
            rv2 = next_rng(rng);
            cat = rv % 100;

            if (cat < 22) begin
                // Category 1: Narrow ALU & 16-bit Signed Overflow Boundaries (32767+1, -32768-1)
                if ((cat < 6) && (rem >= 3)) begin
                    rd0 = pick_gp_rd(rv >> 8, 1'b0);
                    rd1 = pick_gp_rd(rv2, 1'b0);
                    if (rv[31]) begin
                        // Positive 16-bit boundary: +32767 + 1 = +32768
                        prog[idx] = enc_u(20'h00008, rd0, OP_LUI);                idx = idx + 1;
                        prog[idx] = enc_i(12'hFFF, rd0, 3'b000, rd0, OP_ITYPE);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                        prog[idx] = enc_i(12'd1, rd0, 3'b000, rd1, OP_ITYPE);     idx = idx + 1;
                    end else begin
                        // Negative 16-bit boundary: -32768 - 1 = -32769
                        prog[idx] = enc_u(20'hFFFF8, rd0, OP_LUI);                idx = idx + 1;
                        prog[idx] = enc_i(12'hFFF, rd0, 3'b000, rd1, OP_ITYPE);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                end else begin
                    rd0   = pick_gp_rd(rv >> 8, 1'b1);
                    rs1   = rv2[4:0];
                    rs2   = rv2[9:5];
                    imm12 = {{3{rv2[18]}}, rv2[18:10]}; // signed 10-bit small narrow immediate [-512, 511]
                    case (rv2[22:20] % 5)
                        0: begin f3_sel = 3'b000; f7_sel = 7'b0000000; end // ADD/ADDI
                        1: begin f3_sel = 3'b000; f7_sel = 7'b0100000; end // SUB
                        2: begin f3_sel = 3'b111; f7_sel = 7'b0000000; end // AND/ANDI
                        3: begin f3_sel = 3'b110; f7_sel = 7'b0000000; end // OR/ORI
                        default: begin f3_sel = 3'b100; f7_sel = 7'b0000000; end // XOR/XORI
                    endcase
                    if (rv2[23] || (f3_sel == 3'b000 && f7_sel == 7'b0100000)) begin
                        prog[idx] = enc_r(f7_sel, rs2, rs1, f3_sel, rd0);
                    end else begin
                        prog[idx] = enc_i(imm12, rs1, f3_sel, rd0, OP_ITYPE);
                    end
                    idx = idx + 1;
                end
            end else if (cat < 36) begin
                // Category 2: Shifts, Comparisons, LUI, AUIPC (Wide 32-bit Ops)
                rd0   = pick_gp_rd(rv >> 8, 1'b1);
                rs1   = rv2[4:0];
                rs2   = rv2[9:5];
                case (rv2[15:12] % 8)
                    0: prog[idx] = enc_r(7'b0000000, rs2, rs1, 3'b001, rd0); // SLL
                    1: prog[idx] = enc_r(7'b0000000, rs2, rs1, 3'b101, rd0); // SRL
                    2: prog[idx] = enc_r(7'b0100000, rs2, rs1, 3'b101, rd0); // SRA
                    3: prog[idx] = enc_r(7'b0000000, rs2, rs1, 3'b010, rd0); // SLT
                    4: prog[idx] = enc_r(7'b0000000, rs2, rs1, 3'b011, rd0); // SLTU
                    5: prog[idx] = enc_i({7'b0000000, rv2[20:16]}, rs1, 3'b001, rd0, OP_ITYPE); // SLLI
                    6: prog[idx] = enc_i({rv2[21] ? 7'b0100000 : 7'b0000000, rv2[20:16]}, rs1, 3'b101, rd0, OP_ITYPE); // SRAI/SRLI
                    default: prog[idx] = rv2[22]
                                         ? enc_u(rv2[31:12], rd0, OP_AUIPC)
                                         : enc_i({{1{rv2[31]}}, rv2[30:20]}, rs1, (rv2[21] ? 3'b011 : 3'b010), rd0, OP_ITYPE); // SLTI/SLTIU
                endcase
                idx = idx + 1;
            end else if ((cat < 59) && (rem >= 2)) begin
                // Category 3: Fusible Macro-Op Pairs (LUI+ADDI and ADD+LW)
                rd0 = pick_gp_rd(rv >> 8, 1'b0);
                if (rv2[0]) begin
                    imm20 = rv2[31:12];
                    imm12 = rv[27:16];
                    prog[idx] = enc_u(imm20, rd0, OP_LUI);                   idx = idx + 1;
                    prog[idx] = enc_i(imm12, rd0, 3'b000, rd0, OP_ITYPE);
                    is_pair_second[idx] = 1'b1;                              idx = idx + 1;
                end else begin
                    ptr_r = pick_ptr_reg(rv2 >> 1);
                    off_r = pick_off_reg(rv2 >> 4);
                    prog[idx] = enc_r(7'b0000000, off_r, ptr_r, 3'b000, rd0); idx = idx + 1;
                    prog[idx] = enc_i(12'd0, rd0, 3'b010, rd0, OP_LOAD);
                    is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                end
            end else if ((cat < 73) && (rem >= 2)) begin
                // Category 4: Non-Fusible Lookalike Pairs
                rd0   = pick_gp_rd(rv >> 8, 1'b0);
                rd1   = pick_gp_rd(rv2 >> 4, 1'b0);
                if (rd1 == rd0) begin
                    rd1 = (rd0 == 5'd31) ? 5'd7 : (rd0 + 5'd1);
                end
                ptr_r = pick_ptr_reg(rv2 >> 8);
                off_r = pick_off_reg(rv2 >> 10);
                case (rv2[2:0] % 7)
                    0: begin // LUI x0 + ADDI x0 (rd0 == x0)
                        prog[idx] = enc_u(rv2[31:12], 5'd0, OP_LUI);              idx = idx + 1;
                        prog[idx] = enc_i(rv[23:12], 5'd0, 3'b000, 5'd0, OP_ITYPE);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                    1: begin // LUI rd0 + ADDI rd1, rd0, imm12 (rd0 != rd1)
                        prog[idx] = enc_u(rv2[31:12], rd0, OP_LUI);               idx = idx + 1;
                        prog[idx] = enc_i(rv[23:12], rd0, 3'b000, rd1, OP_ITYPE);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                    2: begin // LUI rd0 + ADDI rd0, rs1!=rd0, imm12 (rs1_1 != rd0)
                        rs1 = (rd0 == 5'd10) ? 5'd11 : 5'd10;
                        prog[idx] = enc_u(rv2[31:12], rd0, OP_LUI);               idx = idx + 1;
                        prog[idx] = enc_i(rv[23:12], rs1, 3'b000, rd0, OP_ITYPE);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                    3: begin // ADD x0, ptr, off + LW x0, 0(x0) (rd0 == x0)
                        prog[idx] = enc_r(7'b0000000, off_r, ptr_r, 3'b000, 5'd0); idx = idx + 1;
                        prog[idx] = enc_i(12'd0, 5'd0, 3'b010, 5'd0, OP_LOAD);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                    4: begin // ADD rd0 + LW rd1, 0(rd0) (rd0 != rd1)
                        prog[idx] = enc_r(7'b0000000, off_r, ptr_r, 3'b000, rd0); idx = idx + 1;
                        prog[idx] = enc_i(12'd0, rd0, 3'b010, rd1, OP_LOAD);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                    5: begin // ADD rd0 + LW rd0, 4(rd0) (imm12 != 0)
                        prog[idx] = enc_r(7'b0000000, off_r, ptr_r, 3'b000, rd0); idx = idx + 1;
                        prog[idx] = enc_i(12'd4, rd0, 3'b010, rd0, OP_LOAD);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                    default: begin // SUB rd0, x2/x3, off + LW rd0, 0(rd0) (not ADD)
                        prog[idx] = enc_r(7'b0100000, pick_nonzero_off_reg(rv2 >> 12), pick_sub_ptr_reg(rv2 >> 14), 3'b000, rd0);
                        idx = idx + 1;
                        prog[idx] = enc_i(12'd0, rd0, 3'b010, rd0, OP_LOAD);
                        is_pair_second[idx] = 1'b1;                               idx = idx + 1;
                    end
                endcase
            end else if (cat < 90) begin
                // Category 5: Repeated SW Stores (0x0000_0000..0x0000_0094) & Standalone LW
                if ((rv2[3:0] < 6) && (rem >= 2)) begin
                    // Back-to-back identical store (second store guaranteed silent)
                    ptr_r = pick_ptr_reg(rv2 >> 4);
                    imm12 = pick_sw_imm12(rv2 >> 8);
                    rs2   = rv2[12] ? 5'd0 : pick_gp_rd(rv2 >> 13, 1'b1);
                    prog[idx] = enc_s(imm12, rs2, ptr_r, 3'b010);                 idx = idx + 1;
                    prog[idx] = enc_s(imm12, rs2, ptr_r, 3'b010);
                    is_pair_second[idx] = 1'b1;                                   idx = idx + 1;
                    last_sw_base  = ptr_r;
                    last_sw_imm12 = imm12;
                    last_sw_rs2   = rs2;
                end else if (rv2[3:0] < 9) begin
                    // Repeat last SW parameters
                    prog[idx] = enc_s(last_sw_imm12, last_sw_rs2, last_sw_base, 3'b010);
                    idx = idx + 1;
                end else if (rv2[3:0] < 13) begin
                    // Fresh SW to aligned address
                    ptr_r = pick_ptr_reg(rv2 >> 4);
                    imm12 = pick_sw_imm12(rv2 >> 8);
                    rs2   = pick_gp_rd(rv2 >> 13, 1'b1);
                    prog[idx] = enc_s(imm12, rs2, ptr_r, 3'b010);                 idx = idx + 1;
                    last_sw_base  = ptr_r;
                    last_sw_imm12 = imm12;
                    last_sw_rs2   = rs2;
                end else begin
                    // Standalone LW
                    ptr_r = pick_ptr_reg(rv2 >> 4);
                    imm12 = pick_sw_imm12(rv2 >> 8);
                    rd0   = pick_gp_rd(rv2 >> 13, 1'b1);
                    prog[idx] = enc_i(imm12, ptr_r, 3'b010, rd0, OP_LOAD);        idx = idx + 1;
                end
            end else if ((rem >= 6) && (num_br < 64)) begin
                // Category 6: Forward-only conditional branches (BEQ, BNE, BLT, BGE)
                br_pos[num_br]  = idx;
                br_skip[num_br] = rv2[0] ? 2 : 3;
                case (rv2[3:2])
                    2'b00: br_f3[num_br] = 3'b000; // BEQ
                    2'b01: br_f3[num_br] = 3'b001; // BNE
                    2'b10: br_f3[num_br] = 3'b100; // BLT
                    default: br_f3[num_br] = 3'b101; // BGE
                endcase
                br_rs1[num_br] = (rv2[5:4] == 2'b00) ? 5'd0 : pick_gp_rd(rv2 >> 6, 1'b0);
                br_rs2[num_br] = (rv2[7:6] == 2'b00) ? br_rs1[num_br] : rv[4:0];
                prog[idx]      = NOP_INSTR; // backpatched in Pass 2
                num_br         = num_br + 1;
                idx            = idx + 1;
            end else begin
                // Safe filler narrow ADDI near loop tail
                rd0   = pick_gp_rd(rv >> 8, 1'b0);
                rs1   = rv2[4:0];
                imm12 = {{4{rv2[15]}}, rv2[15:8]};
                prog[idx] = enc_i(imm12, rs1, 3'b000, rd0, OP_ITYPE);             idx = idx + 1;
            end
        end

        body_end = idx;

        // Clean halt sentinel epilogue: SW 1 -> 0x0000_00FC
        prog[body_end]     = enc_i(12'd1, 5'd0, 3'b000, 5'd31, OP_ITYPE);
        prog[body_end + 1] = enc_s(12'h0FC, 5'd31, 5'd0, 3'b010);
        static_count       = body_end + 2;

        // Pass 2: Backpatch forward branch offsets (never into middle of a 2-word pair)
        for (int b = 0; b < num_br; b = b + 1) begin
            src_i = br_pos[b];
            tgt_i = src_i + br_skip[b];
            if (tgt_i > body_end) begin
                tgt_i = body_end;
            end
            while ((tgt_i < body_end) && is_pair_second[tgt_i]) begin
                tgt_i = tgt_i + 1;
            end
            b_off         = (tgt_i - src_i) * 4;
            prog[src_i]   = enc_b(b_off, br_rs2[b], br_rs1[b], br_f3[b]);
        end
    endtask

    task automatic load_and_reset(input logic [31:0] seed_val, output int static_count);
        rst_n = 1'b0;
        build_program(seed_val, static_count);

        for (int i = 0; i < 32; i = i + 1) begin
            dut_base.u_regfile.regs[i] = 32'h0000_0000;
            dut_opt.u_regfile.regs[i]  = 32'h0000_0000;
        end
        for (int i = 0; i < IMEM_WORDS; i = i + 1) begin
            dut_base.u_imem.mem[i] = prog[i];
            dut_opt.u_imem.mem[i]  = prog[i];
        end
        for (int i = 0; i < DMEM_WORDS; i = i + 1) begin
            dut_base.u_dmem.mem[i] = 32'h0000_0000;
            dut_opt.u_dmem.mem[i]  = 32'h0000_0000;
        end

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
    endtask

    initial begin
        int wait_cycles;
        int seed_mismatches;
        int static_len;

        mismatches          = 0;
        total_base_cycles   = 0;
        total_opt_cycles    = 0;
        total_silent_stores = 0;
        total_narrow_ops    = 0;
        total_fused_ops     = 0;
        total_static_instrs = 0;
        rst_n               = 1'b0;

        for (int s = 0; s < NUM_SEEDS; s = s + 1) begin
            load_and_reset(SEEDS[s], static_len);
            total_static_instrs = total_static_instrs + static_len;

            wait_cycles = 0;
            while (!(base_halt_flag && opt_halt_flag) && (wait_cycles < MAX_CYCLES)) begin
                @(posedge clk);
                #1;
                wait_cycles = wait_cycles + 1;
            end

            if (!(base_halt_flag && opt_halt_flag)) begin
                $display("FAIL [tb_diff_rand seed=%0d (0x%08x)]: Timeout after %0d cycles (base_halt=%b opt_halt=%b base_pc=0x%08x opt_pc=0x%08x)",
                         s, SEEDS[s], MAX_CYCLES, base_halt_flag, opt_halt_flag, base_dbg_pc, opt_dbg_pc);
                mismatches = mismatches + 1;
                $finish;
            end

            // Clock 3 extra cycles after both cores halt to exercise post-halt invariance assertions
            repeat (3) @(posedge clk);
            #1;

            seed_mismatches = 0;

            for (int r = 0; r < 32; r = r + 1) begin
                if (dut_base.u_regfile.regs[r] !== dut_opt.u_regfile.regs[r]) begin
                    $display("FAIL [seed=%0d]: reg x%0d mismatch: base=0x%08x, opt=0x%08x",
                             s, r, dut_base.u_regfile.regs[r], dut_opt.u_regfile.regs[r]);
                    seed_mismatches = seed_mismatches + 1;
                end
            end

            for (int m = 0; m < DMEM_WORDS; m = m + 1) begin
                if (dut_base.u_dmem.mem[m] !== dut_opt.u_dmem.mem[m]) begin
                    $display("FAIL [seed=%0d]: dmem[%0d] (0x%08x) mismatch: base=0x%08x, opt=0x%08x",
                             s, m, m * 4, dut_base.u_dmem.mem[m], dut_opt.u_dmem.mem[m]);
                    seed_mismatches = seed_mismatches + 1;
                end
            end

            if (seed_mismatches == 0) begin
                $display("SEED %0d (0x%08x) MATCH | static=%0d | base_cyc=%0d opt_cyc=%0d | SS=%0d NW=%0d FUS=%0d",
                         s, SEEDS[s], static_len, base_cnt_cycles, opt_cnt_cycles,
                         opt_cnt_silent_stores, opt_cnt_narrow_ops, opt_cnt_fused_ops);
            end else begin
                mismatches = mismatches + seed_mismatches;
                $finish;
            end

            total_base_cycles   = total_base_cycles   + int'(base_cnt_cycles);
            total_opt_cycles    = total_opt_cycles    + int'(opt_cnt_cycles);
            total_silent_stores = total_silent_stores + int'(opt_cnt_silent_stores);
            total_narrow_ops    = total_narrow_ops    + int'(opt_cnt_narrow_ops);
            total_fused_ops     = total_fused_ops     + int'(opt_cnt_fused_ops);
        end

        // Global differential and optimization trigger requirements across 6 seeds
        if (total_base_cycles <= 1200) begin
            $display("FAIL [tb_diff_rand]: Dynamic instruction count %0d did not exceed 1200", total_base_cycles);
            mismatches = mismatches + 1;
        end
        if (total_silent_stores <= 0) begin
            $display("FAIL [tb_diff_rand]: total_silent_stores=%0d expected > 0", total_silent_stores);
            mismatches = mismatches + 1;
        end
        if (total_narrow_ops <= 0) begin
            $display("FAIL [tb_diff_rand]: total_narrow_ops=%0d expected > 0", total_narrow_ops);
            mismatches = mismatches + 1;
        end
        if (total_fused_ops <= 0) begin
            $display("FAIL [tb_diff_rand]: total_fused_ops=%0d expected > 0", total_fused_ops);
            mismatches = mismatches + 1;
        end
        if (total_opt_cycles >= total_base_cycles) begin
            $display("FAIL [tb_diff_rand]: total_opt_cycles (%0d) not < total_base_cycles (%0d)",
                     total_opt_cycles, total_base_cycles);
            mismatches = mismatches + 1;
        end

        if (mismatches == 0) begin
            $display("PASS [tb_diff_rand]: seeds=%0d | static_instrs=%0d | base_cycles=%0d | opt_cycles=%0d | silent_stores=%0d | narrow_ops=%0d | fused_ops=%0d",
                     NUM_SEEDS, total_static_instrs, total_base_cycles, total_opt_cycles,
                     total_silent_stores, total_narrow_ops, total_fused_ops);
        end else begin
            $display("FAIL [tb_diff_rand]: mismatches=%0d", mismatches);
        end

        $finish;
    end

endmodule
