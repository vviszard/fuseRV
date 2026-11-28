`timescale 1ns/1ps

module alu #(
    parameter bit ENABLE_NARROW_ALU = 1'b0
) (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic [3:0]  alu_ctrl,
    output logic [31:0] result,
    output logic        zero,
    output logic        narrow_op_hit
);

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

    logic signed [31:0] a_signed;
    logic signed [31:0] b_signed;
    logic [4:0]         shamt;

    assign a_signed = $signed(a);
    assign b_signed = $signed(b);
    assign shamt    = b[4:0];

    // Phase 1 baseline: ENABLE_NARROW_ALU is wired as a 0-default pass-through.
    // Phase 4 will add dynamic 16-bit operand gating when ENABLE_NARROW_ALU == 1.
    always_comb begin
        result        = 32'h0000_0000;
        narrow_op_hit = 1'b0;

        case (alu_ctrl)
            ALU_ADD:  result = a + b;
            ALU_SUB:  result = a - b;
            ALU_AND:  result = a & b;
            ALU_OR:   result = a | b;
            ALU_XOR:  result = a ^ b;
            ALU_SLL:  result = a << shamt;
            ALU_SRL:  result = a >> shamt;
            ALU_SRA:  result = $unsigned(a_signed >>> shamt);
            ALU_SLT:  result = (a_signed < b_signed) ? 32'd1 : 32'd0;
            ALU_SLTU: result = (a < b) ? 32'd1 : 32'd0;
            default:  result = 32'h0000_0000;
        endcase

        if (ENABLE_NARROW_ALU) begin
            narrow_op_hit = 1'b0;
        end
    end

    assign zero = (result == 32'h0000_0000);

endmodule
