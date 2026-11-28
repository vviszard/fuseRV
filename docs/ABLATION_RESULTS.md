# RV32I Single-Cycle Processor — 4-Configuration Ablation Results

- **Target Device:** AMD Artix-7 (`xc7a35tcsg324-1`)
- **Toolchain:** Vivado v2026.2 (`synth_design`, `report_utilization`, `report_timing_summary`, `report_power`; `xsim` v2026.2)
- **Clock Constraint:** `20.000 ns` (`50.000 MHz`) on `clk` (`IMEM_INIT_FILE = programs/fusion.hex`)

---

## 1. Synthesis & Performance Ablation Summary

| Configuration | `(SS, NW, FUS)` | LUTs | FFs | WNS (ns) | Est. $f_{\max}$ (MHz) | Total On-Chip Power (W) | Dynamic Power (W) | Effective IPC (`fusion.hex`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`baseline`** | `(0, 0, 0)` | 986 | 65 | 7.338 | 78.98 | 0.083 | 0.013 | 1.000 |
| **`power_opt`** | `(1, 1, 0)` | 1119 | 129 | 4.454 | 64.33 | 0.083 | 0.012 | 1.000 |
| **`fusion_only`** | `(0, 0, 1)` | 1091 | 97 | 6.445 | 73.77 | 0.087 | 0.017 | 1.321 |
| **`all_combined`** | `(1, 1, 1)` | 1212 | 161 | 3.767 | 61.60 | 0.088 | 0.018 | 1.321 |

*Notes:*
- $f_{\max} = 1000 / (20.000 - \text{WNS})$ MHz (post-synthesis worst setup corner). All 4 configurations meet the `20.000 ns` (`50 MHz`) constraint with `0` setup, hold, or pulse-width failing endpoints.
- **LUT breakdown:** Every configuration uses `176` LUTs as Distributed RAM (`u_regfile` + `u_dmem`, `0` BRAMs, `0` DSPs); logic LUTs scale from `810` (`baseline`) to `943` (`power_opt`, `+16.4%`), `915` (`fusion_only`, `+13.0%`), and `1036` (`all_combined`, `+27.9%`).
- **FF breakdown:** Registers track the enabled hardware performance counters (`65` baseline = `32` PC + `1` `halt_flag` + `32` `cnt_cycles`; `+32` FFs per enabled optimization counter).
- **Power methodology:** Post-synthesis `report_power` uses Vivado's default vector-less activity propagation (`Confidence Level: Medium`, static power `0.070 W` across all 4 configs). `power_opt` reduces vector-less dynamic power from `0.013 W` to `0.012 W` (`-7.7%`); in `fusion_only` / `all_combined`, higher dynamic power reflects the extra active logic of dual-word fetch and fusion muxes evaluated at fixed `50 MHz`, while runtime cycle count on `fusion.hex` drops by `24.3%` (`74` → `56` cycles).

---

## 2. Critical Path & Timing Trade-off Analysis

| Configuration | Logic Levels | Data Path Delay (ns) | Critical Path Endpoints | Dominant Overhead |
| :--- | :---: | :---: | :--- | :--- |
| **`baseline`** | 12 | 12.511 | `u_pc_reg/pc_reg[2]` → `halt_flag_reg/D` | Baseline `imem → regfile → alu → halt` |
| **`power_opt`** | 17 | 14.838 | `u_pc_reg/pc_reg[2]` → `u_dmem/.../RAMS64E_A/WE` | `dmem` async read (`RAMS64E + F7/F8`) + `read_data == write_data` gating `WE` |
| **`fusion_only`** | 13 | 13.126 | `u_pc_reg/pc_reg[7]` → `u_regfile/.../DP/I` | Fusion pair detection + operand routing (`+0.615 ns` over baseline) |
| **`all_combined`** | 21 | 15.525 | `u_pc_reg/pc_reg[2]` → `u_dmem/.../RAMS64E_A/WE` | Fusion decode + narrow-ALU 17-bit overflow check + silent-store `WE` path |

---

## 3. Simulation Workload & Hardware Counter Verification (`xsim` v2026.2)

| Configuration | `smoke.hex` Cycles / Hits | `fib.hex` Cycles / Hits | `sort.hex` Cycles / Hits | `fusion.hex` Cycles / Hits |
| :--- | :---: | :---: | :---: | :---: |
| **`baseline` `(0,0,0)`** | `73` (`SS=0, NW=0, FUS=0`) | `112` (`SS=0, NW=0, FUS=0`) | `523` (`SS=0, NW=0, FUS=0`) | `74` (`SS=0, NW=0, FUS=0`) |
| **`power_opt` `(1,1,0)`** | `73` (`SS=1, NW=60, FUS=0`) | `112` (`SS=1, NW=112, FUS=0`) | `523` (`SS=35, NW=523, FUS=0`) | `74` (`SS=0, NW=59, FUS=0`) |
| **`fusion_only` `(0,0,1)`** | `73` (`SS=0, NW=0, FUS=0`) | `112` (`SS=0, NW=0, FUS=0`) | `523` (`SS=0, NW=0, FUS=0`) | `56` (`SS=0, NW=0, FUS=18`) |
| **`all_combined` `(1,1,1)`** | `73` (`SS=1, NW=60, FUS=0`) | `112` (`SS=1, NW=112, FUS=0`) | `523` (`SS=35, NW=523, FUS=0`) | `56` (`SS=0, NW=41, FUS=18`) |

---

## 4. Source Reports
- Utilization: [baseline_utilization.rpt](../synth/reports/baseline_utilization.rpt), [power_opt_utilization.rpt](../synth/reports/power_opt_utilization.rpt), [fusion_only_utilization.rpt](../synth/reports/fusion_only_utilization.rpt), [all_combined_utilization.rpt](../synth/reports/all_combined_utilization.rpt)
- Timing: [baseline_timing.rpt](../synth/reports/baseline_timing.rpt), [power_opt_timing.rpt](../synth/reports/power_opt_timing.rpt), [fusion_only_timing.rpt](../synth/reports/fusion_only_timing.rpt), [all_combined_timing.rpt](../synth/reports/all_combined_timing.rpt)
- Power: [baseline_power.rpt](../synth/reports/baseline_power.rpt), [power_opt_power.rpt](../synth/reports/power_opt_power.rpt), [fusion_only_power.rpt](../synth/reports/fusion_only_power.rpt), [all_combined_power.rpt](../synth/reports/all_combined_power.rpt)
