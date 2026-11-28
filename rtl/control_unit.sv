`timescale 1ns/1ps

module control_unit #(
    parameter bit ENABLE_FUSION = 1'b0
) (
    input  logic [31:0] instr0,
    input  logic [31:0] instr1,
    input  logic        is_last_word,
    input  logic        br_eq,
    input  logic        br_lt,
    input  logic        br_ltu,
    output logic        reg_write,
    output logic        mem_write,
    output logic [1:0]  alu_src_a,
    output logic [1:0]  alu_src_b,
    output logic [1:0]  result_src,
    output logic [2:0]  imm_src,
    output logic [3:0]  alu_ctrl,
    output logic [1:0]  pc_src,
    output logic        fused_op
);

    // RV32I Opcodes
    localparam logic [6:0] OP_RTYPE  = 7'b0110011;
    localparam logic [6:0] OP_ITYPE  = 7'b0010011;
    localparam logic [6:0] OP_LOAD   = 7'b0000011;
    localparam logic [6:0] OP_STORE  = 7'b0100011;
    localparam logic [6:0] OP_BRANCH = 7'b1100011;
    localparam logic [6:0] OP_JAL    = 7'b1101111;
    localparam logic [6:0] OP_JALR   = 7'b1100111;
    localparam logic [6:0] OP_LUI    = 7'b0110111;
    localparam logic [6:0] OP_AUIPC  = 7'b0010111;

    // Immediate format encodings
    localparam logic [2:0] IMM_I = 3'b000;
    localparam logic [2:0] IMM_S = 3'b001;
    localparam logic [2:0] IMM_B = 3'b010;
    localparam logic [2:0] IMM_U = 3'b011;
    localparam logic [2:0] IMM_J = 3'b100;

    // Writeback result_src encodings
    localparam logic [1:0] WB_ALU = 2'b00;
    localparam logic [1:0] WB_MEM = 2'b01;
    localparam logic [1:0] WB_PC4 = 2'b10;
    localparam logic [1:0] WB_IMM = 2'b11;

    // ALU control encodings
    localparam logic [3:0] ALU_ADD  = 4'b0000;
    localparam logic [3:0] ALU_SUB  = 4'b0001;
    localparam logic [3:0] ALU_AND  = 4'b0010;
    localparam logic [3:0] ALU_OR   = 4'b0011;
    localparam logic [3:0] ALU_XOR  = 4'b0100;
    localparam logic [3:0] ALU_SLL  = 4'b0101;
    localparam logic [3:0] ALU_SRL  = 4'b0110;
    localparam logic [3:0] ALU_SRA  = 4'b0111;
    localparam logic [3:0] ALU_SLT  = 4'b1000;
    localparam logic [3:0] ALU_SLTU = 4'b1001;

    // PC next-state encodings
    localparam logic [1:0] PC_PLUS4  = 2'b00;
    localparam logic [1:0] PC_TARGET = 2'b01;
    localparam logic [1:0] PC_JALR   = 2'b10;
    localparam logic [1:0] PC_PLUS8  = 2'b11;

    logic [6:0]  opcode;
    logic [4:0]  rd0;
    logic [2:0]  funct3;
    logic [6:0]  funct7;

    logic [6:0]  op1;
    logic [4:0]  rd1;
    logic [2:0]  f3_1;
    logic [4:0]  rs1_1;
    logic [11:0] imm12_1;

    logic        alu_op_ri;
    logic        branch;
    logic        jump;
    logic        jalr;
    logic        branch_taken;
    logic        can_fuse;
    logic        fuse_lui_addi;
    logic        fuse_add_lw;

    assign opcode  = instr0[6:0];
    assign rd0     = instr0[11:7];
    assign funct3  = instr0[14:12];
    assign funct7  = instr0[31:25];

    assign op1     = instr1[6:0];
    assign rd1     = instr1[11:7];
    assign f3_1    = instr1[14:12];
    assign rs1_1   = instr1[19:15];
    assign imm12_1 = instr1[31:20];

    // Phase 5: Macro-Op Fusion Pair Detection (gated by ENABLE_FUSION)
    always_comb begin
        can_fuse      = ENABLE_FUSION && !is_last_word && (rd0 != 5'd0) &&
                        (rd0 == rd1) && (rs1_1 == rd0);
        fuse_lui_addi = can_fuse && (opcode == OP_LUI) &&
                        (op1 == OP_ITYPE) && (f3_1 == 3'b000);
        fuse_add_lw   = can_fuse && (opcode == OP_RTYPE) && (funct3 == 3'b000) &&
                        (funct7 == 7'b0000000) && (op1 == OP_LOAD) &&
                        (f3_1 == 3'b010) && (imm12_1 == 12'd0);
    end

    // Main Decoder
    always_comb begin
        reg_write  = 1'b0;
        mem_write  = 1'b0;
        alu_src_a  = 2'b00;
        alu_src_b  = 2'b00;
        result_src = WB_ALU;
        imm_src    = IMM_I;
        alu_op_ri  = 1'b0;
        branch     = 1'b0;
        jump       = 1'b0;
        jalr       = 1'b0;

        case (opcode)
            OP_RTYPE: begin
                reg_write  = 1'b1;
                alu_src_a  = 2'b00;
                alu_src_b  = 2'b00;
                result_src = fuse_add_lw ? WB_MEM : WB_ALU;
                alu_op_ri  = 1'b1;
            end
            OP_ITYPE: begin
                reg_write  = 1'b1;
                alu_src_a  = 2'b00;
                alu_src_b  = 2'b01;
                result_src = WB_ALU;
                imm_src    = IMM_I;
                alu_op_ri  = 1'b1;
            end
            OP_LOAD: begin
                if (funct3 == 3'b010) begin // LW
                    reg_write  = 1'b1;
                    alu_src_a  = 2'b00;
                    alu_src_b  = 2'b01;
                    result_src = WB_MEM;
                    imm_src    = IMM_I;
                end
            end
            OP_STORE: begin
                if (funct3 == 3'b010) begin // SW
                    mem_write  = 1'b1;
                    alu_src_a  = 2'b00;
                    alu_src_b  = 2'b01;
                    imm_src    = IMM_S;
                end
            end
            OP_BRANCH: begin
                imm_src = IMM_B;
                branch  = 1'b1;
            end
            OP_JAL: begin
                reg_write  = 1'b1;
                result_src = WB_PC4;
                imm_src    = IMM_J;
                jump       = 1'b1;
            end
            OP_JALR: begin
                if (funct3 == 3'b000) begin // JALR
                    reg_write  = 1'b1;
                    alu_src_a  = 2'b00;
                    alu_src_b  = 2'b01;
                    result_src = WB_PC4;
                    imm_src    = IMM_I;
                    jalr       = 1'b1;
                end
            end
            OP_LUI: begin
                reg_write  = 1'b1;
                alu_src_a  = fuse_lui_addi ? 2'b10 : 2'b00;
                alu_src_b  = fuse_lui_addi ? 2'b10 : 2'b00;
                result_src = fuse_lui_addi ? WB_ALU : WB_IMM;
                imm_src    = IMM_U;
            end
            OP_AUIPC: begin
                reg_write  = 1'b1;
                alu_src_a  = 2'b01; // PC
                alu_src_b  = 2'b01; // imm_u
                result_src = WB_ALU;
                imm_src    = IMM_U;
            end
            default: begin
                // Safe NOP defaults already set above
            end
        endcase
    end

    // ALU Decoder
    always_comb begin
        alu_ctrl = ALU_ADD;
        if (alu_op_ri) begin
            case (funct3)
                3'b000: alu_ctrl = ((opcode == OP_RTYPE) && funct7[5]) ? ALU_SUB : ALU_ADD;
                3'b001: alu_ctrl = ALU_SLL;
                3'b010: alu_ctrl = ALU_SLT;
                3'b011: alu_ctrl = ALU_SLTU;
                3'b100: alu_ctrl = ALU_XOR;
                3'b101: alu_ctrl = funct7[5] ? ALU_SRA : ALU_SRL;
                3'b110: alu_ctrl = ALU_OR;
                3'b111: alu_ctrl = ALU_AND;
                default: alu_ctrl = ALU_ADD;
            endcase
        end
    end

    // Branch Condition Evaluation
    always_comb begin
        branch_taken = 1'b0;
        if (branch) begin
            case (funct3)
                3'b000:  branch_taken =  br_eq;  // BEQ
                3'b001:  branch_taken = !br_eq;  // BNE
                3'b100:  branch_taken =  br_lt;  // BLT
                3'b101:  branch_taken = !br_lt;  // BGE
                3'b110:  branch_taken =  br_ltu; // BLTU
                3'b111:  branch_taken = !br_ltu; // BGEU
                default: branch_taken = 1'b0;
            endcase
        end
    end

    // Next PC Select + Macro-Op Fusion PC+8 Advance
    always_comb begin
        pc_src   = PC_PLUS4;
        fused_op = fuse_lui_addi || fuse_add_lw;

        if (fused_op) begin
            pc_src = PC_PLUS8;
        end else if (jalr) begin
            pc_src = PC_JALR;
        end else if (jump || branch_taken) begin
            pc_src = PC_TARGET;
        end
    end

endmodule
