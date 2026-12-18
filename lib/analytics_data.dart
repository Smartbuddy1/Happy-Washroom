import 'dart:math' as math;

typedef DataRowMap = Map<String, dynamic>;
typedef ChartPoint = ({String label, double value});

enum Measure {
  visits('Visits', 'visits', 'analytics/usage-reports', '', true),
  water('Water level', 'waterAvg', 'analytics/sensor-reports', '%', false),
  temperature(
    'Temperature',
    'tempAvg',
    'analytics/sensor-reports',
    ' °C',
    false,
  ),
  humidity('Humidity', 'humidityAvg', 'analytics/sensor-reports', '%', false),
  alerts('Alerts', 'events', 'alerts', '', true),
  feedback('Visitor rating', 'rating', 'feedback', ' / 5', false),
  voc('VOC', 'vocAvg', 'analytics/sensor-reports', ' ppm', false),
  ammonia('Ammonia', 'nh3Avg', 'analytics/sensor-reports', ' ppm', false),
  sulfide(
    'Hydrogen sulfide',
    'h2sAvg',
    'analytics/sensor-reports',
    ' ppm',
    false,
  ),
  smoke('Smoke', 'smokeAvg', 'analytics/sensor-reports', ' ppm', false);

  const Measure(this.title, this.field, this.endpoint, this.unit, this.isCount);
  final String title, field, endpoint, unit;
  final bool isCount;
  double? samples(Map row) {
    final key = field.replaceFirst('Avg', 'Samples');
    return finiteNumber(row.containsKey(key) ? row[key] : row['transactions']);
  }
}

String isoDay(DateTime t) => t.toIso8601String().substring(0, 10);
// The reporting API groups by the Indian outlet's business day.
DateTime outletTime(DateTime t) =>
    t.toUtc().add(const Duration(hours: 5, minutes: 30));
String recordDay(Map r) {
  final explicit = r['date_ymd'] ?? r['date'];
  final value = (explicit ?? r['timestamp'] ?? r['created_at'] ?? '')
      .toString();
  if (explicit == null) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null && parsed.isUtc) return isoDay(outletTime(parsed));
  }
  return RegExp(r'^\d{4}-\d\d-\d\d').stringMatch(value) ?? '';
}

String recordMachine(Map r) =>
    (r['machineId'] ??
            r['display_machine_name'] ??
            r['machine_name'] ??
            r['machineName'] ??
            r['name'] ??
            '')
        .toString();
bool sameMachine(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();
double? finiteNumber(dynamic x) {
  final n = double.tryParse(x.toString());
  return n?.isFinite == true ? n : null;
}

String figure(double? n) {
  if (n == null) return '—';
  return n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);
}

class _Bucket {
  double sum = 0, weight = 0;
  void add(double v, double w) {
    sum += v * w;
    weight += w;
  }

  double value(bool count) => count ? sum : sum / weight;
}

class AnalyticsSlice {
  AnalyticsSlice(
    this.measure,
    Iterable<DataRowMap> source, {
    required this.start,
    required this.end,
    this.machine = '',
    this.coverageNote,
  }) {
    final days = <String, _Bucket>{},
        machines = <String, _Bucket>{},
        total = _Bucket();
    final labels = <String, String>{};
    for (final row in source) {
      final day = recordDay(row), id = recordMachine(row);
      if (day.compareTo(start) < 0 ||
          day.compareTo(end) > 0 ||
          (machine.isNotEmpty && !sameMachine(id, machine))) {
        continue;
      }
      records.add(row);
      final v = measure == Measure.alerts
          ? 1.0
          : finiteNumber(row[measure.field]);
      if (v == null) continue;
      final w = measure.endpoint == 'analytics/sensor-reports'
          ? (measure.samples(row) ?? 1.0)
          : 1.0;
      if (w <= 0) continue;
      total.add(v, w);
      (days[day] ??= _Bucket()).add(v, w);
      final label = labels.putIfAbsent(
        id.trim().toLowerCase(),
        () => machine.isNotEmpty
            ? machine
            : id.trim().isEmpty
            ? 'Unassigned'
            : id.trim(),
      );
      (machines[label] ??= _Bucket()).add(v, w);
    }
    value = total.weight == 0
        ? (measure.isCount ? 0 : null)
        : total.value(measure.isCount);
    final dates = days.keys.toList()..sort();
    for (final day in dates) {
      trend.add((label: day, value: days[day]!.value(measure.isCount)));
    }
    ranking.addAll(
      machines.entries.map(
        (e) => (label: e.key, value: e.value.value(measure.isCount)),
      ),
    );
    ranking.sort((a, b) {
      final order = b.value.compareTo(a.value);
      return order == 0 ? a.label.compareTo(b.label) : order;
    });
  }
  final Measure measure;
  final String start, end, machine;
  final String? coverageNote;
  final records = <DataRowMap>[];
  late final double? value;
  final trend = <ChartPoint>[], ranking = <ChartPoint>[];
  String get formatted =>
      value == null ? '—' : '${figure(value)}${measure.unit}';
  String get caption => measure.isCount
      ? 'Total ${measure.title.toLowerCase()}'
      : 'Average ${measure.title.toLowerCase()}';
  double get ceiling => trend.fold<double>(0, (n, p) => math.max(n, p.value));
}

String? reportCoverage(String resource, int received) => switch (resource) {
  'feedback' when received >= 200 => 'Ratings cover the latest 200 outlet responses. Earlier feedback may be missing.',
  'analytics/sensor-reports' ||
  'analytics/usage-reports' when received >= 10000 => 'Report reached the 10,000-row limit. Select a shorter period or one machine for a more complete result.',
  _ => null,
};

List<DataRowMap> dailySummary(List<AnalyticsSlice> slices) {
  final days = <String, DataRowMap>{};
  for (final s in slices) {
    for (final p in s.trend) {
      (days[p.label] ??= {'date': p.label})[s.measure.field] = figure(p.value);
    }
  }
  return (days.keys.toList()..sort()).map((k) => days[k]!).toList();
}

DataRowMap inventoryRow(Map m, List<Map> alerts) {
  String norm(Object? v) => v?.toString().trim().toLowerCase() ?? '';
  final ids = {norm(m['name']), norm(m['id']), norm(m['db_id'])}..remove('');
  final active = alerts.where(
    (a) =>
        norm(a['status']) != 'resolved' &&
        [
          a['machineName'],
          a['machine_name'],
          a['machineId'],
          a['machine_id'],
        ].any((v) => ids.contains(norm(v))),
  );
  double score = 5;
  for (final a in active) {
    score -= ['critical', 'danger'].contains(norm(a['severity'])) ? 0.6 : 0.25;
  }
  double val(String key, [double fallback = 0]) =>
      double.tryParse(m[key]?.toString() ?? '') ?? fallback;
  final odor = val('live_odour'),
      nh = val('live_nh3'),
      hs = val('live_h2s'),
      smoke = val('live_smoke'),
      danger = val('smoke_limit_danger', 300);
  score -= odor > 70
      ? 0.8
      : odor > 50
      ? 0.4
      : odor > 40
      ? 0.2
      : 0;
  score -= nh > 45
      ? 0.5
      : nh > 25 && odor > 40
      ? 0.2
      : 0;
  score -= hs > 18
      ? 0.5
      : hs > 10 && odor > 40
      ? 0.2
      : 0;
  score -= smoke >= danger
      ? 0.9
      : smoke >= val('smoke_limit_low', 100)
      ? 0.4
      : 0;
  if (smoke < danger &&
      active.any(
        (a) =>
            norm(a['type']) == 'smoke' ||
            norm(a['issue'] ?? a['message']).contains('smoke'),
      )) {
    score -= .5;
  }
  final water = norm(m['live_water']).replaceAll('%', '');
  if (water.contains('empty') ||
      (water.contains('low') && !water.contains('normal')) ||
      (water != '1' && (double.tryParse(water) ?? 101) <= 20)) {
    score -= .4;
  }
  final running =
      norm(m['ro_status']) != 'inactive' &&
      [
        'active',
        'online',
        'running',
        'operational',
      ].contains(norm(m['status']));
  return {
    'machineId': m['name'] ?? m['id'],
    'status': running ? 'Active' : 'Inactive',
    'rating': '${score.clamp(2.5, 5).toStringAsFixed(1)} / 5.0',
  };
}
