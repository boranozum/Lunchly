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

/// What one build brought; an entry in `assets/release_notes.json`.
class ReleaseNote {
  const ReleaseNote({
    required this.build,
    required this.version,
    required this.date,
    required this.items,
  });

  final int build;
  final String version;
  final DateTime date;
  final List<ReleaseNoteItem> items;
}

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
  'fix': Icons.build_outlined,
  'sparkle': Icons.auto_awesome,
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
