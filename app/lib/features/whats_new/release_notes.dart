import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One point in a release: an icon and a short title and body, in TR and EN.
class ReleaseNoteItem {
  const ReleaseNoteItem({
    required this.icon,
    required this.title,
    required this.body,
  });

  /// A key from [releaseNoteIcons].
  final String icon;

  /// Language code ('tr', 'en') → text.
  final Map<String, String> title;
  final Map<String, String> body;

  String titleIn(String lang) => title[lang] ?? title['tr']!;
  String bodyIn(String lang) => body[lang] ?? body['tr']!;

  IconData get iconData => releaseNoteIcons[icon] ?? Icons.auto_awesome;
}

/// Who a tour page is for, in the active group.
enum TourAudience { admin, member, all }

/// One full-screen page of a big feature's tour (design 136–140), shown
/// before the release notes sheet. Every page ends in an action.
class TourPage {
  const TourPage({
    required this.audience,
    required this.art,
    required this.action,
    required this.texts,
    this.skipIf,
  });

  final TourAudience audience;

  /// A key from [tourArts]: the illustration at the top.
  final String art;

  /// A key from [tourActions]: what the main button does.
  final String action;

  /// A key from [tourSkipIfs]: leave the page out when it's already true
  /// (e.g. cars are already on in this group).
  final String? skipIf;

  /// Language code → eyebrow, title, body and cta.
  final Map<String, Map<String, String>> texts;

  String text(String lang, String key) =>
      texts[lang]?[key] ?? texts['tr']![key]!;

  bool isFor({required bool admin}) => switch (audience) {
    TourAudience.all => true,
    TourAudience.admin => admin,
    TourAudience.member => !admin,
  };
}

/// What one build brought; an entry in `assets/release_notes.json`.
class ReleaseNote {
  const ReleaseNote({
    required this.build,
    required this.version,
    required this.date,
    required this.items,
    this.tour = const [],
  });

  final int build;
  final String version;
  final DateTime date;
  final List<ReleaseNoteItem> items;

  /// Only for builds with a feature that changes how the day works.
  final List<TourPage> tour;
}

/// Illustrations a tour page may name.
const tourArts = {'car_seats', 'car_profile', 'watcher'};

/// Main-button actions a tour page may name: `next` goes on, `transport`
/// opens group settings › Ulaşım (admins), `car_profile` the profile's car,
/// `group_sheet` the active group's sheet.
const tourActions = {'next', 'transport', 'car_profile', 'group_sheet'};

/// Conditions that leave a page out: cars already on in the group, or the
/// user already entered a car.
const tourSkipIfs = {'car_seats_enabled', 'has_car'};

/// The texts every tour page has, in TR and EN.
const tourTextKeys = ['eyebrow', 'title', 'body', 'cta'];

/// The icons an item may name. The release notes test checks every item
/// against this list.
const releaseNoteIcons = <String, IconData>{
  'play': Icons.play_circle_outline,
  'import': Icons.download_outlined,
  'people': Icons.people_outline,
  'user': Icons.manage_accounts_outlined,
  'back': Icons.swipe_right_alt,
  'chat': Icons.chat_bubble_outline,
  'map': Icons.map_outlined,
  'menu': Icons.restaurant_menu,
  'bell': Icons.notifications_none,
  'star': Icons.star_outline,
  'veto': Icons.block,
  'car': Icons.directions_car_outlined,
  'fix': Icons.build_outlined,
  'sparkle': Icons.auto_awesome,
  'eye': Icons.visibility_outlined,
  'party': Icons.celebration_outlined,
};

const releaseNotesAsset = 'assets/release_notes.json';

/// Parses the release notes file: a JSON list, newest build first.
List<ReleaseNote> parseReleaseNotes(String json) {
  final list = jsonDecode(json) as List<dynamic>;
  Map<String, String> texts(Map<String, dynamic> item, String key) => {
    for (final lang in const ['tr', 'en'])
      if ((item[lang] as Map<String, dynamic>?)?[key] case final String text)
        lang: text,
  };
  return [
    for (final raw in list.cast<Map<String, dynamic>>())
      ReleaseNote(
        build: raw['build'] as int,
        version: raw['version'] as String,
        date: DateTime.parse(raw['date'] as String),
        items: [
          for (final item
              in (raw['items'] as List<dynamic>).cast<Map<String, dynamic>>())
            ReleaseNoteItem(
              icon: item['icon'] as String,
              title: texts(item, 'title'),
              body: texts(item, 'body'),
            ),
        ],
        tour: [
          for (final page
              in ((raw['tour'] as List<dynamic>?) ?? const [])
                  .cast<Map<String, dynamic>>())
            TourPage(
              audience: TourAudience.values.byName(page['audience'] as String),
              art: page['art'] as String,
              action: page['action'] as String,
              skipIf: page['skip_if'] as String?,
              texts: {
                for (final lang in const ['tr', 'en'])
                  if (page[lang] case final Map<String, dynamic> t)
                    lang: t.cast<String, String>(),
              },
            ),
        ],
      ),
  ];
}

/// The release notes and which of them this device has already shown.
///
/// The sheet shows each build's notes once: after an update, every entry
/// newer than the last one shown, up to the installed build. A fresh install
/// shows nothing: signing in marks everything up to the installed build as
/// seen ([markAllSeen]). Someone who was already signed in before this
/// feature shipped has nothing saved yet, and sees the installed build's
/// notes only.
class ReleaseNotesService {
  ReleaseNotesService({
    Future<String> Function()? loadJson,
    Future<int> Function()? installedBuild,
    Future<SharedPreferences> Function()? prefs,
  }) : _loadJson = loadJson ?? (() => rootBundle.loadString(releaseNotesAsset)),
       _installedBuild = installedBuild ?? _buildFromPlatform,
       _prefs = prefs ?? SharedPreferences.getInstance;

  final Future<String> Function() _loadJson;
  final Future<int> Function() _installedBuild;
  final Future<SharedPreferences> Function() _prefs;

  static const seenKey = 'release_notes_seen_build';

  /// Shown at most once per app run, even when the home screen is rebuilt
  /// for another group.
  bool _offeredThisRun = false;

  List<ReleaseNote>? _all;

  static Future<int> _buildFromPlatform() async =>
      int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;

  /// The installed app's build number.
  Future<int> installed() => _installedBuild();

  /// Every entry, newest first.
  Future<List<ReleaseNote>> all() async =>
      _all ??= parseReleaseNotes(await _loadJson());

  /// The entries to show now; empty when there's nothing new, or when the
  /// sheet was already offered in this run.
  Future<List<ReleaseNote>> unseen() async {
    if (_offeredThisRun) return const [];
    final installed = await _installedBuild();
    final seen = (await _prefs()).getInt(seenKey);
    final notes = await all();
    return [
      for (final n in notes)
        if (n.build <= installed &&
            (seen == null ? n.build == installed : n.build > seen))
          n,
    ];
  }

  /// After the sheet was shown: don't show these builds again.
  Future<void> markShown(List<ReleaseNote> shown) async {
    _offeredThisRun = true;
    if (shown.isEmpty) return;
    final prefs = await _prefs();
    final top = shown.map((n) => n.build).reduce((a, b) => a > b ? a : b);
    if ((prefs.getInt(seenKey) ?? 0) < top) await prefs.setInt(seenKey, top);
  }

  /// On sign-in: a new user (or a reinstall) needs no changelog.
  Future<void> markAllSeen() async {
    try {
      final installed = await _installedBuild();
      final prefs = await _prefs();
      if ((prefs.getInt(seenKey) ?? 0) < installed) {
        await prefs.setInt(seenKey, installed);
      }
    } catch (_) {
      // At worst the next launch shows the installed build's notes.
    }
  }

  /// The app's one instance.
  static final instance = ReleaseNotesService();
}
