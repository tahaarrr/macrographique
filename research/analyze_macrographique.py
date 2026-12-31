#!/usr/bin/env python3
"""Reproducible statistical analysis pipeline for the Macrographique research paper.

Inputs:
  1. --dataset  : Exported CSV from Macrographique ("Export CSV Scientifique", anonymized)
  2. --reference: Optional Gold Standard / Gage R&R CSV (see template_validation_externe.csv)
  3. --outdir   : Output directory for publication-ready tables & figures (default: research/outputs)

Usage:
  python research/analyze_macrographique.py \
    --dataset Macrographique_Dataset_anon_2027-01-15.csv \
    --reference research/mesures_reference.csv \
    --outdir research/outputs
"""

from __future__ import annotations

import argparse
import os
from pathlib import Path

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from scipy import stats

# Clean publication styling
plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "font.size": 10,
    "axes.titlesize": 11,
    "axes.labelsize": 10,
    "xtick.labelsize": 9,
    "ytick.labelsize": 9,
    "legend.fontsize": 9,
    "figure.dpi": 150,
    "savefig.dpi": 300,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": True,
    "grid.alpha": 0.25,
    "grid.linestyle": "--",
})

SUMMARY_METRICS = [
    ("ep_reelle_mm", "Épaisseur réelle (mm)"),
    ("ep_tilt_deg", "Inclinaison θ (°)"),
    ("heat_input_ext_kj_mm", "Apport thermique Q EXT (kJ/mm)"),
    ("heat_input_int_kj_mm", "Apport thermique Q INT (kJ/mm)"),
    ("surep_ext_mm", "Surépaisseur EXT (mm)"),
    ("surep_int_mm", "Surépaisseur INT (mm)"),
    ("largeur_ext_mm", "Largeur EXT (mm)"),
    ("largeur_int_mm", "Largeur INT (mm)"),
    ("penetration_ext_mm", "Pénétration EXT (mm)"),
    ("penetration_int_mm", "Pénétration INT (mm)"),
    ("interpenetration_signed_mm", "Interpénétration signée (mm)"),
    ("overlap_area_mm2", "Aire recouvrement 2D (mm²)"),
    ("desaxage_mm", "Désaxage (mm)"),
    ("desaxage_pct", "Désaxage (% t)"),
    ("radial_offset_max_mm", "Décalage radial Hi-Lo max (mm)"),
    ("undercut_depth_mm", "Caniveau max (mm)"),
    ("area_ext_total_mm2", "Aire totale EXT (mm²)"),
    ("dilution_ext_pct", "Dilution EXT (%)"),
    ("dilution_int_pct", "Dilution INT (%)"),
    ("toe_angle_ext_left_deg", "Angle pied EXT G (°)"),
    ("toe_angle_ext_right_deg", "Angle pied EXT D (°)"),
    ("aspect_ratio_ext", "Facteur de forme L/P EXT"),
    ("uncertainty_1px_mm", "Incertitude ±1 px (mm)"),
]

COMPARE_PAIRS = [
    ("surep_ext_mm", "ref_surep_ext_mm", "Surépaisseur EXT (mm)"),
    ("surep_int_mm", "ref_surep_int_mm", "Surépaisseur INT (mm)"),
    ("largeur_ext_mm", "ref_largeur_ext_mm", "Largeur EXT (mm)"),
    ("penetration_ext_mm", "ref_penetration_ext_mm", "Pénétration EXT (mm)"),
    ("desaxage_mm", "ref_desaxage_mm", "Désaxage (mm)"),
]


def save_summary_table(df: pd.DataFrame, outdir: Path) -> None:
    rows = []
    for col, label in SUMMARY_METRICS:
        if col not in df.columns:
            continue
        s = pd.to_numeric(df[col], errors="coerce").dropna()
        if s.empty:
            continue
        rows.append({
            "metric": label,
            "column": col,
            "n": int(s.count()),
            "mean": round(float(s.mean()), 4),
            "sd": round(float(s.std(ddof=1)) if len(s) > 1 else 0.0, 4),
            "median": round(float(s.median()), 4),
            "q25": round(float(s.quantile(0.25)), 4),
            "q75": round(float(s.quantile(0.75)), 4),
            "min": round(float(s.min()), 4),
            "max": round(float(s.max()), 4),
        })

    out_df = pd.DataFrame(rows)
    out_df.to_csv(outdir / "table1_summary.csv", index=False)

    # Ready-to-paste LaTeX table
    tex_lines = [
        r"\begin{table}[htbp]",
        r"\centering",
        r"\caption{Descriptive statistics of measured weld seam parameters.}",
        r"\label{tab:summary}",
        r"\begin{tabular}{lrrrrr}",
        r"\hline",
        r"Parameter & $n$ & Mean & SD & Min & Max \\",
        r"\hline",
    ]
    for r in rows:
        safe_name = r["metric"].replace("%", r"\%").replace("_", r"\_")
        tex_lines.append(
            f"{safe_name} & {r['n']} & {r['mean']:.2f} & {r['sd']:.2f} & {r['min']:.2f} & {r['max']:.2f} \\\\"
        )
    tex_lines += [r"\hline", r"\end{tabular}", r"\end{table}"]
    (outdir / "table1_summary.tex").write_text("\n".join(tex_lines), encoding="utf-8")

    if "api5l_status" in df.columns:
        status_counts = df["api5l_status"].replace("", "unspecified").value_counts()
        status_counts.to_csv(outdir / "table1b_api5l_status.csv", header=["count"])


def plot_heat_input_correlations(df: pd.DataFrame, outdir: Path) -> None:
    if "heat_input_ext_kj_mm" not in df.columns:
        return
    q = pd.to_numeric(df["heat_input_ext_kj_mm"], errors="coerce")
    targets = [
        ("penetration_ext_mm", "Pénétration EXT (mm)"),
        ("area_ext_pen_mm2", "Aire fondue EXT (mm²)"),
        ("dilution_ext_pct", "Dilution apparente EXT (%)"),
        ("aspect_ratio_ext", "Facteur de forme L/P EXT"),
    ]
    valid_targets = [(c, lbl) for c, lbl in targets if c in df.columns and pd.to_numeric(df[c], errors="coerce").notna().sum() >= 3]
    if q.notna().sum() < 3 or not valid_targets:
        return

    fig, axes = plt.subplots(2, 2, figsize=(9.2, 6.8))
    axes = axes.ravel()
    corr_rows = []

    for ax, (col, ylabel) in zip(axes, valid_targets):
        y = pd.to_numeric(df[col], errors="coerce")
        mask = q.notna() & y.notna()
        xv, yv = q[mask].to_numpy(), y[mask].to_numpy()
        ax.scatter(xv, yv, s=36, alpha=0.85, color="#0F4C81", edgecolors="white", linewidth=0.5)

        if len(xv) >= 3 and np.std(xv) > 0:
            slope, intercept, r_val, p_val, _ = stats.linregress(xv, yv)
            xs = np.linspace(xv.min(), xv.max(), 100)
            ax.plot(xs, slope * xs + intercept, color="#D97706", linewidth=1.8,
                    label=f"$R^2$ = {r_val**2:.3f}, $p$ = {p_val:.3g}")
            ax.legend(frameon=True, facecolor="white", edgecolor="#CBD5E1")
            corr_rows.append({
                "x": "heat_input_ext_kj_mm",
                "y": col,
                "n": int(len(xv)),
                "slope": round(float(slope), 4),
                "intercept": round(float(intercept), 4),
                "r": round(float(r_val), 4),
                "r2": round(float(r_val**2), 4),
                "p_value": round(float(p_val), 6),
            })

        ax.set_xlabel("Apport thermique $Q_{\\mathrm{EXT}}$ (kJ/mm)")
        ax.set_ylabel(ylabel)

    for ax in axes[len(valid_targets):]:
        ax.set_visible(False)

    fig.suptitle("Influence de l'apport thermique linéaire (EN 1011-1) sur la géométrie", fontweight="bold")
    fig.tight_layout()
    fig.savefig(outdir / "fig_heat_input_correlations.png")
    fig.savefig(outdir / "fig_heat_input_correlations.pdf")
    plt.close(fig)

    if corr_rows:
        pd.DataFrame(corr_rows).to_csv(outdir / "table_correlations_heat_input.csv", index=False)


def plot_api5l_and_toe_angles(df: pd.DataFrame, outdir: Path) -> None:
    fig, axes = plt.subplots(1, 2, figsize=(9.5, 4.0))

    # Left: Misalignment vs API 5L limit
    if "desaxage_mm" in df.columns:
        d = pd.to_numeric(df["desaxage_mm"], errors="coerce").dropna()
        lim = pd.to_numeric(df.get("api5l_desaxage_max_mm", pd.Series(dtype=float)), errors="coerce")
        if not d.empty:
            axes[0].hist(d, bins=min(12, max(5, len(d) // 2)), color="#0E7490", alpha=0.82, edgecolor="white")
            if lim.notna().any():
                med_lim = float(lim.dropna().median())
                axes[0].axvline(med_lim, color="#DC2626", linestyle="--", linewidth=1.8,
                                label=f"Limite API 5L § 9.13.3 ({med_lim:.1f} mm)")
                axes[0].legend(frameon=True)
            axes[0].set_xlabel("Désaxage M₁–M₂ (mm)")
            axes[0].set_ylabel("Nombre d'échantillons")
            axes[0].set_title("Distribution du désaxage (API 5L Fig. 4 d)")

    # Right: Weld toe angles (EXT L/R, INT L/R)
    angle_cols = [
        ("toe_angle_ext_left_deg", "EXT G"),
        ("toe_angle_ext_right_deg", "EXT D"),
        ("toe_angle_int_left_deg", "INT G"),
        ("toe_angle_int_right_deg", "INT D"),
    ]
    data, labels = [], []
    for c, lbl in angle_cols:
        if c in df.columns:
            s = pd.to_numeric(df[c], errors="coerce").dropna()
            if not s.empty:
                data.append(s.to_numpy())
                labels.append(lbl)
    if data:
        axes[1].boxplot(data, tick_labels=labels, patch_artist=True,
                        boxprops=dict(facecolor="#DDD6FE", color="#6D28D9"),
                        medianprops=dict(color="#1E293B", linewidth=1.6))
        axes[1].set_ylabel("Angle de raccordement θ (°)")
        axes[1].set_title("Profils de raccordement aux pieds de cordon")

    fig.tight_layout()
    fig.savefig(outdir / "fig_api5l_toe_angles.png")
    fig.savefig(outdir / "fig_api5l_toe_angles.pdf")
    plt.close(fig)


def run_bland_altman(app_df: pd.DataFrame, ref_df: pd.DataFrame, outdir: Path) -> None:
    key_cols = [c for c in ("pv_numero", "echantillon_num") if c in app_df.columns and c in ref_df.columns]
    if not key_cols:
        print("[WARN] Missing join keys (pv_numero, echantillon_num) for Bland-Altman merge.")
        return

    merged = pd.merge(ref_df, app_df, on=key_cols, suffixes=("_ref", "_app"))
    ba_rows = []
    available = []
    for app_col, ref_col, label in COMPARE_PAIRS:
        if app_col in merged.columns and ref_col in merged.columns:
            a = pd.to_numeric(merged[app_col], errors="coerce")
            r = pd.to_numeric(merged[ref_col], errors="coerce")
            if (a.notna() & r.notna()).sum() >= 3:
                available.append((a, r, label, app_col))

    if not available:
        print("[INFO] No populated Gold Standard pairs found yet in reference CSV (skipping Bland-Altman).")
        return

    n_plots = len(available)
    ncols = min(3, n_plots)
    nrows = int(np.ceil(n_plots / ncols))
    fig, axes = plt.subplots(nrows, ncols, figsize=(4.3 * ncols, 3.6 * nrows))
    axes = np.atleast_1d(axes).ravel()

    for ax, (a, r, label, col_name) in zip(axes, available):
        mask = a.notna() & r.notna()
        av, rv = a[mask].to_numpy(), r[mask].to_numpy()
        diff = av - rv
        mean_val = (av + rv) / 2.0
        bias = float(np.mean(diff))
        sd = float(np.std(diff, ddof=1))
        loa_hi = bias + 1.96 * sd
        loa_lo = bias - 1.96 * sd
        rmse = float(np.sqrt(np.mean(diff**2)))
        r_pearson, _ = stats.pearsonr(rv, av)

        ax.scatter(mean_val, diff, s=30, alpha=0.85, color="#0F4C81", edgecolors="white", linewidth=0.4)
        ax.axhline(bias, color="#D97706", linewidth=1.6, label=f"Biais: {bias:+.3f}")
        ax.axhline(loa_hi, color="#DC2626", linestyle="--", linewidth=1.2, label=f"+1.96σ: {loa_hi:+.3f}")
        ax.axhline(loa_lo, color="#DC2626", linestyle="--", linewidth=1.2, label=f"−1.96σ: {loa_lo:+.3f}")
        ax.axhline(0, color="#64748B", linewidth=0.8, alpha=0.5)
        ax.set_title(f"{label}\nRMSE={rmse:.3f} mm | r={r_pearson:.4f}")
        ax.set_xlabel("Moyenne (App & Réf) [mm]")
        ax.set_ylabel("Différence (App − Réf) [mm]")
        ax.legend(loc="best", fontsize=7.5, frameon=True)

        ba_rows.append({
            "parameter": label,
            "column": col_name,
            "n": int(len(av)),
            "bias_mm": round(bias, 4),
            "sd_diff_mm": round(sd, 4),
            "loa_low_mm": round(loa_lo, 4),
            "loa_high_mm": round(loa_hi, 4),
            "rmse_mm": round(rmse, 4),
            "pearson_r": round(float(r_pearson), 5),
            "r2": round(float(r_pearson**2), 5),
        })

    for ax in axes[n_plots:]:
        ax.set_visible(False)

    fig.suptitle("Validation Bland–Altman : Macrographique vs Méthode de référence", fontweight="bold")
    fig.tight_layout()
    fig.savefig(outdir / "fig_bland_altman.png")
    fig.savefig(outdir / "fig_bland_altman.pdf")
    plt.close(fig)

    pd.DataFrame(ba_rows).to_csv(outdir / "table2_bland_altman.csv", index=False)


def run_gage_rr(ref_df: pd.DataFrame, outdir: Path) -> None:
    """Simple crossed Gage R&R (ANOVA-based) on reference sheet with operator + replicate."""
    if not {"sample_id", "operator", "replicate"}.issubset(ref_df.columns):
        return

    grr_rows = []
    for _, ref_col, label in COMPARE_PAIRS:
        if ref_col not in ref_df.columns:
            continue
        sub = ref_df[["sample_id", "operator", "replicate", ref_col]].copy()
        sub["val"] = pd.to_numeric(sub[ref_col], errors="coerce")
        sub = sub.dropna(subset=["val"])
        parts = sub["sample_id"].nunique()
        ops = sub["operator"].nunique()
        if parts < 2 or ops < 2:
            continue
        # Balanced counts per (part, operator)
        counts = sub.groupby(["sample_id", "operator"])["val"].count()
        reps = int(counts.min())
        if reps < 2:
            continue

        grand_mean = sub["val"].mean()
        part_means = sub.groupby("sample_id")["val"].mean()
        op_means = sub.groupby("operator")["val"].mean()
        cell_means = sub.groupby(["sample_id", "operator"])["val"].mean()

        # Variance components (balanced crossed ANOVA)
        ss_part = ops * reps * ((part_means - grand_mean) ** 2).sum()
        ss_op = parts * reps * ((op_means - grand_mean) ** 2).sum()
        ss_total = ((sub["val"] - grand_mean) ** 2).sum()
        ss_repeat = 0.0
        for (p_id, o_id), grp in sub.groupby(["sample_id", "operator"]):
            ss_repeat += ((grp["val"] - cell_means.loc[(p_id, o_id)]) ** 2).sum()
        ss_inter = max(0.0, ss_total - ss_part - ss_op - ss_repeat)

        df_part = parts - 1
        df_op = ops - 1
        df_inter = df_part * df_op
        df_rep = parts * ops * (reps - 1)
        if df_inter == 0 or df_rep == 0:
            continue

        ms_part = ss_part / df_part
        ms_op = ss_op / df_op
        ms_inter = ss_inter / df_inter
        ms_rep = ss_repeat / df_rep

        var_ev = ms_rep
        var_int = max(0.0, (ms_inter - ms_rep) / reps)
        var_av = max(0.0, (ms_op - ms_inter) / (parts * reps))
        var_grr = var_ev + var_av + var_int
        var_pv = max(0.0, (ms_part - ms_inter) / (ops * reps))
        var_tv = var_grr + var_pv
        if var_tv <= 0:
            continue

        pct_grr = 100.0 * np.sqrt(var_grr) / np.sqrt(var_tv)
        ndc = int(1.41 * np.sqrt(var_pv / var_grr)) if var_grr > 0 else 999
        grr_rows.append({
            "parameter": label,
            "parts": parts,
            "operators": ops,
            "replicates": reps,
            "EV_sd_mm": round(float(np.sqrt(var_ev)), 4),
            "AV_sd_mm": round(float(np.sqrt(var_av + var_int)), 4),
            "GRR_sd_mm": round(float(np.sqrt(var_grr)), 4),
            "PV_sd_mm": round(float(np.sqrt(var_pv)), 4),
            "pct_study_var_GRR": round(float(pct_grr), 2),
            "NDC": ndc,
            "verdict": "Acceptable (<10%)" if pct_grr < 10 else ("Marginal (10-30%)" if pct_grr <= 30 else "Unacceptable (>30%)"),
        })

    if grr_rows:
        pd.DataFrame(grr_rows).to_csv(outdir / "table3_gage_rr.csv", index=False)


def main() -> None:
    parser = argparse.ArgumentParser(description="Analyze Macrographique CSV dataset for publication.")
    parser.add_argument("--dataset", required=True, help="Path to exported Macrographique CSV dataset.")
    parser.add_argument("--reference", default=None, help="Optional path to Gold Standard / Gage R&R CSV.")
    parser.add_argument("--outdir", default="research/outputs", help="Output directory for figures and tables.")
    args = parser.parse_args()

    outdir = Path(args.outdir)
    os.makedirs(outdir, exist_ok=True)

    df = pd.read_csv(args.dataset, encoding="utf-8-sig")
    print(f"[OK] Loaded {len(df)} sample rows from {args.dataset}")

    save_summary_table(df, outdir)
    plot_heat_input_correlations(df, outdir)
    plot_api5l_and_toe_angles(df, outdir)

    if args.reference and Path(args.reference).exists():
        ref_df = pd.read_csv(args.reference, encoding="utf-8-sig")
        print(f"[OK] Loaded {len(ref_df)} reference rows from {args.reference}")
        run_bland_altman(df, ref_df, outdir)
        run_gage_rr(ref_df, outdir)

    print(f"[DONE] Outputs saved to: {outdir.resolve()}")


if __name__ == "__main__":
    main()
