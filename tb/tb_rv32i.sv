`timescale 1ns/1ps

`ifdef SAIF_ENABLE_SS
    `define DEF_SS 1'b1
`else
    `define DEF_SS 1'b0
`endif
`ifdef SAIF_ENABLE_NW
    `define DEF_NW 1'b1
`else
    `define DEF_NW 1'b0
`endif
`ifdef SAIF_ENABLE_FUS
    `define DEF_FUS 1'b1
`else
    `define DEF_FUS 1'b0
`endif

module tb_rv32i #(
    parameter bit ENABLE_SILENT_STORE = `DEF_SS,
    parameter bit ENABLE_NARROW_ALU   = `DEF_NW,
    parameter bit ENABLE_FUSION       = `DEF_FUS,
    parameter int IMEM_WORDS          = 1024,
    parameter int DMEM_WORDS          = 1024
);

    localparam int CLK_PERIOD = 10;
    localparam int MAX_CYCLES = 5000;

    logic        clk;
    logic        rst_n;
    logic [31:0] dbg_pc;
    logic [31:0] dbg_instr;
    logic        halt_flag;
    logic [31:0] cnt_cycles;
    logic [31:0] cnt_silent_stores;
    logic [31:0] cnt_narrow_ops;
    logic [31:0] cnt_fused_ops;

    int          mismatches;
    int          wait_cycles;
    string       hex_path;
    string       prog_name;

    rv32i_top #(
        .ENABLE_SILENT_STORE (ENABLE_SILENT_STORE),
        .ENABLE_NARROW_ALU   (ENABLE_NARROW_ALU),
        .ENABLE_FUSION       (ENABLE_FUSION),
        .IMEM_WORDS          (IMEM_WORDS),
        .DMEM_WORDS          (DMEM_WORDS)
    ) dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .dbg_pc            (dbg_pc),
        .dbg_instr         (dbg_instr),
        .halt_flag         (halt_flag),
        .cnt_cycles        (cnt_cycles),
        .cnt_silent_stores (cnt_silent_stores),
        .cnt_narrow_ops    (cnt_narrow_ops),
        .cnt_fused_ops     (cnt_fused_ops)
    );

    rv32i_assertions #(
        .ENABLE_SILENT_STORE (ENABLE_SILENT_STORE),
        .ENABLE_NARROW_ALU   (ENABLE_NARROW_ALU),
        .ENABLE_FUSION       (ENABLE_FUSION),
        .IMEM_WORDS          (IMEM_WORDS)
    ) u_assertions (
        .clk               (clk),
        .rst_n             (rst_n),
        .pc                (dut.pc),
        .halt_flag         (halt_flag),
        .cnt_cycles        (cnt_cycles),
        .cnt_silent_stores (cnt_silent_stores),
        .cnt_narrow_ops    (cnt_narrow_ops),
        .cnt_fused_ops     (cnt_fused_ops),
        .regfile_we        (dut.regfile_we),
        .dmem_we           (dut.dmem_we),
        .x0_reg            (dut.u_regfile.regs[0]),
        .dmem_mem_write    (dut.u_dmem.mem_write),
        .dmem_addr         (dut.alu_result),
        .dmem_write_data   (dut.rs2_data),
        .dmem_read_data    (dut.dmem_read_data),
        .dmem_eff_we       (dut.u_dmem.eff_we),
        .silent_store_hit  (dut.silent_store_hit),
        .narrow_op_hit     (dut.narrow_op_hit),
        .alu_result        (dut.alu_result),
        .fused_op          (dut.fused_op),
        .instr0            (dut.instr0),
        .instr1            (dut.instr1)
    );

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end

    function automatic string get_basename(input string full_path);
        int  idx;
        int  last_sep;
        byte ch;
        last_sep = -1;
        for (idx = 0; idx < full_path.len(); idx = idx + 1) begin
            ch = full_path.getc(idx);
            if ((ch == 8'h2F) || (ch == 8'h5C)) begin
                last_sep = idx;
            end
        end
        if ((last_sep >= 0) && ((last_sep + 1) < full_path.len())) begin
            return full_path.substr(last_sep + 1, full_path.len() - 1);
        end
        return full_path;
    endfunction

    task automatic check_reg(
        input int          reg_idx,
        input logic [31:0] expected,
        input string       label
    );
        logic [31:0] actual;
        actual = (reg_idx == 0) ? 32'h0000_0000 : dut.u_regfile.regs[reg_idx];
        if ((reg_idx == 0) && (dut.u_regfile.regs[0] !== 32'h0000_0000)) begin
            $display("FAIL [%s]: x0 storage mutated: got 0x%08x, expected 0x00000000",
                     label, dut.u_regfile.regs[0]);
            mismatches = mismatches + 1;
        end
        if (actual !== expected) begin
            $display("FAIL [%s]: x%0d mismatch: got 0x%08x, expected 0x%08x",
                     label, reg_idx, actual, expected);
            mismatches = mismatches + 1;
        end
    endtask

    task automatic check_dmem(
        input int          byte_addr,
        input logic [31:0] expected,
        input string       label
    );
        int          word_idx;
        logic [31:0] actual;
        word_idx = (byte_addr >> 2) & (DMEM_WORDS - 1);
        actual   = dut.u_dmem.mem[word_idx];
        if (actual !== expected) begin
            $display("FAIL [%s]: dmem[0x%08x] (word %0d) mismatch: got 0x%08x, expected 0x%08x",
                     label, byte_addr, word_idx, actual, expected);
            mismatches = mismatches + 1;
        end
    endtask

    task automatic verify_smoke();
        check_dmem(32'h0000_00FC, 32'h0000_0001, "smoke");
        check_reg( 0, 32'h0000_0000, "smoke");
        check_reg( 1, 32'h0000_000F, "smoke");
        check_reg( 2, 32'hFFFF_FFFC, "smoke");
        check_reg( 3, 32'h0000_0000, "smoke");
        check_reg( 4, 32'h0000_0001, "smoke");
        check_reg( 5, 32'h0000_0001, "smoke");
        check_reg( 6, 32'h0000_0000, "smoke");
        check_reg( 7, 32'h0000_0000, "smoke");
        check_reg( 8, 32'h0000_0001, "smoke");
        check_reg( 9, 32'hFFFF_FFF0, "smoke");
        check_reg(10, 32'h0000_003F, "smoke");
        check_reg(11, 32'h0000_0015, "smoke");
        check_reg(12, 32'h0000_00F0, "smoke");
        check_reg(13, 32'h0FFF_FFFF, "smoke");
        check_reg(14, 32'hFFFF_FFFE, "smoke");
        check_reg(15, 32'h0000_000B, "smoke");
        check_reg(16, 32'hFFFF_FFED, "smoke");
        check_reg(17, 32'h0000_0015, "smoke");
        check_reg(18, 32'h0000_00F5, "smoke");
        check_reg(19, 32'h0000_002A, "smoke");
        check_reg(20, 32'h0000_0003, "smoke");
        check_reg(21, 32'h0000_0078, "smoke");
        check_reg(22, 32'h1FFF_FFFF, "smoke");
        check_reg(23, 32'hFFFF_FFFF, "smoke");
        check_reg(24, 32'h0000_0001, "smoke");
        check_reg(25, 32'h0000_0000, "smoke");
        check_reg(26, 32'h0000_0001, "smoke");
        check_reg(27, 32'h1234_5000, "smoke");
        check_reg(28, 32'h0000_1078, "smoke");
        check_reg(29, 32'h1234_5000, "smoke");
        check_reg(30, 32'h0000_000B, "smoke");
        check_reg(31, 32'h0000_00FF, "smoke");

        check_dmem(32'h0000_0000, 32'h0000_0000, "smoke");
        check_dmem(32'h0000_0004, 32'h0000_00FF, "smoke");
        check_dmem(32'h0000_0008, 32'h0000_1078, "smoke");
        check_dmem(32'h0000_000C, 32'h0000_0120, "smoke");
        check_dmem(32'h0000_0010, 32'h1234_5000, "smoke");
        check_dmem(32'h0000_0018, 32'h0000_000B, "smoke");
    endtask

    task automatic verify_fib();
        localparam logic [31:0] FIB_GOLDEN [0:14] = '{
            32'd0,   32'd1,   32'd1,   32'd2,   32'd3,
            32'd5,   32'd8,   32'd13,  32'd21,  32'd34,
            32'd55,  32'd89,  32'd144, 32'd233, 32'd377
        };
        check_dmem(32'h0000_00FC, 32'h0000_0001, "fib");
        for (int i = 0; i < 15; i = i + 1) begin
            check_dmem(i * 4, FIB_GOLDEN[i], "fib");
        end
    endtask

    task automatic verify_sort();
        localparam logic [31:0] SORT_GOLDEN [0:9] = '{
            32'd0, 32'd1, 32'd2, 32'd3, 32'd3,
            32'd5, 32'd5, 32'd7, 32'd8, 32'd9
        };
        check_dmem(32'h0000_00FC, 32'h0000_0001, "sort");
        for (int i = 0; i < 10; i = i + 1) begin
            check_dmem(i * 4, SORT_GOLDEN[i], "sort");
        end
    endtask

    task automatic verify_fusion();
        localparam logic [31:0] FUSION_GOLDEN [0:7] = '{
            32'h0001_0200, 32'h0002_0300, 32'h0003_0F00, 32'h1234_5678,
            32'h0000_1ABC, 32'h8000_0100, 32'h0004_0010, 32'h0005_0FFC
        };
        check_dmem(32'h0000_00FC, 32'h0000_0001, "fusion");
        for (int i = 0; i < 8; i = i + 1) begin
            check_dmem(i * 4, FUSION_GOLDEN[i], "fusion");
        end
        check_dmem(32'h0000_0020, 32'h9243_9640, "fusion");
        check_reg( 1, 32'h0000_0000, "fusion");
        check_reg( 8, 32'h9243_9640, "fusion");
        check_reg(10, 32'h0000_00FC, "fusion");
    endtask

    task automatic verify_crc32();
        check_dmem(32'h0000_00FC, 32'h0000_0001, "crc32");
        check_dmem(32'h0000_0400, 32'h1234_5678, "crc32");
        check_dmem(32'h0000_043C, 32'h8765_4321, "crc32");
        check_dmem(32'h0000_0440, 32'h6DA8_204C, "crc32");
        check_reg(10, 32'h6DA8_204C, "crc32");
    endtask

    task automatic verify_fir_filter();
        localparam logic [31:0] FIR_GOLDEN [0:4] = '{
            32'hD034_F76A, 32'h8FDB_9836, 32'hFC47_31DE, 32'hC228_C226, 32'hA4C4_E74B
        };
        check_dmem(32'h0000_00FC, 32'h0000_0001, "fir_filter");
        for (int i = 0; i < 5; i = i + 1) begin
            check_dmem(32'h0000_0600 + (i * 4), FIR_GOLDEN[i], "fir_filter");
        end
    endtask

    task automatic verify_bsearch();
        localparam logic [31:0] BS_GOLDEN [0:7] = '{
            32'h0000_0000, 32'h0000_001F, 32'h0000_000D, 32'h0000_0015,
            32'hFFFF_FFFF, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 32'h0000_001D
        };
        check_dmem(32'h0000_00FC, 32'h0000_0001, "bsearch");
        for (int i = 0; i < 8; i = i + 1) begin
            check_dmem(32'h0000_0600 + (i * 4), BS_GOLDEN[i], "bsearch");
        end
    endtask

    task automatic verify_sparse_stream();
        check_dmem(32'h0000_00FC, 32'h0000_0001, "sparse_stream");
        check_dmem(32'h0000_0400, 32'h0000_03E8, "sparse_stream");
        check_dmem(32'h0000_0700, 32'h0000_9CA8, "sparse_stream");
        check_reg(14, 32'h0000_9CA8, "sparse_stream");
    endtask

    task automatic verify_c_ctrl_loop();
        localparam logic [31:0] CTRL_GOLDEN [0:5] = '{
            32'h0000_0578, 32'h0000_0088, 32'hFFFF_FFEA,
            32'h0000_0001, 32'h6497_2BB6, 32'h0000_00F1
        };
        check_dmem(32'h0000_00FC, 32'h0000_0001, "c_ctrl_loop");
        for (int i = 0; i < 6; i = i + 1) begin
            check_dmem(32'h0000_0300 + (i * 4), CTRL_GOLDEN[i], "c_ctrl_loop");
        end
    endtask

    initial begin
        mismatches  = 0;
        wait_cycles = 0;
        rst_n       = 1'b0;
        hex_path    = "";

        if (!$value$plusargs("HEX=%s", hex_path) || (hex_path == "")) begin
            $display("FAIL: Missing +HEX=<path> plusarg.");
            $finish;
        end
        prog_name = get_basename(hex_path);

        // Hold synchronous reset low for 2 full clock edges, release on negedge
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        while (!halt_flag && (wait_cycles < MAX_CYCLES)) begin
            @(posedge clk);
            #1;
            wait_cycles = wait_cycles + 1;
        end

        if (!halt_flag) begin
            $display("FAIL [%s]: Timeout after %0d cycles (dbg_pc=0x%08x, dbg_instr=0x%08x)",
                     prog_name, MAX_CYCLES, dbg_pc, dbg_instr);
            $finish;
        end

        // Advance several cycles after halt_flag asserts so post-halt assertions execute
        repeat (3) @(posedge clk);
        #1;

        case (prog_name)
            "smoke.hex":         verify_smoke();
            "fib.hex":           verify_fib();
            "sort.hex":          verify_sort();
            "fusion.hex":        verify_fusion();
            "crc32.hex":         verify_crc32();
            "fir_filter.hex":    verify_fir_filter();
            "bsearch.hex":       verify_bsearch();
            "sparse_stream.hex": verify_sparse_stream();
            "c_ctrl_loop.hex":   verify_c_ctrl_loop();
            default: begin
                $display("FAIL: Unknown benchmark program '%s'", prog_name);
                mismatches = mismatches + 1;
            end
        endcase

        // Verify disabled optimization counters stay zero
        if (!ENABLE_SILENT_STORE && (cnt_silent_stores !== 32'd0)) begin
            $display("FAIL [%s]: cnt_silent_stores=%0d expected 0 when ENABLE_SILENT_STORE=0",
                     prog_name, cnt_silent_stores);
            mismatches = mismatches + 1;
        end
        if (!ENABLE_NARROW_ALU && (cnt_narrow_ops !== 32'd0)) begin
            $display("FAIL [%s]: cnt_narrow_ops=%0d expected 0 when ENABLE_NARROW_ALU=0",
                     prog_name, cnt_narrow_ops);
            mismatches = mismatches + 1;
        end
        if (!ENABLE_FUSION && (cnt_fused_ops !== 32'd0)) begin
            $display("FAIL [%s]: cnt_fused_ops=%0d expected 0 when ENABLE_FUSION=0",
                     prog_name, cnt_fused_ops);
            mismatches = mismatches + 1;
        end

        if (mismatches == 0) begin
            $display("PASS [%s] (SS=%0b NW=%0b FUS=%0b) | cnt_cycles=%0d | cnt_silent_stores=%0d | cnt_narrow_ops=%0d | cnt_fused_ops=%0d",
                     prog_name, ENABLE_SILENT_STORE, ENABLE_NARROW_ALU, ENABLE_FUSION,
                     cnt_cycles, cnt_silent_stores, cnt_narrow_ops, cnt_fused_ops);
        end else begin
            $display("FAIL [%s] | mismatches=%0d | cnt_cycles=%0d | cnt_silent_stores=%0d | cnt_narrow_ops=%0d | cnt_fused_ops=%0d",
                     prog_name, mismatches, cnt_cycles, cnt_silent_stores, cnt_narrow_ops, cnt_fused_ops);
        end

        $finish;
    end

endmodule
