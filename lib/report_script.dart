import 'dart:typed_data';
import 'dart:ui' as ui;

import 'analytics_pdf.dart';

/// Flutter shapes Indic conjuncts before the PDF worker lays out the table.
Future<Map<String, Uint8List>> shapeReportCells(List<Map> rows) async {
  final result = <String, Uint8List>{};
  final script = RegExp(r'[\u0900-\u097F]');
  for (var i = 0; i < rows.length; i++) {
    for (final key in paperColumns.keys) {
      final value = reportCell(rows[i], key, i);
      if (!script.hasMatch(value) || result.containsKey(value)) continue;
      final builder =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                textDirection: ui.TextDirection.ltr,
                fontFamily: 'ReportDevanagari',
                fontSize: 24,
              ),
            )
            ..pushStyle(
              ui.TextStyle(
                color: const ui.Color(0xff1e293b),
                fontFamily: 'ReportDevanagari',
                fontFamilyFallback: ['Manrope'],
              ),
            )
            ..addText(value);
      final paragraph = builder.build()
        ..layout(const ui.ParagraphConstraints(width: 480));
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawParagraph(paragraph, ui.Offset.zero);
      final picture = recorder.endRecording();
      final width = paragraph.longestLine.ceil().clamp(1, 480);
      final image = await picture.toImage(
        width,
        paragraph.height.ceil().clamp(1, 16000),
      );
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        result[value] = bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      } finally {
        image.dispose();
        picture.dispose();
        paragraph.dispose();
      }
    }
  }
  return result;
}
