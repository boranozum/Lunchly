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
  String get signInTitle => 'Sign in';

  @override
  String get signInSubtitle => 'We\'ll email you a sign-in code.';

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
    return 'Enter the code we sent to $email.';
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
  String get displayNameLabel => 'Your name';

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
  String get profileSetupTitle => 'Welcome!';

  @override
  String get profileSetupSubtitle =>
      'Enter the name your group-mates will see.';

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
}
