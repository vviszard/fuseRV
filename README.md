# FuseRV: A Value-Aware Single-Cycle RV32I Processor with Hardware Macro-Op Fusion

**FuseRV** is a modular, synthesizable 9-file SystemVerilog RV32I processor (`IMEM_WORDS = 1024`, `DMEM_WORDS = 1024` — 4 KB instruction / 4 KB data memory) integrating three independently toggleable microarchitectural optimization pillars behind elaboration parameters:

1. **Pillar 1 — Silent Store Suppression (`ENABLE_SILENT_STORE`):** Compares resident Distributed-RAM data against `write_data` before `posedge clk` and gates `eff_we` to `0` on redundant writes (preserving halt-sentinel writes to `32'h0000_00FC`).
2. **Pillar 2 — Dynamic Narrow-Width Operand Gating (`ENABLE_NARROW_ALU`):** Detects signed 16-bit operands on `ADD`, `SUB`, `AND`, `OR`, and `XOR`, clamps upper-slice inputs `[31:16]` to `16'h0000`, and falls back in the same cycle to exact 32-bit sign extension on 16-bit signed overflow (`ovf16`).
3. **Pillar 3 — Hardware Macro-Op Fusion (`ENABLE_FUSION`):** Dual-fetches `instr0` and `instr1` (`PC`, `PC+4`), retires dependent `LUI + ADDI` and `ADD + LW` pairs (`rd0 != x0`, `rd0 == rd1 == rs1_1`) in a single cycle, and advances `PC` by `+8` (clamping `instr1` to NOP at `IMEM_WORDS - 1`).

---

## Architecture Overview

![FuseRV Single-Cycle CP/DP Block Diagram](paper/figures/fuserv_architecture.png)

---

## Key Findings

* **Workload- & Frequency-Dependent FPGA Gains (`fusion_only`):** On fusion-dense traces, `fusion_only (0,0,1)` delivers **`1.28x` post-route speedup** (`1,277.39 ns -> 998.26 ns`) and **`-15.6%` SAIF-annotated estimated dynamic energy** (`31.93 nJ -> 26.95 nJ`) on `fusion.hex`, plus **`1.06x` speedup** and **`-2.1%` SAIF energy** on `sparse_stream.hex`. Conversely, on low-fusion traces (`crc32.hex` `+19.1%`, `c_ctrl_loop.hex` `+5.8%`), lower routed $f_{\max}$ (`56.10 MHz` vs. `57.93 MHz`) and a `+1` to `+5 mW` dynamic power delta outweigh minimal cycle savings. Macro-op fusion yield is also compiler-scheduling-sensitive: GCC 15.3.0 `-O2` separates setup/load pairs in `c_ctrl_loop.hex` (`1.001` Effective Macro-Op Throughput vs. `1.321` on hand-scheduled `fusion.hex`).
* **Honest FPGA vs. ASIC Power Trade-Off (`power_opt`):** On Artix-7, 4 KB `dmem` maps to `556` LUTs of Distributed RAM (`RAMS64E`) rather than clocked SRAM arrays. Suppressing `RAMS64E/WE` saves `< 1 mW`, while the added 32-bit pre-edge comparator, narrow-ALU muxes (`+129` logic LUTs), and instrumentation FFs (`65 -> 129` FFs) add `+2` to `+4 mW` dynamic power (`+9` to `+14 mW` in `all_combined`). In custom ASIC SRAM—where bitline precharge and write-driver energy dominate—the `65.7%` store suppression (`sparse_stream.hex`) and `55.4%–100.0%` upper-slice gating yield net array energy savings.
* **Single-Cycle Timing Ceiling (`all_combined`):** Chaining dual-word fusion, narrow ALU gating, and pre-edge silent-store comparison across 4 KB Distributed RAM (`~80%` routing delay) **fails to close 50 MHz timing** on Artix-7 (`WNS = -0.211 ns`, `49.48 MHz`, `88` failing setup endpoints), making the Phase-2 5-stage pipeline (`IF`–`ID`–`EX`–`MEM`–`WB`) required for physical timing closure.

---

## 4-Configuration Artix-7 Post-Route Ablation (`xc7a35tcsg324-1`)

Out-of-context synthesis, placement, routing, and SAIF-annotated power analysis (`20.000 ns` / `50 MHz` constraint, `4 KB` IMEM/DMEM, `IMEM_INIT_FILE = programs/fusion.hex`; full tables in [docs/POST_ROUTE_RESULTS.md](docs/POST_ROUTE_RESULTS.md)):

| Configuration | `(SS, NW, FUS)` | Slice LUTs (Logic + DistRAM) | FFs | BRAMs | WNS (ns) | WHS (ns) | Fail (Setup / Hold) | Routed $f_{\max}$ (MHz) | Data Path (Logic / Route) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `baseline` | `(0, 0, 0)` | 1,414 (858 + 556) | 65 | 0 | +2.738 | +0.231 | 0 / 0 | 57.93 | 14 lvls, 17.003 ns (17.0% / 83.0%) |
| `power_opt` | `(1, 1, 0)` | 1,543 (987 + 556) | 129 | 0 | +0.669 | +0.231 | 0 / 0 | 51.73 | 16 lvls, 18.714 ns (21.6% / 78.5%) |
| `fusion_only` | `(0, 0, 1)` | 1,492 (936 + 556) | 97 | 0 | +2.174 | +0.231 | 0 / 0 | 56.10 | 15 lvls, 17.493 ns (16.2% / 83.8%) |
| `all_combined` | `(1, 1, 1)` | 1,701 (1,145 + 556) | 161 | 0 | **-0.211** | +0.231 | **88 / 0** | **49.48** | 19 lvls, 19.594 ns (20.2% / 79.8%) |

![Post-Route Artix-7 Ablation & SAIF Energy](paper/figures/post_route_ablation.png)

---

## Verification Suite (`Vivado xsim v2026.2`, 38 Passes, 0 Warnings)

All RTL/TB runs pass with `0` compilation warnings, `0` assertion failures (`tb/rv32i_assertions.sv`), and `0` architectural mismatches:

* **Directed Unit Tests (`tb/tb_units.sv`):** Verifies `regfile` `x0` immutability, all immediate formats, narrow ALU hits & overflow fallbacks (`32767+1`, `-32768-1`), silent store suppression & `0x0000_00FC` exclusion, `0x0000_03FC`/`0x0000_0FFC` dual-fetch boundary clamping, and lookalike fusion non-triggers (`PASS`).
* **6-Seed Differential Verification (`tb/tb_diff_rand.sv`):** Compares `dut_base (0,0,0)` against assertion-monitored `dut_opt (1,1,1)` over 6 deterministic Xorshift32 programs (`1,428` static instructions): `1,361` baseline vs. `1,128` optimized cycles (`-17.1%`, `1.207` Effective Macro-Op Throughput), `137` silent stores, `697` narrow ops, `233` fused macro-ops, and **`0` mismatches** across `32` architectural registers + `1,024` DMEM words (`PASS`).
* **9-Benchmark Ablation (`tb/tb_rv32i.sv`, `9 benchmarks x 4 configs = 36 runs`):**

| Benchmark | Workload Description | Base `(0,0,0)` Cycles | `all_combined` `(1,1,1)` Cycles | Silent Stores | Narrow-ALU Ops (%) | Fused Ops | Eff. Macro-Op Throughput |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `smoke.hex` | 31-instruction RV32I ISA sanity test | 73 | 73 | 1 | 60 (82.2%) | 0 | 1.000 |
| `fib.hex` | 15 Fibonacci numbers (`F[0..14]`) | 112 | 112 | 1 | 112 (100.0%) | 0 | 1.000 |
| `sort.hex` | 10-element Bubble Sort (redundant stores) | 523 | 523 | 35 | 523 (100.0%) | 0 | 1.000 |
| `fusion.hex` | Hand-scheduled `LUI+ADDI` & `ADD+LW` loop | 74 | 56 | 0 | 41 (73.2%) | 18 | **1.321** |
| `crc32.hex` | IEEE 802.3 (`0xEDB88320`) CRC-32 kernel | 2,965 | 2,932 | 0 | 1,623 (55.4%) | 33 | 1.011 |
| `fir_filter.hex` | 6-tap 1D FIR convolution kernel | 2,712 | 2,640 | 0 | 1,563 (59.2%) | 72 | 1.027 |
| `bsearch.hex` | 32-element binary search (hit/miss keys) | 581 | 511 | 2 | 364 (71.2%) | 70 | **1.137** |
| `sparse_stream.hex` | 10-pass 32-channel sparse sensor stream | 4,612 | 4,220 | **280** | 3,759 (89.1%) | **392** | **1.093** |
| `c_ctrl_loop.hex` | RISC-V GCC 15.3.0 `-O2` bare-metal C kernel | 773 | 772 | 2 | 505 (65.4%) | 1 | 1.001 |

---

## Reproducibility Commands

Run all commands in Windows PowerShell from the repository root (`rv32i_project\`) with Vivado CLI (`xvlog`, `xelab`, `xsim`, `vivado`) on `PATH`:

```powershell
# 1. Directed unit testbench
.\scripts\run_sim.ps1 -Top tb_units

# 2. 6-seed constrained-random differential testbench (with clocked assertions)
.\scripts\run_sim.ps1 -Top tb_diff_rand -SilentStore 1 -NarrowAlu 1 -Fusion 1

# 3. Single benchmark run (e.g., fusion.hex under all_combined)
.\scripts\run_sim.ps1 -Top tb_rv32i -Hex programs/fusion.hex -SilentStore 1 -NarrowAlu 1 -Fusion 1

# 4. Full 9-benchmark x 4-configuration regression (36 runs)
$benches = @("smoke","fib","sort","fusion","crc32","fir_filter","bsearch","sparse_stream","c_ctrl_loop")
$configs = @(
    @{SS=0; NW=0; FUS=0},
    @{SS=1; NW=1; FUS=0},
    @{SS=0; NW=0; FUS=1},
    @{SS=1; NW=1; FUS=1}
)
foreach ($c in $configs) {
    foreach ($b in $benches) {
        .\scripts\run_sim.ps1 -Top tb_rv32i -Hex "programs/$b.hex" -SilentStore $c.SS -NarrowAlu $c.NW -Fusion $c.FUS
    }
}

# 5. Generate 16 SAIF switching-activity traces (4 configs x 4 representative benchmarks)
powershell -ExecutionPolicy Bypass -File .\scripts\gen_saif.ps1

# 6. Run Artix-7 out-of-context place-and-route + SAIF-annotated power analysis
powershell -ExecutionPolicy Bypass -File .\scripts\run_impl.ps1
```

---

## Repository Structure

```text
rv32i_project/
├── SPEC.md                     # Architectural specification & module contract
├── README.md                   # Project overview, findings & reproduction guide
├── rtl/                        # 9 synthesizable SystemVerilog RTL modules
│   ├── rv32i_top.sv            # Top-level datapath, parameters & perf counters
│   ├── pc_reg.sv               # Synchronous program counter register
│   ├── imem.sv                 # Parameterized 4 KB IMEM (dual-fetch fusion hook)
│   ├── regfile.sv              # 32x32 register file (x0 hardwired to 0)
│   ├── imm_gen.sv              # I/S/B/U/J immediate generator
│   ├── branch_comp.sv          # Dedicated signed/unsigned branch comparator
│   ├── alu.sv                  # 32-bit ALU with Dynamic Narrow-Width Gating
│   ├── dmem.sv                 # Parameterized 4 KB DMEM with Silent Store Suppression
│   └── control_unit.sv         # RV32I decoder & Macro-Op Fusion detector
├── tb/                         # Self-checking verification suite
│   ├── rv32i_assertions.sv     # Clocked immediate assertions (Vivado xsim-safe)
│   ├── tb_units.sv             # Module-level directed unit tests
│   ├── tb_diff_rand.sv         # 6-seed constrained-random differential testbench
│   └── tb_rv32i.sv             # Full-core benchmark & SAIF testbench
├── programs/                   # 9 RV32I benchmarks (.s / .c / .hex + crt0.S, link.ld)
├── scripts/                    # Simulation, SAIF capture & PnR wrapper scripts
│   ├── sim.f                   # Synthesizable RTL file list
│   ├── run_sim.ps1             # xvlog / xelab / xsim runner
│   ├── dump_saif.tcl           # xsim SAIF activity capture script
│   ├── gen_saif.ps1            # 16-run SAIF trace generator
│   ├── run_synth.ps1           # Pre-route batch synthesis wrapper
│   └── run_impl.ps1            # Post-route PnR + SAIF power wrapper
├── synth/                      # Vivado Tcl scripts, SAIF traces & reports
│   ├── run_ablation_synth.tcl  # 4-config pre-route batch synthesis script
│   ├── run_ablation_impl.tcl   # 4-config OOC PnR + SAIF power script
│   ├── saif/                   # 16 simulation-captured .saif activity traces
│   ├── reports/                # Post-synthesis utilization/timing/power reports
│   └── reports_impl/           # Post-route utilization, timing & SAIF power reports
├── docs/                       # Architecture logs & hardware result tables
│   ├── ABLATION_RESULTS.md     # Pre-route synthesis ablation results
│   ├── POST_ROUTE_RESULTS.md   # Post-route Artix-7 + SAIF energy report
│   └── ENGINEERING_LOG.md      # Chronological engineering log & bug fixes
└── paper/                      # IEEE conference paper & 300-DPI figure generators
    ├── rv32i_3pillar_paper.tex # Final 6-page IEEEtran LaTeX manuscript
    ├── generate_diagrams.py    # Architecture & pillar schematic generator
    ├── generate_charts.py      # 9-benchmark & post-route ablation chart script
    └── figures/                # Exported 300-DPI PNG figures
```
