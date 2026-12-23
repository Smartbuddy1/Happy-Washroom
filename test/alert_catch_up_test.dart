import 'package:flutter_test/flutter_test.dart';
import 'package:smartbuddy_ro/outlet_notifications.dart';

void main() {
  final checked = DateTime.utc(2026, 12, 20, 10);
  const critical = {
    'id': 12,
    'severity': 'Danger',
    'status': 'Resolved',
    'timestamp': '2026-12-20T15:33:00+05:30',
  };

  test(
    'first check establishes a baseline even when every alert is closed',
    () {
      final first = OutletNotifications.catchUp(
        [critical],
        cursor: null,
        checked: null,
        seen: {},
      );
      expect(first.missed, isEmpty);
      expect(first.cursor, 12);
    },
  );

  test(
    'reports short critical events once without presenting them as open',
    () {
      final rows = [
        {...critical, 'id': 14, 'status': 'Open'},
        {...critical, 'id': 13, 'severity': 'Low'},
        critical,
        {...critical, 'id': 11},
      ];
      final next = OutletNotifications.catchUp(
        rows,
        cursor: 11,
        checked: checked,
        seen: {},
      );
      expect(next.missed, [critical]);
      expect(next.cursor, 14);
      expect(
        OutletNotifications.catchUp(
          rows,
          cursor: next.cursor,
          checked: checked,
          seen: {},
        ).missed,
        isEmpty,
      );
      expect(
        OutletNotifications.catchUp(
          [],
          cursor: 14,
          checked: checked,
          seen: {},
        ).cursor,
        14,
      );
    },
  );

  test('upgrade uses timestamp and skips previously announced events', () {
    final next = OutletNotifications.catchUp(
      [
        critical,
        {...critical, 'id': 9, 'timestamp': '2026-12-20T09:59:59Z'},
      ],
      cursor: null,
      checked: checked,
      seen: {},
    );
    expect(next.missed, [critical]);
    expect(
      OutletNotifications.catchUp(
        [critical],
        cursor: null,
        checked: checked,
        seen: {OutletNotifications.eventKey(critical)},
      ).missed,
      isEmpty,
    );
  });
}
