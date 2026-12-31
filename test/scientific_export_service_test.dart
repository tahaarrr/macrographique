import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:macrographique/models/echantillon.dart';
import 'package:macrographique/models/rapport.dart';
import 'package:macrographique/services/scientific_export_service.dart';

Rapport _sampleRapport({
  required String pvNumero,
  required String client,
  String procede = 'SAWH',
  required String measureData,
}) {
  return Rapport(
    pvNumero: pvNumero,
    dateReception: '01/12/2026',
    dateEmission: '02/12/2026',
    dateEssai: '02/12/2026',
    nomClient: client,
    coordonneesClient: 'Alger',
    dimensions: '711.2x9.50mm',
    nuance: 'X70M',
    nWps: 'WPS-01',
    nPqr: 'PQR-01',
    methodeEssai: 'Macrographie',
    nbEchantillons: 1,
    methodeEchantillonnage: 'API 5L',
    specificationEssai: 'API 5L',
    projet: 'Projet Alpha',
    dateSignature: '02/12/2026',
    procedeSoudage: procede,
    createdAt: '2026-12-02T10:00:00Z',
    echantillons: [
      Echantillon(
        numero: 1,
        metalNuance: 'X70M',
        diametreTube: '711,2',
        epNominale: '9,50',
        epReel: '10,0',
        vitesse: '1,0',
        uExt: '30',
        iExt: '600',
        uInt: '28',
        iInt: '500',
        flux: 'OK 10.71',
        surepExt: '2,50',
        surepInt: '2,50',
        largeurExt: '10,00',
        largeurInt: '10,00',
        penetrationExt: '62,50',
        penetrationInt: '62,50',
        desaxage: '0,00',
        interpenetration: '2,50',
        grossissement: '2,00',
        measureData: measureData,
      ),
    ],
  );
}

void main() {
  test('buildScientificCsv exports headers, dot decimals, heat input, and v2 metrics', () {
    final v2Data = jsonEncode({
      'version': 2,
      'metrics': {
        'epReelMm': 10.0,
        'grossissement': 2.0,
        'surepExtMm': 2.5,
        'surepIntMm': 2.5,
        'largeurExtMm': 10.0,
        'largeurIntMm': 10.0,
        'penetrationExtMm': 6.25,
        'penetrationIntMm': 6.25,
        'penetrationExtPct': 62.5,
        'penetrationIntPct': 62.5,
        'interpenetrationSignedMm': 2.5,
        'interpenetrationMm': 2.5,
        'actualOverlapDepthMm': 2.5,
        'overlapAreaMm2': 5.0,
        'areaExtCapMm2': 12.5,
        'areaExtPenMm2': 31.25,
        'areaExtTotalMm2': 43.75,
        'dilutionExtPct': 71.43,
        'toeAngleExtLeftDeg': 26.6,
        'toeAngleExtRightDeg': 26.6,
        'aspectRatioExt': 1.6,
        'resolutionX_mmPerPx': 0.025,
        'resolutionY_mmPerPx': 0.025,
        'uncertainty1PxMm': 0.025,
        'uncertainty2PxMm': 0.05,
        'hasConcaveCapExt': false,
        'hasConcaveCapInt': false,
        'hasLackOfFusion': false,
        'hasMisalignmentOverlapGap': false,
        'radialOffsetExtMm': 0.85,
        'radialOffsetIntMm': 1.15,
        'radialOffsetMaxMm': 1.15,
        'undercutDepthMm': 0.35,
      },
    });

    final csv = ScientificExportService.buildScientificCsv([
      _sampleRapport(pvNumero: '01/2026', client: 'Sonelgaz', measureData: v2Data),
    ]);

    final lines = csv.trim().split('\n');
    expect(lines.length, 2);

    final headers = lines[0].split(',');
    final values = lines[1].split(',');
    expect(values.length, headers.length);

    String col(String name) => values[headers.indexOf(name)];

    expect(col('pv_numero'), '01/2026');
    expect(col('client'), 'Sonelgaz');
    expect(col('heat_input_ext_kj_mm'), '1.0800'); // 1.0 * 6e-5 * 30 * 600 / 1.0
    expect(col('heat_input_int_kj_mm'), '0.8400'); // 1.0 * 6e-5 * 28 * 500 / 1.0
    expect(col('dilution_ext_pct'), '71.43');
    expect(col('overlap_area_mm2'), '5.000');
    expect(col('has_lack_of_fusion'), '0');
    expect(col('api5l_profile'), 'standard');
    expect(col('api5l_ref_t_mm'), '9.50');
    expect(col('api5l_surep_ext_max_mm'), '3.50');
    expect(col('api5l_desaxage_max_mm'), '3.00');
    expect(col('api5l_radial_offset_max_mm'), '1.50');
    expect(col('radial_offset_ext_mm'), '0.850');
    expect(col('radial_offset_int_mm'), '1.150');
    expect(col('radial_offset_max_mm'), '1.150');
    expect(col('undercut_depth_mm'), '0.350');
    expect(col('measure_data_version'), '2');
  });

  test('buildScientificCsv anonymizes client and PV numbers when requested', () {
    final csv = ScientificExportService.buildScientificCsv([
      _sampleRapport(pvNumero: '01/2026', client: 'Sonelgaz', measureData: ''),
      _sampleRapport(pvNumero: '02/2026', client: 'Sonelgaz', measureData: ''),
      _sampleRapport(pvNumero: '03/2026', client: 'Cosider', measureData: ''),
    ], anonymize: true);

    final lines = csv.trim().split('\n');
    expect(lines.length, 4);
    expect(csv.contains('Sonelgaz'), isFalse);
    expect(csv.contains('Cosider'), isFalse);
    expect(csv.contains('01/2026'), isFalse);

    final headers = lines[0].split(',');
    final clientIdx = headers.indexOf('client');
    final pvIdx = headers.indexOf('pv_numero');

    expect(lines[1].split(',')[pvIdx], 'PV_001');
    expect(lines[1].split(',')[clientIdx], 'CLIENT_01');
    expect(lines[2].split(',')[pvIdx], 'PV_002');
    expect(lines[2].split(',')[clientIdx], 'CLIENT_01');
    expect(lines[3].split(',')[pvIdx], 'PV_003');
    expect(lines[3].split(',')[clientIdx], 'CLIENT_02');
  });

  test('buildScientificCsv retroactively computes geometry metrics from v1 measureData', () {
    final v1Data = jsonEncode({
      'version': 1,
      'epTop': [0.5, 0.3],
      'epBottom': [0.5, 0.7],
      'extTop': [0.5, 0.2],
      'extLeft': [0.3, 0.3],
      'extRight': [0.7, 0.3],
      'extDeep': [0.5, 0.55],
      'intBottom': [0.5, 0.8],
      'intLeft': [0.3, 0.7],
      'intRight': [0.7, 0.7],
      'intDeep': [0.5, 0.45],
    });

    final csv = ScientificExportService.buildScientificCsv([
      _sampleRapport(pvNumero: 'V1-01', client: 'Lab', measureData: v1Data),
    ]);
    final lines = csv.trim().split('\n');
    final headers = lines[0].split(',');
    final values = lines[1].split(',');
    String col(String name) => values[headers.indexOf(name)];

    expect(col('measure_data_version'), '1');
    expect(double.parse(col('area_ext_total_mm2')), closeTo(43.75, 0.2));
    expect(double.parse(col('dilution_ext_pct')), closeTo(71.43, 0.3));
    expect(double.parse(col('aspect_ratio_ext')), closeTo(1.6, 0.05));
  });
}
