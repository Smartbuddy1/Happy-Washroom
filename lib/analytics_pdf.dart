import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'analytics_data.dart';

const paperColumns = {
  'machineId': 'Machine',
  'machine_name': 'Machine',
  'machineName': 'Machine',
  'date_ymd': 'Date',
  'date': 'Date',
  'timestamp': 'Recorded',
  'created_at': 'Recorded',
  'message': 'Message',
  'status': 'Status',
  'severity': 'Severity',
  'rating': 'Rating',
  'comment': 'Comment',
  'reasons': 'Reasons',
  'visits': 'Visits',
  'events': 'Alerts',
  'tempAvg': 'Temp °C',
  'humidityAvg': 'Humidity %',
  'vocAvg': 'VOC ppm',
  'nh3Avg': 'NH3 ppm',
  'h2sAvg': 'H2S ppm',
  'smokeAvg': 'Smoke ppm',
  'waterAvg': 'Water %',
  'minimum': 'Minimum',
  'maximum': 'Maximum',
  'transactions': 'Samples',
  'avg_water': 'Water %',
  'avg_temp': 'Temp °C',
  'temp': 'Temp °C',
  'humidity': 'Humidity %',
  'water': 'Water %',
  'vocGas': 'VOC',
  'nh3': 'NH3',
  'h2s': 'H2S',
  'smoke': 'Smoke',
};

const readingColumns = {
  '#': '#',
  'machineId': 'MACHINE ID',
  'timestamp': 'TIMESTAMP',
  'temp': 'TEMP (°C)',
  'humidity': 'HUMIDITY (%)',
  'vocGas': 'VOC GAS (PPM)',
  'nh3': 'NH3 (PPM)',
  'h2s': 'H2S (PPM)',
  'smoke': 'SMOKE (PPM)',
  'water': 'WATER LEVEL',
};
const alertColumns = {
  'machineId': 'MACHINE ID',
  'timestamp': 'DATE & TIME',
  'status': 'STATUS',
  'severity': 'SEVERITY',
  'message': 'SENSOR ALERT',
};

String reportCell(Map row, String key, int index) {
  final value = switch (key) {
    '#' => index + 1,
    'machineId' =>
      row['display_machine_name'] ??
          row['machineName'] ??
          row['machine_name'] ??
          row['machineId'],
    'timestamp' => row['timestamp'] ?? row['created_at'] ?? row['date'],
    'message' => row['issue'] ?? row['message'],
    _ => row[key],
  };
  if (value == null || value.toString().trim().isEmpty) return '-';
  if (key == 'timestamp') {
    final parsed = DateTime.tryParse(value.toString());
    if (parsed != null) {
      final local = parsed.isUtc ? outletTime(parsed) : parsed;
      return '${isoDay(local)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
  }
  return value.toString();
}

class ReportGraphic {
  const ReportGraphic(
    this.title,
    this.points, {
    this.unit = '',
    this.bars = false,
  });
  final String title, unit;
  final List<ChartPoint> points;
  final bool bars;
}

List<ReportGraphic> sliceGraphics(AnalyticsSlice s) => [
  ReportGraphic('${s.measure.title} by day', s.trend, unit: s.measure.unit),
  ReportGraphic(
    '${s.measure.title} by machine',
    s.ranking.take(8).toList(),
    unit: s.measure.unit,
    bars: true,
  ),
];
String _svg(ReportGraphic g) {
  final points = g.points;
  final lo = points.fold<double>(0, (v, p) => math.min(v, p.value)),
      hi = points.fold<double>(0, (v, p) => math.max(v, p.value));
  double y(double v) => 88 - (v - lo) * 73 / (hi == lo ? 1 : hi - lo);
  double x(int i) =>
      12 + (points.length == 1 ? 190 : 386 * i / (points.length - 1));
  final svg = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" width="410" height="100" viewBox="0 0 410 100">',
  );
  for (final pos in [15, 51, 88]) {
    svg.write('<path d="M8 $pos H402" stroke="#d8e4ec" fill="none"/>');
  }
  if (g.bars) {
    final step = 394 / points.length;
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      svg.write(
        '<rect x="${8 + step * (i + .18)}" y="${math.min(y(0), y(p.value))}" width="${step * .64}" height="${(y(0) - y(p.value)).abs()}" fill="#067891"/>',
      );
    }
  } else {
    final coords = [
      for (var i = 0; i < points.length; i++) '${x(i)},${y(points[i].value)}',
    ].join(' ');
    svg.write(
      '<polygon points="${x(0)},${y(0)} $coords ${x(points.length - 1)},${y(0)}" fill="#daeff4"/><polyline points="$coords" fill="none" stroke="#087791" stroke-width="2.4"/>',
    );
    for (var i = 0; i < points.length; i++) {
      svg.write(
        '<circle cx="${x(i)}" cy="${y(points[i].value)}" r="2.5" fill="#065b72"/>',
      );
    }
  }
  return '${svg.toString()}</svg>';
}

Future<Uint8List> buildReportPdf({
  required String title,
  required String scope,
  required List<Map> rows,
  required List<ReportGraphic> charts,
  required Map<String, String> metrics,
  required ByteData font,
  required Uint8List companyLogo,
  Uint8List? clientLogo,
  Map<String, Uint8List> shapedCells = const {},
}) async {
  final doc = pw.Document(
    title: title,
    author: 'Happy Washroom',
    theme: pw.ThemeData.withFont(base: pw.Font.ttf(font)),
  );
  final navy = PdfColor.fromHex('#1e293b'), teal = PdfColor.fromHex('#059669');
  final shaped = shapedCells.map((k, v) => MapEntry(k, pw.MemoryImage(v)));
  final company = pw.MemoryImage(companyLogo);
  final client = clientLogo == null ? null : pw.MemoryImage(clientLogo);
  const mm = PdfPageFormat.mm;
  final stamp = outletTime(DateTime.now());
  String two(int n) => n.toString().padLeft(2, '0');
  final generated =
      '${two(stamp.day)}-${two(stamp.month)}-${stamp.year} ${two(stamp.hour % 12 == 0 ? 12 : stamp.hour % 12)}:${two(stamp.minute)} ${stamp.hour < 12 ? "AM" : "PM"}';
  final small = pw.TextStyle(
    font: pw.Font.helvetica(),
    fontSize: 7.5,
    color: PdfColor.fromHex('#64748b'),
  );
  pw.Widget signature(String name) => pw.SizedBox(
    width: 46 * mm,
    child: pw.Column(
      children: [
        pw.Divider(
          height: 1,
          thickness: .35 * mm,
          color: PdfColor.fromHex('#94a3b8'),
        ),
        pw.SizedBox(height: 2 * mm),
        pw.Text(name, style: small),
      ],
    ),
  );
  final graphs = charts.where((g) => g.points.isNotEmpty).toList();
  pw.Widget chart(ReportGraphic g) => pw.Container(
    padding: const pw.EdgeInsets.all(6),
    child: pw.Column(
      children: [
        pw.Text(
          g.title,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: navy,
          ),
        ),
        pw.SvgImage(svg: _svg(g), width: 240, height: 76),
        pw.Text(
          g.bars && g.points.length <= 8
              ? g.points
                    .map((p) => '${p.label} ${figure(p.value)}${g.unit}')
                    .join('   ')
              : '${g.points.first.label} – ${g.points.last.label} | ${figure(g.points.map((p) => p.value).reduce(math.min))} to ${figure(g.points.map((p) => p.value).reduce(math.max))}${g.unit}',
          style: const pw.TextStyle(fontSize: 8),
        ),
      ],
    ),
  );
  final fixed = switch (title) {
    'IoT Machines Inventory Report' => {
      'machineId': 'MACHINE ID',
      'status': 'STATUS',
      'rating': 'RATING',
    },
    'PCB Live Sensor Readings' => readingColumns,
    'System Alert Logs & History Report' ||
    'System Telemetry Alerts Report' ||
    'Hygiene & alerts' => alertColumns,
    _ => null,
  };
  final labels = fixed ?? paperColumns;
  final cols =
      fixed?.keys.toList() ??
      paperColumns.keys
          .where(
            (k) =>
                rows.any((r) => r[k] != null) &&
                !(k == 'date' && rows.any((r) => r['date_ymd'] != null)),
          )
          .toList();
  final keys = cols
      .where(
        (k) => [
          'machineId',
          'machine_name',
          'machineName',
          'date',
          'date_ymd',
          'timestamp',
          'created_at',
        ].contains(k),
      )
      .toList();
  final fields = cols.where((k) => !keys.contains(k)).toList();
  final tables = fixed != null || cols.length <= 7
      ? [cols]
      : [
          for (var i = 0; i < fields.length; i += 5)
            [...keys, ...fields.skip(i).take(5)],
        ];
  final landscape = title.toLowerCase().contains('sensor telemetry');
  doc.addPage(
    pw.MultiPage(
      pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(14 * mm, 6.5 * mm, 14 * mm, 5 * mm),
      maxPages: 10000,
      header: (c) => c.pageNumber > 1
          ? pw.SizedBox(height: 12 * mm)
          : pw.Column(
              children: [
                pw.Row(
                  children: [
                    pw.SizedBox(
                      width: 32 * mm,
                      height: 18 * mm,
                      child: client == null
                          ? null
                          : pw.Image(client, fit: pw.BoxFit.contain),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        children: [
                          pw.Text(
                            'SMARTBUDDY PETROLEUM IOT PLATFORM',
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              font: pw.Font.helveticaBold(),
                              fontSize: 12.5,
                              color: teal,
                            ),
                          ),
                          pw.SizedBox(height: 3 * mm),
                          pw.Text(
                            title.toUpperCase(),
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              fontSize: title.length > 32 ? 9 : 10.5,
                              font: pw.Font.helveticaBold(),
                              color: navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(
                      width: 32 * mm,
                      height: 18 * mm,
                      child: pw.Image(company, fit: pw.BoxFit.contain),
                    ),
                  ],
                ),
                pw.SizedBox(height: 2.5 * mm),
                pw.Text(
                  scope,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: 9, color: navy),
                ),
                pw.SizedBox(height: 2 * mm),
                pw.Text(
                  'Date: $generated   |   RO Manager   |   Records: ${rows.length}',
                  style: small,
                ),
                pw.SizedBox(height: 2 * mm),
                pw.Divider(height: 1, thickness: .7 * mm, color: teal),
                pw.SizedBox(height: 5 * mm),
              ],
            ),
      footer: (c) => pw.SizedBox(
        height: 25 * mm,
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            if (c.pageNumber == c.pagesCount)
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  signature('System Administrator'),
                  signature('Authorized Signatory'),
                ],
              ),
            pw.SizedBox(height: 2 * mm),
            pw.Divider(
              height: 1,
              thickness: .25 * mm,
              color: PdfColor.fromHex('#e2e8f0'),
            ),
            pw.SizedBox(height: 1.5 * mm),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'AARYA INNOVTECH PVT. LTD. CIN: U29305MH2019PTC327551 | +91 9359604384 | https://aaryainnovtech.com/',
                        style: small,
                      ),
                      pw.Text(
                        'Nashik Office: Flat No.4A, Sayali Darshan A-Wing, Makhamalabad Road, Nashik-422003.',
                        style: small,
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 4),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Page ${c.pageNumber} of ${c.pagesCount}',
                      style: small,
                    ),
                    pw.Text('Generated on: $generated', style: small),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
      build: (c) => [
        pw.Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final e in metrics.entries)
              pw.Container(
                color: PdfColor.fromHex('#edf6f7'),
                padding: const pw.EdgeInsets.all(8),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(e.key, style: const pw.TextStyle(fontSize: 9)),
                    pw.Text(
                      e.value,
                      style: pw.TextStyle(fontSize: 17, color: navy),
                    ),
                  ],
                ),
              ),
          ],
        ),
        pw.SizedBox(height: 6),
        if (rows.isEmpty) pw.Text('No records for this selection.'),
        for (final columns in tables.where((c) => c.isNotEmpty))
          pw.TableHelper.fromTextArray(
            headers: columns.map((k) => labels[k]!.toUpperCase()).toList(),
            data: [
              for (var i = 0; i < rows.length; i++)
                [for (final k in columns) reportCell(rows[i], k, i)],
            ],
            cellBuilder: (column, value, index) {
              final image = shaped[value];
              if (image == null) return null;
              return pw.Image(
                image,
                width: image.width! / 3,
                fit: pw.BoxFit.contain,
                alignment: pw.Alignment.centerLeft,
              );
            },
            headerDecoration: pw.BoxDecoration(color: teal),
            headerStyle: const pw.TextStyle(
              color: PdfColors.white,
              fontSize: 8,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            border: pw.TableBorder.all(
              color: PdfColor.fromHex('#e2e8f0'),
              width: .1 * mm,
            ),
            cellPadding: const pw.EdgeInsets.all(4),
            oddRowDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#f8fafc'),
            ),
          ),
        if (graphs.isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 10),
            child: pw.Center(
              child: pw.Text(
                'GRAPHICAL SENSOR ANALYSIS & TRENDS',
                style: pw.TextStyle(
                  font: pw.Font.helveticaBold(),
                  fontSize: 10.5,
                ),
              ),
            ),
          ),
        for (var i = 0; i < graphs.length; i += 2)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Flexible(child: chart(graphs[i])),
              if (i + 1 < graphs.length)
                pw.Flexible(child: chart(graphs[i + 1])),
            ],
          ),
      ],
    ),
  );
  return doc.save();
}

List<ReportGraphic> overviewGraphics(List<AnalyticsSlice> all) => [
  for (final s in all)
    ReportGraphic(
      '${s.measure.title} by day',
      s.trend,
      unit: s.measure.unit,
      bars: s.measure.isCount,
    ),
  if (all.isNotEmpty)
    ReportGraphic(
      'Visits by machine',
      all.first.ranking.take(8).toList(),
      bars: true,
    ),
];
