import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef OutletRead = ({dynamic data, DateTime? savedAt});

class OfflineUnavailable implements Exception {
  const OfflineUnavailable();
  @override
  String toString() =>
      'Offline · This view has no saved data yet. Open it once while connected.';
}

class OfflineViews {
  static const _storage = FlutterSecureStorage();
  static const _prefix = 'outlet_views_v1_';
  static const paths = {
    'ro',
    'machines',
    'alerts',
    'feedback',
    'analytics/dashboard-stats',
    'analytics/readings',
    'analytics/footfall-readings',
    'analytics/history',
    'analytics/usage-reports',
    'analytics/sensor-reports',
  };
  static bool supports(String path) => paths.contains(Uri.parse(path).path);
  final _entries = <String, dynamic>{};
  Future<void> _writes = Future.value();
  String? _owner;
  int _revision = 0;
  Future<void> _enqueue(Future<void> Function() action) {
    final next = _writes.then((_) => action());
    _writes = next.catchError((Object e) {
      debugPrint('Offline storage unavailable: ${e.runtimeType}');
    });
    return next;
  }

  Future<void> open(String owner) async {
    _owner = owner;
    _entries.clear();
    try {
      await _writes;
      final raw = await _storage.read(key: '$_prefix$owner');
      if (raw == null || _owner != owner) return;
      _entries.addAll(
        jsonDecode(utf8.decode(gzip.decode(base64Decode(raw))))
            as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('Saved views unavailable: ${e.runtimeType}');
    }
  }

  // Strip credentials included in some API models before retaining a snapshot.
  static dynamic _publicFields(dynamic v) {
    if (v is List) return v.map(_publicFields).toList();
    if (v is Map) {
      return {
        for (final e in v.entries)
          if (!RegExp(
            r'pass(word)?|token|secret|cookie|wifi',
            caseSensitive: false,
          ).hasMatch(e.key.toString()))
            e.key.toString(): _publicFields(e.value),
      };
    }
    return v;
  }

  Future<void> remember(String path, dynamic data) async {
    final owner = _owner;
    if (owner == null) return;
    final publicData = _publicFields(data);
    final size = utf8.encode(jsonEncode(publicData)).length;
    // Do not silently keep an older value for an oversized, changed result.
    _entries.remove(path);
    if (size <= 6 * 1024 * 1024) {
      _entries[path] = {
        'at': DateTime.now().toUtc().toIso8601String(),
        'bytes': size,
        'data': publicData,
      };
    }
    var total = _entries.values.fold<int>(
      0,
      (sum, e) => sum + (e['bytes'] as int),
    );
    while (total > 12 * 1024 * 1024 || _entries.length > 48) {
      total -= _entries.remove(_entries.keys.first)['bytes'] as int;
    }
    final revision = ++_revision;
    await _enqueue(() async {
      if (_owner != owner || revision != _revision) return;
      final zipped = await compute(_encode, Map<String, dynamic>.of(_entries));
      if (_owner == owner) {
        await _storage.write(key: '$_prefix$owner', value: zipped);
      }
    }).catchError((Object e) {
      debugPrint('Snapshot write failed: ${e.runtimeType}');
    });
  }

  static String _encode(Map<String, dynamic> data) =>
      base64Encode(gzip.encode(utf8.encode(jsonEncode(data))));
  Future<void> forgetResource(String path) async {
    final owner = _owner;
    if (owner == null) return;
    final resource = Uri.parse(path).path;
    _entries.removeWhere((k, _) => Uri.parse(k).path == resource);
    ++_revision;
    await _enqueue(() async {
      if (_owner != owner) return;
      await _storage.write(
        key: '$_prefix$owner',
        value: await compute(_encode, Map<String, dynamic>.of(_entries)),
      );
    });
  }

  ({String start, String end})? lastWindow(
    Iterable<String> resources,
    String machine,
    int days,
  ) {
    final required = resources.where((r) => r.startsWith('analytics/')).toSet();
    if (required.isEmpty) return null;
    final windows = <String, Set<String>>{};
    for (final key in _entries.keys) {
      final uri = Uri.parse(key), q = uri.queryParameters;
      if (!required.contains(uri.path) || (q['machineId'] ?? '') != machine) {
        continue;
      }
      final a = DateTime.tryParse(q['startDate'] ?? ''),
          b = DateTime.tryParse(q['endDate'] ?? '');
      if (a == null || b == null || b.difference(a).inDays + 1 != days) {
        continue;
      }
      (windows["${q['startDate']}|${q['endDate']}"] ??= <String>{}).add(
        uri.path,
      );
    }
    final full =
        windows.keys.where((k) => windows[k]!.containsAll(required)).toList()
          ..sort();
    if (full.isEmpty) return null;
    final dates = full.last.split('|');
    return (start: dates.first, end: dates.last);
  }

  OutletRead cached(String path) {
    var item = _entries[path];
    // Older versions saved the complete readings list for the same machine.
    final uri = Uri.parse(path);
    if (item == null && uri.path == 'analytics/readings') {
      final query = Map.of(uri.queryParameters);
      final limit = int.tryParse(query.remove('limit') ?? '');
      if (limit != null && limit > 0) {
        final legacy =
            _entries[Uri(
              path: uri.path,
              queryParameters: query.isEmpty ? null : query,
            ).toString()];
        if (legacy != null && legacy['data'] is List) {
          item = {
            ...legacy,
            'data': (legacy['data'] as List).take(limit).toList(),
          };
        }
      }
    }
    if (item == null) throw const OfflineUnavailable();
    return (data: item['data'], savedAt: DateTime.parse(item['at']).toLocal());
  }

  Future<void> clear() async {
    final owner = _owner;
    _owner = null;
    _entries.clear();
    if (owner != null) {
      await _enqueue(() => _storage.delete(key: '$_prefix$owner'));
    }
  }
}
