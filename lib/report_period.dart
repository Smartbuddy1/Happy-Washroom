import 'analytics_data.dart';
import 'offline_views.dart';

/// Follow descending record IDs, even when a newer ID has an older report date.
Future<OutletRead> readReportPeriod(
  Future<OutletRead> Function(String) read,
  String resource, {
  required String start,
  required String end,
  String machine = '',
  bool Function()? cancelled,
}) async {
  final feedback = resource == 'feedback';
  final limit = feedback ? 200 : 500;
  final records = <DataRowMap>[];
  DateTime? oldest;
  int? cursor;
  do {
    if (cancelled?.call() == true) throw StateError('Report closed.');
    final path = feedback && cursor == null
        ? resource
        : Uri(
            path: resource,
            queryParameters: {
              'limit': '$limit',
              if (!feedback && machine.isNotEmpty) 'machineId': machine,
              if (cursor != null) 'beforeId': '$cursor',
            },
          ).toString();
    final response = await read(path);
    final page = (response.data as List).cast<Map>();
    final saved = response.savedAt;
    if (saved != null && (oldest == null || saved.isBefore(oldest))) {
      oldest = saved;
    }
    for (final row in page) {
      final day = recordDay(row);
      if (day.compareTo(start) >= 0 &&
          day.compareTo(end) <= 0 &&
          (machine.isEmpty || sameMachine(machine, recordMachine(row)))) {
        records.add(Map<String, dynamic>.from(row));
      }
    }
    if (page.length < limit) break;
    final next = int.tryParse(page.last['id'].toString());
    if (next == null || next < 1 || (cursor != null && next >= cursor)) {
      throw StateError('Could not retrieve the complete report history.');
    }
    cursor = next;
  } while (true);
  return (data: records, savedAt: oldest);
}
