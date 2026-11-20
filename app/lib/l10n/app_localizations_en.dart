// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Lunchly';

  @override
  String get signInTitle => 'What\'s your email?';

  @override
  String get signInSubtitle =>
      'No password. We\'ll email you a 6-digit sign-in code.';

  @override
  String get emailLabel => 'Email';

  @override
  String get emailInvalid => 'Enter a valid email address.';

  @override
  String get sendCode => 'Send code';

  @override
  String get codeTitle => 'Enter code';

  @override
  String codeSentTo(String email) {
    return 'Enter the 6-digit code we sent to $email.';
  }

  @override
  String get codeLabel => 'Sign-in code';

  @override
  String get codeInvalid => 'The code must be 6 digits.';

  @override
  String get verify => 'Verify';

  @override
  String get resendCode => 'Resend code';

  @override
  String get changeEmail => 'Change email';

  @override
  String get inviteCodeLabel => 'Invite code';

  @override
  String get displayNameLabel => 'Display name';

  @override
  String get fieldRequired => 'This field is required.';

  @override
  String get join => 'Join';

  @override
  String get signOut => 'Sign out';

  @override
  String homeGreeting(String name) {
    return 'Hi, $name!';
  }

  @override
  String get homeComingSoon => 'The daily poll will appear here soon.';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get roleMember => 'Member';

  @override
  String get retry => 'Try again';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorNetwork =>
      'Couldn\'t reach the server. Check your internet connection.';

  @override
  String get errorCodeExpired => 'The code is wrong or has expired.';

  @override
  String get errorRateLimit => 'Too many attempts. Wait a bit and try again.';

  @override
  String get errorInvalidInviteCode => 'That invite code isn\'t valid.';

  @override
  String get profileSetupTitle => 'What\'s your name?';

  @override
  String get profileSetupSubtitle =>
      'You\'ll appear with this name in all your groups. Votes are visible to everyone in the group.';

  @override
  String get continueButton => 'Continue';

  @override
  String get welcomeSubtitle =>
      'Create a group or join one with an invite code to get started.';

  @override
  String get createGroup => 'Create group';

  @override
  String get joinGroup => 'Join group';

  @override
  String get groupNameLabel => 'Group name';

  @override
  String get create => 'Create';

  @override
  String get cancel => 'Cancel';

  @override
  String get switchGroup => 'Switch group';

  @override
  String get leaveGroup => 'Leave group';

  @override
  String leaveGroupConfirm(String name) {
    return 'Are you sure you want to leave \"$name\"? You\'ll need an invite code to rejoin.';
  }

  @override
  String get leave => 'Leave';

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get errorGroupLimit => 'You can be in at most 10 groups.';

  @override
  String get errorGroupFull => 'This group is full (max 50 members).';

  @override
  String get errorLastAdmin => 'Make another member an admin before leaving.';

  @override
  String get emailHint => 'name@company.com';

  @override
  String get codeAutofillHint =>
      'Your phone may suggest the code from Mail automatically.';

  @override
  String get codeWrong =>
      'The code is wrong or has expired. You can request a new one.';

  @override
  String resendCodeIn(String time) {
    return 'Resend ($time)';
  }

  @override
  String get codeResent => 'New code sent.';

  @override
  String get startWithEmail => 'Continue with email';

  @override
  String get welcomeHeadline => 'Lunch, decided in one tap a day.';

  @override
  String get welcomeBody =>
      'Vote with your group at 10:30 every day and get a decision at 11:45. Cafeteria or outside, and if outside, where.';

  @override
  String get welcomeCardPollLabel => '10:30 · POLL';

  @override
  String get welcomeCardPollTitle => 'Cafeteria or outside?';

  @override
  String get welcomeCardResultLabel => '11:45 · DECISION';

  @override
  String get welcomeCardResultTitle => 'Usta Dürüm';

  @override
  String get welcomeCardResultMeta => '6 min walk · 5 people';

  @override
  String get onboardingProgressSignIn => 'Step 1/3: Sign in';

  @override
  String get displayNameHint => 'e.g. Alex';

  @override
  String get avatarColorLabel => 'Avatar color';

  @override
  String get avatarColorTerracotta => 'Terracotta';

  @override
  String get avatarColorBlue => 'Blue';

  @override
  String get avatarColorGreen => 'Green';

  @override
  String get avatarColorPurple => 'Purple';

  @override
  String get avatarColorPink => 'Pink';

  @override
  String get avatarColorSlate => 'Gray';

  @override
  String get appLanguage => 'App language';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String get useDifferentEmail => 'Sign in with a different email';

  @override
  String get onboardingProgressProfile => 'Step 2/3: Profile';

  @override
  String get addPhoto => 'Add photo';

  @override
  String get changePhoto => 'Change photo';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFromLibrary => 'Choose from library';

  @override
  String get removePhoto => 'Remove photo';

  @override
  String get errorPhotoAccess =>
      'No access to the camera or photos. You can allow it in Settings.';

  @override
  String get errorNoCamera => 'No camera found on this device.';

  @override
  String get errorPhotoFormat => 'This photo format isn\'t supported.';

  @override
  String get errorPhotoUpload => 'Couldn\'t upload the photo. Try again.';

  @override
  String get permissionsTitle => 'App permissions';

  @override
  String get permissionCamera => 'Camera';

  @override
  String get permissionPhotos => 'Photos';

  @override
  String get permissionCameraPurpose => 'take your profile photo';

  @override
  String get permissionPhotosPurpose =>
      'choose a profile photo from your library';

  @override
  String permissionRationale(String purpose) {
    return 'Lunchly needs your permission to $purpose. You can change this later in App permissions or in your phone\'s Settings.';
  }

  @override
  String permissionBlocked(String purpose) {
    return 'This permission is off. To $purpose, turn it on in your phone\'s Settings.';
  }

  @override
  String get permissionOn => 'On';

  @override
  String get permissionLimited => 'Limited';

  @override
  String get permissionOff => 'Off';

  @override
  String get permissionPhotosAndroidNote =>
      'No permission needed: the system picker shares only the photo you pick.';

  @override
  String get permissionsFooter =>
      'You can also change these at any time in your phone\'s Settings.';

  @override
  String get allow => 'Allow';

  @override
  String get openSettings => 'Open Settings';

  @override
  String get notNow => 'Not now';
}
