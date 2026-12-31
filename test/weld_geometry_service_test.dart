import 'package:flutter_test/flutter_test.dart';
import 'package:macrographique/services/weld_geometry_service.dart';

/// Builds a symmetric straight-flanked (triangular/rhomboidal) test geometry
/// where exact analytical values can be verified by hand.
WeldGeometryInput _makeInput({
  double? epReelMm = 10.0,
  double imageAspect = 1.0,
  int? imageWidthPx,
  int? imageHeightPx,
  double? pdfImageHeightMm,
  Offset epTop = const Offset(0.5, 0.3),
  Offset epBottom = const Offset(0.5, 0.7),
  Offset extTop = const Offset(0.5, 0.2),
  Offset extLeft = const Offset(0.3, 0.3),
  Offset extRight = const Offset(0.7, 0.3),
  Offset extDeep = const Offset(0.5, 0.55),
  Offset intBottom = const Offset(0.5, 0.8),
  Offset intLeft = const Offset(0.3, 0.7),
  Offset intRight = const Offset(0.7, 0.7),
  Offset intDeep = const Offset(0.5, 0.45),
}) {
  Offset lerp(Offset a, Offset b, double t) => Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);

  return WeldGeometryInput(
    epTop: epTop,
    epBottom: epBottom,
    extTop: extTop,
    extLeft: extLeft,
    extRight: extRight,
    extDeep: extDeep,
    extFlankLeft1: lerp(extLeft, extDeep, 1 / 3),
    extFlankLeft2: lerp(extLeft, extDeep, 2 / 3),
    extFlankRight1: lerp(extDeep, extRight, 1 / 3),
    extFlankRight2: lerp(extDeep, extRight, 2 / 3),
    extCapFlankLeft1: lerp(extTop, extLeft, 1 / 3),
    extCapFlankLeft2: lerp(extTop, extLeft, 2 / 3),
    extCapFlankRight1: lerp(extRight, extTop, 1 / 3),
    extCapFlankRight2: lerp(extRight, extTop, 2 / 3),
    intBottom: intBottom,
    intLeft: intLeft,
    intRight: intRight,
    intDeep: intDeep,
    intFlankLeft1: lerp(intLeft, intDeep, 1 / 3),
    intFlankLeft2: lerp(intLeft, intDeep, 2 / 3),
    intFlankRight1: lerp(intDeep, intRight, 1 / 3),
    intFlankRight2: lerp(intDeep, intRight, 2 / 3),
    intCapFlankLeft1: lerp(intBottom, intLeft, 1 / 3),
    intCapFlankLeft2: lerp(intBottom, intLeft, 2 / 3),
    intCapFlankRight1: lerp(intRight, intBottom, 1 / 3),
    intCapFlankRight2: lerp(intRight, intBottom, 2 / 3),
    epReelMm: epReelMm,
    imageAspect: imageAspect,
    imageWidthPx: imageWidthPx,
    imageHeightPx: imageHeightPx,
    pdfImageHeightMm: pdfImageHeightMm,
  );
}

void main() {
  group('WeldGeometryService.parseDecimal', () {
    test('handles French comma, dot, spaces, and units', () {
      expect(WeldGeometryService.parseDecimal('12,34'), 12.34);
      expect(WeldGeometryService.parseDecimal('12.34 mm'), 12.34);
      expect(WeldGeometryService.parseDecimal('1,85 FOIS'), 1.85);
      expect(WeldGeometryService.parseDecimal('55,89 %'), 55.89);
      expect(WeldGeometryService.parseDecimal(' -1,20 '), -1.20);
      expect(WeldGeometryService.parseDecimal(''), isNull);
      expect(WeldGeometryService.parseDecimal('abc'), isNull);
      expect(WeldGeometryService.parseDecimal(null), isNull);
    });
  });

  group('WeldGeometryService calibration & audit fixes', () {
    test('rejects missing or zero epReel instead of silent 11.0 fallback', () {
      final missing = WeldGeometryService.compute(_makeInput(epReelMm: null));
      expect(missing.isValidEpReel, isFalse);
      expect(missing.getIsValid, isFalse);
      expect(missing.epReelMm, 0.0);

      final zero = WeldGeometryService.compute(_makeInput(epReelMm: 0));
      expect(zero.isValidEpReel, isFalse);
      expect(zero.getIsValid, isFalse);

      final negative = WeldGeometryService.compute(_makeInput(epReelMm: -5));
      expect(negative.isValidEpReel, isFalse);
    });

    test('preserves negative signed reinforcement for concave caps', () {
      // extTop below epTop (0.33 > 0.30) => concavity of -0.75 mm (scaleY = 10 / 0.4 = 25 mm/unit)
      final m = WeldGeometryService.compute(_makeInput(
        extTop: const Offset(0.5, 0.33),
        intBottom: const Offset(0.5, 0.68), // above epBottom (0.70) => -0.50 mm
      ));

      expect(m.surepExtMm, closeTo(-0.75, 1e-4));
      expect(m.surepIntMm, closeTo(-0.50, 1e-4));
      expect(m.hasConcaveCapExt, isTrue);
      expect(m.hasConcaveCapInt, isTrue);
    });

    test('detects lack of fusion with negative signed interpenetration', () {
      // epTop=0.3, epBottom=0.7 (t=10mm => scaleY=25)
      // extDeep=0.46 => pExt=4mm (40%), intDeep=0.54 => pInt=4mm (40%)
      // signed interp = 4 + 4 - 10 = -2mm
      final m = WeldGeometryService.compute(_makeInput(
        extDeep: const Offset(0.5, 0.46),
        intDeep: const Offset(0.5, 0.54),
      ));

      expect(m.penetrationExtMm, closeTo(4.0, 1e-4));
      expect(m.penetrationIntMm, closeTo(4.0, 1e-4));
      expect(m.interpenetrationSignedMm, closeTo(-2.0, 1e-4));
      expect(m.interpenetrationMm, 0.0);
      expect(m.hasLackOfFusion, isTrue);
      expect(m.overlapAreaMm2, closeTo(0.0, 1e-4));
    });

    test('flags misalignment overlap gap when pExt+pInt > t but beads do not overlap in 2D', () {
      // Shift EXT far left and INT far right so they never overlap horizontally
      final m = WeldGeometryService.compute(_makeInput(
        extTop: const Offset(0.2, 0.2),
        extLeft: const Offset(0.1, 0.3),
        extRight: const Offset(0.3, 0.3),
        extDeep: const Offset(0.2, 0.55), // pExt = 6.25 mm
        intBottom: const Offset(0.8, 0.8),
        intLeft: const Offset(0.7, 0.7),
        intRight: const Offset(0.9, 0.7),
        intDeep: const Offset(0.8, 0.45), // pInt = 6.25 mm
      ));

      expect(m.interpenetrationSignedMm, closeTo(2.5, 1e-3));
      expect(m.overlapAreaMm2, closeTo(0.0, 1e-3));
      expect(m.hasMisalignmentOverlapGap, isTrue);
      expect(m.hasLackOfFusion, isTrue);
    });
  });

  group('WeldGeometryService analytical zero-click metrics', () {
    test('computes exact triangular areas, dilution, toe angles, aspect ratio, symmetry, and resolution', () {
      // epTop=0.3, epBottom=0.7 => epNormH=0.4, epReel=10mm => scaleY=scaleX=25 mm/unit
      // EXT cap triangle: base = 0.4*25 = 10mm, height = 0.1*25 = 2.5mm => area = 12.5 mm²
      // EXT pen triangle: base = 10mm, height = 0.25*25 = 6.25mm => area = 31.25 mm²
      // Total EXT = 43.75 mm², dilution = 31.25 / 43.75 * 100 = 71.4286%
      // Toe angle = atan(2.5 / 5.0) = atan(0.5) ≈ 26.565°
      // Aspect ratio L/P = 10 / 6.25 = 1.6
      final m = WeldGeometryService.compute(_makeInput(
        imageWidthPx: 1000,
        imageHeightPx: 1000,
        pdfImageHeightMm: 50.0,
      ));

      expect(m.getIsValid, isTrue);
      expect(m.largeurExtMm, closeTo(10.0, 1e-3));
      expect(m.penetrationExtMm, closeTo(6.25, 1e-3));
      expect(m.areaExtCapMm2, closeTo(12.5, 0.05));
      expect(m.areaExtPenMm2, closeTo(31.25, 0.05));
      expect(m.areaExtTotalMm2, closeTo(43.75, 0.1));
      expect(m.dilutionExtPct, closeTo(71.43, 0.2));
      expect(m.toeAngleExtLeftDeg, closeTo(26.57, 0.5));
      expect(m.toeAngleExtRightDeg, closeTo(26.57, 0.5));
      expect(m.aspectRatioExt, closeTo(1.6, 1e-3));
      expect(m.symmetryExtMm, closeTo(0.0, 1e-4));
      expect(m.interpenetrationSignedMm, closeTo(2.5, 1e-3));
      expect(m.overlapAreaMm2, greaterThan(0.0));
      expect(m.actualOverlapDepthMm, closeTo(2.5, 0.1));
      expect(m.hasLackOfFusion, isFalse);

      // ISO 17025 spatial resolution: 25 mm/unit / 1000 px = 0.025 mm/px
      expect(m.resolutionXmmPerPx, closeTo(0.025, 1e-5));
      expect(m.resolutionYmmPerPx, closeTo(0.025, 1e-5));
      expect(m.uncertainty1PxMm, closeTo(0.025, 1e-5));
      expect(m.uncertainty2PxMm, closeTo(0.05, 1e-5));

      // Printed paper magnification: epPhoto = 0.4 * 50 = 20mm => G = 20 / 10 = 2.0x
      expect(m.epPhotoPapierMm, closeTo(20.0, 1e-4));
      expect(m.grossissement, closeTo(2.0, 1e-4));

      final map = m.toScientificMap();
      expect(map['isValid'], isTrue);
      expect(map['epReelMm'], 10.0);
    });

    test('computes EN 1011-1 heat input accurately for m/min travel speed', () {
      // U=30V, I=600A, v=1.0 m/min (16.667 mm/s), k=1.0 (SAW) => Q = 1.08 kJ/mm
      final qSaw = WeldGeometryService.computeHeatInputKjMm(
        voltageV: 30,
        currentA: 600,
        speedMPerMin: 1.0,
        thermalEfficiencyK: WeldGeometryService.thermalEfficiencyForProcess('SAWH'),
      );
      expect(qSaw, closeTo(1.08, 1e-4));

      // MIG/MAG k=0.8 => 0.864 kJ/mm
      final qMag = WeldGeometryService.computeHeatInputKjMm(
        voltageV: 30,
        currentA: 600,
        speedMPerMin: 1.0,
        thermalEfficiencyK: WeldGeometryService.thermalEfficiencyForProcess('135 MAG'),
      );
      expect(qMag, closeTo(0.864, 1e-4));

      // Invalid inputs return null
      expect(
        WeldGeometryService.computeHeatInputKjMm(voltageV: 30, currentA: 600, speedMPerMin: 0),
        isNull,
      );
    });
  });
}
