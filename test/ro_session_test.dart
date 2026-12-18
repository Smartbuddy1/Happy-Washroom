import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartbuddy_ro/ro_session.dart';
import 'package:smartbuddy_ro/offline_views.dart';
import 'package:smartbuddy_ro/outlet_notifications.dart';

void main() {
  late HttpServer server;
  late RoSession session;
  var refreshes = 0, expirations = 0;
  var refreshStatus = 200;
  String? loginRetryHeader;
  var outletStatus = 200;
  var refreshedOutlet = 12;
  Completer<void>? oldRequestStarted, releaseOldRequest;
  final encoded = base64Url.encode(
    utf8.encode(jsonEncode({'role': 'RO Manager', 'id': 5})),
  );
  final fresh = 'stub.$encoded.stub';
  RoSession newClient() => RoSession(
    base: Uri.parse('http://127.0.0.1:${server.port}/'),
    onExpired: () async {
      expirations++;
    },
  );
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    refreshes = 0;
    expirations = 0;
    refreshStatus = 200;
    loginRetryHeader = null;
    outletStatus = 200;
    refreshedOutlet = 12;
    oldRequestStarted = releaseOldRequest = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      await req.drain<void>();
      dynamic data;
      switch (req.uri.path) {
        case '/health':
          req.response.statusCode = 503;
          req.response.write(
            jsonEncode({'database': 'ready', 'mqtt': 'disconnected'}),
          );
          await req.response.close();
          return;
        case '/auth/login':
          if (loginRetryHeader != null) {
            req.response.statusCode = 429;
            req.response.headers.set('Retry-After', loginRetryHeader!);
            await req.response.close();
            return;
          }
          req.response.cookies.add(
            Cookie('jwt', 'refresh-test')..httpOnly = true,
          );
          data = {
            'token': 'old',
            'user': {'id': 5, 'roId': 12, 'role': 'RO Manager'},
          };
          break;
        case '/auth/refresh':
          refreshes++;
          req.response.statusCode =
              req.cookies.any(
                (c) =>
                    c.name == 'jwt' &&
                    c.value == 'refresh-test' &&
                    req.uri.queryParameters['expectedUserId'] == '5',
              )
              ? refreshStatus
              : 403;
          data = {
            'token': fresh,
            'user': {'role': 'RO Manager', 'id': 5, 'roId': refreshedOutlet},
          };
          break;
        case '/auth/logout':
          req.response.statusCode = 204;
          await req.response.close();
          return;
        default:
          if (req.headers.value('Authorization') != 'Bearer $fresh') {
            req.response.statusCode = 401;
          } else {
            req.response.statusCode = outletStatus;
            data = ['machine'];
            if (req.uri.path == '/alerts' && releaseOldRequest != null) {
              oldRequestStarted!.complete();
              await releaseOldRequest!.future;
            }
          }
      }
      req.response.write(jsonEncode({'data': data}));
      await req.response.close();
    });
    session = newClient();
  });
  tearDown(() async {
    session.close();
    await server.close(force: true);
  });
  Future<void> restart() async {
    session.close();
    session = newClient();
    await session.restore();
  }

  test(
    'reopen, renew concurrent requests once, and forget on logout',
    () async {
      expect(await session.restore(), isNull);
      await session.login('sample', 'test-only');
      await restart();
      expect(session.user?['roId'], 12);
      final results = await Future.wait([
        session.request('machines'),
        session.request('alerts'),
      ]);
      expect(results, [
        ['machine'],
        ['machine'],
      ]);
      expect(refreshes, 1);
      await restart();
      await session.request('machines');
      expect(refreshes, 1);
      await session.logout();
      await restart();
      expect(session.user, isNull);
    },
  );
  test('temporary failure keeps session; rejected refresh clears it', () async {
    await session.login('sample', 'test-only');
    await restart();
    refreshStatus = 503;
    await expectLater(session.request('machines'), throwsA(isA<ApiFailure>()));
    await restart();
    expect(session.user, isNotNull);
    refreshStatus = 403;
    await expectLater(session.request('machines'), throwsA(isA<ApiFailure>()));
    expect(expirations, 1);
    await restart();
    expect(session.user, isNull);
  });
  test('login preserves Retry-After and tolerates an invalid header', () async {
    for (final header in ['17', 'invalid']) {
      loginRetryHeader = header;
      await expectLater(
        session.login('manager', 'test'),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.retryAfter,
            'retry delay',
            header == '17' ? const Duration(seconds: 17) : null,
          ),
        ),
      );
    }
  });

  test('outlet reassignment requires a fresh login', () async {
    await session.login('sample', 'test-only');
    refreshedOutlet = 21;
    await expectLater(session.request('machines'), throwsA(isA<ApiFailure>()));
    expect(session.user, isNull);
    await restart();
    expect(session.user, isNull);
  });
  test('API can report a disconnected broker with HTTP 503', () async {
    expect(await session.mqttConnected(), false);
  });
  test('upgrade discards saved preview session', () async {
    FlutterSecureStorage.setMockInitialValues({
      'ro_session_v1': jsonEncode({
        'demo': true,
        'assigned': [],
        'user': {'role': 'RO Manager', 'roId': 12},
        'token': 'old',
        'refresh': 'old',
      }),
    });
    expect(await session.restore(), isNull);
    expect(
      await const FlutterSecureStorage().read(key: 'ro_session_v1'),
      isNull,
    );
  });
  test('saved account opens offline, reads only synced views, and forgets them on sign out', () async {
    await session.login('sample', 'test-only');
    expect((await session.readView('machines')).savedAt, isNull);
    await restart();
    outletStatus = 503;
    final read = await session.readView('machines');
    expect(read.data, ['machine']);
    expect(read.savedAt, isNotNull);
    await expectLater(
      session.readView('feedback'),
      throwsA(isA<OfflineUnavailable>()),
    );
    await session.logout();
    await restart();
    expect(session.user, isNull);
    await session.login('other', 'test-only');
    await expectLater(session.readView('machines'), throwsA(isA<ApiFailure>()));
  });
  test(
    'a late failed read cannot put a recovered connection back offline',
    () async {
      await session.login('sample', 'test-only');
      await session.readView('alerts');
      oldRequestStarted = Completer<void>();
      releaseOldRequest = Completer<void>();
      outletStatus = 503;
      final pending = session.readView('alerts');
      await oldRequestStarted!.future;
      outletStatus = 200;
      session.retryConnection();
      try {
        expect((await session.readView('machines')).savedAt, isNull);
      } finally {
        releaseOldRequest!.complete();
      }
      expect((await pending).savedAt, isNotNull);
      expect((await session.readView('machines')).savedAt, isNull);
    },
  );
  test('permission rejection is never served from offline storage', () async {
    await session.login('sample', 'test-only');
    await session.readView('machines');
    outletStatus = 403;
    await expectLater(session.readView('machines'), throwsA(isA<ApiFailure>()));
  });
  test(
    'cold start uses encrypted snapshot when API socket is disconnected',
    () async {
      await session.login('sample', 'test-only');
      await session.readView('machines');
      final endpoint = session.base;
      session.close();
      await server.close(force: true);
      session = RoSession(base: endpoint, onExpired: () async {});
      expect((await session.restore())?['id'], 5);
      expect((await session.readView('machines')).data, ['machine']);
      await expectLater(
        session.request('machines', payload: {'name': 'example'}),
        throwsA(isA<SocketException>()),
      );
      await session.logout();
      expect(await session.restore(), isNull);
    },
  );
  test('saved views exclude credentials and use the last complete reporting window', () async {
    final snapshots = OfflineViews();
    await snapshots.open('test-outlet');
    await snapshots.remember('machines', [
      {'name': 'Tank 1', 'wifiPassword': 'private', 'qrToken': 'private'},
    ]);
    final stored = snapshots.cached('machines').data as List;
    expect(stored.single, {'name': 'Tank 1'});
    const metrics = ['analytics/sensor-reports', 'analytics/usage-reports'];
    await snapshots.remember(
      '${metrics.first}?startDate=2026-11-23&endDate=2026-11-29',
      [],
    );
    expect(snapshots.lastWindow(metrics, '', 7), isNull);
    await snapshots.remember(
      '${metrics.last}?startDate=2026-11-23&endDate=2026-11-29',
      [],
    );
    expect(snapshots.lastWindow(metrics, '', 7)?.end, '2026-11-29');
    expect(snapshots.lastWindow(metrics, 'other', 7), isNull);
    await snapshots.clear();
  });
  test('outlet notification rules handle repeat, escalation, resolution and severity filter', () {
    final low = {'id': 1, 'severity': 'Low', 'status': 'Open'},
        danger = {
          ...{'id': 1, 'status': 'Open'},
          'severity': 'Danger',
        };
    final seen = {OutletNotifications.eventKey(low)};
    expect(OutletNotifications.shouldNotify(low, {}, urgentOnly: true), false);
    expect(
      OutletNotifications.shouldNotify(low, seen, urgentOnly: false),
      false,
    );
    expect(
      OutletNotifications.shouldNotify(danger, seen, urgentOnly: true),
      true,
    );
    expect(
      OutletNotifications.shouldNotify(low, {
        OutletNotifications.eventKey(danger),
      }, urgentOnly: false),
      false,
    );
    expect(
      OutletNotifications.shouldNotify(
        {...danger, 'status': 'Resolved'},
        seen,
        urgentOnly: false,
      ),
      false,
    );
  });
}
