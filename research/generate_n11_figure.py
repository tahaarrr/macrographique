"""Generate publication-grade multi-sample compliance & geometry figure for n=11 real SAWH specimens."""

from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.gridspec as gridspec
from scipy import stats

ROOT = Path(__file__).resolve().parent
CSV_PATH = ROOT / "dataset_11_tubes_anon.csv"
FIG_DIR = ROOT / "overleaf_paper" / "figures"
FIG_DIR.mkdir(parents=True, exist_ok=True)

# Clean academic styling
plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "font.size": 8.8,
    "axes.titlesize": 9.8,
    "axes.titleweight": "bold",
    "axes.labelsize": 8.8,
    "axes.edgecolor": "#94A3B8",
    "axes.linewidth": 0.8,
    "xtick.color": "#334155",
    "ytick.color": "#334155",
    "text.color": "#0F172A",
    "legend.frameon": True,
    "legend.facecolor": "#FFFFFF",
    "legend.edgecolor": "#CBD5E1",
    "legend.fontsize": 7.8,
    "savefig.bbox": "tight",
    "savefig.pad_inches": 0.08,
})

C_EXT = "#0E7490"     # deep cyan / teal
C_INT = "#D97706"     # warm amber
C_DES = "#7C3AED"     # violet
C_INTP = "#0F766E"    # emerald-teal
C_LIM_BEAD = "#B91C1C"
C_LIM_DES = "#6D28D9"
C_GRID = "#E2E8F0"

def main():
    df = pd.read_csv(CSV_PATH)
    n = len(df)
    x = np.arange(n)
    labels = df["sample_id"].tolist()

    fig = plt.figure(figsize=(8.8, 6.0), dpi=300)
    gs = gridspec.GridSpec(2, 2, height_ratios=[1.18, 1.0], hspace=0.44, wspace=0.33)

    # ---- Panel (a): All 11 specimens vs API 5L limits ----
    ax1 = fig.add_subplot(gs[0, :])
    w = 0.255
    b1 = ax1.bar(x - w, df["surep_ext_mm"], width=w, color=C_EXT, edgecolor="white", linewidth=0.5, label=r"$s_{\mathrm{EXT}}$")
    b2 = ax1.bar(x, df["surep_int_mm"], width=w, color=C_INT, edgecolor="white", linewidth=0.5, label=r"$s_{\mathrm{INT}}$")
    b3 = ax1.bar(x + w, df["desaxage_mm"], width=w, color=C_DES, edgecolor="white", linewidth=0.5, label=r"$d$ ($M_1$–$M_2$)")

    ax1.axhline(3.50, color=C_LIM_BEAD, linestyle="--", linewidth=1.25, label=r"Table 16 max ($s \leq 3.50$ mm)")
    ax1.axhline(3.00, color=C_LIM_DES, linestyle=":", linewidth=1.35, label=r"§ 9.13.3 max ($d \leq 3.00$ mm)")

    ax1.set_xticks(x)
    ax1.set_xticklabels(labels, fontsize=8.5, fontweight="bold")
    ax1.set_ylabel("Measured value (mm)")
    ax1.set_ylim(0, 4.45)
    ax1.set_xlim(-0.58, n - 0.42)
    ax1.yaxis.grid(True, color=C_GRID, linewidth=0.6)
    ax1.set_axisbelow(True)
    ax1.spines["top"].set_visible(False)
    ax1.spines["right"].set_visible(False)
    ax1.set_title("(a) API 5L compliance margins across all 11 real SAWH specimens ($t_{\\mathrm{nom}} = 9.25$ mm, all PASS)", loc="left", pad=8)

    # Compact legend cleanly above the 3.50 mm limit line
    ax1.legend(loc="upper center", bbox_to_anchor=(0.5, 0.995), ncol=5, columnspacing=1.1, handletextpad=0.45, fontsize=7.4, frameon=True)

    # Subtle margin annotation for S11 peak misalignment & S01 peak EXT reinforcement
    idx_s01 = labels.index("S01")
    idx_s11 = labels.index("S11")
    ax1.text(idx_s01 - w, df.loc[idx_s01, "surep_ext_mm"] + 0.08, "1.95", ha="center", va="bottom", fontsize=6.6, color=C_EXT, fontweight="bold")
    ax1.text(idx_s11 + w, df.loc[idx_s11, "desaxage_mm"] + 0.08, "1.87", ha="center", va="bottom", fontsize=6.6, color=C_DES, fontweight="bold")

    # ---- Panel (b): Penetration EXT vs INT + Vertical Interpenetration ----
    ax2 = fig.add_subplot(gs[1, 0])
    data_b = [df["penetration_ext_mm"], df["penetration_int_mm"], df["interpenetration_mm"]]
    colors_b = [C_EXT, C_INT, C_INTP]
    pos_b = [1, 2, 3.15]

    bp = ax2.boxplot(
        data_b, positions=pos_b, widths=0.52, patch_artist=True,
        showfliers=False,
        medianprops=dict(color="#0F172A", linewidth=1.4),
        whiskerprops=dict(color="#475569", linewidth=1.0),
        capprops=dict(color="#475569", linewidth=1.0),
    )
    for patch, col in zip(bp["boxes"], colors_b):
        patch.set_facecolor(col)
        patch.set_alpha(0.24)
        patch.set_edgecolor(col)
        patch.set_linewidth(1.2)

    rng = np.random.default_rng(42)
    for p, vals, col in zip(pos_b, data_b, colors_b):
        jitter = rng.uniform(-0.12, 0.12, size=len(vals))
        ax2.scatter(p + jitter, vals, color=col, s=26, edgecolor="white", linewidth=0.5, zorder=4)
        ax2.scatter(p, np.mean(vals), marker="D", color="#0F172A", s=22, zorder=5)

    # Zero reference line for unfused ligament threshold
    ax2.axhline(0.0, color=C_LIM_BEAD, linestyle="--", linewidth=0.95, alpha=0.85)
    ax2.text(0.55, 0.14, r"Unfused threshold ($\Delta_{\mathrm{vert}} \leq 0$)", fontsize=6.4, color=C_LIM_BEAD, ha="left", va="bottom")

    # Callout for S06 minimum interpenetration (0.43 mm)
    s06_val = float(df.loc[df["sample_id"] == "S06", "interpenetration_mm"].iloc[0])
    ax2.annotate(
        f"S06 min:\n{s06_val:.2f} mm",
        xy=(3.05, s06_val), xytext=(2.02, 2.38),
        fontsize=6.9, fontweight="bold", color="#0F766E",
        ha="center", va="center",
        bbox=dict(boxstyle="round,pad=0.22", facecolor="#FFFFFF", edgecolor="#99F6E4", linewidth=0.8),
        arrowprops=dict(arrowstyle="->", color="#0F766E", lw=1.0, connectionstyle="arc3,rad=0.18"),
    )

    # SD annotations
    ax2.text(1, 6.45, f"SD = {df['penetration_ext_mm'].std():.2f}", ha="center", fontsize=6.8, color=C_EXT, fontweight="bold")
    ax2.text(2, 6.45, f"SD = {df['penetration_int_mm'].std():.2f}\n(2.0$\\times$)", ha="center", fontsize=6.8, color=C_INT, fontweight="bold", va="bottom")
    ax2.text(3.15, 2.55, f"SD = {df['interpenetration_mm'].std():.2f}", ha="center", fontsize=6.8, color=C_INTP, fontweight="bold")

    ax2.axvline(2.58, color="#CBD5E1", linestyle="-", linewidth=0.7)
    ax2.set_xticks(pos_b)
    ax2.set_xticklabels([r"$p_{\mathrm{EXT}}$", r"$p_{\mathrm{INT}}$", r"$\Delta_{\mathrm{vert}}$"], fontsize=8.8, fontweight="bold")
    ax2.set_ylabel("Depth / overlap (mm)")
    ax2.set_ylim(-0.35, 7.38)
    ax2.set_xlim(0.45, 3.72)
    ax2.yaxis.grid(True, color=C_GRID, linewidth=0.6)
    ax2.set_axisbelow(True)
    ax2.spines["top"].set_visible(False)
    ax2.spines["right"].set_visible(False)
    ax2.set_title("(b) Penetration & interpenetration", loc="left", pad=8)

    # ---- Panel (c): Aspect Ratio L/P (paired EXT -> INT) ----
    ax3 = fig.add_subplot(gs[1, 1])
    for i in range(n):
        ax3.plot([1, 2], [df.loc[i, "aspect_ratio_ext"], df.loc[i, "aspect_ratio_int"]],
                 color="#94A3B8", linewidth=0.85, alpha=0.7, zorder=2)

    ax3.scatter(np.ones(n), df["aspect_ratio_ext"], color=C_EXT, s=34, edgecolor="white", linewidth=0.6, zorder=4, label="EXT ($\\varnothing 4.0$ mm)")
    ax3.scatter(np.full(n, 2), df["aspect_ratio_int"], color=C_INT, s=34, edgecolor="white", linewidth=0.6, zorder=4, label="INT ($\\varnothing 3.2$ mm)")

    mean_ext = df["aspect_ratio_ext"].mean()
    mean_int = df["aspect_ratio_int"].mean()
    sd_ext = df["aspect_ratio_ext"].std()
    sd_int = df["aspect_ratio_int"].std()
    t_stat, p_val = stats.ttest_rel(df["aspect_ratio_ext"], df["aspect_ratio_int"])

    ax3.errorbar([0.78], [mean_ext], yerr=[sd_ext], fmt="D", color="#0F172A", markersize=5, capsize=3.5, lw=1.3, zorder=5)
    ax3.errorbar([2.22], [mean_int], yerr=[sd_int], fmt="D", color="#0F172A", markersize=5, capsize=3.5, lw=1.3, zorder=5)

    ax3.text(0.50, 2.12, f"{mean_ext:.2f} ± {sd_ext:.2f}", ha="left", va="center", fontsize=7.0, color=C_EXT, fontweight="bold")
    ax3.text(2.50, 2.68, f"{mean_int:.2f} ± {sd_int:.2f}", ha="right", va="center", fontsize=7.0, color=C_INT, fontweight="bold")

    p_text = "p < 0.0001" if p_val < 0.0001 else f"p = {p_val:.4f}"
    ax3.text(1.5, 3.42, f"Paired $t$-test: {p_text}\n($J_{{\\mathrm{{INT}}}}$ +19.5–25.1% vs $J_{{\\mathrm{{EXT}}}}$)",
             ha="center", va="center", fontsize=6.9,
             bbox=dict(boxstyle="round,pad=0.3", facecolor="#F8FAFC", edgecolor="#CBD5E1", linewidth=0.7))

    ax3.set_xticks([1, 2])
    ax3.set_xticklabels(["EXT pass\n$Q = 1.35$ kJ/mm\n$J = 67.6$ A/mm²", "INT pass\n$Q = 1.06$–$1.11$ kJ/mm\n$J = 80.8$–$84.6$ A/mm²"], fontsize=7.8, fontweight="bold")
    ax3.set_ylabel("Aspect ratio $L/P$ (dimensionless)")
    ax3.set_ylim(1.42, 3.72)
    ax3.set_xlim(0.45, 2.58)
    ax3.yaxis.grid(True, color=C_GRID, linewidth=0.6)
    ax3.set_axisbelow(True)
    ax3.spines["top"].set_visible(False)
    ax3.spines["right"].set_visible(False)
    ax3.set_title("(c) Paired bead aspect ratio ($L/P$)", loc="left", pad=8)

    out_pdf = FIG_DIR / "fig_n11_api5l_compliance.pdf"
    out_png = FIG_DIR / "fig_n11_api5l_compliance.png"
    fig.savefig(out_pdf)
    fig.savefig(out_png, dpi=300)
    plt.close(fig)

    print(f"Saved {out_pdf} ({out_pdf.stat().st_size} bytes)")
    print(f"Saved {out_png} ({out_png.stat().st_size} bytes)")
    print(f"Paired L/P: EXT={mean_ext:.3f}±{sd_ext:.3f}, INT={mean_int:.3f}±{sd_int:.3f}, t={t_stat:.3f}, p={p_val:.3e}")
    r_pi, p_pi = stats.pearsonr(df["penetration_int_mm"], df["interpenetration_mm"])
    r_pe, p_pe = stats.pearsonr(df["penetration_ext_mm"], df["interpenetration_mm"])
    lev_f, lev_p = stats.levene(df["penetration_ext_mm"], df["penetration_int_mm"])
    print(f"Pearson r(p_int, interp) = {r_pi:.3f} (p={p_pi:.4f})")
    print(f"Pearson r(p_ext, interp) = {r_pe:.3f} (p={p_pe:.4f})")
    print(f"Levene(p_ext, p_int): F={lev_f:.3f}, p={lev_p:.4f}")
    print(f"SD ratio INT/EXT = {df['penetration_int_mm'].std()/df['penetration_ext_mm'].std():.2f}")

if __name__ == "__main__":
    main()
