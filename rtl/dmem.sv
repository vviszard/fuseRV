`timescale 1ns/1ps

module dmem #(
    parameter bit ENABLE_SILENT_STORE = 1'b0,
    parameter int DMEM_WORDS          = 1024
) (
    input  logic        clk,
    input  logic        mem_write,
    input  logic [31:0] addr,
    input  logic [31:0] write_data,
    output logic [31:0] read_data,
    output logic        silent_store_hit
);

    localparam logic [31:0] HALT_SENTINEL_ADDR = 32'h0000_00FC;
    localparam int          ADDR_W             = $clog2(DMEM_WORDS);

    logic [31:0]       mem [0:DMEM_WORDS-1];
    logic [ADDR_W-1:0] word_addr;
    logic              eff_we;

    initial begin
        for (int i = 0; i < DMEM_WORDS; i = i + 1) begin
            mem[i] = 32'h0000_0000;
        end
    end

    assign word_addr = addr[ADDR_W+1:2];
    assign read_data = mem[word_addr];

    // Phase 3: Silent Store Suppression (gated by ENABLE_SILENT_STORE)
    // Suppress identical writes except writes targeting halt sentinel 0x0000_00FC.
    always_comb begin
        silent_store_hit = 1'b0;
        eff_we           = mem_write;

        if (ENABLE_SILENT_STORE && mem_write &&
            (read_data == write_data) && (addr != HALT_SENTINEL_ADDR)) begin
            eff_we           = 1'b0;
            silent_store_hit = 1'b1;
        end
    end

    always_ff @(posedge clk) begin
        if (eff_we) begin
            mem[word_addr] <= write_data;
        end
    end

endmodule
