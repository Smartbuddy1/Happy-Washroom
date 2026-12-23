import 'user_message.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sqflite/sqflite.dart';
import 'package:workmanager/workmanager.dart';

import 'ro_session.dart';

part 'outlet_push.dart';

@pragma('vm:entry-point')
void outletWorker() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    final session = RoSession(worker: true, onExpired: () async {});
    try {
      await session.restore();
      if (session.user == null || session.scope != input?['scope']) {
        return true;
      }
      await OutletNotifications.initPlugin();
      await OutletNotifications.check(session);
      return true;
    } on ApiFailure catch (e) {
      return e.status == 401 || e.status == 403;
    } catch (_) {
      return false;
    } finally {
      session.close();
    }
  });
}

class OutletNotifications {
  static final plugin = FlutterLocalNotificationsPlugin();
  static final opened = ValueNotifier<String?>(null);
  static const historyPrefix = 'history:';
  static const channel = 'outlet_events_v1';
  static Future<Database>? _database;
  static Future<Database> get db => _database ??= openDatabase(
    'outlet_alerts.db',
    version: 2,
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) {
        await db.execute('ALTER TABLE prefs ADD COLUMN last_alert_id INTEGER');
      }
    },
    onCreate: (db, _) async {
      await db.execute(
        'CREATE TABLE prefs (scope TEXT PRIMARY KEY, enabled INTEGER NOT NULL, urgent INTEGER NOT NULL DEFAULT 0, checked TEXT, last_alert_id INTEGER)',
      );
      await db.execute(
        'CREATE TABLE seen (scope TEXT NOT NULL, event TEXT NOT NULL, PRIMARY KEY(scope,event))',
      );
    },
  );
  static Future<void> initPlugin() async {
    await plugin.initialize(
      settings: const InitializationSettings(
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        android: AndroidInitializationSettings('ic_outlet_alert'),
      ),
      onDidReceiveNotificationResponse: (r) => opened.value = r.payload,
    );
  }

  static Future<void> init() async {
    await initPlugin();
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      opened.value = launch?.notificationResponse?.payload;
    }
    await Workmanager().initialize(outletWorker);
    await OutletPush.init();
  }

  static Future<Map<String, Object?>> settings(String scope) async =>
      (await (await db).query(
        'prefs',
        where: 'scope=?',
        whereArgs: [scope],
      )).firstOrNull ??
      {};
  static String _taskName(String owner) =>
      Platform.isIOS ? 'happywashroom.outlet.alerts' : 'outlet-$owner';
  static Future<bool> permitted() async => Platform.isIOS
      ? (await plugin
                    .resolvePlatformSpecificImplementation<
                      IOSFlutterLocalNotificationsPlugin
                    >()
                    ?.checkPermissions())
                ?.isEnabled ==
            true
      : (await plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.areNotificationsEnabled()) ==
            true;
  static Future<void> enable(RoSession session) async {
    final owner = session.scope;
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = Platform.isIOS
        ? await plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true)
        : await android?.requestNotificationsPermission();
    if (granted != true || !await permitted()) {
      throw const UserMessage(
        'Allow Happy Washroom notifications in system settings to enable alerts.',
      );
    }
    if (session.user == null || owner != session.scope) return;
    final database = await db;
    await database.insert('prefs', {
      'scope': owner,
      'enabled': 1,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    await database.update(
      'prefs',
      {'enabled': 1},
      where: 'scope=?',
      whereArgs: [owner],
    );
    try {
      await Workmanager().registerPeriodicTask(
        _taskName(owner),
        'checkOutletAlerts',
        inputData: {'scope': owner},
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (_) {
      await disable(owner);
      rethrow;
    }
  }

  static Future<void> disable(String scope) async {
    OutletPush.detach(scope);
    final database = await db;
    await database.transaction((tx) async {
      await tx.delete('prefs', where: 'scope=?', whereArgs: [scope]);
      await tx.delete('seen', where: 'scope=?', whereArgs: [scope]);
    });
    await Workmanager().cancelByUniqueName(_taskName(scope));
    await plugin.cancel(id: 1, tag: scope);
    await plugin.cancel(id: 2, tag: scope);
    await plugin.cancel(id: 3, tag: scope);
  }

  static Future<void> setUrgent(String scope, bool value) async {
    await (await db).update(
      'prefs',
      {'urgent': value ? 1 : 0},
      where: 'scope=?',
      whereArgs: [scope],
    );
  }

  static bool critical(Map r) => {
    'danger',
    'critical',
    'high',
    'severe',
  }.contains(r['severity']?.toString().toLowerCase().trim());
  static String eventKey(Map r, {bool? urgent}) => jsonEncode([
    r['id'] ??
        [r['machine_name'] ?? r['machineName'], r['timestamp'], r['message']],
    urgent ?? critical(r),
  ]);
  static bool shouldNotify(
    Map r,
    Set<Object?> seen, {
    required bool urgentOnly,
  }) {
    if (r['status']?.toString().toLowerCase() == 'resolved' ||
        seen.contains(eventKey(r))) {
      return false;
    }
    return critical(r) ||
        (!urgentOnly && !seen.contains(eventKey(r, urgent: true)));
  }

  static Future<void> _show(
    String scope,
    String title,
    String text, {
    bool test = false,
    bool history = false,
  }) async {
    await plugin.show(
      id: test ? 2 : (history ? 3 : 1),
      title: title,
      body: text,
      payload: history ? '$historyPrefix$scope' : scope,
      notificationDetails: NotificationDetails(
        iOS: const DarwinNotificationDetails(),
        android: AndroidNotificationDetails(
          channel,
          'Outlet alerts',
          channelDescription: 'New and escalated machine alerts',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
          tag: scope,
        ),
      ),
    );
  }

  static Future<void> preview(String scope) => _show(
    scope,
    'Happy Washroom · Test notification',
    'Tap to open your notification centre.',
    test: true,
  );
  // The API returns both open and closed events. Keep an outlet-specific
  // cursor so a short critical incident between checks is still reported.
  static ({int cursor, List<Map> missed}) catchUp(
    Iterable<Map> alerts, {
    required int? cursor,
    required DateTime? checked,
    required Set<Object?> seen,
  }) {
    var high = cursor ?? 0;
    final missed = <Map>[];
    for (final alert in alerts) {
      final id = int.tryParse('${alert['id']}');
      if (id == null) continue;
      if (id > high) high = id;
      if (checked == null ||
          alert['status']?.toString().toLowerCase() != 'resolved' ||
          !critical(alert) ||
          seen.contains(eventKey(alert))) {
        continue;
      }
      // On upgrade, use the previous successful check once to avoid
      // replaying the outlet's entire alert history.
      final newer = cursor != null
          ? id > cursor
          : DateTime.tryParse('${alert['timestamp']}')?.isAfter(checked) ==
                true;
      if (newer) missed.add(alert);
    }
    return (cursor: high, missed: missed);
  }

  static Future<void> check(
    RoSession session, {
    List<dynamic>? fresh,
    DateTime? requestedAt,
  }) async {
    if (session.user == null || session.accessToken == null) return;
    final owner = session.scope;
    if ((await settings(owner))['enabled'] != 1 || !await permitted()) return;
    final started = requestedAt ?? DateTime.now();
    final result = fresh == null
        ? await session.readView('alerts')
        : (data: fresh, savedAt: null);
    if (result.savedAt != null ||
        session.user == null ||
        session.scope != owner) {
      return;
    }
    final alerts = (result.data as List).whereType<Map>();
    final events = {
      for (final r in alerts)
        if (r['status']?.toString().toLowerCase() != 'resolved') eventKey(r): r,
    };
    await (await db).transaction((tx) async {
      final pref = (await tx.query(
        'prefs',
        where: 'scope=?',
        whereArgs: [owner],
      )).firstOrNull;
      if (pref?['enabled'] != 1 ||
          (DateTime.tryParse(pref?['checked']?.toString() ?? '')
                  ?.isAfter(started) ??
              false)) {
        return;
      }
      final seen = (await tx.query(
        'seen',
        columns: ['event'],
        where: 'scope=?',
        whereArgs: [owner],
      )).map((r) => r['event']).toSet();
      final added = events.entries.where((e) => !seen.contains(e.key)).toList();
      final history = catchUp(
        alerts,
        cursor: pref!['last_alert_id'] as int?,
        checked: DateTime.tryParse(pref['checked']?.toString() ?? ''),
        seen: seen,
      );
      if (history.missed.isNotEmpty) {
        final first = history.missed.first;
        await _show(
          owner,
          history.missed.length == 1
              ? 'Critical alert · already resolved'
              : '${history.missed.length} critical alerts · already resolved',
          '${first['machine_name'] ?? first['machineName'] ?? 'Outlet'} · ${first['message'] ?? 'View alert history'}',
          history: true,
        );
      }
      if (seen.isNotEmpty && events.isEmpty) {
        await plugin.cancel(id: 1, tag: owner);
      }
      final eligible = added
          .where(
            (e) => shouldNotify(e.value, seen, urgentOnly: pref['urgent'] == 1),
          )
          .toList();
      if (pref['checked'] != null && eligible.isNotEmpty) {
        final r = eligible.first.value;
        await _show(
          owner,
          eligible.length == 1
              ? 'New outlet alert'
              : '${eligible.length} new outlet alerts',
          r['message']?.toString() ??
              'Open the notification centre for details.',
        );
      }
      final batch = tx.batch();
      for (final key in seen.where((k) => !events.containsKey(k))) {
        batch.delete(
          'seen',
          where: 'scope=? AND event=?',
          whereArgs: [owner, key],
        );
      }
      for (final e in added) {
        batch.insert('seen', {'scope': owner, 'event': e.key});
      }
      batch.update(
        'prefs',
        {
          'checked': started.toUtc().toIso8601String(),
          'last_alert_id': history.cursor,
        },
        where: 'scope=?',
        whereArgs: [owner],
      );
      await batch.commit(noResult: true);
    });
  }
}
