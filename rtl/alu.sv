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

    logic               a_is_narrow;
    logic               b_is_narrow;
    logic               op_is_narrow_eligible;
    logic               narrow_mode;
    logic [31:0]        a_eff;
    logic [31:0]        b_eff;
    logic signed [31:0] a_signed;
    logic signed [31:0] b_signed;
    logic [4:0]         shamt;
    logic [15:0]        lo16;
    logic [16:0]        res17;
    logic               ovf16;

    // 16-bit signed narrow detection: upper 16 bits equal bit [15]
    assign a_is_narrow = (a[31:16] == {16{a[15]}});
    assign b_is_narrow = (b[31:16] == {16{b[15]}});
    assign op_is_narrow_eligible = (alu_ctrl == ALU_ADD) || (alu_ctrl == ALU_SUB) ||
                                   (alu_ctrl == ALU_AND) || (alu_ctrl == ALU_OR)  ||
                                   (alu_ctrl == ALU_XOR);
    assign narrow_mode = ENABLE_NARROW_ALU && op_is_narrow_eligible &&
                         a_is_narrow && b_is_narrow;

    // Isolate upper 16-bit slice inputs to 16'h0000 in narrow mode to suppress switching
    assign a_eff = narrow_mode ? {16'h0000, a[15:0]} : a;
    assign b_eff = narrow_mode ? {16'h0000, b[15:0]} : b;

    assign a_signed = $signed(a_eff);
    assign b_signed = $signed(b_eff);
    assign shamt    = b_eff[4:0];

    // Phase 4: Dynamic Narrow-Width Operand Gating (gated by ENABLE_NARROW_ALU)
    always_comb begin
        result        = 32'h0000_0000;
        narrow_op_hit = 1'b0;
        lo16          = 16'h0000;
        res17         = 17'h00000;
        ovf16         = 1'b0;

        if (narrow_mode) begin
            case (alu_ctrl)
                ALU_ADD,
                ALU_SUB: begin
                    res17 = (alu_ctrl == ALU_ADD)
                            ? ({a[15], a[15:0]} + {b[15], b[15:0]})
                            : ({a[15], a[15:0]} - {b[15], b[15:0]});
                    ovf16 = (res17[16] != res17[15]);
                    if (!ovf16) begin
                        result        = {{16{res17[15]}}, res17[15:0]};
                        narrow_op_hit = 1'b1;
                    end else begin
                        result        = {{15{res17[16]}}, res17};
                        narrow_op_hit = 1'b0;
                    end
                end
                ALU_AND,
                ALU_OR,
                ALU_XOR: begin
                    case (alu_ctrl)
                        ALU_AND: lo16 = a[15:0] & b[15:0];
                        ALU_OR:  lo16 = a[15:0] | b[15:0];
                        default: lo16 = a[15:0] ^ b[15:0];
                    endcase
                    result        = {{16{lo16[15]}}, lo16};
                    narrow_op_hit = 1'b1;
                end
                default: begin
                    result        = 32'h0000_0000;
                    narrow_op_hit = 1'b0;
                end
            endcase
        end else begin
            case (alu_ctrl)
                ALU_ADD:  result = a_eff + b_eff;
                ALU_SUB:  result = a_eff - b_eff;
                ALU_AND:  result = a_eff & b_eff;
                ALU_OR:   result = a_eff | b_eff;
                ALU_XOR:  result = a_eff ^ b_eff;
                ALU_SLL:  result = a_eff << shamt;
                ALU_SRL:  result = a_eff >> shamt;
                ALU_SRA:  result = $unsigned(a_signed >>> shamt);
                ALU_SLT:  result = (a_signed < b_signed) ? 32'd1 : 32'd0;
                ALU_SLTU: result = (a_eff < b_eff) ? 32'd1 : 32'd0;
                default:  result = 32'h0000_0000;
            endcase
        end
    end

    assign zero = (result == 32'h0000_0000);

endmodule
