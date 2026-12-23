part of 'outlet_notifications.dart';

@pragma('vm:entry-point')
Future<void> receiveOutletPush(RemoteMessage message) async {
  if (message.data['kind'] != 'outlet-alert') return;
  WidgetsFlutterBinding.ensureInitialized();
  final session = RoSession(worker: true, onExpired: () async {});
  try {
    await Firebase.initializeApp();
    if (await session.restore() == null) return;
    await OutletNotifications.initPlugin();
    await OutletNotifications.check(session);
  } catch (error) {
    // The next scheduled or foreground check uses the last committed cursor.
    debugPrint('Background alert check deferred: ${error.runtimeType}');
  } finally {
    session.close();
  }
}

class OutletPush {
  static bool _configured = false;
  static final _signals = StreamController<void>.broadcast();
  static Stream<void> get messages => _signals.stream;
  static StreamSubscription<String>? _refresh;
  static String? _owner;
  static String? _registeredFor;

  static Future<void> init() async {
    if (!Platform.isAndroid || _configured) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(receiveOutletPush);
      FirebaseMessaging.onMessage.listen((message) {
        if (message.data['kind'] == 'outlet-alert') _signals.add(null);
      });
      _configured = true;
    } catch (error) {
      debugPrint('Using scheduled alerts: ${error.runtimeType}');
    }
  }

  static Future<void> sync(RoSession session, {String? refreshedId}) async {
    if (!_configured || session.user == null) return;
    final owner = session.scope;
    try {
      final prefs = await OutletNotifications.settings(owner);
      if (prefs['enabled'] != 1 || !await OutletNotifications.permitted()) {
        return;
      }
      if (session.user == null || session.scope != owner) return;
      final urgent = prefs['urgent'] == 1;
      final key = '$owner:$urgent';
      if (refreshedId == null && _registeredFor?.startsWith('$key:') == true) {
        return;
      }
      if (_owner != owner) {
        await _refresh?.cancel();
        _owner = owner;
        _refresh = FirebaseMessaging.instance.onRegistered.listen(
          (fid) => unawaited(sync(session, refreshedId: fid)),
          onError: (Object _) => _registeredFor = null,
        );
      }
      if (refreshedId == null) await FirebaseMessaging.instance.register();
      final fid = refreshedId ?? await FirebaseInstallations.instance.getId();
      if (_owner != owner ||
          session.scope != owner ||
          _registeredFor == '$key:$fid') {
        return;
      }
      await session.request(
        'alerts/device',
        payload: {'fid': fid, 'urgentOnly': urgent},
      );
      if (_owner == owner) _registeredFor = '$key:$fid';
    } catch (error) {
      _registeredFor = null;
      debugPrint('Push registration deferred: ${error.runtimeType}');
    }
  }

  static void detach(String scope) {
    if (_owner != scope) return;
    _owner = _registeredFor = null;
    unawaited(_refresh?.cancel());
    _refresh = null;
  }

  static Future<void> unregister(RoSession session) async {
    if (!_configured || session.user == null) return;
    try {
      await Future.wait([
        session.request('alerts/device', payload: {'fid': null}),
        FirebaseMessaging.instance.unregister(),
      ]);
    } catch (_) {
      // Local opt-out is enforced even offline. Push contains no outlet data.
    }
  }
}
