import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';

/// Maps backend errors to localized, user-facing messages.
///
/// RPCs raise stable snake_case codes (see CLAUDE.md); Auth uses
/// [AuthException.code]. Unknown errors fall back to a generic message.
String errorMessage(AppLocalizations l10n, Object error) {
  if (error is SocketException || error is TimeoutException) {
    return l10n.errorNetwork;
  }
  if (error is AuthException) {
    switch (error.code) {
      case 'otp_expired':
        return l10n.errorCodeExpired;
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return l10n.errorRateLimit;
    }
    if (error is AuthRetryableFetchException) return l10n.errorNetwork;
    return l10n.errorGeneric;
  }
  if (error is StorageException) return l10n.errorPhotoUpload;
  if (error is PostgrestException) {
    switch (error.message) {
      case 'invalid_avatar_path':
      case 'avatar_not_found':
        return l10n.errorPhotoUpload;
      case 'invalid_invite_code':
        return l10n.errorInvalidInviteCode;
      case 'group_limit_reached':
        return l10n.errorGroupLimit;
      case 'group_full':
        return l10n.errorGroupFull;
      case 'last_admin':
        return l10n.errorLastAdmin;
    }
  }
  return l10n.errorGeneric;
}
