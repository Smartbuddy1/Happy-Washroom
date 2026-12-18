import 'fixture_session.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smartbuddy_ro/main.dart';

import 'demo_outlet.dart';

import 'package:smartbuddy_ro/workspace.dart';
import 'package:smartbuddy_ro/ro_session.dart';
import 'package:smartbuddy_ro/offline_views.dart';

class _CachedHomeSession extends FixtureSession {
  bool offline = true;
  @override
  Future<OutletRead> readView(String path) async => (
    data: await request(path),
    savedAt: offline ? DateTime(2026, 12, 1) : null,
  );
}

class _LimitedSession extends FixtureSession {
  int attempts = 0;
  @override
  Future<Map> login(String mobile, String password) async {
    attempts++;
    throw ApiFailure(429, 'Limited', retryAfter: const Duration(seconds: 3));
  }
}

void main() {
  testWidgets('Sign in unlocks after the server cooldown', (t) async {
    final session = _LimitedSession();
    await t.pumpWidget(
      MaterialApp(
        home: Portal(session: session, toggleTheme: () {}),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'manager');
    await t.enterText(find.byType(TextField).last, 'test');
    await t.tap(find.text('Sign in'));
    await t.pump();
    expect(find.textContaining('0:03'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Sign in');
    expect(t.widget<FilledButton>(button).onPressed, isNull);
    t.widget<TextField>(find.byType(TextField).last).onSubmitted!('test');
    expect(session.attempts, 1);
    await t.pump(const Duration(seconds: 3));
    expect(t.widget<FilledButton>(button).onPressed, isNotNull);
    expect(find.textContaining('Try again in'), findsNothing);
  });
  testWidgets(
    'Returning to a cached Home refreshes the saved date and totals',
    (t) async {
      final session = _CachedHomeSession();
      addTearDown(session.close);
      await t.pumpWidget(
        MaterialApp(
          home: Workspace(
            session: session,
            onLogout: () async {},
            toggleTheme: () {},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byTooltip('Retry connection'), findsOneWidget);
      expect(find.text('Visits on saved date'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      session.offline = false;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.byTooltip('Retry connection'), findsNothing);
      expect(find.text('Visits today'), findsOneWidget);
      expect(find.text('Feedback today'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Home shortcuts work on a narrow phone with large text', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final outlet = DemoOutlet(DateTime.now());
    final data = {
      for (final key in [
        'machines',
        'alerts',
        'feedback',
        'analytics/dashboard-stats',
      ])
        key: outlet.read(key, []),
    };
    String opened = '';
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(1.8)),
              child: Builder(
                builder: (context) => homeView(
                  context,
                  data,
                  'Sanjivani Petroleum Service Station',
                  (page, [item]) => opened = page,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (final entry in {
      'Feedback today': 'feedback',
      'Outlet machines': 'machines',
    }.entries) {
      final label = find.text(entry.key);
      await t.scrollUntilVisible(label.hitTestable(), 100);
      await t.tap(label);
      expect(opened, entry.value);
    }
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'Manager profile shows the assigned outlet and opens settings with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = FixtureSession();
      addTearDown(session.close);
      String opened = '';
      await tester.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.8)),
            child: child!,
          ),
          home: Scaffold(
            body: ToolView(
              page: 'profile',
              item: const {},
              data: const {},
              outlet: const {'omc_name': 'Outlet organisation'},
              site: DemoOutlet.site,
              session: session,
              go: (page, [item]) => opened = page,
              logout: () async {},
              toggleTheme: () => opened = 'appearance',
            ),
          ),
        ),
      );
      expect(find.text('Riya Mehta'), findsOneWidget);
      expect(find.text(DemoOutlet.site), findsOneWidget);
      for (final entry in {
        'Notifications': 'notices',
        'Appearance': 'appearance',
      }.entries) {
        await tester.scrollUntilVisible(
          find.text(entry.key).hitTestable(),
          120,
        );
        await tester.tap(find.text(entry.key));
        expect(opened, entry.value);
      }
      await tester.scrollUntilVisible(find.text('Sign out').hitTestable(), 120);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Machine and alert history PDF actions fit beside their counts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = FixtureSession();
    addTearDown(session.close);
    for (final page in ['machines', 'logs']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ToolView(
              key: ValueKey(page),
              page: page,
              item: const {},
              site: 'Outlet',
              outlet: const {},
              data: const {
                'machines': [
                  {'name': 'Test machine'},
                ],
                'alerts': [
                  {'message': 'Low water', 'severity': 'warning'},
                ],
              },
              go: (_, [item]) {},
              session: session,
              logout: () async {},
              toggleTheme: () {},
            ),
          ),
        ),
      );
      final export = find.widgetWithIcon(
        IconButton,
        Icons.picture_as_pdf_outlined,
      );
      final count = find.text(
        page == 'machines' ? '1 outlet machine' : '1 event',
      );
      expect(tester.getSize(export), const Size(48, 48));
      expect(
        tester.getTopRight(count).dx,
        lessThanOrEqualTo(tester.getTopLeft(export).dx),
      );
      expect(tester.widget<IconButton>(export).onPressed, isNotNull);
      expect(find.byTooltip('Export PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
  for (final size in [
    const Size(320, 568),
    const Size(640, 360),
    const Size(412, 915),
    const Size(800, 1280),
  ]) {
    testWidgets('Report actions fit at $size with enlarged text', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = FixtureSession();
      addTearDown(session.close);
      for (final page in [
        'machines',
        'logs',
        'hygiene',
        'feedback',
        'visitors',
        'readings',
      ]) {
        final resource = resources[page]!.first;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.8)),
              child: child!,
            ),
            home: Scaffold(
              body: ToolView(
                key: ValueKey(page),
                page: page,
                item: const {},
                site: DemoOutlet.site,
                outlet: const {},
                data: {resource: DemoOutlet(DateTime.now()).read(resource, [])},
                go: (_, [item]) {},
                session: session,
                logout: () async {},
                toggleTheme: () {},
              ),
            ),
          ),
        );
        await tester.scrollUntilVisible(
          find.byTooltip('Export PDF'),
          100,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          tester.getSize(find.byTooltip('Export PDF')),
          const Size(48, 48),
        );
        expect(tester.takeException(), isNull);
      }
    });
  }
  testWidgets('Signed-out entry only offers assigned account access', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Explore demo'), findsNothing);
    expect(find.text('Preview machine detail'), findsNothing);
    expect(find.text('Policies & contact'), findsOneWidget);
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your mobile number or username'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'manager');
    await tester.pump();
    expect(find.text('Enter your mobile number or username'), findsNothing);
    expect(find.text('Enter your password'), findsOneWidget);
  });
  testWidgets('Visit timeline applies the selected machine and report date', (
    tester,
  ) async {
    final now = DateTime.now();
    final demo = DemoOutlet(now);
    final session = RoSession(onExpired: () async {});
    addTearDown(session.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolView(
            page: 'visitors',
            item: {
              'filterMachine': 'SBE20102',
              'filterDate': now.toIso8601String().substring(0, 10),
            },
            data: {
              'analytics/footfall-readings': demo.read(
                'analytics/footfall-readings',
                [],
              ),
            },
            site: DemoOutlet.site,
            outlet: const {},
            go: (_, [item]) {},
            session: session,
            logout: () async {},
            toggleTheme: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('42 visits in timeline'), findsOneWidget);
    expect(find.text('SBE20099'), findsNothing);
  });
  testWidgets(
    'Feedback detail shows the backend reason and canonical machine name',
    (tester) async {
      final session = RoSession(onExpired: () async {});
      addTearDown(session.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ToolView(
              page: 'comment',
              item: const {
                'reasons': 'Cleanliness',
                'machine_name': 'OLD',
                'display_machine_name': 'Tank 8',
              },
              data: const {},
              site: 'Sample',
              outlet: const {},
              go: (_, [item]) {},
              session: session,
              logout: () async {},
              toggleTheme: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tank 8'), findsOneWidget);
      expect(find.text('Cleanliness'), findsOneWidget);
    },
  );
  testWidgets('Small Android phone signs in and opens machine telemetry', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MyApp(session: FixtureSession()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'manager');
    await tester.enterText(find.byType(TextField).last, 'test-only');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('128'), findsOneWidget);
    expect(find.text('Demo'), findsNothing);
    await tester.tap(find.text('Machines').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('SBE20099'));
    await tester.pumpAndSettle();
    expect(find.text('18%'), findsOneWidget);

    expect(find.text('26 °C'), findsOneWidget);
    expect(find.text('54%'), findsOneWidget);
    expect(find.text('0 ppm'), findsOneWidget);
    expect(find.text('Hardware diagnosis'), findsNothing);
    await tester.ensureVisible(find.byTooltip('Reading history'));
    await tester.tap(find.byTooltip('Reading history'));
    await tester.pumpAndSettle();
    expect(find.text('Temperature'), findsOneWidget);
  });
  testWidgets('Manager can register a machine and filter its usage report', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(MyApp(session: FixtureSession()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'manager');
    await tester.enterText(find.byType(TextField).last, 'test-only');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), DemoOutlet.registrationCode);
    await tester.tap(find.text('Verify machine'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Confirm assignment'));
    await tester.tap(find.text('Confirm assignment'));
    await tester.pumpAndSettle();
    expect(find.text('Machine assigned'), findsOneWidget);
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All outlet machines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SBE20105').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usage analytics'));
    await tester.pumpAndSettle();
    expect(find.text('0 visits'), findsOneWidget);
    expect(find.text('No records for this selection.'), findsOneWidget);
  });
}
