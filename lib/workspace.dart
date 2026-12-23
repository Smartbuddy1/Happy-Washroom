import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'
    show MethodChannel, PlatformException, SystemUiOverlayStyle;

import 'dashboard.dart';
import 'analytics_data.dart';
import 'report_period.dart';
import 'outlet_style.dart';
import 'ro_session.dart';
import 'outlet_error.dart';
import 'scan.dart';
import 'notification_centre.dart';
import 'outlet_notifications.dart';
import 'reports.dart';
import 'report_logo.dart';

part 'monitor.dart';
part 'outlet_tools.dart';

typedef Go = void Function(String page, [Map? item]);
typedef RowData = Map<String, dynamic>;
const readingLimit = 500;
List<RowData> rows(dynamic value) => (value as List? ?? [])
    .map((r) => Map<String, dynamic>.from(r as Map))
    .toList();

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext c) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: blue,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: const Icon(Icons.wc_rounded, color: Colors.white, size: 24),
      ),
      const SizedBox(width: 9),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Happy Washroom', style: display(22)),
        ),
      ),
    ],
  );
}

void showPolicies(BuildContext c) => showModalBottomSheet(
  context: c,
  showDragHandle: true,
  builder: (c) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Section('Policies & contact'),
            const SizedBox(height: 16),
            const Text(
              'For account access, telemetry privacy, hardware warranty or service cancellations, contact your outlet administrator.',
            ),
            if (const String.fromEnvironment('RO_PRIVACY_URL').isNotEmpty)
              TextButton(
                onPressed: () async {
                  try {
                    await const MethodChannel('smartbuddy/reports')
                        .invokeMethod<void>(
                          'openPrivacyPolicy',
                          const String.fromEnvironment('RO_PRIVACY_URL'),
                        );
                  } on PlatformException {
                    if (c.mounted) {
                      ScaffoldMessenger.of(c).showSnackBar(
                        const SnackBar(
                          content: Text('Could not open the privacy policy.'),
                        ),
                      );
                    }
                  }
                },
                child: const Text('Open privacy policy'),
              ),
          ],
        ),
      ),
    ),
  ),
);

class Workspace extends StatefulWidget {
  const Workspace({
    required this.session,
    required this.onLogout,
    required this.toggleTheme,
    super.key,
  });
  final RoSession session;
  final Future<void> Function() onLogout;
  final VoidCallback toggleTheme;
  @override
  State<Workspace> createState() => _WorkspaceState();
}

typedef Destination = ({String page, Map item});
const tabIds = ['home', 'machines', 'scan', 'alerts', 'more'];
const tabLabels = ['Home', 'Machines', 'Scan', 'Alerts', 'More'];
const tabIcons = [
  Icons.home_outlined,
  Icons.memory_rounded,
  Icons.qr_code_scanner,
  Icons.notifications_outlined,
  Icons.grid_view_rounded,
];
const titles = {
  'machines': 'Machines',
  'scan': 'Scan machine',
  'alerts': 'Alerts',
  'more': 'More',
  'machine': 'Machine detail',
  'feedback': 'Outlet feedback',
  'readings': 'Sensor readings',
  'visitors': 'Visit timeline',
  'threshold': 'Alert thresholds',
  'notices': 'Notifications',
  'logs': 'Alert history',
  'alert': 'Alert detail',
  'studio': 'Analytics',
  'reports': 'Reports',
  'usage': 'Usage analytics',
  'report': 'Telemetry report',
  'analysis': 'Sensor trends',
  'hygiene': 'Hygiene & alerts',
  'profile': 'Manager profile',
  'comment': 'Feedback detail',
};
const resources = <String, List<String>>{
  'home': ['ro', 'machines', 'alerts', 'feedback', 'analytics/dashboard-stats'],
  'machines': ['machines', 'alerts'],
  'machine': ['analytics/readings', 'alerts', 'machines'],
  'threshold': ['machines'],
  'comment': ['feedback'],
  'alerts': ['alerts'],
  'notices': ['alerts'],
  'logs': ['alerts'],
  'hygiene': ['alerts'],
  'alert': ['machines', 'analytics/readings', 'alerts'],
  'feedback': ['feedback'],
  'analysis': ['machines'],
  'readings': ['analytics/readings'],
  'visitors': ['analytics/footfall-readings'],
  'usage': ['machines'],
  'report': ['machines'],
  'reports': ['machines'],
  'studio': ['machines'],
  'profile': [],
  'scan': ['ro'],
};

class _WorkspaceState extends State<Workspace> with WidgetsBindingObserver {
  Timer? _poll;
  Timer? _alertDebounce;
  StreamSubscription<void>? _push;
  bool _checking = false, _checkAgain = false;
  bool get alertView =>
      const ['notices', 'alerts', 'logs', 'alert'].contains(route.page);

  void scheduleAlerts([dynamic _]) {
    if (!mounted || _poll == null) return;
    _alertDebounce ??= Timer(const Duration(milliseconds: 500), () {
      _alertDebounce = null;
      checkAlerts();
    });
  }

  Future<void> checkAlerts() async {
    if (!mounted || widget.session.user == null || _poll == null) return;
    if (_checking) {
      _checkAgain = true;
      return;
    }
    _checking = true;
    try {
      final session = widget.session;
      if (!alertView && route.page != 'home') {
        await OutletNotifications.check(session);
        return;
      }
      final previous = data;
      final started = DateTime.now();
      final snapshot = await session.readView('alerts');
      if (snapshot.savedAt != null || session.user == null) return;
      final fresh = snapshot.data as List;
      try {
        await OutletNotifications.check(
          session,
          fresh: fresh,
          requestedAt: started,
        );
      } finally {
        // The on-screen list is independent of Android notification permission.
        final current = await previous;
        if (mounted && identical(data, previous) && _poll != null) {
          setState(() {
            data = current['_savedAt'] != null
                ? fetch(route)
                : Future.value({...current, 'alerts': fresh});
          });
        }
      }
    } on FlutterError {
      rethrow;
    } catch (e) {
      debugPrint('Alert check deferred: ${e.runtimeType}');
    } finally {
      _checking = false;
      if (_checkAgain) {
        _checkAgain = false;
        scheduleAlerts();
      }
    }
  }

  void openedNotification() {
    final owner = OutletNotifications.opened.value;
    if (owner == null || !mounted) return;
    OutletNotifications.opened.value = null;
    final history = owner.startsWith(OutletNotifications.historyPrefix);
    if ((history
            ? owner.substring(OutletNotifications.historyPrefix.length)
            : owner) !=
        widget.session.scope) {
      return;
    }
    final destination = history ? 'logs' : 'notices';
    if (route.page == destination) {
      refresh();
    } else {
      go(destination);
    }
  }

  io.Socket? liveSocket;
  Timer? liveTimer;
  bool fetchingLive = false, liveDirty = false;
  bool get liveView =>
      ['machine', 'readings'].contains(route.page) &&
      route.item['beforeId'] == null;
  void scheduleLive(dynamic _) {
    if (!mounted || !liveView) return;
    liveDirty = true;
    // A burst of sensor messages needs just one fresh snapshot for this screen.
    liveTimer ??= Timer(const Duration(seconds: 3), () async {
      liveTimer = null;
      if (fetchingLive || !mounted || !liveView) return;
      liveDirty = false;
      fetchingLive = true;
      final previous = data;
      try {
        final latest = await fetch(route);
        if (mounted && identical(previous, data) && liveSocket != null) {
          setState(() {
            data = Future.value(latest);
          });
        }
      } catch (_) {
        /* Keep visible readings until a new update or manual refresh. */
      } finally {
        fetchingLive = false;
        if (liveDirty && liveSocket != null) scheduleLive(null);
      }
    });
  }

  void stopLive() {
    liveTimer?.cancel();
    liveTimer = null;
    liveDirty = false;
    liveSocket?.dispose();
    liveSocket = null;
  }

  void updateLive() {
    if (!liveView && !alertView && route.page != 'home') {
      stopLive();
      return;
    }
    final session = widget.session;
    if (liveSocket != null ||
        session.accessToken == null ||
        !session.base.hasAuthority) {
      return;
    }
    final base = session.base;
    final path = base.path.replaceFirst(RegExp(r'/api/v1/?$'), '');
    final socket = io.io(
      base.origin,
      io.OptionBuilder()
          .setPath('$path/socket.io')
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableForceNew()
          .setAuthFn((cb) => cb({'token': session.accessToken}))
          .build(),
    );
    liveSocket = socket;
    socket.on('new_reading', scheduleLive);
    socket.on('live_data_update', scheduleLive);
    socket.on('new_alert', scheduleAlerts);
    socket.on('alert_resolved', scheduleAlerts);
    socket.on('alerts_changed', scheduleAlerts);
    socket.onReconnect(scheduleAlerts);
    socket.onConnect(scheduleLive);
    bool renewing = false;
    Future<void> renew(dynamic _) async {
      if (renewing || !identical(socket, liveSocket)) return;
      renewing = true;
      try {
        await session.reconnectLiveSession();
        if (identical(socket, liveSocket)) socket.connect();
      } catch (_) {
        /* The next foreground refresh retries the session. */
      } finally {
        renewing = false;
      }
    }

    socket.on('token_expired', renew);
    socket.onConnectError((err) {
      if (err.toString().toLowerCase().contains('session expired')) renew(err);
    });
    socket.connect();
  }

  void startPolling() {
    updateLive();
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(minutes: 1), (_) => checkAlerts());
    unawaited(OutletPush.sync(widget.session));
    checkAlerts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      startPolling();
      refreshSavedViewOnResume();
    } else {
      stopLive();
      _poll?.cancel();
      _poll = null;
      _alertDebounce?.cancel();
      _alertDebounce = null;
    }
  }

  Future<void> refreshSavedViewOnResume() async {
    final previous = data;
    try {
      final result = await previous;
      if (result['_savedAt'] == null) return;
    } catch (error) {
      if (!canRetryOutletRead(error)) return;
    }
    if (mounted &&
        identical(data, previous) &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      await refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    OutletNotifications.opened.removeListener(openedNotification);
    stopLive();
    _poll?.cancel();
    _alertDebounce?.cancel();
    unawaited(_push?.cancel());
    super.dispose();
  }

  final history = <Destination>[];
  int tab = 0;
  String site = 'My outlet';
  Map outlet = {};
  late Future<Map<String, dynamic>> data;
  Destination get route => history.last;
  @override
  void initState() {
    super.initState();
    history.add((page: 'home', item: {}));
    data = fetch(route);
    _push = OutletPush.messages.listen((_) => scheduleAlerts());
    WidgetsBinding.instance.addObserver(this);
    OutletNotifications.opened.addListener(openedNotification);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        openedNotification();
        startPolling();
      }
    });
  }

  Future<Map<String, dynamic>> fetch(Destination route) async {
    final keys = resources[route.page] ?? [];
    final health = ['home', 'machine', 'readings'].contains(route.page)
        ? widget.session.mqttConnected()
        : null;
    final values = await Future.wait(
      keys.map((key) {
        var path = key;
        if (route.page == 'feedback' &&
            (route.item.containsKey('search') ||
                route.item.containsKey('rating'))) {
          path = feedbackPath(route.item);
        } else if (route.page == 'comment' &&
            route.item['_older'] == true &&
            route.item['id'] is int) {
          path = 'feedback?beforeId=${route.item['id'] + 1}&limit=1';
        } else if (route.page == 'visitors') {
          path = Uri(
            path: key,
            queryParameters: {
              'limit': '$readingLimit',
              if (route.item['beforeId'] != null)
                'beforeId': '${route.item['beforeId']}',
              if ((route.item['filterMachine'] ?? '').toString().isNotEmpty)
                'machineId': route.item['filterMachine'],
            },
          ).toString();
        } else if (key == 'analytics/readings' &&
            (route.page == 'readings' || route.item.isNotEmpty)) {
          path = Uri(
            path: key,
            queryParameters: {
              if (recordMachine(route.item).isNotEmpty)
                'machineId': machineName(route.item),
              if (route.item['beforeId'] != null)
                'beforeId': '${route.item['beforeId']}',
              if (route.page == 'readings')
                'limit': '$readingLimit'
              else
                'days': '1',
            },
          ).toString();
        }
        return widget.session.readView(path);
      }),
    );
    final result = Map<String, dynamic>.fromIterables(
      keys,
      values.map((r) => r.data),
    );
    final times = values.map((r) => r.savedAt).whereType<DateTime>().toList()
      ..sort();
    result['_savedAt'] = times.firstOrNull;
    result['_savedByResource'] = Map.fromIterables(
      keys,
      values.map((r) => r.savedAt),
    );
    result['_mqttConnected'] = await health;
    if (result.containsKey('ro')) {
      outlet =
          rows(result['ro'])
              .where(
                (r) =>
                    r['id'].toString() ==
                    widget.session.user?['roId'].toString(),
              )
              .firstOrNull ??
          {};
      site = outlet['name']?.toString() ?? 'My outlet';
    }
    return result;
  }

  void go(String page, [Map? item]) => setState(() {
    history.add((page: page, item: item ?? {}));
    data = fetch(route);
    updateLive();
  });
  void select(int i) => setState(() {
    tab = i;
    history
      ..clear()
      ..add((page: tabIds[i], item: {}));
    data = fetch(route);
    updateLive();
  });
  void back() {
    if (history.length > 1) {
      setState(() {
        history.removeLast();
        data = fetch(route);
        updateLive();
      });
    } else if (tab != 0) {
      select(0);
    }
  }

  Future<void> refresh() async {
    widget.session.retryConnection();
    setState(() {
      data = fetch(route);
    });
    try {
      await data;
    } catch (_) {
      /* The view provides retry. */
    }
  }

  @override
  Widget build(BuildContext c) {
    final page = route.page, canBack = history.length > 1;
    final selectedTab = history.any((entry) => entry.page == 'profile')
        ? tabIds.indexOf('more')
        : tab;
    final palette = Theme.of(c).colorScheme;
    return PopScope(
      canPop: !canBack && tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) back();
      },
      child: Scaffold(
        backgroundColor: page == "scan" ? const Color(0xff071b24) : null,
        appBar: AppBar(
          toolbarHeight: 56,
          centerTitle: canBack,
          foregroundColor: page == "scan" ? Colors.white : null,
          systemOverlayStyle: page == 'scan'
              ? SystemUiOverlayStyle.light
              : null,
          automaticallyImplyLeading: false,
          leading: canBack ? BackButton(onPressed: back) : null,
          title: canBack
              ? Text(titles[page] ?? 'Outlet', style: display(20))
              : const Brand(),
          actions: [
            if (page != 'profile')
              IconButton(
                tooltip: 'Manager profile',
                onPressed: () => go('profile'),
                icon: CircleAvatar(
                  radius: 18,
                  backgroundColor: palette.primaryContainer,
                  child: Text(
                    'RM',
                    style: TextStyle(
                      color: palette.onPrimaryContainer,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 3, 12, 6),
            child: Material(
              color: const Color(0xff0c2832),
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: Semantics(
                        selected: selectedTab == i,
                        button: true,
                        child: InkWell(
                          onTap: () => select(i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: 30,
                                  width: i == 2 ? 34 : 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    color: i == 2
                                        ? aqua
                                        : selectedTab == i
                                        ? const Color(0xff274c60)
                                        : Colors.transparent,
                                  ),
                                  child: Icon(
                                    tabIcons[i],
                                    size: 21,
                                    color: i == 2
                                        ? ink
                                        : selectedTab == i
                                        ? aqua
                                        : const Color(0xffc3d8e0),
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    tabLabels[i],
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: selectedTab == i
                                          ? aqua
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    ['studio', 'analysis', 'usage', 'report'].contains(page)
                    ? 1100
                    : 720,
              ),
              child: FutureBuilder(
                key: ObjectKey(page == 'notices' ? route.item : data),
                future: data,
                builder: (c, s) {
                  if (s.hasError) {
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.info_outline, size: 32),
                            const SizedBox(height: 12),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                readableError(s.error!),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            TextButton(
                              onPressed: refresh,
                              child: const Text('Retry'),
                            ),
                            if (page != 'more')
                              TextButton(
                                onPressed: () => go('profile'),
                                child: const Text('Account options'),
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (!s.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final d = s.data!;
                  Widget saved(Widget child) => d['_savedAt'] == null
                      ? child
                      : Column(
                          children: [
                            SavedBanner(d['_savedAt'], refresh),
                            Expanded(child: child),
                          ],
                        );
                  if (page == 'notices') {
                    return saved(
                      RefreshIndicator(
                        onRefresh: refresh,
                        child: NotificationCentre(
                          session: widget.session,
                          alerts: rows(d['alerts']),
                          openAlert: (r) => go('alert', r),
                        ),
                      ),
                    );
                  }
                  if ([
                    'studio',
                    'analysis',
                    'usage',
                    'report',
                  ].contains(page)) {
                    return saved(
                      AnalyticsDashboard(
                        omc: outlet['omc_name']?.toString() ?? '',
                        startOverview: page == 'studio',
                        sensorTrends: page == 'analysis',
                        session: widget.session,
                        site: site,
                        machines: rows(d['machines']).map(machineName).toList(),
                        initial: page == 'analysis' || page == 'report'
                            ? Measure.water
                            : Measure.visits,
                        initialMachine: route.item['filterMachine'] ?? '',
                        initialDate: route.item['filterDate'] ?? '',
                      ),
                    );
                  }
                  if (page == 'scan') {
                    return saved(
                      Theme(
                        data: outletTheme(Brightness.dark, Appearance.midnight),
                        child: DefaultTextStyle.merge(
                          style: const TextStyle(color: Colors.white),
                          child: ScanScreen(
                            session: widget.session,
                            site: site,
                          ),
                        ),
                      ),
                    );
                  }
                  Map? current = route.item;
                  if (const ['machine', 'threshold'].contains(page)) {
                    current = rows(d['machines'])
                        .where(
                          (r) => sameMachine(
                            machineName(r),
                            machineName(route.item),
                          ),
                        )
                        .firstOrNull;
                  } else if ((page == 'comment' || page == 'alert') &&
                      route.item['id'] != null) {
                    current = rows(d[page == 'comment' ? 'feedback' : 'alerts'])
                        .where(
                          (r) =>
                              r['id'].toString() == route.item['id'].toString(),
                        )
                        .firstOrNull;
                  }
                  if (current == null) {
                    return saved(
                      RefreshIndicator(
                        onRefresh: refresh,
                        child: feed([
                          const Text(
                            'This record is no longer available for this outlet.',
                          ),
                        ]),
                      ),
                    );
                  }
                  final view = page == 'home'
                      ? homeView(c, d, site, go)
                      : page == 'machine'
                      ? machineView(c, d, current, site, go)
                      : ToolView(
                          page: page,
                          item: current,
                          data: d,
                          site: site,
                          outlet: outlet,
                          go: go,
                          session: widget.session,
                          logout: widget.onLogout,
                          toggleTheme: widget.toggleTheme,
                        );
                  final content = RefreshIndicator(
                    onRefresh: refresh,
                    child: view,
                  );
                  return saved(
                    d['_mqttConnected'] == false
                        ? Column(
                            children: [
                              const ListTile(
                                leading: Icon(Icons.sensors_off),
                                title: Text('Live sensor updates paused'),
                                subtitle: Text(
                                  'Showing the last readings received from your machines.',
                                ),
                              ),
                              Expanded(child: content),
                            ],
                          )
                        : content,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget feed(List<Widget> children) => ListView.separated(
  physics: const AlwaysScrollableScrollPhysics(),
  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
  itemBuilder: (c, i) => children[i],
  separatorBuilder: (c, i) => const SizedBox(height: 10),
  itemCount: children.length,
);
