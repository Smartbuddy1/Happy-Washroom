import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'analytics_data.dart';
import 'analytics_pdf.dart';
import 'ro_session.dart';
import 'report_logo.dart';
import 'report_script.dart';

Future<bool> saveOutletPdf(
  String title,
  String scope,
  List<Map> records,
  List<ReportGraphic> charts,
  Map<String, String> metrics, {
  required RoSession session,
}) async {
  final font = await rootBundle.load('assets/manrope.ttf');
  final company = await rootBundle.load('assets/report-company.png');
  final client = await OutletReportLogo.forSession(session).forReport(session);
  final bytes = await compute(_render, (
    title,
    scope,
    records,
    charts,
    metrics,
    font,
    company.buffer.asUint8List(company.offsetInBytes, company.lengthInBytes),
    client,
    await shapeReportCells(records),
  ));
  return await const MethodChannel(
        'smartbuddy/reports',
      ).invokeMethod<bool>('savePdf', {
        'name':
            'Happy-Washroom-${title.replaceAll(RegExp(r'[^a-zA-Z0-9-]+'), '-')}',
        'bytes': bytes,
      }) ??
      false;
}

Future<Uint8List> _render(
  (
    String,
    String,
    List<Map>,
    List<ReportGraphic>,
    Map<String, String>,
    ByteData,
    Uint8List,
    Uint8List?,
    Map<String, Uint8List>,
  )
  payload,
) => buildReportPdf(
  title: payload.$1,
  scope: payload.$2,
  rows: payload.$3,
  charts: payload.$4,
  metrics: payload.$5,
  font: payload.$6,
  companyLogo: payload.$7,
  clientLogo: payload.$8,
  shapedCells: payload.$9,
);
Future<bool> printReport(
  String page,
  List<Map> records, {
  required String scope,
  required RoSession session,
}) async {
  if (page == 'IoT Machines Inventory Report') {
    return saveOutletPdf(page, scope, records, [], {
      'Machines': '${records.length}',
    }, session: session);
  }
  final buckets = <String, double>{};
  final ratings = records.any((r) => r['rating'] != null),
      telemetry = records.any((r) => r['water'] != null);
  for (final r in records) {
    final key = ratings ? '${r['rating']} stars' : recordDay(r);
    if (key.isNotEmpty) buckets[key] = (buckets[key] ?? 0) + 1;
  }
  final points = buckets.keys.toList()..sort();
  return saveOutletPdf(
    switch (page) {
      'Sensor readings' => 'PCB Live Sensor Readings',
      'Alerts' => 'System Telemetry Alerts Report',
      'Alert history' => 'System Alert Logs & History Report',
      _ => page,
    },
    scope,
    records,
    [
      ReportGraphic(
        ratings
            ? 'Visitor rating distribution'
            : telemetry
            ? 'Readings per day'
            : 'Events per day',
        [for (final k in points) (label: k, value: buckets[k]!)],
        bars: true,
      ),
    ],
    {'Records': '${records.length}'},
    session: session,
  );
}

String readingCsv(List<Map> rows) {
  String escape(String v) {
    // Prevent spreadsheet formulas from executing when a text label is opened.
    if (RegExp(r'^\s*[=+@-]').hasMatch(v) && double.tryParse(v) == null) {
      v = "'$v";
    }
    return '"${v.replaceAll('"', '""')}"';
  }

  return '\uFEFF${[readingColumns.values.map(escape).join(','), for (var i = 0; i < rows.length; i++) readingColumns.keys.map((k) => escape(reportCell(rows[i], k, i))).join(',')].join('\r\n')}';
}

Future<bool> saveReadingsCsv(List<Map> rows) async =>
    await const MethodChannel('smartbuddy/reports')
        .invokeMethod<bool>('saveCsv', {
          'name': 'Happy-Washroom-Readings',
          'bytes': Uint8List.fromList(utf8.encode(readingCsv(rows))),
        }) ??
    false;
