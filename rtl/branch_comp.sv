`timescale 1ns/1ps

module branch_comp (
    input  logic [31:0] rs1_data,
    input  logic [31:0] rs2_data,
    output logic        br_eq,
    output logic        br_lt,
    output logic        br_ltu
);

    assign br_eq  = (rs1_data == rs2_data);
    assign br_lt  = ($signed(rs1_data) < $signed(rs2_data));
    assign br_ltu = (rs1_data < rs2_data);

endmodule
