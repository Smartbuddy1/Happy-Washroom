import 'user_message.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'offline_views.dart';

import 'package:flutter/foundation.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiFailure implements Exception {
  ApiFailure(this.status, this.message, {this.retryAfter});
  final int status;
  final String message;
  final Duration? retryAfter;
  @override
  String toString() => message;
}

class RoSession {
  RoSession({
    required this.onExpired,
    this.worker = false,
    this.onEnd,
    Uri? base,
  }) : base =
           base ??
           Uri.parse(
             const String.fromEnvironment(
               'RO_API_BASE',
               defaultValue: 'https://aaryainnovtech.com/p2t-backend/api/v1/',
             ),
           );
  final Uri base;
  String? get accessToken => _saved?['token'] as String?;
  Future<void> reconnectLiveSession() async {
    final session = _saved;
    if (session == null) return;
    final renewal = _refreshing ??= _renew(_generation, session);
    try {
      await renewal;
    } finally {
      if (identical(_refreshing, renewal)) _refreshing = null;
    }
  }

  final bool worker;
  final Future<void> Function(String scope)? onEnd;
  final _views = OfflineViews();
  DateTime? _retryAfter;
  int _connectionAttempt = 0;
  ({String start, String end})? lastWindow(
    Iterable<String> resources,
    String machine,
    int days,
  ) => _views.lastWindow(resources, machine, days);
  void retryConnection() {
    _connectionAttempt++;
    _retryAfter = null;
    _client.close();
    _client = _newClient();
  }

  Future<bool?> mqttConnected() async {
    if (!base.hasAuthority || (kReleaseMode && base.scheme != 'https')) {
      return null;
    }
    try {
      final root = Uri.parse(
        '${base.toString().replaceFirst(RegExp(r'/+$'), '')}/',
      );
      final req = await _client
          .getUrl(root.resolve('../health'))
          .timeout(const Duration(seconds: 3));
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 3));
      final raw = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 3));
      if (res.statusCode != 200 && res.statusCode != 503) return null;
      return switch (jsonDecode(raw)['mqtt']) {
        'connected' => true,
        'disconnected' => false,
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }

  String get scope =>
      _saved?['lease'] ??
      base64Url.encode(
        utf8.encode(jsonEncode([base.toString(), user?['id'], user?['roId']])),
      );
  static String _newLease() =>
      base64Url.encode(List.generate(20, (_) => Random.secure().nextInt(256)));
  Future<void> _openViews() async {
    if (!worker) await _views.open(scope);
  }

  Future<void> _end() async {
    final owner = scope;
    _generation++;
    _retryAfter = null;
    await _save(null);
    if (!worker) {
      try {
        await _views.clear();
      } finally {
        await onEnd?.call(owner);
      }
    }
  }

  final Future<void> Function() onExpired;
  static HttpClient _newClient() =>
      HttpClient()..connectionTimeout = const Duration(seconds: 8);
  HttpClient _client = _newClient();
  static const _store = FlutterSecureStorage(), _key = 'ro_session_v1';
  Map<String, dynamic>? _saved;
  Map? get user => _saved?['user'] as Map?;
  Future<void>? _refreshing;
  Future<void> _writes = Future.value();
  int _generation = 0;

  Future<void> _save(Map<String, dynamic>? value) {
    _saved = value;
    if (worker) return Future.value();
    final write = _writes.then(
      (_) => value == null
          ? _store.delete(key: _key)
          : _store.write(key: _key, value: jsonEncode(value)),
    );
    _writes = write.catchError((Object _) {});
    return write;
  }

  Future<Map?> restore() async {
    final raw = await _store.read(key: _key);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic> ||
          data['demo'] == true ||
          data['user'] is! Map ||
          data['user']['role'] != 'RO Manager' ||
          data['user']['roId'] == null ||
          data['token'] is! String ||
          data['refresh'] is! String) {
        throw const FormatException();
      }
      final savedBase = data['apiBase'];
      if (savedBase != null
          ? savedBase != base.toString()
          : base.host != '127.0.0.1') {
        await _save(null);
        return null;
      }
      _saved = data;
      await _openViews();
      return user;
    } on FormatException {
      await _save(null);
      return null;
    }
  }

  Future<({dynamic data, String cookie})> _send(
    String path, {
    Map? payload,
    String? access,
    String? refresh,
  }) async {
    if (!base.hasAuthority || (kReleaseMode && base.scheme != 'https')) {
      throw Exception(
        'An HTTPS outlet API must be configured for live sign-in.',
      );
    }
    final req = await _client.openUrl(
      payload == null ? 'GET' : 'POST',
      Uri.parse('${base.toString().replaceFirst(RegExp(r'/+$'), '')}/')
          .resolve(path),
    );
    req.followRedirects = false;
    if (access != null) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $access');
    }
    if (refresh != null && refresh.isNotEmpty) {
      req.cookies.add(Cookie('jwt', refresh));
    }
    if (payload != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(payload));
    }
    final response = await req.close().timeout(const Duration(seconds: 20));
    final raw = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiFailure(
        response.statusCode,
        _errorMessage(raw, response.statusCode),
        retryAfter: response.statusCode == 429
            ? _retryDelay(response.headers.value(HttpHeaders.retryAfterHeader))
            : null,
      );
    }
    final body = raw.isEmpty ? {} : jsonDecode(raw);
    final cookie = response.cookies.where((c) => c.name == 'jwt').firstOrNull;
    return (data: body['data'], cookie: cookie?.value ?? '');
  }

  Duration? _retryDelay(String? header) {
    if (header == null) return null;
    final seconds = int.tryParse(header.trim());
    if (seconds != null) {
      return seconds < 0 ? null : Duration(seconds: seconds);
    }
    try {
      final delay = HttpDate.parse(header).difference(DateTime.now().toUtc());
      return delay.isNegative ? Duration.zero : delay;
    } on FormatException {
      return null;
    } on HttpException {
      return null;
    }
  }

  String _errorMessage(String raw, int status) {
    try {
      final body = jsonDecode(raw);
      if (status == 422 && body['data'] is List) {
        final messages = (body['data'] as List)
            .whereType<Map>()
            .expand((e) => e.values)
            .whereType<String>()
            .toSet();
        if (messages.isNotEmpty) return messages.join('\n');
      }
      return body['message']?.toString() ?? 'Request failed';
    } catch (_) {
      return 'Request failed';
    }
  }

  Future<Map> login(String mobile, String password) async {
    final response = await _send(
      'auth/login',
      payload: {'username': mobile, 'mobile': mobile, 'password': password},
    );
    final data = response.data, profile = data['user'];
    if (profile['role'] != 'RO Manager' || profile['roId'] == null) {
      throw const UserMessage('Use an assigned RO Manager account.');
    }
    _generation++;
    await _save({
      'user': profile,
      'apiBase': base.toString(),
      'lease': _newLease(),
      'token': data['token'] as String,
      'refresh': response.cookie,
    });
    await _openViews();
    return profile;
  }

  Future<void> _expire(int generation) async {
    if (generation != _generation) return;
    await _end();
    await onExpired();
  }

  Future<void> _renew(int generation, Map session) async {
    try {
      final account = session['user'] as Map;
      final path = Uri(
        path: 'auth/refresh',
        queryParameters: {'expectedUserId': account['id'].toString()},
      );
      final response = await _send(
        path.toString(),
        refresh: session['refresh'],
      );
      if (generation != _generation) throw Exception('Session changed');
      final access = response.data['token'] as String;
      final claims = jsonDecode(
        utf8.decode(
          base64Url.decode(base64Url.normalize(access.split('.')[1])),
        ),
      );
      if (claims['role'] != 'RO Manager' ||
          claims['id'] != session['user']['id']) {
        throw ApiFailure(403, 'Sign in with an assigned RO Manager account.');
      }
      final profile = response.data['user'];
      if (profile != null &&
          (profile is! Map ||
              profile['id'] != account['id'] ||
              profile['role'] != account['role'] ||
              profile['roId'] != account['roId'] ||
              profile['omcId'] != account['omcId'])) {
        throw ApiFailure(403, 'Your outlet assignment changed. Sign in again.');
      }
      await _save({
        ...session.cast<String, dynamic>(),
        'token': access,
        'user': ?profile,
      });
    } on ApiFailure catch (e) {
      if (e.status == 401 || e.status == 403) await _expire(generation);
      rethrow;
    }
  }

  Future<dynamic> request(String path, {Map? payload}) async {
    if (payload == null && OfflineViews.supports(path) && !worker) {
      return (await readView(path)).data;
    }
    return _request(path, payload: payload);
  }

  Future<OutletRead> readView(String path) async {
    if (user == null) throw Exception('Sign in to continue.');
    if (worker || !OfflineViews.supports(path)) {
      return (data: await _request(path), savedAt: null);
    }
    final generation = _generation;
    if (_retryAfter?.isAfter(DateTime.now()) == true) {
      return _views.cached(path);
    }
    final attempt = _connectionAttempt;
    try {
      final data = await _request(path);
      if (generation != _generation) throw Exception('Session ended.');
      if (attempt == _connectionAttempt) _retryAfter = null;
      await _views.remember(path, data);
      if (generation != _generation) throw Exception('Session ended.');
      return (data: data, savedAt: null);
    } catch (e) {
      if (generation != _generation) rethrow;
      if (e is ApiFailure && (e.status == 403 || e.status == 404)) {
        await _views.forgetResource(path);
        rethrow;
      }
      if (e is! SocketException &&
          e is! TimeoutException &&
          e is! HttpException &&
          !(e is ApiFailure && [502, 503, 504].contains(e.status))) {
        rethrow;
      }
      if (attempt == _connectionAttempt) {
        _retryAfter = DateTime.now().add(const Duration(seconds: 15));
      }
      try {
        return _views.cached(path);
      } on OfflineUnavailable {
        if (e is ApiFailure) throw e;
        rethrow;
      }
    }
  }

  Future<dynamic> _request(String path, {Map? payload}) async {
    final session = _saved;
    if (session == null) throw Exception('Sign in to continue.');
    final generation = _generation;
    try {
      return (await _send(
        path,
        payload: payload,
        access: session['token'],
      )).data;
    } on ApiFailure catch (e) {
      if (e.status != 401 || generation != _generation) rethrow;
    }
    if (session['token'] == _saved?['token']) {
      final renewal = _refreshing ??= _renew(generation, session);
      try {
        await renewal;
      } finally {
        if (identical(_refreshing, renewal)) _refreshing = null;
      }
    }
    if (generation != _generation || _saved == null) {
      throw Exception('Session ended.');
    }
    try {
      return (await _send(
        path,
        payload: payload,
        access: _saved!['token'],
      )).data;
    } on ApiFailure catch (e) {
      if (e.status == 401) await _expire(generation);
      rethrow;
    }
  }

  Future<void> logout() async {
    final oldCookie = _saved?['refresh'];
    await _end();
    if (oldCookie is String && oldCookie.isNotEmpty) {
      try {
        await _send('auth/logout', payload: {}, refresh: oldCookie);
      } on Exception {
        /* The local session is already cleared, including offline. */
      }
    }
  }

  void close() => _client.close(force: true);
}
