---
title: 'Macrographique: An offline-first cross-platform tool for vector-based weld macrographic metrology and automated API 5L compliance evaluation'
tags:
  - Dart
  - Flutter
  - weld macrography
  - API 5L
  - submerged arc welding
  - digital metrology
  - ISO 17025
authors:
  - name: Tahar Ayati
    orcid: 0009-0008-8237-6605
    corresponding: true
    affiliation: 1
affiliations:
  - name: Mechanical Testing Laboratory, ALTUMET, Réghaïa, Algiers, Algeria
    index: 1
date: 31 December 2026
bibliography: paper.bib
---

# Summary

`Macrographique` is an MIT-licensed, offline-first, cross-platform application (Windows, Android, and Web) developed with Dart, Flutter, and local SQLite storage for vector-based weld macrographic metrology and automated compliance evaluation under API Specification 5L (46th Edition, 2018) [@API5L2018]. Starting from an unaltered cross-sectional micrograph of an etched welded joint, operators calibrate wall thickness against a caliper measurement inside a tilt-compensated orthonormal frame aligned with the plate surface tangent. Both external and internal weld beads are modeled with persistent cubic Bézier curves stored separately from the raw source image to support ISO/IEC 17025 audit traceability [@ISO17025].

A single pure calculation engine (`WeldGeometryService`) computes signed reinforcement and penetration depths, vertical interpenetration, real 2D overlap area ($A_\cap$), bead misalignment ($M_1$–$M_2$, API 5L Fig. 4d), graphical radial offset (Hi-Lo, Fig. 4b items 1 and 4), undercut depth (§ 9.10.2), cross-sectional areas, apparent dilution, weld toe angles, aspect ratio ($L/P$), optical resolution ($\mathrm{mm/px}$), and EN 1011-1 linear heat input [@EN1011_1]. Results feed directly into standardized A4 PDF inspection reports and an anonymized RFC 4180 CSV exporter designed for reproducible welding research.

# Statement of need

Macrographic cross-section examination is a mandatory quality-control and qualification check for submerged arc welded (SAW) and combined-welding (COW) line pipes under API Specification 5L (Tables 17–18, Item 19; § 10.2.5) [@API5L2018] and ISO 15614-1 [@ISO15614_1]. Despite strict normative tolerances, routine evaluation in many mechanical testing laboratories still relies on fragmented manual steps: printing a micrograph or opening it in a general-purpose image viewer, measuring distances interactively, recalculating penetration and misalignment by hand, and re-typing figures into office report templates.

This fragmented workflow creates four recurring technical problems:

1. **Loss of audit traceability:** Once a PDF report is signed, the exact coordinates of reference lines and fusion contours are discarded, making borderline measurements difficult to verify during an ISO/IEC 17025 audit [@ISO17025].
2. **Transcription and scaling errors:** Manual transfer across tools introduces copy mistakes, and assuming a single printed magnification factor across multi-column PDF layouts distorts paper-ruler checks.
3. **Hidden defects in simplified formulas:** Taking absolute values of bead reinforcement masks concavity or underfill; clamping vertical interpenetration ($\Delta_{\mathrm{vert}} = p_{\mathrm{ext}} + p_{\mathrm{int}} - E_{\mathrm{r\acute{e}el}}$) to zero conceals unfused central ligaments; and ignoring slight specimen tilt ($\theta \neq 0^\circ$) biases wall-thickness calibration, penetration depth, and misalignment projections.
4. **Offline confidentiality requirements:** Industrial test reports contain proprietary client, heat, coil, pipe, and consumable-lot identifiers that cannot be sent to external cloud platforms.

`Macrographique` addresses these needs for both industrial testing engineers and academic welding researchers who require transparent, reproducible, locally stored macrographic measurements without manual transcription.

# State of the field

General-purpose scientific image-analysis platforms such as ImageJ [@Schneider2012ImageJ] and microstructure characterization toolboxes such as MATBOX [@UsseglioViretta2022MATBOX] provide robust segmentation and measurement primitives, yet they do not model dual-pass weld cross-sections with coupled cubic Bézier contours, enforce API Specification 5L acceptance tables, or preserve inspection-report metadata alongside raw micrographs in an offline shop-floor database. In parallel, deep-learning frameworks have demonstrated automated feature extraction from arc-welding imagery via semantic segmentation [@Huu2026ArcSeg], but those approaches depend on annotated training corpora and GPU workflows that are rarely available inside routine offline pipe-mill laboratories.

Building a focused standalone tool rather than extending a generic plugin (e.g., an ImageJ macro) was motivated by three architectural requirements: (i) cross-platform deployment on Windows desktops, Android tablets at the bench, and browsers from a single Dart/Flutter codebase; (ii) tightly coupled, zero-cloud SQLite persistence storing client dossiers, welding parameters, unaltered source images, serialized JSON geometry, and PDF report generation in one auditable unit; and (iii) deterministic, unit-tested enforcement of API 5L clauses directly during interactive handle dragging. Beyond pass/fail compliance, coupling vector bead geometry with welding parameters supports well-established research analyses linking SAW variables to bead shape and dilution [@Murugan1993SAW; @Murugan2005SAWPipes; @Conte2024SAW; @Shin2025SAWGroove; @Kou2020WeldingMetallurgy], weld toe angles to stress concentration and fatigue [@Molski2024SCF; @Molski2020SCF; @Brennan2000SCF; @Teran2013SCF], and aspect ratios ($L/P$) to solidification hot cracking [@Maile2025HotCracking].

# Software design

`Macrographique` separates interactive presentation from mathematical computation across five modules:

- **`lib/services/weld_geometry_service.dart`:** A pure, side-effect-free calculation engine implementing calibration, cubic Bézier evaluation, intersection refinement, derived geometric indicators, reliability warnings, and API 5L compliance checking.
- **`lib/screens/photo_measure_screen.dart`:** An interactive workstation providing live zoom magnification, contrast/negative filters, draggable Bézier handles, a tilt-angle slider (`epTiltDeg`, $\pm 20^\circ$), a dedicated Hi-Lo/undercut mode, and real-time warning badges.
- **`lib/services/scientific_export_service.dart`:** An RFC 4180 CSV exporter producing dot-decimal rows with UTF-8 BOM, optional client/PV anonymization, and retroactive recomputation of legacy `v1` geometry records.
- **`lib/db/database_helper.dart` and `lib/services/backup_service.dart`:** Local SQLite storage preserving unaltered source images (`rawPhotoPath`) separately from annotated renders (`photoPath`), paired with portable JSON backup/restore.
- **`lib/services/pdf_service*.dart`:** Standardized A4 PDF report generation supporting client and internal-control layouts (2 or 4 photos per row) with dynamic magnification derived from the actual PDF column width.

To handle tilted micrographs without resampling pixels, every normalized control point is mapped into a local orthonormal physical frame $(\mathbf{u},\mathbf{v})$ rotated by operator angle $\theta$ and scaled by image aspect ratio $\alpha = W_{\mathrm{px}}/H_{\mathrm{px}}$ (\autoref{fig:geom}):

$$\begin{bmatrix} u \\ v \end{bmatrix} = \begin{bmatrix} \cos\theta & \sin\theta \\ -\sin\theta & \cos\theta \end{bmatrix} \begin{bmatrix} \alpha(x - x_{\mathrm{top}}) \\ y - y_{\mathrm{top}} \end{bmatrix}, \qquad S = \frac{E_{\mathrm{r\acute{e}el}}}{\lvert v_{\mathrm{bot}} - v_{\mathrm{top}} \rvert}.$$

![Tilt-compensated orthonormal frame $(\mathbf{u},\mathbf{v})$, cubic Bézier weld contours, wall-thickness calibration ($E_{\mathrm{r\acute{e}el}}$), API 5L Fig. 4b radial offset (Hi-Lo), Fig. 4d misalignment ($d = |u_{M_1}-u_{M_2}|$), 2D overlap area ($A_\cap$), and weld toe angle ($\theta_{\mathrm{toe}}$).\label{fig:geom}](fig_geometry_model.png)

External and internal fusion boundaries are sampled on a $64 \times 64$ grid followed by three local zoom-refinement passes to locate left/right intersections and construct API 5L Fig. 4d midpoints $M_1$ and $M_2$. Cross-sectional areas are integrated via Green's theorem (shoelace formula), 2D overlap area ($A_\cap$) via 160 vertical scanlines, weld toe angles from exact Bézier tangents (referenced contextually against ISO 5817 [@ISO5817]), and EN 1011-1 heat input via $Q = k \cdot 6\times 10^{-5} \cdot U I / v$ for travel speed $v$ in $\mathrm{m/min}$ [@EN1011_1]. In accordance with JCGM 100:2008 [@JCGM100_2008], the engine reports pixel-discretization uncertainty ($u_{\mathrm{1px}} = \max(r_x, r_y)$) and flags invalid calibration rather than substituting silent defaults. Acceptance checks evaluate specified nominal wall thickness $t$ against API 5L Table 16 (bead height), § 9.13.2.2 (ground pipe ends), § 9.13.3 (misalignment), Tables 14/J.5/N.5 (radial offset), and § 9.10.2 (undercuts).

Static analysis (`dart analyze lib test`) passes with zero issues, and GitHub Actions CI runs 16 automated unit and widget tests covering calibration parsing, signed defects, analytical triangle areas, API 5L boundary thicknesses, rotation invariance at $+12^\circ$ on a non-square image ($\alpha = 1.6$, invariant within $<0.01\,\mathrm{mm}$ and $<0.2^\circ$), CSV anonymization, and retroactive `v1` recomputation.

# Research impact statement

`Macrographique` is used in routine mechanical-testing workflows at ALTUMET to bridge industrial pipe inspection and reproducible welding research. An accompanying anonymized production dataset (`research/dataset_11_tubes_anon.csv`) documents 11 real API 5L PSL2 X70M helical submerged arc welds (SAWH, $\varnothing 711.2 \times 9.25\,\mathrm{mm}$, $E_{\mathrm{r\acute{e}el}} = 9.50\,\mathrm{mm}$, solid wire `S2Mo` with granular flux; \autoref{fig:n11}). All 11 specimens pass API 5L thresholds ($s_{\mathrm{EXT}} \le 1.95\,\mathrm{mm}$, $s_{\mathrm{INT}} \le 1.76\,\mathrm{mm}$, $d \le 1.87\,\mathrm{mm}$). Quantitative analysis reveals that internal penetration exhibits roughly twice the dispersion of external penetration ($\mathrm{SD}_{\mathrm{INT}} = 0.55\,\mathrm{mm}$ vs. $\mathrm{SD}_{\mathrm{EXT}} = 0.28\,\mathrm{mm}$) and strongly governs vertical interpenetration ($r = 0.873$, $p = 0.0004$, with a minimum observed overlap of $+0.43\,\mathrm{mm}$ on specimen `S06`), while the finer $\varnothing 3.2\,\mathrm{mm}$ internal wire yields a significantly lower aspect ratio ($(L/P)_{\mathrm{INT}} = 2.10 \pm 0.19$ vs. $(L/P)_{\mathrm{EXT}} = 2.80 \pm 0.22$; paired $t = 8.12$, $p = 1.03 \times 10^{-5}$) consistent with higher arc current density ($80.8$–$84.6$ vs. $67.6\,\mathrm{A/mm^2}$).

![Multi-sample analysis of the 11 anonymized SAWH specimens (`S01`–`S11`): (a) bead reinforcement and misalignment versus API 5L maximum thresholds; (b) penetration depth and vertical interpenetration highlighting specimen `S06` (`+0.43 mm`); (c) paired bead aspect ratio ($L/P$) contrasting EXT and INT passes.\label{fig:n11}](fig_n11_api5l_compliance.png)

By turning routine production macrographs into persistent, anonymized CSV tables compatible with Python analysis scripts (`research/analyze_macrographique.py`, `research/generate_n11_figure.py`), the software lowers the barrier to subsequent Bland–Altman method-comparison [@BlandAltman1986], Gauge R&R repeatability, and process-optimization studies.

# Acknowledgements

The author thanks colleagues at the Mechanical Testing Laboratory of ALTUMET (Réghaïa, Algiers, Algeria) for day-to-day testing feedback. All industrial client, supplier, heat, coil, pipe, and consumable-lot identifiers were removed from shared datasets and figures.

# References
