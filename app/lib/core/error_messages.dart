import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/group/group_repository.dart';
import '../features/menu/menu_repository.dart';
import '../l10n/app_localizations.dart';

/// The request never got an answer: no connection, DNS failure, timeout
/// (F-103 treats these as being offline). Errors the server sent back, such as
/// RPC error codes, are not network errors.
bool isNetworkError(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is HttpException ||
    error is HandshakeException ||
    error is ClientException ||
    error is AuthRetryableFetchException;

/// Maps backend errors to localized, user-facing messages.
///
/// RPCs raise stable snake_case codes (see CLAUDE.md); Auth uses
/// [AuthException.code]. Unknown errors fall back to a generic message.
String errorMessage(AppLocalizations l10n, Object error) =>
    _knownMessage(l10n, error) ?? l10n.errorGeneric;

/// Whether the app has no message of its own for [error] and shows the
/// generic one: a bug or an unmapped server error, worth a crash report.
/// Network errors and known error codes are expected.
bool isUnexpectedError(Object error) =>
    // Which errors are known doesn't depend on the language.
    _knownMessage(lookupAppLocalizations(const Locale('en')), error) == null;

String? _knownMessage(AppLocalizations l10n, Object error) {
  if (isNetworkError(error)) return l10n.errorNetwork;
  if (error is AuthException) {
    switch (error.code) {
      case 'otp_expired':
        return l10n.errorCodeExpired;
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return l10n.errorRateLimit;
    }
    return null;
  }
  if (error is AccountDeletionBlocked) return l10n.errorAccountLastAdmin;
  if (error is StorageException) return l10n.errorPhotoUpload;
  if (error is MenuReadException && error.code == 'menu_read_limit') {
    return l10n.errorMenuReadLimit;
  }
  if (error is PostgrestException) {
    // Unique violation: the same Google place twice in a group.
    if (error.code == '23505' && error.message.contains('google_place_id')) {
      return l10n.errorPlaceExists;
    }
    switch (error.message) {
      case 'invalid_avatar_path':
      case 'avatar_not_found':
      case 'invalid_screenshot_path':
      case 'screenshot_not_found':
        return l10n.errorPhotoUpload;
      case 'feedback_empty':
        return l10n.feedbackNeedText;
      case 'feedback_rate_limited':
        return l10n.errorFeedbackRateLimited;
      case 'invalid_invite_code':
        return l10n.errorInvalidInviteCode;
      case 'group_limit_reached':
        return l10n.errorGroupLimit;
      case 'group_full':
        return l10n.errorGroupFull;
      case 'last_admin':
        return l10n.errorLastAdmin;
      case 'invalid_schedule':
        return l10n.errorInvalidSchedule;
      case 'invalid_location':
        return l10n.errorInvalidLocation;
      case 'invalid_group_name':
        return l10n.errorInvalidGroupName;
      case 'proposal_used_today':
        return l10n.errorProposalUsed;
      case 'already_on_shortlist':
        return l10n.errorAlreadyOnShortlist;
      case 'candidate_not_available':
        return l10n.errorCandidateUnavailable;
      case 'super_like_used_this_week':
        return l10n.errorSuperUsedWeek;
      case 'veto_used_this_week':
        return l10n.errorVetoUsedWeek;
      case 'veto_used_today':
      case 'super_like_used_today':
        return l10n.errorSuperVetoSameDay;
      case 'cannot_veto_last_place':
        return l10n.errorLastPlace;
      case 'poll_closed':
        return l10n.errorPollClosed;
      case 'seat_taken':
        return l10n.errorSeatTaken;
      case 'seat_not_found':
        return l10n.errorSeatNotFound;
      case 'poll_not_drive':
        return l10n.errorPollNotDrive;
      case 'already_driving':
        return l10n.errorAlreadyDriving;
      case 'not_driving':
        return l10n.errorNotDriving;
      case 'invalid_car_seats':
        return l10n.errorInvalidCarSeats;
      case 'date_in_past':
        return l10n.errorDateInPast;
      case 'invalid_weather_settings':
        return l10n.errorWeatherSettings;
      case 'invalid_travel_settings':
        return l10n.errorTravelSettings;
      case 'poll_not_rateable':
        return l10n.errorNotRateable;
      case 'not_an_admin':
        return l10n.errorNotAdmin;
      case 'member_not_found':
        return l10n.errorMemberNotFound;
      case 'menu_items_required':
        return l10n.errorMenuItemsRequired;
      case 'too_many_images':
        return l10n.errorTooManyImages;
      case 'invalid_import':
        return l10n.errorInvalidImport;
      case 'place_not_found':
        return l10n.errorPlaceNotFound;
      case 'invalid_poll_times':
        return l10n.errorInvalidPollTimes;
      case 'invalid_place_picks':
        return l10n.errorInvalidPlacePicks;
      case 'poll_exists':
        return l10n.errorPollExists;
      case 'poll_not_open_yet':
        return l10n.errorPollNotOpenYet;
      case 'poll_already_open':
        return l10n.errorPollAlreadyOpen;
      case 'nudge_not_yet':
        return l10n.errorNudgeNotYet;
      case 'nudge_already_sent':
        return l10n.errorNudgeAlreadySent;
      case 'nobody_waiting':
        return l10n.errorNobodyWaiting;
    }
  }
  return null;
}
