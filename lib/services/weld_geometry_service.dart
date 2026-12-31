import 'dart:math' as math;
import 'dart:ui';

/// API 5L 46th Ed. (2018) specification profile for radial offset limits.
enum Api5lProfile {
  /// Standard line pipe — Table 14 (§ 9.13.1)
  standard,

  /// Annex J Offshore service — Table J.5
  annexJ,

  /// Annex N Plastic-deformed/special service — Table N.5
  annexN,
}

/// Evaluation status for an individual API 5L criterion.
enum Api5lStatus {
  pass,
  fail,
  conditional,
  notMeasured,
  invalidInput,
}

class Api5lCheckItem {
  final String clause;
  final String label;
  final double? measuredMm;
  final double? minAllowedMm;
  final double? maxAllowedMm;
  final Api5lStatus status;
  final String note;

  const Api5lCheckItem({
    required this.clause,
    required this.label,
    this.measuredMm,
    this.minAllowedMm,
    this.maxAllowedMm,
    required this.status,
    this.note = '',
  });

  Map<String, dynamic> toMap() => {
        'clause': clause,
        'label': label,
        'measuredMm': measuredMm,
        'minAllowedMm': minAllowedMm,
        'maxAllowedMm': maxAllowedMm,
        'status': status.name,
        'note': note,
      };
}

class Api5lComplianceResult {
  final Api5lProfile profile;
  final bool isPipeEnd;
  final bool usedNominalThickness;
  final double referenceThicknessMm;
  final double maxSurepExtMm;
  final double maxSurepIntMm;
  final double maxDesaxageMm;
  final double maxRadialOffsetMm;
  final Api5lStatus overallStatus;
  final List<Api5lCheckItem> items;

  const Api5lComplianceResult({
    required this.profile,
    required this.isPipeEnd,
    required this.usedNominalThickness,
    required this.referenceThicknessMm,
    required this.maxSurepExtMm,
    required this.maxSurepIntMm,
    required this.maxDesaxageMm,
    required this.maxRadialOffsetMm,
    required this.overallStatus,
    required this.items,
  });

  bool get isCompliant => overallStatus == Api5lStatus.pass;

  Map<String, dynamic> toMap() => {
        'profile': profile.name,
        'isPipeEnd': isPipeEnd,
        'usedNominalThickness': usedNominalThickness,
        'referenceThicknessMm': referenceThicknessMm,
        'maxSurepExtMm': maxSurepExtMm,
        'maxSurepIntMm': maxSurepIntMm,
        'maxDesaxageMm': maxDesaxageMm,
        'maxRadialOffsetMm': maxRadialOffsetMm,
        'overallStatus': overallStatus.name,
        'items': items.map((e) => e.toMap()).toList(),
      };
}

/// Pure, side-effect-free calculation engine for weld cross-section macrography.
///
/// Centralizes calibration, API 5L (46th Ed. 2018, § 9.10.2 / § 9.13 / § 10.2.5)
/// & ISO 15614 measurements, signed defect detection, cubic Bézier intersection/endpoints,
/// reliability checks, and derived scientific metrics (areas, dilution, toe angles,
/// aspect ratio, symmetry, spatial resolution, heat input).
class WeldGeometryInput {
  final Offset epTop;
  final Offset epBottom;

  final Offset extTop;
  final Offset extLeft;
  final Offset extRight;
  final Offset extDeep;
  final Offset extFlankLeft1;
  final Offset extFlankLeft2;
  final Offset extFlankRight1;
  final Offset extFlankRight2;
  final Offset extCapFlankLeft1;
  final Offset extCapFlankLeft2;
  final Offset extCapFlankRight1;
  final Offset extCapFlankRight2;

  final Offset intBottom;
  final Offset intLeft;
  final Offset intRight;
  final Offset intDeep;
  final Offset intFlankLeft1;
  final Offset intFlankLeft2;
  final Offset intFlankRight1;
  final Offset intFlankRight2;
  final Offset intCapFlankLeft1;
  final Offset intCapFlankLeft2;
  final Offset intCapFlankRight1;
  final Offset intCapFlankRight2;

  final Offset? manualInterLeft;
  final Offset? manualInterRight;

  /// Optional API 5L § 9.13.1 / Fig. 4 b) radial offset (Hi-Lo) handles.
  final Offset? hiLoExtLeft;
  final Offset? hiLoExtRight;
  final Offset? hiLoIntLeft;
  final Offset? hiLoIntRight;

  /// Optional API 5L § 9.10.2 undercut depth handles.
  final Offset? undercutTop;
  final Offset? undercutBottom;

  /// Actual base metal thickness in mm. Null or <= 0 marks calibration invalid
  /// (no silent fallback value).
  final double? epReelMm;

  /// Tilt angle (degrees) of the thickness reference lines relative to horizontal.
  /// Positive = clockwise on screen. When non-zero, all metrics are computed in the
  /// orthonormal local frame (tangent u, normal v) per API 5L Fig. 4 d).
  final double epTiltDeg;

  /// Image aspect ratio (width / height). Must be > 0 for isotropic X scaling.
  final double imageAspect;

  /// Original image pixel dimensions (optional, enables ISO 17025 mm/px reporting).
  final int? imageWidthPx;
  final int? imageHeightPx;

  /// Rendered photo height on printed A4 PDF sheet (mm), optional.
  final double? pdfImageHeightMm;

  const WeldGeometryInput({
    required this.epTop,
    required this.epBottom,
    required this.extTop,
    required this.extLeft,
    required this.extRight,
    required this.extDeep,
    required this.extFlankLeft1,
    required this.extFlankLeft2,
    required this.extFlankRight1,
    required this.extFlankRight2,
    required this.extCapFlankLeft1,
    required this.extCapFlankLeft2,
    required this.extCapFlankRight1,
    required this.extCapFlankRight2,
    required this.intBottom,
    required this.intLeft,
    required this.intRight,
    required this.intDeep,
    required this.intFlankLeft1,
    required this.intFlankLeft2,
    required this.intFlankRight1,
    required this.intFlankRight2,
    required this.intCapFlankLeft1,
    required this.intCapFlankLeft2,
    required this.intCapFlankRight1,
    required this.intCapFlankRight2,
    this.manualInterLeft,
    this.manualInterRight,
    this.hiLoExtLeft,
    this.hiLoExtRight,
    this.hiLoIntLeft,
    this.hiLoIntRight,
    this.undercutTop,
    this.undercutBottom,
    required this.epReelMm,
    this.epTiltDeg = 0.0,
    this.imageAspect = 1.0,
    this.imageWidthPx,
    this.imageHeightPx,
    this.pdfImageHeightMm,
  });
}

class WeldGeometryMetrics {
  // Calibration & validation
  final bool isValidEpReel;
  final bool isValidThicknessSpan;
  final bool getIsValid;
  final double epReelMm;
  final double epTiltDeg;
  final double epNormH;
  final double scaleRealMmPerNormY;
  final double scaleRealMmPerNormX;
  final double? epPhotoPapierMm;
  final double? grossissement;
  final double? resolutionXmmPerPx;
  final double? resolutionYmmPerPx;
  final double? uncertainty1PxMm;
  final double? uncertainty2PxMm;

  // Signed primary weld measurements (mm & %)
  /// Signed reinforcement height EXT: positive = reinforcement, negative = concavity.
  final double surepExtMm;
  /// Signed reinforcement height INT: positive = reinforcement, negative = concavity.
  final double surepIntMm;
  final double largeurExtMm;
  final double largeurIntMm;
  /// Signed penetration depth EXT into plate from _epTop (positive downward).
  final double penetrationExtMm;
  /// Signed penetration depth INT into plate from _epBottom (positive upward).
  final double penetrationIntMm;
  final double penetrationExtPct;
  final double penetrationIntPct;

  /// Vertical overlap formula: (penetrationExtMm + penetrationIntMm) - epReelMm.
  /// Kept SIGNED so negative values reveal lack of central fusion / unfused ligament.
  final double interpenetrationSignedMm;
  /// Non-negative clamped interpenetration for legacy PV display compatibility.
  final double interpenetrationMm;

  /// Real 2D overlap thickness measured strictly where EXT and INT beads intersect.
  final double actualOverlapDepthMm;
  /// Real 2D intersection area between EXT and INT penetration zones (mm²).
  final double overlapAreaMm2;

  // Misalignment (API 5L 46th Ed. § 9.13.3 / Figure 4 d)
  final Offset interLeft;
  final Offset interRight;
  final double yExtTargetNorm;
  final double yIntTargetNorm;
  final double xExtLNorm;
  final double xExtRNorm;
  final double xIntLNorm;
  final double xIntRNorm;
  final double xM1Norm;
  final double xM2Norm;
  final double desaxageMm;
  final double desaxagePct;

  // Areas (mm²) via Green's theorem / shoelace formula on cubic Bézier contours
  final double areaExtCapMm2;
  final double areaExtPenMm2;
  final double areaExtTotalMm2;
  final double areaIntCapMm2;
  final double areaIntPenMm2;
  final double areaIntTotalMm2;

  // Apparent cross-section dilution (%)
  final double? dilutionExtPct;
  final double? dilutionIntPct;

  // Weld toe angles (degrees relative to plate surface; 0° = flush, 90° = vertical, >90° = overhang)
  final double toeAngleExtLeftDeg;
  final double toeAngleExtRightDeg;
  final double toeAngleIntLeftDeg;
  final double toeAngleIntRightDeg;

  // Width / Depth aspect ratio (L / P) — solidification cracking indicator
  final double? aspectRatioExt;
  final double? aspectRatioInt;

  // Signed crown offset from toe midpoint (mm) — symmetry indicator
  final double symmetryExtMm;
  final double symmetryIntMm;

  // Optional API 5L § 9.13.1 (Fig. 4 b) & § 9.10.2 defects measured on image
  final double? radialOffsetExtMm;
  final double? radialOffsetIntMm;
  final double? radialOffsetMaxMm;
  final double? undercutDepthMm;

  // Defect flags
  final bool hasConcaveCapExt;
  final bool hasConcaveCapInt;
  final bool hasLackOfFusion;
  final bool hasInvalidPenetrationExt;
  final bool hasInvalidPenetrationInt;
  final bool hasMisalignmentOverlapGap;

  /// ISO 17025 self-check warnings for inverted/degenerate handles or missing image metadata.
  final List<String> reliabilityWarnings;

  const WeldGeometryMetrics({
    required this.isValidEpReel,
    required this.isValidThicknessSpan,
    required this.getIsValid,
    required this.epReelMm,
    this.epTiltDeg = 0.0,
    required this.epNormH,
    required this.scaleRealMmPerNormY,
    required this.scaleRealMmPerNormX,
    this.epPhotoPapierMm,
    this.grossissement,
    this.resolutionXmmPerPx,
    this.resolutionYmmPerPx,
    this.uncertainty1PxMm,
    this.uncertainty2PxMm,
    required this.surepExtMm,
    required this.surepIntMm,
    required this.largeurExtMm,
    required this.largeurIntMm,
    required this.penetrationExtMm,
    required this.penetrationIntMm,
    required this.penetrationExtPct,
    required this.penetrationIntPct,
    required this.interpenetrationSignedMm,
    required this.interpenetrationMm,
    required this.actualOverlapDepthMm,
    required this.overlapAreaMm2,
    required this.interLeft,
    required this.interRight,
    required this.yExtTargetNorm,
    required this.yIntTargetNorm,
    required this.xExtLNorm,
    required this.xExtRNorm,
    required this.xIntLNorm,
    required this.xIntRNorm,
    required this.xM1Norm,
    required this.xM2Norm,
    required this.desaxageMm,
    required this.desaxagePct,
    required this.areaExtCapMm2,
    required this.areaExtPenMm2,
    required this.areaExtTotalMm2,
    required this.areaIntCapMm2,
    required this.areaIntPenMm2,
    required this.areaIntTotalMm2,
    this.dilutionExtPct,
    this.dilutionIntPct,
    required this.toeAngleExtLeftDeg,
    required this.toeAngleExtRightDeg,
    required this.toeAngleIntLeftDeg,
    required this.toeAngleIntRightDeg,
    this.aspectRatioExt,
    this.aspectRatioInt,
    required this.symmetryExtMm,
    required this.symmetryIntMm,
    this.radialOffsetExtMm,
    this.radialOffsetIntMm,
    this.radialOffsetMaxMm,
    this.undercutDepthMm,
    required this.hasConcaveCapExt,
    required this.hasConcaveCapInt,
    required this.hasLackOfFusion,
    required this.hasInvalidPenetrationExt,
    required this.hasInvalidPenetrationInt,
    required this.hasMisalignmentOverlapGap,
    this.reliabilityWarnings = const [],
  });

  /// Returns a machine-readable map with raw floating-point numbers suitable
  /// for JSON persistence (`measureData.metrics`) and scientific CSV export.
  Map<String, dynamic> toScientificMap() {
    double? r(double? v, [int digits = 4]) {
      if (v == null || !v.isFinite) return null;
      final factor = math.pow(10, digits);
      return (v * factor).round() / factor;
    }

    return {
      'isValid': getIsValid,
      'epReelMm': r(epReelMm),
      'epTiltDeg': r(epTiltDeg, 2),
      'scaleY_mmPerNorm': r(scaleRealMmPerNormY),
      'scaleX_mmPerNorm': r(scaleRealMmPerNormX),
      'resolutionX_mmPerPx': r(resolutionXmmPerPx, 5),
      'resolutionY_mmPerPx': r(resolutionYmmPerPx, 5),
      'uncertainty1PxMm': r(uncertainty1PxMm, 4),
      'uncertainty2PxMm': r(uncertainty2PxMm, 4),
      'grossissement': r(grossissement),
      'epPhotoPapierMm': r(epPhotoPapierMm),
      'surepExtMm': r(surepExtMm),
      'surepIntMm': r(surepIntMm),
      'largeurExtMm': r(largeurExtMm),
      'largeurIntMm': r(largeurIntMm),
      'penetrationExtMm': r(penetrationExtMm),
      'penetrationIntMm': r(penetrationIntMm),
      'penetrationExtPct': r(penetrationExtPct, 2),
      'penetrationIntPct': r(penetrationIntPct, 2),
      'interpenetrationSignedMm': r(interpenetrationSignedMm),
      'interpenetrationMm': r(interpenetrationMm),
      'actualOverlapDepthMm': r(actualOverlapDepthMm),
      'overlapAreaMm2': r(overlapAreaMm2, 3),
      'desaxageMm': r(desaxageMm),
      'desaxagePct': r(desaxagePct, 2),
      'areaExtCapMm2': r(areaExtCapMm2, 3),
      'areaExtPenMm2': r(areaExtPenMm2, 3),
      'areaExtTotalMm2': r(areaExtTotalMm2, 3),
      'areaIntCapMm2': r(areaIntCapMm2, 3),
      'areaIntPenMm2': r(areaIntPenMm2, 3),
      'areaIntTotalMm2': r(areaIntTotalMm2, 3),
      'dilutionExtPct': r(dilutionExtPct, 2),
      'dilutionIntPct': r(dilutionIntPct, 2),
      'toeAngleExtLeftDeg': r(toeAngleExtLeftDeg, 1),
      'toeAngleExtRightDeg': r(toeAngleExtRightDeg, 1),
      'toeAngleIntLeftDeg': r(toeAngleIntLeftDeg, 1),
      'toeAngleIntRightDeg': r(toeAngleIntRightDeg, 1),
      'aspectRatioExt': r(aspectRatioExt, 3),
      'aspectRatioInt': r(aspectRatioInt, 3),
      'symmetryExtMm': r(symmetryExtMm),
      'symmetryIntMm': r(symmetryIntMm),
      'radialOffsetExtMm': r(radialOffsetExtMm),
      'radialOffsetIntMm': r(radialOffsetIntMm),
      'radialOffsetMaxMm': r(radialOffsetMaxMm),
      'undercutDepthMm': r(undercutDepthMm),
      'hasConcaveCapExt': hasConcaveCapExt,
      'hasConcaveCapInt': hasConcaveCapInt,
      'hasLackOfFusion': hasLackOfFusion,
      'hasMisalignmentOverlapGap': hasMisalignmentOverlapGap,
      'reliabilityWarnings': reliabilityWarnings,
    };
  }
}

class WeldGeometryService {
  const WeldGeometryService._();

  /// Parses decimal values supporting French comma or dot notation and strips
  /// common unit suffixes (`mm`, `%`, `x`, `FOIS`). Returns null if invalid.
  static double? parseDecimal(String? raw) {
    if (raw == null) return null;
    final cleaned = raw
        .replaceAll(RegExp(r'(FOIS|fois|mm|%|×|x)', caseSensitive: false), '')
        .replaceAll('\u00A0', '')
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .trim();
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || !parsed.isFinite) return null;
    return parsed;
  }

  /// Formats a numeric value using comma (French PV style) or dot (scientific CSV).
  static String formatDecimal(double value, {int decimals = 2, bool comma = true}) {
    if (!value.isFinite) return '—';
    final s = value.toStringAsFixed(decimals);
    return comma ? s.replaceAll('.', ',') : s;
  }

  /// Evaluates a cubic Bézier curve at parameter `u` in [0, 1].
  static Offset evalCubicBezier(Offset p0, Offset p1, Offset p2, Offset p3, double u) {
    final iu = 1.0 - u;
    final iu2 = iu * iu;
    final u2 = u * u;
    return Offset(
      iu2 * iu * p0.dx + 3 * iu2 * u * p1.dx + 3 * iu * u2 * p2.dx + u2 * u * p3.dx,
      iu2 * iu * p0.dy + 3 * iu2 * u * p1.dy + 3 * iu * u2 * p2.dy + u2 * u * p3.dy,
    );
  }

  /// Evaluates the first derivative (tangent vector) of a cubic Bézier at `u` in [0, 1].
  static Offset evalCubicBezierTangent(Offset p0, Offset p1, Offset p2, Offset p3, double u) {
    final iu = 1.0 - u;
    final d0 = p1 - p0;
    final d1 = p2 - p1;
    final d2 = p3 - p2;
    return Offset(
      3 * (iu * iu * d0.dx + 2 * iu * u * d1.dx + u * u * d2.dx),
      3 * (iu * iu * d0.dy + 2 * iu * u * d1.dy + u * u * d2.dy),
    );
  }

  /// Computes linear Heat Input Q (kJ/mm) per EN 1011-1 / ISO 15614.
  ///
  /// [speedMPerMin] is welding travel speed in m/min (matches form input unit).
  /// [thermalEfficiencyK] default is 1.0 for SAW (121), 0.8 for MIG/MAG/MMA, 0.6 for TIG.
  ///
  /// Formula: Q = k * (U * I * 60) / (v_m_per_min * 1_000_000) = k * 6e-5 * U * I / v
  static double? computeHeatInputKjMm({
    required double? voltageV,
    required double? currentA,
    required double? speedMPerMin,
    double thermalEfficiencyK = 1.0,
  }) {
    if (voltageV == null || currentA == null || speedMPerMin == null) return null;
    if (voltageV <= 0 || currentA <= 0 || speedMPerMin <= 0 || thermalEfficiencyK <= 0) {
      return null;
    }
    return thermalEfficiencyK * 6e-5 * voltageV * currentA / speedMPerMin;
  }

  /// Returns recommended EN 1011-1 thermal efficiency factor k for common processes.
  static double thermalEfficiencyForProcess(String process) {
    final p = process.toUpperCase();
    if (p.contains('SAW') || p.contains('121') || p.contains('122')) return 1.0;
    if (p.contains('TIG') || p.contains('141') || p.contains('GTAW') || p.contains('PLASMA') || p.contains('15')) {
      return 0.6;
    }
    return 0.8; // MIG/MAG (131/135/136/138), MMA/SMAW (111)
  }

  /// Computes left & right intersections between EXT and INT cubic Bézier fusion lines.
  /// Uses a coarse grid scan followed by 3 local refinement passes for sub-pixel accuracy.
  static List<Offset> computeFusionIntersectionsNorm({
    required Offset extLeft,
    required Offset extFlankLeft1,
    required Offset extFlankLeft2,
    required Offset extRight,
    required Offset extFlankRight1,
    required Offset extFlankRight2,
    required Offset extDeep,
    required Offset intLeft,
    required Offset intFlankLeft1,
    required Offset intFlankLeft2,
    required Offset intRight,
    required Offset intFlankRight1,
    required Offset intFlankRight2,
    required Offset intDeep,
  }) {
    Offset evalExt(double t) {
      if (t <= 0.5) {
        return evalCubicBezier(extLeft, extFlankLeft1, extFlankLeft2, extDeep, t * 2.0);
      }
      return evalCubicBezier(extDeep, extFlankRight1, extFlankRight2, extRight, (t - 0.5) * 2.0);
    }

    Offset evalInt(double t) {
      if (t <= 0.5) {
        return evalCubicBezier(intLeft, intFlankLeft1, intFlankLeft2, intDeep, t * 2.0);
      }
      return evalCubicBezier(intDeep, intFlankRight1, intFlankRight2, intRight, (t - 0.5) * 2.0);
    }

    Offset findClosest(double tMin, double tMax, double uMin, double uMax) {
      double bestT = (tMin + tMax) / 2;
      double bestU = (uMin + uMax) / 2;
      double minDist = double.infinity;

      // Coarse scan (64 x 64)
      const coarseSteps = 64;
      for (int i = 0; i <= coarseSteps; i++) {
        final t = tMin + (tMax - tMin) * (i / coarseSteps);
        final pE = evalExt(t);
        for (int j = 0; j <= coarseSteps; j++) {
          final u = uMin + (uMax - uMin) * (j / coarseSteps);
          final pI = evalInt(u);
          final dx = pE.dx - pI.dx;
          final dy = pE.dy - pI.dy;
          final d = dx * dx + dy * dy;
          if (d < minDist) {
            minDist = d;
            bestT = t;
            bestU = u;
          }
        }
      }

      // 3 local refinement passes (window shrinks 5x per pass -> ~1e-4 precision)
      double tHalf = (tMax - tMin) / coarseSteps;
      double uHalf = (uMax - uMin) / coarseSteps;
      const refineSteps = 12;
      for (int pass = 0; pass < 3; pass++) {
        final rTMin = math.max(tMin, bestT - tHalf);
        final rTMax = math.min(tMax, bestT + tHalf);
        final rUMin = math.max(uMin, bestU - uHalf);
        final rUMax = math.min(uMax, bestU + uHalf);
        for (int i = 0; i <= refineSteps; i++) {
          final t = rTMin + (rTMax - rTMin) * (i / refineSteps);
          final pE = evalExt(t);
          for (int j = 0; j <= refineSteps; j++) {
            final u = rUMin + (rUMax - rUMin) * (j / refineSteps);
            final pI = evalInt(u);
            final dx = pE.dx - pI.dx;
            final dy = pE.dy - pI.dy;
            final d = dx * dx + dy * dy;
            if (d < minDist) {
              minDist = d;
              bestT = t;
              bestU = u;
            }
          }
        }
        tHalf *= 0.25;
        uHalf *= 0.25;
      }

      final pE = evalExt(bestT);
      final pI = evalInt(bestU);
      return Offset((pE.dx + pI.dx) / 2.0, (pE.dy + pI.dy) / 2.0);
    }

    final leftInt = findClosest(0.0, 0.5, 0.0, 0.5);
    final rightInt = findClosest(0.5, 1.0, 0.5, 1.0);
    return [leftInt, rightInt];
  }

  /// Evaluates exact left and right X coordinates of a bead fusion contour at [yTarget]
  /// using coarse scan + local refinement.
  static (double, double) evalBeadEndpointsAtY({
    required double yTarget,
    required Offset toeLeft,
    required Offset flankLeft1,
    required Offset flankLeft2,
    required Offset deep,
    required Offset flankRight1,
    required Offset flankRight2,
    required Offset toeRight,
  }) {
    double findXOnBranch(Offset p0, Offset p1, Offset p2, Offset p3) {
      double bestU = 0.0;
      double minDist = double.infinity;
      const steps = 80;
      for (int i = 0; i <= steps; i++) {
        final u = i / steps;
        final pt = evalCubicBezier(p0, p1, p2, p3, u);
        final dist = (pt.dy - yTarget).abs();
        if (dist < minDist) {
          minDist = dist;
          bestU = u;
        }
      }
      // Refine locally
      double half = 1.0 / steps;
      for (int pass = 0; pass < 3; pass++) {
        final u0 = math.max(0.0, bestU - half);
        final u1 = math.min(1.0, bestU + half);
        for (int i = 0; i <= 16; i++) {
          final u = u0 + (u1 - u0) * (i / 16);
          final pt = evalCubicBezier(p0, p1, p2, p3, u);
          final dist = (pt.dy - yTarget).abs();
          if (dist < minDist) {
            minDist = dist;
            bestU = u;
          }
        }
        half *= 0.25;
      }
      return evalCubicBezier(p0, p1, p2, p3, bestU).dx;
    }

    final x1 = findXOnBranch(toeLeft, flankLeft1, flankLeft2, deep);
    final x2 = findXOnBranch(deep, flankRight1, flankRight2, toeRight);
    return (x1 < x2 ? x1 : x2, x1 > x2 ? x1 : x2);
  }

  /// Computes polygon area (in mm²) using the shoelace formula (Green's theorem)
  /// over normalized coordinates scaled isotropically by [scaleX], [scaleY].
  static double _polygonAreaMm2(List<Offset> pts, double scaleX, double scaleY) {
    if (pts.length < 3) return 0.0;
    double sum = 0.0;
    for (int i = 0; i < pts.length; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % pts.length];
      sum += (a.dx * b.dy - b.dx * a.dy);
    }
    return 0.5 * sum.abs() * scaleX * scaleY;
  }

  /// Computes closed polygon of a bead half (penetration or cap) from two cubic Bézier segments.
  static List<Offset> _sampleTwoSegmentCurve(
    Offset pStart,
    Offset c1a,
    Offset c1b,
    Offset pMid,
    Offset c2a,
    Offset c2b,
    Offset pEnd, {
    int samplesPerSeg = 48,
  }) {
    final pts = <Offset>[];
    for (int i = 0; i <= samplesPerSeg; i++) {
      pts.add(evalCubicBezier(pStart, c1a, c1b, pMid, i / samplesPerSeg));
    }
    for (int i = 1; i <= samplesPerSeg; i++) {
      pts.add(evalCubicBezier(pMid, c2a, c2b, pEnd, i / samplesPerSeg));
    }
    return pts;
  }

  /// Computes weld toe angle in degrees at a toe point relative to the horizontal plate surface
  /// using the exact cubic Bézier tangent transformed into physical mm space.
  static double _computeToeAngleDeg({
    required Offset toe,
    required Offset ctrlNearToe,
    required Offset ctrlNearCrown,
    required Offset crown,
    required double scaleX,
    required double scaleY,
  }) {
    // Evaluate slightly inside the curve (u = 0.01) to avoid degenerate zero-length tangents
    // if the control handle sits exactly on the toe point.
    final tangentNorm = evalCubicBezierTangent(toe, ctrlNearToe, ctrlNearCrown, crown, 0.01);
    final dxMm = tangentNorm.dx * scaleX;
    final dyMm = tangentNorm.dy * scaleY;
    if (dxMm.abs() < 1e-9 && dyMm.abs() < 1e-9) return 0.0;
    final angleRad = math.atan2(dyMm.abs(), dxMm.abs());
    return angleRad * (180.0 / math.pi);
  }

  /// Computes real 2D overlap area (mm²) and max vertical overlap thickness (mm)
  /// between the EXT penetration region and the INT penetration region using
  /// vertical scanline integration across their shared X span.
  static (double areaMm2, double maxDepthMm) _computeRealOverlap({
    required WeldGeometryInput input,
    required double scaleX,
    required double scaleY,
  }) {
    final extMinX = math.min(input.extLeft.dx, input.extRight.dx);
    final extMaxX = math.max(input.extLeft.dx, input.extRight.dx);
    final intMinX = math.min(input.intLeft.dx, input.intRight.dx);
    final intMaxX = math.max(input.intLeft.dx, input.intRight.dx);

    final startX = math.max(extMinX, intMinX);
    final endX = math.min(extMaxX, intMaxX);
    if (endX <= startX) return (0.0, 0.0);

    // Build sampled lower boundary of EXT and upper boundary of INT
    final extPoly = _sampleTwoSegmentCurve(
      input.extLeft,
      input.extFlankLeft1,
      input.extFlankLeft2,
      input.extDeep,
      input.extFlankRight1,
      input.extFlankRight2,
      input.extRight,
      samplesPerSeg: 60,
    );
    final intPoly = _sampleTwoSegmentCurve(
      input.intLeft,
      input.intFlankLeft1,
      input.intFlankLeft2,
      input.intDeep,
      input.intFlankRight1,
      input.intFlankRight2,
      input.intRight,
      samplesPerSeg: 60,
    );

    // For a given x, find max Y (deepest point) of EXT segments crossing x
    double? maxYAtX(List<Offset> poly, double x) {
      double? best;
      for (int i = 0; i < poly.length - 1; i++) {
        final a = poly[i];
        final b = poly[i + 1];
        if ((a.dx <= x && b.dx >= x) || (b.dx <= x && a.dx >= x)) {
          final dx = b.dx - a.dx;
          final t = dx.abs() < 1e-9 ? 0.5 : ((x - a.dx) / dx).clamp(0.0, 1.0);
          final y = a.dy + t * (b.dy - a.dy);
          if (best == null || y > best) best = y;
        }
      }
      return best;
    }

    // For a given x, find min Y (highest point) of INT segments crossing x
    double? minYAtX(List<Offset> poly, double x) {
      double? best;
      for (int i = 0; i < poly.length - 1; i++) {
        final a = poly[i];
        final b = poly[i + 1];
        if ((a.dx <= x && b.dx >= x) || (b.dx <= x && a.dx >= x)) {
          final dx = b.dx - a.dx;
          final t = dx.abs() < 1e-9 ? 0.5 : ((x - a.dx) / dx).clamp(0.0, 1.0);
          final y = a.dy + t * (b.dy - a.dy);
          if (best == null || y < best) best = y;
        }
      }
      return best;
    }

    const slices = 160;
    final dxNorm = (endX - startX) / slices;
    double areaNorm = 0.0;
    double maxDepthNorm = 0.0;

    for (int i = 0; i < slices; i++) {
      final x = startX + (i + 0.5) * dxNorm;
      final yExt = maxYAtX(extPoly, x);
      final yInt = minYAtX(intPoly, x);
      if (yExt != null && yInt != null) {
        // Plate extends from epTop.dy (smaller Y) to epBottom.dy (larger Y).
        // EXT penetrates downward to yExt; INT penetrates upward to yInt.
        final overlapNorm = yExt - yInt;
        if (overlapNorm > 0) {
          areaNorm += overlapNorm * dxNorm;
          if (overlapNorm > maxDepthNorm) maxDepthNorm = overlapNorm;
        }
      }
    }

    return (areaNorm * scaleX * scaleY, maxDepthNorm * scaleY);
  }

  /// Evaluates weld seam dimensional compliance strictly against
  /// **API Specification 5L, 46th Edition (April 2018, incl. Errata 1)**.
  ///
  /// Uses [specifiedWallThicknessMm] (`t`, nominal thickness) per API 5L tables.
  /// If omitted or invalid, falls back to [metrics.epReelMm] and marks
  /// `usedNominalThickness = false` so the distinction remains explicit.
  static Api5lComplianceResult evaluateApi5lCompliance({
    required WeldGeometryMetrics metrics,
    double? specifiedWallThicknessMm,
    Api5lProfile profile = Api5lProfile.standard,
    bool isPipeEnd = false,
    double? radialOffsetMm,
    double? undercutMm,
  }) {
    final nomValid = specifiedWallThicknessMm != null &&
        specifiedWallThicknessMm.isFinite &&
        specifiedWallThicknessMm > 0;
    final usedNominal = nomValid;
    final t = nomValid ? specifiedWallThicknessMm : metrics.epReelMm;

    if (!metrics.getIsValid || t <= 0) {
      return Api5lComplianceResult(
        profile: profile,
        isPipeEnd: isPipeEnd,
        usedNominalThickness: usedNominal,
        referenceThicknessMm: t > 0 ? t : 0.0,
        maxSurepExtMm: 0.0,
        maxSurepIntMm: 0.0,
        maxDesaxageMm: 0.0,
        maxRadialOffsetMm: 0.0,
        overallStatus: Api5lStatus.invalidInput,
        items: const [
          Api5lCheckItem(
            clause: 'API 5L § 9.13',
            label: 'Étalonnage / Épaisseur spécifiée t',
            status: Api5lStatus.invalidInput,
            note: 'Épaisseur réelle et/ou repères d\'étalonnage invalides.',
          ),
        ],
      );
    }

    // Table 16 (§ 9.13.2.2) — Max weld bead height (except at pipe ends)
    final double maxExtMm = isPipeEnd ? 0.5 : (t <= 13.0 ? 3.5 : 4.5);
    final double maxIntMm = isPipeEnd ? 0.5 : 3.5;

    // § 9.13.3 — Max misalignment of SAW/COW weld beads (Fig. 4d / 4e)
    final double maxMisalignMm = t <= 20.0 ? 3.0 : 4.0;

    // § 9.13.1 — Max radial offset of strip/plate edges (Table 14 / J.5 / N.5)
    final double maxRadialMm;
    if (profile == Api5lProfile.annexJ || profile == Api5lProfile.annexN) {
      if (t <= 13.0) {
        maxRadialMm = 1.3;
      } else if (t <= 20.0) {
        maxRadialMm = 0.1 * t;
      } else {
        maxRadialMm = 2.0;
      }
    } else {
      if (t <= 15.0) {
        maxRadialMm = 1.5;
      } else if (t <= 25.0) {
        maxRadialMm = 0.1 * t;
      } else {
        maxRadialMm = 2.5;
      }
    }

    final items = <Api5lCheckItem>[];

    // 1. External bead height (§ 9.13.2.2 a, d, e / Table 16)
    final extStatus = (metrics.surepExtMm < 0 || metrics.surepExtMm > maxExtMm)
        ? Api5lStatus.fail
        : Api5lStatus.pass;
    items.add(Api5lCheckItem(
      clause: isPipeEnd ? '§ 9.13.2.2 e)' : '§ 9.13.2.2 a), d) / Table 16',
      label: 'Surépaisseur EXT',
      measuredMm: metrics.surepExtMm,
      minAllowedMm: 0.0,
      maxAllowedMm: maxExtMm,
      status: extStatus,
      note: metrics.surepExtMm < 0
          ? 'Sous-épaisseur / sommet sous la surface adjacente.'
          : (metrics.surepExtMm > maxExtMm ? 'Dépasse la hauteur maximale autorisée (meulage possible).' : 'Conforme'),
    ));

    // 2. Internal bead height (§ 9.13.2.2 a, c / Table 16)
    final intStatus = (metrics.surepIntMm < 0 || metrics.surepIntMm > maxIntMm)
        ? Api5lStatus.fail
        : Api5lStatus.pass;
    items.add(Api5lCheckItem(
      clause: isPipeEnd ? '§ 9.13.2.2 c)' : '§ 9.13.2.2 a), c) / Table 16',
      label: 'Surépaisseur INT',
      measuredMm: metrics.surepIntMm,
      minAllowedMm: 0.0,
      maxAllowedMm: maxIntMm,
      status: intStatus,
      note: metrics.surepIntMm < 0
          ? 'Sous-épaisseur / sommet sous la surface adjacente.'
          : (metrics.surepIntMm > maxIntMm ? 'Dépasse la hauteur maximale autorisée (meulage possible).' : 'Conforme'),
    ));

    // 3. Misalignment (§ 9.13.3 / Fig. 4 d)
    final misStatus = metrics.desaxageMm > maxMisalignMm ? Api5lStatus.fail : Api5lStatus.pass;
    items.add(Api5lCheckItem(
      clause: '§ 9.13.3 / Fig. 4 d)',
      label: 'Désaxage des cordons',
      measuredMm: metrics.desaxageMm,
      minAllowedMm: 0.0,
      maxAllowedMm: maxMisalignMm,
      status: misStatus,
      note: misStatus == Api5lStatus.fail
          ? 'Dépasse la limite de ${maxMisalignMm.toStringAsFixed(1)} mm pour t = ${t.toStringAsFixed(2)} mm.'
          : 'Conforme (sous réserve de fusion complète confirmée par CND).',
    ));

    // 4. Fusion & complete penetration (§ 9.13.3 / § 10.2.5)
    final fusionStatus = metrics.hasLackOfFusion ? Api5lStatus.fail : Api5lStatus.pass;
    items.add(Api5lCheckItem(
      clause: '§ 9.13.3 / § 10.2.5',
      label: 'Fusion / Recouvrement 2D',
      measuredMm: metrics.actualOverlapDepthMm,
      minAllowedMm: 0.0,
      status: fusionStatus,
      note: metrics.hasMisalignmentOverlapGap
          ? 'Alerte : pExt+pInt > t mais recouvrement 2D réel nul.'
          : (metrics.hasLackOfFusion
              ? 'Interpénétration signée ≤ 0 mm (risque manque de fusion).'
              : 'Recouvrement géométrique effectif détecté.'),
    ));

    // 5. Optional Radial Offset / Hi-Lo (§ 9.13.1 / Table 14, J.5, N.5)
    final effectiveRadial = radialOffsetMm ?? metrics.radialOffsetMaxMm;
    if (effectiveRadial != null && effectiveRadial.isFinite) {
      final roStatus = effectiveRadial > maxRadialMm ? Api5lStatus.fail : Api5lStatus.pass;
      final tableName = profile == Api5lProfile.annexJ
          ? 'Table J.5'
          : (profile == Api5lProfile.annexN ? 'Table N.5' : 'Table 14');
      items.add(Api5lCheckItem(
        clause: '§ 9.13.1 / $tableName',
        label: 'Décalage radial (Hi-Lo)',
        measuredMm: effectiveRadial,
        minAllowedMm: 0.0,
        maxAllowedMm: maxRadialMm,
        status: roStatus,
        note: roStatus == Api5lStatus.fail ? 'Dépasse la limite $tableName.' : 'Conforme',
      ));
    } else {
      items.add(Api5lCheckItem(
        clause: '§ 9.13.1 / Fig. 4 b)',
        label: 'Décalage radial (Hi-Lo)',
        maxAllowedMm: maxRadialMm,
        status: Api5lStatus.notMeasured,
        note: 'Non mesuré (limite : ≤ ${maxRadialMm.toStringAsFixed(2)} mm).',
      ));
    }

    // 6. Optional Undercut (§ 9.10.2)
    final effectiveUndercut = undercutMm ?? metrics.undercutDepthMm;
    if (effectiveUndercut != null && effectiveUndercut.isFinite) {
      final Api5lStatus ucStatus;
      final String ucNote;
      if (effectiveUndercut <= 0.4) {
        ucStatus = Api5lStatus.pass;
        ucNote = 'Acceptable quelle que soit la longueur (§ 9.10.2 a).';
      } else if (effectiveUndercut <= 0.8 && effectiveUndercut <= 0.1 * t) {
        ucStatus = Api5lStatus.conditional;
        ucNote = 'Acceptable sous conditions : long. ≤ 0,5t et max 2 / 300 mm (§ 9.10.2 b).';
      } else {
        ucStatus = Api5lStatus.fail;
        ucNote = 'Classé défaut (§ 9.10.2 c).';
      }
      items.add(Api5lCheckItem(
        clause: '§ 9.10.2',
        label: 'Caniveau (Undercut)',
        measuredMm: effectiveUndercut,
        minAllowedMm: 0.0,
        maxAllowedMm: math.min(0.8, 0.1 * t),
        status: ucStatus,
        note: ucNote,
      ));
    }

    // Overall status
    final hasFail = items.any((i) => i.status == Api5lStatus.fail);
    final hasCond = items.any((i) => i.status == Api5lStatus.conditional);
    final overall = hasFail
        ? Api5lStatus.fail
        : (hasCond ? Api5lStatus.conditional : Api5lStatus.pass);

    return Api5lComplianceResult(
      profile: profile,
      isPipeEnd: isPipeEnd,
      usedNominalThickness: usedNominal,
      referenceThicknessMm: t,
      maxSurepExtMm: maxExtMm,
      maxSurepIntMm: maxIntMm,
      maxDesaxageMm: maxMisalignMm,
      maxRadialOffsetMm: maxRadialMm,
      overallStatus: overall,
      items: items,
    );
  }

  /// Rotates a normalized coordinate into the local physical frame aligned with
  /// [epTiltDeg] (tangent u, normal v) centered on [origin].
  /// When [epTiltDeg] == 0, only X is scaled by [aspect] so behavior matches
  /// the legacy horizontal calculation bit-for-bit.
  static Offset _toLocalFrame(Offset p, Offset origin, double aspect, double cosT, double sinT) {
    final dx = (p.dx - origin.dx) * aspect;
    final dy = p.dy - origin.dy;
    return Offset(dx * cosT + dy * sinT, -dx * sinT + dy * cosT);
  }

  /// Transforms a point from the rotated local physical frame back into normalized
  /// image coordinates (0..1).
  static Offset _fromLocalFrame(Offset local, Offset origin, double aspect, double cosT, double sinT) {
    final dx = local.dx * cosT - local.dy * sinT;
    final dy = local.dx * sinT + local.dy * cosT;
    return Offset(origin.dx + dx / aspect, origin.dy + dy);
  }

  /// Main entry point: computes all calibrated primary and derived metrics in one pass.
  static WeldGeometryMetrics compute(WeldGeometryInput rawInput) {
    final epReelValid = rawInput.epReelMm != null && rawInput.epReelMm!.isFinite && rawInput.epReelMm! > 0;
    final safeAspect = (rawInput.imageAspect.isFinite && rawInput.imageAspect > 0) ? rawInput.imageAspect : 1.0;
    final tiltDeg = rawInput.epTiltDeg.isFinite ? rawInput.epTiltDeg.clamp(-45.0, 45.0) : 0.0;
    final hasTilt = tiltDeg.abs() > 1e-6;
    final tiltRad = tiltDeg * (math.pi / 180.0);
    final cosT = math.cos(tiltRad);
    final sinT = math.sin(tiltRad);
    final origin = rawInput.epTop;

    // Project all handles into the tilted orthonormal frame (u = tangent, v = normal).
    // In this frame, thickness lines are horizontal and scale is strictly isotropic (aspect = 1.0).
    WeldGeometryInput input;
    if (hasTilt) {
      Offset t(Offset p) => _toLocalFrame(p, origin, safeAspect, cosT, sinT);
      Offset? tn(Offset? p) => p == null ? null : t(p);
      input = WeldGeometryInput(
        epTop: t(rawInput.epTop),
        epBottom: t(rawInput.epBottom),
        extTop: t(rawInput.extTop),
        extLeft: t(rawInput.extLeft),
        extRight: t(rawInput.extRight),
        extDeep: t(rawInput.extDeep),
        extFlankLeft1: t(rawInput.extFlankLeft1),
        extFlankLeft2: t(rawInput.extFlankLeft2),
        extFlankRight1: t(rawInput.extFlankRight1),
        extFlankRight2: t(rawInput.extFlankRight2),
        extCapFlankLeft1: t(rawInput.extCapFlankLeft1),
        extCapFlankLeft2: t(rawInput.extCapFlankLeft2),
        extCapFlankRight1: t(rawInput.extCapFlankRight1),
        extCapFlankRight2: t(rawInput.extCapFlankRight2),
        intBottom: t(rawInput.intBottom),
        intLeft: t(rawInput.intLeft),
        intRight: t(rawInput.intRight),
        intDeep: t(rawInput.intDeep),
        intFlankLeft1: t(rawInput.intFlankLeft1),
        intFlankLeft2: t(rawInput.intFlankLeft2),
        intFlankRight1: t(rawInput.intFlankRight1),
        intFlankRight2: t(rawInput.intFlankRight2),
        intCapFlankLeft1: t(rawInput.intCapFlankLeft1),
        intCapFlankLeft2: t(rawInput.intCapFlankLeft2),
        intCapFlankRight1: t(rawInput.intCapFlankRight1),
        intCapFlankRight2: t(rawInput.intCapFlankRight2),
        manualInterLeft: tn(rawInput.manualInterLeft),
        manualInterRight: tn(rawInput.manualInterRight),
        hiLoExtLeft: tn(rawInput.hiLoExtLeft),
        hiLoExtRight: tn(rawInput.hiLoExtRight),
        hiLoIntLeft: tn(rawInput.hiLoIntLeft),
        hiLoIntRight: tn(rawInput.hiLoIntRight),
        undercutTop: tn(rawInput.undercutTop),
        undercutBottom: tn(rawInput.undercutBottom),
        epReelMm: rawInput.epReelMm,
        epTiltDeg: tiltDeg,
        imageAspect: 1.0,
        imageWidthPx: rawInput.imageWidthPx,
        imageHeightPx: rawInput.imageHeightPx,
        pdfImageHeightMm: rawInput.pdfImageHeightMm,
      );
    } else {
      input = rawInput;
    }

    final workAspect = hasTilt ? 1.0 : safeAspect;
    final epNormH = (input.epBottom.dy - input.epTop.dy).abs();
    final spanValid = epNormH > 0.005;
    final isValid = epReelValid && spanValid;

    final safeEpReel = epReelValid ? input.epReelMm! : 0.0;
    final safeNormH = epNormH > 0.0001 ? epNormH : 0.0001;

    final scaleY = isValid ? (safeEpReel / safeNormH) : 0.0;
    final scaleX = isValid ? (scaleY * workAspect) : 0.0;

    // Optional printed paper calibration
    final double? epPhotoPapierMm =
        (isValid && input.pdfImageHeightMm != null && input.pdfImageHeightMm! > 0)
            ? safeNormH * input.pdfImageHeightMm!
            : null;
    final double? grossissement =
        (epPhotoPapierMm != null && safeEpReel > 0) ? (epPhotoPapierMm / safeEpReel) : null;

    // Optional real spatial resolution (ISO 17025)
    final double? resY = (isValid && rawInput.imageHeightPx != null && rawInput.imageHeightPx! > 0)
        ? (scaleY / rawInput.imageHeightPx!)
        : null;
    final double? resX = (isValid && rawInput.imageWidthPx != null && rawInput.imageWidthPx! > 0)
        ? ((scaleY * safeAspect) / rawInput.imageWidthPx!)
        : null;
    final double? unc1Px = (resX != null && resY != null) ? math.max(resX, resY) : null;
    final double? unc2Px = unc1Px != null ? unc1Px * 2.0 : null;

    // Signed primary dimensions (screen Y grows downward: epTop < epBottom)
    final surepExtMm = (input.epTop.dy - input.extTop.dy) * scaleY;
    final surepIntMm = (input.intBottom.dy - input.epBottom.dy) * scaleY;

    final largeurExtMm = (input.extRight.dx - input.extLeft.dx).abs() * scaleX;
    final largeurIntMm = (input.intRight.dx - input.intLeft.dx).abs() * scaleX;

    final penetrationExtMm = (input.extDeep.dy - input.epTop.dy) * scaleY;
    final penetrationIntMm = (input.epBottom.dy - input.intDeep.dy) * scaleY;

    final penetrationExtPct = isValid ? (penetrationExtMm / safeEpReel) * 100.0 : 0.0;
    final penetrationIntPct = isValid ? (penetrationIntMm / safeEpReel) * 100.0 : 0.0;

    // Interpenetration: signed vertical overlap (negative reveals unfused central ligament!)
    final interpenetrationSignedMm = isValid ? ((penetrationExtMm + penetrationIntMm) - safeEpReel) : 0.0;
    final interpenetrationMm = interpenetrationSignedMm > 0 ? interpenetrationSignedMm : 0.0;

    // Fusion intersections (manual override or refined Bézier intersection)
    final autoInters = computeFusionIntersectionsNorm(
      extLeft: input.extLeft,
      extFlankLeft1: input.extFlankLeft1,
      extFlankLeft2: input.extFlankLeft2,
      extRight: input.extRight,
      extFlankRight1: input.extFlankRight1,
      extFlankRight2: input.extFlankRight2,
      extDeep: input.extDeep,
      intLeft: input.intLeft,
      intFlankLeft1: input.intFlankLeft1,
      intFlankLeft2: input.intFlankLeft2,
      intRight: input.intRight,
      intFlankRight1: input.intFlankRight1,
      intFlankRight2: input.intFlankRight2,
      intDeep: input.intDeep,
    );
    final interLeft = input.manualInterLeft ?? autoInters[0];
    final interRight = input.manualInterRight ?? autoInters[1];

    final yExtTargetNorm = math.min(interLeft.dy, interRight.dy);
    final yIntTargetNorm = math.max(interLeft.dy, interRight.dy);

    final (xExtL, xExtR) = evalBeadEndpointsAtY(
      yTarget: yExtTargetNorm,
      toeLeft: input.extLeft,
      flankLeft1: input.extFlankLeft1,
      flankLeft2: input.extFlankLeft2,
      deep: input.extDeep,
      flankRight1: input.extFlankRight1,
      flankRight2: input.extFlankRight2,
      toeRight: input.extRight,
    );
    final (xIntL, xIntR) = evalBeadEndpointsAtY(
      yTarget: yIntTargetNorm,
      toeLeft: input.intLeft,
      flankLeft1: input.intFlankLeft1,
      flankLeft2: input.intFlankLeft2,
      deep: input.intDeep,
      flankRight1: input.intFlankRight1,
      flankRight2: input.intFlankRight2,
      toeRight: input.intRight,
    );

    final xM1Norm = (xExtL + xExtR) / 2.0;
    final xM2Norm = (xIntL + xIntR) / 2.0;
    final desaxageMm = (xM1Norm - xM2Norm).abs() * scaleX;
    final desaxagePct = isValid ? (desaxageMm / safeEpReel) * 100.0 : 0.0;

    // Areas (mm²)
    final extCapPoly = _sampleTwoSegmentCurve(
      input.extLeft,
      input.extCapFlankLeft2,
      input.extCapFlankLeft1,
      input.extTop,
      input.extCapFlankRight2,
      input.extCapFlankRight1,
      input.extRight,
    );
    final extPenPoly = _sampleTwoSegmentCurve(
      input.extLeft,
      input.extFlankLeft1,
      input.extFlankLeft2,
      input.extDeep,
      input.extFlankRight1,
      input.extFlankRight2,
      input.extRight,
    );
    final intCapPoly = _sampleTwoSegmentCurve(
      input.intLeft,
      input.intCapFlankLeft2,
      input.intCapFlankLeft1,
      input.intBottom,
      input.intCapFlankRight2,
      input.intCapFlankRight1,
      input.intRight,
    );
    final intPenPoly = _sampleTwoSegmentCurve(
      input.intLeft,
      input.intFlankLeft1,
      input.intFlankLeft2,
      input.intDeep,
      input.intFlankRight1,
      input.intFlankRight2,
      input.intRight,
    );

    final areaExtCapMm2 = isValid ? _polygonAreaMm2(extCapPoly, scaleX, scaleY) : 0.0;
    final areaExtPenMm2 = isValid ? _polygonAreaMm2(extPenPoly, scaleX, scaleY) : 0.0;
    final areaExtTotalMm2 = areaExtCapMm2 + areaExtPenMm2;

    final areaIntCapMm2 = isValid ? _polygonAreaMm2(intCapPoly, scaleX, scaleY) : 0.0;
    final areaIntPenMm2 = isValid ? _polygonAreaMm2(intPenPoly, scaleX, scaleY) : 0.0;
    final areaIntTotalMm2 = areaIntCapMm2 + areaIntPenMm2;

    // Real 2D overlap area & max overlap depth
    final (overlapAreaMm2, actualOverlapDepthMm) = isValid
        ? _computeRealOverlap(input: input, scaleX: scaleX, scaleY: scaleY)
        : (0.0, 0.0);

    // Apparent dilution (%)
    final double? dilutionExtPct =
        (isValid && areaExtTotalMm2 > 1e-6) ? (areaExtPenMm2 / areaExtTotalMm2) * 100.0 : null;
    final double? dilutionIntPct =
        (isValid && areaIntTotalMm2 > 1e-6) ? (areaIntPenMm2 / areaIntTotalMm2) * 100.0 : null;

    // Weld toe angles (degrees)
    final toeAngleExtLeftDeg = isValid
        ? _computeToeAngleDeg(
            toe: input.extLeft,
            ctrlNearToe: input.extCapFlankLeft2,
            ctrlNearCrown: input.extCapFlankLeft1,
            crown: input.extTop,
            scaleX: scaleX,
            scaleY: scaleY,
          )
        : 0.0;
    final toeAngleExtRightDeg = isValid
        ? _computeToeAngleDeg(
            toe: input.extRight,
            ctrlNearToe: input.extCapFlankRight1,
            ctrlNearCrown: input.extCapFlankRight2,
            crown: input.extTop,
            scaleX: scaleX,
            scaleY: scaleY,
          )
        : 0.0;
    final toeAngleIntLeftDeg = isValid
        ? _computeToeAngleDeg(
            toe: input.intLeft,
            ctrlNearToe: input.intCapFlankLeft2,
            ctrlNearCrown: input.intCapFlankLeft1,
            crown: input.intBottom,
            scaleX: scaleX,
            scaleY: scaleY,
          )
        : 0.0;
    final toeAngleIntRightDeg = isValid
        ? _computeToeAngleDeg(
            toe: input.intRight,
            ctrlNearToe: input.intCapFlankRight1,
            ctrlNearCrown: input.intCapFlankRight2,
            crown: input.intBottom,
            scaleX: scaleX,
            scaleY: scaleY,
          )
        : 0.0;

    // Aspect ratio L / P
    final double? aspectRatioExt =
        (isValid && penetrationExtMm > 0.01) ? (largeurExtMm / penetrationExtMm) : null;
    final double? aspectRatioInt =
        (isValid && penetrationIntMm > 0.01) ? (largeurIntMm / penetrationIntMm) : null;

    // Signed symmetry offset (crown X minus toe midpoint X)
    final symmetryExtMm = (input.extTop.dx - (input.extLeft.dx + input.extRight.dx) / 2.0) * scaleX;
    final symmetryIntMm = (input.intBottom.dx - (input.intLeft.dx + input.intRight.dx) / 2.0) * scaleX;

    // Optional API 5L § 9.13.1 radial offset (Hi-Lo, Fig. 4 b repères 1 & 4)
    final double? radialOffsetExtMm =
        (isValid && input.hiLoExtLeft != null && input.hiLoExtRight != null)
            ? (input.hiLoExtLeft!.dy - input.hiLoExtRight!.dy).abs() * scaleY
            : null;
    final double? radialOffsetIntMm =
        (isValid && input.hiLoIntLeft != null && input.hiLoIntRight != null)
            ? (input.hiLoIntLeft!.dy - input.hiLoIntRight!.dy).abs() * scaleY
            : null;
    final double? radialOffsetMaxMm = (radialOffsetExtMm != null && radialOffsetIntMm != null)
        ? math.max(radialOffsetExtMm, radialOffsetIntMm)
        : (radialOffsetExtMm ?? radialOffsetIntMm);

    // Optional API 5L § 9.10.2 undercut depth
    final double? undercutDepthMm =
        (isValid && input.undercutTop != null && input.undercutBottom != null)
            ? (input.undercutBottom!.dy - input.undercutTop!.dy).abs() * scaleY
            : null;

    // Defect flags
    final hasConcaveCapExt = isValid && surepExtMm < 0;
    final hasConcaveCapInt = isValid && surepIntMm < 0;
    final hasInvalidPenExt = isValid && penetrationExtMm <= 0;
    final hasInvalidPenInt = isValid && penetrationIntMm <= 0;
    final hasLackOfFusion = isValid && (interpenetrationSignedMm <= 0 || overlapAreaMm2 <= 0);
    final hasMisalignmentOverlapGap = isValid && interpenetrationSignedMm > 0 && overlapAreaMm2 <= 0.01;

    // Reliability self-audit warnings (ISO 17025)
    final warnings = <String>[];
    if (!epReelValid) {
      warnings.add('Épaisseur réelle invalide ou manquante (> 0 mm requis).');
    }
    if (!spanValid) {
      warnings.add('Repères jaunes d\'épaisseur trop rapprochés.');
    }
    if (input.epBottom.dy <= input.epTop.dy) {
      warnings.add('Surfaces inversées : le repère bas (INT) est au-dessus du repère haut (EXT).');
    }
    if (input.extRight.dx <= input.extLeft.dx) {
      warnings.add('Pieds de cordon EXT inversés (gauche ≥ droite).');
    }
    if (input.intRight.dx <= input.intLeft.dx) {
      warnings.add('Pieds de cordon INT inversés (gauche ≥ droite).');
    }
    if (input.imageWidthPx == null || input.imageHeightPx == null) {
      warnings.add('Dimensions pixels image non chargées : résolution mm/px indisponible.');
    }
    if (isValid && (aspectRatioExt != null && (aspectRatioExt > 8.0 || aspectRatioExt < 0.25))) {
      warnings.add('Ratio L/P EXT inhabituel (${aspectRatioExt.toStringAsFixed(2)}) : vérifier le ratio d\'image et les repères.');
    }
    if (isValid && hasMisalignmentOverlapGap) {
      warnings.add('Désaxage critique : pExt + pInt > t mais recouvrement 2D réel nul.');
    }

    return WeldGeometryMetrics(
      isValidEpReel: epReelValid,
      isValidThicknessSpan: spanValid,
      getIsValid: isValid,
      epReelMm: safeEpReel,
      epTiltDeg: tiltDeg,
      epNormH: safeNormH,
      scaleRealMmPerNormY: scaleY,
      scaleRealMmPerNormX: hasTilt ? (scaleY * safeAspect) : scaleX,
      epPhotoPapierMm: epPhotoPapierMm,
      grossissement: grossissement,
      resolutionXmmPerPx: resX,
      resolutionYmmPerPx: resY,
      uncertainty1PxMm: unc1Px,
      uncertainty2PxMm: unc2Px,
      surepExtMm: surepExtMm,
      surepIntMm: surepIntMm,
      largeurExtMm: largeurExtMm,
      largeurIntMm: largeurIntMm,
      penetrationExtMm: penetrationExtMm,
      penetrationIntMm: penetrationIntMm,
      penetrationExtPct: penetrationExtPct,
      penetrationIntPct: penetrationIntPct,
      interpenetrationSignedMm: interpenetrationSignedMm,
      interpenetrationMm: interpenetrationMm,
      actualOverlapDepthMm: actualOverlapDepthMm,
      overlapAreaMm2: overlapAreaMm2,
      interLeft: hasTilt ? _fromLocalFrame(interLeft, origin, safeAspect, cosT, sinT) : interLeft,
      interRight: hasTilt ? _fromLocalFrame(interRight, origin, safeAspect, cosT, sinT) : interRight,
      yExtTargetNorm: yExtTargetNorm,
      yIntTargetNorm: yIntTargetNorm,
      xExtLNorm: xExtL,
      xExtRNorm: xExtR,
      xIntLNorm: xIntL,
      xIntRNorm: xIntR,
      xM1Norm: xM1Norm,
      xM2Norm: xM2Norm,
      desaxageMm: desaxageMm,
      desaxagePct: desaxagePct,
      areaExtCapMm2: areaExtCapMm2,
      areaExtPenMm2: areaExtPenMm2,
      areaExtTotalMm2: areaExtTotalMm2,
      areaIntCapMm2: areaIntCapMm2,
      areaIntPenMm2: areaIntPenMm2,
      areaIntTotalMm2: areaIntTotalMm2,
      dilutionExtPct: dilutionExtPct,
      dilutionIntPct: dilutionIntPct,
      toeAngleExtLeftDeg: toeAngleExtLeftDeg,
      toeAngleExtRightDeg: toeAngleExtRightDeg,
      toeAngleIntLeftDeg: toeAngleIntLeftDeg,
      toeAngleIntRightDeg: toeAngleIntRightDeg,
      aspectRatioExt: aspectRatioExt,
      aspectRatioInt: aspectRatioInt,
      symmetryExtMm: symmetryExtMm,
      symmetryIntMm: symmetryIntMm,
      radialOffsetExtMm: radialOffsetExtMm,
      radialOffsetIntMm: radialOffsetIntMm,
      radialOffsetMaxMm: radialOffsetMaxMm,
      undercutDepthMm: undercutDepthMm,
      hasConcaveCapExt: hasConcaveCapExt,
      hasConcaveCapInt: hasConcaveCapInt,
      hasLackOfFusion: hasLackOfFusion,
      hasInvalidPenetrationExt: hasInvalidPenExt,
      hasInvalidPenetrationInt: hasInvalidPenInt,
      hasMisalignmentOverlapGap: hasMisalignmentOverlapGap,
      reliabilityWarnings: warnings,
    );
  }
}
