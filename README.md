# Macrographique

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25849059.svg)](https://doi.org/10.5281/zenodo.25849059)
[![CI](https://github.com/tahaarrr/macrographique/actions/workflows/ci.yml/badge.svg)](https://github.com/tahaarrr/macrographique/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

*Version française disponible dans [README_FR.md](README_FR.md).*

**Macrographique** is an offline-first, cross-platform (Windows, Android, and Web) Flutter/Dart/SQLite application for **vector-based weld macrographic metrology**, **automated API Specification 5L (46th Edition, 2018) compliance evaluation**, and **ISO/IEC 17025-oriented inspection reporting**.

Live Web Demo (PWA): **https://tahaarrr.github.io/macrographique/**

---

## Statement of Need

Routine weld macrographic examination in pipe-manufacturing and welding-qualification laboratories frequently relies on fragmented manual steps: printing micrographs, measuring dimensions inside generic viewers, computing penetration and misalignment by hand, and re-typing figures into office templates. **Macrographique** replaces that error-prone workflow with a single local application that preserves unaltered source micrographs alongside persistent cubic Bézier geometry, enforces exact API Specification 5L rules automatically, surfaces hidden defects (crown concavity, unfused ligaments, misaligned zero-overlap passes), and exports anonymized RFC 4180 CSV datasets ready for reproducible research.

## Key Features

- **Tilt-compensated vector calibration (`epTiltDeg`):** Maps control points into a rotated local orthonormal frame `(u, v)` calibrated against caliper-measured real wall thickness (`E_réel`), with no silent fallback constants.
- **Cubic Bézier weld contours & sub-pixel intersections:** Models external (EXT) and internal (INT) fusion lines and reinforcement caps; refines intersections (`64×64` coarse scan + 3 local refinement passes) to compute API 5L Fig. 4d misalignment (`M1–M2`).
- **Automated API Specification 5L (46th Ed., 2018) evaluation:** Checks bead height (Table 16 and ground pipe ends § 9.13.2.2), misalignment (§ 9.13.3 / Fig. 4d), radial offset / Hi-Lo (Tables 14, J.5, N.5 / Fig. 4b items 1 & 4), undercuts (§ 9.10.2), and fusion continuity (§ 10.2.5) against specified nominal wall thickness `t`.
- **Zero-click metallurgical & uncertainty indicators:** Computes signed reinforcement/interpenetration, real 2D overlap area (`A∩`, 160 vertical scanlines), cap/penetration/total areas (Green's theorem), apparent dilution (%), weld toe angles (°), aspect ratio (`L/P`), optical resolution (`mm/px`, `±1px`/`±2px`), and EN 1011-1 linear heat input (`kJ/mm`).
- **ISO/IEC 17025-oriented local persistence:** Stores unaltered micrographs (`rawPhotoPath`) separately from annotated renders and serialized `measureData` JSON `v2` handles in a local SQLite database — zero cloud upload required.
- **PDF reports & anonymized scientific CSV export:** Generates customizable A4 PDF reports (2 or 4 photos/row with layout-accurate paper magnification) and RFC 4180 CSV exports with optional client/PV anonymization.

## Repository Structure

```text
macrographique/
├── lib/
│   ├── services/weld_geometry_service.dart   # Pure metrology & API 5L engine
│   ├── services/scientific_export_service.dart # Anonymized RFC 4180 CSV export
│   ├── services/pdf_service*.dart            # A4 PDF report generators
│   ├── services/backup_service.dart          # Portable JSON backup/restore
│   ├── screens/photo_measure_screen.dart     # Interactive measuring workstation
│   └── db/database_helper.dart               # Local SQLite persistence
├── test/                                     # Automated unit & widget tests (16 tests)
├── .github/workflows/ci.yml                  # GitHub Actions CI (analyze + test)
├── paper/                                    # JOSS submission (paper.md, paper.bib, figures)
└── research/
    ├── dataset_11_tubes_anon.csv             # n = 11 anonymized SAWH production dataset
    ├── generate_n11_figure.py                # Reproducible multi-sample figure script
    └── analyze_macrographique.py             # Statistical analysis helper
```

## Installation & Quick Start

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`stable`, Dart `>= 3.0.0`)
- Platform toolchain for your target: Visual Studio Desktop C++ (Windows), Android SDK (Android), or Chrome (Web).

### Install & Run
```bash
git clone https://github.com/tahaarrr/macrographique.git
cd macrographique
flutter pub get

# Run locally (choose: windows, chrome, or an Android device ID)
flutter run -d windows
```

### Build Production Binaries
```bash
flutter build windows --release   # Windows desktop executable
flutter build apk --release       # Android APK
flutter build web --release       # Static Web / PWA build
```

## Running Automated Tests

All core metrology equations, API 5L boundary conditions, rotation invariance (`+12°` on a non-square image), CSV export formatting, and widget smoke checks are verified by automated tests:

```bash
dart analyze lib test
flutter test
```

The same checks run automatically on every push and pull request via [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

## Reproducing the Research Dataset Figure

The repository includes an anonymized real production dataset (`n = 11` API 5L PSL2 X70M SAWH welds, [`research/dataset_11_tubes_anon.csv`](research/dataset_11_tubes_anon.csv)) and its figure script:

```bash
pip install numpy pandas matplotlib scipy
python research/generate_n11_figure.py
```

## Citation

If you use **Macrographique** in your work or research, please cite it using [`CITATION.cff`](CITATION.cff) or the Zenodo DOI:

```bibtex
@software{Ayati2026Macrographique,
  author  = {Ayati, Tahar},
  title   = {{Macrographique}: An Offline-First Cross-Platform Tool for Vector-Based Weld Macrographic Metrology and Automated {API 5L} Compliance Evaluation},
  year    = {2026},
  version = {1.2.2},
  doi     = {10.5281/zenodo.25849059},
  url     = {https://github.com/tahaarrr/macrographique},
  license = {MIT}
}
```

## Contributing & Support

Contributions, bug reports, and feature requests are welcome — please see [`CONTRIBUTING.md`](CONTRIBUTING.md) and open an issue on [GitHub Issues](https://github.com/tahaarrr/macrographique/issues).

**Author:** Tahar Ayati ([ORCID: 0009-0008-8237-6605](https://orcid.org/0009-0008-8237-6605)) — Mechanical Testing Laboratory, ALTUMET, Réghaïa, Algiers, Algeria (`ayati.tahar@gmail.com`).

## License

Released under the [MIT License](LICENSE).
