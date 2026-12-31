# Kit de Recherche — Protocole Article *Macrographique*

Ce dossier contient tout ce qu'il faut pour passer de tes **mesures réelles** aux **figures, tableaux et statistiques prêts pour publication**.

## Fichiers
- `template_validation_externe.csv` : grille pour saisir tes mesures de référence (*Gold Standard* : stéréomicroscope calibré / ImageJ) + répétitions **Gage R&R** (3 opérateurs × 3 répétitions) + temps de traitement.
- `analyze_macrographique.py` : script Python reproductible générant automatiquement :
  - `table1_summary.csv` & `table1_summary.tex` (statistiques descriptives prêtes pour LaTeX)
  - `table1b_api5l_status.csv` (répartition des verdicts API 5L 46e éd.)
  - `fig_heat_input_correlations.png/.pdf` + `table_correlations_heat_input.csv` (effet de $Q$ EN 1011-1 sur pénétration, aire fondue, dilution, `L/P`)
  - `fig_api5l_toe_angles.png/.pdf` (désaxage vs limite API 5L § 9.13.3 + angles de raccordement)
  - `fig_bland_altman.png/.pdf` + `table2_bland_altman.csv` (biais, limites d'agrément 95 %, RMSE, `r`, `R²`)
  - `table3_gage_rr.csv` (EV, AV, GRR, PV, `%StudyVar`, `NDC`)

## Étapes rapides

1. **Mesurer `N = 20–40` coupes réelles** dans *Macrographique* :
   - Renseigner `epNominale` ($t$ spécifiée) et `epReel` (pied à coulisse).
   - Ajuster l'angle **`θ` (`epTiltDeg`)** si la photo est inclinée.
   - Activer **Hi-Lo (`G1/D1`, `G4/D4`)** et **Caniveau (`S/F`)** si présent.
   - Valider chaque échantillon (`version: 2`).
2. **Exporter le dataset anonymisé** :
   - Dans l'app : **Sauvegarde & Export** → cocher **« Anonymiser clients & N° PV »** → **Export CSV Scientifique**.
3. **Remplir `mesures_reference.csv`** à partir de `template_validation_externe.csv` (avec vos valeurs *Gold Standard* et temps manuels vs app).
4. **Lancer l'analyse** :
   ```bash
   pip install numpy pandas matplotlib scipy
   python research/analyze_macrographique.py \
     --dataset Macrographique_Dataset_anon_XXXX.csv \
     --reference research/mesures_reference.csv \
     --outdir research/outputs
   ```
5. **Revenir avec `research/outputs/`** : je t'aiderai à rédiger la section **Results & Discussion** en anglais/français avec tes vrais chiffres !
