import 'dart:convert';
import 'dart:io';

import 'package:smartbuddy_ro/report_logo.dart';
import 'package:smartbuddy_ro/report_script.dart';
import 'package:smartbuddy_ro/reports.dart';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartbuddy_ro/analytics_data.dart';
import 'package:smartbuddy_ro/analytics_pdf.dart';

import 'demo_outlet.dart';
import 'fixture_session.dart';

import 'package:smartbuddy_ro/machine_qr.dart';
import 'package:smartbuddy_ro/offline_views.dart';
import 'package:smartbuddy_ro/outlet_style.dart';

class _LogoSession extends FixtureSession {
  String? officialLogo;
  @override
  Future<OutletRead> readView(String path) async => (
    data: [
      {'id': user['roId'], 'report_logo': officialLogo},
    ],
    savedAt: null,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Profile preview and PDF select the same outlet logo', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final session = _LogoSession();
    addTearDown(session.close);
    final logo = OutletReportLogo.forSession(session);
    expect((await logo.preview(session)).bytes, isNull);
    await OutletReportLogo.storage.write(
      key: logo.key,
      value: base64Encode([1, 2]),
    );
    expect((await logo.preview(session)).official, isFalse);
    expect(await logo.forReport(session), [1, 2]);
    for (final type in ['jpeg', 'png']) {
      session.officialLogo = 'data:image/$type;base64,${base64Encode([3, 4])}';
      final preview = await logo.preview(session);
      expect(preview.official, isTrue);
      expect(preview.bytes, [3, 4]);
      expect(await logo.forReport(session), preview.bytes);
    }
  });

  test('CSV quotes labels and preserves numeric readings', () {
    final csv = readingCsv([
      {'machineId': 'Tank, "A"', 'temp': -2},
      {'machineId': '=SUM(1)'},
    ]);
    expect(csv, startsWith('\uFEFF'));
    expect(csv, contains('""A""'));
    expect(csv, contains('"-2"'));
    expect(csv, contains("'=SUM(1)"));
  });
  test('inventory uses machine and alert readings for its web rating', () {
    final row = inventoryRow(
      {'id': 7, 'name': 'Station A', 'status': 'running', 'live_water': 'low'},
      [
        {'machine_id': 7, 'severity': 'Critical', 'status': 'Active'},
      ],
    );
    expect(row, {
      'machineId': 'Station A',
      'status': 'Active',
      'rating': '4.0 / 5.0',
    });
  });
  test('Marathi and Hindi feedback render into the corporate PDF', () async {
    final loader = FontLoader('ReportDevanagari')
      ..addFont(rootBundle.load('assets/Devanagari.ttf'));
    await loader.load();
    final rows = [
      {
        'machineId': 'Test outlet',
        'rating': 2,
        'comment': 'स्वच्छता चांगली आहे',
        'reasons': 'सफाई की आवश्यकता है',
      },
    ];
    final images = await shapeReportCells(rows);
    expect(
      images.keys,
      containsAll([rows.first['comment'], rows.first['reasons']]),
    );
    final pdf = await buildReportPdf(
      title: 'Feedback',
      scope: 'RO: Test outlet',
      rows: rows,
      charts: [],
      metrics: {'Responses': '1'},
      font: await rootBundle.load('assets/manrope.ttf'),
      companyLogo: (await rootBundle.load('assets/report-company.png')).buffer
          .asUint8List(),
      shapedCells: images,
    );
    final output = Platform.environment['RO_FEEDBACK_PREVIEW'];
    if (output != null) await File(output).writeAsBytes(pdf);
    expect(pdf.length, greaterThan(1000));
  });
  test('printed QR variants use the same local verification endpoint', () {
    for (final raw in [
      '#SBE1',
      'https://example.invalid/machines/SBE1',
      'device-id: SBE1',
      '{"machineName":"SBE1"}',
      '/scan?mac=SBE1',
    ]) {
      final uri = Uri.parse(verificationPath(raw));
      expect(uri.path, 'manuals/verify');
      expect(uri.hasAuthority, false);
      expect(uri.queryParameters['machineId'], 'SBE1');
      expect(uri.queryParameters['qr'], raw);
    }
    final token = Uri.parse(verificationPath('/scan?qrToken=A%2BB'));
    expect(token.queryParameters['token'], 'A+B');
    expect(token.queryParameters.containsKey('machineId'), false);
    expect(() => verificationPath('/scan'), throwsFormatException);
  });
  test('registration requires affirmative verification and a usable ID', () {
    for (final data in [
      null,
      {},
      {'machineId': 'A'},
      {'valid': true, 'machineId': ' '},
      {'valid': true, 'machineId': 'A', 'alreadyUsed': true},
    ]) {
      expect(() => verifiedManual(data), throwsFormatException);
    }
    expect(
      verifiedManual({'valid': true, 'machineId': ' A '})['machineId'],
      'A',
    );
  });
  test('outlet report days agree around Indian midnight', () {
    expect(recordDay({'created_at': '2026-11-30T18:29:59Z'}), '2026-11-30');
    expect(recordDay({'timestamp': '2026-11-30T18:30:00Z'}), '2026-12-01');
    expect(recordDay({'timestamp': '2026-12-01T00:00:00+05:30'}), '2026-12-01');
    expect(
      recordDay({
        'date_ymd': '2026-11-30',
        'timestamp': '2026-11-30T18:30:00Z',
      }),
      '2026-11-30',
    );
  });
  test('text water states, zero percent and missing values are distinct', () {
    expect(waterLabel('Low'), 'Low');
    expect(waterLabel('Normal'), 'Normal');
    expect(waterLabel(0), '0%');
    expect(waterLabel('64%'), '64%');
    expect(waterLabel(null), '—');
    expect(waterPercent('NaN'), isNull);
  });
  test('capped report sources disclose potentially incomplete history', () {
    expect(reportCoverage('feedback', 199), isNull);
    expect(reportCoverage('feedback', 200), contains('200'));
    for (final resource in [
      'analytics/usage-reports',
      'analytics/sensor-reports',
    ]) {
      expect(reportCoverage(resource, 9999), isNull);
      expect(reportCoverage(resource, 10000), contains('10,000'));
    }
  });
  test('sensor summaries weight populated packets for each metric', () {
    const data = [
      {
        'date': '2026-12-01',
        'tempAvg': 10,
        'tempSamples': '1',
        'transactions': 100,
      },
      {
        'date': '2026-12-01',
        'tempAvg': 30,
        'tempSamples': 3,
        'transactions': 3,
      },
      {
        'date': '2026-12-01',
        'tempAvg': 90,
        'tempSamples': 0,
        'transactions': 9,
      },
    ];
    final slice = AnalyticsSlice(
      Measure.temperature,
      data,
      start: '2026-12-01',
      end: '2026-12-01',
    );
    expect(slice.value, 25);
    expect(slice.trend.single.value, 25);
    expect(() => verificationPath('SBE+1'), throwsFormatException);
  });
  test(
    'old offline readings support bounded requests only for the same machine',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final views = OfflineViews();
      await views.open('sample');
      await views.remember('analytics/readings?machineId=A', [3, 2, 1]);
      expect(views.cached('analytics/readings?machineId=A&limit=2').data, [
        3,
        2,
      ]);
      expect(
        () => views.cached('analytics/readings?machineId=B&limit=2'),
        throwsA(isA<OfflineUnavailable>()),
      );
    },
  );
  test('report logos are isolated by API and signed-in outlet', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final api = Uri.parse('https://outlets.example/api/v1/');
    final first = OutletReportLogo(api, 12), second = OutletReportLogo(api, 13);
    await OutletReportLogo.storage.write(
      key: first.key,
      value: base64Encode([1, 2, 3]),
    );
    expect(await OutletReportLogo(api, '12').read(), [1, 2, 3]);
    expect(await second.read(), isNull);
    expect(
      await OutletReportLogo(
        Uri.parse('https://staging.example/api/v1/'),
        12,
      ).read(),
      isNull,
    );
  });
  test('overview PDF renders the expanded metrics and daily tables', () async {
    final demo = DemoOutlet(DateTime(2026, 12, 1, 12));
    final slices = [
      for (final m in Measure.values)
        AnalyticsSlice(
          m,
          List<DataRowMap>.from(demo.read(m.endpoint, [])),
          start: '2026-11-25',
          end: '2026-12-01',
        ),
    ];
    final summary = dailySummary(slices);
    for (final m in [
      Measure.voc,
      Measure.ammonia,
      Measure.sulfide,
      Measure.smoke,
    ]) {
      expect(slices.firstWhere((s) => s.measure == m).trend.length, 7);
      expect(summary.last.containsKey(m.field), true);
    }
    final bytes = await buildReportPdf(
      title: 'Outlet performance',
      scope: 'RO: Sample outlet | All machines | Period: 25 Nov - 01 Dec 2026',
      rows: summary,
      charts: overviewGraphics(slices),
      metrics: {for (final s in slices) s.caption: s.formatted},
      font: await rootBundle.load('assets/manrope.ttf'),
      clientLogo: await File('test/fixtures/sample-ro-logo.png').readAsBytes(),
      companyLogo: (await rootBundle.load('assets/report-company.png')).buffer
          .asUint8List(),
    );
    final preview = Platform.environment['RO_PDF_PREVIEW'];
    if (preview != null) await File(preview).writeAsBytes(bytes);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(latin1.decode(bytes).trimRight().endsWith('%%EOF'), true);
  });
}
