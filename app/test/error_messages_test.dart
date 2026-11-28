import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/error_messages.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('tr'));

  group('expected errors keep their own message and are not reported', () {
    test('network error', () {
      const error = SocketException('no route');
      expect(errorMessage(l10n, error), l10n.errorNetwork);
      expect(isUnexpectedError(error), isFalse);
    });

    test('RPC error code', () {
      const error = PostgrestException(message: 'poll_closed');
      expect(errorMessage(l10n, error), l10n.errorPollClosed);
      expect(isUnexpectedError(error), isFalse);
    });

    test('nudge error codes (F-27)', () {
      for (final code in [
        'nudge_not_yet',
        'nudge_already_sent',
        'nobody_waiting',
      ]) {
        final error = PostgrestException(message: code);
        expect(
          errorMessage(l10n, error),
          isNot(l10n.errorGeneric),
          reason: code,
        );
        expect(isUnexpectedError(error), isFalse, reason: code);
      }
    });

    test('known auth error', () {
      final error = AuthException('Token has expired', code: 'otp_expired');
      expect(errorMessage(l10n, error), l10n.errorCodeExpired);
      expect(isUnexpectedError(error), isFalse);
    });
  });

  group('unexpected errors show the generic message and are reported', () {
    test('unmapped RPC error code', () {
      const error = PostgrestException(message: 'some_new_code');
      expect(errorMessage(l10n, error), l10n.errorGeneric);
      expect(isUnexpectedError(error), isTrue);
    });

    test('unknown auth error', () {
      final error = AuthException('boom', code: 'unexpected_failure');
      expect(errorMessage(l10n, error), l10n.errorGeneric);
      expect(isUnexpectedError(error), isTrue);
    });

    test('a bug in the app', () {
      final error = StateError('bad state');
      expect(errorMessage(l10n, error), l10n.errorGeneric);
      expect(isUnexpectedError(error), isTrue);
    });
  });
}
