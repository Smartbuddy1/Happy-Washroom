import 'user_message.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';

import 'ro_session.dart';
import 'offline_views.dart';

typedef ReportLogoPreview = ({Uint8List? bytes, bool official});

class OutletReportLogo {
  OutletReportLogo(Uri api, Object id)
    : key =
          'report_logo_${base64Url.encode(utf8.encode(jsonEncode([api.toString(), id.toString()])))}';

  static OutletReportLogo forSession(RoSession session) {
    final id = session.user?['roId'];
    if (id == null) throw StateError('Sign in with an assigned outlet.');
    return OutletReportLogo(session.base, id);
  }

  final String key;
  static const storage = FlutterSecureStorage();

  Future<Uint8List?> read() async {
    final value = await storage.read(key: key);
    return value == null ? null : base64Decode(value);
  }

  Future<Uint8List?> forReport(RoSession session) async =>
      (await preview(session)).bytes;

  Future<ReportLogoPreview> preview(RoSession session) async {
    late final List rows;
    try {
      rows = (await session.readView('ro')).data as List;
    } on OfflineUnavailable {
      return (bytes: await read(), official: false);
    }
    final ro = rows
        .whereType<Map>()
        .where((r) => r['id'].toString() == session.user?['roId'].toString())
        .firstOrNull;
    final data = ro?['report_logo'];
    if (data is String &&
        (data.startsWith('data:image/jpeg;base64,') ||
            data.startsWith('data:image/png;base64,'))) {
      return (bytes: base64Decode(data.split(',').last), official: true);
    }
    return (bytes: await read(), official: false);
  }

  Future<bool> choose() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 640,
      maxHeight: 400,
    );
    if (file == null) return false;
    if (await file.length() > 4 * 1024 * 1024) {
      throw const UserMessage('Select a smaller logo.');
    }
    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    try {
      final frame = await codec.getNextFrame();
      try {
        final png = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (png == null) throw const UserMessage('Cannot read this image.');
        await storage.write(
          key: key,
          value: base64Encode(
            png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          ),
        );
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
    return true;
  }
}
