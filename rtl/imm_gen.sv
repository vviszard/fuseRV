`timescale 1ns/1ps

module imm_gen (
    input  logic [31:0] instr,
    input  logic [2:0]  imm_src,
    output logic [31:0] imm_ext
);

    localparam logic [2:0] IMM_I = 3'b000;
    localparam logic [2:0] IMM_S = 3'b001;
    localparam logic [2:0] IMM_B = 3'b010;
    localparam logic [2:0] IMM_U = 3'b011;
    localparam logic [2:0] IMM_J = 3'b100;

    always_comb begin
        imm_ext = 32'h0000_0000;
        case (imm_src)
            IMM_I:   imm_ext = {{20{instr[31]}}, instr[31:20]};
            IMM_S:   imm_ext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            IMM_B:   imm_ext = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            IMM_U:   imm_ext = {instr[31:12], 12'h000};
            IMM_J:   imm_ext = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            default: imm_ext = 32'h0000_0000;
        endcase
    end

endmodule
