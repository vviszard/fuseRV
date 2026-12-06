`timescale 1ns/1ps

module tb_units;

    int mismatches;

    // 1. pc_reg signals
    logic        clk;
    logic        rst_n;
    logic        pc_en;
    logic [31:0] pc_next;
    logic [31:0] pc_out;

    pc_reg u_pc_reg (
        .clk     (clk),
        .rst_n   (rst_n),
        .en      (pc_en),
        .pc_next (pc_next),
        .pc      (pc_out)
    );

    // 2. regfile signals
    logic        rf_we;
    logic [4:0]  rf_rs1;
    logic [4:0]  rf_rs2;
    logic [4:0]  rf_rd;
    logic [31:0] rf_wdata;
    logic [31:0] rf_rdata1;
    logic [31:0] rf_rdata2;

    regfile u_regfile (
        .clk      (clk),
        .we       (rf_we),
        .rs1_addr (rf_rs1),
        .rs2_addr (rf_rs2),
        .rd_addr  (rf_rd),
        .rd_data  (rf_wdata),
        .rs1_data (rf_rdata1),
        .rs2_data (rf_rdata2)
    );

    // 3. imm_gen signals
    logic [31:0] ig_instr;
    logic [2:0]  ig_src;
    logic [31:0] ig_ext;

    imm_gen u_imm_gen (
        .instr   (ig_instr),
        .imm_src (ig_src),
        .imm_ext (ig_ext)
    );

    // 4. alu signals
    logic [31:0] alu_a;
    logic [31:0] alu_b;
    logic [3:0]  alu_ctrl;
    logic [31:0] alu_res;
    logic        alu_zero;
    logic        alu_narrow_hit;

    alu #(.ENABLE_NARROW_ALU(1'b0)) u_alu (
        .a             (alu_a),
        .b             (alu_b),
        .alu_ctrl      (alu_ctrl),
        .result        (alu_res),
        .zero          (alu_zero),
        .narrow_op_hit (alu_narrow_hit)
    );

    // 4b. alu with Dynamic Narrow-Width Gating enabled
    logic [31:0] alu_nw_a;
    logic [31:0] alu_nw_b;
    logic [3:0]  alu_nw_ctrl;
    logic [31:0] alu_nw_res;
    logic        alu_nw_zero;
    logic        alu_nw_hit;

    alu #(.ENABLE_NARROW_ALU(1'b1)) u_alu_nw (
        .a             (alu_nw_a),
        .b             (alu_nw_b),
        .alu_ctrl      (alu_nw_ctrl),
        .result        (alu_nw_res),
        .zero          (alu_nw_zero),
        .narrow_op_hit (alu_nw_hit)
    );

    // 5. branch_comp signals
    logic [31:0] bc_rs1;
    logic [31:0] bc_rs2;
    logic        bc_eq;
    logic        bc_lt;
    logic        bc_ltu;

    branch_comp u_branch_comp (
        .rs1_data (bc_rs1),
        .rs2_data (bc_rs2),
        .br_eq    (bc_eq),
        .br_lt    (bc_lt),
        .br_ltu   (bc_ltu)
    );

    // 6. dmem signals
    logic        dm_we;
    logic [31:0] dm_addr;
    logic [31:0] dm_wdata;
    logic [31:0] dm_rdata;
    logic        dm_ss_hit;

    dmem #(.ENABLE_SILENT_STORE(1'b0)) u_dmem (
        .clk              (clk),
        .mem_write        (dm_we),
        .addr             (dm_addr),
        .write_data       (dm_wdata),
        .read_data        (dm_rdata),
        .silent_store_hit (dm_ss_hit)
    );

    // 7. dmem with Silent Store Suppression enabled
    logic        dm_ss1_we;
    logic [31:0] dm_ss1_addr;
    logic [31:0] dm_ss1_wdata;
    logic [31:0] dm_ss1_rdata;
    logic        dm_ss1_hit;

    dmem #(.ENABLE_SILENT_STORE(1'b1)) u_dmem_ss (
        .clk              (clk),
        .mem_write        (dm_ss1_we),
        .addr             (dm_ss1_addr),
        .write_data       (dm_ss1_wdata),
        .read_data        (dm_ss1_rdata),
        .silent_store_hit (dm_ss1_hit)
    );

    // 8. imem & control_unit for Macro-Op Fusion edge-case testing
    logic [31:0] im_pc;
    logic [31:0] im0_i0, im0_i1;
    logic [31:0] im1_i0, im1_i1;

    imem #(.ENABLE_FUSION(1'b0)) u_imem_base (
        .pc     (im_pc),
        .instr0 (im0_i0),
        .instr1 (im0_i1)
    );

    imem #(.ENABLE_FUSION(1'b1)) u_imem_fus (
        .pc     (im_pc),
        .instr0 (im1_i0),
        .instr1 (im1_i1)
    );

    logic [31:0] cu_instr0;
    logic [31:0] cu_instr1;
    logic        cu_last_word;
    logic        cu0_reg_write, cu0_mem_write, cu0_fused_op;
    logic [1:0]  cu0_alu_src_a, cu0_alu_src_b, cu0_result_src, cu0_pc_src;
    logic [2:0]  cu0_imm_src;
    logic [3:0]  cu0_alu_ctrl;
    logic        cu1_reg_write, cu1_mem_write, cu1_fused_op;
    logic [1:0]  cu1_alu_src_a, cu1_alu_src_b, cu1_result_src, cu1_pc_src;
    logic [2:0]  cu1_imm_src;
    logic [3:0]  cu1_alu_ctrl;

    control_unit #(.ENABLE_FUSION(1'b0)) u_cu_base (
        .instr0       (cu_instr0),
        .instr1       (cu_instr1),
        .is_last_word (cu_last_word),
        .br_eq        (1'b0),
        .br_lt        (1'b0),
        .br_ltu       (1'b0),
        .reg_write    (cu0_reg_write),
        .mem_write    (cu0_mem_write),
        .alu_src_a    (cu0_alu_src_a),
        .alu_src_b    (cu0_alu_src_b),
        .result_src   (cu0_result_src),
        .imm_src      (cu0_imm_src),
        .alu_ctrl     (cu0_alu_ctrl),
        .pc_src       (cu0_pc_src),
        .fused_op     (cu0_fused_op)
    );

    control_unit #(.ENABLE_FUSION(1'b1)) u_cu_fus (
        .instr0       (cu_instr0),
        .instr1       (cu_instr1),
        .is_last_word (cu_last_word),
        .br_eq        (1'b0),
        .br_lt        (1'b0),
        .br_ltu       (1'b0),
        .reg_write    (cu1_reg_write),
        .mem_write    (cu1_mem_write),
        .alu_src_a    (cu1_alu_src_a),
        .alu_src_b    (cu1_alu_src_b),
        .result_src   (cu1_result_src),
        .imm_src      (cu1_imm_src),
        .alu_ctrl     (cu1_alu_ctrl),
        .pc_src       (cu1_pc_src),
        .fused_op     (cu1_fused_op)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task automatic expect_eq32(input logic [31:0] got, input logic [31:0] exp, input string tag);
        if (got !== exp) begin
            $display("FAIL [%s]: got 0x%08x, expected 0x%08x", tag, got, exp);
            mismatches = mismatches + 1;
        end
    endtask

    task automatic expect_eq1(input logic got, input logic exp, input string tag);
        if (got !== exp) begin
            $display("FAIL [%s]: got %0b, expected %0b", tag, got, exp);
            mismatches = mismatches + 1;
        end
    endtask

    initial begin
        mismatches = 0;
        rst_n      = 1'b0;
        pc_en      = 1'b0;
        pc_next    = 32'd0;
        rf_we      = 1'b0;
        rf_rs1     = 5'd0;
        rf_rs2     = 5'd0;
        rf_rd      = 5'd0;
        rf_wdata   = 32'd0;
        ig_instr   = 32'd0;
        ig_src     = 3'd0;
        alu_a        = 32'd0;
        alu_b        = 32'd0;
        alu_ctrl     = 4'd0;
        alu_nw_a     = 32'd0;
        alu_nw_b     = 32'd0;
        alu_nw_ctrl  = 4'd0;
        bc_rs1     = 32'd0;
        bc_rs2     = 32'd0;
        dm_we        = 1'b0;
        dm_addr      = 32'd0;
        dm_wdata     = 32'd0;
        dm_ss1_we    = 1'b0;
        dm_ss1_addr  = 32'd0;
        dm_ss1_wdata = 32'd0;
        im_pc        = 32'd0;
        cu_instr0    = 32'h0000_0013;
        cu_instr1    = 32'h0000_0013;
        cu_last_word = 1'b0;

        // Test pc_reg reset, hold, and update
        @(posedge clk);
        #1;
        expect_eq32(pc_out, 32'h0000_0000, "pc_reset");
        @(negedge clk);
        rst_n   = 1'b1;
        pc_en   = 1'b0;
        pc_next = 32'h0000_0040;
        @(posedge clk);
        #1;
        expect_eq32(pc_out, 32'h0000_0000, "pc_hold");
        @(negedge clk);
        pc_en = 1'b1;
        @(posedge clk);
        #1;
        expect_eq32(pc_out, 32'h0000_0040, "pc_update");

        // Test regfile x0 hardwired zero & R/W
        @(negedge clk);
        rf_we    = 1'b1;
        rf_rd    = 5'd0;
        rf_wdata = 32'hDEAD_BEEF;
        @(posedge clk);
        #1;
        rf_rs1 = 5'd0;
        #1;
        expect_eq32(rf_rdata1, 32'h0000_0000, "regfile_x0");

        @(negedge clk);
        rf_rd    = 5'd12;
        rf_wdata = 32'hCAFE_BABE;
        @(posedge clk);
        #1;
        rf_rs2 = 5'd12;
        #1;
        expect_eq32(rf_rdata2, 32'hCAFE_BABE, "regfile_x12");

        // Test imm_gen I, S, B, U, J formats (including negative sign extensions)
        ig_instr = 32'hFFC0_0113; // ADDI x2, x0, -4
        ig_src   = 3'b000;
        #1;
        expect_eq32(ig_ext, 32'hFFFF_FFFC, "imm_I_neg");

        ig_instr = 32'hFEF0_2C23; // SW x15, -8(x0) -> imm=-8
        ig_src   = 3'b001;
        #1;
        expect_eq32(ig_ext, 32'hFFFF_FFF8, "imm_S_neg");

        ig_instr = 32'hFE02_1EE3; // BNE x4, x0, -4
        ig_src   = 3'b010;
        #1;
        expect_eq32(ig_ext, 32'hFFFF_FFFC, "imm_B_neg");

        ig_instr = 32'h1234_5DB7; // LUI x27, 0x12345
        ig_src   = 3'b011;
        #1;
        expect_eq32(ig_ext, 32'h1234_5000, "imm_U");

        ig_instr = 32'hFD9F_F06F; // JAL x0, -40
        ig_src   = 3'b100;
        #1;
        expect_eq32(ig_ext, 32'hFFFF_FFD8, "imm_J_neg");

        // Test alu operations & edge cases (sign, MSB, shamt masking)
        alu_a = 32'h8000_0004;
        alu_b = 32'h0000_0002;
        alu_ctrl = 4'b0111; // SRA
        #1;
        expect_eq32(alu_res, 32'hE000_0001, "alu_sra");
        alu_ctrl = 4'b0110; // SRL
        #1;
        expect_eq32(alu_res, 32'h2000_0001, "alu_srl");

        alu_a = 32'hFFFF_FFFF; // -1 signed, max unsigned
        alu_b = 32'h0000_0001;
        alu_ctrl = 4'b1000; // SLT
        #1;
        expect_eq32(alu_res, 32'd1, "alu_slt");
        alu_ctrl = 4'b1001; // SLTU
        #1;
        expect_eq32(alu_res, 32'd0, "alu_sltu");

        alu_a = 32'h0000_0005;
        alu_b = 32'h0000_0005;
        alu_ctrl = 4'b0001; // SUB
        #1;
        expect_eq32(alu_res, 32'd0, "alu_sub_zero");
        expect_eq1(alu_zero, 1'b1, "alu_zero_flag");

        // Test branch_comp
        bc_rs1 = 32'h8000_0000;
        bc_rs2 = 32'h7FFF_FFFF;
        #1;
        expect_eq1(bc_eq,  1'b0, "bc_eq");
        expect_eq1(bc_lt,  1'b1, "bc_lt");
        expect_eq1(bc_ltu, 1'b0, "bc_ltu");

        // Test dmem write + read (baseline ENABLE_SILENT_STORE=0)
        @(negedge clk);
        dm_we    = 1'b1;
        dm_addr  = 32'h0000_0024;
        dm_wdata = 32'hA5A5_5A5A;
        #1;
        expect_eq1(dm_ss_hit, 1'b0, "dmem_ss0_diff_hit");
        @(posedge clk);
        #1;
        // Identical write with ENABLE_SILENT_STORE=0 must not suppress or assert hit
        expect_eq1(dm_ss_hit, 1'b0, "dmem_ss0_same_hit");
        @(negedge clk);
        dm_we = 1'b0;
        #1;
        expect_eq32(dm_rdata, 32'hA5A5_5A5A, "dmem_rw");

        // Test dmem Silent Store Suppression (ENABLE_SILENT_STORE=1)
        // 1) Non-suppressed different write (0x0000_0000 -> 0xCAFE_1234)
        @(negedge clk);
        dm_ss1_we    = 1'b1;
        dm_ss1_addr  = 32'h0000_0024;
        dm_ss1_wdata = 32'hCAFE_1234;
        #1;
        expect_eq1(dm_ss1_hit, 1'b0, "dmem_ss1_diff_no_hit");
        expect_eq1(u_dmem_ss.eff_we, 1'b1, "dmem_ss1_diff_eff_we");
        @(posedge clk);
        #1;
        expect_eq32(dm_ss1_rdata, 32'hCAFE_1234, "dmem_ss1_diff_commit");

        // 2) Suppressed identical write (0xCAFE_1234 == 0xCAFE_1234)
        @(negedge clk);
        dm_ss1_we    = 1'b1;
        dm_ss1_addr  = 32'h0000_0024;
        dm_ss1_wdata = 32'hCAFE_1234;
        #1;
        expect_eq1(dm_ss1_hit, 1'b1, "dmem_ss1_same_hit");
        expect_eq1(u_dmem_ss.eff_we, 1'b0, "dmem_ss1_same_eff_we");
        @(posedge clk);
        #1;
        expect_eq32(dm_ss1_rdata, 32'hCAFE_1234, "dmem_ss1_same_preserved");

        // 3) No false silent-store hit when mem_write == 0
        @(negedge clk);
        dm_ss1_we = 1'b0;
        #1;
        expect_eq1(dm_ss1_hit, 1'b0, "dmem_ss1_we0_no_hit");
        expect_eq1(u_dmem_ss.eff_we, 1'b0, "dmem_ss1_we0_eff_we");

        // 4) Halt sentinel 0x0000_00FC must NEVER be suppressed (even if value matches)
        @(negedge clk);
        dm_ss1_we    = 1'b1;
        dm_ss1_addr  = 32'h0000_00FC;
        dm_ss1_wdata = 32'h0000_0000; // already 0 at t=0
        #1;
        expect_eq1(dm_ss1_hit, 1'b0, "dmem_ss1_halt_zero_no_hit");
        expect_eq1(u_dmem_ss.eff_we, 1'b1, "dmem_ss1_halt_zero_eff_we");
        @(posedge clk);
        #1;

        @(negedge clk);
        dm_ss1_we    = 1'b1;
        dm_ss1_addr  = 32'h0000_00FC;
        dm_ss1_wdata = 32'h0000_0001; // write 1
        #1;
        expect_eq1(dm_ss1_hit, 1'b0, "dmem_ss1_halt_first_no_hit");
        expect_eq1(u_dmem_ss.eff_we, 1'b1, "dmem_ss1_halt_first_eff_we");
        @(posedge clk);
        #1;
        expect_eq32(dm_ss1_rdata, 32'h0000_0001, "dmem_ss1_halt_commit");

        @(negedge clk);
        dm_ss1_we    = 1'b1;
        dm_ss1_addr  = 32'h0000_00FC;
        dm_ss1_wdata = 32'h0000_0001; // identical write to 0xFC must still write
        #1;
        expect_eq1(dm_ss1_hit, 1'b0, "dmem_ss1_halt_repeat_no_hit");
        expect_eq1(u_dmem_ss.eff_we, 1'b1, "dmem_ss1_halt_repeat_eff_we");
        @(posedge clk);
        #1;
        dm_ss1_we = 1'b0;

        // Test Dynamic Narrow-Width ALU Gating
        // Baseline ENABLE_NARROW_ALU=0 must never assert narrow_op_hit
        alu_a    = 32'sd100;
        alu_b    = 32'sd250;
        alu_ctrl = 4'b0000; // ADD
        #1;
        expect_eq32(alu_res, 32'sd350, "alu_nw0_add");
        expect_eq1(alu_narrow_hit, 1'b0, "alu_nw0_no_hit");

        // Narrow positive & negative ADD (hit == 1)
        alu_nw_ctrl = 4'b0000; // ADD
        alu_nw_a = 32'sd100;
        alu_nw_b = 32'sd250;
        #1;
        expect_eq32(alu_nw_res, 32'sd350, "alu_nw1_add_pos");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_add_pos_hit");

        alu_nw_a = -32'sd12;
        alu_nw_b = -32'sd30;
        #1;
        expect_eq32(alu_nw_res, -32'sd42, "alu_nw1_add_neg");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_add_neg_hit");

        alu_nw_a = 32'sd32767;
        alu_nw_b = -32'sd32768;
        #1;
        expect_eq32(alu_nw_res, -32'sd1, "alu_nw1_add_boundary");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_add_boundary_hit");

        // Narrow positive & negative SUB (hit == 1)
        alu_nw_ctrl = 4'b0001; // SUB
        alu_nw_a = 32'sd50;
        alu_nw_b = 32'sd80;
        #1;
        expect_eq32(alu_nw_res, -32'sd30, "alu_nw1_sub_pos");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_sub_pos_hit");

        alu_nw_a = -32'sd100;
        alu_nw_b = -32'sd40;
        #1;
        expect_eq32(alu_nw_res, -32'sd60, "alu_nw1_sub_neg");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_sub_neg_hit");

        // Narrow positive & negative AND, OR, XOR (hit == 1)
        alu_nw_ctrl = 4'b0010; // AND
        alu_nw_a = -32'sd1;
        alu_nw_b = 32'h0000_0055;
        #1;
        expect_eq32(alu_nw_res, 32'h0000_0055, "alu_nw1_and_mixed");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_and_mixed_hit");

        alu_nw_a = -32'sd2;
        alu_nw_b = -32'sd3;
        #1;
        expect_eq32(alu_nw_res, 32'hFFFF_FFFC, "alu_nw1_and_neg");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_and_neg_hit");

        alu_nw_ctrl = 4'b0011; // OR
        alu_nw_a = -32'sd16;
        alu_nw_b = 32'h0000_0005;
        #1;
        expect_eq32(alu_nw_res, 32'hFFFF_FFF5, "alu_nw1_or_mixed");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_or_mixed_hit");

        alu_nw_a = 32'h0000_00F0;
        alu_nw_b = 32'h0000_000F;
        #1;
        expect_eq32(alu_nw_res, 32'h0000_00FF, "alu_nw1_or_pos");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_or_pos_hit");

        alu_nw_ctrl = 4'b0100; // XOR
        alu_nw_a = -32'sd1;
        alu_nw_b = 32'h0000_00FF;
        #1;
        expect_eq32(alu_nw_res, 32'hFFFF_FF00, "alu_nw1_xor_mixed");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_xor_mixed_hit");

        alu_nw_a = -32'sd1;
        alu_nw_b = -32'sd2;
        #1;
        expect_eq32(alu_nw_res, 32'h0000_0001, "alu_nw1_xor_neg");
        expect_eq1(alu_nw_hit, 1'b1, "alu_nw1_xor_neg_hit");

        // 16-bit signed overflow corner cases (exact 32-bit result, hit == 0)
        alu_nw_ctrl = 4'b0000; // ADD: 32767 + 1 = 32768
        alu_nw_a = 32'sd32767;
        alu_nw_b = 32'sd1;
        #1;
        expect_eq32(alu_nw_res, 32'sd32768, "alu_nw1_ovf_pos");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_ovf_pos_no_hit");

        alu_nw_ctrl = 4'b0001; // SUB: -32768 - 1 = -32769
        alu_nw_a = -32'sd32768;
        alu_nw_b = 32'sd1;
        #1;
        expect_eq32(alu_nw_res, -32'sd32769, "alu_nw1_ovf_neg");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_ovf_neg_no_hit");

        alu_nw_ctrl = 4'b0000; // ADD: -32768 + (-32768) = -65536
        alu_nw_a = -32'sd32768;
        alu_nw_b = -32'sd32768;
        #1;
        expect_eq32(alu_nw_res, -32'sd65536, "alu_nw1_ovf_min");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_ovf_min_no_hit");

        alu_nw_ctrl = 4'b0001; // SUB: 32767 - (-32768) = 65535
        alu_nw_a = 32'sd32767;
        alu_nw_b = -32'sd32768;
        #1;
        expect_eq32(alu_nw_res, 32'sd65535, "alu_nw1_ovf_max");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_ovf_max_no_hit");

        // Wide 32-bit operands & non-narrow boundaries (hit == 0)
        alu_nw_ctrl = 4'b0000; // ADD
        alu_nw_a = 32'h1234_5678;
        alu_nw_b = 32'h0000_0001;
        #1;
        expect_eq32(alu_nw_res, 32'h1234_5679, "alu_nw1_wide_add");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_wide_add_no_hit");

        alu_nw_a = 32'h0000_8000; // +32768 (not 16-bit signed narrow!)
        alu_nw_b = 32'h0000_0001;
        #1;
        expect_eq32(alu_nw_res, 32'h0000_8001, "alu_nw1_32768_add");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_32768_no_hit");

        alu_nw_ctrl = 4'b0010; // AND with -32769 (wide)
        alu_nw_a = 32'hFFFF_7FFF;
        alu_nw_b = 32'h0000_00FF;
        #1;
        expect_eq32(alu_nw_res, 32'h0000_00FF, "alu_nw1_wide_and");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_wide_and_no_hit");

        // Non-eligible ALU operation (SLL) with narrow operands (hit == 0)
        alu_nw_ctrl = 4'b0101; // SLL
        alu_nw_a = 32'sd5;
        alu_nw_b = 32'sd2;
        #1;
        expect_eq32(alu_nw_res, 32'sd20, "alu_nw1_sll");
        expect_eq1(alu_nw_hit, 1'b0, "alu_nw1_sll_no_hit");

        // Test Macro-Op Fusion (imem dual fetch + control_unit detector edge cases)
        u_imem_base.mem[0]    = 32'h1234_52B7; // LUI x5, 0x12345
        u_imem_base.mem[1]    = 32'h6782_8293; // ADDI x5, x5, 0x678
        u_imem_fus.mem[0]     = 32'h1234_52B7;
        u_imem_fus.mem[1]     = 32'h6782_8293;
        u_imem_fus.mem[255]   = 32'h1234_52B7;
        u_imem_fus.mem[256]   = 32'h6782_8293;
        u_imem_fus.mem[1023]  = 32'h1234_52B7;
        im_pc = 32'h0000_0000;
        #1;
        expect_eq32(im0_i0, 32'h1234_52B7, "imem0_i0");
        expect_eq32(im0_i1, 32'h0000_0013, "imem0_i1_nop");
        expect_eq32(im1_i0, 32'h1234_52B7, "imem1_i0");
        expect_eq32(im1_i1, 32'h6782_8293, "imem1_i1_dual");

        // With 4 KB IMEM (1024 words), word 255 (0x03FC) must fetch word 256 without clamping
        im_pc = 32'h0000_03FC;
        #1;
        expect_eq32(im1_i0, 32'h1234_52B7, "imem1_w255_i0");
        expect_eq32(im1_i1, 32'h6782_8293, "imem1_w255_i1_4kb");

        // Last IMEM word (index 1023, 0x0FFC) must clamp instr1 to NOP (never wrap to mem[0])
        im_pc = 32'h0000_0FFC;
        #1;
        expect_eq32(im1_i0, 32'h1234_52B7, "imem1_last_i0");
        expect_eq32(im1_i1, 32'h0000_0013, "imem1_last_clamped_nop");

        // Valid Pair 1: LUI x5, 0x12345 + ADDI x5, x5, 0x678
        cu_last_word = 1'b0;
        cu_instr0    = 32'h1234_52B7;
        cu_instr1    = 32'h6782_8293;
        #1;
        expect_eq1(cu0_fused_op, 1'b0, "cu_fus0_lui_no_fuse");
        expect_eq1(cu1_fused_op, 1'b1, "cu_fus1_lui_addi_hit");
        expect_eq1(cu1_pc_src == 2'b11, 1'b1, "cu_fus1_lui_pc8");
        expect_eq1(cu1_alu_src_a == 2'b10, 1'b1, "cu_fus1_lui_src_a");
        expect_eq1(cu1_alu_src_b == 2'b10, 1'b1, "cu_fus1_lui_src_b");
        expect_eq1(cu1_result_src == 2'b00, 1'b1, "cu_fus1_lui_wb_alu");

        // Valid Pair 2: ADD x9, x1, x6 + LW x9, 0(x9)
        cu_instr0 = 32'h0060_84B3; // ADD x9, x1, x6
        cu_instr1 = 32'h0004_A483; // LW x9, 0(x9)
        #1;
        expect_eq1(cu0_fused_op, 1'b0, "cu_fus0_add_lw_no_fuse");
        expect_eq1(cu1_fused_op, 1'b1, "cu_fus1_add_lw_hit");
        expect_eq1(cu1_pc_src == 2'b11, 1'b1, "cu_fus1_add_lw_pc8");
        expect_eq1(cu1_result_src == 2'b01, 1'b1, "cu_fus1_add_lw_wb_mem");

        // Non-fusible lookalike 1: rd0 == x0 (LUI x0 + ADDI x0, x0, 1)
        cu_instr0 = 32'h1234_5037; // LUI x0, 0x12345
        cu_instr1 = 32'h0010_0013; // ADDI x0, x0, 1
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_lui_rd0_x0");

        // Non-fusible lookalike 2: rd0 == x0 (ADD x0, x1, x2 + LW x0, 0(x0))
        cu_instr0 = 32'h0020_8033; // ADD x0, x1, x2
        cu_instr1 = 32'h0000_2003; // LW x0, 0(x0)
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_add_lw_rd0_x0");

        // Non-fusible lookalike 3: rd0 != rd1 (LUI x5 + ADDI x6, x5, 1)
        cu_instr0 = 32'h1234_52B7; // LUI x5, 0x12345
        cu_instr1 = 32'h0012_8313; // ADDI x6, x5, 1
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_lui_rd_mismatch");

        // Non-fusible lookalike 4: rs1_1 != rd0 (LUI x5 + ADDI x5, x6, 1)
        cu_instr0 = 32'h1234_52B7; // LUI x5, 0x12345
        cu_instr1 = 32'h0013_0293; // ADDI x5, x6, 1
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_lui_rs1_mismatch");

        // Non-fusible lookalike 5: rd0 != rd1 (ADD x9, x1, x6 + LW x8, 0(x9))
        cu_instr0 = 32'h0060_84B3; // ADD x9, x1, x6
        cu_instr1 = 32'h0004_A403; // LW x8, 0(x9)
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_lw_rd_mismatch");

        // Non-fusible lookalike 6: rs1_1 != rd0 (ADD x9, x1, x6 + LW x9, 0(x1))
        cu_instr0 = 32'h0060_84B3; // ADD x9, x1, x6
        cu_instr1 = 32'h0000_A483; // LW x9, 0(x1)
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_lw_rs1_mismatch");

        // Non-fusible lookalike 7: LW with non-zero imm12 (ADD x9, x1, x6 + LW x9, 4(x9))
        cu_instr0 = 32'h0060_84B3; // ADD x9, x1, x6
        cu_instr1 = 32'h0044_A483; // LW x9, 4(x9)
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_lw_nonzero_imm");

        // Non-fusible lookalike 8: SUB + LW (funct7 != 7'b0000000)
        cu_instr0 = 32'h4060_84B3; // SUB x9, x1, x6
        cu_instr1 = 32'h0004_A483; // LW x9, 0(x9)
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_sub_lw");

        // Non-fusible lookalike 9: pc[9:2] == 8'hFF (is_last_word == 1)
        cu_last_word = 1'b1;
        cu_instr0    = 32'h1234_52B7; // LUI x5, 0x12345
        cu_instr1    = 32'h6782_8293; // ADDI x5, x5, 0x678
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_last_word_lui");

        cu_instr0 = 32'h0060_84B3; // ADD x9, x1, x6
        cu_instr1 = 32'h0004_A483; // LW x9, 0(x9)
        #1;
        expect_eq1(cu1_fused_op, 1'b0, "cu_nofus_last_word_lw");
        cu_last_word = 1'b0;

        if (mismatches == 0) begin
            $display("PASS [tb_units]: All unit tests verified");
        end else begin
            $display("FAIL [tb_units]: mismatches=%0d", mismatches);
        end

        $finish;
    end

endmodule
