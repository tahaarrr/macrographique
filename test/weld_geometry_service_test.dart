import 'dart:math' as math;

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
  Offset? hiLoExtLeft,
  Offset? hiLoExtRight,
  Offset? hiLoIntLeft,
  Offset? hiLoIntRight,
  Offset? undercutTop,
  Offset? undercutBottom,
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
    hiLoExtLeft: hiLoExtLeft,
    hiLoExtRight: hiLoExtRight,
    hiLoIntLeft: hiLoIntLeft,
    hiLoIntRight: hiLoIntRight,
    undercutTop: undercutTop,
    undercutBottom: undercutBottom,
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

  group('API 5L 46th Ed. (2018) compliance evaluator & reliability', () {
    test('evaluates Table 16, Table 14, and § 9.13.3 limits across wall thickness boundaries', () {
      final mOk = WeldGeometryService.compute(_makeInput(epReelMm: 10.0));
      final r10 = WeldGeometryService.evaluateApi5lCompliance(
        metrics: mOk,
        specifiedWallThicknessMm: 10.0,
      );
      expect(r10.usedNominalThickness, isTrue);
      expect(r10.maxSurepExtMm, 3.5);
      expect(r10.maxSurepIntMm, 3.5);
      expect(r10.maxDesaxageMm, 3.0);
      expect(r10.maxRadialOffsetMm, 1.5);
      expect(r10.isCompliant, isTrue);

      // t = 18 mm (> 13, <= 20): EXT max 4.5, INT max 3.5, misalign max 3.0, Table 14 radial = 0.1*18 = 1.8
      final r18 = WeldGeometryService.evaluateApi5lCompliance(
        metrics: mOk,
        specifiedWallThicknessMm: 18.0,
        radialOffsetMm: 1.7,
      );
      expect(r18.maxSurepExtMm, 4.5);
      expect(r18.maxSurepIntMm, 3.5);
      expect(r18.maxDesaxageMm, 3.0);
      expect(r18.maxRadialOffsetMm, closeTo(1.8, 1e-4));
      expect(r18.isCompliant, isTrue);

      // t = 28 mm (> 25): misalign max 4.0, Table 14 radial = 2.5, Annex J/N radial = 2.0
      final r28Std = WeldGeometryService.evaluateApi5lCompliance(
        metrics: mOk,
        specifiedWallThicknessMm: 28.0,
        radialOffsetMm: 2.3,
      );
      expect(r28Std.maxDesaxageMm, 4.0);
      expect(r28Std.maxRadialOffsetMm, 2.5);
      expect(r28Std.isCompliant, isTrue);

      final r28AnnexJ = WeldGeometryService.evaluateApi5lCompliance(
        metrics: mOk,
        specifiedWallThicknessMm: 28.0,
        profile: Api5lProfile.annexJ,
        radialOffsetMm: 2.3,
      );
      expect(r28AnnexJ.maxRadialOffsetMm, 2.0);
      expect(r28AnnexJ.overallStatus, Api5lStatus.fail);

      // Pipe end (§ 9.13.2.2 c/e): max 0.5 mm -> 2.5 mm crown fails
      final rEnd = WeldGeometryService.evaluateApi5lCompliance(
        metrics: mOk,
        specifiedWallThicknessMm: 10.0,
        isPipeEnd: true,
      );
      expect(rEnd.maxSurepExtMm, 0.5);
      expect(rEnd.maxSurepIntMm, 0.5);
      expect(rEnd.overallStatus, Api5lStatus.fail);
    });

    test('classifies Annex N radial offset (t <= 13 -> 1.3 mm) and § 9.10.2 undercuts', () {
      final m = WeldGeometryService.compute(_makeInput(epReelMm: 10.0));
      final failRad = WeldGeometryService.evaluateApi5lCompliance(
        metrics: m,
        specifiedWallThicknessMm: 12.0,
        profile: Api5lProfile.annexN,
        radialOffsetMm: 1.4,
      );
      expect(failRad.maxRadialOffsetMm, 1.3);
      expect(failRad.overallStatus, Api5lStatus.fail);

      final ucPass = WeldGeometryService.evaluateApi5lCompliance(
        metrics: m,
        specifiedWallThicknessMm: 10.0,
        undercutMm: 0.4,
      );
      expect(ucPass.overallStatus, Api5lStatus.pass);

      final ucCond = WeldGeometryService.evaluateApi5lCompliance(
        metrics: m,
        specifiedWallThicknessMm: 10.0,
        undercutMm: 0.6,
      );
      expect(ucCond.overallStatus, Api5lStatus.conditional);

      final ucFail = WeldGeometryService.evaluateApi5lCompliance(
        metrics: m,
        specifiedWallThicknessMm: 10.0,
        undercutMm: 0.9,
      );
      expect(ucFail.overallStatus, Api5lStatus.fail);
    });

    test('fails § 9.13.2.2 a) on negative reinforcement and reports inverted handle reliability warnings', () {
      final concave = WeldGeometryService.compute(_makeInput(
        extTop: const Offset(0.5, 0.32),
      ));
      final res = WeldGeometryService.evaluateApi5lCompliance(
        metrics: concave,
        specifiedWallThicknessMm: 10.0,
      );
      expect(res.overallStatus, Api5lStatus.fail);

      final inverted = WeldGeometryService.compute(_makeInput(
        epTop: const Offset(0.5, 0.7),
        epBottom: const Offset(0.5, 0.3),
        extLeft: const Offset(0.7, 0.3),
        extRight: const Offset(0.3, 0.3),
      ));
      expect(inverted.reliabilityWarnings.length, greaterThanOrEqualTo(2));
    });

    test('computes Hi-Lo radial offset (Fig. 4b) and undercut (§ 9.10.2) directly from graphical handles', () {
      // scaleY = 10 / 0.4 = 25 mm/unit
      // hiLoExt delta = 0.04 => 1.00 mm (PASS <= 1.5 mm)
      // hiLoInt delta = 0.068 => 1.70 mm (FAIL > 1.5 mm Table 14)
      // undercut delta = 0.02 => 0.50 mm (CONDITIONAL § 9.10.2 b)
      final m = WeldGeometryService.compute(_makeInput(
        epReelMm: 10.0,
        hiLoExtLeft: const Offset(0.18, 0.30),
        hiLoExtRight: const Offset(0.82, 0.34),
        hiLoIntLeft: const Offset(0.18, 0.70),
        hiLoIntRight: const Offset(0.82, 0.768),
        undercutTop: const Offset(0.29, 0.30),
        undercutBottom: const Offset(0.29, 0.32),
      ));

      expect(m.radialOffsetExtMm, closeTo(1.0, 1e-4));
      expect(m.radialOffsetIntMm, closeTo(1.7, 1e-4));
      expect(m.radialOffsetMaxMm, closeTo(1.7, 1e-4));
      expect(m.undercutDepthMm, closeTo(0.5, 1e-4));

      // evaluateApi5lCompliance automatically pulls handle metrics when explicit args are omitted
      final eval = WeldGeometryService.evaluateApi5lCompliance(
        metrics: m,
        specifiedWallThicknessMm: 10.0,
      );
      final radItem = eval.items.firstWhere((i) => i.clause.startsWith('§ 9.13.1'));
      final ucItem = eval.items.firstWhere((i) => i.clause == '§ 9.10.2');

      expect(radItem.status, Api5lStatus.fail);
      expect(radItem.measuredMm, closeTo(1.7, 1e-4));
      expect(ucItem.status, Api5lStatus.conditional);
      expect(ucItem.measuredMm, closeTo(0.5, 1e-4));
      expect(eval.overallStatus, Api5lStatus.fail);
    });

    test('epTiltDeg provides exact rotation invariance on a non-square image (aspect 1.6)', () {
      const aspect = 1.6;
      const tiltDeg = 12.0;
      const rad = tiltDeg * math.pi / 180.0;
      final cosT = math.cos(rad);
      final sinT = math.sin(rad);
      const center = Offset(0.5, 0.5);

      // Rotates a normalized point around center in physical square-pixel space
      Offset rot(Offset p) {
        final dx = (p.dx - center.dx) * aspect;
        final dy = p.dy - center.dy;
        final rx = dx * cosT - dy * sinT;
        final ry = dx * sinT + dy * cosT;
        return Offset(center.dx + rx / aspect, center.dy + ry);
      }

      final baseInput = _makeInput(
        epReelMm: 10.0,
        imageAspect: aspect,
        hiLoExtLeft: const Offset(0.18, 0.30),
        hiLoExtRight: const Offset(0.82, 0.34),
        undercutTop: const Offset(0.29, 0.30),
        undercutBottom: const Offset(0.29, 0.32),
      );
      final mBase = WeldGeometryService.compute(baseInput);

      final rotatedInput = WeldGeometryInput(
        epTop: rot(baseInput.epTop),
        epBottom: rot(baseInput.epBottom),
        extTop: rot(baseInput.extTop),
        extLeft: rot(baseInput.extLeft),
        extRight: rot(baseInput.extRight),
        extDeep: rot(baseInput.extDeep),
        extFlankLeft1: rot(baseInput.extFlankLeft1),
        extFlankLeft2: rot(baseInput.extFlankLeft2),
        extFlankRight1: rot(baseInput.extFlankRight1),
        extFlankRight2: rot(baseInput.extFlankRight2),
        extCapFlankLeft1: rot(baseInput.extCapFlankLeft1),
        extCapFlankLeft2: rot(baseInput.extCapFlankLeft2),
        extCapFlankRight1: rot(baseInput.extCapFlankRight1),
        extCapFlankRight2: rot(baseInput.extCapFlankRight2),
        intBottom: rot(baseInput.intBottom),
        intLeft: rot(baseInput.intLeft),
        intRight: rot(baseInput.intRight),
        intDeep: rot(baseInput.intDeep),
        intFlankLeft1: rot(baseInput.intFlankLeft1),
        intFlankLeft2: rot(baseInput.intFlankLeft2),
        intFlankRight1: rot(baseInput.intFlankRight1),
        intFlankRight2: rot(baseInput.intFlankRight2),
        intCapFlankLeft1: rot(baseInput.intCapFlankLeft1),
        intCapFlankLeft2: rot(baseInput.intCapFlankLeft2),
        intCapFlankRight1: rot(baseInput.intCapFlankRight1),
        intCapFlankRight2: rot(baseInput.intCapFlankRight2),
        hiLoExtLeft: rot(baseInput.hiLoExtLeft!),
        hiLoExtRight: rot(baseInput.hiLoExtRight!),
        undercutTop: rot(baseInput.undercutTop!),
        undercutBottom: rot(baseInput.undercutBottom!),
        epReelMm: 10.0,
        epTiltDeg: tiltDeg,
        imageAspect: aspect,
      );
      final mRot = WeldGeometryService.compute(rotatedInput);

      expect(mRot.epTiltDeg, closeTo(tiltDeg, 1e-6));
      expect(mRot.surepExtMm, closeTo(mBase.surepExtMm, 0.01));
      expect(mRot.surepIntMm, closeTo(mBase.surepIntMm, 0.01));
      expect(mRot.largeurExtMm, closeTo(mBase.largeurExtMm, 0.01));
      expect(mRot.penetrationExtMm, closeTo(mBase.penetrationExtMm, 0.01));
      expect(mRot.penetrationIntMm, closeTo(mBase.penetrationIntMm, 0.01));
      expect(mRot.interpenetrationSignedMm, closeTo(mBase.interpenetrationSignedMm, 0.01));
      expect(mRot.desaxageMm, closeTo(mBase.desaxageMm, 0.01));
      expect(mRot.areaExtTotalMm2, closeTo(mBase.areaExtTotalMm2, 0.05));
      expect(mRot.dilutionExtPct, closeTo(mBase.dilutionExtPct!, 0.1));
      expect(mRot.toeAngleExtLeftDeg, closeTo(mBase.toeAngleExtLeftDeg, 0.2));
      expect(mRot.radialOffsetExtMm, closeTo(mBase.radialOffsetExtMm!, 0.01));
      expect(mRot.undercutDepthMm, closeTo(mBase.undercutDepthMm!, 0.01));
    });
  });
}
