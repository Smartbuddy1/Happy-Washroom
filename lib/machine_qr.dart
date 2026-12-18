import 'user_message.dart';
import 'dart:convert';

/// The raw code is sent only to our verification endpoint. Some printed
/// manuals use a machine name in a URL path rather than a query parameter.
String verificationPath(String raw) {
  final code = raw.trim();
  Map fields = {};
  String machine = '', token = '';
  if (code.startsWith('{')) {
    final decoded = jsonDecode(code);
    if (decoded is Map) fields = decoded;
  } else if (code.contains('/') || code.contains('?')) {
    final uri = Uri.parse(code);
    fields = uri.queryParameters;
    final last = uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    if (last != null &&
        !{
          'scan',
          'machine',
          'machines',
          'feedback',
          'p2t',
          'assign',
        }.contains(last.toLowerCase())) {
      machine = last;
    }
  } else {
    final label = RegExp(
      r'(?:machine|device)[_\s-]*id\s*[:=]\s*([A-Za-z0-9_-]+)',
      caseSensitive: false,
    );
    machine =
        label.firstMatch(code)?.group(1) ??
        code.replaceFirst(RegExp(r'^#'), '').trim();
  }
  String first(List<String> keys) =>
      keys
          .map((k) => fields[k])
          .where((v) => v is String || v is num)
          .map((v) => v.toString().trim())
          .where((v) => v.isNotEmpty)
          .firstOrNull ??
      '';
  token = first(['token', 'qrToken', 'qr_token']);
  final explicit = first([
    'machineId',
    'machine_id',
    'machineName',
    'id',
    'mac',
  ]);
  if (explicit.isNotEmpty || token.isNotEmpty) machine = explicit;
  if (machine.isEmpty && token.isEmpty) {
    throw const UserMessage(
      'This QR has no machine ID or registration token.',
    );
  }
  if (machine.runes.length > 100 ||
      RegExp(r'[/+#\s\x00-\x1f]').hasMatch(machine)) {
    throw const UserMessage(
      'Enter a single machine serial without spaces or topic separators.',
    );
  }
  return Uri(
    path: 'manuals/verify',
    queryParameters: {
      'qr': code,
      if (machine.isNotEmpty) 'machineId': machine,
      if (token.isNotEmpty) 'token': token,
    },
  ).toString();
}

Map verifiedManual(dynamic data) {
  if (data is! Map ||
      data['valid'] != true ||
      data['alreadyUsed'] == true ||
      data['machineId'] is! String ||
      (data['machineId'] as String).trim().isEmpty) {
    throw const UserMessage(
      'This machine is unavailable for registration.',
    );
  }
  return {...data, 'machineId': (data['machineId'] as String).trim()};
}
