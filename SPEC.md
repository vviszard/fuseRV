# RV32I Single-Cycle Processor with 3-Pillar Optimizations — Architecture Specification

## 1. Project Overview
- **Architecture:** 32-bit Single-Cycle RISC-V Processor (RV32I Base Integer Subset), structured with a clean Control Path / Data Path (CP/DP) split based on *Harris & Harris, Digital Design and Computer Architecture (RISC-V Edition), Ch. 7*.
- **Target Toolchain:** AMD Vivado 2026.x (`xvlog --sv`, `xelab`, `xsim` for simulation; Artix-7 `xc7a35tcsg324-1` for synthesis).
- **Design Language:** Synthesizable SystemVerilog (`.sv`).
- **Ablation Requirement:** All three microarchitectural optimizations MUST be independently toggleable via top-level parameters so 4 configurations can be simulated and synthesized from one codebase:
  1. **Baseline:** `(0, 0, 0)`
  2. **Power-Optimized:** `(1, 1, 0)`
  3. **Fusion-Only:** `(0, 0, 1)`
  4. **All-3-Combined:** `(1, 1, 1)`

---

## 2. Top-Level Module Contract (`rtl/rv32i_top.sv`)

```systemverilog
module rv32i_top #(
    parameter bit    ENABLE_SILENT_STORE = 1'b0,
    parameter bit    ENABLE_NARROW_ALU   = 1'b0,
    parameter bit    ENABLE_FUSION       = 1'b0,
    parameter string IMEM_INIT_FILE      = ""
) (
    input  logic        clk,
    input  logic        rst_n,            // Active-low synchronous reset

    // Verification & Halt Observability
    output logic [31:0] dbg_pc,
    output logic [31:0] dbg_instr,
    output logic        halt_flag,        // Asserted when SW writes 32'd1 to 0x000000FC

    // Hardware Performance & Optimization Counters
    output logic [31:0] cnt_cycles,
    output logic [31:0] cnt_silent_stores,
    output logic [31:0] cnt_narrow_ops,
    output logic [31:0] cnt_fused_ops
);
```

---

## 3. Supported RV32I Instruction Subset
Every instruction below must match the official RISC-V Unprivileged ISA Specification:

| Category | Instructions |
| :--- | :--- |
| **R-Type ALU** | `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `SRA`, `SLT`, `SLTU` |
| **I-Type ALU** | `ADDI`, `ANDI`, `ORI`, `XORI`, `SLLI`, `SRLI`, `SRAI`, `SLTI`, `SLTIU` |
| **Memory** | `LW`, `SW` (word-aligned 32-bit accesses) |
| **Branches** | `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU` |
| **Jumps** | `JAL`, `JALR` |
| **Upper Imm** | `LUI`, `AUIPC` |

- Register `x0` is permanently hardwired to `32'h0000_0000`. Writes to `x0` must be ignored.

---

## 4. Memory Map & Simulation Halt Protocol
- **Instruction Memory (`rtl/imem.sv`):**
  - 1 KB (256 x 32-bit words), byte addresses `0x0000_0000` to `0x0000_03FC`.
  - Word-addressed internally via `pc[9:2]`.
  - Combinational read. Initialized via `$readmemh` using `+HEX=<path>` plusarg (falling back to `IMEM_INIT_FILE`).
  - When `ENABLE_FUSION == 1`, exposes a second combinational read port `instr1` at `pc + 4` (clamped to `32'h0000_0013` NOP if `pc[9:2] == 8'hFF` to prevent out-of-bounds reads).
- **Data Memory (`rtl/dmem.sv`):**
  - 1 KB (256 x 32-bit words), byte addresses `0x0000_0000` to `0x0000_03FC`.
  - Word-addressed internally via `addr[9:2]`.
  - Combinational read, synchronous write on `posedge clk`.
- **Halt Sentinel:**
  - When a `SW` instruction writes `32'h0000_0001` to address `0x0000_00FC`, `halt_flag` latches high so the testbench cleanly stops simulation and checks golden registers/memory.

---

## 5. Module Breakdown (`rtl/`)
1. `rtl/pc_reg.sv` — 32-bit synchronous PC register (resets to `32'h0000_0000`).
2. `rtl/imem.sv` — 256x32 Instruction Memory with dual-word read hook for Macro-Op Fusion.
3. `rtl/regfile.sv` — 32x32 Register File (2 async read ports, 1 sync write port, `x0` hardwired to 0).
4. `rtl/imm_gen.sv` — Immediate Generator supporting I, S, B, U, and J formats.
5. `rtl/alu.sv` — 32-bit ALU with parameterized Dynamic Narrow-Width Gating.
6. `rtl/branch_comp.sv` — Dedicated branch comparator (`EQ`, `LT`, `LTU`) separated from the main ALU.
7. `rtl/dmem.sv` — 256x32 Data Memory with parameterized Silent Store Suppression.
8. `rtl/control_unit.sv` — Main Decoder + ALU Decoder (CP) with Macro-Op Fusion detector hooks.
9. `rtl/rv32i_top.sv` — Top-level datapath wiring, PC next-state mux (`PC+4`, `PC+8`, branch/jump target), and performance counters.

---

## 6. Three-Pillar Optimization Specifications

### Pillar 1: Silent Store Suppression (`ENABLE_SILENT_STORE = 1`)
- **Location:** `rtl/dmem.sv`
- **Mechanism:** Before committing a `SW` on `posedge clk`, compare `dmem[addr[9:2]]` against `write_data`.
- **Action:** If `mem_write && (read_data == write_data)`, suppress the actual write enable (`eff_we = 1'b0`) and pulse `silent_store_hit` to increment `cnt_silent_stores`.
- **Constraint:** Never suppress the halt sentinel write to `0x0000_00FC`.

### Pillar 2: Dynamic Narrow-Width Operand Gating (`ENABLE_NARROW_ALU = 1`)
- **Location:** `rtl/alu.sv`
- **Mechanism:** For arithmetic/logic operations (`ADD`, `SUB`, `AND`, `OR`, `XOR`), detect whether both operands fit in signed 16-bit range (upper 16 bits `[31:16]` are all `0`s or all `1`s matching bit `15`).
- **Action:** When narrow-mode is active, isolate/gate the upper 16-bit slice inputs to `16'h0000` to suppress switching activity, compute the 16-bit lower result, and sign-extend bit `15` (with overflow fallback: if a 16-bit `ADD`/`SUB` overflows bit 15, fall back to full 32-bit computation so results remain 100% bit-exact). Pulse `narrow_op_hit` to increment `cnt_narrow_ops`.

### Pillar 3: Macro-Op Fusion (`ENABLE_FUSION = 1`)
- **Location:** `rtl/imem.sv`, `rtl/control_unit.sv`, `rtl/rv32i_top.sv`
- **Mechanism:** Fetch `instr0` (`PC`) and `instr1` (`PC+4`) simultaneously. Detect two safe, single-write-port fusible pairs:
  1. **`LUI` + `ADDI`:** `instr0` is `LUI rd0, imm20`, `instr1` is `ADDI rd1, rs1_1, imm12`, with `rd0 != 0`, `rd0 == rd1`, and `rs1_1 == rd0`. Compute `{imm20, 12'b0} + sign_ext(imm12)` in one cycle and write `rd0`.
  2. **`ADD` + `LW`:** `instr0` is `ADD rd0, rs1_0, rs2_0`, `instr1` is `LW rd1, 0(rs1_1)`, with `rd0 != 0`, `rd0 == rd1`, `rs1_1 == rd0`, and `imm12 == 0`. Compute `rs1_0 + rs2_0` in ALU, read `dmem` at that address, and write loaded word to `rd0`.
- **Action:** Advance `PC` by `PC + 8` instead of `PC + 4` and increment `cnt_fused_ops`.
- **Safety:** Never fuse if `instr0` is at the last IMEM word (`pc[9:2] == 8'hFF`).
