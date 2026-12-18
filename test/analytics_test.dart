import 'fixture_session.dart';

import 'package:smartbuddy_ro/offline_views.dart';
import 'package:smartbuddy_ro/ro_session.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smartbuddy_ro/analytics_data.dart';
import 'package:smartbuddy_ro/dashboard.dart';
import 'package:smartbuddy_ro/outlet_style.dart';
import 'package:smartbuddy_ro/main.dart';

class RecoveringSession extends FixtureSession {
  bool retried = false;

  @override
  void retryConnection() => retried = true;

  @override
  Future<OutletRead> readView(String path) async {
    if (!retried) throw ApiFailure(503, 'private server details');
    return super.readView(path);
  }
}

void main() {
  testWidgets('Sensor trends retries a failed request and restores the chart', (
    t,
  ) async {
    final session = RecoveringSession();
    addTearDown(session.close);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalyticsDashboard(
            session: session,
            site: 'Outlet',
            machines: const ['SBE20099'],
            sensorTrends: true,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final action = find.textContaining('Tap to retry');
    expect(action, findsOneWidget);
    expect(find.textContaining('private server details'), findsNothing);
    await t.ensureVisible(action);
    await t.tap(action);
    await t.pumpAndSettle();
    expect(session.retried, isTrue);
    expect(action, findsNothing);
    expect(find.text('Average water level'), findsWidgets);
  });

  test(
    'Machine totals and rankings match backend case-insensitive machine IDs',
    () {
      final rows = [
        {'date': '2026-12-01', 'machineId': 'SB-1', 'visits': 2},
        {'date': '2026-12-01', 'machineId': 'sb-1', 'visits': 3},
        {'date': '2026-12-01', 'machineId': 'SB-2', 'visits': 7},
      ];
      final outlet = AnalyticsSlice(
        Measure.visits,
        rows,
        start: '2026-12-01',
        end: '2026-12-01',
      );
      final machine = AnalyticsSlice(
        Measure.visits,
        rows,
        start: outlet.start,
        end: outlet.end,
        machine: 'Sb-1',
      );
      expect(machine.value, 5);
      expect(machine.records, hasLength(2));
      expect(outlet.ranking, hasLength(2));
      expect(outlet.value, 12);
    },
  );
  testWidgets(
    'Sensor trends opens a weekly sensor chart without the outlet overview tabs',
    (t) async {
      final session = FixtureSession();
      addTearDown(session.close);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnalyticsDashboard(
              session: session,
              site: 'Outlet',
              machines: const ['SBE20099'],
              sensorTrends: true,
              initialMachine: 'SBE20099',
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Overview'), findsNothing);
      expect(find.text('Outlet analytics'), findsNothing);
      expect(
        t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '7D')).selected,
        isTrue,
      );
      await t.tap(find.byType(DropdownButtonFormField<Measure>));
      await t.pumpAndSettle();
      await t.tap(find.text('Humidity').last);
      await t.pumpAndSettle();
      expect(find.text('Average humidity'), findsWidgets);
      expect(find.text('SBE20099'), findsWidgets);
    },
  );
  test('Sensor summary weights machine averages by samples and handles missing readings', () {
    final s = AnalyticsSlice(
      Measure.water,
      [
        {
          'machineId': 'A',
          'date_ymd': '2026-11-29',
          'transactions': '1',
          'waterAvg': 10,
        },
        {
          'machineId': 'B',
          'date_ymd': '2026-11-29',
          'transactions': 3,
          'waterAvg': '90',
        },
        {
          'machineId': 'C',
          'date_ymd': '2026-11-29',
          'transactions': 5,
          'waterAvg': null,
        },
        {'machineId': 'A', 'date_ymd': '2026-10-01', 'waterAvg': 100},
      ],
      start: '2026-11-29',
      end: '2026-11-29',
    );
    expect(s.value, 70);
    expect(s.trend.single.value, 70);
    expect(s.ranking.first.label, 'B');
  });
  for (final size in [
    const Size(320, 568),
    const Size(640, 360),
    const Size(800, 1280),
    const Size(1280, 800),
  ]) {
    testWidgets('Analytics filters and layout at $size', (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      final session = FixtureSession();
      addTearDown(session.close);

      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!,
          ),
          theme: outletTheme(Brightness.light, Appearance.iris),
          home: Scaffold(
            body: AnalyticsDashboard(
              session: session,
              site: 'Sample',
              machines: const ['SBE20099', 'SBE20102', 'SBE20104'],
              startOverview: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> revealReport() => t.scrollUntilVisible(
        find.byTooltip('Export PDF'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await revealReport();
      expect(find.text('128 visits'), findsOneWidget);
      expect(find.byTooltip('Export PDF'), findsOneWidget);
      for (final entry in {'Yesterday': 136, '2D': 264, '7D': 759}.entries) {
        await t.ensureVisible(find.text(entry.key));
        await t.tap(find.text(entry.key));
        await t.pumpAndSettle();
        await revealReport();
        expect(find.text('${entry.value} visits'), findsOneWidget);
      }
      final chip = find.widgetWithText(ChoiceChip, 'Water level');
      await Scrollable.ensureVisible(t.element(chip), alignment: 0.5);
      await t.pumpAndSettle();
      await t.tap(chip.hitTestable());
      await t.pumpAndSettle();
      await revealReport();
      expect(t.widget<ChoiceChip>(chip).selected, isTrue);
      expect(find.text('Average water level'), findsWidgets);
      expect(find.byTooltip('Export PDF'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('Appearance selection persists across restarts', (t) async {
    FlutterSecureStorage.setMockInitialValues({});
    await t.pumpWidget(MyApp(session: FixtureSession()));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'manager');
    await t.enterText(find.byType(TextField).last, 'test-only');
    await t.ensureVisible(find.text('Sign in'));
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    await t.tap(find.text('More').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Appearance').hitTestable(),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.text('Appearance'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Iris'));
    await t.tap(find.text('Iris'));
    await t.pumpAndSettle();
    expect(
      await const FlutterSecureStorage().read(key: 'outlet_appearance'),
      'iris',
    );
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MyApp(session: FixtureSession()));
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.byType(Scaffold).first)).scaffoldBackgroundColor,
      Appearance.iris.canvas,
    );
  });
}
