import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'analytics_data.dart';
import 'report_period.dart';
import 'offline_views.dart';
import 'analytics_pdf.dart';
import 'reports.dart';
import 'outlet_style.dart';
import 'ro_session.dart';
import 'outlet_error.dart';

Set<String> coverageNotes(List<AnalyticsSlice> slices) =>
    slices.map((s) => s.coverageNote).whereType<String>().toSet();

enum _Period {
  today('Today', 1),
  yesterday('Yesterday', 1),
  twoDays('2D', 2),
  week('7D', 7),
  month('30D', 30),
  thisFY('This FY', null),
  lastFY('Last FY', null);

  const _Period(this.label, this.days);
  final String label;
  final int? days;
}

class AnalyticsDashboard extends StatefulWidget {
  const AnalyticsDashboard({
    required this.session,
    required this.site,
    required this.machines,
    this.omc = '',
    this.initial = Measure.visits,
    this.startOverview = false,
    this.sensorTrends = false,
    this.initialMachine = '',
    this.initialDate = '',
    super.key,
  });
  final RoSession session;
  final String omc, site, initialMachine, initialDate;
  final Measure initial;
  final bool startOverview, sensorTrends;
  final List<String> machines;
  @override
  State<AnalyticsDashboard> createState() => _Dashboard();
}

class _Dashboard extends State<AnalyticsDashboard> {
  late Measure measure;
  late String machine, start, end;
  _Period? period;
  int? focus;
  DateTime? snapshotTime;
  int loadId = 0;
  bool saving = false;
  late Future<List<AnalyticsSlice>> result;
  late bool overview;
  @override
  void initState() {
    super.initState();
    measure =
        widget.sensorTrends &&
            widget.initial.endpoint != 'analytics/sensor-reports'
        ? Measure.water
        : widget.initial;
    overview = widget.startOverview && !widget.sensorTrends;
    machine = widget.initialMachine;
    setPeriod(widget.sensorTrends ? _Period.week : _Period.today);
    if (widget.initialDate.isNotEmpty) {
      start = end = widget.initialDate;
      period = null;
    }
    result = initialLoad();
  }

  Future<List<AnalyticsSlice>> initialLoad() async {
    final initialId = loadId + 1;
    try {
      return await load();
    } on OfflineUnavailable {
      final days = period?.days;
      if (!mounted || initialId != loadId || days == null) rethrow;
      final resources = (overview ? Measure.values : [measure]).map(
        (m) => m.endpoint,
      );
      // Earlier versions opened the weekly report and cached that date range.
      final previous =
          widget.session.lastWindow(resources, machine, days) ??
          widget.session.lastWindow(resources, machine, 7);
      if (previous == null ||
          (previous.start == start && previous.end == end)) {
        rethrow;
      }
      setState(() {
        start = previous.start;
        end = previous.end;
        period = null;
      });
      return load();
    }
  }

  void setPeriod(_Period selected) {
    period = selected;
    final now = outletTime(DateTime.now());
    final days = selected.days;
    if (days != null) {
      final last = DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: selected == _Period.yesterday ? 1 : 0));
      start = isoDay(last.subtract(Duration(days: days - 1)));
      end = isoDay(last);
    } else {
      final currentYear = now.year - (now.month < 4 ? 1 : 0);
      final year = selected == _Period.thisFY ? currentYear : currentYear - 1;
      start = isoDay(DateTime.utc(year, 4));
      end = isoDay(
        selected == _Period.thisFY ? now : DateTime.utc(year + 1, 3, 31),
      );
    }
  }

  Future<List<AnalyticsSlice>> load() async {
    final idOfLoad = ++loadId;
    final times = <DateTime>[];
    final measures = overview ? Measure.values : [measure],
        a = start,
        b = end,
        id = machine;
    final datasets = <String, List<DataRowMap>>{};
    await Future.wait(
      measures.map((m) => m.endpoint).toSet().map((resource) async {
        final query = resource.startsWith('analytics/');
        final path = query
            ? Uri(
                path: resource,
                queryParameters: {
                  'startDate': a,
                  'endDate': b,
                  if (id.isNotEmpty) 'machineId': id,
                },
              ).toString()
            : resource;
        final read = resource == 'feedback'
            ? await readReportPeriod(
                widget.session.readView,
                resource,
                start: a,
                end: b,
                machine: id,
                cancelled: () => !mounted || loadId != idOfLoad,
              )
            : await widget.session.readView(path);
        final response = read.data;
        if (read.savedAt != null) times.add(read.savedAt!);
        datasets[resource] = (response as List)
            .map((r) => Map<String, dynamic>.from(r))
            .toList();
      }),
    );
    if (idOfLoad == loadId) {
      times.sort();
      snapshotTime = times.firstOrNull;
    }
    return [
      for (final m in measures)
        AnalyticsSlice(
          m,
          datasets[m.endpoint]!,
          start: a,
          end: b,
          machine: id,
          coverageNote: m.endpoint == "feedback"
              ? null
              : reportCoverage(m.endpoint, datasets[m.endpoint]!.length),
        ),
    ];
  }

  void drill(Measure selected) => update(() {
    overview = false;
    measure = selected;
  });
  void update(VoidCallback change) {
    setState(() {
      change();
      focus = null;
      result = load();
    });
  }

  Future<void> chooseDates() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: outletTime(DateTime.now()),
      initialDateRange: DateTimeRange(
        start: DateTime.parse(start),
        end: DateTime.parse(end),
      ),
    );
    if (range != null && mounted) {
      update(() {
        period = null;
        start = isoDay(range.start);
        end = isoDay(range.end);
      });
    }
  }

  String scope(AnalyticsSlice s) => [
    if (widget.omc.isNotEmpty) 'OMC: ${widget.omc}',
    'RO: ${widget.site}',
    if (snapshotTime != null) 'Saved on ${snapshotTime!.toIso8601String()}',
    s.machine.isEmpty ? 'All machines' : s.machine,
    '${period?.label ?? 'Selected dates'} (${s.start} – ${s.end})',
  ].join(' · ');
  Future<void> export(AnalyticsSlice s, [List<AnalyticsSlice>? all]) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final saved = await saveOutletPdf(
        all == null ? '${s.measure.title} analytics' : 'Outlet performance',
        [
          scope(s),
          ...coverageNotes(all ?? [s]),
        ].join('\n'),
        all == null && s.measure.endpoint == 'analytics/sensor-reports'
            ? [
                for (final r in s.records)
                  {
                    'machineId': recordMachine(r),
                    'date': recordDay(r),
                    s.measure.field: r[s.measure.field],
                    'minimum': r[s.measure.field.replaceFirst('Avg', 'Min')],
                    'maximum': r[s.measure.field.replaceFirst('Avg', 'Max')],
                    'transactions': s.measure.samples(r),
                  },
              ]
            : all == null
            ? s.records
            : dailySummary(all),
        all == null ? sliceGraphics(s) : overviewGraphics(all),
        all != null
            ? {for (final item in all) item.caption: item.formatted}
            : {
                s.caption: s.formatted,
                'Reporting machines': '${s.ranking.length}',
                'Days with measurements': '${s.trend.length}',
              },
        session: widget.session,
      );
      if (saved && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('PDF saved')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not save report. ${readableError(e)}')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget overviewView(List<AnalyticsSlice> all) {
    final visits = all.first;
    final scheme = Theme.of(context).colorScheme;
    final water = all.firstWhere((s) => s.measure == Measure.water);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeroPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PdfReportHeader(
                'Outlet footfall',
                busy: saving,
                onDark: true,
                onExport: () => export(visits, all),
              ),
              Text(
                '${visits.formatted} visits',
                style: display(39, color: Colors.white),
              ),
              Text(
                '$start  –  $end',
                style: const TextStyle(color: Colors.white70),
              ),
              if (visits.trend.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 82,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _Trend(
                      visits.trend,
                      visits.trend.length - 1,
                      true,
                      const Color(0xff8fdfd2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          tap: () => drill(Measure.visits),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (c, b) {
            final scale = MediaQuery.textScalerOf(c).scale(14) / 14;
            final cols = (b.maxWidth / (145 * scale)).floor().clamp(1, 3);
            final width = (b.maxWidth - (cols - 1) * 9) / cols;
            return Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                for (final item in all)
                  SizedBox(
                    width: width,
                    child: Panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InsetIcon(switch (item.measure) {
                            Measure.visits => Icons.groups_2_outlined,
                            Measure.water => Icons.water_drop_outlined,
                            Measure.temperature => Icons.thermostat,
                            Measure.humidity => Icons.grain,
                            Measure.alerts =>
                              Icons.notifications_active_outlined,
                            Measure.feedback => Icons.grade_outlined,
                            Measure.voc ||
                            Measure.ammonia ||
                            Measure.sulfide ||
                            Measure.smoke => Icons.air,
                          }, warm: item.measure == Measure.alerts),
                          const SizedBox(height: 8),
                          Text(item.formatted, style: display(26)),
                          Text(
                            item.caption,
                            style: Theme.of(c).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      tap: () => drill(item.measure),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Water level by machine', style: display(20)),
              const SizedBox(height: 10),
              if (water.ranking.isEmpty)
                const Text('No water readings for this period.'),
              for (final point in water.ranking.take(5))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(point.label),
                  subtitle: LinearProgressIndicator(
                    value: (point.value / 100).clamp(0, 1),
                    color: scheme.primary,
                  ),
                  trailing: Text('${figure(point.value)}%'),
                  onTap: () => update(() {
                    overview = false;
                    measure = Measure.water;
                    machine = point.label;
                  }),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext c) {
    final scheme = Theme.of(c).colorScheme;
    return RefreshIndicator(
      onRefresh: () async {
        widget.session.retryConnection();
        update(() {});
        try {
          await result;
        } catch (_) {
          /* Retry remains available. */
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Text(widget.site, style: Theme.of(c).textTheme.labelLarge),
          const SizedBox(height: 3),
          if (widget.sensorTrends) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<Measure>(
              initialValue: measure,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Sensor',
                prefixIcon: Icon(Icons.show_chart),
              ),
              items: [
                for (final m in Measure.values.where(
                  (m) => m.endpoint == 'analytics/sensor-reports',
                ))
                  DropdownMenuItem(value: m, child: Text(m.title)),
              ],
              onChanged: (m) {
                if (m != null) drill(m);
              },
            ),
          ] else ...[
            Text('Outlet analytics', style: display(34)),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: const Text('Overview'),
                      selected: overview,
                      onSelected: (_) => update(() => overview = true),
                    ),
                  ),
                  for (final m in Measure.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: !overview && measure == m,
                        showCheckmark: false,
                        label: Text(m.title),
                        onSelected: (_) => drill(m),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: ValueKey(machine),
            initialValue: machine,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Machine',
              prefixIcon: Icon(Icons.memory_rounded),
            ),
            items: [
              for (final id in {'', ...widget.machines, machine})
                DropdownMenuItem(
                  value: id,
                  child: Text(id.isEmpty ? 'All outlet machines' : id),
                ),
            ],
            onChanged: (id) => update(() => machine = id ?? ''),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final option in _Period.values)
                ChoiceChip(
                  label: Text(option.label),
                  selected: period == option,
                  onSelected: (_) => update(() => setPeriod(option)),
                ),
              ActionChip(
                avatar: const Icon(Icons.date_range, size: 16),
                label: Text(period == null ? 'Edit dates' : 'Dates'),
                onPressed: chooseDates,
              ),
            ],
          ),
          const SizedBox(height: 10),
          FutureBuilder<List<AnalyticsSlice>>(
            key: ObjectKey(result),
            future: result,
            builder: (c, snapshot) {
              if (snapshot.hasError) {
                return Entry(
                  Icons.refresh,
                  'Could not load ${measure.title.toLowerCase()}',
                  '${readableError(snapshot.error!)} Tap to retry.',
                  tap: () {
                    widget.session.retryConnection();
                    update(() {});
                  },
                );
              }
              final all = snapshot.data;
              if (all == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (overview) {
                return Column(
                  children: [
                    if (snapshotTime != null)
                      SavedBanner(snapshotTime!, () {
                        widget.session.retryConnection();
                        update(() {});
                      }),
                    for (final note in coverageNotes(all))
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: Text(note),
                      ),
                    overviewView(all),
                  ],
                );
              }
              final s = all.first;
              final series = s.trend;
              final selected = series.isEmpty
                  ? null
                  : series[(focus ?? series.length - 1).clamp(
                      0,
                      series.length - 1,
                    )];
              final hero = HeroPanel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (snapshotTime != null)
                      SavedBanner(snapshotTime!, () {
                        widget.session.retryConnection();
                        update(() {});
                      }),
                    PdfReportHeader(
                      s.caption,
                      busy: saving,
                      onDark: true,
                      onExport: () => export(s),
                    ),
                    Text(
                      measure == Measure.visits
                          ? '${s.formatted} visits'
                          : s.formatted,
                      style: display(44, color: Colors.white),
                    ),
                    Text(
                      '$start  –  $end',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (series.isEmpty)
                      const Text('No records for this selection.')
                    else ...[
                      Text(
                        '${selected!.label}   ·   ${figure(selected.value)}${measure.unit}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      LayoutBuilder(
                        builder: (c, box) {
                          void inspect(double x) => setState(
                            () => focus =
                                ((x / box.maxWidth).clamp(0, 1) *
                                        (series.length - 1))
                                    .round(),
                          );
                          return Semantics(
                            label:
                                '${measure.title} trend, ${selected.label}, ${figure(selected.value)}',
                            onIncrease: () => inspect(
                              box.maxWidth *
                                  ((focus ?? series.length - 1) + 1) /
                                  math.max(1, series.length - 1),
                            ),
                            onDecrease: () => inspect(
                              box.maxWidth *
                                  ((focus ?? series.length - 1) - 1) /
                                  math.max(1, series.length - 1),
                            ),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (e) => inspect(e.localPosition.dx),
                              onHorizontalDragUpdate: (e) =>
                                  inspect(e.localPosition.dx),
                              child: SizedBox(
                                height: 102,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: _Trend(
                                    series,
                                    focus ?? series.length - 1,
                                    measure.isCount,
                                    scheme.primaryContainer.computeLuminance() >
                                            .45
                                        ? scheme.primaryContainer
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(series.first.label.substring(5)),
                          Text(series.last.label.substring(5)),
                        ],
                      ),
                    ],
                  ],
                ),
              );
              final ranking = Panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Machine comparison', style: display(21)),
                    const SizedBox(height: 4),
                    Text(s.caption, style: Theme.of(c).textTheme.bodySmall),
                    const SizedBox(height: 10),
                    if (s.ranking.isEmpty)
                      const Text('No readings for the selected period.'),
                    for (final p in s.ranking.take(8))
                      InkWell(
                        onTap: () => update(() => machine = p.label),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text(p.label)),
                                  Text(
                                    '${figure(p.value)}${measure.unit}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                value:
                                    p.value.abs() /
                                    math.max(
                                      1,
                                      s.ranking
                                          .map((x) => x.value.abs())
                                          .reduce(math.max),
                                    ),
                                minHeight: 6,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (s.ranking.length > 8)
                      Text('Top 8 of ${s.ranking.length} machines'),
                  ],
                ),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (s.coverageNote != null)
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(s.coverageNote!),
                    ),
                  LayoutBuilder(
                    builder: (c, b) =>
                        b.maxWidth >=
                            690 *
                                (MediaQuery.textScalerOf(c).scale(14) / 14)
                                    .clamp(1, 2)
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 6, child: hero),
                              const SizedBox(width: 12),
                              Expanded(flex: 5, child: ranking),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              hero,
                              const SizedBox(height: 10),
                              ranking,
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Pill('${s.records.length} records'),
                      Pill('${s.ranking.length} machines'),
                      if (s.records.isNotEmpty)
                        Pill('${s.trend.length} reporting days'),
                    ],
                  ),
                  if (s.records.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text('Records', style: display(20)),
                    const SizedBox(height: 6),
                    for (final r in s.records.take(12))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          recordMachine(r).isEmpty
                              ? widget.site
                              : recordMachine(r),
                        ),
                        subtitle: Text(
                          [
                            recordDay(r),
                            if (measure == Measure.alerts)
                              r['message'] ?? 'Alert',
                          ].join(' · '),
                        ),
                        trailing: Text(
                          measure == Measure.alerts
                              ? (r['status'] ?? '').toString()
                              : '${valueOf(r[measure.field])}${measure.unit}',
                        ),
                      ),
                    if (s.records.length > 12)
                      Text(
                        'Showing 12 of ${s.records.length}. The PDF includes every filtered record.',
                      ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Trend extends CustomPainter {
  _Trend(this.data, this.active, this.bars, this.color);
  final List<ChartPoint> data;
  final int active;
  final bool bars;
  final Color color;
  @override
  void paint(Canvas c, Size size) {
    final max = data.map((p) => p.value).reduce(math.max),
        min = data.map((p) => p.value).reduce(math.min);
    final lo = math.min(0.0, min),
        hi = math.max(0.0, max),
        span = hi == lo ? 1 : hi - lo;
    double y(double v) =>
        size.height - 7 - (size.height - 14) * (v - lo) / span;
    final space = size.width / data.length;
    final pts = [
      for (var i = 0; i < data.length; i++)
        Offset(space * (i + .5), y(data[i].value)),
    ];
    final grid = Paint()..color = Colors.white24;
    for (final f in [.1, .5, .9]) {
      c.drawLine(
        Offset(0, size.height * f),
        Offset(size.width, size.height * f),
        grid,
      );
    }
    final brush = Paint()..color = color;
    if (bars) {
      for (var i = 0; i < pts.length; i++) {
        final p = pts[i];
        brush.color = i == active ? Colors.white : color.withValues(alpha: .75);
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              p.dx - space * .32,
              math.min(y(0), p.dy),
              p.dx + space * .32,
              math.max(y(0), p.dy) + 1,
            ),
            const Radius.circular(3),
          ),
          brush,
        );
      }
    } else {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      c.drawPath(
        Path.from(path)
          ..lineTo(pts.last.dx, y(0))
          ..lineTo(pts.first.dx, y(0))
          ..close(),
        Paint()..color = color.withValues(alpha: .17),
      );
      c.drawPath(
        path,
        brush
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      c.drawCircle(pts[active], 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Trend old) =>
      old.data != data || old.active != active || old.color != color;
}
