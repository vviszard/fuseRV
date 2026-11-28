`timescale 1ns/1ps

module imem #(
    parameter bit    ENABLE_FUSION  = 1'b0,
    parameter string IMEM_INIT_FILE = ""
) (
    input  logic [31:0] pc,
    output logic [31:0] instr0,
    output logic [31:0] instr1
);

    localparam logic [31:0] NOP_INSTR = 32'h0000_0013; // ADDI x0, x0, 0

    logic [31:0] mem [0:255];
    logic [7:0]  word_addr;
    logic [7:0]  next_word_addr;

`ifndef SYNTHESIS
    string hex_file;
`endif

    initial begin
        for (int i = 0; i < 256; i = i + 1) begin
            mem[i] = NOP_INSTR;
        end
`ifndef SYNTHESIS
        if ($value$plusargs("HEX=%s", hex_file) && (hex_file != "")) begin
            $readmemh(hex_file, mem);
        end else if (IMEM_INIT_FILE != "") begin
            $readmemh(IMEM_INIT_FILE, mem);
        end
`else
        if (IMEM_INIT_FILE != "") begin
            $readmemh(IMEM_INIT_FILE, mem);
        end
`endif
    end

    assign word_addr      = pc[9:2];
    assign next_word_addr = word_addr + 8'd1;

    // Phase 5: Dual-word combinational read when ENABLE_FUSION == 1
    // Clamp instr1 to NOP when pc[9:2] == 8'hFF to prevent out-of-bounds wraparound.
    always_comb begin
        instr0 = mem[word_addr];
        if (ENABLE_FUSION) begin
            instr1 = (word_addr == 8'hFF) ? NOP_INSTR : mem[next_word_addr];
        end else begin
            instr1 = NOP_INSTR;
        end
    end

endmodule
