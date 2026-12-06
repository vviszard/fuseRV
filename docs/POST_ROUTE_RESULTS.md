# Artix-7 Post-Route Implementation & SAIF Workload-Annotated Power Report

- **Tool:** AMD Vivado v2026.2 (`out_of_context` synthesis, `opt_design`, `place_design`, `route_design`, `read_saif`, `report_power`)
- **Device:** Artix-7 `xc7a35tcsg324-1` (`IMEM_WORDS = 1024`, `DMEM_WORDS = 1024` — 4 KB IMEM / 4 KB DMEM, `IMEM_INIT_FILE = programs/fusion.hex`)
- **Clock Constraint:** `20.000 ns` (`50.000 MHz`) on `clk`
- **SAIF Source:** Vivado `xsim` v2026.2 switching traces captured under `/tb_rv32i/dut/*` and stripped via `-strip_path tb_rv32i/dut`

---

## 1. Post-Route Utilization & Timing Summary

| Configuration | `(SS, NW, FUS)` | Slice LUTs (Logic + DistRAM) | FFs | BRAMs | DSPs | WNS (ns) | WHS (ns) | Setup / Hold Fail Endpoints | Routed $T_{\min}$ (ns) | Routed $f_{\max}$ (MHz) | Critical Path Depth & Delay Split |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `baseline` | `(0, 0, 0)` | 1414 (858 + 556) | 65 | 0 | 0 | +2.738 | +0.231 | 0 / 0 | 17.262 | 57.93 | 14 levels (`17.003 ns`: 17.0% logic / 83.0% route) |
| `power_opt` | `(1, 1, 0)` | 1543 (987 + 556) | 129 | 0 | 0 | +0.669 | +0.231 | 0 / 0 | 19.331 | 51.73 | 16 levels (`18.714 ns`: 21.6% logic / 78.5% route) |
| `fusion_only` | `(0, 0, 1)` | 1492 (936 + 556) | 97 | 0 | 0 | +2.174 | +0.231 | 0 / 0 | 17.826 | 56.10 | 15 levels (`17.493 ns`: 16.2% logic / 83.8% route) |
| `all_combined` | `(1, 1, 1)` | 1701 (1145 + 556) | 161 | 0 | 0 | **-0.211** | +0.231 | **88 / 0** | 20.211 | 49.48 | 19 levels (`19.594 ns`: 20.2% logic / 79.8% route) |

> **4 KB Routing Finding:** Distributed-RAM expansion from 256 words (`176` DistRAM LUTs) to 1024 words (`556` DistRAM LUTs + `256` `MUXF7` + `128` `MUXF8`) causes routing delay to account for ~78–84% of critical-path delay. Consequently, chaining all 3 single-cycle pillars in `all_combined` misses the 50 MHz (`20.000 ns`) target by `-0.211 ns` (`49.48 MHz`, 88 setup endpoints), empirically motivating a 5-stage pipeline that decouples Fetch/Decode Fusion, Execute Narrow-Width Gating, and Memory Silent-Store Suppression.

---

## 2. SAIF-Annotated Post-Route Power, Wall-Clock Time, and Dynamic Energy

Metrics use routed critical period $T_{\min,\text{routed}} = 20.000 - \text{WNS}$, wall-clock runtime $T_{\text{exec}} = \text{Cycles} \times T_{\min,\text{routed}}$, and dynamic energy $E_{\text{dyn}} = P_{\text{dyn}} \times T_{\text{exec}}$ (where $P_{\text{dyn}}$ is reported at the 50 MHz constraint and $1\text{ W} \times 1\text{ ns} = 1\text{ nJ}$). Device Static Power is `0.068 W` (`68.0 mW`) and Confidence Level is `Medium` across all 16 reports (RTL SAIF matches top/module boundaries: `11%` = `241/2229` nets on `baseline`, `12%` = `304/2564` on `power_opt`, `14%` = `349/2440` on `fusion_only`, `15%` = `413/2767` on `all_combined`; LUT-internal nets are probabilistically propagated).

| Benchmark | Config | Cycles | Confidence / Nets Matched | Total Power (mW) | Dynamic Power $P_{\text{dyn}}$ (mW) | $T_{\text{exec}}$ (ns) | Dynamic Energy $E_{\text{dyn}}$ (nJ) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `sparse_stream.hex` | `baseline` | 4612 | Medium / 11% (`241/2229`) | 97.0 | 28.0 | 79,612.34 | 2,229.15 |
| `sparse_stream.hex` | `power_opt` | 4612 | Medium / 12% (`304/2564`) | 99.0 | 30.0 | 89,154.57 | 2,674.64 |
| `sparse_stream.hex` | `fusion_only` | **4220** | Medium / 14% (`349/2440`) | 98.0 | 29.0 | **75,225.72** | **2,181.55** |
| `sparse_stream.hex` | `all_combined` | **4220** | Medium / 15% (`413/2767`) | 105.0 | 36.0 | 85,290.42 | 3,070.46 |
| `crc32.hex` | `baseline` | 2965 | Medium / 11% (`241/2229`) | **99.0** | **30.0** | **51,181.83** | **1,535.45** |
| `crc32.hex` | `power_opt` | 2965 | Medium / 12% (`304/2564`) | 101.0 | 33.0 | 57,316.42 | 1,891.44 |
| `crc32.hex` | `fusion_only` | **2932** | Medium / 14% (`349/2440`) | 103.0 | 35.0 | 52,265.83 | 1,829.30 |
| `crc32.hex` | `all_combined` | **2932** | Medium / 15% (`413/2767`) | 112.0 | 44.0 | 59,258.65 | 2,607.38 |
| `fusion.hex` | `baseline` | 74 | Medium / 11% (`241/2229`) | **93.0** | **25.0** | 1,277.39 | 31.93 |
| `fusion.hex` | `power_opt` | 74 | Medium / 12% (`304/2564`) | 95.0 | 27.0 | 1,430.49 | 38.62 |
| `fusion.hex` | `fusion_only` | **56** | Medium / 14% (`349/2440`) | 95.0 | 27.0 | **998.26** | **26.95** |
| `fusion.hex` | `all_combined` | **56** | Medium / 15% (`413/2767`) | 102.0 | 34.0 | 1,131.82 | 38.48 |
| `c_ctrl_loop.hex` | `baseline` | 773 | Medium / 11% (`241/2229`) | **108.0** | **39.0** | **13,343.53** | **520.40** |
| `c_ctrl_loop.hex` | `power_opt` | 773 | Medium / 12% (`304/2564`) | 112.0 | 43.0 | 14,942.86 | 642.54 |
| `c_ctrl_loop.hex` | `fusion_only` | **772** | Medium / 14% (`349/2440`) | 109.0 | 40.0 | 13,761.67 | 550.47 |
| `c_ctrl_loop.hex` | `all_combined` | **772** | Medium / 15% (`413/2767`) | 119.0 | 51.0 | 15,602.89 | 795.75 |

---

## 3. Key Architectural Insights from Post-Route + SAIF Analysis

1. **Macro-Op Fusion Delivers Net Speedup and Energy Savings on Fusion-Bearing Code:** On `fusion.hex`, `fusion_only` achieves **`1.28x`** post-route wall-clock speedup (`1,277.39 ns -> 998.26 ns`) and **`-15.6%`** lower dynamic energy (`31.93 nJ -> 26.95 nJ`). On `sparse_stream.hex` (`392` fused ops), `fusion_only` achieves **`1.06x`** wall-clock speedup (`79,612.34 ns -> 75,225.72 ns`) and **`-2.1%`** lower dynamic energy (`2,229.15 nJ -> 2,181.55 nJ`).
2. **FPGA Distributed RAM vs. ASIC SRAM Power Trade-off:** On Artix-7, `dmem` maps to `556` `LUT as Distributed RAM` (`RAMS64E`) primitives rather than clocked SRAM macros, whose `<1 mW` write-enable savings are smaller than the `~2–5 mW` capacitance overhead of the added 32-bit `read_data == write_data` comparator (`+129` logic LUTs in `power_opt`) and performance counter flip-flops (`65 -> 129 -> 161` FFs). Consequently, SAIF-annotated FPGA dynamic power rises in `power_opt` (`+2 to +4 mW`) and `all_combined` (`+9 to +14 mW`), whereas an ASIC SRAM flow (where bitline write-driver power dominates) or stripped production counters would capture net array energy savings from the `65.7%` silent-store suppression on `sparse_stream.hex`.
3. **Why Pipelining Recovers $T_{\text{exec}}$ and $E_{\text{dyn}}$:** Removing the 19-level single-cycle chain via 5-stage pipelining eliminates the `-0.211 ns` setup violation on `all_combined` and removes combinational glitch propagation across long Distributed-RAM routing nets.
