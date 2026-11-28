# RV32I Single-Cycle Processor — Engineering Log

This log records architectural decisions, tool/RTL/testbench issues and fixes, and verified simulation/synthesis metrics across all project phases.

---

## Phase 1: Baseline Single-Cycle RV32I RTL (`ENABLE_*` = `0, 0, 0`)

- **Phase & Date:** Phase 1 — Baseline Single-Cycle RV32I RTL (`2026-11-28 17:43 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **Self-contained CP/DP module split:** Implemented all 9 modules under `rtl/` (`pc_reg.sv`, `imem.sv`, `regfile.sv`, `imm_gen.sv`, `alu.sv`, `branch_comp.sv`, `dmem.sv`, `control_unit.sv`, `rv32i_top.sv`) following the Harris & Harris Ch. 7 Control Path / Data Path structure. Kept `localparam` control/ALU/immediate encodings local inside each module rather than introducing a separate package file so individual submodules can be unit-tested and synthesized standalone without changing `scripts/sim.f`.
  - **Dedicated branch comparator and PC-target adder:** Separated `branch_comp` (`br_eq`, `br_lt`, `br_ltu`) and a dedicated `pc_target = pc + imm_ext` adder from the main `alu`. Branch and `JAL` target computations therefore never contend with the main ALU and will not inflate `cnt_narrow_ops` when `ENABLE_NARROW_ALU = 1` in Phase 4. The main ALU handles R-type/I-type ALU operations, `LW`/`SW` effective addresses, `AUIPC` (`alu_src_a = 1'b1` selecting `pc`), and `JALR` address calculation (`{alu_result[31:1], 1'b0}`).
  - **4-way writeback and 4-way next-PC muxes:**
    - `result_src[1:0]` selects `2'b00` (`alu_result`), `2'b01` (`dmem_read_data`), `2'b10` (`pc_plus_4` for `JAL`/`JALR`), or `2'b11` (`imm_ext` directly for `LUI`, avoiding false ALU narrow-op detections on `LUI`).
    - `pc_src[1:0]` selects `2'b00` (`pc + 32'd4`), `2'b01` (`pc + imm_ext`), `2'b10` (`{alu_result[31:1], 1'b0}`), or `2'b11` (`pc + 32'd8`, pre-wired for Phase 5 Macro-Op Fusion).
  - **Decode safety and reset/halt gating:**
    - `control_unit` checks `(opcode == OP_RTYPE) && funct7[5]` for `SUB` (preventing negative-immediate `ADDI` instructions with `instr[30] == 1` from decoding as `SUB`), validates `funct3 == 3'b010` for `LW`/`SW` and `funct3 == 3'b000` for `JALR`, and assigns safe NOP defaults at the top of every `always_comb` block to prevent inferred latches.
    - `rv32i_top` gates `regfile_we` and `dmem_we` with `rst_n && !halt_flag` and gates `pc_reg.en` and performance counters with `!halt_flag`. This blocks spurious writes from `imem[0]` during synchronous active-low reset cycles and freezes architectural state and counters once `SW` writes `32'h0000_0001` to `32'h0000_00FC`.
  - **Synthesis-safe memory initialization & `x0` hardwiring:**
    - `imem` and `dmem` (256×32-bit arrays word-addressed via `[9:2]`) initialize all entries in `initial` blocks (`32'h0000_0013` NOP in `imem`, `32'h0000_0000` in `dmem`) to eliminate `X` propagation on unused IMEM words or unwritten DMEM reads while preserving LUTRAM/BRAM synthesis compatibility. `imem` guards `$value$plusargs("HEX=%s", hex_file)` inside `` `ifndef SYNTHESIS `` and falls back to `IMEM_INIT_FILE`.
    - `regfile` initializes `regs[0:31]` to zero, suppresses writes when `rd_addr == 5'd0`, and muxes `5'd0` reads directly to `32'h0000_0000`.
  - **0-default optimization parameter pass-throughs:** Wired `ENABLE_SILENT_STORE`, `ENABLE_NARROW_ALU`, and `ENABLE_FUSION` (`1'b0` defaults) down from `rv32i_top` to `dmem`, `alu`, `imem`, and `control_unit` with `silent_store_hit`, `narrow_op_hit`, and `fused_op` tied to `1'b0`.
- **Bugs Encountered & Fixes:**
  - Workspace structure note: project root is `D:\rv32i\rv32i_project` (inside workspace `d:\rv32i`).
  - Zero `xvlog` and `xelab` errors or warnings after implementing all 9 modules (`VRFC 10-2263` / `VRFC 10-311` across all 9 `.sv` files; `Built simulation snapshot phase1_elab_check`).
- **Verified Metrics:**
  - `xvlog --sv -f scripts/sim.f` (`D:\rv32i\rv32i_project\xvlog.log`): Exit code `0`, 9/9 RTL modules compiled, `0` warnings, `0` errors.
  - `xelab work.rv32i_top -s phase1_elab_check` (`D:\rv32i\rv32i_project\xelab.log`): Exit code `0`, `0` warnings, `0` errors.
  - Simulation & synthesis counters: Not applicable in Phase 1 (testbenches/benchmarks added in Phase 2; synthesis in Phase 6).

---

## Phase 2: Self-Checking Testbenches & 4 RV32I Benchmark Programs (`ENABLE_*` = `0, 0, 0`)

- **Phase & Date:** Phase 2 — Self-Checking Unit & Full-Core Testbenches + 4 Benchmark Programs (`2026-11-28 18:45 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **Parameterized full-core testbench (`tb/tb_rv32i.sv`) & unit testbench (`tb/tb_units.sv`):**
    - `tb_rv32i` exposes `ENABLE_SILENT_STORE`, `ENABLE_NARROW_ALU`, and `ENABLE_FUSION` at top-level for `xelab -generic_top` overrides, loads programs via `+HEX=<path>`, extracts the filename basename (`get_basename`) to select per-benchmark golden register and DMEM checks, enforces a `5,000`-cycle timeout (`MAX_CYCLES`), asserts disabled `cnt_*` counters remain `32'd0`, and avoids words matching `"FAIL"`/`"ERROR"` in passing messages so `run_sim.ps1`'s log gate stays clean.
    - `tb_units` validates `pc_reg`, `regfile`, `imm_gen`, `alu`, `branch_comp`, and `dmem` corner cases directly (`x0` write protection, negative I/S/B/J sign extension, `SRA` vs. `SRL`, `SLT` vs. `SLTU`, `alu.zero`, and DMEM read/write).
  - **Assembler & ISS-verified benchmark suite (`programs/*.s`, `programs/*.hex`):**
    - Generated all 4 `.s`/`.hex` pairs from an independent Python RV32I encoder and behavioral ISS to guarantee bit-exact machine encodings and prepare authentic workloads for Phases 3–5:
      - `smoke` (`78` words): Tests all 10 R-type ALU ops, 9 I-type ALU ops, `LW`/`SW` with positive and negative offsets, taken and not-taken paths for all 6 branches plus a backward branch loop, `JAL`/`JALR` (including odd-LSB target bit-0 masking and link writeback), `LUI`/`AUIPC`, and `x0` immutability across `ADDI`/`LUI`/`ADD`.
      - `fib` (`14` words): Computes `F[0..14] = [0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377]` into `dmem[0x00..0x38]` using small signed 16-bit operands for Phase 4 Narrow-Width Gating.
      - `sort` (`40` words): Initializes `[9, 3, 5, 3, 8, 1, 5, 0, 7, 2]` in `dmem[0x00..0x24]` and runs compare-and-exchange Bubble Sort writing `min`/`max` back each inner comparison into `[0, 1, 2, 3, 3, 5, 5, 7, 8, 9]`, generating redundant DMEM stores for Phase 3 Silent Store Suppression.
      - `fusion` (`39` words): Uses `LUI + ADDI` pairs (`rd0 == rd1 == rs1_1 != x0`, including negative `imm12` upper-bit compensation and `0x8000_0100`) for constant/address generation and `ADD + LW` pairs (`rd0 == rd1 == rs1_1 != x0`, `imm12 == 0`) in an indexed accumulation loop yielding `0x9243_9640` at `dmem[0x20]` (`x8`) for Phase 5 Macro-Op Fusion.
- **Bugs Encountered & Fixes:**
  - **12-bit immediate overflow during `smoke.s` generation:** Initial `ADDI x31, x0, 0x0BAD` failure marker (`2989 > 2047`) was caught by the assembler range check and replaced with `-1` (`0xFFFF_FFFF`); adjusted `helper_fn` link register to `x4` so `x3` remains `0` and `JALR` link `PC+4` (`0x0000_0120`) is preserved in `dmem[0x0C]`.
  - **Windows `xelab.bat`/`xsim.bat` `=` argument-splitting bug in `scripts/run_sim.ps1`:** Invoking `run_sim.ps1 -Top tb_rv32i` failed during elaboration with `ERROR: [XSIM 43-3225] Cannot find design unit work.0 in library work located at xsim.dir/work.` because PowerShell passed unquoted `ENABLE_SILENT_STORE=0` into `xelab.bat` (`loader.bat` -> `rdiArgs.bat`), where `cmd.exe` treats `=` as a token delimiter and splits `ENABLE_SILENT_STORE=0` into `ENABLE_SILENT_STORE` and `0`. Fixed [scripts/run_sim.ps1](../scripts/run_sim.ps1) by quoting `-generic_top` values (`"`"ENABLE_...=$Val`"`"`) and `-testplusarg` (`"`"HEX=$FullHex`"`"`).
  - Zero `xvlog`, `xelab`, and `xsim` warnings across all runs; zero RTL fixes were required.
- **Verified Metrics (`SS=0, NW=0, FUS=0`):**
  - `tb_units` (`sim_work/xsim_14116.backup.log`): `PASS [tb_units]: All unit tests verified` (`>>> SIMULATION PASSED <<<`, `67 ns`).
  - `smoke.hex` (`sim_work/xsim_3560.backup.log`): `cnt_cycles = 73`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`, `746 ns`).
  - `fib.hex` (`sim_work/xsim_18684.backup.log`): `cnt_cycles = 112`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`, `1136 ns`).
  - `sort.hex` (`sim_work/xsim_14444.backup.log`): `cnt_cycles = 523`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`, `5246 ns`).
  - `fusion.hex` (`sim_work/xsim.log`): `cnt_cycles = 74`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`, `756 ns`).
  - Synthesis numbers: Not yet run (Phase 6).
