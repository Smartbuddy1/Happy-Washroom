/// Local fixtures for the explicitly selected demo account.
class DemoOutlet {
  static const profile = {
    'role': 'RO Manager',
    'id': 'demo-manager',
    'roId': 'demo-outlet',
    'name': 'Riya Mehta',
  };
  static const site = 'Lake Road RO';
  static const registrationCode = 'SBE20105';
  final DateTime now;
  DemoOutlet(this.now);

  dynamic read(String path, List assigned) {
    final day = DateTime(now.year, now.month, now.day);
    String date(int ago) =>
        day.subtract(Duration(days: ago)).toIso8601String().split('T').first;
    final visits = [84, 97, 91, 115, 108, 136, 128];
    final ids = ['SBE20099', 'SBE20102', 'SBE20104'];
    final levels = [18, 82, 64];
    String time(int index) => day
        .add(
          Duration(
            seconds: (now.difference(day).inSeconds * index / 8).round(),
          ),
        )
        .toIso8601String();
    final machines = [
      for (var i = 0; i < ids.length; i++)
        {
          'name': ids[i],
          'status': 'Online',
          'ro_name': site,
          'type': 'Water dispenser',
          'live_water': levels[i],
          'live_temp': 26 + i,
          'live_humidity': 54 + i,
          'live_odour': 12,
          'live_nh3': 1,
          'live_h2s': 0,
          'live_smoke': 2,
          'water_limit_low': 20,
          'smoke_limit_danger': 300,
          'updated_at': time(8),
        },
      ...assigned,
    ];
    switch (path) {
      case 'ro':
        return [
          {'id': profile['roId'], 'name': site, 'omc_name': 'Demo Operations'},
        ];
      case 'machines':
        return machines;
      case 'alerts':
        return [
          {
            'machine_name': ids.first,
            'id': 'demo-water',
            'message': 'Water tank needs a refill',
            'severity': 'Warning',
            'status': 'Open',
            'timestamp': time(8),
          },
          {
            'machine_name': ids.last,
            'message': 'Humidity returned to range',
            'severity': 'Low',
            'status': 'Resolved',
            'timestamp': time(3),
          },
        ];
      case 'feedback':
        return [
          for (final (index, comment) in [
            'Clean water and quick service.',
            'Easy to use during my morning stop.',
            'The refill queue moved quickly.',
          ].indexed)
            {
              'machine_name': ids[index],
              'rating': index == 1 ? 4 : 5,
              'comment': comment,
              'created_at': time(8 - index),
            },
        ];
      case 'analytics/dashboard-stats':
        return {
          'todayUsers': visits.last,
          'todayFeedbacks': 3,
          'dailyFootfall': [
            for (var i = 0; i < 7; i++)
              {'users': visits[i], 'fullDay': date(6 - i)},
          ],
        };
      case 'analytics/readings':
        return [
          for (var t = 8; t >= 0; t--)
            for (var i = 0; i < ids.length; i++)
              {
                'machineId': ids[i],
                'timestamp': time(t),
                'temp': 26 + i,
                'water': i == 0
                    ? [64, 61, 58, 50, 47, 40, 32, 25, 18][t]
                    : levels[i] + 8 - t,
                'humidity': 54 + i,
                'vocGas': 12,
                'nh3': 1,
                'h2s': 0,
                'smoke': 2,
              },
        ];
      case 'analytics/footfall-readings':
        return [
          for (var i = 0; i < visits.last; i++)
            {
              'id': 'visit-$i',
              'machineId': i < visits.last ~/ 2
                  ? ids[0]
                  : i < visits.last ~/ 2 + visits.last ~/ 3
                  ? ids[1]
                  : ids[2],
              'timestamp': day
                  .add(
                    Duration(
                      seconds:
                          now.difference(day).inSeconds *
                          (visits.last - i) ~/
                          visits.last,
                    ),
                  )
                  .toIso8601String(),
            },
        ];
      case 'analytics/history':
        return [
          for (var i = 0; i < 7; i++)
            {'date': date(i), 'avg_temp': 27, 'avg_water': 53 + i * 2},
        ];
      case 'analytics/sensor-reports':
      case 'analytics/usage-reports':
        return [
          for (var d = 0; d < 30; d++)
            for (var i = 0; i < ids.length; i++)
              {
                'machineId': ids[i],
                'date': date(d),
                'date_ymd': date(d),
                if (path.endsWith('usage-reports'))
                  'visits': [
                    visits[(6 - d) % 7] ~/ 2,
                    visits[(6 - d) % 7] ~/ 3,
                    visits[(6 - d) % 7] -
                        visits[(6 - d) % 7] ~/ 2 -
                        visits[(6 - d) % 7] ~/ 3,
                  ][i]
                else ...{
                  'tempAvg': 25 + i + (d % 4) * 0.4,
                  'humidityAvg': 53 + i + (d % 5),
                  'waterAvg': levels[i] + (d % 9),
                  'vocAvg': 12 + i + (d % 3),
                  'nh3Avg': 1 + i * 0.5,
                  'h2sAvg': (d % 3) * 0.2,
                  'smokeAvg': 2 + (d % 2),
                  'transactions': 9,
                },
              },
        ];
      default:
        throw StateError('Unknown demo view');
    }
  }
}
