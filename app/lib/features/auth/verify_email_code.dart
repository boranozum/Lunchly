import 'package:supabase_flutter/supabase_flutter.dart';

/// Signs in with the 6-digit code from the sign-in email.
///
/// If the code is wrong or expired, it is tried once more as the account's
/// password. The store review account's password is a fixed 6-digit code:
/// App Review can't read our sign-in emails (see docs/release-checklist.md).
/// Every other account only has the random password Supabase Auth set at
/// sign-up, so the second try fails and the original `otp_expired` error is
/// rethrown.
Future<void> verifyEmailCode(
  GoTrueClient auth, {
  required String email,
  required String code,
}) async {
  try {
    await auth.verifyOTP(email: email, token: code, type: OtpType.email);
  } on AuthApiException catch (e) {
    if (e.code != 'otp_expired') rethrow;
    try {
      await auth.signInWithPassword(email: email, password: code);
    } on AuthException {
      throw e;
    }
  }
}
