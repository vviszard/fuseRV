"""Generate 300-DPI IEEE publication data charts for FuseRV (Steps 2 & 3 metrics)."""

from pathlib import Path
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as patches
import numpy as np


def configure_style() -> None:
    plt.rcParams.update(
        {
            "font.family": "serif",
            "font.serif": ["Times New Roman", "DejaVu Serif"],
            "font.size": 9.5,
            "axes.titlesize": 10.5,
            "axes.titleweight": "bold",
            "axes.labelsize": 9.5,
            "xtick.labelsize": 8.6,
            "ytick.labelsize": 8.8,
            "legend.fontsize": 8.3,
            "axes.linewidth": 0.8,
            "savefig.dpi": 300,
            "figure.dpi": 300,
        }
    )


def plot_benchmark_gains(out_path: Path) -> None:
    benchmarks = [
        "smoke",
        "fib",
        "sort",
        "fusion",
        "crc32",
        "fir_filter",
        "bsearch",
        "sparse_\nstream",
        "c_ctrl_\nloop",
    ]
    eff_ipc = [1.000, 1.000, 1.000, 1.321, 1.011, 1.027, 1.137, 1.093, 1.001]
    narrow_pct = [82.2, 100.0, 100.0, 73.2, 55.4, 59.2, 71.2, 89.1, 65.4]
    silent_stores = [1, 1, 35, 0, 0, 0, 2, 280, 2]

    x = np.arange(len(benchmarks))
    fig, (ax_a, ax_b) = plt.subplots(1, 2, figsize=(11.8, 4.4))
    fig.subplots_adjust(wspace=0.24)

    # Panel (a): Effective Macro-Op Throughput across all 9 benchmarks
    colors_a = [
        "#808B96" if v == 1.000 else ("#B86008" if v >= 1.09 else "#1F618D")
        for v in eff_ipc
    ]
    bars_a = ax_a.bar(
        x,
        eff_ipc,
        width=0.58,
        color=colors_a,
        edgecolor="#1C2833",
        linewidth=0.7,
        zorder=3,
    )
    ax_a.axhline(1.000, color="#566573", linestyle="--", linewidth=1.0, zorder=2, label="Baseline Throughput = 1.000")
    ax_a.set_xticks(x)
    ax_a.set_xticklabels(benchmarks, rotation=24, ha="right", fontsize=8.3)
    ax_a.set_ylabel("Effective Macro-Op Throughput", fontweight="bold")
    ax_a.set_ylim(0.85, 1.43)
    ax_a.grid(axis="y", linestyle="--", alpha=0.28, zorder=0)
    ax_a.spines["top"].set_visible(False)
    ax_a.spines["right"].set_visible(False)
    ax_a.set_title("(a) Macro-Op Throughput Across 9 RV32I Benchmarks", pad=10)

    for idx, (bar, val) in enumerate(zip(bars_a, eff_ipc)):
        lbl_col = "#873600" if val >= 1.09 else ("#1B4F72" if val > 1.0 else "#424949")
        if idx == 8:
            # Explicit callout for GCC -O2 c_ctrl_loop so label never collides
            ax_a.annotate(
                "1.001\n(GCC -O2)",
                xy=(bar.get_x() + bar.get_width() / 2, val),
                xytext=(bar.get_x() + bar.get_width() / 2 - 0.15, 1.11),
                ha="center",
                fontsize=7.6,
                fontweight="bold",
                color="#1B4F72",
                bbox=dict(boxstyle="round,pad=0.18", fc="#EBF5FB", ec="#1F618D", lw=0.7),
                arrowprops=dict(arrowstyle="->", color="#1F618D", lw=0.9),
                zorder=6,
            )
        else:
            ax_a.text(
                bar.get_x() + bar.get_width() / 2,
                val + 0.009,
                f"{val:.3f}",
                ha="center",
                va="bottom",
                fontsize=7.8,
                fontweight="bold" if val > 1.0 else "normal",
                color=lbl_col,
                zorder=5,
            )

    leg_a = [
        patches.Patch(facecolor="#B86008", edgecolor="#1C2833", label="High Fusion (>= 1.09x)"),
        patches.Patch(facecolor="#1F618D", edgecolor="#1C2833", label="Moderate Fusion (> 1.00x)"),
        patches.Patch(facecolor="#808B96", edgecolor="#1C2833", label="No Fusion (1.000x)"),
    ]
    ax_a.legend(handles=leg_a, loc="upper left", frameon=True, edgecolor="#CCCCCC", fontsize=7.6)

    # Panel (b): Narrow-ALU Trigger Rate (%) & Key Silent Store Counts under all_combined (1,1,1)
    bar_colors_b = [
        "#1D7A52" if pct >= 85.0 else ("#2E86C1" if pct >= 65.0 else "#5D6D7E")
        for pct in narrow_pct
    ]
    bars_b = ax_b.bar(
        x,
        narrow_pct,
        width=0.58,
        color=bar_colors_b,
        edgecolor="#1C2833",
        linewidth=0.7,
        zorder=3,
    )
    ax_b.set_xticks(x)
    ax_b.set_xticklabels(benchmarks, rotation=24, ha="right", fontsize=8.3)
    ax_b.set_ylabel("Narrow-ALU Cycles (% of Active Cycles)", fontweight="bold")
    ax_b.set_ylim(0, 124)
    ax_b.grid(axis="y", linestyle="--", alpha=0.28, zorder=0)
    ax_b.spines["top"].set_visible(False)
    ax_b.spines["right"].set_visible(False)
    ax_b.set_title("(b) Narrow-ALU Hit Rate & Silent Store Counts (1,1,1)", pad=10)

    for idx, (bar, pct, ss) in enumerate(zip(bars_b, narrow_pct, silent_stores)):
        ax_b.text(
            bar.get_x() + bar.get_width() / 2,
            pct + 1.8,
            f"{pct:.1f}%",
            ha="center",
            va="bottom",
            fontsize=7.6,
            fontweight="bold",
            color="#1C2833",
            zorder=5,
        )
        if ss > 0 and idx in (2, 7):
            # Highlight major silent-store benchmarks clearly without cluttering narrow % labels
            ax_b.text(
                bar.get_x() + bar.get_width() / 2,
                pct + 10.5,
                f"{ss} SS",
                ha="center",
                va="bottom",
                fontsize=7.5,
                fontweight="bold",
                color="#1F5E9B",
                bbox=dict(boxstyle="round,pad=0.18", fc="#E8F1FA", ec="#1F5E9B", lw=0.75),
                zorder=6,
            )

    leg_b = [
        patches.Patch(facecolor="#1D7A52", edgecolor="#1C2833", label="Narrow-Dominant (>= 85%)"),
        patches.Patch(facecolor="#2E86C1", edgecolor="#1C2833", label="Mixed 16/32b (65–84%)"),
        patches.Patch(facecolor="#5D6D7E", edgecolor="#1C2833", label="Wide 32b Math (< 65%)"),
        patches.Patch(facecolor="#E8F1FA", edgecolor="#1F5E9B", label="Key Silent Store Counts (SS)"),
    ]
    ax_b.legend(handles=leg_b, loc="upper right", frameon=True, edgecolor="#CCCCCC", fontsize=7.2, ncol=2)

    fig.tight_layout()
    fig.savefig(out_path, dpi=300, bbox_inches="tight")
    plt.close(fig)


def plot_post_route_ablation(out_path: Path) -> None:
    fig, (ax_a, ax_b) = plt.subplots(1, 2, figsize=(11.8, 4.5))
    fig.subplots_adjust(wspace=0.26)

    # Panel (a): Post-Route Artix-7 LUTs vs Routed f_max (MHz)
    configs = [
        "baseline\n(0,0,0)",
        "power_opt\n(1,1,0)",
        "fusion_only\n(0,0,1)",
        "all_combined\n(1,1,1)",
    ]
    luts = [1414, 1543, 1492, 1701]
    fmax_routed = [57.93, 51.73, 56.10, 49.48]

    x_a = np.arange(len(configs))
    w_a = 0.36
    ax_a2 = ax_a.twinx()

    c_lut = "#1F4E79"
    c_fmax = "#C0392B"

    bars_lut = ax_a.bar(
        x_a - w_a / 2,
        luts,
        w_a,
        color=c_lut,
        edgecolor="#112B44",
        linewidth=0.7,
        label="Post-Route LUTs",
        zorder=3,
    )
    bars_fmax = ax_a2.bar(
        x_a + w_a / 2,
        fmax_routed,
        w_a,
        color=c_fmax,
        edgecolor="#7B241C",
        linewidth=0.7,
        hatch="///",
        label=r"Routed $f_{\max}$ (MHz)",
        zorder=3,
    )

    ax_a2.axhline(
        50.0,
        color="#34495E",
        linestyle="--",
        linewidth=1.2,
        zorder=2,
        label="50 MHz Constraint (20 ns)",
    )

    ax_a.set_xticks(x_a)
    ax_a.set_xticklabels(configs, fontsize=8.4)
    ax_a.set_ylabel("Slice LUTs (4 KB Core on xc7a35t)", color=c_lut, fontweight="bold")
    ax_a2.set_ylabel(r"Post-Route $f_{\max}$ (MHz)", color=c_fmax, fontweight="bold")
    ax_a.set_ylim(0, 2240)
    ax_a2.set_ylim(0, 78)
    ax_a.tick_params(axis="y", colors=c_lut)
    ax_a2.tick_params(axis="y", colors=c_fmax)
    ax_a.grid(axis="y", linestyle="--", alpha=0.25, zorder=0)
    ax_a.spines["top"].set_visible(False)
    ax_a2.spines["top"].set_visible(False)
    ax_a.set_title("(a) 4 KB Post-Route Area vs. Routed $f_{\\max}$", pad=32)

    for bar, val in zip(bars_lut, luts):
        ax_a.text(
            bar.get_x() + bar.get_width() / 2,
            val + 30,
            f"{val}",
            ha="center",
            va="bottom",
            fontsize=8.1,
            fontweight="bold",
            color=c_lut,
            zorder=5,
        )

    for idx, (bar, val) in enumerate(zip(bars_fmax, fmax_routed)):
        ax_a2.text(
            bar.get_x() + bar.get_width() / 2,
            val + 1.2,
            f"{val:.2f}",
            ha="center",
            va="bottom",
            fontsize=8.1,
            fontweight="bold",
            color=c_fmax,
            zorder=5,
        )

    ax_a2.annotate(
        "WNS = -0.211 ns\n(88 setup fail)",
        xy=(3 + w_a / 2, 54.5),
        xytext=(3.28, 66.2),
        ha="center",
        fontsize=7.5,
        fontweight="bold",
        color="#922B21",
        bbox=dict(boxstyle="round,pad=0.22", fc="#FDEDEC", ec="#C0392B", lw=0.8),
        arrowprops=dict(arrowstyle="->", color="#C0392B", lw=1.0),
        zorder=6,
    )

    h1, l1 = ax_a.get_legend_handles_labels()
    h2, l2 = ax_a2.get_legend_handles_labels()
    ax_a.legend(
        h1 + h2,
        l1 + l2,
        loc="lower center",
        bbox_to_anchor=(0.5, 1.005),
        ncol=3,
        frameon=True,
        edgecolor="#CCCCCC",
        fontsize=7.3,
        columnspacing=0.8,
    )

    # Panel (b): SAIF-Annotated Dynamic Energy E_dyn Normalized to Baseline = 1.00
    workloads = ["sparse_stream", "crc32", "fusion", "c_ctrl_loop"]
    edyn_nj = {
        "baseline":     [2229.15, 1535.45, 31.93, 520.40],
        "power_opt":    [2674.64, 1891.44, 38.62, 642.54],
        "fusion_only":  [2181.55, 1829.30, 26.95, 550.47],
        "all_combined": [3070.46, 2607.38, 38.48, 795.75],
    }

    norm_data = {
        cfg: [edyn_nj[cfg][i] / edyn_nj["baseline"][i] for i in range(len(workloads))]
        for cfg in edyn_nj
    }

    x_b = np.arange(len(workloads))
    w_b = 0.19
    cfg_meta = [
        ("baseline", "baseline (0,0,0)", "#7F8C8D", "#2C3E50"),
        ("power_opt", "power_opt (1,1,0)", "#2E86C1", "#1B4F72"),
        ("fusion_only", "fusion_only (0,0,1)", "#1D7A52", "#0E4B28"),
        ("all_combined", "all_combined (1,1,1)", "#B86008", "#6E2C00"),
    ]

    ax_b.axhline(1.00, color="#34495E", linestyle="--", linewidth=1.1, zorder=2)

    offsets = [-1.5 * w_b, -0.5 * w_b, 0.5 * w_b, 1.5 * w_b]
    for off, (key, lbl, fc, ec) in zip(offsets, cfg_meta):
        vals = norm_data[key]
        bars = ax_b.bar(
            x_b + off,
            vals,
            w_b,
            color=fc,
            edgecolor=ec,
            linewidth=0.7,
            label=lbl,
            zorder=3,
        )
        for i, (bar, val) in enumerate(zip(bars, vals)):
            if key == "baseline":
                ax_b.text(
                    bar.get_x() + bar.get_width() / 2,
                    val + 0.025,
                    "1.00",
                    ha="center",
                    va="bottom",
                    fontsize=6.9,
                    color="#424949",
                    zorder=5,
                )
            else:
                ax_b.text(
                    bar.get_x() + bar.get_width() / 2,
                    val + 0.025,
                    f"{val:.2f}",
                    ha="center",
                    va="bottom",
                    fontsize=6.9,
                    fontweight="bold" if (key == "fusion_only" and val < 1.0) else "normal",
                    color="#0E4B28" if (key == "fusion_only" and val < 1.0) else C_TEXT,
                    zorder=5,
                )

    # Highlight fusion_only wins cleanly above bar labels (no crossing digits)
    ax_b.annotate(
        "-2.1% (0.98×)",
        xy=(0 + 0.5 * w_b, norm_data["fusion_only"][0] + 0.14),
        xytext=(0.12, 1.62),
        ha="center",
        fontsize=7.3,
        fontweight="bold",
        color="#0E4B28",
        bbox=dict(boxstyle="round,pad=0.18", fc="#E8F6EE", ec="#1D7A52", lw=0.75),
        arrowprops=dict(arrowstyle="->", color="#1D7A52", lw=0.95, connectionstyle="arc3,rad=0.15"),
        zorder=6,
    )
    ax_b.annotate(
        "-15.6% (0.84×)",
        xy=(2 + 0.5 * w_b, norm_data["fusion_only"][2] + 0.14),
        xytext=(2.10, 1.56),
        ha="center",
        fontsize=7.3,
        fontweight="bold",
        color="#0E4B28",
        bbox=dict(boxstyle="round,pad=0.18", fc="#E8F6EE", ec="#1D7A52", lw=0.75),
        arrowprops=dict(arrowstyle="->", color="#1D7A52", lw=0.95, connectionstyle="arc3,rad=-0.12"),
        zorder=6,
    )

    ax_b.set_xticks(x_b)
    ax_b.set_xticklabels(workloads, fontsize=8.5)
    ax_b.set_ylabel(r"Normalized SAIF $E_{\mathrm{dyn}}$ (Baseline = 1.00)", fontweight="bold")
    ax_b.set_ylim(0, 2.02)
    ax_b.grid(axis="y", linestyle="--", alpha=0.25, zorder=0)
    ax_b.spines["top"].set_visible(False)
    ax_b.spines["right"].set_visible(False)
    ax_b.set_title("(b) SAIF Dynamic Energy $E_{\\mathrm{dyn}} = P_{\\mathrm{dyn}} \\cdot T_{\\mathrm{exec}}$", pad=42)
    ax_b.legend(
        loc="lower center",
        bbox_to_anchor=(0.5, 1.005),
        ncol=2,
        frameon=True,
        edgecolor="#CCCCCC",
        fontsize=7.3,
        columnspacing=1.0,
    )

    fig.tight_layout()
    fig.savefig(out_path, dpi=300, bbox_inches="tight")
    plt.close(fig)


C_TEXT = "#1C2833"


def main() -> None:
    configure_style()
    fig_dir = Path(__file__).resolve().parent / "figures"
    fig_dir.mkdir(parents=True, exist_ok=True)

    bench_png = fig_dir / "benchmark_gains.png"
    impl_png = fig_dir / "post_route_ablation.png"

    plot_benchmark_gains(bench_png)
    plot_post_route_ablation(impl_png)
    print(f"Generated: {bench_png}")
    print(f"Generated: {impl_png}")


if __name__ == "__main__":
    main()
