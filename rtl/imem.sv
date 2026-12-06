`timescale 1ns/1ps

module imem #(
    parameter bit    ENABLE_FUSION  = 1'b0,
    parameter string IMEM_INIT_FILE = "",
    parameter int    IMEM_WORDS     = 1024
) (
    input  logic [31:0] pc,
    output logic [31:0] instr0,
    output logic [31:0] instr1
);

    localparam logic [31:0]       NOP_INSTR      = 32'h0000_0013; // ADDI x0, x0, 0
    localparam int                ADDR_W         = $clog2(IMEM_WORDS);
    localparam logic [ADDR_W-1:0] LAST_WORD_ADDR = ADDR_W'(IMEM_WORDS - 1);

    logic [31:0]       mem [0:IMEM_WORDS-1];
    logic [ADDR_W-1:0] word_addr;
    logic [ADDR_W-1:0] next_word_addr;

`ifndef SYNTHESIS
    string hex_file;
`endif

    initial begin
        for (int i = 0; i < IMEM_WORDS; i = i + 1) begin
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

    assign word_addr      = pc[ADDR_W+1:2];
    assign next_word_addr = word_addr + {{(ADDR_W-1){1'b0}}, 1'b1};

    // Dual-word combinational read when ENABLE_FUSION == 1.
    // Clamp instr1 to NOP on the final IMEM word to prevent out-of-bounds wraparound.
    always_comb begin
        instr0 = mem[word_addr];
        if (ENABLE_FUSION) begin
            instr1 = (word_addr == LAST_WORD_ADDR) ? NOP_INSTR : mem[next_word_addr];
        end else begin
            instr1 = NOP_INSTR;
        end
    end

endmodule
