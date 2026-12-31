# Contributing to Macrographique

Thank you for your interest in contributing to **Macrographique**. Contributions from mechanical-testing engineers, welding inspectors, researchers, and Flutter/Dart developers are warmly welcome.

## Reporting Bugs & Requesting Features

Please open an issue on [GitHub Issues](https://github.com/tahaarrr/macrographique/issues) with:
- A clear, concise description of the problem or requested feature.
- Platform and version (Windows, Android, or Web; app release/commit).
- Steps to reproduce (for bugs), expected vs. actual behavior, and screenshots if relevant.
- **Confidentiality notice:** Never upload proprietary client names, heat numbers, coil numbers, tube serial numbers, or un-anonymized industrial test reports to public issues or pull requests.

## Development Workflow

1. **Fork and clone** the repository:
   ```bash
   git clone https://github.com/<your-username>/macrographique.git
   cd macrographique
   flutter pub get
   ```
2. **Create a feature branch** from `main`:
   ```bash
   git checkout -b fix/short-description
   ```
3. **Follow core design principles:**
   - Keep pure metrology, compliance, and uncertainty calculations inside `lib/services/weld_geometry_service.dart` (no Flutter UI dependencies).
   - Never substitute silent fallback constants for missing caliper inputs (`epReel`).
   - Preserve backward compatibility when reading legacy `measureData` JSON `v1` records.
   - Cite the exact standard clause (e.g., API Specification 5L, 46th Ed., § 9.13.3) for any compliance threshold change.
4. **Run static analysis and automated tests** before opening a pull request:
   ```bash
   dart analyze lib test
   flutter test
   ```
   All changes must pass with zero analyzer issues and all tests green (mirrored in `.github/workflows/ci.yml`).
5. **Open a Pull Request** describing what changed, why, and how it was tested.

## Code of Conduct

Be respectful, constructive, and focused on engineering accuracy and reproducibility. By contributing, you agree that your contributions will be licensed under the project's [MIT License](LICENSE).
