part of 'workspace.dart';

const sensorNames = {
  'temp': 'Temperature',
  'humidity': 'Humidity',
  'water': 'Water level',
  'vocGas': 'Odour',
  'nh3': 'NH₃',
  'h2s': 'H₂S',
  'smoke': 'Smoke',
};

String feedbackPath(Map item, [Object? cursor]) => Uri(
  path: 'feedback',
  queryParameters: {
    'limit': '200',
    if (cursor != null) 'beforeId': '$cursor',
    if ((item['search'] ?? '').toString().isNotEmpty)
      'search': item['search'].toString(),
    if (item['rating'] != null && item['rating'] != 'All')
      'rating': item['rating'].toString(),
  },
).toString();

class ToolView extends StatefulWidget {
  const ToolView({
    required this.page,
    required this.item,
    required this.data,
    required this.site,
    required this.outlet,
    required this.go,
    required this.session,
    required this.logout,
    required this.toggleTheme,
    super.key,
  });
  final String page, site;
  final Map item, data, outlet;
  final Go go;
  final RoSession session;
  final Future<void> Function() logout;
  final VoidCallback toggleTheme;
  @override
  State<ToolView> createState() => _ToolViewState();
}

class _ToolViewState extends State<ToolView> {
  String search = '', filter = 'All', machine = '', day = '';
  late Future<ReportLogoPreview> reportLogo = loadReportLogo();
  Future<ReportLogoPreview> loadReportLogo() async =>
      OutletReportLogo.forSession(widget.session).preview(widget.session);
  bool signingOut = false, exportingPdf = false;
  bool exportingPeriod = false;
  Future<void> exportReadingsPeriod() async {
    if (exportingPeriod) return;
    final now = outletTime(DateTime.now());
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: DateTime(now.year, now.month),
        end: now,
      ),
    );
    if (!mounted || range == null) return;
    setState(() => exportingPeriod = true);
    try {
      final report = await readReportPeriod(
        widget.session.readView,
        'analytics/readings',
        start: isoDay(range.start),
        end: isoDay(range.end),
        machine: recordMachine(widget.item),
        cancelled: () => !mounted,
      );
      if (!mounted) return;
      final records = (report.data as List).cast<Map>();
      if (records.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No readings in this period.')),
        );
        return;
      }
      final saved = await saveReadingsCsv(records);
      if (saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved ${records.length} readings')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(readableError(e))));
      }
    } finally {
      if (mounted) setState(() => exportingPeriod = false);
    }
  }

  final olderFeedback = <RowData>[];
  bool fetchingFeedback = false, feedbackEnd = false;
  DateTime? feedbackSaved;
  Future<void> loadFeedback(List<RowData> first) async {
    if (fetchingFeedback || feedbackEnd) return;
    setState(() => fetchingFeedback = true);
    try {
      final cursor = (olderFeedback.isEmpty ? first : olderFeedback).last['id'];
      final read = await widget.session.readView(
        feedbackPath(widget.item, cursor),
      );
      final next = rows(read.data);
      if (mounted) {
        setState(() {
          feedbackSaved = read.savedAt ?? feedbackSaved;
          final ids = {
            for (final r in [...first, ...olderFeedback]) r['id'],
          };
          olderFeedback.addAll(next.where((r) => ids.add(r['id'])));
          feedbackEnd = next.length < 200 || next.last['id'] == cursor;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(readableError(e))));
      }
    } finally {
      if (mounted) setState(() => fetchingFeedback = false);
    }
  }

  @override
  void initState() {
    super.initState();
    search = widget.item['search'] ?? '';
    filter = widget.item['rating'] ?? 'All';
    machine = widget.item['filterMachine'] ?? '';
    day = widget.item['filterDate'] ?? '';
  }

  Future<void> pickDay() async {
    final now = DateTime.now();
    final selection = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(day) ?? now,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (selection != null && mounted) {
      setState(() => day = selection.toIso8601String().split('T').first);
    }
  }

  Widget filters(Iterable<String> values) => Wrap(
    spacing: 6,
    runSpacing: 0,
    children: [
      for (final v in values)
        ChoiceChip(
          label: Text(v),
          selected: filter == v,
          onSelected: (_) {
            final next = v == filter ? 'All' : v;
            if (widget.page == 'feedback') {
              widget.go('feedback', {
                ...widget.item,
                'search': search.trim(),
                'rating': next,
              });
            } else {
              setState(() => filter = next);
            }
          },
        ),
    ],
  );
  Widget reportButton(
    String title,
    List<RowData> data, {
    required String heading,
  }) {
    final onExport = data.isEmpty
        ? null
        : () async {
            if (exportingPdf) return;
            setState(() => exportingPdf = true);
            try {
              final saved = await printReport(
                title,
                data,
                session: widget.session,
                scope: [
                  if (widget.outlet['omc_name'] != null)
                    'OMC: ${widget.outlet['omc_name']}',
                  'RO: ${widget.site}',
                  if (machine.isNotEmpty) machine,
                  if (day.isNotEmpty) day,
                  if (filter != 'All') filter,
                  if (widget.page == 'feedback' &&
                      rows(widget.data['feedback']).length >= 200 &&
                      !feedbackEnd)
                    'Filtered from ${200 + olderFeedback.length} loaded responses',
                  if (widget.page == 'feedback' && search.trim().isNotEmpty)
                    'Search: $search',
                  if (['readings', 'visitors'].contains(widget.page) &&
                      recordsAtLimit)
                    'Based on this page of $readingLimit records',
                  if (widget.data['_savedAt'] != null)
                    'Saved on ${widget.data['_savedAt']}',
                ].join(' · '),
              );
              if (mounted && saved) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('PDF saved')));
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(readableError(e))));
              }
            } finally {
              if (mounted) setState(() => exportingPdf = false);
            }
          };
    return PdfReportHeader(heading, onExport: onExport, busy: exportingPdf);
  }

  Widget link(IconData icon, String page, String sub, [Map? item]) =>
      Entry(icon, titles[page]!, sub, tap: () => widget.go(page, item));
  Widget settingsLink(
    IconData icon,
    String page, {
    String? detail,
    Map? item,
  }) => SettingsRow(
    icon,
    titles[page]!,
    detail: detail,
    tap: () => widget.go(page, item),
  );
  bool get recordsAtLimit =>
      rows(widget.data[resources[widget.page]?.firstOrNull]).length >=
      readingLimit;
  Widget? olderPage(List<RowData> records) {
    if (records.length < readingLimit) return null;
    final cursor = int.tryParse(records.last['id'].toString());
    if (cursor == null || cursor <= 0) return null;
    return OutlinedButton.icon(
      icon: const Icon(Icons.history),
      label: const Text('Show older records'),
      onPressed: () =>
          widget.go(widget.page, {...widget.item, 'beforeId': cursor}),
    );
  }

  String stamp(Map r) =>
      valueOf(r['timestamp'] ?? r['created_at'])
          .replaceAll('T', ' ')
          .split('.')
          .first;
  RowData fieldValues(Map source, Map<String, String> fields) => {
    for (final e in fields.entries)
      if (source[e.key] != null) e.value: source[e.key],
  };
  Widget facts(Map values) => Panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: values.isEmpty
          ? [const Text('No measurements available.')]
          : [
              for (final e in values.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final label = Text(
                        e.key.toString(),
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                      final value = Text(
                        valueOf(e.value),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      );
                      final scale =
                          MediaQuery.textScalerOf(context).scale(14) / 14;
                      if (box.maxWidth < 260 * scale ||
                          valueOf(e.value).length > 30) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [label, const SizedBox(height: 2), value],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: label),
                          const SizedBox(width: 8),
                          Flexible(child: value),
                        ],
                      );
                    },
                  ),
                ),
            ],
    ),
  );
  @override
  Widget build(BuildContext c) {
    final page = widget.page, d = widget.data, item = widget.item;
    final widgets = <Widget>[
      if (tabIds.contains(page)) Text(titles[page]!, style: display(34)),
    ];
    final records = rows(
      (resources[page] ?? []).isEmpty ? null : d[resources[page]!.first],
    );
    switch (page) {
      case 'machines':
        final filtered = records.where(
          (r) => (machineName(r) + (r['ro_name'] ?? widget.site))
              .toLowerCase()
              .contains(search.toLowerCase()),
        );
        widgets.addAll([
          TextField(
            onChanged: (v) => setState(() => search = v),
            decoration: const InputDecoration(
              hintText: 'Search machine or outlet',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          reportButton(
            'IoT Machines Inventory Report',
            [for (final r in filtered) inventoryRow(r, rows(d['alerts']))],
            heading:
                '${filtered.length} outlet ${filtered.length == 1 ? 'machine' : 'machines'}',
          ),
          for (final r in filtered)
            Entry(
              Icons.memory_rounded,
              machineName(r),
              [
                r['status'],
                if (r['live_water'] != null)
                  '${waterLabel(r['live_water'])} water',
              ].whereType<String>().join(' · '),
              tap: () => widget.go('machine', r),
            ),
          if (filtered.isEmpty) const Text('No matching machines.'),
        ]);
        break;
      case 'more':
        widgets.addAll([
          const Section('Reports & activity'),
          SettingsGroup([
            settingsLink(
              Icons.stacked_line_chart,
              'studio',
              detail: 'Outlet visits, ratings and performance',
            ),
            settingsLink(Icons.description_outlined, 'reports'),
            settingsLink(
              Icons.insights,
              'analysis',
              detail: 'See how a reading changes over time',
            ),
            settingsLink(
              Icons.sensors,
              'readings',
              detail: 'View each reading and when it was recorded',
            ),
            settingsLink(Icons.chat_bubble_outline, 'feedback'),
          ]),
          const Section('Account & settings'),
          SettingsGroup([
            settingsLink(
              Icons.account_circle_outlined,
              'profile',
              detail: widget.site,
            ),
            settingsLink(Icons.notifications_outlined, 'notices'),
            SettingsRow(Icons.contrast, 'Appearance', tap: widget.toggleTheme),
          ]),
        ]);
        break;
      case 'profile':
        final user = widget.session.user ?? {};
        final name = user['name']?.toString().trim() ?? '';
        final username = user['username']?.toString().trim() ?? '';
        final org = widget.outlet['omc_name']?.toString().trim() ?? '';
        final orgId = widget.outlet['omc_id'] ?? user['omcId'];
        widgets.addAll([
          HeroPanel(
            SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.storefront_outlined, size: 18, color: aqua),
                      SizedBox(width: 8),
                      Expanded(child: Text('Assigned outlet')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(widget.site, style: display(28, color: Colors.white)),
                ],
              ),
            ),
          ),
          const Section('Account'),
          SettingsGroup([
            SettingsRow(
              Icons.badge_outlined,
              name.isEmpty ? 'RO Manager' : name,
              detail: name.isEmpty ? null : 'RO Manager',
            ),
            if (username.isNotEmpty && username != name)
              SettingsRow(Icons.person_outline, 'Sign-in ID', detail: username),
            if (org.isNotEmpty || orgId != null)
              SettingsRow(
                Icons.business_outlined,
                org.isEmpty ? 'Organisation ID' : 'Organisation',
                detail: org.isEmpty ? orgId.toString() : org,
              ),
          ]),
          const Section('Settings'),
          SettingsGroup([
            FutureBuilder<ReportLogoPreview>(
              future: reportLogo,
              builder: (_, snapshot) {
                final logo = snapshot.data;
                final image = logo?.bytes;
                return SettingsRow(
                  Icons.image_outlined,
                  'Outlet report logo',
                  leading: image == null
                      ? null
                      : Container(
                          width: 48,
                          height: 40,
                          padding: const EdgeInsets.all(3),
                          color: Colors.white,
                          child: Image.memory(
                            image,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                  detail: snapshot.hasError
                      ? 'Could not load logo · Tap to retry'
                      : logo == null
                      ? 'Loading logo…'
                      : logo.official
                      ? 'Official logo used in PDF reports'
                      : image == null
                      ? 'Choose a logo for PDF reports'
                      : 'Saved on this device · Tap to change',
                  tap: snapshot.hasError
                      ? () => setState(() {
                          reportLogo = loadReportLogo();
                        })
                      : logo == null || logo.official
                      ? null
                      : () async {
                          try {
                            final selected = await OutletReportLogo.forSession(
                              widget.session,
                            ).choose();
                            if (selected && mounted) {
                              setState(() {
                                reportLogo = loadReportLogo();
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Outlet logo saved for PDF reports',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Could not save logo. ${readableError(e)}',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                );
              },
            ),
            settingsLink(Icons.notifications_outlined, 'notices'),
            SettingsRow(Icons.contrast, 'Appearance', tap: widget.toggleTheme),
            SettingsRow(
              Icons.info_outline,
              'Policies & contact',
              tap: () => showPolicies(c),
            ),
          ]),
          SettingsGroup([
            SettingsRow(
              Icons.logout,
              signingOut ? 'Signing out…' : 'Sign out',
              destructive: true,
              tap: signingOut
                  ? null
                  : () async {
                      setState(() => signingOut = true);
                      try {
                        await widget.logout();
                      } finally {
                        if (mounted) setState(() => signingOut = false);
                      }
                    },
            ),
          ]),
        ]);
        break;
      case 'alert':
        final target = records
            .where((r) => sameMachine(machineName(r), machineName(item)))
            .firstOrNull;
        widgets.addAll([
          Entry(
            Icons.notifications_outlined,
            valueOf(item['message']),
            machineName(item),
            warm: openAlert(item),
          ),
          facts({
            'Status': item['status'],
            'Severity': item['severity'],
            'Detected': stamp(item),
          }),
          if (item['message'].toString().toLowerCase().contains('water'))
            waterCard(
              rows(d['analytics/readings'])
                  .where(
                    (r) =>
                        sameMachine(machineName(r), machineName(item)) &&
                        (DateTime.tryParse(r['timestamp'].toString())?.isAfter(
                              ((d['_savedByResource']?['analytics/readings']
                                          as DateTime?) ??
                                      DateTime.now())
                                  .subtract(const Duration(hours: 6)),
                            ) ??
                            false),
                  )
                  .toList()
                  .reversed
                  .toList(),
              label: 'Last 6 hours',
            ),
          if (target != null)
            link(Icons.memory_rounded, 'machine', machineName(target), target),
        ]);
        break;
      case 'alerts':
      case 'logs':
      case 'hygiene':
        final events = records
            .where(
              (r) =>
                  (page != 'alerts' || openAlert(r)) &&
                  (page != 'hygiene' || matches(r)) &&
                  (filter == 'All' ||
                      (filter == 'Resolved'
                          ? !openAlert(r)
                          : r['severity'] == filter)),
            )
            .toList();
        widgets.addAll([
          if (page == 'alerts')
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => widget.go('logs'),
                icon: const Icon(Icons.history, size: 18),
                label: const Text('Alert history'),
              ),
            ),
          if (page == 'logs')
            filters({
              'All',
              ...records.map((r) => r['severity']).whereType<String>(),
              'Resolved',
            }),
          if (page != 'alerts')
            reportButton(
              titles[page]!,
              events,
              heading:
                  '${events.length} ${events.length == 1 ? 'event' : 'events'}',
            )
          else
            Section(
              '${events.length} ${page == 'alerts' ? 'active alerts' : 'events'}',
            ),
          for (final r in events)
            Entry(
              Icons.notifications_outlined,
              valueOf(r['message']),
              '${machineName(r)} · ${r['status']}',
              warm: openAlert(r),
              tap: () => widget.go('alert', r),
            ),
          if (events.isEmpty) const Text('No alerts match these filters.'),
        ]);
        break;
      case 'feedback':
        final needle = search.trim().toLowerCase();
        final list = [...records, ...olderFeedback]
            .where(matches)
            .where(
              (r) => [
                machineName(r),
                r['comment'],
                r['reasons'],
                recordDay(r),
              ].whereType<String>().join(' ').toLowerCase().contains(needle),
            )
            .where(
              (r) =>
                  filter == 'All' ||
                  (filter == 'Complaints'
                      ? [1, 2].contains(int.tryParse(r['rating'].toString()))
                      : r['rating'].toString() == filter),
            )
            .toList();
        final ratings = list
            .map((r) => number(r['rating']))
            .whereType<double>()
            .toList();
        widgets.addAll([
          TextFormField(
            initialValue: search,
            maxLength: 200,
            onChanged: (v) => setState(() => search = v),
            onFieldSubmitted: (_) => widget.go('feedback', {
              ...widget.item,
              'search': search.trim(),
              'rating': filter,
            }),
            decoration: InputDecoration(
              hintText: 'Search machine, comment or date',
              suffixIcon: IconButton(
                tooltip: 'Search full history',
                icon: const Icon(Icons.search),
                onPressed: () => widget.go('feedback', {
                  ...widget.item,
                  'search': search.trim(),
                  'rating': filter,
                }),
              ),
            ),
          ),

          filters(['All', 'Complaints', '1', '2', '3', '4', '5']),
          if (day.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => day = ''),
              child: Text('Showing $day · Show all dates'),
            ),
          if (feedbackSaved != null)
            Text('Earlier feedback saved on $feedbackSaved'),
          if (records.length >= 200 && !feedbackEnd)
            OutlinedButton(
              onPressed: fetchingFeedback ? null : () => loadFeedback(records),
              child: Text(
                fetchingFeedback
                    ? 'Loading…'
                    : 'Load older feedback (${records.length + olderFeedback.length} loaded)',
              ),
            ),
          reportButton(
            'Feedback',
            list,
            heading: ratings.isEmpty
                ? 'No ratings'
                : '${(ratings.reduce((a, b) => a + b) / ratings.length).toStringAsFixed(1)} / 5 · ${ratings.length} ratings',
          ),
          for (final r in list)
            Entry(
              Icons.star_outline,
              '${r['rating']} / 5',
              [
                machineName(r),
                if (r['comment']?.toString().trim().isNotEmpty == true)
                  r['comment'],
              ].join(' · '),
              tap: () => widget.go('comment', {
                ...r,
                if (olderFeedback.contains(r)) '_older': true,
              }),
            ),
        ]);
        break;
      case 'comment':
        widgets.add(
          facts({
            'Machine': machineName(item),
            ...fieldValues(item, {
              'rating': 'Rating',
              'comment': 'Visitor comment',
              'reasons': 'Visitor reasons',
              if (item['reasons'] == null) 'issue': 'Issue',
              'created_at': 'Received',
            }),
          }),
        );
        break;
      case 'threshold':
        widgets.add(Section(machineName(item)));
        const metrics = {
          'temp': ('Temperature', ' °C'),
          'humidity': ('Humidity', '%'),
          'odour': ('VOC', ' ppm'),
          'nh3': ('Ammonia', ' ppm'),
          'h2s': ('Hydrogen sulfide', ' ppm'),
          'smoke': ('Smoke', ' ppm'),
        };
        bool configured(Object? v) =>
            v != null && v.toString().trim().isNotEmpty;
        final remaining = Map.of(item)
          ..removeWhere(
            (k, v) =>
                !RegExp(
                  'limit|trigger',
                  caseSensitive: false,
                ).hasMatch(k.toString()) ||
                !configured(v),
          );
        for (final e in metrics.entries) {
          final limits = <String, dynamic>{};
          for (final level in ['Low', 'Medium', 'Danger']) {
            final v = remaining.remove('${e.key}_limit_${level.toLowerCase()}');
            if (v != null) {
              limits[level] = finiteNumber(v) == null ? v : '$v${e.value.$2}';
            }
          }
          if (limits.isNotEmpty) {
            widgets.addAll([Section(e.value.$1), facts(limits)]);
          }
        }
        final water = remaining.remove('water_level_trigger');
        if (water != null) {
          widgets.addAll([
            const Section('Water level'),
            facts({'Alert when': water}),
          ]);
        }
        if (remaining.isNotEmpty) {
          widgets.add(
            facts({
              for (final e in remaining.entries)
                e.key.toString().replaceAll('_', ' '): e.value,
            }),
          );
        }
        if (widgets.length == 1) {
          widgets.add(
            const Text('No alert thresholds configured for this machine.'),
          );
        }
        break;
      case 'reports':
        final args = {'filterMachine': machine, 'filterDate': day};
        widgets.addAll([
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: machine,
            decoration: const InputDecoration(labelText: 'Machine'),
            items: [
              for (final n in {'', ...records.map(machineName)})
                DropdownMenuItem(
                  value: n,
                  child: Text(n.isEmpty ? 'All outlet machines' : n),
                ),
            ],
            onChanged: (v) => setState(() => machine = v ?? ''),
          ),
          Entry(
            Icons.calendar_today_outlined,
            'Report date',
            day.isEmpty ? 'Default reporting period' : day,
            tap: pickDay,
          ),
          if (day.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => day = ''),
              child: const Text('Clear date'),
            ),
          SettingsGroup([
            settingsLink(
              Icons.people_outline,
              'usage',
              detail: 'Visitor counts by machine',
              item: args,
            ),
            settingsLink(
              Icons.notifications_outlined,
              'hygiene',
              detail: 'Open and resolved alerts',
              item: args,
            ),
            settingsLink(
              Icons.sensors,
              'report',
              detail: 'Daily sensor measurements',
              item: args,
            ),
            settingsLink(
              Icons.access_time,
              'visitors',
              detail: 'Individual visits by machine',
              item: args,
            ),
          ]),
        ]);
        break;
      case 'visitors':
        final visits = records.where(matches).toList();
        widgets.addAll([
          reportButton(
            'Visit timeline',
            visits,
            heading: '${visits.length} visits in timeline',
          ),
          if (machine.isNotEmpty || day.isNotEmpty)
            Text([machine, day].where((s) => s.isNotEmpty).join(' · ')),
          if (recordsAtLimit)
            const Text(
              'This page covers $readingLimit visits. Use Usage analytics for historical totals.',
            ),
          if (visits.isEmpty)
            const Text(
              'No visits in the retrieved records for this selection.',
            ),
          ?olderPage(records),
        ]);
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: widgets.length + visits.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            if (i < widgets.length) return widgets[i];
            final visit = visits[i - widgets.length];
            return Entry(Icons.access_time, machineName(visit), stamp(visit));
          },
        );
      case 'readings':
        final list = records
            .where(
              (r) =>
                  machineName(item) == 'Machine' ||
                  machineName(r).toLowerCase() ==
                      machineName(item).toLowerCase(),
            )
            .toList();
        widgets.add(
          reportButton(
            titles[page]!,
            list,
            heading: list.isEmpty ? 'Sensor readings' : machineName(list.first),
          ),
        );
        if (list.length >= readingLimit) {
          widgets.add(
            const Text(
              'This page shows $readingLimit readings. Use Analytics for daily history.',
            ),
          );
        }
        if (list.isNotEmpty) {
          widgets.addAll([
            Text('Latest on this page · ${stamp(list.first)}'),
            facts(fieldValues(list.first, sensorNames)),
            link(Icons.insights, 'analysis', 'View sensor trends', {
              'filterMachine': machineName(item) == 'Machine'
                  ? ''
                  : machineName(item),
            }),
            if (list.length > 1) const Section('Earlier readings'),
          ]);
        }
        widgets.add(
          OutlinedButton.icon(
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('Save readings CSV'),
            onPressed: list.isEmpty
                ? null
                : () async {
                    try {
                      final saved = await saveReadingsCsv(list);
                      if (mounted && saved) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('CSV saved')),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(readableError(e))),
                        );
                      }
                    }
                  },
          ),
        );
        widgets.add(
          OutlinedButton.icon(
            icon: const Icon(Icons.date_range),
            label: Text(
              exportingPeriod ? 'Preparing CSV…' : 'Save CSV for date range',
            ),
            onPressed: exportingPeriod ? null : exportReadingsPeriod,
          ),
        );
        if (olderPage(records) case final button?) widgets.add(button);
        if (list.isEmpty) {
          widgets.add(const Text('No records for this selection.'));
        }
        final offset = page == 'readings' && list.isNotEmpty ? 1 : 0;
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: widgets.length + list.length - offset,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (c, index) {
            if (index < widgets.length) return widgets[index];
            final r = list[index - widgets.length + offset];
            return Entry(
              Icons.timeline,
              machineName(r) == 'Machine' ? valueOf(r['date']) : machineName(r),
              '${stamp(r)} · ${valueOf(r['temp'], ' °C')}',
              tap: () => showModalBottomSheet<void>(
                context: c,
                showDragHandle: true,
                builder: (context) => SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Section(machineName(r)),
                        Text(stamp(r)),
                        facts(fieldValues(r, sensorNames)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
    }
    return feed(widgets);
  }

  bool matches(Map r) =>
      (machine.isEmpty || sameMachine(machineName(r), machine)) &&
      (day.isEmpty || recordDay(r) == day);
}
