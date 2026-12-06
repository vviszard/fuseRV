"""Generate 300-DPI IEEE-grade architectural and RTL micro-mechanism diagrams for FuseRV."""

from pathlib import Path
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as patches
from matplotlib.patches import FancyBboxPatch, Polygon


# Colorblind-friendly muted technical palette (white background, thin crisp borders)
C_BASE_FC = "#F6F8FA"
C_BASE_EC = "#2C3E50"

C_P1_FC = "#E8F1FA"   # Pillar 1: Silent Store Suppression (Blue)
C_P1_EC = "#1F5E9B"

C_P2_FC = "#E8F6EE"   # Pillar 2: Dynamic Narrow-Width ALU (Green)
C_P2_EC = "#1D7A52"

C_P3_FC = "#FEF3E6"   # Pillar 3: Macro-Op Fusion (Amber/Orange)
C_P3_EC = "#B86008"

C_CTRL_FC = "#F2F0F7" # Control Path
C_CTRL_EC = "#4A3F75"

C_CNT_FC = "#F4F6F7"
C_TEXT = "#1C2833"
C_WIRE = "#34495E"


def configure_style() -> None:
    plt.rcParams.update(
        {
            "font.family": "serif",
            "font.serif": ["Times New Roman", "DejaVu Serif"],
            "font.size": 8.5,
            "axes.titlesize": 10.5,
            "axes.titleweight": "bold",
            "savefig.dpi": 300,
            "figure.dpi": 300,
        }
    )


def draw_box(
    ax,
    x: float,
    y: float,
    w: float,
    h: float,
    title: str,
    subtitle: str = "",
    fc: str = C_BASE_FC,
    ec: str = C_BASE_EC,
    lw: float = 1.1,
    ls: str = "-",
    title_y: float | None = None,
    title_fs: float = 8.4,
    sub_fs: float = 7.1,
    zorder: int = 3,
) -> None:
    box = FancyBboxPatch(
        (x, y),
        w,
        h,
        boxstyle="round,pad=0.18,rounding_size=0.45",
        facecolor=fc,
        edgecolor=ec,
        linewidth=lw,
        linestyle=ls,
        zorder=zorder,
    )
    ax.add_patch(box)
    if subtitle:
        ty = title_y if title_y is not None else y + h * 0.68
        ax.text(
            x + w / 2,
            ty,
            title,
            ha="center",
            va="center",
            fontsize=title_fs,
            fontweight="bold",
            color=ec if ec != C_BASE_EC else C_TEXT,
            zorder=zorder + 1,
        )
        ax.text(
            x + w / 2,
            y + h * 0.31,
            subtitle,
            ha="center",
            va="center",
            fontsize=sub_fs,
            color="#2E4053",
            linespacing=1.15,
            zorder=zorder + 1,
        )
    else:
        ty = title_y if title_y is not None else y + h / 2
        ax.text(
            x + w / 2,
            ty,
            title,
            ha="center",
            va="center",
            fontsize=title_fs,
            fontweight="bold",
            color=ec if ec != C_BASE_EC else C_TEXT,
            zorder=zorder + 1,
        )


def draw_mux(
    ax,
    x: float,
    y: float,
    w: float,
    h: float,
    label: str,
    fc: str = "#EAEDED",
    ec: str = C_BASE_EC,
    tilt: float = 0.85,
    fs: float = 7.3,
    zorder: int = 3,
) -> None:
    pts = [
        (x, y),
        (x + w, y + tilt),
        (x + w, y + h - tilt),
        (x, y + h),
    ]
    poly = Polygon(pts, closed=True, facecolor=fc, edgecolor=ec, linewidth=1.05, zorder=zorder)
    ax.add_patch(poly)
    ax.text(
        x + w / 2,
        y + h / 2,
        label,
        ha="center",
        va="center",
        fontsize=fs,
        fontweight="bold",
        color=C_TEXT,
        zorder=zorder + 1,
    )


def arrow(
    ax,
    p1: tuple[float, float],
    p2: tuple[float, float],
    color: str = C_WIRE,
    lw: float = 1.05,
    ls: str = "-",
    zorder: int = 2,
    head: bool = True,
) -> None:
    style = "-|>" if head else "-"
    arr = patches.FancyArrowPatch(
        p1,
        p2,
        arrowstyle=style,
        mutation_scale=9.5 if head else 1,
        linewidth=lw,
        linestyle=ls,
        color=color,
        shrinkA=0,
        shrinkB=0,
        zorder=zorder,
    )
    ax.add_patch(arr)


def wire_poly(
    ax,
    pts: list[tuple[float, float]],
    color: str = C_WIRE,
    lw: float = 1.05,
    ls: str = "-",
    end_arrow: bool = True,
    zorder: int = 2,
) -> None:
    for i in range(len(pts) - 1):
        is_last = i == len(pts) - 2
        arrow(ax, pts[i], pts[i + 1], color=color, lw=lw, ls=ls, zorder=zorder, head=(end_arrow and is_last))


def junction(ax, x: float, y: float, color: str = C_WIRE, size: float = 14) -> None:
    ax.scatter([x], [y], s=size, color=color, zorder=5)


def pill_label(
    ax,
    x: float,
    y: float,
    text: str,
    color: str = C_TEXT,
    fc: str = "white",
    fs: float = 6.9,
    bold: bool = False,
    ha: str = "center",
    va: str = "center",
    zorder: int = 6,
) -> None:
    ax.text(
        x,
        y,
        text,
        ha=ha,
        va=va,
        fontsize=fs,
        fontweight="bold" if bold else "normal",
        color=color,
        bbox=dict(boxstyle="square,pad=0.10", fc=fc, ec="none", alpha=0.92),
        zorder=zorder,
    )


def build_architecture_diagram(out_path: Path) -> None:
    fig, ax = plt.subplots(figsize=(12.4, 5.4))
    ax.set_xlim(-2.6, 122.4)
    ax.set_ylim(0, 54)
    ax.axis("off")

    # Title + Color Legend
    ax.text(
        60.0,
        52.3,
        "FuseRV Single-Cycle CP/DP Microarchitecture (4 KB Parameterized Core + 3-Pillar Optimizations)",
        ha="center",
        va="center",
        fontsize=11.4,
        fontweight="bold",
        color=C_TEXT,
    )

    legend_items = [
        patches.Patch(facecolor=C_BASE_FC, edgecolor=C_BASE_EC, label="Base RV32I Datapath"),
        patches.Patch(facecolor=C_CTRL_FC, edgecolor=C_CTRL_EC, label="Control Unit (CP)"),
        patches.Patch(facecolor=C_P1_FC, edgecolor=C_P1_EC, label="Pillar 1: Silent Store Suppression"),
        patches.Patch(facecolor=C_P2_FC, edgecolor=C_P2_EC, label="Pillar 2: Narrow-Width ALU Gating"),
        patches.Patch(facecolor=C_P3_FC, edgecolor=C_P3_EC, label="Pillar 3: Macro-Op Fusion"),
    ]
    ax.legend(
        handles=legend_items,
        loc="upper center",
        bbox_to_anchor=(0.5, 0.955),
        ncol=5,
        frameon=True,
        edgecolor="#D0D7DE",
        facecolor="#FFFFFF",
        fontsize=7.6,
        handlelength=1.4,
        columnspacing=1.1,
    )

    # 1. Next-PC Mux & PC Register & PC Adders
    draw_mux(ax, 2.2, 16.2, 5.4, 13.4, "", fc="#EBF0F5")
    ax.text(6.0, 22.9, "Next\nPC\nMux", ha="center", va="center", fontsize=7.2, fontweight="bold", color=C_TEXT, zorder=4)
    ax.text(2.55, 27.6, "PC+4", fontsize=6.0, ha="left", va="center", color=C_WIRE, zorder=4)
    ax.text(2.55, 24.4, "br/jmp", fontsize=6.0, ha="left", va="center", color=C_WIRE, zorder=4)
    ax.text(2.55, 21.4, "jalr", fontsize=6.0, ha="left", va="center", color=C_WIRE, zorder=4)
    ax.text(2.55, 18.2, "PC+8", fontsize=6.0, ha="left", va="center", fontweight="bold", color=C_P3_EC, zorder=4)

    draw_box(ax, 9.8, 19.2, 7.6, 7.6, "pc_reg", "32-bit PC\nen = !halt_flag", fc=C_BASE_FC, ec=C_BASE_EC)
    draw_box(ax, 9.8, 31.2, 7.6, 4.3, "+ 4", "pc_plus_4", fc=C_BASE_FC, ec=C_BASE_EC, title_y=33.8, title_fs=8.0)
    draw_box(
        ax,
        9.8,
        37.6,
        7.6,
        4.5,
        "+ 8",
        "pc_plus_8",
        fc=C_P3_FC,
        ec=C_P3_EC,
        lw=1.2,
        title_y=40.3,
        title_fs=8.0,
    )

    # 2. Dual-Port IMEM (keep outer caption cleanly above inner Dual Read sub-box)
    draw_box(
        ax,
        20.6,
        15.6,
        12.6,
        14.2,
        "imem",
        "",
        fc=C_BASE_FC,
        ec=C_BASE_EC,
        title_y=28.0,
    )
    ax.text(26.9, 25.0, "1024 x 32 (4 KB)\npc[ADDR_W+1:2]", ha="center", va="center", fontsize=7.0, color="#2E4053", linespacing=1.15, zorder=4)
    draw_box(
        ax,
        21.5,
        16.5,
        10.8,
        5.0,
        "Dual Read (instr1)",
        "mem[addr+1], NOP@last",
        fc=C_P3_FC,
        ec=C_P3_EC,
        lw=1.0,
        ls="--",
        title_y=19.9,
        title_fs=7.1,
        sub_fs=6.3,
    )

    # 3. Control Unit (with Pillar 3 Fusion Detector embedded)
    draw_box(
        ax,
        38.0,
        33.4,
        28.0,
        10.6,
        "control_unit (Control Path)",
        "",
        fc=C_CTRL_FC,
        ec=C_CTRL_EC,
        lw=1.2,
        title_y=42.4,
        title_fs=8.6,
    )
    ax.text(
        44.5,
        37.4,
        "Main & ALU Decoder\n31 RV32I Ops + Branch Cond.\nreg_write, mem_write, alu_ctrl,\nimm_src, alu_src_a/b, result_src",
        ha="center",
        va="center",
        fontsize=6.8,
        color="#2C254A",
        linespacing=1.22,
        zorder=4,
    )
    draw_box(
        ax,
        52.4,
        34.2,
        12.8,
        6.5,
        "Macro-Op Fusion Det.",
        "LUI+ADDI | ADD+LW\nfused_op -> pc_src=PC+8",
        fc=C_P3_FC,
        ec=C_P3_EC,
        lw=1.1,
        title_y=39.0,
        title_fs=7.3,
        sub_fs=6.5,
        zorder=4,
    )

    # 4. Register File, Imm Gen, Branch Comp, Target Adder
    draw_box(
        ax,
        38.5,
        18.2,
        12.5,
        11.0,
        "regfile",
        "32 x 32 Registers\n2R async / 1W sync\nx0 hardwired 0",
        fc=C_BASE_FC,
        ec=C_BASE_EC,
        title_y=27.2,
    )
    draw_box(
        ax,
        38.5,
        8.6,
        10.2,
        6.2,
        "imm_gen",
        "I / S / B / U / J\nextension",
        fc=C_BASE_FC,
        ec=C_BASE_EC,
        title_y=13.2,
        title_fs=8.0,
        sub_fs=6.8,
    )
    draw_box(
        ax,
        50.6,
        8.6,
        9.4,
        5.2,
        "imm1_ext_i",
        "instr1[31:20] ext",
        fc=C_P3_FC,
        ec=C_P3_EC,
        lw=1.05,
        title_y=12.3,
        title_fs=7.4,
        sub_fs=6.5,
    )
    draw_box(
        ax,
        22.0,
        5.8,
        10.8,
        4.6,
        "pc_target",
        "pc + imm_ext",
        fc=C_BASE_FC,
        ec=C_BASE_EC,
        title_y=8.9,
        title_fs=7.7,
        sub_fs=6.7,
    )
    draw_box(
        ax,
        54.6,
        26.8,
        10.6,
        4.6,
        "branch_comp",
        "br_eq / br_lt / br_ltu",
        fc=C_BASE_FC,
        ec=C_BASE_EC,
        title_y=29.9,
        title_fs=7.8,
        sub_fs=6.6,
    )

    # 5. ALU Operand Muxes & ALU (with Pillar 2 Green Highlight)
    draw_mux(ax, 61.5, 20.6, 3.6, 5.2, "A\nMux", fc=C_P3_FC, ec=C_P3_EC, tilt=0.5, fs=6.8)
    draw_mux(ax, 61.5, 13.6, 3.6, 5.4, "B\nMux", fc=C_P3_FC, ec=C_P3_EC, tilt=0.5, fs=6.8)

    draw_box(
        ax,
        68.2,
        13.8,
        14.6,
        14.8,
        "alu",
        "",
        fc=C_BASE_FC,
        ec=C_BASE_EC,
        title_y=26.9,
    )
    ax.text(75.5, 24.4, "10 RV32I Ops + zero", ha="center", va="center", fontsize=7.0, color="#2E4053", zorder=4)
    draw_box(
        ax,
        69.0,
        14.6,
        13.0,
        7.8,
        "Narrow-Width Gating",
        "16b N(a)&N(b) Check\n[31:16] Zero-Mask + ovf16\nnarrow_op_hit",
        fc=C_P2_FC,
        ec=C_P2_EC,
        lw=1.15,
        title_y=20.9,
        title_fs=7.1,
        sub_fs=6.25,
    )

    # 6. Data Memory (with Pillar 1 Blue Highlight)
    draw_box(
        ax,
        86.4,
        13.8,
        16.2,
        15.8,
        "dmem",
        "",
        fc=C_BASE_FC,
        ec=C_BASE_EC,
        title_y=27.9,
    )
    ax.text(94.5, 25.1, "1024 x 32 (4 KB DistRAM)\naddr[ADDR_W+1:2]", ha="center", va="center", fontsize=6.9, color="#2E4053", linespacing=1.15, zorder=4)
    draw_box(
        ax,
        87.3,
        14.6,
        14.4,
        8.2,
        "Silent Store Suppress.",
        "read_data == write_data\n& addr != 0x0000_00FC\neff_we=0, silent_store_hit",
        fc=C_P1_FC,
        ec=C_P1_EC,
        lw=1.15,
        title_y=21.2,
        title_fs=7.1,
        sub_fs=6.25,
    )

    # 7. Writeback Mux
    draw_mux(ax, 106.8, 15.6, 5.4, 11.4, "", fc="#EBF0F5")
    ax.text(110.5, 21.3, "WB\nMux", ha="center", va="center", fontsize=7.2, fontweight="bold", color=C_TEXT, zorder=4)
    ax.text(107.1, 24.4, "alu", fontsize=6.0, ha="left", va="center", color=C_WIRE, zorder=4)
    ax.text(107.1, 21.8, "mem", fontsize=6.0, ha="left", va="center", color=C_WIRE, zorder=4)
    ax.text(107.1, 19.2, "pc+4", fontsize=6.0, ha="left", va="center", color=C_WIRE, zorder=4)
    ax.text(107.1, 16.8, "imm", fontsize=6.0, ha="left", va="center", fontweight="bold", color=C_WIRE, zorder=4)

    # 8. Halt Latch & Performance Counters Strip
    draw_box(
        ax,
        68.2,
        3.2,
        17.6,
        7.4,
        "Halt Sentinel Monitor",
        "dmem_we & addr==0x00FC\n& wdata==1 -> halt_flag",
        fc=C_CNT_FC,
        ec=C_BASE_EC,
        title_y=9.0,
        title_fs=7.7,
        sub_fs=6.6,
    )
    draw_box(
        ax,
        87.4,
        3.2,
        32.2,
        7.4,
        "Hardware Performance Counters (32-bit)",
        "",
        fc=C_CNT_FC,
        ec=C_BASE_EC,
        title_y=9.1,
        title_fs=7.8,
    )
    ax.text(90.8, 5.4, "cnt_cycles", ha="center", va="center", fontsize=6.7, color=C_TEXT,
            bbox=dict(boxstyle="round,pad=0.16", fc="white", ec=C_BASE_EC, lw=0.7), zorder=5)
    ax.text(98.2, 5.4, "cnt_silent_stores", ha="center", va="center", fontsize=6.6, fontweight="bold", color=C_P1_EC,
            bbox=dict(boxstyle="round,pad=0.16", fc=C_P1_FC, ec=C_P1_EC, lw=0.8), zorder=5)
    ax.text(106.8, 5.4, "cnt_narrow_ops", ha="center", va="center", fontsize=6.6, fontweight="bold", color=C_P2_EC,
            bbox=dict(boxstyle="round,pad=0.16", fc=C_P2_FC, ec=C_P2_EC, lw=0.8), zorder=5)
    ax.text(115.0, 5.4, "cnt_fused_ops", ha="center", va="center", fontsize=6.6, fontweight="bold", color=C_P3_EC,
            bbox=dict(boxstyle="round,pad=0.16", fc=C_P3_FC, ec=C_P3_EC, lw=0.8), zorder=5)

    # --- Wiring ---
    # Next PC -> pc_reg -> imem / +4 / +8 / pc_target
    arrow(ax, (7.6, 23.0), (9.8, 23.0))
    wire_poly(ax, [(17.4, 23.0), (20.6, 23.0)])
    junction(ax, 18.8, 23.0)
    wire_poly(ax, [(18.8, 23.0), (18.8, 33.4), (17.4, 33.4)], end_arrow=True)
    wire_poly(ax, [(18.8, 33.4), (18.8, 39.8), (17.4, 39.8)], color=C_P3_EC, end_arrow=True)
    junction(ax, 18.8, 33.4)
    # PC+4 & PC+8 feedback to Next PC Mux
    wire_poly(ax, [(9.8, 33.4), (-0.3, 33.4), (-0.3, 27.6), (2.2, 27.6)])
    wire_poly(ax, [(9.8, 39.8), (-1.4, 39.8), (-1.4, 18.2), (2.2, 18.2)], color=C_P3_EC, lw=1.1)
    pill_label(ax, 18.8, 25.4, "pc", fs=6.8, bold=True)

    # PC -> pc_target adder
    wire_poly(ax, [(18.8, 23.0), (18.8, 8.8), (22.0, 8.8)])
    # pc_target -> Next PC Mux
    wire_poly(ax, [(22.0, 7.6), (0.4, 7.6), (0.4, 24.4), (2.2, 24.4)])

    # IMEM instr0 -> control_unit, regfile, imm_gen
    wire_poly(ax, [(33.2, 25.8), (35.4, 25.8), (35.4, 37.6), (38.0, 37.6)])
    junction(ax, 35.4, 25.8)
    wire_poly(ax, [(35.4, 25.8), (38.5, 25.8)])
    wire_poly(ax, [(35.4, 25.8), (35.4, 12.2), (38.5, 12.2)])
    pill_label(ax, 35.4, 29.8, "instr0", fs=6.8, bold=True)

    # IMEM instr1 [Amber] -> control_unit Fusion Detector & imm1_ext_i
    wire_poly(ax, [(33.2, 19.0), (36.8, 19.0), (36.8, 35.6), (52.4, 35.6)], color=C_P3_EC, lw=1.1)
    junction(ax, 36.8, 19.0, color=C_P3_EC)
    wire_poly(ax, [(36.8, 19.0), (36.8, 7.1), (55.3, 7.1), (55.3, 8.6)], color=C_P3_EC, lw=1.05)
    pill_label(ax, 36.8, 22.8, "instr1", color=C_P3_EC, fc="#FFF9F2", fs=6.7, bold=True)

    # Regfile -> branch_comp, ALU A/B muxes, dmem write_data
    wire_poly(ax, [(51.0, 26.2), (52.6, 26.2), (52.6, 29.8), (54.6, 29.8)])
    junction(ax, 52.6, 26.2)
    wire_poly(ax, [(52.6, 26.2), (59.0, 26.2), (59.0, 24.6), (61.5, 24.6)])
    pill_label(ax, 56.5, 25.2, "rs1_data", fs=6.5)

    wire_poly(ax, [(51.0, 20.6), (53.2, 20.6), (53.2, 28.0), (54.6, 28.0)])
    junction(ax, 53.2, 20.6)
    wire_poly(ax, [(53.2, 20.6), (59.0, 20.6), (59.0, 17.6), (61.5, 17.6)])
    # rs2_data -> dmem write_data (route neatly above ALU)
    junction(ax, 59.0, 20.6)
    wire_poly(ax, [(59.0, 20.6), (59.0, 31.2), (84.6, 31.2), (84.6, 24.6), (86.4, 24.6)])
    pill_label(ax, 75.5, 31.2, "write_data (rs2_data)", fs=6.7)

    # branch_comp -> control_unit
    wire_poly(ax, [(59.9, 31.4), (59.9, 33.4)], color=C_CTRL_EC)

    # imm_gen -> pc_target & A/B muxes & WB mux
    wire_poly(ax, [(48.7, 11.4), (49.7, 11.4), (49.7, 7.2), (32.8, 7.2)])
    junction(ax, 49.7, 11.4)
    wire_poly(ax, [(49.7, 11.4), (49.7, 15.8), (61.5, 15.8)])
    # imm_ext -> ALU A Mux (LUI+ADDI fusion) [Amber]
    wire_poly(ax, [(49.7, 15.8), (58.2, 15.8), (58.2, 22.0), (61.5, 22.0)], color=C_P3_EC, lw=1.0)
    # imm1_ext_i -> ALU B Mux [Amber]
    wire_poly(ax, [(60.0, 11.2), (60.6, 11.2), (60.6, 14.5), (61.5, 14.5)], color=C_P3_EC, lw=1.05)

    # Muxes -> ALU
    wire_poly(ax, [(65.1, 23.2), (68.2, 23.2)])
    wire_poly(ax, [(65.1, 16.3), (68.2, 16.3)])

    # ALU -> DMEM addr, WB mux, jalr_target, Halt monitor
    wire_poly(ax, [(82.8, 22.8), (86.4, 22.8)])
    junction(ax, 84.6, 22.8)
    # alu_result -> WB mux & jalr & halt
    wire_poly(ax, [(84.6, 22.8), (84.6, 12.7), (104.8, 12.7), (104.8, 24.4), (106.8, 24.4)])
    wire_poly(ax, [(84.6, 12.7), (76.0, 12.7), (76.0, 10.6)])
    # jalr_target back to Next PC mux
    wire_poly(ax, [(84.6, 12.7), (84.6, 1.5), (1.1, 1.5), (1.1, 21.4), (2.2, 21.4)], ls=":", color="#5D6D7E")
    pill_label(ax, 92.8, 12.7, "alu_result", fs=6.7, bold=True)

    # DMEM -> WB mux
    wire_poly(ax, [(102.6, 21.8), (106.8, 21.8)])
    pill_label(ax, 104.2, 20.6, "rdata", fs=6.0)

    # WB mux -> regfile rd_data feedback loop along bottom channel
    wire_poly(ax, [(112.2, 21.3), (120.8, 21.3), (120.8, 0.7), (37.6, 0.7), (37.6, 21.6), (38.5, 21.6)], lw=1.1)
    pill_label(ax, 66.5, 0.7, "writeback_data (rd_data)", fs=6.9, bold=True)

    # Control signals & pillar hit lines to counters
    wire_poly(ax, [(65.2, 37.4), (67.2, 37.4), (67.2, 46.0), (4.9, 46.0), (4.9, 29.0)], color=C_CTRL_EC, lw=0.95, ls="--")
    pill_label(ax, 34.0, 46.0, "pc_src (PC+4 / Target / JALR / PC+8)", color=C_CTRL_EC, fs=6.7)
    wire_poly(ax, [(59.0, 34.2), (59.0, 32.5), (115.0, 32.5), (115.0, 10.6)], color=C_P3_EC, lw=1.0, ls="--")
    pill_label(ax, 115.0, 28.8, "fused_op", color=C_P3_EC, fc="#FFF9F2", fs=6.5, bold=True)
    wire_poly(ax, [(74.0, 13.8), (74.0, 11.7), (106.8, 11.7), (106.8, 10.6)], color=C_P2_EC, lw=1.0, ls="--")
    wire_poly(ax, [(98.2, 13.8), (98.2, 10.6)], color=C_P1_EC, lw=1.0, ls="--")

    fig.tight_layout(pad=0.3)
    fig.savefig(out_path, dpi=300, bbox_inches="tight")
    plt.close(fig)


def build_pillar_mechanisms(out_path: Path) -> None:
    fig, axes = plt.subplots(1, 3, figsize=(12.2, 4.1))
    fig.subplots_adjust(wspace=0.14)

    # ---------------------------------------------------------
    # Panel (a): Silent Store Suppression (rtl/dmem.sv)
    # ---------------------------------------------------------
    ax = axes[0]
    ax.set_xlim(0, 40)
    ax.set_ylim(0, 34)
    ax.axis("off")
    ax.set_title("(a) Pillar 1: Silent Store Suppression", color=C_P1_EC, pad=6)

    draw_box(ax, 1.5, 22.5, 14.5, 7.5, "dmem Array", "1024x32 DistRAM\nAsync Read: mem[addr]", fc=C_BASE_FC, ec=C_BASE_EC, title_y=28.0, title_fs=8.0, sub_fs=6.7)
    draw_box(ax, 1.5, 11.5, 11.5, 5.2, "write_data", "rs2_data [31:0]", fc=C_BASE_FC, ec=C_BASE_EC, title_y=15.0, title_fs=7.6, sub_fs=6.5)
    draw_box(ax, 1.5, 2.5, 13.5, 5.2, "Sentinel Check", "addr != 0x0000_00FC", fc=C_P1_FC, ec=C_P1_EC, title_y=6.0, title_fs=7.4, sub_fs=6.5)

    draw_box(ax, 19.5, 15.0, 9.5, 6.4, "32b EQ (==)", "read_data ==\nwrite_data", fc=C_P1_FC, ec=C_P1_EC, title_y=19.7, title_fs=7.6, sub_fs=6.6)
    draw_box(ax, 19.5, 4.5, 9.5, 6.2, "Suppress Gate", "EN_SS & mem_write\n& eq & !sentinel", fc=C_P1_FC, ec=C_P1_EC, title_y=9.1, title_fs=7.3, sub_fs=6.3)

    draw_box(ax, 31.2, 23.2, 7.6, 5.8, "eff_we", "mem_write &\n!silent_hit", fc=C_P1_FC, ec=C_P1_EC, title_y=27.2, title_fs=7.6, sub_fs=6.5)
    draw_box(ax, 31.2, 13.5, 7.6, 5.0, "RAMS64E", "WE <- eff_we\n(posedge clk)", fc="#EAF2FA", ec=C_P1_EC, title_y=16.9, title_fs=7.4, sub_fs=6.3)
    draw_box(ax, 31.2, 3.0, 7.6, 4.8, "Counter", "silent_store_hit\n-> cnt++", fc=C_P1_FC, ec=C_P1_EC, title_y=6.3, title_fs=7.4, sub_fs=6.3)

    wire_poly(ax, [(16.0, 26.2), (18.0, 26.2), (18.0, 19.4), (19.5, 19.4)], color=C_P1_EC)
    pill_label(ax, 17.5, 22.8, "read_data", color=C_P1_EC, fs=6.1)
    wire_poly(ax, [(13.0, 14.1), (18.0, 14.1), (18.0, 16.6), (19.5, 16.6)], color=C_WIRE)
    wire_poly(ax, [(15.0, 5.1), (19.5, 5.1)], color=C_P1_EC)
    wire_poly(ax, [(24.2, 15.0), (24.2, 10.7)], color=C_P1_EC)
    wire_poly(ax, [(29.0, 7.6), (30.2, 7.6), (30.2, 25.4), (31.2, 25.4)], color=C_P1_EC)
    junction(ax, 30.2, 7.6, color=C_P1_EC)
    wire_poly(ax, [(30.2, 7.6), (30.2, 5.4), (31.2, 5.4)], color=C_P1_EC)
    wire_poly(ax, [(35.0, 23.2), (35.0, 18.5)], color=C_P1_EC)
    ax.text(19.5, 31.4, "addr[11:2]", fontsize=6.6, ha="left", color=C_WIRE)
    wire_poly(ax, [(19.5, 30.4), (8.5, 30.4), (8.5, 30.0)], color=C_WIRE)

    # ---------------------------------------------------------
    # Panel (b): Dynamic Narrow-Width Gating (rtl/alu.sv)
    # ---------------------------------------------------------
    ax = axes[1]
    ax.set_xlim(0, 40)
    ax.set_ylim(0, 34)
    ax.axis("off")
    ax.set_title("(b) Pillar 2: Narrow-Width ALU Gating", color=C_P2_EC, pad=6)

    draw_box(ax, 1.0, 23.5, 12.0, 6.5, "16b Narrow Detect", "N(x): x[31:16]=={16{x[15]}}\n& op in {ADD..XOR}", fc=C_P2_FC, ec=C_P2_EC, title_y=28.3, title_fs=7.2, sub_fs=6.2)
    draw_box(ax, 1.0, 14.0, 12.0, 6.2, "a[31:0], b[31:0]", "Upper [31:16] & Lower [15:0]", fc=C_BASE_FC, ec=C_BASE_EC, title_y=18.3, title_fs=7.3, sub_fs=6.3)

    draw_box(ax, 15.8, 22.8, 11.4, 6.8, "Upper Slice Gate", "narrow_mode ? 16'h0000\n: in[31:16] (Zero Toggle)", fc=C_P2_FC, ec=C_P2_EC, title_y=27.9, title_fs=7.3, sub_fs=6.3)
    draw_box(ax, 15.8, 12.4, 11.4, 7.6, "Lower 16b Core", "res17 = {a[15],a16}±{b[15],b16}\nlo16 = AND / OR / XOR", fc=C_BASE_FC, ec=C_BASE_EC, title_y=18.2, title_fs=7.3, sub_fs=6.2)
    draw_box(ax, 15.8, 2.5, 11.4, 6.8, "Overflow Check", "ovf16 = res17[16] != res17[15]\nFallback: 32b exact in 1 cyc", fc=C_P2_FC, ec=C_P2_EC, title_y=7.6, title_fs=7.3, sub_fs=6.2)

    draw_box(ax, 29.6, 15.6, 9.4, 8.2, "Sign-Ext Mux", "!ovf16: {16{r15}}, r16\novf16: {15{r16}}, r17\n-> result[31:0]", fc=C_P2_FC, ec=C_P2_EC, title_y=21.9, title_fs=7.3, sub_fs=6.2)
    draw_box(ax, 29.6, 4.0, 9.4, 6.2, "Hit Output", "narrow_op_hit =\nnarrow_mode & !ovf16", fc=C_P2_FC, ec=C_P2_EC, title_y=8.4, title_fs=7.2, sub_fs=6.2)

    wire_poly(ax, [(13.0, 26.7), (15.8, 26.7)], color=C_P2_EC)
    pill_label(ax, 14.3, 28.4, "narrow\nmode", color=C_P2_EC, fs=5.8)
    wire_poly(ax, [(7.0, 20.2), (7.0, 23.5)], color=C_WIRE)
    wire_poly(ax, [(13.0, 17.8), (15.8, 17.8)], color=C_WIRE)
    wire_poly(ax, [(13.0, 19.0), (14.4, 19.0), (14.4, 24.4), (15.8, 24.4)], color=C_WIRE)
    wire_poly(ax, [(21.5, 12.4), (21.5, 9.3)], color=C_P2_EC)
    wire_poly(ax, [(27.2, 16.2), (28.3, 16.2), (28.3, 19.8), (29.6, 19.8)], color=C_WIRE)
    wire_poly(ax, [(27.2, 6.4), (29.6, 6.4)], color=C_P2_EC)
    wire_poly(ax, [(28.3, 6.4), (28.3, 17.6), (29.6, 17.6)], color=C_P2_EC)
    junction(ax, 28.3, 6.4, color=C_P2_EC)

    # ---------------------------------------------------------
    # Panel (c): Macro-Op Fusion (rtl/imem.sv + control_unit.sv)
    # ---------------------------------------------------------
    ax = axes[2]
    ax.set_xlim(0, 40)
    ax.set_ylim(0, 34)
    ax.axis("off")
    ax.set_title("(c) Pillar 3: Macro-Op Fusion (1-Cycle)", color=C_P3_EC, pad=6)

    draw_box(ax, 1.0, 22.8, 13.0, 7.2, "Dual-Word Fetch", "instr0 = mem[pc]\ninstr1 = is_last ? NOP\n       : mem[pc+4]", fc=C_P3_FC, ec=C_P3_EC, title_y=28.3, title_fs=7.4, sub_fs=6.2)
    draw_box(ax, 1.0, 11.4, 13.0, 7.6, "Dependence Guard", "EN_FUSION & !is_last_word\nrd0 != x0 & rd0 == rd1\nrs1_1 == rd0", fc=C_P3_FC, ec=C_P3_EC, title_y=17.4, title_fs=7.2, sub_fs=6.2)

    draw_box(ax, 16.8, 21.8, 12.0, 7.6, "Pair 1: LUI + ADDI", "alu_a = imm_ext\nalu_b = imm1_ext_i\n-> WB_ALU (rd0)", fc=C_P3_FC, ec=C_P3_EC, title_y=27.7, title_fs=7.3, sub_fs=6.2)
    draw_box(ax, 16.8, 11.4, 12.0, 7.6, "Pair 2: ADD + LW", "imm12_1 == 0\nalu computes rs1_0+rs2_0\ndmem -> WB_MEM (rd0)", fc=C_P3_FC, ec=C_P3_EC, title_y=17.4, title_fs=7.3, sub_fs=6.1)

    draw_box(ax, 16.8, 2.4, 12.0, 5.8, "Fusion Retire Action", "fused_op = 1, cnt_fused++\npc_src = PC+8", fc="#FDF0DF", ec=C_P3_EC, lw=1.2, title_y=6.6, title_fs=7.3, sub_fs=6.3)
    draw_box(ax, 30.8, 11.4, 8.2, 16.8, "Single\nWriteback\n+ PC+8\n\n1 Cycle\nRetires\n2 Ops", "", fc=C_P3_FC, ec=C_P3_EC, title_y=19.8, title_fs=7.6)

    wire_poly(ax, [(7.5, 22.8), (7.5, 19.0)], color=C_P3_EC)
    wire_poly(ax, [(14.0, 26.2), (16.8, 26.2)], color=C_P3_EC)
    wire_poly(ax, [(14.0, 15.2), (16.8, 15.2)], color=C_P3_EC)
    wire_poly(ax, [(14.0, 17.0), (15.4, 17.0), (15.4, 24.0), (16.8, 24.0)], color=C_P3_EC)
    junction(ax, 15.4, 17.0, color=C_P3_EC)
    wire_poly(ax, [(28.8, 25.0), (30.8, 25.0)], color=C_P3_EC)
    wire_poly(ax, [(28.8, 15.2), (30.8, 15.2)], color=C_P3_EC)
    wire_poly(ax, [(22.8, 11.4), (22.8, 8.2)], color=C_P3_EC)
    wire_poly(ax, [(28.8, 5.3), (34.9, 5.3), (34.9, 11.4)], color=C_P3_EC)

    fig.tight_layout(pad=0.35)
    fig.savefig(out_path, dpi=300, bbox_inches="tight")
    plt.close(fig)


def main() -> None:
    configure_style()
    fig_dir = Path(__file__).resolve().parent / "figures"
    fig_dir.mkdir(parents=True, exist_ok=True)

    arch_png = fig_dir / "fuserv_architecture.png"
    mech_png = fig_dir / "pillar_mechanisms.png"

    build_architecture_diagram(arch_png)
    build_pillar_mechanisms(mech_png)
    print(f"Generated: {arch_png}")
    print(f"Generated: {mech_png}")


if __name__ == "__main__":
    main()
