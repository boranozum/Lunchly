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
  String appVersion(String version, String build) {
    return 'Version $version ($build)';
  }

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
  String get done => 'Done';

  @override
  String get leaveGroup => 'Leave group';

  @override
  String leaveGroupConfirm(String name) {
    return 'Are you sure you want to leave “$name”? You\'ll need an invite code to rejoin.';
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
      'Your phone may suggest the code from your email automatically.';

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
      'Vote with your group at 10:30 every workday and get a decision at 11:45. Cafeteria or outside, and if outside, where.';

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

  @override
  String groupChoiceTitle(String name) {
    return 'Hi $name! Now you need a group.';
  }

  @override
  String get groupChoiceSubtitle =>
      'Each group has its own poll, places and menu. You can be in up to 10 groups.';

  @override
  String get joinWithCode => 'Join with an invite code';

  @override
  String get createNewGroup => 'Create a new group';

  @override
  String get joinTitle => 'Enter the invite code';

  @override
  String get joinSubtitle =>
      'Ask anyone in the group for the code. Everyone can see it in the group settings.';

  @override
  String get inviteCodeFieldLabel => 'Invite code · 10 characters';

  @override
  String get inviteCodeWrong =>
      'That invite code is wrong. It may have been replaced; ask the group for the current one.';

  @override
  String get pasteFromClipboard => 'Paste from clipboard';

  @override
  String get clipboardNoCode => 'No invite code found on the clipboard.';

  @override
  String get joinCta => 'Join group';

  @override
  String newGroupStep(int step, int total) {
    return 'New group · $step/$total';
  }

  @override
  String get scheduleTitle => 'Poll times';

  @override
  String get scheduleSubtitle =>
      'The defaults suit most offices. You can change all of them later in group settings.';

  @override
  String get workdaysLabel => 'Work days';

  @override
  String get pollOpenLabel => 'Poll opens';

  @override
  String get pollOpenHint => 'Everyone gets a notification';

  @override
  String get menuReminderLabel => 'Menu reminder';

  @override
  String get menuReminderHint => 'If no menu has been uploaded';

  @override
  String get pollCloseLabel => 'Poll closes';

  @override
  String get pollCloseHint => 'The result comes out at this time';

  @override
  String get scheduleNoWorkdays => 'Pick at least one work day.';

  @override
  String get errorInvalidSchedule =>
      'Times must be in order: opens, menu reminder, closes.';

  @override
  String get createGroupCta => 'Create the group';

  @override
  String get createNameTitle => 'What\'s your group called?';

  @override
  String get createNameSubtitle =>
      'Members will see this name. You can change it later.';

  @override
  String get groupNameHint => 'e.g. Kızılay Office Lunch';

  @override
  String get onboardingProgressGroup => 'Step 3/3: Group';

  @override
  String get permissionNotifications => 'Notifications';

  @override
  String get permissionNotificationsPurpose =>
      'get poll, menu and decision notifications';

  @override
  String get groupReadyEyebrow => 'Your group is ready';

  @override
  String groupReadyBody(String time) {
    return 'Now invite your team. Polls open at $time on workdays.';
  }

  @override
  String get inviteCodeCaption => 'INVITE CODE';

  @override
  String get copyCode => 'Copy code';

  @override
  String get inviteCodeCopied => 'Invite code copied.';

  @override
  String get groupReadyAdminNote =>
      'You\'re the admin. The code is always in the group settings.';

  @override
  String get shareInviteCode => 'Share invite code';

  @override
  String get shareLater => 'I\'ll share it later';

  @override
  String shareInviteText(String group, String code) {
    return 'Join our “$group” lunch group on Lunchly. Invite code: $code';
  }

  @override
  String get notifyTitle => 'Don\'t miss the decision';

  @override
  String get notifyBody =>
      'Lunchly works through notifications. You\'ll get a few a day, and you can turn each one off later.';

  @override
  String get notifySamplesLabel => 'Sample notifications';

  @override
  String get notifySamplePollTitle => 'Poll is open';

  @override
  String get notifySamplePollBody => 'Cafeteria or outside? Vote by 11:45.';

  @override
  String get notifySampleMenuTitle => 'No menu yet';

  @override
  String get notifySampleMenuBody => 'Has anyone seen today\'s menu?';

  @override
  String get notifySampleNudgeTitle => 'Waiting for your vote';

  @override
  String get notifySampleNudgeBody => '10 minutes until the poll closes.';

  @override
  String get notifySampleResultTitle => 'Today: Usta Dürüm';

  @override
  String get notifySampleResultBody => '6 min walk · 5 people going';

  @override
  String get allowNotifications => 'Allow notifications';

  @override
  String joinedGroup(String group) {
    return 'You joined $group.';
  }

  @override
  String get homeTitle => 'Lunch today?';

  @override
  String get historyTooltip => 'History and stats';

  @override
  String get profileTooltip => 'Profile';

  @override
  String switchGroupTo(String group) {
    return '$group: group settings and switching groups';
  }

  @override
  String get pillOpens => 'opens';

  @override
  String pillMinutesLeft(int minutes) {
    return '· $minutes min';
  }

  @override
  String get pillClosed => 'closed';

  @override
  String get pillNoPoll => 'No poll';

  @override
  String get statusNoPoll => 'No poll today';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String placeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get joinWithCodeShort => 'Join with code';

  @override
  String get groupPickerTitle => 'Choose a group';

  @override
  String groupSelectorLabel(String group, String meta) {
    return '$group, $meta. Change group';
  }

  @override
  String get absentToday => 'Not joining today';

  @override
  String get absentTodayHint => 'Only for this group';

  @override
  String get absentMarked => 'Marked as not joining today.';

  @override
  String get absentCleared => 'You\'re in again.';

  @override
  String get membersRow => 'Members';

  @override
  String get placesRow => 'Places';

  @override
  String get groupSettings => 'Group settings';

  @override
  String get groupSettingsHint => 'times, office, rules';

  @override
  String get forceClosePoll => 'Close the poll now';

  @override
  String get forceClosePollHint => '“We\'re heading out!”';

  @override
  String get profileSectionHeading => 'YOUR PROFILE';

  @override
  String get edit => 'Edit';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get signOutConfirmBody =>
      'To sign back in, we\'ll email you a new code.';

  @override
  String get comingSoon => 'This is coming soon.';

  @override
  String get locationTitle => 'Where\'s the office?';

  @override
  String get locationSubtitle =>
      'Walking and driving times, weather and nearby places are calculated from this point.';

  @override
  String get locationSearchHint => 'Search for an address or building';

  @override
  String get locationUseMine => 'Use my location';

  @override
  String get locationMapLabel => 'Map: office location';

  @override
  String get locationPinned => 'Picked location';

  @override
  String get locationDragHint => 'Drag the pin to the building\'s entrance';

  @override
  String get locationNoPin => 'No location picked yet';

  @override
  String get locationNoPinHint =>
      'Search for an address or tap the map to drop a pin';

  @override
  String get locationConfirm => 'Confirm location';

  @override
  String get locationNoResults => 'No results.';

  @override
  String get locationSearchFailed =>
      'Search isn\'t working right now. You can tap the map to drop a pin.';

  @override
  String get locationUnavailable =>
      'Couldn\'t get your location. Search for an address or tap the map.';

  @override
  String get errorInvalidLocation =>
      'This location isn\'t valid. Pick another spot on the map.';

  @override
  String get permissionLocation => 'Location';

  @override
  String get permissionLocationPurpose =>
      'find your office on the map when you create a group';

  @override
  String get step1Heading => '1 · CAFETERIA OR OUTSIDE?';

  @override
  String get choiceCafeteria => 'Cafeteria';

  @override
  String get choiceOutside => 'Outside';

  @override
  String votesUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'votes',
      one: 'vote',
    );
    return '$_temp0';
  }

  @override
  String votedOf(int voted, int total) {
    return '$voted/$total';
  }

  @override
  String get votedSuffix => 'voted';

  @override
  String get you => 'You';

  @override
  String nameAndName(String first, String second) {
    return '$first and $second';
  }

  @override
  String awayNames(String names) {
    return '$names not joining';
  }

  @override
  String get awayYou => 'You\'re not joining';

  @override
  String awayYouAnd(String name) {
    return 'You and $name aren\'t joining';
  }

  @override
  String awayCount(int count) {
    return '$count not joining';
  }

  @override
  String get beforeEyebrow => 'Poll opens';

  @override
  String beforeIn(String duration, String time) {
    return 'in $duration · $time';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String durationHours(int hours) {
    return '$hours h';
  }

  @override
  String get beforeBody => 'You can vote here once it opens.';

  @override
  String get openingTitle => 'Opening the poll…';

  @override
  String get openingBody => 'It\'ll be here in a few seconds.';

  @override
  String get absentBannerTitle => 'You\'re not joining today';

  @override
  String get absentBannerBody =>
      'You\'re not counted and won\'t get reminders. You can still follow the result live here.';

  @override
  String get imIn => 'I\'m in';

  @override
  String get imInToast => 'You\'re in again. Cast your vote!';

  @override
  String get absentBlocksVote =>
      'You\'re marked as not joining today. Tap “I\'m in” to vote.';

  @override
  String get holidayEyebrow => 'Public holiday · no poll today';

  @override
  String get holidayFallbackTitle => 'Day off';

  @override
  String get notWorkdayEyebrow => 'Not a workday';

  @override
  String get nextPoll => 'Next poll';

  @override
  String nextPollAt(String date, String time) {
    return '$date, $time';
  }

  @override
  String get resultEyebrow => 'Poll closed';

  @override
  String get outcomeCafeteria => 'Cafeteria today';

  @override
  String get outcomeOutside => 'Eating out today';

  @override
  String get outcomeNoDecision => 'No decision';

  @override
  String get noVotesBody => 'Nobody voted.';

  @override
  String resultCounts(int cafeteria, int outside) {
    return 'Cafeteria $cafeteria · Outside $outside';
  }

  @override
  String get closedEarlyAllVoted => 'Everyone voted, so it closed early.';

  @override
  String get closedEarlyForced => 'An admin closed it early.';

  @override
  String get closingTitle => 'Closing the poll…';

  @override
  String get pillHoliday => 'Holiday';

  @override
  String get forceCloseTitle => 'Close the poll now?';

  @override
  String get forceCloseBody => 'Voting ends and everyone sees the result.';

  @override
  String get forceCloseConfirm => 'Close';

  @override
  String get pollClosedToast => 'Poll closed.';

  @override
  String get errorPollClosed => 'The poll has closed; your vote wasn\'t saved.';

  @override
  String get errorNotAdmin => 'Only admins can do this.';

  @override
  String get loadFailed => 'Couldn\'t load today\'s poll.';

  @override
  String get placesLoadFailed => 'Couldn\'t load the places.';

  @override
  String refreshFailed(String time) {
    return 'Couldn\'t refresh. Showing how it was at $time.';
  }

  @override
  String get devAccountsHeading => 'TEST ACCOUNTS (DEBUG)';

  @override
  String get devAddAccount => 'Add account';

  @override
  String get devForgetAccount => 'Remove from list';

  @override
  String get devAccountSwitchFailed =>
      'That account\'s session has ended, so it was removed from the list. Sign in again to add it back.';

  @override
  String get placesTitle => 'Places';

  @override
  String get placesSearchList => 'Search the list';

  @override
  String get placesFilterAll => 'All';

  @override
  String get placesFilterLongAgo => 'Not visited lately';

  @override
  String get placesFilterFavourites => 'Favorites';

  @override
  String get placesFilterNear => '≤ 5 min walk';

  @override
  String get placesSortWalk => 'Walk';

  @override
  String get placesSortLast => 'Last visit';

  @override
  String get placesSortLike => 'Stars';

  @override
  String placesSortTooltip(String label) {
    return 'Sort: $label';
  }

  @override
  String get placeOnTodaysList => 'On today\'s list';

  @override
  String get placeLikeNew => 'new';

  @override
  String placeStarsAverage(String average) {
    return '★ $average';
  }

  @override
  String get placeNeverVisited => 'never visited';

  @override
  String get placeVisitedToday => 'today';

  @override
  String get placeVisitedYesterday => 'yesterday';

  @override
  String placeDaysAgo(int days) {
    return '$days days ago';
  }

  @override
  String placeWeeksAgo(int weeks) {
    return '$weeks weeks ago';
  }

  @override
  String placesShowArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count archived places',
      one: 'Show 1 archived place',
    );
    return '$_temp0';
  }

  @override
  String get placesHideArchived => 'Hide archived';

  @override
  String get placeArchivedBadge => 'Archived';

  @override
  String get placesAdd => 'Add place';

  @override
  String get placesEmptyTitle => 'Add places to go';

  @override
  String get placesEmptyBody =>
      'Each day the poll suggests 5 places from this list. We recommend adding at least 5 before the first poll.';

  @override
  String placesStarterProgress(int count) {
    return '$count/5 added';
  }

  @override
  String get placesStarterHeading => 'NEAR YOUR OFFICE · GOOGLE';

  @override
  String get placesSearchElsewhere => 'Search for another place';

  @override
  String get placesNoMatches => 'No places match this filter.';

  @override
  String get placeAdd => 'Add';

  @override
  String get placeAdded => 'Added';

  @override
  String get placeTagFast => 'Quick';

  @override
  String get placeTagVegetarian => 'Vegetarian-friendly';

  @override
  String get placeTagTakeaway => 'Takeaway';

  @override
  String get placeTagCozy => 'Cozy';

  @override
  String get placeStatWalk => 'walk';

  @override
  String get placeStatPrice => 'price';

  @override
  String get placeStatLastVisit => 'last visit';

  @override
  String placeStatRatings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings',
      one: '1 rating',
      zero: 'no ratings',
    );
    return '$_temp0';
  }

  @override
  String get placeRecentVisits => 'RECENT VISITS';

  @override
  String get placeNoVisits => 'Not visited yet.';

  @override
  String get placeProposeToday => 'Propose for today';

  @override
  String get placeProposedToday => 'You proposed it today';

  @override
  String get placeProposalUsed => 'You used today\'s proposal';

  @override
  String placeProposedToast(String place) {
    return '$place is on today\'s list.';
  }

  @override
  String get placeDirections => 'Directions';

  @override
  String get placeEditTitle => 'Edit place';

  @override
  String get placeEditSubtitle => 'Anyone in the group can edit';

  @override
  String get placeNewTitle => 'New place';

  @override
  String get placeFieldName => 'Name';

  @override
  String get placeFieldCuisine => 'Cuisine / category';

  @override
  String get placeFieldWalk => 'Walking time';

  @override
  String get placeWalkAuto => 'Calculated from Google';

  @override
  String get placeWalkManual => 'Set by hand';

  @override
  String get placeWalkLess => 'One minute less';

  @override
  String get placeWalkMore => 'One minute more';

  @override
  String get placeFieldPrice => 'Price';

  @override
  String get placeFieldTags => 'Tags';

  @override
  String get placeFieldNote => 'Note (everyone in the group sees it)';

  @override
  String get placeLinkedToGoogle => 'Linked to Google';

  @override
  String get placeLinkedToGoogleHint =>
      'Location and travel times come from there';

  @override
  String get placeArchive => 'Archive';

  @override
  String get placeUnarchive => 'Restore';

  @override
  String get placeSave => 'Save';

  @override
  String placeArchivedToast(String place) {
    return '$place archived.';
  }

  @override
  String placeRestoredToast(String place) {
    return '$place is back on the list.';
  }

  @override
  String get placeSavedToast => 'Saved.';

  @override
  String get placesSearchTitle => 'Add place';

  @override
  String get placesSearchSubtitle => 'Search Google';

  @override
  String get placesSearchHint => 'Place or dish (e.g. köfte)';

  @override
  String placesSearchResults(String query, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results near the office for “$query”',
      one: '1 result near the office for “$query”',
    );
    return '$_temp0';
  }

  @override
  String placesSearchNone(String query) {
    return 'No results for “$query”.';
  }

  @override
  String get placesSearchFooter =>
      'Source: Google Places · times are walking from the office';

  @override
  String get placeInList => 'On the list';

  @override
  String placeAddToListLabel(String place) {
    return 'Add $place to the list';
  }

  @override
  String get placesSearchUnavailable =>
      'Google search isn\'t available right now. You can add the place by hand.';

  @override
  String get placesAddManually => 'Add by hand';

  @override
  String get placeImportFromGoogle => 'From Google';

  @override
  String get placeFactWalk => 'walk';

  @override
  String get placeFactPrice => 'price (Google)';

  @override
  String get placeFactRating => 'Google rating';

  @override
  String get placeAlsoPropose => 'Also propose for today';

  @override
  String get placeAlsoProposeHint => 'Uses your daily proposal';

  @override
  String get placeAddToList => 'Add to list';

  @override
  String placeAddedToast(String place) {
    return '$place added to the list.';
  }

  @override
  String get errorPlaceExists => 'This place is already on the list.';

  @override
  String get errorProposalUsed =>
      'You\'ve used today\'s proposal. You\'ll get a new one at the next poll.';

  @override
  String get errorAlreadyOnShortlist =>
      'This place is already on today\'s list.';

  @override
  String get settingsYouAreAdmin => 'You\'re an admin';

  @override
  String settingsAdminCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count admins',
      one: '1 admin',
    );
    return '$_temp0';
  }

  @override
  String get settingsSectionGroup => 'GROUP';

  @override
  String get settingsSectionPoll => 'POLL';

  @override
  String get settingsSectionMembers => 'MEMBERS';

  @override
  String get settingsSectionDanger => 'DANGER ZONE';

  @override
  String get settingsOfficeRow => 'Office location';

  @override
  String get settingsOfficeNotSet => 'Not set';

  @override
  String get settingsPollTimesRow => 'Poll times';

  @override
  String get settingsHolidaysRow => 'Holidays';

  @override
  String settingsHolidayExceptions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exceptions',
      one: '1 exception',
      zero: 'No exceptions',
    );
    return '$_temp0';
  }

  @override
  String get settingsBadWeatherRow => 'Bad-weather threshold';

  @override
  String settingsBadWeatherValue(String degrees) {
    return 'Rain / < $degrees°C';
  }

  @override
  String get settingsMembersRow => 'Members and invite code';

  @override
  String settingsPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get settingsDeleteGroup => 'Delete group';

  @override
  String get settingsDeleteGroupHint => 'For everyone, can\'t be undone';

  @override
  String get settingsSave => 'Save';

  @override
  String get settingsSaved => 'Saved.';

  @override
  String get settingsTimelineHeading => 'A WORKDAY';

  @override
  String get settingsTimelineOpen => 'Poll opens, everyone is notified';

  @override
  String get settingsTimelineMenu =>
      'Reminder to upload the menu if there\'s none';

  @override
  String get settingsTimelineNudge => 'Reminder to those who haven\'t voted';

  @override
  String get settingsTimelineClose => 'Poll closes, the result is announced';

  @override
  String get settingsTimelineRate => 'Rating, if you ate out';

  @override
  String settingsScheduleFootnote(String timezone) {
    return 'Time zone: $timezone. If today\'s poll has already opened, it isn\'t affected; changes apply from the next poll.';
  }

  @override
  String get settingsLoadFailed => 'Couldn\'t load the group settings.';

  @override
  String get errorInvalidGroupName => 'The group name must be 1–60 characters.';

  @override
  String get step2Heading => '2 · IF WE GO OUT, WHERE?';

  @override
  String get step2Hint =>
      'Mark every place you\'re OK with. It only counts if Outside wins.';

  @override
  String get step2Empty =>
      'No places on today\'s list yet. Propose one, or add some in Places.';

  @override
  String get superTokenAvailable => 'Super-like · 1 left';

  @override
  String get superTokenToday => 'Super-like · used today';

  @override
  String get superTokenWeek => 'Super-like · used this week';

  @override
  String get superTokenTomorrow => 'Super-like · not today';

  @override
  String get vetoTokenAvailable => 'Veto · 1 left';

  @override
  String get vetoTokenToday => 'Veto · used today';

  @override
  String get vetoTokenWeek => 'Veto · used this week';

  @override
  String get vetoTokenTomorrow => 'Veto · not today';

  @override
  String get leaderBadge => 'Leading';

  @override
  String get leadByLastVisit => 'Tied on points · not visited for longer';

  @override
  String get leadByRating => 'Tied on points · more stars on average';

  @override
  String get leadBySuperLike => 'Tied on points · has a super-like';

  @override
  String get sourceFavourite => 'Favorite';

  @override
  String get sourceRotation => 'Rotation';

  @override
  String sourceRotationAgo(String ago) {
    return 'Rotation · $ago';
  }

  @override
  String get sourceDiscovery => 'Discovery';

  @override
  String sourceProposedBy(String name) {
    return 'Proposed by $name';
  }

  @override
  String get pointsUnit => 'points';

  @override
  String get noApprovalsYet => 'No votes yet';

  @override
  String approvedByLabel(String names) {
    return 'OK with it: $names';
  }

  @override
  String get approve => 'OK';

  @override
  String approveLabel(String place) {
    return '$place: OK';
  }

  @override
  String approveUndoLabel(String place) {
    return '$place: OK, undo';
  }

  @override
  String superLabel(String place) {
    return '$place: super-like (+2)';
  }

  @override
  String superUndoLabel(String place) {
    return '$place: undo super-like';
  }

  @override
  String vetoLabel(String place) {
    return '$place: veto';
  }

  @override
  String get superBlockedVeto =>
      'You can\'t use a super-like and a veto on the same day.';

  @override
  String get superBlockedWeek =>
      'You\'ve used your super-like this week. It resets on Monday.';

  @override
  String get vetoBlockedSuper =>
      'You can\'t use a super-like and a veto on the same day. You can veto on another day.';

  @override
  String get vetoBlockedWeek =>
      'You\'ve used your veto this week. It resets on Monday.';

  @override
  String superLikedToast(String place) {
    return '$place super-liked: +2 points. That\'s your one for this week.';
  }

  @override
  String get superUndoneToast => 'Super-like taken back. You still have it.';

  @override
  String vetoTitle(String place) {
    return 'Veto $place?';
  }

  @override
  String vetoBody(String from, String to) {
    return 'Its score today drops by 2: $from → $to. It stays on the list and keeps its votes.';
  }

  @override
  String get vetoRuleWeekly =>
      'Uses your one veto this week (resets on Monday)';

  @override
  String get vetoRuleNoSuper => 'You can\'t super-like today';

  @override
  String get vetoRuleFinal => 'Can\'t be undone';

  @override
  String get vetoConfirm => 'Veto';

  @override
  String vetoedToast(String place) {
    return '$place vetoed: −2 points. You can\'t super-like today.';
  }

  @override
  String vetoChip(String names, String points) {
    return 'Veto: $names · $points';
  }

  @override
  String vetoedByYouLabel(String place) {
    return 'You vetoed $place';
  }

  @override
  String get proposeButton => 'Propose a place';

  @override
  String get proposeDaily => '· 1 a day';

  @override
  String get proposeTitle => 'Propose a place for today';

  @override
  String get proposeBody =>
      'You can propose one place a day. It goes on today\'s list and everyone can vote for it.';

  @override
  String proposeUsedNote(String place) {
    return 'You\'ve used today\'s proposal: $place. You\'ll get a new one at the next poll.';
  }

  @override
  String get proposeGroupLongAgo => 'NOT VISITED LATELY';

  @override
  String get proposeGroupOthers => 'OTHERS';

  @override
  String get proposeAction => 'Propose';

  @override
  String get proposedAction => 'Proposed';

  @override
  String proposeRowLabel(String place) {
    return 'Propose $place for today';
  }

  @override
  String get proposeSearchGoogle => 'Not on the list? Search Google';

  @override
  String get proposeNoPlaces => 'Your group has no places yet.';

  @override
  String get resultOutEyebrow => 'WE\'RE GOING OUT TODAY';

  @override
  String get resultCafEyebrow => 'CAFETERIA TODAY';

  @override
  String resultPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'points · OK for $count people',
      one: 'points · OK for 1 person',
      zero: 'points',
    );
    return '$_temp0';
  }

  @override
  String resultSuperNote(String name) {
    return 'Super-liked by $name';
  }

  @override
  String get resultSuperNoteYou => 'Super-liked by you';

  @override
  String resultPeopleNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people were OK with it',
      one: '1 person was OK with it',
    );
    return '$_temp0';
  }

  @override
  String get resultNoneTitle => 'No decision';

  @override
  String get resultNoneBody =>
      'Nobody voted today. Everyone makes their own plans.';

  @override
  String get resultNoneTokens => 'Your super-like and veto are still available';

  @override
  String get resultNoneHistory => 'Today doesn\'t count toward stats';

  @override
  String resultNoneNext(String day, String time) {
    return 'Next poll: $day $time';
  }

  @override
  String get resultCafFallbackSub =>
      'Outside won, but there was nowhere left to go';

  @override
  String get noticeForcedTitle => 'Poll closed early';

  @override
  String noticeForcedBody(String name, String time) {
    return '$name (admin) closed the poll early ($time). Votes up to then were counted.';
  }

  @override
  String noticeForcedBodyYou(String time) {
    return 'You closed the poll early ($time). Votes up to then were counted.';
  }

  @override
  String noticeTieTitle(int a, int b) {
    return 'Tie: $a–$b';
  }

  @override
  String get noticeTieBadWeather =>
      'The weather was bad, so the tie went to the cafeteria.';

  @override
  String get noticeTieGoodWeather =>
      'The weather was fine, so the tie went outside.';

  @override
  String noticePlaceTieLongest(String other) {
    return 'Tied with $other. The place not visited for the longest won.';
  }

  @override
  String noticePlaceTieRating(String other) {
    return 'Tied with $other. The place with more stars on average won.';
  }

  @override
  String noticePlaceTieSuper(String other) {
    return 'Tied with $other. The place with a super-like won.';
  }

  @override
  String noticePlaceTieRandom(String other) {
    return 'Tied with $other. No other rule broke the tie, so the place was drawn at random.';
  }

  @override
  String get noticeFallbackTitle => 'Back to the cafeteria';

  @override
  String get noticeFallbackBody =>
      'Outside won, but there was no place left on the list. When the list is empty, the cafeteria wins.';

  @override
  String get breakdownHeading => 'HOW IT WAS DECIDED';

  @override
  String get breakdownStep1 => '1 · Cafeteria or outside?';

  @override
  String get breakdownStep2 => '2 · If we go out, where?';

  @override
  String get tieBadge => 'Tie';

  @override
  String get breakdownNotCounted =>
      'Outside didn\'t win, so place votes weren\'t counted. Super-likes and vetoes used are spent for this week.';

  @override
  String get breakdownEmpty => 'There were no places on today\'s list.';

  @override
  String pointsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return '$_temp0';
  }

  @override
  String vetoByShort(String name, String points) {
    return 'veto · $name · $points';
  }

  @override
  String get winnerLabel => 'Winner';

  @override
  String directionsWithWalk(String duration) {
    return 'Directions · $duration';
  }

  @override
  String get enjoyMeal => 'Enjoy your meal!';

  @override
  String step1BarLabel(int caf, int out) {
    return 'Cafeteria $caf, Outside $out';
  }

  @override
  String get errorCandidateUnavailable =>
      'This place is no longer on today\'s list.';

  @override
  String get errorSuperUsedWeek =>
      'You\'ve used your super-like this week. It resets on Monday.';

  @override
  String get errorVetoUsedWeek =>
      'You\'ve used your veto this week. It resets on Monday.';

  @override
  String get errorSuperVetoSameDay =>
      'You can\'t use a super-like and a veto on the same day.';

  @override
  String get errorLastPlace => 'The last place left can\'t be vetoed.';

  @override
  String get weatherNoon => '12:00';

  @override
  String get weatherNow => 'Now';

  @override
  String weatherTitle(String time, int temp) {
    return '$time · $temp°';
  }

  @override
  String weatherFeels(int temp) {
    return 'feels like $temp°';
  }

  @override
  String weatherPrecip(String mm) {
    return '$mm mm/h';
  }

  @override
  String get weatherBadBadge => 'Bad weather';

  @override
  String weatherBadRule(int minutes) {
    return 'Ties go to the cafeteria · max $minutes min walk';
  }

  @override
  String get weatherClear => 'Clear';

  @override
  String get weatherMainlyClear => 'Mostly clear';

  @override
  String get weatherPartlyCloudy => 'Partly cloudy';

  @override
  String get weatherOvercast => 'Overcast';

  @override
  String get weatherFog => 'Foggy';

  @override
  String get weatherDrizzle => 'Drizzle';

  @override
  String get weatherRain => 'Rainy';

  @override
  String get weatherSnow => 'Snowy';

  @override
  String get weatherShowers => 'Showers';

  @override
  String get weatherThunder => 'Thunderstorms';

  @override
  String get notifSettingsTitle => 'Notifications';

  @override
  String get notifSettingsSub => 'For all your groups';

  @override
  String get notifSection => 'NOTIFICATIONS';

  @override
  String get notifPollOpen => 'Poll opens';

  @override
  String get notifPollOpenHint => 'At each group\'s opening time';

  @override
  String get notifMenuReminder => 'Menu reminder';

  @override
  String get notifMenuReminderHint => 'If no menu has been added yet';

  @override
  String get notifVoteNudge => 'Remind me if I haven\'t voted';

  @override
  String get notifVoteNudgeHint => 'Before the poll closes';

  @override
  String get notifResult => 'Result';

  @override
  String get notifResultHint => 'When the poll closes';

  @override
  String get notifFoot => 'No notifications on days you\'re not joining.';

  @override
  String get notifBlockedTitle => 'Notifications are off';

  @override
  String get notifBlockedBody =>
      'Your phone isn\'t showing Lunchly notifications. Turn them on to get poll and decision alerts.';

  @override
  String get notifBlockedAction => 'Turn on';

  @override
  String get notifPhoneSection => 'PHONE';

  @override
  String get menuCardTitle => 'Cafeteria menu';

  @override
  String menuCardBy(String name, String time) {
    return 'Added by $name · $time';
  }

  @override
  String get menuJustNow => 'just now';

  @override
  String get menuChange => 'Change menu';

  @override
  String get menuEmptyTitle => 'No menu yet';

  @override
  String get menuEmptyBody =>
      'Share a screenshot of the cafeteria\'s Instagram story and Lunchly will pull out the menu.';

  @override
  String get menuAdd => 'Add menu';

  @override
  String get menuCatSoup => 'SOUP';

  @override
  String get menuCatMain => 'MAIN';

  @override
  String get menuCatSide => 'SIDE';

  @override
  String get menuCatDessert => 'DESSERT';

  @override
  String get menuCatOther => 'OTHER';

  @override
  String get menuAddSoup => 'Add soup';

  @override
  String get menuAddMain => 'Add main';

  @override
  String get menuAddSide => 'Add side';

  @override
  String get menuAddDessert => 'Add dessert';

  @override
  String get menuAddOther => 'Add other';

  @override
  String get menuSourceTitle => 'Add today\'s menu';

  @override
  String get menuSourceBody =>
      'The cafeteria posts the menu in its Instagram stories. Give us the screenshots and Lunchly does the rest.';

  @override
  String get menuHowTo1 => 'Open the cafeteria\'s stories on Instagram';

  @override
  String get menuHowTo2 =>
      'Screenshot every story that shows the menu (main course, desserts…)';

  @override
  String get menuHowTo3 => 'Pick the screenshots here';

  @override
  String get menuHowTo3Share => 'Pick them here, or Share → Lunchly';

  @override
  String get menuShareUnusable =>
      'We couldn\'t open the shared image. Share a PNG, JPG or WebP screenshot under 10 MB.';

  @override
  String get menuPickGallery => 'Pick screenshots';

  @override
  String menuPickLimit(int max) {
    return 'Up to $max images at a time';
  }

  @override
  String get menuManual => 'Type it in';

  @override
  String get menuClose => 'Close';

  @override
  String get menuFlowAddTitle => 'Add menu';

  @override
  String get menuFlowReadingTitle => 'Reading menu';

  @override
  String get menuFlowAddingTitle => 'Adding a story';

  @override
  String get menuFlowReviewTitle => 'Check and publish';

  @override
  String get menuFlowManualTitle => 'Type the menu';

  @override
  String get menuFlowFailedTitle => 'Couldn\'t read menu';

  @override
  String get menuIntakeTitle => 'Is this today\'s menu?';

  @override
  String get menuIntakeTitleMany => 'Is this today\'s menu?';

  @override
  String get menuIntakeBody =>
      'We read the dishes and list them in Turkish and English. If the menu spans several stories, add them all; each dish is listed once. You check before publishing.';

  @override
  String menuShotsLabel(int count, int max) {
    return 'SCREENSHOTS · $count/$max';
  }

  @override
  String get menuShotAdd => 'Add';

  @override
  String get menuShotAddLabel => 'Add a screenshot';

  @override
  String menuShotRemove(int n) {
    return 'Remove image $n';
  }

  @override
  String menuShotZoom(int n) {
    return 'Enlarge image $n';
  }

  @override
  String menuShotsFull(int max) {
    return 'You can add up to $max images';
  }

  @override
  String menuSharedAdded(int count, int max) {
    return 'Shared image added to this menu · $count/$max';
  }

  @override
  String get menuForGroup => 'FOR WHICH GROUP?';

  @override
  String get menuGroupHasMenuAdd => 'Has a menu · new dishes are added';

  @override
  String get menuGroupNoMenu => 'No menu for today yet';

  @override
  String get menuReplaceWarnTitle => 'Will be added to today\'s menu';

  @override
  String menuReplaceWarnBody(String name, String time, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return '$name added it at $time with $_temp0. New dishes are added to it and repeats are skipped. You can still replace the whole menu when publishing.';
  }

  @override
  String get menuRead => 'Read menu';

  @override
  String menuReadMany(int count) {
    return 'Read $count images';
  }

  @override
  String menuImageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: '1 image',
    );
    return '$_temp0';
  }

  @override
  String get menuStageUploaded => 'Image uploaded';

  @override
  String menuStageUploadedMany(int count) {
    return '$count images uploaded';
  }

  @override
  String get menuStageReading => 'Reading the dishes';

  @override
  String get menuStageReadingMany => 'Reading the dishes, skipping repeats';

  @override
  String get menuStageUploadedNew => 'New image uploaded';

  @override
  String get menuStageAdding => 'Adding to the list';

  @override
  String get menuStageTranslating => 'Translating to English';

  @override
  String get menuReadingNote => 'Usually takes 5–10 seconds.';

  @override
  String get menuNotFoundTitle => 'No menu found in this image';

  @override
  String get menuNotFoundBody =>
      'The image may be blurry, or the menu may be cut off. Try a new screenshot that shows the whole story.';

  @override
  String get menuReadErrorTitle => 'Couldn\'t read the menu right now';

  @override
  String get menuReadErrorBody =>
      'The connection or the reading service didn\'t respond. Try again in a bit, or type the menu in.';

  @override
  String get menuReadLimitBody =>
      'You\'ve read a lot of menus today. Try again tomorrow, or type the menu in.';

  @override
  String get menuImagesTooLarge =>
      'The images are too large in total. Try again with fewer images, or type the menu in.';

  @override
  String get menuPickOther => 'Pick another image';

  @override
  String menuFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes found',
      one: '1 dish found',
    );
    return '$_temp0';
  }

  @override
  String menuFoundMany(int dishes, int images) {
    String _temp0 = intl.Intl.pluralLogic(
      dishes,
      locale: localeName,
      other: '$dishes dishes',
      one: '1 dish',
    );
    String _temp1 = intl.Intl.pluralLogic(
      images,
      locale: localeName,
      other: '$images images',
      one: '1 image',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String menuAddShot(int count, int max) {
    return 'Add another story (desserts, sides…) · $count/$max';
  }

  @override
  String menuAddedNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return 'Added $_temp0 from the new image.';
  }

  @override
  String menuAddedSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count were',
      one: '1 was',
    );
    return '$_temp0 already on the list and skipped.';
  }

  @override
  String get menuAddedNone =>
      'Every dish in the new image is already on the list.';

  @override
  String get menuFresh => 'NEW';

  @override
  String get menuReviewHint =>
      'Fix anything read wrong. English names were translated automatically.';

  @override
  String menuUnsureCount(int count) {
    return 'Not sure about $count';
  }

  @override
  String get menuManualHint =>
      'Add dishes by category. Empty English names are translated when you publish.';

  @override
  String get menuNameTrHint => 'Turkish name';

  @override
  String get menuNameEnHint => 'English name (optional)';

  @override
  String get menuUnsureItem => 'Unclear in the image, please check';

  @override
  String get menuItemOk => 'Correct';

  @override
  String menuItemDelete(String name) {
    return 'Delete $name';
  }

  @override
  String get menuEmptyRow => 'Empty row';

  @override
  String get menuPublish => 'Publish menu';

  @override
  String get menuPublishNote =>
      'This group\'s menu reminder won\'t be sent today';

  @override
  String get menuAddToMenu => 'Add to menu';

  @override
  String get menuAddNote => 'Added to the current menu; repeats are skipped';

  @override
  String get menuAddSheetTitle => 'Add to today\'s menu?';

  @override
  String get menuAddSheetNew => 'TO ADD';

  @override
  String menuAddSheetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return '+$_temp0';
  }

  @override
  String menuAddSheetTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return 'The menu will have $_temp0.';
  }

  @override
  String menuAddSheetSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes are',
      one: '1 dish is',
    );
    return '$_temp0 already on it and will be skipped.';
  }

  @override
  String menuReplaceAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return 'Replace all ($_temp0)';
  }

  @override
  String get menuReplaceCurrent => 'CURRENT';

  @override
  String menuDishCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return '$_temp0';
  }

  @override
  String get menuReplaceYou => 'You · just now';

  @override
  String get menuReplaceBody =>
      'No notification goes out; the menu card just updates.';

  @override
  String get menuPublishedTitle => 'Menu published';

  @override
  String menuPublishedBody(String group) {
    return 'Today\'s menu for $group is ready. Thanks, the team owes you one.';
  }

  @override
  String get menuUpdatedTitle => 'Menu updated';

  @override
  String menuUpdatedBody(String group, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return 'Added $_temp0 to $group\'s menu. Thanks, the team owes you one.';
  }

  @override
  String menuCardByTwo(String first, String second, String time) {
    return 'Added by $first and $second · $time';
  }

  @override
  String get menuBackToToday => 'Back to Today';

  @override
  String get errorMenuReadLimit =>
      'You\'ve read a lot of menus today. Try again tomorrow.';

  @override
  String get errorMenuItemsRequired => 'Add at least one dish.';

  @override
  String get errorTooManyImages => 'You can add up to 4 images.';

  @override
  String get membersTitle => 'Members';

  @override
  String get membersShare => 'Share';

  @override
  String membersHeader(int count, int admins) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count MEMBERS',
      one: '1 MEMBER',
    );
    String _temp1 = intl.Intl.pluralLogic(
      admins,
      locale: localeName,
      other: '$admins ADMINS',
      one: '1 ADMIN',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get membersLimit => 'up to 50';

  @override
  String membersYou(String name) {
    return '$name (you)';
  }

  @override
  String membersJoined(String date) {
    return 'Joined $date';
  }

  @override
  String membersRowAdmin(String name) {
    return '$name, admin';
  }

  @override
  String get membersSelfHint =>
      'You can\'t change your own role here; use “Leave group”.';

  @override
  String get membersMakeAdmin => 'Make admin';

  @override
  String get membersDropAdmin => 'Remove as admin';

  @override
  String get membersRemove => 'Remove from group';

  @override
  String get membersRemoveFoot =>
      'Removed people can rejoin with the invite code. To keep them out, get a new code.';

  @override
  String membersRemoveTitle(String name) {
    return 'Remove $name from the group?';
  }

  @override
  String get membersRemoveBody =>
      'Their votes in today\'s open poll are removed. Past days stay as they were.';

  @override
  String get membersRemoveConfirm => 'Remove';

  @override
  String membersRemoved(String name) {
    return '$name was removed from the group.';
  }

  @override
  String membersNowAdmin(String name) {
    return '$name is now an admin.';
  }

  @override
  String membersNowMember(String name) {
    return '$name is now a member.';
  }

  @override
  String get membersRegen => 'Get a new invite code';

  @override
  String get membersRegenTitle => 'Get a new invite code?';

  @override
  String get membersRegenBody =>
      'The old code stops working. Current members aren\'t affected.';

  @override
  String get membersRegenConfirm => 'Get new code';

  @override
  String get membersRegenDone => 'New invite code is ready.';

  @override
  String get leaveHeirTitle => 'Pick an admin before you leave';

  @override
  String get leaveHeirBody =>
      'You\'re the group\'s only admin. Make someone else admin so the group can carry on.';

  @override
  String leaveHeirCta(String name) {
    return 'Make $name admin and leave';
  }

  @override
  String get leaveHeirPickFirst => 'Pick an admin first';

  @override
  String get leaveOrDelete => 'Or delete the group for everyone';

  @override
  String deleteGroupTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String deleteGroupMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members are',
      one: '1 member is',
    );
    return '$_temp0 removed from the group';
  }

  @override
  String get deleteGroupData =>
      'Places, poll history and all menus are deleted';

  @override
  String get deleteGroupIrreversible => 'This can\'t be undone';

  @override
  String get deleteGroupTypeName => 'Type the group\'s name to confirm';

  @override
  String get deleteGroupConfirm => 'Delete group permanently';

  @override
  String get groupDeleted => 'Group deleted.';

  @override
  String get errorMemberNotFound => 'This person isn\'t in the group anymore.';

  @override
  String get historyTitle => 'History';

  @override
  String get historyFilterAll => 'All';

  @override
  String get historyFilterMine => 'My super-like won';

  @override
  String get historyThisWeek => 'THIS WEEK';

  @override
  String historyLastWeek(String range) {
    return 'LAST WEEK · $range';
  }

  @override
  String get historyNoDecisionTitle => 'No decision';

  @override
  String historyMetaOutside(int out, int caf) {
    return 'Outside $out–$caf';
  }

  @override
  String historyMetaCafeteria(int caf, int out) {
    return 'Cafeteria $caf–$out';
  }

  @override
  String get historyMetaBadWeather => 'bad weather';

  @override
  String get historyMetaForced => 'closed early';

  @override
  String get historyMetaTieLastVisit => 'tie: longest since last visit';

  @override
  String get historyMetaTieRating => 'tie: star rating';

  @override
  String get historyMetaTieSuper => 'tie: super-like';

  @override
  String get historyMetaTieRandom => 'tie: random draw';

  @override
  String get historyMetaFallback => 'Outside won, no place left → cafeteria';

  @override
  String get historyMetaNoVotes => 'Nobody voted';

  @override
  String get historyHolidayTitle => 'Public holiday';

  @override
  String get historyClosedTitle => 'Office closed';

  @override
  String get historyMetaSkipped => 'No poll';

  @override
  String get historySkippedToast => 'Day off: no poll was held.';

  @override
  String get historyMySuperWon => 'Your super-like won';

  @override
  String get historyNoMatch => 'No days match this filter.';

  @override
  String get historyEmptyTitle => 'No history yet';

  @override
  String get historyEmptyBody =>
      'Results show up here once the first poll closes.';

  @override
  String get historyLoadMore => 'Older days';

  @override
  String get historyStep1Heading => 'STEP 1 · CAFETERIA OR OUT';

  @override
  String get historyStep2Heading => 'STEP 2 · SCORES';

  @override
  String get historyNoStep2 =>
      'Outside didn\'t win, so place votes didn\'t count.';

  @override
  String historyVetoNote(String name) {
    return 'veto · $name';
  }

  @override
  String historyWeather(int temp, String condition) {
    return 'Lunchtime weather: $temp°, $condition';
  }

  @override
  String get historyRatingTitle => 'Ratings';

  @override
  String historyRatingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people rated',
      one: '1 person rated',
    );
    return '$_temp0';
  }

  @override
  String get historyRatingNone => 'No ratings yet';

  @override
  String historyMenuLine(String items) {
    return 'Cafeteria menu: $items';
  }

  @override
  String get historyDetailError => 'Couldn\'t load this day\'s details.';

  @override
  String get scheduleHeading => 'POLL TIMES';

  @override
  String scheduleChipOpen(String duration) {
    return 'Open · $duration left';
  }

  @override
  String scheduleChipOpensIn(String duration) {
    return 'Opens in $duration';
  }

  @override
  String get scheduleChipOpening => 'Opening…';

  @override
  String get scheduleChipClosed => 'Closed';

  @override
  String get scheduleOpensLabel => 'OPENS';

  @override
  String get scheduleOpenedLabel => 'OPENED';

  @override
  String get scheduleClosesLabel => 'CLOSES';

  @override
  String get scheduleClosedLabel => 'CLOSED';

  @override
  String scheduleProgressLabel(String open, String close) {
    return 'Poll times: $open–$close';
  }

  @override
  String get scheduleLineBefore => 'You\'ll get a notification when it opens';

  @override
  String get scheduleLineNotVoted => 'You haven\'t voted yet';

  @override
  String get scheduleLineVoted => 'You can change your votes until it closes';

  @override
  String get scheduleLineAbsent =>
      'You\'re not joining today; you can follow the result live';

  @override
  String get scheduleLineClosed => 'Today\'s poll is over';

  @override
  String get scheduleNoPoll => 'No poll today.';

  @override
  String scheduleNoPollHoliday(String name) {
    return 'Public holiday: $name.';
  }

  @override
  String get scheduleUpcomingHeading => 'NEXT POLLS';

  @override
  String get scheduleTomorrow => 'Tomorrow';

  @override
  String get scheduleFootnote => 'No poll on public holidays.';

  @override
  String get scheduleEdit => 'Edit times';

  @override
  String get ratingEyebrow => 'HOW WAS LUNCH?';

  @override
  String ratingQuestion(String place) {
    return 'How was $place?';
  }

  @override
  String get ratingNotWent => 'I didn\'t go';

  @override
  String get ratingStar1 => 'Bad';

  @override
  String get ratingStar2 => 'Okay';

  @override
  String get ratingStar3 => 'Good';

  @override
  String get ratingStar4 => 'Very good';

  @override
  String get ratingStar5 => 'Great';

  @override
  String ratingStarButton(int count, String label) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stars',
      one: '1 star',
    );
    return '$_temp0, $label';
  }

  @override
  String get ratingLater => 'Later';

  @override
  String get ratingSheetLabel => 'Rate lunch';

  @override
  String ratingSaved(String place) {
    return '$place · saved';
  }

  @override
  String get ratingReasonsTitle => 'What could be better?';

  @override
  String get ratingReasonsHint =>
      'Optional. The group sees an anonymous summary, never who said what.';

  @override
  String get ratingReasonSlow => 'Slow service';

  @override
  String get ratingReasonTaste => 'Not tasty';

  @override
  String get ratingReasonPortion => 'Small portions';

  @override
  String get ratingReasonPrice => 'Expensive';

  @override
  String get ratingReasonCrowded => 'Too crowded';

  @override
  String get ratingReasonClean => 'Not clean';

  @override
  String get ratingReasonParking => 'Not enough parking';

  @override
  String get ratingNoteHint => 'Add a note (optional)';

  @override
  String get ratingSend => 'Send';

  @override
  String get ratingSkip => 'Skip';

  @override
  String get ratingDoneUpTitle => 'Thanks!';

  @override
  String ratingDoneUpBody(String place) {
    return 'Your rating affects how $place ranks and how ties are broken.';
  }

  @override
  String get ratingDoneDownTitle => 'Noted';

  @override
  String get ratingDoneDownBody =>
      'This place will come up on the daily list less often for a while. You can always change your mind.';

  @override
  String get ratingDoneNotWentTitle => 'Got it';

  @override
  String get ratingDoneNotWentBody =>
      'You didn\'t go today, so there\'s nothing to rate. See you at the next poll.';

  @override
  String get ratingGroupVotes => 'Group ratings · so far';

  @override
  String ratingVotedOf(int voted, int going) {
    return '$voted/$going rated';
  }

  @override
  String ratingAverageLabel(String average, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Average $average stars, $count ratings',
      one: 'Average $average stars, 1 rating',
    );
    return '$_temp0';
  }

  @override
  String ratingDistRow(int stars, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      stars,
      locale: localeName,
      other: '$stars stars',
      one: '1 star',
    );
    return '$_temp0: $count';
  }

  @override
  String ratingPlaceScore(String place) {
    return '$place · all ratings';
  }

  @override
  String get ratingOk => 'OK';

  @override
  String get ratingChangeMine => 'Change my rating';

  @override
  String get ratingChange => 'Change';

  @override
  String ratingCardMine(String place, String label) {
    return 'You rated $place “$label”';
  }

  @override
  String get ratingCardNotWent => 'You didn\'t go today';

  @override
  String get notifRating => 'After-lunch rating';

  @override
  String get notifRatingHint => 'On days out, in the afternoon';

  @override
  String get errorNotRateable => 'This day can\'t be rated.';

  @override
  String historyReasons(String reasons) {
    return 'Reasons: $reasons';
  }

  @override
  String get profileSaved => 'Your profile was updated.';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get editProfileHint => 'This name and photo show in all your groups.';

  @override
  String get weatherSettingsIntro =>
      'On bad-weather days a tie goes to the cafeteria and only nearby places make the list. A day counts as bad weather when the lunchtime forecast crosses one of these thresholds.';

  @override
  String get weatherSettingsCold => 'Cold';

  @override
  String get weatherSettingsColdHint => 'Feels-like below this';

  @override
  String get weatherSettingsHot => 'Hot';

  @override
  String get weatherSettingsHotHint => 'Feels-like above this';

  @override
  String get weatherSettingsRain => 'Rain';

  @override
  String get weatherSettingsRainHint => 'At least this much per hour';

  @override
  String weatherSettingsRainValue(String mm) {
    return '$mm mm';
  }

  @override
  String get weatherSettingsWalk => 'Walking limit';

  @override
  String get weatherSettingsWalkHint => 'At most, in bad weather';

  @override
  String weatherSettingsWalkValue(int minutes) {
    return '$minutes min';
  }

  @override
  String weatherSettingsLower(String label) {
    return 'Lower $label';
  }

  @override
  String weatherSettingsRaise(String label) {
    return 'Raise $label';
  }

  @override
  String get weatherSettingsFootnote =>
      'Snow always counts as bad weather. Changes apply from the next weather check.';

  @override
  String get holidaysIntro =>
      'On public holidays the poll doesn\'t open. If your office works that day you can open it, or add an extra day the office is closed.';

  @override
  String get holidaysUpcoming => 'UPCOMING HOLIDAYS';

  @override
  String get holidaysNone =>
      'No holidays fall on your poll days in the next 12 months.';

  @override
  String holidaysMetaOpen(String dates) {
    return '$dates · poll will open';
  }

  @override
  String holidaysMetaSkipped(String dates) {
    return '$dates · no poll';
  }

  @override
  String holidaysMetaClosed(String dates) {
    return '$dates · closed for the group';
  }

  @override
  String get holidaysClosedDefault => 'Office closed';

  @override
  String holidaysOpenPoll(String name) {
    return 'Open the poll on $name';
  }

  @override
  String holidaysRemove(String name) {
    return 'Remove $name';
  }

  @override
  String get holidaysSwitchHint =>
      'With the switch on, the poll opens that day as usual.';

  @override
  String get holidaysAddClosed => 'Add a day the office is closed';

  @override
  String get holidaysPickDate => 'Day the office is closed';

  @override
  String get holidaysNoteLabel => 'Why is it closed?';

  @override
  String get holidaysNoteHint => 'e.g. Office move (optional)';

  @override
  String get holidaysOpened => 'The poll will open that day.';

  @override
  String get holidaysSkipped => 'No poll that day.';

  @override
  String get holidaysRemoved => 'Removed. The poll opens that day.';

  @override
  String get holidaysClosedAdded => 'Added. No poll that day for this group.';

  @override
  String get errorDateInPast => 'You can\'t pick a day in the past.';

  @override
  String get errorWeatherSettings => 'These values aren\'t valid.';

  @override
  String get placeStatDrive => 'drive';

  @override
  String get placeFieldDrive => 'Driving time';

  @override
  String get placeDriveLess => 'One minute less by car';

  @override
  String get placeDriveMore => 'One minute more by car';

  @override
  String get placeFieldTravelMode => 'Getting there';

  @override
  String get placeTravelAuto => 'Automatic';

  @override
  String get placeTravelWalk => 'On foot';

  @override
  String get placeTravelDrive => 'By car';

  @override
  String get placeTravelAutoHint =>
      'By car when it\'s beyond the walking limit.';

  @override
  String get placeTravelWalkHint =>
      'Always on foot, even if it\'s far (e.g. no parking).';

  @override
  String get placeTravelDriveHint => 'Always by car, even if it\'s close.';

  @override
  String get placeFactDrive => 'drive';

  @override
  String get travelByCar => 'By car';

  @override
  String travelDriveMinutes(int minutes) {
    return '$minutes min drive';
  }

  @override
  String get settingsTravelRow => 'Getting there';

  @override
  String settingsTravelValue(int walk, int drive) {
    return '$walk min walk · $drive min drive';
  }

  @override
  String get travelSettingsIntro =>
      'Places within the walking limit are reached on foot, farther ones by car. Any place can be set to always walk or always drive from its edit screen.';

  @override
  String get travelSettingsWalk => 'Walking limit';

  @override
  String get travelSettingsWalkHint => 'Farther than this, go by car';

  @override
  String get travelSettingsDrive => 'Driving limit';

  @override
  String get travelSettingsDriveHint => 'At most, to make the list';

  @override
  String get travelSettingsFootnote =>
      'Places beyond the driving limit don\'t join the list on their own, but can still be proposed. Bad weather only limits places you walk to (Bad-weather threshold); places you drive to stay on the list.';

  @override
  String get errorTravelSettings => 'These values aren\'t valid.';

  @override
  String get refreshing => 'Refreshing';

  @override
  String get offlineLabel => 'Offline ·';

  @override
  String offlinePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes will be sent when you\'re back online',
      one: '1 change will be sent when you\'re back online',
      zero: 'Showing the last known state',
    );
    return '$_temp0';
  }

  @override
  String get notSynced => 'Not synced';

  @override
  String pillLastSync(String time) {
    return '· updated $time';
  }

  @override
  String get offlineNeedsConnection =>
      'You\'re offline. This needs a connection.';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountHint => 'Your profile and votes are deleted';

  @override
  String get deleteAccountHandOverTitle => 'Hand over admin first';

  @override
  String get deleteAccountHandOverBody =>
      'You\'re the only admin of these groups. Before you delete your account, pick a new admin for each one or delete the group.';

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountPersonal =>
      'Your profile, photo, votes and ratings are deleted';

  @override
  String get deleteAccountShared =>
      'You leave all your groups; their history and the places and menus you added stay';

  @override
  String deleteAccountSoloGroups(String names) {
    return 'Groups you\'re alone in are deleted too: $names';
  }

  @override
  String get deleteAccountWord => 'DELETE';

  @override
  String deleteAccountTypeWord(String word) {
    return 'Type $word to confirm';
  }

  @override
  String get deleteAccountConfirm => 'Delete my account permanently';

  @override
  String get errorAccountLastAdmin =>
      'Before deleting your account, pick a new admin for the groups you\'re the only admin of.';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get support => 'Support';

  @override
  String get feedbackRow => 'Send feedback';

  @override
  String get feedbackRowHint => 'A bug, an idea or anything on your mind';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get feedbackIntro =>
      'You’re using a test version of Lunchly. Tell us anything that tripped you up, felt odd or could be better. Small things help too.';

  @override
  String get feedbackKindHeading => 'WHAT’S IT ABOUT?';

  @override
  String get feedbackKindBug => 'Bug';

  @override
  String get feedbackKindIdea => 'Idea';

  @override
  String get feedbackKindOther => 'Other';

  @override
  String get feedbackMessageHeading => 'TELL US';

  @override
  String get feedbackHintBug =>
      'What did you do, what did you expect, what happened?';

  @override
  String get feedbackHintIdea => 'What would you like, and how?';

  @override
  String get feedbackHintOther => 'Write what’s on your mind.';

  @override
  String get feedbackScreenshotHeading => 'SCREENSHOT · OPTIONAL';

  @override
  String get feedbackCapturePrevious => 'Use previous screen';

  @override
  String get feedbackPickGallery => 'Choose from gallery';

  @override
  String get feedbackShotPrevious => 'Previous screen';

  @override
  String get feedbackShotGallery => 'From gallery';

  @override
  String feedbackMarks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marks added',
      one: '1 mark added',
      zero: 'No marks',
    );
    return '$_temp0';
  }

  @override
  String get feedbackEditMarks => 'Edit marks';

  @override
  String get feedbackRemoveShot => 'Remove screenshot';

  @override
  String get feedbackSentWith => 'Sent along with it';

  @override
  String get feedbackInfoName => 'Name';

  @override
  String get feedbackInfoGroup => 'Group';

  @override
  String get feedbackInfoVersion => 'Version';

  @override
  String get feedbackInfoDevice => 'Device';

  @override
  String get feedbackSend => 'Send';

  @override
  String get feedbackNeedText => 'Write a few words first.';

  @override
  String get feedbackOffline =>
      'Couldn’t send. Check your internet connection and try again. What you wrote is still here.';

  @override
  String get feedbackThanksTitle => 'Thank you!';

  @override
  String get feedbackThanksBody =>
      'Your feedback reached the developer. Every one gets read.';

  @override
  String get feedbackBackToToday => 'Back to Today';

  @override
  String get feedbackAnother => 'Write another';

  @override
  String get feedbackDiscardTitle => 'Discard this feedback?';

  @override
  String get feedbackDiscardBody =>
      'What you wrote and the attached image will be lost.';

  @override
  String get feedbackDiscard => 'Discard';

  @override
  String get feedbackAnnotateTitle => 'Mark the problem';

  @override
  String get feedbackAnnotateDone => 'Done';

  @override
  String get feedbackUndoStroke => 'Undo last stroke';

  @override
  String get feedbackPenOrange => 'Orange pen';

  @override
  String get feedbackPenYellow => 'Yellow highlighter';

  @override
  String get feedbackPenWhite => 'White pen';

  @override
  String get feedbackPenBlack => 'Black pen';

  @override
  String get errorFeedbackRateLimited =>
      'You’ve sent a lot of feedback today. Try again tomorrow.';

  @override
  String get peopleOpenHint => 'See who voted';

  @override
  String get peopleEyebrow => 'TODAY';

  @override
  String get peopleTitle => 'Who\'s in?';

  @override
  String peopleSummary(int voted, int waiting, int away) {
    return '$voted voted · $waiting waiting · $away not joining';
  }

  @override
  String peopleVotedHeading(int count) {
    return 'VOTED · $count';
  }

  @override
  String peopleWaitingHeading(int count) {
    return 'NOT VOTED YET · $count';
  }

  @override
  String peopleAwayHeading(int count) {
    return 'NOT JOINING TODAY · $count';
  }

  @override
  String get peopleWaiting => 'Waiting';

  @override
  String get peopleYouWaiting => 'You haven\'t voted';

  @override
  String get peopleFootOpen =>
      'Votes are visible to the group. They can change until the poll closes.';

  @override
  String get peopleFootClosed =>
      'The poll is closed; these are the final votes.';

  @override
  String get nudgeButton => 'Nudge everyone waiting';

  @override
  String nudgeHintOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people get',
      one: '1 person gets',
    );
    return '$_temp0 a notification in your name. Once per poll.';
  }

  @override
  String nudgeHintLater(int minutes, String time) {
    return 'Opens in the poll\'s last $minutes minutes · $time. Once per poll.';
  }

  @override
  String nudgeNotYet(int minutes) {
    return 'Nudging opens in the poll\'s last $minutes minutes.';
  }

  @override
  String nudgeSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notified $count people.',
      one: 'Notified 1 person.',
    );
    return '$_temp0';
  }

  @override
  String nudgedByMe(String time) {
    return 'You nudged everyone waiting · $time';
  }

  @override
  String nudgedBy(String name, String time) {
    return '$name nudged everyone waiting · $time';
  }

  @override
  String get tourSkip => 'Skip';

  @override
  String get tourLater => 'Later';

  @override
  String get tourMoreNews => 'Other updates';

  @override
  String tourPage(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String get tourArtCarSeats =>
      'Car from above: the driver and two passengers seated, two seats free';

  @override
  String get tourArtCarProfile => 'Car in your profile: 5 seats picked';

  @override
  String get tourArtDriver => 'DRIVER';

  @override
  String get tourArtDriverSince => 'Hasn\'t driven for 9 days';

  @override
  String get tourArtFreeSeats => 'FREE SEATS';

  @override
  String get tourArtTapToSit => 'Tap to sit';

  @override
  String get tourArtProfile => 'Profile';

  @override
  String get tourArtCar => 'Car';

  @override
  String get tourArtNoCar => 'None';

  @override
  String get tourArtSeatsHint =>
      'Seats including the driver · counts in all your groups';

  @override
  String get carsOffTipTitle => 'You\'re driving today';

  @override
  String get carsOffTipBody =>
      'Lunchly can pick who drives, in turn, and everyone picks a seat.';

  @override
  String get carsOffTipOpen => 'Turn on in Transport';

  @override
  String get carsOffTipDismiss => 'Don\'t show again';

  @override
  String get placesImportSection => 'FROM YOUR OTHER GROUPS';

  @override
  String placesImportMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count not in this list',
      one: '1 not in this list',
      zero: 'all already in this list',
    );
    return '$_temp0';
  }

  @override
  String get placesImportPick => 'Choose';

  @override
  String placesImportPickLabel(String group) {
    return 'Choose places from $group';
  }

  @override
  String get placesImportTitle => 'Add from another group';

  @override
  String placesImportSubtitle(String group) {
    return 'To $group';
  }

  @override
  String get placesImportSourcesLabel => 'Source group';

  @override
  String get placesImportSameOfficeTitle => 'Same office';

  @override
  String get placesImportSameOfficeBody =>
      'Walking and driving times are copied as they are.';

  @override
  String placesImportFarOfficeTitle(String distance) {
    return 'This group’s office is $distance away';
  }

  @override
  String get placesImportOtherOfficeTitle => 'Times will be worked out again';

  @override
  String get placesImportFarOfficeBody =>
      'Walking and driving times are worked out again from this group’s office.';

  @override
  String placesImportSelected(int selected, int total) {
    return '$selected of $total selected';
  }

  @override
  String get placesImportSelectAll => 'Select all';

  @override
  String get placesImportSelectNone => 'Select none';

  @override
  String get placesImportInList => 'In list';

  @override
  String get placesImportManual => 'added by hand';

  @override
  String get placesImportFootnote =>
      'Notes, ratings and visit history aren’t copied. Archived places aren’t listed.';

  @override
  String placesImportCta(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count places',
      one: 'Add 1 place',
    );
    return '$_temp0';
  }

  @override
  String get placesImportChooseCta => 'Choose places';

  @override
  String get placesImportChooseFirst => 'Choose at least one place first.';

  @override
  String placesImportAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places added.',
      one: '1 place added.',
    );
    return '$_temp0';
  }

  @override
  String placesImportSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count were already in the list.',
      one: '1 was already in the list.',
    );
    return '$_temp0';
  }

  @override
  String get placesImportNothingNew =>
      'The places you chose are already in the list.';

  @override
  String get placesAddChoiceSearch => 'Search Google';

  @override
  String get placesAddChoiceSearchBody => 'Find a new place near your office';

  @override
  String get placesAddChoiceImport => 'Take from your other groups';

  @override
  String get placesAddChoiceImportBody =>
      'Copy places from your other groups into this list';

  @override
  String get placeBadgeNew => 'New';

  @override
  String get placeTravelPending => 'Working out times…';

  @override
  String get errorInvalidImport => 'Choose between 1 and 100 places.';

  @override
  String get errorPlaceNotFound =>
      'One of the places you chose is gone or archived. Refresh the list and try again.';

  @override
  String get sourceManual => 'Picked by an admin';

  @override
  String sourcePickedBy(String name) {
    return 'Picked by $name';
  }

  @override
  String get errorInvalidPollTimes =>
      'The poll must open today, close before midnight and last at least 5 minutes.';

  @override
  String get errorInvalidPlacePicks => 'Pick between 2 and 20 places.';

  @override
  String get errorPollExists => 'This group already has a poll today.';

  @override
  String get errorPollNotOpenYet => 'The poll hasn\'t opened yet.';

  @override
  String get errorPollAlreadyOpen =>
      'The poll has opened and can no longer be cancelled.';

  @override
  String get errorNudgeNotYet => 'Nudging opens in the poll\'s last minutes.';

  @override
  String get errorNudgeAlreadySent =>
      'Everyone waiting has already been nudged in this poll.';

  @override
  String get errorNobodyWaiting => 'Nobody is left to vote.';

  @override
  String get manualPollsEyebrow => 'Polls in this group are opened by hand';

  @override
  String get noPollOpenedTitle => 'No poll today';

  @override
  String get manualNoPollAdminBody =>
      'If you\'re meeting today, open the poll: add the menu, choose the places, set the time.';

  @override
  String get manualNoPollMemberBody =>
      'If you\'re meeting today, an admin opens the poll. You\'ll get a notification.';

  @override
  String get noPollAdminHint =>
      'If you\'re meeting today, you can open a poll by hand.';

  @override
  String get openPollCta => 'Open a poll';

  @override
  String scheduledEyebrow(String name) {
    return 'Poll opens · scheduled by $name';
  }

  @override
  String scheduledBody(String time) {
    return 'Everyone gets a notification when it opens. It closes at $time.';
  }

  @override
  String get scheduledPlaces => 'Places';

  @override
  String get scheduledMenu => 'Menu';

  @override
  String get scheduledMenuAdded => 'Added';

  @override
  String get scheduledMenuMissing => 'Not added';

  @override
  String get scheduledCancel => 'Cancel the poll';

  @override
  String get scheduledCancelTitle => 'Cancel the poll?';

  @override
  String get scheduledCancelBody =>
      'The scheduled poll is deleted and no one is notified. You can open another one today.';

  @override
  String get scheduledCancelConfirm => 'Cancel poll';

  @override
  String get scheduledCancelledToast => 'Poll cancelled.';

  @override
  String get pollOpenedToast => 'The poll is open. Everyone is being notified.';

  @override
  String pollScheduledToast(String time) {
    return 'Poll scheduled. Everyone is notified at $time.';
  }

  @override
  String get offDayHolidayTitle => 'Today is a public holiday';

  @override
  String offDayHolidayBody(String name) {
    return 'No poll opens by itself on $name. If the office is open, you can still open one.';
  }

  @override
  String get offDayNotPollDayTitle => 'Today isn\'t a poll day';

  @override
  String offDayNotPollDayBody(String group) {
    return '$group has no automatic poll today. If you\'re meeting today, you can still open one.';
  }

  @override
  String get offDayGo => 'Open a poll anyway';

  @override
  String get openPollTitle => 'Open a poll';

  @override
  String openPollProgress(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get openPollStepMenu => 'Menu';

  @override
  String get openPollStepPlaces => 'Places';

  @override
  String get openPollStepTime => 'Time';

  @override
  String get openPollMenuTitle => 'Cafeteria menu';

  @override
  String get openPollMenuBody =>
      'First, everyone votes cafeteria or outside. Seeing the menu makes that easier.';

  @override
  String get openPollAddMenu => 'Add the menu';

  @override
  String get openPollAddMenuHint =>
      'Read from an Instagram story screenshot, or typed in';

  @override
  String get openPollMenuAdded => 'Today\'s menu is in';

  @override
  String get openPollMenuChange => 'Change';

  @override
  String get openPollMenuLater =>
      'You can add the menu later too, from the Today screen while the poll is open.';

  @override
  String get openPollSkipMenu => 'Continue without a menu';

  @override
  String get openPollPlacesTitle => 'Which places are on the list?';

  @override
  String get openPollPlacesBody =>
      'If you go out, step 2 picks from this list.';

  @override
  String get openPollModeApp => 'Let the app pick';

  @override
  String get openPollModePick => 'I\'ll pick';

  @override
  String get openPollAppPicksTitle => 'A list is made as on any day';

  @override
  String get openPollSlotFavourites => 'Favourites';

  @override
  String get openPollSlotFavouritesBody => 'The best-rated places';

  @override
  String get openPollSlotRotation => 'Not visited in a while';

  @override
  String get openPollSlotRotationBody => 'Places you haven\'t been to lately';

  @override
  String get openPollSlotDiscovery => 'Discovery';

  @override
  String get openPollSlotDiscoveryBody => 'Somewhere you\'ve never been';

  @override
  String get openPollAppPicksNote =>
      'In bad weather, places too far to walk are left out. Members can still propose one place a day.';

  @override
  String openPollPickedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places picked',
      one: '1 place picked',
      zero: 'No places picked',
    );
    return '$_temp0';
  }

  @override
  String openPollPickMin(int count) {
    return 'at least $count';
  }

  @override
  String get openPollPickAtLeast => 'Pick at least 2 places.';

  @override
  String openPollPickAtMost(int count) {
    return 'You can pick up to $count places.';
  }

  @override
  String get openPollNotEnoughPlaces =>
      'The list needs at least 2 places. Add some in Places first, or let the app pick.';

  @override
  String get openPollPickNote =>
      'Your picks stay on the list in bad weather too. Members can still propose one place a day.';

  @override
  String get openPollTimesTitle => 'When does it open?';

  @override
  String get openPollTimesBody => 'The poll closes by itself at the end time.';

  @override
  String get openPollStart => 'Start';

  @override
  String openPollStartNow(String time) {
    return 'Now · $time';
  }

  @override
  String get openPollStartLater => 'Pick a time';

  @override
  String get openPollToday => 'Today';

  @override
  String get openPollStartEarlier => 'Start 5 minutes earlier';

  @override
  String get openPollStartLaterBy5 => 'Start 5 minutes later';

  @override
  String get openPollStartTooEarly =>
      'The start can be 5 minutes from now at the earliest.';

  @override
  String get openPollEnd => 'End';

  @override
  String openPollStaysOpen(String duration) {
    return 'Open for $duration';
  }

  @override
  String get openPollEndEarlier => 'End 5 minutes earlier';

  @override
  String get openPollEndLater => 'End 5 minutes later';

  @override
  String get openPollMinLength =>
      'The poll has to stay open at least 5 minutes.';

  @override
  String get openPollCloseBeforeMidnight =>
      'The poll has to close before midnight.';

  @override
  String get openPollQuickLength => 'Quick length';

  @override
  String openPollPlusMinutes(int minutes) {
    return '+$minutes min';
  }

  @override
  String openPollSummaryMenu(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added · $count dishes',
      one: 'Added · 1 dish',
      zero: 'Added',
    );
    return '$_temp0';
  }

  @override
  String get openPollSummaryApp => 'The app picks';

  @override
  String openPollSummaryPicked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places picked',
      one: '1 place picked',
    );
    return '$_temp0';
  }

  @override
  String get openPollSummaryVoting => 'Voting';

  @override
  String get openPollNowNote =>
      'The poll opens right away and everyone is notified.';

  @override
  String get openPollLaterNote =>
      'Everyone, you included, is notified at the start time. No one can vote before then.';

  @override
  String get openPollNowCta => 'Open the poll now';

  @override
  String openPollScheduleCta(String time) {
    return 'Schedule the poll · $time';
  }

  @override
  String get autoPollsLabel => 'Open every day automatically';

  @override
  String get autoPollsOnHint =>
      'The poll opens by itself on poll days, on time.';

  @override
  String get autoPollsOffHint => 'Off: admins open the poll when needed.';

  @override
  String get manualPollsCreateNote =>
      'No poll times or days to set. On days you meet, an admin opens the poll from the Today screen and picks its times then.';

  @override
  String get settingsPollTimesManual => 'Opened by hand';

  @override
  String get whatsNewTitle => 'What\'s new';

  @override
  String whatsNewSubtitleOne(String version, String build) {
    return 'New in version $version ($build)';
  }

  @override
  String whatsNewSubtitleMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count updates since you last opened Lunchly',
      one: '1 update since you last opened Lunchly',
    );
    return '$_temp0';
  }

  @override
  String get whatsNewOk => 'Got it';

  @override
  String get whatsNewSeeAll => 'See all updates';

  @override
  String get whatsNewInstalled => 'Installed';

  @override
  String get whatsNewRowHint => 'What recent updates brought';

  @override
  String get updateRequiredTitle => 'Update required';

  @override
  String get updateRequiredBody =>
      'This version of Lunchly is no longer supported. Update the app to keep voting.';

  @override
  String get updateInstalledLabel => 'Installed';

  @override
  String get updateRequiredLabel => 'Required';

  @override
  String updateRequiredValue(int build) {
    return 'Build $build or later';
  }

  @override
  String get updateButton => 'Update';

  @override
  String get updateReopenHint => 'Open Lunchly again after updating.';

  @override
  String get updateOpenFailed =>
      'Couldn\'t open the update page. Update from TestFlight or Google Play.';

  @override
  String get updateBannerTitle => 'A new version is out';

  @override
  String get updateBannerBody => 'Ready to download.';

  @override
  String get updateBannerDismiss => 'Dismiss';

  @override
  String get carsHeading => 'CARS';

  @override
  String get carsHint =>
      'Tap a free seat. If you don\'t pick one, you get a free seat when a driver taps “We\'re heading out”.';

  @override
  String get carSeatDriver => 'Driver';

  @override
  String get carSeatAuto => 'AUTO';

  @override
  String get carSeatFront => 'Front passenger seat';

  @override
  String carsUnseated(String names) {
    return 'No seat yet: $names';
  }

  @override
  String get carsUnseatedNote =>
      'They get free seats when a driver taps “We\'re heading out”.';

  @override
  String get carNotGoing => 'I\'m not coming today';

  @override
  String get carComingBack => 'I\'m coming after all';

  @override
  String get carNotGoingNote => 'You\'re off the list; your seat is free.';

  @override
  String get carDepart => 'We\'re heading out';

  @override
  String carDeparted(String name, String time) {
    return '$name tapped “We\'re heading out” · $time';
  }

  @override
  String carDepartedYou(String time) {
    return 'You tapped “We\'re heading out” · $time';
  }

  @override
  String carDepartPlaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people were given free seats.',
      one: '1 person was given a free seat.',
      zero: 'Everyone had a seat.',
    );
    return '$_temp0';
  }

  @override
  String get driverBannerTitle => 'You\'re driving today';

  @override
  String get driverReasonNever =>
      'It was your turn: you haven\'t driven before.';

  @override
  String driverReasonDays(int days) {
    return 'It was your turn: you last drove $days days ago.';
  }

  @override
  String get driverReasonFewest =>
      'It was your turn: you\'ve driven the least.';

  @override
  String get driverReasonRandom => 'You were picked by draw.';

  @override
  String get carReasonNever => 'Picked: never drove';

  @override
  String carReasonDays(int days) {
    return 'Picked: last drove $days days ago';
  }

  @override
  String get carReasonFewest => 'Picked: drove the least';

  @override
  String get carReasonRandom => 'Picked by draw';

  @override
  String get driverDrop => 'Can\'t drive today';

  @override
  String get dropSheetTitle => 'Can\'t bring the car today?';

  @override
  String get dropSheetConfirm => 'Yes, I can\'t today';

  @override
  String get carFallbackTitle => 'Not enough cars';

  @override
  String carFallbackBody(String place, int going, int seats) {
    return '$place won, but there were $seats seats for $going people. By the rule, it\'s the cafeteria.';
  }

  @override
  String get carFallbackBodyShort =>
      'There weren\'t enough cars for everyone going. By the rule, it\'s the cafeteria.';

  @override
  String get carWarnTitle => 'Not enough seats';

  @override
  String carWarnBody(int going, int seats) {
    return '$going people said yes and their cars have $seats seats. If it closes like this, it\'s the cafeteria.';
  }

  @override
  String get carWarnAdd => 'Add my car';

  @override
  String get profileCar => 'Car';

  @override
  String get profileCarNone => 'No car';

  @override
  String profileCarSeats(int seats) {
    return '$seats seats';
  }

  @override
  String profileCarAwayToday(int seats) {
    return '$seats seats · no car today';
  }

  @override
  String get carSheetTitle => 'Car';

  @override
  String get carHave => 'I have a car';

  @override
  String get carHaveBody =>
      'Applies in all your groups. On days the group drives, drivers are picked from this.';

  @override
  String get carSeatsLabel => 'SEATS · DRIVER INCLUDED';

  @override
  String get carNoCarToday => 'No car today';

  @override
  String get carNoCarTodayBody =>
      'Only for today; it turns off by itself tomorrow. If you were picked to drive today, the next person is picked.';

  @override
  String get carSave => 'Save';

  @override
  String get carSeatsSetting => 'Cars & seats';

  @override
  String get carSeatsSettingBody =>
      'On days the group drives, the app picks the drivers and everyone picks a seat on the result screen.';

  @override
  String get errorSeatTaken => 'Someone just took that seat. Pick another one.';

  @override
  String get errorSeatNotFound =>
      'That seat is gone; the cars may have changed.';

  @override
  String get errorPollNotDrive => 'The group isn\'t driving today.';

  @override
  String get errorAlreadyDriving => 'You\'re the driver; your seat is fixed.';

  @override
  String get errorNotDriving => 'Only drivers and admins can do this.';

  @override
  String get errorInvalidCarSeats => 'Seats must be 2, 4, 5 or 7.';

  @override
  String get resultDriveEyebrow => 'OUT TODAY · BY CAR';

  @override
  String carDriveMinutes(int minutes) {
    return '$minutes min by car';
  }

  @override
  String carOf(String owner) {
    return '$owner car';
  }

  @override
  String get carOfYou => 'Your car';

  @override
  String carsGoingLine(int going, int seats) {
    return '$going going · $seats seats';
  }

  @override
  String get carLegendFree => 'Free · tap to sit';

  @override
  String get carLegendMine => 'Your seat';

  @override
  String get carSeatMiddle => 'Middle seat';

  @override
  String get carSeatBack => 'Back seat';

  @override
  String get carSeatDriverSeat => 'Driver\'s seat';

  @override
  String carSeatAria(String seat, String who) {
    return '$seat, $who';
  }

  @override
  String get carSeatAriaFree => 'free';

  @override
  String get carSeatAriaMine => 'yours';

  @override
  String carDriverStatus(int passengers, int free) {
    return '$passengers in your car, $free seats free. When everyone\'s ready, tap “We\'re heading out”.';
  }

  @override
  String get carDriverFull =>
      'Your car is full. When everyone\'s ready, tap “We\'re heading out”.';

  @override
  String carDepartedAuto(String names) {
    return '$names had no seat and got a free one.';
  }

  @override
  String dropSheetSeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The $count people in your car lose their seats and are asked to pick again.',
      one:
          'The person in your car loses their seat and is asked to pick again.',
    );
    return '$_temp0';
  }

  @override
  String get dropSheetNext =>
      'If the seats fall short, the next person is picked; if nobody else can drive, today turns into cafeteria.';

  @override
  String get dropSheetStay =>
      'You\'re still coming; you can take a free seat if you like.';

  @override
  String get awayByDefault => 'Usually not joining';

  @override
  String get awayByDefaultHintOff =>
      'Watch instead: no poll or nudge notifications, and you\'re not counted';

  @override
  String get awayByDefaultHintOn =>
      'You count as not joining every day. You join on days you vote. You still get the result.';

  @override
  String get awayByDefaultOnToast =>
      'You\'re watching now. You join on days you vote.';

  @override
  String get awayByDefaultOnVotedToast =>
      'You\'re watching now. You voted today, so you\'re joining today.';

  @override
  String get awayByDefaultOffToast => 'You count as joining every day again.';

  @override
  String get joiningToday => 'I\'m joining today';

  @override
  String get joiningTodayHint => 'You\'ll be watching again tomorrow';

  @override
  String get watcherBannerTitle => 'You\'re watching this group';

  @override
  String get watcherBannerBody =>
      'You count as not joining every day: you\'re not counted and get no reminders or nudges. Vote and you\'re joining today.';

  @override
  String get watcherJoinedTitle => 'You\'re joining today';

  @override
  String get watcherJoinedBody => 'You\'ll be watching again tomorrow.';

  @override
  String get watcherJoinedToast =>
      'You\'re joining today. You\'ll be watching again tomorrow.';

  @override
  String get watchingYou => 'You\'re watching';

  @override
  String watchingCount(int count) {
    return '$count watching';
  }

  @override
  String peopleWatchingHeading(int count) {
    return 'WATCHING · $count';
  }

  @override
  String get peopleWatchingFoot =>
      'They usually don\'t join. If they vote, they join that day.';

  @override
  String get scheduleLineWatching =>
      'You\'re watching this group; vote to join today';

  @override
  String get tourArtWatcher => 'Group sheet: “Usually not joining” turned on';

  @override
  String get tourArtWatcherHint => 'You join on days you vote';

  @override
  String get tourArtWatcherChip =>
      'You\'re watching · you still get the result';

  @override
  String get themesLabel => 'Themed days';

  @override
  String get themesOnHint =>
      'On special days like the Sivas Congress, a matching place from your list joins the vote. No match, no change.';

  @override
  String get themesOffHint => 'Off: no themed place is added on special days.';

  @override
  String themeCardBody(String place) {
    return '$place is in today’s vote.';
  }

  @override
  String get sourceTheme => 'Theme';

  @override
  String sourceThemeNamed(String name) {
    return 'Theme · $name';
  }

  @override
  String sourceThemeCuisine(String cuisine) {
    return 'Theme · $cuisine food';
  }

  @override
  String get themeVegetarian => 'Vegetarian';

  @override
  String get placesFilterNoCuisine => 'No theme cuisine';

  @override
  String get placeFieldThemeCuisine => 'Theme cuisine';

  @override
  String get themeCuisineAdd => 'Add';

  @override
  String get themeCuisineAddLabel => 'Add a theme cuisine';

  @override
  String get themeCuisineChange => 'Change';

  @override
  String get themeCuisineChangeLabel => 'Change theme cuisines';

  @override
  String themeCuisineRemove(String cuisine) {
    return 'Remove $cuisine';
  }

  @override
  String themeCuisineSheetHint(int max) {
    return 'Pick up to $max cuisines that fit this place.';
  }

  @override
  String themeCuisineSheetFull(int max) {
    return 'You picked $max cuisines. Remove one to change it.';
  }

  @override
  String themeCuisineLimit(int max) {
    return 'You can pick up to $max cuisines. Remove one first.';
  }

  @override
  String get themeCuisineSearch => 'Cuisine or dish (e.g. mantı)';

  @override
  String get themeCuisineGroupTurkiye => 'TÜRKİYE';

  @override
  String get themeCuisineGroupWorld => 'WORLD';

  @override
  String get themeCuisineGroupFood => 'TYPE OF FOOD';

  @override
  String themeCuisineNotFound(String query) {
    return 'No match for “$query”';
  }

  @override
  String get themeCuisineNotFoundHint =>
      'There’s no themed day for this cuisine. You can still write it under “Cuisine / category”.';

  @override
  String cuisineName(String cuisine) {
    String _temp0 = intl.Intl.selectLogic(cuisine, {
      'adana': 'Adana',
      'afyon': 'Afyon',
      'ankara': 'Ankara',
      'antep': 'Antep',
      'bursa': 'Bursa',
      'edirne': 'Edirne',
      'erzurum': 'Erzurum',
      'eskisehir': 'Eskişehir',
      'hatay': 'Hatay',
      'izmir': 'İzmir',
      'karadeniz': 'Black Sea',
      'kars': 'Kars',
      'kayseri': 'Kayseri',
      'mersin': 'Mersin',
      'sivas': 'Sivas',
      'tekirdag': 'Tekirdağ',
      'urfa': 'Urfa',
      'van': 'Van',
      'chinese': 'Chinese',
      'french': 'French',
      'georgian': 'Georgian',
      'indian': 'Indian',
      'italian': 'Italian',
      'japanese': 'Japanese',
      'korean': 'Korean',
      'lebanese': 'Lebanese',
      'mexican': 'Mexican',
      'thai': 'Thai',
      'fish': 'Fish',
      'homeCooking': 'Home cooking',
      'burger': 'Burger',
      'pizza': 'Pizza',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String cuisineDishes(String cuisine) {
    String _temp0 = intl.Intl.selectLogic(cuisine, {
      'ankara': 'aspava',
      'bursa': 'iskender',
      'edirne': 'fried liver',
      'erzurum': 'cağ kebap, oltu',
      'eskisehir': 'çibörek',
      'hatay': 'antakya',
      'izmir': 'kumru, boyoz',
      'karadeniz': 'karadeniz, trabzon, rize',
      'kayseri': 'mantı',
      'mersin': 'tantuni',
      'van': 'breakfast',
      'italian': 'pasta',
      'japanese': 'sushi',
      'mexican': 'taco, burrito',
      'fish': 'seafood',
      'homeCooking': 'esnaf lokantası',
      'burger': 'hamburger',
      'other': '',
    });
    return '$_temp0';
  }
}
