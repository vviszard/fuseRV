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

---

## Phase 3: Optimization 1 — Silent Store Suppression (`ENABLE_SILENT_STORE` = `1`)

- **Phase & Date:** Phase 3 — Optimization 1: Silent Store Suppression (`2026-11-28 20:27 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **Combinational pre-edge write suppression in `rtl/dmem.sv`:** Using `dmem`'s existing combinational read port (`read_data = mem[word_addr]`), gated the synchronous write enable `eff_we` and asserted `silent_store_hit` combinationally before `posedge clk` whenever `ENABLE_SILENT_STORE && mem_write && (read_data == write_data) && (addr != HALT_SENTINEL_ADDR)`. Because `read_data` depends only on `addr[9:2]` and registered memory contents while `eff_we` drives only the synchronous `always_ff` write enable, there is zero combinational loop and zero cycle-count overhead.
  - **Halt sentinel protection (`32'h0000_00FC`):** Explicitly excluded `addr == 32'h0000_00FC` from suppression so writing `32'd1` (or `32'd0`) to the halt sentinel address always drives `eff_we = mem_write` and `silent_store_hit = 1'b0`.
  - **Cycle-exact counter gating in `rtl/rv32i_top.sv`:** Verified existing wiring passes `dmem_we = mem_write && rst_n && !halt_flag` to `u_dmem.mem_write` and increments `cnt_silent_stores` only when `!halt_flag && ENABLE_SILENT_STORE && silent_store_hit`.
  - **Unit coverage in `tb/tb_units.sv`:** Instantiated a dedicated `dmem #(.ENABLE_SILENT_STORE(1'b1)) u_dmem_ss` alongside the `1'b0` instance to verify non-suppressed different writes (`eff_we == 1`, `silent_store_hit == 0`), suppressed identical writes (`eff_we == 0`, `silent_store_hit == 1`, preserved stored word), `mem_write == 0` guard, and repeated writes to `0x0000_00FC` never suppressing.
- **Bugs Encountered & Fixes:**
  - None — first-pass compilation, elaboration, and both `(0,0,0)` baseline and `(1,0,0)` optimized regressions exited with code `0` and zero `xvlog`/`xelab`/`xsim` warnings.
- **Verified Metrics:**
  - **Baseline Regression (`SS=0, NW=0, FUS=0`):**
    - `tb_units`: `PASS [tb_units]: All unit tests verified` (`>>> SIMULATION PASSED <<<`, `136 ns`)
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fusion.hex`: `cnt_cycles = 74`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
  - **Silent Store Regression (`SS=1, NW=0, FUS=0`):**
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`) — `SW x0, 0(x0)` writing `0` to zero-initialized `dmem[0x00]` suppressed.
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`) — `F[0] = 0` store to zero-initialized `dmem[0x00]` suppressed.
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 35`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`) — 35 redundant compare-and-exchange DMEM writes suppressed with bit-exact final sorted array and identical `523` cycle count.
    - `fusion.hex`: `cnt_cycles = 74`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`).
  - Synthesis numbers: Not yet run (Phase 6).

---

## Phase 4: Optimization 2 — Dynamic Narrow-Width Operand Gating (`ENABLE_NARROW_ALU` = `1`)

- **Phase & Date:** Phase 4 — Optimization 2: Dynamic Narrow-Width Operand Gating (`2026-11-28 21:03 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **16-bit signed narrow detection & upper-slice isolation in `rtl/alu.sv`:** Implemented `a_is_narrow = (a[31:16] == {16{a[15]}})` and `b_is_narrow = (b[31:16] == {16{b[15]}})`. When `ENABLE_NARROW_ALU && op_is_narrow_eligible && a_is_narrow && b_is_narrow` (`ADD`, `SUB`, `AND`, `OR`, `XOR`), `a_eff` and `b_eff` gate bits `[31:16]` of the wide datapath inputs to `16'h0000` so consecutive narrow operations suppress upper-half switching activity even when signs alternate between `16'h0000` and `16'hFFFF`.
  - **Single-cycle 17-bit signed `ADD`/`SUB` with exact overflow fallback:** Because two 16-bit signed operands in `[-32768, +32767]` produce a sum/difference strictly inside `[-65536, +65535]`, computing `res17 = {a[15], a[15:0]} +/- {b[15], b[15:0]}` captures the full 32-bit exact value without wraparound. Checking `ovf16 = (res17[16] != res17[15])` selects `{{16{res17[15]}}, res17[15:0]}` with `narrow_op_hit = 1'b1` when within 16-bit signed range, or falls back in the same cycle to `{{15{res17[16]}}, res17}` with `narrow_op_hit = 1'b0` on overflow.
  - **16-bit logical fast-path (`AND`, `OR`, `XOR`):** Shared one combinational lower-16-bit block producing `lo16` and sign-extending `{{16{lo16[15]}}, lo16}` with `narrow_op_hit = 1'b1`.
  - **Cycle-accurate counter wiring in `rtl/rv32i_top.sv` & unit verification in `tb/tb_units.sv`:** Verified `cnt_narrow_ops` increments only on `!halt_flag && ENABLE_NARROW_ALU && narrow_op_hit`. Added `u_alu_nw` (`ENABLE_NARROW_ALU = 1'b1`) in `tb_units.sv` testing narrow +/- `ADD`, `SUB`, `AND`, `OR`, `XOR`, 16-bit signed overflow corners (`32767 + 1 = 32768`, `-32768 - 1 = -32769`, `-32768 + -32768 = -65536`, `32767 - (-32768) = 65535`), wide 32-bit operands (`0x1234_5678`, `0x0000_8000`, `0xFFFF_7FFF`), and non-eligible `SLL`.
- **Bugs Encountered & Fixes:**
  - **Testbench edit duplication caught pre-sim:** A context-matching replacement on `dm_ss1_we = 1'b0;` inside `tb/tb_units.sv` initially matched twice; inspected the diff immediately and removed the duplicate block prior to running simulations.
  - Zero `xvlog`, `xelab`, and `xsim` warnings or failures across all 9 regression runs.
- **Verified Metrics:**
  - **Unit Tests:** `tb_units`: `PASS [tb_units]: All unit tests verified` (`>>> SIMULATION PASSED <<<`, `156 ns`).
  - **Baseline Regression (`SS=0, NW=0, FUS=0`):**
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fusion.hex`: `cnt_cycles = 74`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
  - **Power-Optimized Regression (`SS=1, NW=1, FUS=0`):**
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 60`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 112`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`) — `112/112` cycles (`100%`) qualified for 16-bit narrow ALU gating while preserving all 15 Fibonacci results.
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 35`, `cnt_narrow_ops = 523`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`) — all `523` cycles had narrow ALU inputs plus `35` silent stores suppressed.
    - `fusion.hex`: `cnt_cycles = 74`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 59`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`) — wide 32-bit operands (`0x1234_5678`, `0x8000_0100`, etc.) bypassed narrow gating (`59/74` cycles narrow).
  - Synthesis numbers: Not yet run (Phase 6).

---

## Phase 5: Optimization 3 — Macro-Op Fusion (`ENABLE_FUSION` = `1`)

- **Phase & Date:** Phase 5 — Optimization 3: Macro-Op Fusion (`2026-11-28 21:26 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **Dual-word combinational fetch in `rtl/imem.sv`:** When `ENABLE_FUSION == 1`, `imem` outputs `instr1 = (word_addr == 8'hFF) ? NOP_INSTR : mem[word_addr + 8'd1]`, clamping the final word boundary to `32'h0000_0013` (`NOP`) so `instr1` never wraps around to `mem[0]`; when `ENABLE_FUSION == 0`, `instr1` stays clamped to `NOP_INSTR`.
  - **Strict pair decoding in `rtl/control_unit.sv`:**
    - `can_fuse` requires `ENABLE_FUSION && !is_last_word && (rd0 != 5'd0) && (rd0 == rd1) && (rs1_1 == rd0)`.
    - **Pair 1 (`LUI + ADDI`):** Matches `(opcode == OP_LUI) && (op1 == OP_ITYPE) && (f3_1 == 3'b000)`. Widened `alu_src_a` and `alu_src_b` to 2-bit selects so `LUI + ADDI` reuses the existing main ALU (`alu_src_a = 2'b10` -> `imm_ext` `{imm20, 12'b0}`, `alu_src_b = 2'b10` -> `imm1_ext_i` `{{20{instr1[31]}}, instr1[31:20]}`, `alu_ctrl = ALU_ADD`, `result_src = WB_ALU`) instead of instantiating a second 32-bit adder.
    - **Pair 2 (`ADD + LW`):** Matches full R-type `ADD` (`opcode == OP_RTYPE && funct3 == 3'b000 && funct7 == 7'b0000000`) followed by `LW` with zero offset (`op1 == OP_LOAD && f3_1 == 3'b010 && imm12_1 == 12'd0`). Routes `rs1_0 + rs2_0` through the ALU to `dmem.addr` and selects `result_src = WB_MEM` (`2'b01`) to write the loaded word directly to `rd0` in the same cycle, keeping the single-cycle critical-path depth equal to a standard `LW`.
    - Whenever `fused_op = fuse_lui_addi || fuse_add_lw` asserts, `pc_src` selects `PC_PLUS8` (`2'b11`) and `rv32i_top` increments `cnt_fused_ops` on `!halt_flag`.
  - **Edge-case unit tests in `tb/tb_units.sv`:** Added `u_imem_base`/`u_imem_fus` and `u_cu_base`/`u_cu_fus` testing `ENABLE_FUSION=0` non-fusion, `pc[9:2] == 8'hFF` boundary clamping, both valid fusible pairs, and non-fusible lookalikes (`rd0 == x0`, `rd0 != rd1`, `rs1_1 != rd0`, `LW` with non-zero `imm12`, `SUB + LW`, and `is_last_word == 1`).
- **Bugs Encountered & Fixes:**
  - **Windows file-lock collision during 17-run back-to-back regression in `scripts/run_sim.ps1`:** On rapid consecutive runs, `xsim.exe`/`xelab.exe` hit transient Windows locks overwriting the shared `sim_snap` snapshot (`xsim.dir/sim_snap/xsim.xdbg`) and root `sim_snap.wdb` (`ERROR: [Simtcl 6-50]`). Fixed [scripts/run_sim.ps1](../scripts/run_sim.ps1) by isolating both the snapshot name (`snap_${Top}_${HexTag}_SS${SilentStore}_NW${NarrowAlu}_FUS${Fusion}`) and `--wdb` path inside `sim_work/`.
  - Zero `xvlog`, `xelab`, and `xsim` warnings or mismatches across all 17 runs.
- **Verified Metrics (Full 4-Configuration Ablation Matrix):**
  - **Unit Tests (`tb_units`):** `PASS [tb_units]: All unit tests verified` (`>>> SIMULATION PASSED <<<`, `170 ns`).
  - **Baseline `(0,0,0)`:**
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fusion.hex`: `cnt_cycles = 74`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
  - **Power-Optimized `(1,1,0)`:**
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 60`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 112`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 35`, `cnt_narrow_ops = 523`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fusion.hex`: `cnt_cycles = 74`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 59`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
  - **Fusion-Only `(0,0,1)`:**
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fusion.hex`: `cnt_cycles = 56`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 0`, `cnt_fused_ops = 18` (`>>> SIMULATION PASSED <<<`) — **Effective IPC = `74 / 56 = 1.3214`** (`24.3%` cycle reduction).
  - **All-3-Combined `(1,1,1)`:**
    - `smoke.hex`: `cnt_cycles = 73`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 60`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fib.hex`: `cnt_cycles = 112`, `cnt_silent_stores = 1`, `cnt_narrow_ops = 112`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `sort.hex`: `cnt_cycles = 523`, `cnt_silent_stores = 35`, `cnt_narrow_ops = 523`, `cnt_fused_ops = 0` (`>>> SIMULATION PASSED <<<`)
    - `fusion.hex`: `cnt_cycles = 56`, `cnt_silent_stores = 0`, `cnt_narrow_ops = 41`, `cnt_fused_ops = 18` (`>>> SIMULATION PASSED <<<`) — **Effective IPC = `74 / 56 = 1.3214`** with all 3 pillars active simultaneously.
  - Synthesis numbers: Not yet run (Phase 6).

---

## Phase 6: Vivado Batch Synthesis & 4-Configuration Ablation Study (`xc7a35tcsg324-1`)

- **Phase & Date:** Phase 6 — Vivado Batch Synthesis & 4-Configuration Ablation Report (`2026-11-28 22:18 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **Single-session Vivado batch Tcl (`synth/run_ablation_synth.tcl`) wrapped by `scripts/run_synth.ps1`:** Ran all 4 configurations sequentially inside one Vivado batch process with `set_param general.maxThreads 2` and `close_design` between runs to bound CPU/memory while amortizing Vivado startup overhead.
  - **Workload-matched `IMEM_INIT_FILE = programs/fusion.hex` during synthesis:** Passed `IMEM_INIT_FILE` pointing to `programs/fusion.hex` on all 4 `synth_design` runs so Vivado retains the complete datapath and all 3 optimization pillars (`LUI+ADDI` and `ADD+LW` fusion, `SW` silent-store suppression, and narrow/wide `ADD`/`ADDI` gating) rather than constant-folding an empty NOP ROM.
  - **20.000 ns (50 MHz) timing constraint & report set:** Applied `create_clock -period 20.000 -name clk [get_ports clk]` after each `synth_design` and exported `report_utilization`, `report_timing_summary`, and `report_power` across all 4 configurations (`12` `.rpt` files under `synth/reports/`).
  - **Resource & critical-path trade-off:** `fusion_only` achieves `+32.1%` IPC (`1.321` on `fusion.hex`) for `+105` LUTs and only `0.893 ns` WNS impact (`78.98 → 73.77 MHz`), whereas `power_opt` incurs a `2.884 ns` WNS delta (`64.33 MHz`) because the `dmem` combinational read (`RAMS64E + F7/F8`) feeds the `read_data == write_data` comparator driving `RAMS64E/WE`. All 4 configurations pass 50 MHz timing with zero setup/hold violations and `0` critical warnings.
- **Bugs Encountered & Fixes:**
  - None in synthesis; `synth_design` inferred `RAM256X1S` (32) for `dmem` and `RAM32M` (10) + `RAM32X1D` (4) for `regfile` with `0` errors and `0` critical warnings across all 4 runs.
- **Verified Metrics (Artix-7 `xc7a35tcsg324-1`, 50 MHz constraint):**
  - `baseline` `(0,0,0)`: `986` LUTs (`810` logic + `176` dist-RAM), `65` FFs, `WNS = 7.338 ns`, $f_{\max} = 78.98\text{ MHz}$, Total Power = `0.083 W` (`0.013 W` dynamic), `IPC = 1.000` (`74` cycles on `fusion.hex`).
  - `power_opt` `(1,1,0)`: `1119` LUTs (`943` logic + `176` dist-RAM), `129` FFs, `WNS = 4.454 ns`, $f_{\max} = 64.33\text{ MHz}$, Total Power = `0.083 W` (`0.012 W` dynamic), `IPC = 1.000` (`74` cycles, `59` narrow ops on `fusion.hex`; `35` silent stores on `sort.hex`; `112` narrow ops on `fib.hex`).
  - `fusion_only` `(0,0,1)`: `1091` LUTs (`915` logic + `176` dist-RAM), `97` FFs, `WNS = 6.445 ns`, $f_{\max} = 73.77\text{ MHz}$, Total Power = `0.087 W` (`0.017 W` dynamic), `IPC = 1.321` (`56` cycles, `18` fused ops on `fusion.hex`).
  - `all_combined` `(1,1,1)`: `1212` LUTs (`1036` logic + `176` dist-RAM), `161` FFs, `WNS = 3.767 ns`, $f_{\max} = 61.60\text{ MHz}$, Total Power = `0.088 W` (`0.018 W` dynamic), `IPC = 1.321` (`56` cycles, `18` fused ops, `41` narrow ops on `fusion.hex`).


---

## Phase 7: IEEE Review Paper & Publication-Ready Charts

- **Chart Generation (`paper/generate_charts.py`)**: Executed via `py -3.12` (`matplotlib 3.9.2`, exit code `0`), generating two 300-DPI PNG figures in `paper/figures/`:
  - `ablation_tradeoff.png` (`2010x1269`, `191,619` bytes): Dual-axis comparison of Artix-7 Slice LUTs (`986`, `1119`, `1091`, `1212`) vs. Estimated $f_{\max}$ (`78.98`, `64.33`, `73.77`, `61.60` MHz) with `50 MHz Target (20 ns)` in the top legend to avoid bar-text overlap.
  - `benchmark_gains.png` (`3150x1230`, `250,708` bytes): Two-panel figure showing (a) `fusion.hex` cycle reduction (`74 -> 56`, `-24.3%`, Effective $\text{IPC} = 1.321$) and (b) `all_combined (1,1,1)` optimization trigger counts (`35` silent stores on `sort.hex`, `112/112` and `523/523` narrow ALU ops on `fib.hex`/`sort.hex`, `18` fused macro-ops on `fusion.hex`).
- **IEEE Paper (`paper/rv32i_3pillar_paper.tex`)**: Replaced draft with user-formatted `240`-line `\documentclass[conference]{IEEEtran}` **FuseRV** manuscript (`Vishwas Paliwal`, `Mohammad Talha Khan`, `Prof. Deepti Malviya (Guide)`, Dept. of Electronics & Comm. Engg., Sagar Institute of Science and Technology, Bhopal, India), adding `microtype`, `\emergencystretch=2em`, `\raggedbottom`, `split` equation wrapping, and tightened Table I/II column formatting across Sections I–V (Literature Review, The FuseRV Microarchitecture, 17-run `xsim` table, Artix-7 ablation table, `1.23x` wall-clock speedup on `fusion_only`, vector-less vs. SAIF/VCD power discussion, and 5-stage pipeline Stage-II roadmap). Static LaTeX checks passed (balanced braces/environments, 5/5 matched `\cite`/`\bibitem` keys, 4/4 matched `\ref`/`\label` keys, verified PNG paths); PDF compilation not run locally (no TeX distribution installed on host).


---

## Upgrade Step 1: Verification Hardening (Assertions + Constrained-Random Differential Testing)

- **Phase & Date:** Upgrade Step 1 — Clocked Assertions & Differential Verification (`2026-12-06 11:23 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **Immediate clocked assertions in `tb/rv32i_assertions.sv`:** Implemented all 6 invariant checks using procedural `assert (...) else $fatal(...)` inside `always @(posedge clk)` (gated by `rst_n`) with 1-cycle history (`prev_valid`, `prev_halt`, `prev_pc`, previous counters, and `prev_fused_active`/`expected_fused_pc`) so Vivado `xvlog --sv`/`xelab`/`xsim` evaluates every check continuously with zero unsupported concurrent-SVA syntax warnings. Added 3 post-halt clock cycles in `tb/tb_rv32i.sv` and `tb/tb_diff_rand.sv` so post-halt freeze invariants actively execute.
  - **Constrained-random differential testbench (`tb/tb_diff_rand.sv`):** Instantiated `dut_base (0,0,0)` and `dut_opt (1,1,1)` side-by-side with `rv32i_assertions` attached to `dut_opt`. Built a deterministic Xorshift32 two-pass RV32I generator loading 6 seeds directly into both cores' `imem` arrays (`x1..x6` reserved as safe aligned DMEM base/offset pointers targeting `0x00..0x94`, explicit `32767` / `-32768` signed 16-bit overflow tests, fusible `LUI+ADDI`/`ADD+LW` pairs plus 7 non-fusible lookalike categories, back-to-back repeated `SW` stores, forward-only `BEQ`/`BNE`/`BLT`/`BGE` branch backpatching that never splits 2-word pairs, and an `ADDI x31, x0, 1; SW x31, 0xFC(x0)` halt epilogue). Both cores' `regfile` and `dmem` arrays are cleanly reset between seeds before releasing `rst_n`.
  - **Runner update (`scripts/run_sim.ps1`):** Changed `$TbFile` default to `""` resolved dynamically to `"tb/$Top.sv"` so `-Top tb_diff_rand` (and `-Top tb_units`) works without manually passing `-TbFile`, and automatically includes `tb/rv32i_assertions.sv` in `xvlog` while keeping `scripts/sim.f` strictly RTL-only for synthesis.
- **Bugs Encountered & Fixes:**
  - Zero `xvlog`, `xelab`, or `xsim` warnings, errors, fatals, or architectural mismatches occurred across all runs (`rtl/` remained completely unmodified).
- **Verified Metrics (`tb_diff_rand` 6-seed Differential + 9-run Assertion Regression):**
  - `tb_diff_rand` (6 seeds: `0x13572468`, `0xa5a55a5a`, `0xcafebabe`, `0xdeadbeef`, `0x2468ace0`, `0x9e3779b9`):
    - Total static instructions generated: `1,428` (`~238` words/seed)
    - Total dynamic baseline cycles (`dut_base`): `1,361` (`227, 227, 229, 229, 229, 220`)
    - Total dynamic optimized cycles (`dut_opt`): `1,128` (`185, 189, 197, 183, 187, 187`) — `-17.1%` cycles (`1.207` effective differential IPC)
    - Total silent stores (`cnt_silent_stores`): `137` (`15, 26, 38, 21, 22, 15`)
    - Total narrow ALU ops (`cnt_narrow_ops`): `697` (`95, 123, 139, 106, 123, 111`)
    - Total fused macro-ops (`cnt_fused_ops`): `233` (`42, 38, 32, 46, 42, 33`)
    - Differential & assertion status: **PASS** (`0` mismatches across `32` registers + `256` DMEM words on all `6/6` seeds; all `rv32i_assertions` passed cleanly).
  - Existing benchmark & unit regression with assertions enabled (`0` warnings/errors/fatals across every `xvlog.log`, `xelab.log`, `xsim.log`):
    - `tb_units`: PASS
    - `(0,0,0)`: `smoke.hex` (`73` cyc), `fib.hex` (`112` cyc), `sort.hex` (`523` cyc), `fusion.hex` (`74` cyc) — all PASS with `(0, 0, 0)` optimization counts.
    - `(1,1,1)`: `smoke.hex` (`73` cyc, `SS=1, NW=60, FUS=0`), `fib.hex` (`112` cyc, `SS=1, NW=112, FUS=0`), `sort.hex` (`523` cyc, `SS=35, NW=523, FUS=0`), `fusion.hex` (`56` cyc, `SS=0, NW=41, FUS=18`) — all PASS.


---

## Upgrade Step 2: 4 KB Parameterized Memory & Expanded Realistic Benchmark Suite

- **Phase & Date:** Upgrade Step 2 — 4 KB Memory Parameterization & 9-Benchmark Ablation (`2026-12-06 12:07 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **4 KB Parameterized IMEM/DMEM (`IMEM_WORDS = 1024`, `DMEM_WORDS = 1024`):** Added `IMEM_WORDS` and `DMEM_WORDS` to `rtl/rv32i_top.sv`, `rtl/imem.sv`, and `rtl/dmem.sv` using `$clog2(...)` address slices (`pc[ADDR_W+1:2]` / `addr[ADDR_W+1:2]`) and passing `is_last_word = (pc[IMEM_ADDR_W+1:2] == IMEM_LAST_WORD)` into `control_unit.sv`. Preserved the halt sentinel at `32'h0000_00FC` (`SW` of `1`) for full backwards compatibility while opening `0x0400`–`0x0FFC` for larger benchmark working sets and C stack space (`sp = 0x0000_0FC0`).
  - **Testbench Parameter Scaling:** Parameterized `tb/rv32i_assertions.sv` (`IMEM_WORDS = 1024`), updated `tb/tb_units.sv` to verify non-clamping across word `255` (`0x0000_03FC`) and proper NOP clamping on word `1023` (`0x0000_0FFC`), updated `tb/tb_rv32i.sv` `check_dmem` masking (`DMEM_WORDS - 1`), and scaled `tb/tb_diff_rand.sv` to clear/verify all `1024` IMEM/DMEM words.
  - **5 Realistic New Benchmarks (`programs/`):** Added `crc32.{s,hex}` (IEEE 802.3 `0xEDB88320` wide-word CRC-32), `fir_filter.{s,hex}` (6-tap 1D FIR convolution using `LUI+ADDI` constants and `ADD+LW` indexing), `bsearch.{s,hex}` (32-element binary search across hit/miss/boundary keys), `sparse_stream.{s,hex}` (10-pass 32-channel sensor stream achieving `280 / 426` = `65.7%` total silent-store locality), plus bare-metal GCC-15.3.0 compiled C control kernel `c_ctrl_loop.c` (`programs/crt0.S`, `programs/link.ld`, `programs/c_ctrl_loop.hex` via `D:\AMDDesignTools\2026.2\gnu\riscv\nt\bin\riscv64-unknown-elf-gcc.exe -march=rv32i -mabi=ilp32 -O2 -nostdlib`). Every generated `.hex` was disassembled with `riscv64-unknown-elf-objdump` to confirm 100% adherence to the 31-instruction RV32I subset.
- **Bugs Encountered & Fixes:**
  - Sequential Vivado runs in rapid succession occasionally triggered transient Windows file locks (`Common 17-183` / `VRFC 10-8818` / `Simtcl 6-50`) when overwriting shared `sim_work/`/`xsim.dir/` logs and `.wdb` files; fixed in batch verification by clearing stale snapshots and adding a 3s inter-run delay with file-lock retry. All `xvlog`, `xelab`, and `xsim` logs passed cleanly with `0` RTL/TB warnings or errors.
- **Verified Metrics (`tb_units`, `tb_diff_rand`, and Full `9 x 4` Ablation Regression, 0 Warnings):**
  - `tb_units`: PASS (`0x0000_03FC` dual-fetch verified + `0x0000_0FFC` last-word NOP clamp verified).
  - `tb_diff_rand`: PASS (`seeds=6`, `static_instrs=1428`, `base_cycles=1361`, `opt_cycles=1128`, `silent_stores=137`, `narrow_ops=697`, `fused_ops=233`, `0` mismatches across `32` registers + `1024` DMEM words).

| Benchmark | Baseline `(0,0,0)` Cycles | Power-Opt `(1,1,0)` Cycles / SS / NW (`NW%`) | Fusion-Only `(0,0,1)` Cycles / Fused / Eff. IPC | All-Combined `(1,1,1)` Cycles | All-Combined SS | All-Combined NW (`NW%`) | All-Combined Fused | Eff. Macro-Op Throughput (IPC) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `smoke.hex` | 73 | 73 / 1 / 60 (82.2%) | 73 / 0 / 1.000 | 73 | 1 | 60 (82.2%) | 0 | 1.000 |
| `fib.hex` | 112 | 112 / 1 / 112 (100.0%) | 112 / 0 / 1.000 | 112 | 1 | 112 (100.0%) | 0 | 1.000 |
| `sort.hex` | 523 | 523 / 35 / 523 (100.0%) | 523 / 0 / 1.000 | 523 | 35 | 523 (100.0%) | 0 | 1.000 |
| `fusion.hex` | 74 | 74 / 0 / 59 (79.7%) | 56 / 18 / 1.321 | 56 | 0 | 41 (73.2%) | 18 | 1.321 |
| `crc32.hex` | 2965 | 2965 / 0 / 1656 (55.9%) | 2932 / 33 / 1.011 | 2932 | 0 | 1623 (55.4%) | 33 | 1.011 |
| `fir_filter.hex` | 2712 | 2712 / 0 / 1635 (60.3%) | 2640 / 72 / 1.027 | 2640 | 0 | 1563 (59.2%) | 72 | 1.027 |
| `bsearch.hex` | 581 | 581 / 2 / 434 (74.7%) | 511 / 70 / 1.137 | 511 | 2 | 364 (71.2%) | 70 | 1.137 |
| `sparse_stream.hex` | 4612 | 4612 / 280 / 4151 (90.0%) | 4220 / 392 / 1.093 | 4220 | 280 | 3759 (89.1%) | 392 | 1.093 |
| `c_ctrl_loop.hex` | 773 | 773 / 2 / 506 (65.5%) | 772 / 1 / 1.001 | 772 | 2 | 505 (65.4%) | 1 | 1.001 |


---

## Upgrade Step 3: Artix-7 Post-Route Implementation & SAIF Workload-Annotated Power

- **Phase & Date:** Upgrade Step 3 — Out-of-Context PnR + 16-Run SAIF Power Analysis (`2026-12-06 13:17 +05:30`)
- **Architectural Decisions & Trade-offs:**
  - **Unmangled SAIF Hierarchy (`tb/tb_rv32i.sv`, `scripts/dump_saif.tcl`, `scripts/gen_saif.ps1`):** Added `SAIF_ENABLE_SS` / `SAIF_ENABLE_NW` / `SAIF_ENABLE_FUS` compile-time defines in `tb/tb_rv32i.sv` so `gen_saif.ps1` elaborates clean `/tb_rv32i/dut` scopes (avoiding `\tb_rv32i\(ENABLE_...\)` mangling from `-generic_top`). Captured `16` full SAIF files (`~5.6–5.8 MB` each, all `PASS`) via `open_saif`, `log_saif [get_objects -r /tb_rv32i/dut/*]`, `run all`, `close_saif`.
  - **Out-of-Context Post-Route Implementation (`synth/run_ablation_impl.tcl`, `scripts/run_impl.ps1`):** Ran `synth_design -mode out_of_context`, `opt_design`, `place_design`, and `route_design` on Artix-7 `xc7a35tcsg324-1` (`IMEM_WORDS = 1024`, `DMEM_WORDS = 1024`, `IMEM_INIT_FILE = programs/fusion.hex`, `20.000 ns` / 50 MHz clock) across all 4 configurations, looping over `sparse_stream`, `crc32`, `fusion`, and `c_ctrl_loop` with `reset_switching_activity [get_nets -hierarchical *]` and `read_saif -strip_path tb_rv32i/dut`.
- **Bugs Encountered & Fixes:**
  - Initial `gen_saif.ps1` check matched `"ERROR:"` in echoed `dump_saif.tcl` source lines despite `PASS`; switched to line-anchored `^(FAIL|ERROR:|FATAL:|Fatal:)` and `^PASS ` matching. Fixed `xvlog.bat` cmd `=` splitting by switching from `-d DEF_SS=1'b0` to flag-only `-d SAIF_ENABLE_*`. Fixed `reset_switching_activity` in Vivado 2026.2 (`Vivado 12-1004`) by passing `[get_nets -hierarchical *]`.
- **Verified Post-Route & SAIF Metrics (`docs/POST_ROUTE_RESULTS.md`):**
  - `baseline` `(0,0,0)`: `1414` LUTs (`858+556`), `65` FFs, `0` BRAM, `WNS = +2.738 ns`, `WHS = +0.231 ns`, $f_{\max} = 57.93\text{ MHz}$ (`0/0` failing).
  - `power_opt` `(1,1,0)`: `1543` LUTs (`987+556`), `129` FFs, `0` BRAM, `WNS = +0.669 ns`, `WHS = +0.231 ns`, $f_{\max} = 51.73\text{ MHz}$ (`0/0` failing).
  - `fusion_only` `(0,0,1)`: `1492` LUTs (`936+556`), `97` FFs, `0` BRAM, `WNS = +2.174 ns`, `WHS = +0.231 ns`, $f_{\max} = 56.10\text{ MHz}$ (`0/0` failing). `fusion.hex`: `27.0 mW` dyn, `998.26 ns` (`1.28x` speedup), `26.95 nJ` (`-15.6%` $E_{\text{dyn}}$ vs baseline `31.93 nJ`). `sparse_stream.hex`: `29.0 mW` dyn, `75,225.72 ns` (`1.06x` speedup), `2,181.55 nJ` (`-2.1%` $E_{\text{dyn}}$ vs baseline `2,229.15 nJ`).
  - `all_combined` `(1,1,1)`: `1701` LUTs (`1145+556`), `161` FFs, `0` BRAM, `WNS = -0.211 ns` (`88` setup failures, $f_{\max} = 49.48\text{ MHz}$), `WHS = +0.231 ns`. On Artix-7 Distributed RAM, added comparator/counter capacitance increases SAIF dynamic power (`34–51 mW` vs baseline `25–39 mW`), quantifying why 5-stage pipelining and ASIC SRAM write drivers are needed alongside single-cycle fusion.

## Upgrade Step 4 — Publication-Grade Architecture Diagrams & Post-Route Charts

- **Diagram Generator (`paper/generate_diagrams.py`)**: Created IEEE two-column block diagram generator using `matplotlib` (`py -3.12`) exporting two 300-DPI PNG schematics:
  - `paper/figures/fuserv_architecture.png` (`3758 x 1658` px, 300 DPI, `519,289` bytes): Full FuseRV single-cycle CP/DP block diagram spanning all 9 RTL modules (`pc_reg`, dual-port `imem` outputting `instr0`/`instr1`, `regfile`, `imm_gen`, `branch_comp`, `alu`, `dmem`, `control_unit`, and Next-PC/Writeback muxes) color-coded across Pillar 1 (`ENABLE_SILENT_STORE` in `dmem`), Pillar 2 (`ENABLE_NARROW_ALU` in `alu`), and Pillar 3 (`ENABLE_FUSION` across `imem`/`control_unit`/`PC+8`/ALU operand muxes).
  - `paper/figures/pillar_mechanisms.png` (`3695 x 1265` px, 300 DPI, `426,153` bytes): Three-panel RTL micro-mechanism schematic detailing (a) Silent Store Suppression (`RAMS64E` write enable gating with `0x0000_00FC` exclusion), (b) Dynamic Narrow-Width Gating (`ovf16` same-cycle fallback), and (c) Macro-Op Fusion (`LUI+ADDI`, `ADD+LW`, `PC+8`).
- **Chart Generator (`paper/generate_charts.py`)**: Updated charts to reflect the 4 KB memory and Artix-7 (`xc7a35tcsg324-1`) post-route + SAIF results:
  - `paper/figures/benchmark_gains.png` (`3514 x 1294` px, 300 DPI, `282,090` bytes): Effective Macro-Op Throughput across all 9 benchmarks (`1.321` on `fusion`, `1.137` on `bsearch`, `1.093` on `sparse_stream`, `1.001` on `c_ctrl_loop`) paired with Narrow-ALU hit rates (`55.4%`–`100.0%`) and Silent Store annotations (`280` on `sparse_stream`, `35` on `sort`).
  - `paper/figures/post_route_ablation.png` (`3514 x 1324` px, 300 DPI, `313,264` bytes): Post-route Slice LUTs (`1414`, `1543`, `1492`, `1701`) vs. Routed $f_{\max}$ (`57.93`, `51.73`, `56.10`, `49.48` MHz with `50 MHz` target and `WNS = -0.211 ns` on `all_combined`), paired with SAIF-annotated normalized dynamic energy $E_{\text{dyn}}$ highlighting `fusion_only` reductions on `fusion` (`-15.6%`, `0.84x`) and `sparse_stream` (`-2.1%`, `0.98x`).
- **Verification**: Inspected all 4 rendered PNGs directly and resolved inner sub-box/mux label spacing (`fuserv_architecture.png`) and legend/annotation placement (`post_route_ablation.png`) so all 4 figures render cleanly with zero overlaps.

## Upgrade Step 5 — Publication-Ready FuseRV IEEE Paper Overhaul

- **Updated Manuscript (`paper/rv32i_3pillar_paper.tex`)**: Overhauled the 274-line `\documentclass[conference]{IEEEtran}` paper preserving the FuseRV title, 3-column SISTec Bhopal author block, and `microtype` layout while integrating all Steps 1–4 upgrades and reviewer critiques:
  - **Abstract & Introduction**: Reframed Pillars 1 & 2 around value locality and dynamic write/switching suppression (removing blanket FPGA energy claims) and foregrounded the 9-benchmark suite (with GCC 15.3.0 `-O2` `c_ctrl_loop.hex`), 6-seed differential check, Artix-7 post-route `fusion_only` `1.28x` speedup / `-15.6%` dynamic energy reduction on `fusion.hex`, and the `49.48 MHz` (`WNS = -0.211 ns`) single-cycle ceiling.
  - **Literature Review & Bibliography**: Expanded from 5 to 9 verifiable references (`harris2021`, `patterson2020`, `waterman2019`, `brooks1999`, `lepak2000`, `celio2016`, `matthews2017`, `hennessy2017`, `ug907`).
  - **Microarchitecture (Section III)**: Embedded two `figure*` schematics (`figures/fuserv_architecture.png`, `figures/pillar_mechanisms.png`), updated memory sizing to parameterized 4 KB (`IMEM_WORDS = 1024`, `DMEM_WORDS = 1024`), resolved the `65`-FF baseline register-pruning accounting (`32` PC + `32` `cnt_cycles` + `1` `halt_flag`), and documented all sentinel/MMIO, Distributed-RAM async-read, `cnt_narrow_ops` default-`ALU_ADD`, interrupt/self-modifying-code, BRAM banking, and `rd0 == x0` caveats.
  - **Verification & Post-Route SAIF Results (Section IV)**: Replaced raw "IPC" with **Effective Macro-Op Throughput** ($I_{\text{orig}}/\text{Cycles}$), detailed `tb_units`, `rv32i_assertions.sv`, and `tb_diff_rand.sv` (`6` seeds, `1,361` vs `1,128` cycles, `137` silent stores, `697` narrow ops, `233` fused ops, `0` mismatches), added the 9-benchmark table + `figures/benchmark_gains.png` (`55.4%–100.0%` narrow spread), added Artix-7 post-route and SAIF tables + `figures/post_route_ablation.png`, candidly analyzed Artix-7 Distributed-RAM vs. ASIC SRAM power (`11%–15%` net match, `Medium` confidence), and added Subsection IV-E (`Limitations & Threats to Validity`).
  - **Conclusion & Phase-2 Roadmap (Section V)**: Anchored the 5-stage (`IF`–`ID`–`EX`–`MEM`–`WB`) refactor directly to the `-0.211 ns` (`49.48 MHz`) 4 KB post-route bottleneck.
- **Verification**: Static Python LaTeX checks passed cleanly (`0` unescaped `&`/`_`/`%`, `0` stray backticks, `9/9` matched `\cite`/`\bibitem` keys, `7/7` matched `\ref`/`\label` keys, `4/4` verified PNG paths under `paper/figures/`, `613/613` balanced braces, `22/22` matched environments, `0` tabular column mismatches). Local PDF compilation (`pdflatex`/`xelatex`/`lualatex`/`tectonic`) could not run because no TeX distribution is installed on this host.

- **Peer-Review Polish & 6-Page IEEE Squeeze (`paper/rv32i_3pillar_paper.tex`)**:
  1. Renamed Table II rightmost column to `Data Path (Logic / Route)` and added Section IV-C explanation distinguishing $T_{\min} = 20.000 - \text{WNS}$ (`17.262 ns` on `baseline`, including clock uncertainty, skew, and $t_{\text{su}}$) from reported data-path delay (`17.003 ns`).
  2. Scoped Abstract and Conclusion energy statements explicitly to `"SAIF-annotated estimated dynamic energy"` over the four evaluated traces (`sparse_stream.hex`, `crc32.hex`, `fusion.hex`, `c_ctrl_loop.hex`).
  3. Added explicit workload- and compiler-scheduling sensitivity notes in Section IV-B and Section V contrasting GCC 15.3.0 `-O2` `c_ctrl_loop.hex` (`1.001` Effective Macro-Op Throughput) with hand-scheduled `fusion.hex` (`1.321`).
  4. Framed `all_combined` timing failure (`WNS = -0.211 ns`, `49.48 MHz`, `88` failing setup endpoints) bluntly in Abstract, Section IV-C, and Conclusion as requiring the Phase-2 5-stage pipeline for timing closure.
  5. Added Section IV-D clarification that all four workload SAIF traces per configuration annotate onto the same routed OOC netlist (`IMEM_INIT_FILE = programs/fusion.hex`).
  6. Reconciled `38` simulation passes (`36` full-core benchmark runs + `tb_units` + `tb_diff_rand`), removed remaining `IPC` phrasing in favor of `Effective Macro-Op Throughput`, shortened item 2 header to `Clocked Monitor (rv32i_assertions.sv):`, and squeezed Figs. 1–4 to `width=0.88\textwidth` with `\vspace{-4pt}` after `\caption{...}` (validated `0` syntax errors, `0` IPC hits, `9/9` cites, `7/7` refs, `4/4` figures, `640/640` braces).
- **Final Paper Lock & Reproducibility README (`paper/generate_charts.py`, `paper/rv32i_3pillar_paper.tex`, `README.md`)**:
  - Updated `paper/generate_charts.py` Fig. 3 (`benchmark_gains.png`) y-axis and legend labels to eliminate `IPC` (`Effective Macro-Op Throughput`, `High Fusion (>= 1.09x)`, `Moderate Fusion (> 1.00x)`, `No Fusion (1.000x)`), re-exported via `py -3.12` (`3514 x 1294` px, 300 DPI, `276,373` bytes), and visually verified zero overlaps.
  - Applied final 4 edits to `paper/rv32i_3pillar_paper.tex`: tightened Section IV opening phrasing, updated Section IV-D lead-in to `Workload- and Routed-Frequency-Dependent Wins:` with explicit `crc32.hex` (`+19.1%`) / `c_ctrl_loop.hex` (`+5.8%`) contrast, added the 2-sentence `Artifact Availability` paragraph (`https://github.com/vviszard`), and squeezed float spacing (`\textfloatsep` / `\dbltextfloatsep`) plus `0.84\textwidth` widths on Figs. 3–4 (`661/661` braces, `9/9` cites, `7/7` refs, `4/4` figures verified).
  - Created root `README.md` embedding `paper/figures/fuserv_architecture.png` and `paper/figures/post_route_ablation.png`, key FPGA vs. ASIC findings, Artix-7 post-route and 38-run verification tables, exact PowerShell reproducibility commands (`run_sim.ps1`, `gen_saif.ps1`, `run_impl.ps1`), and directory tree.
