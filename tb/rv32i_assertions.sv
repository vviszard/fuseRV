`timescale 1ns/1ps

module rv32i_assertions #(
    parameter bit ENABLE_SILENT_STORE = 1'b0,
    parameter bit ENABLE_NARROW_ALU   = 1'b0,
    parameter bit ENABLE_FUSION       = 1'b0,
    parameter int IMEM_WORDS          = 1024
) (
    input logic        clk,
    input logic        rst_n,
    input logic [31:0] pc,
    input logic        halt_flag,
    input logic [31:0] cnt_cycles,
    input logic [31:0] cnt_silent_stores,
    input logic [31:0] cnt_narrow_ops,
    input logic [31:0] cnt_fused_ops,
    input logic        regfile_we,
    input logic        dmem_we,
    input logic [31:0] x0_reg,
    input logic        dmem_mem_write,
    input logic [31:0] dmem_addr,
    input logic [31:0] dmem_write_data,
    input logic [31:0] dmem_read_data,
    input logic        dmem_eff_we,
    input logic        silent_store_hit,
    input logic        narrow_op_hit,
    input logic [31:0] alu_result,
    input logic        fused_op,
    input logic [31:0] instr0,
    input logic [31:0] instr1
);

    localparam logic [31:0]            HALT_SENTINEL_ADDR = 32'h0000_00FC;
    localparam int                     IMEM_ADDR_W        = $clog2(IMEM_WORDS);
    localparam logic [IMEM_ADDR_W-1:0] IMEM_LAST_WORD     = IMEM_ADDR_W'(IMEM_WORDS - 1);

    logic        prev_valid;
    logic        prev_halt;
    logic [31:0] prev_pc;
    logic [31:0] prev_cnt_cycles;
    logic [31:0] prev_cnt_silent_stores;
    logic [31:0] prev_cnt_narrow_ops;
    logic [31:0] prev_cnt_fused_ops;
    logic        prev_fused_active;
    logic [31:0] expected_fused_pc;

    logic [4:0]  rd0;
    logic [4:0]  rd1;
    logic [4:0]  rs1_1;

    assign rd0   = instr0[11:7];
    assign rd1   = instr1[11:7];
    assign rs1_1 = instr1[19:15];

    always @(posedge clk) begin
        if (!rst_n) begin
            prev_valid             <= 1'b0;
            prev_halt              <= 1'b0;
            prev_pc                <= 32'h0000_0000;
            prev_cnt_cycles        <= 32'd0;
            prev_cnt_silent_stores <= 32'd0;
            prev_cnt_narrow_ops    <= 32'd0;
            prev_cnt_fused_ops     <= 32'd0;
            prev_fused_active      <= 1'b0;
            expected_fused_pc      <= 32'h0000_0000;
        end else begin
            // 1. x0 in regfile is always 32'd0
            assert (x0_reg === 32'h0000_0000)
                else $fatal(1, "FAIL [ASSERT]: x0 mutated to 0x%08x at pc=0x%08x", x0_reg, pc);

            // 2. Post-halt state & write-enable invariance
            if (halt_flag) begin
                assert ((regfile_we === 1'b0) && (dmem_we === 1'b0))
                    else $fatal(1, "FAIL [ASSERT]: Write enable asserted while halted (regfile_we=%b, dmem_we=%b) at pc=0x%08x",
                                regfile_we, dmem_we, pc);

                if (prev_valid && prev_halt) begin
                    assert ((pc === prev_pc) &&
                            (cnt_cycles === prev_cnt_cycles) &&
                            (cnt_silent_stores === prev_cnt_silent_stores) &&
                            (cnt_narrow_ops === prev_cnt_narrow_ops) &&
                            (cnt_fused_ops === prev_cnt_fused_ops))
                        else $fatal(1, "FAIL [ASSERT]: Post-halt state mutated (pc:0x%08x->0x%08x cyc:%0d->%0d ss:%0d->%0d nw:%0d->%0d fus:%0d->%0d)",
                                    prev_pc, pc, prev_cnt_cycles, cnt_cycles,
                                    prev_cnt_silent_stores, cnt_silent_stores,
                                    prev_cnt_narrow_ops, cnt_narrow_ops,
                                    prev_cnt_fused_ops, cnt_fused_ops);
                end
            end

            // 3. Sentinel exclusion: never suppress write to halt sentinel 0x0000_00FC
            if (dmem_mem_write && (dmem_addr == HALT_SENTINEL_ADDR)) begin
                assert (silent_store_hit === 1'b0)
                    else $fatal(1, "FAIL [ASSERT]: Halt sentinel write at 0x000000FC marked silent_store_hit at pc=0x%08x", pc);
            end

            // 4. Silent-store integrity
            if (ENABLE_SILENT_STORE && silent_store_hit) begin
                assert ((dmem_eff_we === 1'b0) && (dmem_read_data === dmem_write_data))
                    else $fatal(1, "FAIL [ASSERT]: Silent-store integrity failed (eff_we=%b, rdata=0x%08x, wdata=0x%08x) at pc=0x%08x",
                                dmem_eff_we, dmem_read_data, dmem_write_data, pc);
            end

            // 5. Narrow-ALU overflow integrity
            if (ENABLE_NARROW_ALU && narrow_op_hit) begin
                assert (alu_result[31:16] === {16{alu_result[15]}})
                    else $fatal(1, "FAIL [ASSERT]: narrow_op_hit asserted on non-narrow result 0x%08x at pc=0x%08x",
                                alu_result, pc);
            end

            // 6. Macro-op fusion legality & PC+8 progression
            if (ENABLE_FUSION && fused_op) begin
                assert ((pc[IMEM_ADDR_W+1:2] != IMEM_LAST_WORD) && (rd0 != 5'd0) && (rd0 == rd1) && (rs1_1 == rd0))
                    else $fatal(1, "FAIL [ASSERT]: Illegal fused_op at pc=0x%08x (rd0=%0d, rd1=%0d, rs1_1=%0d)",
                                pc, rd0, rd1, rs1_1);
            end

            if (prev_valid && prev_fused_active && !prev_halt) begin
                assert (pc === expected_fused_pc)
                    else $fatal(1, "FAIL [ASSERT]: Fused next-cycle PC mismatch (got 0x%08x, expected 0x%08x)",
                                pc, expected_fused_pc);
            end

            prev_valid             <= 1'b1;
            prev_halt              <= halt_flag;
            prev_pc                <= pc;
            prev_cnt_cycles        <= cnt_cycles;
            prev_cnt_silent_stores <= cnt_silent_stores;
            prev_cnt_narrow_ops    <= cnt_narrow_ops;
            prev_cnt_fused_ops     <= cnt_fused_ops;
            prev_fused_active      <= (ENABLE_FUSION && fused_op && !halt_flag);
            expected_fused_pc      <= pc + 32'd8;
        end
    end

endmodule
