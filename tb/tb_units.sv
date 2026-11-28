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
        alu_a      = 32'd0;
        alu_b      = 32'd0;
        alu_ctrl   = 4'd0;
        bc_rs1     = 32'd0;
        bc_rs2     = 32'd0;
        dm_we      = 1'b0;
        dm_addr    = 32'd0;
        dm_wdata   = 32'd0;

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

        // Test dmem write + read
        @(negedge clk);
        dm_we    = 1'b1;
        dm_addr  = 32'h0000_0024;
        dm_wdata = 32'hA5A5_5A5A;
        @(posedge clk);
        #1;
        dm_we = 1'b0;
        #1;
        expect_eq32(dm_rdata, 32'hA5A5_5A5A, "dmem_rw");
        expect_eq1(dm_ss_hit, 1'b0, "dmem_ss_off");

        if (mismatches == 0) begin
            $display("PASS [tb_units]: All unit tests verified");
        end else begin
            $display("FAIL [tb_units]: mismatches=%0d", mismatches);
        end

        $finish;
    end

endmodule
