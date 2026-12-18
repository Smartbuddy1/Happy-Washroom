part of 'workspace.dart';

Widget homeView(BuildContext c, Map d, String site, Go go) {
  final machines = rows(d['machines']),
      alerts = rows(d['alerts']).where(openAlert).toList(),
      feedback = rows(d['feedback']);
  final stats = d['analytics/dashboard-stats'] as Map;
  final week = rows(stats['dailyFootfall']).reversed
      .take(7)
      .toList()
      .reversed
      .toList();
  final max = week.fold<double>(
    1,
    (a, r) => (number(r['users']) ?? 0) > a ? number(r['users'])! : a,
  );
  final firstCount = number(week.firstOrNull?['users']);
  final todayCount = number(stats['todayUsers']);
  final difference = firstCount == null || todayCount == null || week.length < 2
      ? null
      : (todayCount - firstCount).round();
  final firstDate = DateTime.tryParse(
    week.firstOrNull?['fullDay']?.toString() ?? '',
  );
  final firstLabel = firstDate == null
      ? (week.firstOrNull?['day']?.toString() ?? 'day 1')
      : MaterialLocalizations.of(c).formatShortMonthDay(firstDate);
  DateTime? seen(Map row) =>
      DateTime.tryParse((row['last_seen'] ?? row['updated_at']).toString());
  final recent = machines.where((row) => seen(row) != null).toList()
    ..sort((a, b) => seen(b)!.compareTo(seen(a)!));
  final statsTime =
      d['_savedByResource']?['analytics/dashboard-stats'] as DateTime?;
  final instant = statsTime ?? DateTime.now();
  final date = MaterialLocalizations.of(c).formatFullDate(outletTime(instant));
  final theme = Theme.of(c);
  final savedDay = statsTime != null;
  final lastDay = DateTime.tryParse(
    week.lastOrNull?['fullDay']?.toString() ?? '',
  );
  final lastLabel = lastDay == null
      ? (week.lastOrNull?['day']?.toString() ?? '')
      : MaterialLocalizations.of(c).formatShortMonthDay(lastDay);
  Widget summary(
    String label,
    String count,
    IconData icon,
    bool accent,
    VoidCallback open,
  ) {
    final scheme = theme.colorScheme;
    final foreground = accent ? scheme.onPrimary : scheme.onSecondaryContainer;
    return Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 21, color: foreground),
              const Spacer(),
              Icon(Icons.chevron_right_rounded, size: 18, color: foreground),
            ],
          ),
          const SizedBox(height: 12),
          Text(count, style: display(34, color: foreground)),
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(color: foreground),
          ),
        ],
      ),
      color: accent ? scheme.primary : scheme.secondaryContainer,
      tap: open,
    );
  }

  final chart = Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 42,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < week.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Semantics(
                    label: "${week[i]['day']}, ${week[i]['users']} visits",
                    child: FractionallySizedBox(
                      alignment: Alignment.bottomCenter,
                      heightFactor: ((number(week[i]['users']) ?? 0) / max)
                          .clamp(.04, 1),
                      widthFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: i == week.length - 1 ? aqua : Colors.white38,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Text(
        '$firstLabel – $lastLabel',
        textAlign: TextAlign.end,
        style: const TextStyle(fontSize: 12, color: Colors.white70),
      ),
    ],
  );
  Widget shortcut(
    IconData icon,
    String title,
    String count,
    VoidCallback tap,
  ) => ListTile(
    leading: Icon(icon, color: theme.colorScheme.primary),
    title: Text(title),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(count, style: display(19)),
        const Icon(Icons.chevron_right_rounded, size: 18),
      ],
    ),
    onTap: tap,
  );
  return feed([
    Row(
      children: [
        const InsetIcon(Icons.storefront_outlined),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(site, style: display(25)),
              Text(date, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    ),
    LayoutBuilder(
      builder: (context, box) {
        final visits = summary(
          savedDay ? 'Visits on saved date' : 'Visits today',
          valueOf(stats['todayUsers']),
          Icons.groups_2_outlined,
          true,
          () => go('usage'),
        );
        final feedbackTile = summary(
          stats['todayFeedbacks'] == null
              ? 'Recent feedback'
              : (savedDay ? 'Feedback on saved date' : 'Feedback today'),
          valueOf(stats['todayFeedbacks'] ?? feedback.length),
          Icons.chat_bubble_outline,
          false,
          () => go('feedback', {
            if (stats['todayFeedbacks'] != null)
              'filterDate': isoDay(outletTime(instant)),
          }),
        );
        if (box.maxWidth <
            248 * MediaQuery.textScalerOf(context).scale(14) / 14) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [visits, const SizedBox(height: 8), feedbackTile],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: visits),
              const SizedBox(width: 10),
              Expanded(child: feedbackTile),
            ],
          ),
        );
      },
    ),
    if (week.isNotEmpty)
      HeroPanel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Visit trend', style: display(18, color: Colors.white)),
            const SizedBox(height: 12),
            chart,
            if (difference != null)
              Text(
                difference == 0
                    ? 'Same visit count as $firstLabel'
                    : '${difference.abs()} ${difference > 0 ? 'more' : 'fewer'} visits than $firstLabel',
                style: const TextStyle(color: Colors.white70),
              ),
          ],
        ),
        tap: () => go('usage'),
      ),
    const Section('Outlet operations'),
    Panel(
      Column(
        children: [
          shortcut(
            Icons.memory_rounded,
            'Outlet machines',
            '${machines.length}',
            () => go('machines'),
          ),
          const Divider(height: 1),
          shortcut(
            Icons.notifications_outlined,
            'Open alerts',
            '${alerts.length}',
            () => go('alerts'),
          ),
        ],
      ),
      padding: 0,
    ),
    if (alerts.isNotEmpty)
      Entry(
        Icons.notifications_active_outlined,
        alerts.first['message'] ?? 'Outlet alert',
        machineName(alerts.first),
        warm: true,
        tap: () => go('alert', alerts.first),
      ),
    const Section('Latest machine activity'),
    if (recent.isEmpty)
      const Text('No machine activity yet.')
    else
      Entry(
        Icons.sensors,
        machineName(recent.first),
        [
          recent.first['status'],
          MaterialLocalizations.of(c)
              .formatShortDate(seen(recent.first)!.toLocal()),
          clock(seen(recent.first)),
        ].where((x) => x != null && x != '').join(' · '),
        tap: () => go('machine', recent.first),
      ),
  ]);
}

Widget waterCard(
  List<RowData> readings, {
  String label = 'Today',
  String field = 'water',
  String stamp = 'timestamp',
}) {
  final samples = readings
      .where((r) => waterPercent(r[field]) != null)
      .toList();
  String caption(Map r) =>
      '${stamp == 'timestamp' ? clock(r[stamp]) : r[stamp]} · ${valueOf(r[field], '%')}';
  return Panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: Text('Water level', style: display(17))),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 10),
        if (samples.isEmpty)
          const Text('No water readings for this period.')
        else ...[
          SizedBox(
            height: 76,
            width: double.infinity,
            child: Semantics(
              label:
                  'Water level, ${caption(samples.first)} to ${caption(samples.last)}',
              child: CustomPaint(
                painter: WaterPlot([
                  for (final r in samples) number(r[field])!,
                ]),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  caption(samples.first),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              if (samples.length > 1)
                Flexible(
                  child: Text(
                    caption(samples.last),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

Widget sensorOverview(
  BuildContext c,
  Map values,
  bool packet,
  VoidCallback openHistory,
) {
  const sensors = [
    ('Temperature', 'temp', 'live_temp', ' °C', Icons.thermostat_outlined),
    ('Humidity', 'humidity', 'live_humidity', '%', Icons.water_drop_outlined),
    ('VOC', 'vocGas', 'live_odour', ' ppm', Icons.air),
    ('Ammonia', 'nh3', 'live_nh3', ' ppm', Icons.science_outlined),
    (
      'Hydrogen sulfide',
      'h2s',
      'live_h2s',
      ' ppm',
      Icons.bubble_chart_outlined,
    ),
    ('Smoke', 'smoke', 'live_smoke', ' ppm', Icons.cloud_outlined),
  ];
  final theme = Theme.of(c);
  return Panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Sensor readings', style: display(19))),
            IconButton(
              tooltip: 'Reading history',
              onPressed: openHistory,
              icon: const Icon(Icons.history),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final count = (constraints.maxWidth / (118 * scale)).floor().clamp(
              1,
              3,
            );
            final width = (constraints.maxWidth - (count - 1) * 8) / count;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, key, liveKey, unit, icon) in sensors)
                  Container(
                    width: width,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: .055),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 16, color: theme.colorScheme.primary),
                        const SizedBox(height: 5),
                        Text(label, style: theme.textTheme.labelMedium),
                        Text(switch (finiteNumber(
                          values[packet ? key : liveKey],
                        )) {
                          final n? => '${figure(n)}$unit',
                          null => '—',
                        }, style: display(19)),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

Widget machineView(BuildContext c, Map d, Map machine, String site, Go go) {
  final saved = d['_savedByResource']?['analytics/readings'] as DateTime?;
  final instant = saved ?? DateTime.now();
  final day = isoDay(outletTime(instant));
  final packets =
      rows(d['analytics/readings'])
          .where(
            (r) =>
                sameMachine(machineName(r), machineName(machine)) &&
                DateTime.tryParse(r['timestamp'].toString()) != null,
          )
          .toList()
        ..sort(
          (a, b) =>
              DateTime.parse(a['timestamp'])
                  .compareTo(DateTime.parse(b['timestamp'])),
        );
  final readings = packets.where((r) => recordDay(r) == day).toList();
  final latest = packets.lastOrNull;
  final rawWater = latest == null ? machine['live_water'] : latest['water'];
  final water = waterPercent(rawWater);
  final low =
      rawWater.toString().trim().toLowerCase() == 'low' ||
      (water != null && water <= 20) ||
      rows(d['alerts']).any(
        (a) =>
            openAlert(a) &&
            sameMachine(machineName(a), machineName(machine)) &&
            a['message'].toString().toLowerCase().contains('water'),
      );
  final stamp = DateTime.tryParse(
    (latest == null ? machine['last_seen'] : latest['timestamp']).toString(),
  );
  final local = stamp?.toLocal();
  return feed([
    Panel(
      Row(
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(c).width < 350 ? 84 : 106,
            height: MediaQuery.sizeOf(c).width < 350 ? 84 : 106,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: ((water ?? 0) / 100).clamp(0, 1),
                    strokeWidth: 10,
                    strokeCap: StrokeCap.round,
                    color: low ? ember : blue,
                    backgroundColor: const Color(0xffe1edf1),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          water == null
                              ? waterLabel(rawWater)
                              : '${water.round()}%',
                          style: display(24),
                        ),
                      ),
                    ),
                    const Text('water', style: TextStyle(fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  machine['ro_name'] ?? site,
                  style: Theme.of(c).textTheme.bodySmall,
                ),
                Text(machineName(machine), style: display(25)),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    Pill(valueOf(machine['status'])),
                    if (low) const Pill('Low water', warm: true),
                  ],
                ),
                if (local != null)
                  Text(
                    '${latest == null ? 'Last seen' : 'Last reading'} · ${MaterialLocalizations.of(c).formatShortDate(local)} ${clock(stamp)}',
                    style: Theme.of(c).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    sensorOverview(
      c,
      latest ?? machine,
      latest != null,
      () => go('readings', machine),
    ),
    waterCard(readings, label: saved == null ? 'Today' : 'Saved day'),
    Entry(
      Icons.tune_rounded,
      'Alert thresholds',
      'Configured sensor limits',
      tap: () => go('threshold', machine),
    ),
  ]);
}
