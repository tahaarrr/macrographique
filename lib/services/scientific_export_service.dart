import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../db/database_helper.dart';
import '../models/echantillon.dart';
import '../models/rapport.dart';
import 'weld_geometry_service.dart';

class ScientificExportResult {
  final bool success;
  final int countRapports;
  final int countEchantillons;
  final String? message;
  final String? filePath;

  const ScientificExportResult({
    required this.success,
    this.countRapports = 0,
    this.countEchantillons = 0,
    this.message,
    this.filePath,
  });
}

/// Generates RFC 4180 CSV datasets with dot-decimal floating-point values ready
/// for Excel, Python (pandas), R, Minitab, Bland-Altman, and Gage R&R analysis.
class ScientificExportService {
  static final ScientificExportService instance = ScientificExportService._();
  ScientificExportService._();

  static const List<String> csvHeaders = [
    // Identification & traceability
    'pv_numero',
    'type_rapport',
    'date_essai',
    'client',
    'procede_soudage',
    'metal_nuance',
    'echantillon_num',
    'diametre_tube_mm',
    'ep_nominale_mm',
    'ep_reelle_mm',
    'ep_tilt_deg',
    'grossissement',
    // Welding parameters & EN 1011-1 heat input
    'vitesse_m_min',
    'u_ext_v',
    'i_ext_a',
    'u_int_v',
    'i_int_a',
    'thermal_efficiency_k',
    'heat_input_ext_kj_mm',
    'heat_input_int_kj_mm',
    'flux',
    // Primary weld geometry (signed)
    'surep_ext_mm',
    'surep_int_mm',
    'largeur_ext_mm',
    'largeur_int_mm',
    'penetration_ext_mm',
    'penetration_int_mm',
    'penetration_ext_pct',
    'penetration_int_pct',
    'interpenetration_signed_mm',
    'interpenetration_mm',
    'desaxage_mm',
    'desaxage_pct',
    // Advanced zero-click geometry
    'actual_overlap_depth_mm',
    'overlap_area_mm2',
    'area_ext_cap_mm2',
    'area_ext_pen_mm2',
    'area_ext_total_mm2',
    'area_int_cap_mm2',
    'area_int_pen_mm2',
    'area_int_total_mm2',
    'dilution_ext_pct',
    'dilution_int_pct',
    'toe_angle_ext_left_deg',
    'toe_angle_ext_right_deg',
    'toe_angle_int_left_deg',
    'toe_angle_int_right_deg',
    'aspect_ratio_ext',
    'aspect_ratio_int',
    'symmetry_ext_mm',
    'symmetry_int_mm',
    // ISO 17025 resolution & defect flags
    'resolution_x_mm_px',
    'resolution_y_mm_px',
    'uncertainty_1px_mm',
    'uncertainty_2px_mm',
    'has_concave_cap_ext',
    'has_concave_cap_int',
    'has_lack_of_fusion',
    'has_misalignment_overlap_gap',
    // API 5L (46th Ed. 2018) compliance evaluation
    'api5l_profile',
    'api5l_ref_t_mm',
    'api5l_surep_ext_max_mm',
    'api5l_surep_int_max_mm',
    'api5l_desaxage_max_mm',
    'api5l_radial_offset_max_mm',
    'radial_offset_ext_mm',
    'radial_offset_int_mm',
    'radial_offset_max_mm',
    'undercut_depth_mm',
    'api5l_status',
    'reliability_warnings_count',
    'measure_data_version',
  ];

  /// Pure CSV builder (1 row per sample).
  ///
  /// When [anonymize] is true, client names and PV numbers are replaced with
  /// stable anonymous identifiers (`CLIENT_01`, `PV_001`) suitable for
  /// publication and peer-review data packages.
  static String buildScientificCsv(
    List<Rapport> rapports, {
    bool anonymize = false,
  }) {
    final buffer = StringBuffer();
    buffer.writeln(csvHeaders.join(','));

    final clientIds = <String, String>{};
    int pvCounter = 0;

    for (final r in rapports) {
      pvCounter++;
      final rawClient = (r.nomClient.trim().isNotEmpty ? r.nomClient : r.demandeur).trim();
      final clientLabel = anonymize
          ? _anonymizeKey(rawClient, clientIds, 'CLIENT')
          : rawClient;
      final pvLabel = anonymize
          ? 'PV_${pvCounter.toString().padLeft(3, '0')}'
          : r.pvNumero.trim();

      final process = r.procedeSoudage.trim().isNotEmpty ? r.procedeSoudage.trim() : 'SAW';
      final k = WeldGeometryService.thermalEfficiencyForProcess(process);

      for (final e in r.echantillons) {
        final metricsMap = _extractMetricsMap(e);
        final v = WeldGeometryService.parseDecimal(e.vitesse);
        final uExt = WeldGeometryService.parseDecimal(e.uExt);
        final iExt = WeldGeometryService.parseDecimal(e.iExt);
        final uInt = WeldGeometryService.parseDecimal(e.uInt);
        final iInt = WeldGeometryService.parseDecimal(e.iInt);

        final qExt = WeldGeometryService.computeHeatInputKjMm(
          voltageV: uExt,
          currentA: iExt,
          speedMPerMin: v,
          thermalEfficiencyK: k,
        );
        final qInt = WeldGeometryService.computeHeatInputKjMm(
          voltageV: uInt,
          currentA: iInt,
          speedMPerMin: v,
          thermalEfficiencyK: k,
        );

        final epReel = _pickNum(metricsMap, 'epReelMm', WeldGeometryService.parseDecimal(e.epReel));
        final grossissement = _pickNum(metricsMap, 'grossissement', WeldGeometryService.parseDecimal(e.grossissement));
        final penExtPct = _pickNum(metricsMap, 'penetrationExtPct', WeldGeometryService.parseDecimal(e.penetrationExt));
        final penIntPct = _pickNum(metricsMap, 'penetrationIntPct', WeldGeometryService.parseDecimal(e.penetrationInt));
        final penExtMm = _pickNum(
          metricsMap,
          'penetrationExtMm',
          (penExtPct != null && epReel != null) ? (penExtPct / 100.0) * epReel : null,
        );
        final penIntMm = _pickNum(
          metricsMap,
          'penetrationIntMm',
          (penIntPct != null && epReel != null) ? (penIntPct / 100.0) * epReel : null,
        );
        final desaxageMm = _pickNum(metricsMap, 'desaxageMm', WeldGeometryService.parseDecimal(e.desaxage));
        final desaxagePct = _pickNum(
          metricsMap,
          'desaxagePct',
          (desaxageMm != null && epReel != null && epReel > 0) ? (desaxageMm / epReel) * 100.0 : null,
        );

        final epNom = WeldGeometryService.parseDecimal(e.epNominale);
        final api5lMap = _extractApi5lMap(e);
        final warningsCount = (metricsMap?['reliabilityWarnings'] is List)
            ? (metricsMap!['reliabilityWarnings'] as List).length
            : 0;

        // Compute API 5L limits from nominal thickness (or epReel fallback) when not stored
        String apiProfileStr = api5lMap?['profile']?.toString() ?? 'standard';
        double? apiRefT = _pickNum(api5lMap, 'referenceThicknessMm', epNom ?? epReel);
        double? apiMaxExt = _pickNum(api5lMap, 'maxSurepExtMm', apiRefT != null && apiRefT > 0 ? (apiRefT <= 13.0 ? 3.5 : 4.5) : null);
        double? apiMaxInt = _pickNum(api5lMap, 'maxSurepIntMm', apiRefT != null && apiRefT > 0 ? 3.5 : null);
        double? apiMaxMis = _pickNum(api5lMap, 'maxDesaxageMm', apiRefT != null && apiRefT > 0 ? (apiRefT <= 20.0 ? 3.0 : 4.0) : null);
        double? apiMaxRad = _pickNum(
          api5lMap,
          'maxRadialOffsetMm',
          apiRefT != null && apiRefT > 0
              ? (apiRefT <= 15.0 ? 1.5 : (apiRefT <= 25.0 ? 0.1 * apiRefT : 2.5))
              : null,
        );
        String apiStatusStr = api5lMap?['overallStatus']?.toString() ?? '';

        final row = <String>[
          _csvCell(pvLabel),
          _csvCell(r.typeRapport),
          _csvCell(r.dateEssai),
          _csvCell(clientLabel),
          _csvCell(process),
          _csvCell(e.metalNuance.trim().isNotEmpty ? e.metalNuance.trim() : r.nuance.trim()),
          _csvCell(e.numero.toString()),
          _fmtNum(WeldGeometryService.parseDecimal(e.diametreTube), 2),
          _fmtNum(epNom, 2),
          _fmtNum(epReel, 3),
          _fmtNum(_pickNum(metricsMap, 'epTiltDeg', 0.0), 2),
          _fmtNum(grossissement, 3),
          _fmtNum(v, 3),
          _fmtNum(uExt, 2),
          _fmtNum(iExt, 1),
          _fmtNum(uInt, 2),
          _fmtNum(iInt, 1),
          _fmtNum(k, 2),
          _fmtNum(qExt, 4),
          _fmtNum(qInt, 4),
          _csvCell(e.flux.trim()),
          _fmtNum(_pickNum(metricsMap, 'surepExtMm', WeldGeometryService.parseDecimal(e.surepExt)), 3),
          _fmtNum(_pickNum(metricsMap, 'surepIntMm', WeldGeometryService.parseDecimal(e.surepInt)), 3),
          _fmtNum(_pickNum(metricsMap, 'largeurExtMm', WeldGeometryService.parseDecimal(e.largeurExt)), 3),
          _fmtNum(_pickNum(metricsMap, 'largeurIntMm', WeldGeometryService.parseDecimal(e.largeurInt)), 3),
          _fmtNum(penExtMm, 3),
          _fmtNum(penIntMm, 3),
          _fmtNum(penExtPct, 2),
          _fmtNum(penIntPct, 2),
          _fmtNum(_pickNum(metricsMap, 'interpenetrationSignedMm', null), 3),
          _fmtNum(_pickNum(metricsMap, 'interpenetrationMm', WeldGeometryService.parseDecimal(e.interpenetration)), 3),
          _fmtNum(desaxageMm, 3),
          _fmtNum(desaxagePct, 2),
          _fmtNum(_pickNum(metricsMap, 'actualOverlapDepthMm', null), 3),
          _fmtNum(_pickNum(metricsMap, 'overlapAreaMm2', null), 3),
          _fmtNum(_pickNum(metricsMap, 'areaExtCapMm2', null), 3),
          _fmtNum(_pickNum(metricsMap, 'areaExtPenMm2', null), 3),
          _fmtNum(_pickNum(metricsMap, 'areaExtTotalMm2', null), 3),
          _fmtNum(_pickNum(metricsMap, 'areaIntCapMm2', null), 3),
          _fmtNum(_pickNum(metricsMap, 'areaIntPenMm2', null), 3),
          _fmtNum(_pickNum(metricsMap, 'areaIntTotalMm2', null), 3),
          _fmtNum(_pickNum(metricsMap, 'dilutionExtPct', null), 2),
          _fmtNum(_pickNum(metricsMap, 'dilutionIntPct', null), 2),
          _fmtNum(_pickNum(metricsMap, 'toeAngleExtLeftDeg', null), 1),
          _fmtNum(_pickNum(metricsMap, 'toeAngleExtRightDeg', null), 1),
          _fmtNum(_pickNum(metricsMap, 'toeAngleIntLeftDeg', null), 1),
          _fmtNum(_pickNum(metricsMap, 'toeAngleIntRightDeg', null), 1),
          _fmtNum(_pickNum(metricsMap, 'aspectRatioExt', null), 3),
          _fmtNum(_pickNum(metricsMap, 'aspectRatioInt', null), 3),
          _fmtNum(_pickNum(metricsMap, 'symmetryExtMm', null), 3),
          _fmtNum(_pickNum(metricsMap, 'symmetryIntMm', null), 3),
          _fmtNum(_pickNum(metricsMap, 'resolutionX_mmPerPx', null), 5),
          _fmtNum(_pickNum(metricsMap, 'resolutionY_mmPerPx', null), 5),
          _fmtNum(_pickNum(metricsMap, 'uncertainty1PxMm', null), 4),
          _fmtNum(_pickNum(metricsMap, 'uncertainty2PxMm', null), 4),
          _fmtBool(metricsMap?['hasConcaveCapExt']),
          _fmtBool(metricsMap?['hasConcaveCapInt']),
          _fmtBool(metricsMap?['hasLackOfFusion']),
          _fmtBool(metricsMap?['hasMisalignmentOverlapGap']),
          _csvCell(apiProfileStr),
          _fmtNum(apiRefT, 2),
          _fmtNum(apiMaxExt, 2),
          _fmtNum(apiMaxInt, 2),
          _fmtNum(apiMaxMis, 2),
          _fmtNum(apiMaxRad, 2),
          _fmtNum(_pickNum(metricsMap, 'radialOffsetExtMm', null), 3),
          _fmtNum(_pickNum(metricsMap, 'radialOffsetIntMm', null), 3),
          _fmtNum(_pickNum(metricsMap, 'radialOffsetMaxMm', null), 3),
          _fmtNum(_pickNum(metricsMap, 'undercutDepthMm', null), 3),
          _csvCell(apiStatusStr),
          warningsCount.toString(),
          _csvCell(metricsMap?['_version']?.toString() ?? ''),
        ];
        buffer.writeln(row.join(','));
      }
    }

    return buffer.toString();
  }

  /// Exports all reports from SQLite to a scientific CSV file (desktop save dialog or mobile share).
  Future<ScientificExportResult> exportAllToCsv({bool anonymize = false}) async {
    try {
      final rapports = await DatabaseHelper.instance.getAllRapports();
      final totalSamples = rapports.fold<int>(0, (acc, r) => acc + r.echantillons.length);
      if (totalSamples == 0) {
        return const ScientificExportResult(
          success: false,
          message: 'Aucun échantillon à exporter dans la base locale.',
        );
      }

      final csv = buildScientificCsv(rapports, anonymize: anonymize);
      final timestamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
      final suffix = anonymize ? '_anon' : '';
      final defaultFileName = 'Macrographique_Dataset${suffix}_$timestamp.csv';

      String? finalFilePath;

      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        try {
          final chosenPath = await FilePicker.platform.saveFile(
            dialogTitle: 'Exporter le dataset scientifique CSV',
            fileName: defaultFileName,
            type: FileType.custom,
            allowedExtensions: ['csv'],
          );
          if (chosenPath != null && chosenPath.isNotEmpty) {
            final file = File(chosenPath);
            // UTF-8 BOM helps Microsoft Excel open French accents cleanly.
            await file.writeAsString('\uFEFF$csv', flush: true);
            finalFilePath = file.path;
          }
        } catch (_) {}
      }

      if (finalFilePath == null) {
        final appDir = await getApplicationDocumentsDirectory();
        final fallbackFile = File(p.join(appDir.path, defaultFileName));
        await fallbackFile.writeAsString('\uFEFF$csv', flush: true);
        finalFilePath = fallbackFile.path;

        try {
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(fallbackFile.path)],
              text: 'Dataset scientifique Macrographique ($totalSamples échantillons)',
              subject: 'Dataset Macrographique $timestamp',
            ),
          );
        } catch (_) {}
      }

      return ScientificExportResult(
        success: true,
        countRapports: rapports.length,
        countEchantillons: totalSamples,
        filePath: finalFilePath,
        message: 'CSV scientifique exporté : $totalSamples échantillons (${rapports.length} PV)${anonymize ? " · anonymisé" : ""}.',
      );
    } catch (e) {
      return ScientificExportResult(
        success: false,
        message: 'Erreur lors de l\'export CSV : $e',
      );
    }
  }

  static Map<String, dynamic>? _extractApi5lMap(Echantillon e) {
    if (e.measureData.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(e.measureData);
      if (decoded is Map<String, dynamic> && decoded['api5l'] is Map) {
        return Map<String, dynamic>.from(decoded['api5l'] as Map);
      }
    } catch (_) {}
    return null;
  }

  /// Extracts `metrics` from v2 JSON, or retroactively recomputes from v1 Bézier points.
  static Map<String, dynamic>? _extractMetricsMap(Echantillon e) {
    if (e.measureData.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(e.measureData);
      if (decoded is! Map<String, dynamic>) return null;
      final version = decoded['version'] ?? 1;

      if (decoded['metrics'] is Map<String, dynamic>) {
        return {
          ...Map<String, dynamic>.from(decoded['metrics'] as Map),
          '_version': version,
        };
      }

      // Retroactive recomputation for v1 records containing Bézier handles
      final epTop = _listToOffset(decoded['epTop']);
      final epBottom = _listToOffset(decoded['epBottom']);
      final extTop = _listToOffset(decoded['extTop']);
      final extLeft = _listToOffset(decoded['extLeft']);
      final extRight = _listToOffset(decoded['extRight']);
      final extDeep = _listToOffset(decoded['extDeep']);
      final intBottom = _listToOffset(decoded['intBottom']);
      final intLeft = _listToOffset(decoded['intLeft']);
      final intRight = _listToOffset(decoded['intRight']);
      final intDeep = _listToOffset(decoded['intDeep']);

      if ([epTop, epBottom, extTop, extLeft, extRight, extDeep, intBottom, intLeft, intRight, intDeep]
          .any((pt) => pt == null)) {
        return null;
      }

      Offset lerp(dynamic saved, Offset a, Offset b, double t) {
        final parsed = _listToOffset(saved);
        if (parsed != null) return parsed;
        return Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);
      }

      final metrics = WeldGeometryService.compute(
        WeldGeometryInput(
          epTop: epTop!,
          epBottom: epBottom!,
          extTop: extTop!,
          extLeft: extLeft!,
          extRight: extRight!,
          extDeep: extDeep!,
          extFlankLeft1: lerp(decoded['extFlankLeft1'], extLeft, extDeep, 0.33),
          extFlankLeft2: lerp(decoded['extFlankLeft2'], extLeft, extDeep, 0.67),
          extFlankRight1: lerp(decoded['extFlankRight1'], extDeep, extRight, 0.33),
          extFlankRight2: lerp(decoded['extFlankRight2'], extDeep, extRight, 0.67),
          extCapFlankLeft1: lerp(decoded['extCapFlankLeft1'], extTop, extLeft, 0.33),
          extCapFlankLeft2: lerp(decoded['extCapFlankLeft2'], extTop, extLeft, 0.67),
          extCapFlankRight1: lerp(decoded['extCapFlankRight1'], extRight, extTop, 0.33),
          extCapFlankRight2: lerp(decoded['extCapFlankRight2'], extRight, extTop, 0.67),
          intBottom: intBottom!,
          intLeft: intLeft!,
          intRight: intRight!,
          intDeep: intDeep!,
          intFlankLeft1: lerp(decoded['intFlankLeft1'], intLeft, intDeep, 0.33),
          intFlankLeft2: lerp(decoded['intFlankLeft2'], intLeft, intDeep, 0.67),
          intFlankRight1: lerp(decoded['intFlankRight1'], intDeep, intRight, 0.33),
          intFlankRight2: lerp(decoded['intFlankRight2'], intDeep, intRight, 0.67),
          intCapFlankLeft1: lerp(decoded['intCapFlankLeft1'], intBottom, intLeft, 0.33),
          intCapFlankLeft2: lerp(decoded['intCapFlankLeft2'], intBottom, intLeft, 0.67),
          intCapFlankRight1: lerp(decoded['intCapFlankRight1'], intRight, intBottom, 0.33),
          intCapFlankRight2: lerp(decoded['intCapFlankRight2'], intRight, intBottom, 0.67),
          manualInterLeft: _listToOffset(decoded['manualInterLeft']),
          manualInterRight: _listToOffset(decoded['manualInterRight']),
          epReelMm: WeldGeometryService.parseDecimal(e.epReel),
          imageAspect: 1.0,
        ),
      );
      return {
        ...metrics.toScientificMap(),
        '_version': version,
      };
    } catch (_) {
      return null;
    }
  }

  static Offset? _listToOffset(dynamic v) {
    if (v is List && v.length == 2) {
      final dx = (v[0] is num) ? (v[0] as num).toDouble() : null;
      final dy = (v[1] is num) ? (v[1] as num).toDouble() : null;
      if (dx != null && dy != null) return Offset(dx, dy);
    }
    return null;
  }

  static double? _pickNum(Map<String, dynamic>? map, String key, double? fallback) {
    final val = map?[key];
    if (val is num && val.isFinite) return val.toDouble();
    return fallback;
  }

  static String _fmtNum(double? val, int decimals) {
    if (val == null || !val.isFinite) return '';
    return val.toStringAsFixed(decimals);
  }

  static String _fmtBool(dynamic val) {
    if (val is bool) return val ? '1' : '0';
    return '';
  }

  static String _anonymizeKey(String raw, Map<String, String> cache, String prefix) {
    final key = raw.isEmpty ? '__EMPTY__' : raw.toUpperCase();
    return cache.putIfAbsent(key, () => '${prefix}_${(cache.length + 1).toString().padLeft(2, '0')}');
  }

  static String _csvCell(String raw) {
    final sanitized = raw.replaceAll('\r', ' ').replaceAll('\n', ' ');
    if (sanitized.contains(',') || sanitized.contains('"')) {
      return '"${sanitized.replaceAll('"', '""')}"';
    }
    return sanitized;
  }
}
