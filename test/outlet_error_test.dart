import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartbuddy_ro/offline_views.dart';
import 'package:smartbuddy_ro/outlet_error.dart';
import 'package:smartbuddy_ro/ro_session.dart';
import 'package:smartbuddy_ro/user_message.dart';

void main() {
  test('server and parser diagnostics stay out of the UI', () {
    for (final error in [
      for (final status in [400, 401, 403, 404, 409, 422, 429, 500, 503])
        ApiFailure(status, 'private detail'),
      const FormatException('private detail'),
      StateError('private detail'),
      const SocketException('private detail'),
    ]) {
      expect(readableError(error), isNot(contains('private detail')));
    }
    expect(
      readableError(ApiFailure(401, ''), signingIn: true),
      contains('sign-in details'),
    );
    expect(readableError(ApiFailure(401, '')), contains('expired'));
  });

  test('missing offline data and local input guidance remain actionable', () {
    expect(
      readableError(const OfflineUnavailable()),
      contains('no saved data'),
    );
    expect(
      readableError(const UserMessage('Enter a serial.')),
      'Enter a serial.',
    );
  });
}
