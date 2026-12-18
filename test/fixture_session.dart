import 'package:smartbuddy_ro/analytics_data.dart';
import 'package:smartbuddy_ro/offline_views.dart';
import 'package:smartbuddy_ro/ro_session.dart';

import 'demo_outlet.dart';

class FixtureSession extends RoSession {
  FixtureSession() : super(onExpired: () async {});
  final assigned = <Map>[];

  @override
  Future<Map?> restore() async => null;

  @override
  Map get user => DemoOutlet.profile;

  @override
  Future<Map> login(String mobile, String password) async => user;

  @override
  Future<bool?> mqttConnected() async => true;

  @override
  Future<OutletRead> readView(String path) async =>
      (data: await request(path), savedAt: null);

  @override
  Future<dynamic> request(String path, {Map? payload}) async {
    final uri = Uri.parse(path);
    if (uri.path == 'manuals/verify') {
      return {
        'valid': true,
        'alreadyUsed': false,
        'machineId': DemoOutlet.registrationCode,
        'machineType': 'Water dispenser',
      };
    }
    if (payload != null && uri.path == 'machines') {
      assigned.add({
        ...payload,
        'status': 'Inactive',
        'ro_name': DemoOutlet.site,
      });
      return null;
    }
    return DemoOutlet(outletTime(DateTime.now())).read(uri.path, assigned);
  }
}
