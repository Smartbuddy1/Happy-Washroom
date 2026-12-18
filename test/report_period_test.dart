import 'package:flutter_test/flutter_test.dart';
import 'package:smartbuddy_ro/report_period.dart';

void main() {
  for (final (resource, limit) in [
    ('feedback', 200),
    ('analytics/readings', 500),
  ]) {
    test('$resource includes matching records beyond the first page', () async {
      final paths = <String>[];
      final saved = DateTime.utc(2026, 3, 1);
      final report = await readReportPeriod(
        (path) async {
          paths.add(path);
          if (paths.length == 1) {
            return (
              data: List.generate(
                limit,
                (i) => {
                  'id': limit + 1 - i,
                  'date': '2025-05-01',
                  'machineId': 'A',
                },
              ),
              savedAt: null,
            );
          }
          expect(Uri.parse(path).queryParameters['beforeId'], '2');
          return (
            data: [
              {'id': 1, 'date': '2026-04-01', 'machineId': 'A'},
            ],
            savedAt: saved,
          );
        },
        resource,
        start: '2026-04-01',
        end: '2027-03-31',
        machine: 'A',
      );
      expect(report.data, hasLength(1));
      expect(report.data.first['id'], 1);
      expect(report.savedAt, saved);
      expect(paths.length, 2);
    });
  }
  test('an unchanging cursor cannot produce a complete export', () async {
    await expectLater(
      readReportPeriod(
        (_) async =>
            (data: List.generate(200, (i) => {'id': 200 - i}), savedAt: null),
        'feedback',
        start: '2026-01-01',
        end: '2026-12-31',
      ),
      throwsStateError,
    );
  });
}
