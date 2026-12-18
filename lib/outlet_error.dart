import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'offline_views.dart';
import 'ro_session.dart';
import 'user_message.dart';

bool canRetryOutletRead(Object error) =>
    error is OfflineUnavailable ||
    error is SocketException ||
    error is TimeoutException ||
    error is HttpException ||
    (error is ApiFailure && error.status >= 500);

String readableError(Object error, {bool signingIn = false}) {
  if (error is UserMessage) return error.message;
  if (error is OfflineUnavailable) return error.toString();
  if (error is HandshakeException) {
    return 'A secure connection could not be established. Check the device date and time. If this continues, contact your outlet administrator.';
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException) {
    return 'Cannot reach the outlet service. Check your connection and try again.';
  }
  if (error is ApiFailure) {
    return switch (error.status) {
      401 when signingIn => 'Check your sign-in details and try again.',
      401 => 'Your session has expired. Sign in again.',
      403 =>
        'This account does not have access. Contact your outlet administrator.',
      404 => 'This item is no longer available. Refresh the list.',
      409 => 'This item has changed. Refresh it before continuing.',
      400 || 422 => 'Check the details you entered and try again.',
      429 => 'Too many requests. Wait a moment and try again.',
      >= 500 =>
        'The outlet service is temporarily unavailable. Try again shortly.',
      _ => 'The outlet service could not complete this request. Try again.',
    };
  }
  if (error is FormatException) {
    return 'The service returned unreadable data. Refresh and try again.';
  }
  if (error is FileSystemException) {
    return 'Check available storage and choose a writable location.';
  }
  if (error is PlatformException &&
      error.code.toLowerCase().contains('denied')) {
    return 'Allow access in device settings and try again.';
  }
  return 'Could not complete this action. Try again. If it persists, contact your outlet administrator.';
}
