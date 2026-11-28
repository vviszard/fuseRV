`timescale 1ns/1ps

module dmem #(
    parameter bit ENABLE_SILENT_STORE = 1'b0
) (
    input  logic        clk,
    input  logic        mem_write,
    input  logic [31:0] addr,
    input  logic [31:0] write_data,
    output logic [31:0] read_data,
    output logic        silent_store_hit
);

    logic [31:0] mem [0:255];
    logic [7:0]  word_addr;

    initial begin
        for (int i = 0; i < 256; i = i + 1) begin
            mem[i] = 32'h0000_0000;
        end
    end

    assign word_addr = addr[9:2];
    assign read_data = mem[word_addr];

    // Phase 1 baseline: ENABLE_SILENT_STORE is wired as a 0-default pass-through.
    // Phase 3 will suppress matching writes (except 0x0000_00FC) when ENABLE_SILENT_STORE == 1.
    always_comb begin
        silent_store_hit = 1'b0;
        if (ENABLE_SILENT_STORE) begin
            silent_store_hit = 1'b0;
        end
    end

    always_ff @(posedge clk) begin
        if (mem_write) begin
            mem[word_addr] <= write_data;
        end
    end

endmodule
