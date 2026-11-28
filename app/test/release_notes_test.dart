import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/whats_new/release_notes.dart';
import 'package:lunchly/features/whats_new/whats_new_sheet.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sample = '''
[
  {"build": 7, "version": "1.1.0", "date": "2026-12-10", "items": [
    {"icon": "play", "tr": {"title": "Yedi", "body": "Yedinci"}, "en": {"title": "Seven", "body": "Seventh"}}
  ]},
  {"build": 6, "version": "1.0.0", "date": "2026-12-01", "items": [
    {"icon": "map", "tr": {"title": "Altı", "body": "Altıncı"}, "en": {"title": "Six", "body": "Sixth"}}
  ]},
  {"build": 4, "version": "1.0.0", "date": "2026-11-25", "items": [
    {"icon": "user", "tr": {"title": "Dört", "body": "Dördüncü"}, "en": {"title": "Four", "body": "Fourth"}}
  ]}
]
''';

ReleaseNotesService _service(int installed) => ReleaseNotesService(
  loadJson: () async => _sample,
  installedBuild: () async => installed,
  prefs: SharedPreferences.getInstance,
);

Future<List<int>> _unseen(ReleaseNotesService s) async => [
  for (final n in await s.unseen()) n.build,
];

void main() {
  group('assets/release_notes.json', () {
    final notes = parseReleaseNotes(
      File('assets/release_notes.json').readAsStringSync(),
    );

    test('newest build first, no build twice', () {
      final builds = [for (final n in notes) n.build];
      expect(builds, isNotEmpty);
      for (var i = 1; i < builds.length; i++) {
        expect(builds[i], lessThan(builds[i - 1]), reason: '$builds');
      }
    });

    test('every point has TR and EN text and a known icon', () {
      for (final n in notes) {
        expect(n.items, isNotEmpty, reason: 'build ${n.build}');
        expect(n.version, matches(RegExp(r'^\d+\.\d+\.\d+$')));
        for (final item in n.items) {
          expect(releaseNoteIcons, contains(item.icon));
          for (final lang in ['tr', 'en']) {
            expect(item.title[lang], isNotEmpty, reason: 'build ${n.build}');
            expect(item.body[lang], isNotEmpty, reason: 'build ${n.build}');
          }
        }
      }
    });

    test('tour pages name known art, actions and conditions, in TR and EN', () {
      for (final n in notes) {
        for (final page in n.tour) {
          final where = 'build ${n.build}';
          expect(tourArts, contains(page.art), reason: where);
          expect(tourActions, contains(page.action), reason: where);
          if (page.skipIf != null) {
            expect(tourSkipIfs, contains(page.skipIf), reason: where);
          }
          for (final lang in ['tr', 'en']) {
            for (final key in tourTextKeys) {
              expect(
                page.texts[lang]?[key],
                isNotEmpty,
                reason: '$where $lang $key',
              );
            }
          }
        }
      }
    });

    test('a tour has a page for admins and one for members', () {
      for (final n in notes.where((n) => n.tour.isNotEmpty)) {
        expect(n.tour.any((p) => p.isFor(admin: true)), isTrue);
        expect(n.tour.any((p) => p.isFor(admin: false)), isTrue);
      }
    });

    test('no entry above the build in pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final build = int.parse(
        RegExp(
          r'^version: .*\+(\d+)$',
          multiLine: true,
        ).firstMatch(pubspec)!.group(1)!,
      );
      // One build ahead is allowed: notes are written before the bump.
      expect(notes.first.build, lessThanOrEqualTo(build + 1));
    });
  });

  group('which notes to show', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('nothing saved yet (signed in before this shipped): '
        'the installed build only', () async {
      expect(await _unseen(_service(7)), [7]);
    });

    test('after an update: every build since the last one shown', () async {
      SharedPreferences.setMockInitialValues({ReleaseNotesService.seenKey: 4});
      expect(await _unseen(_service(7)), [7, 6]);
    });

    test('never builds newer than the installed one', () async {
      SharedPreferences.setMockInitialValues({ReleaseNotesService.seenKey: 4});
      expect(await _unseen(_service(6)), [6]);
    });

    test('shown once: marked, then nothing until the next update', () async {
      SharedPreferences.setMockInitialValues({ReleaseNotesService.seenKey: 4});
      final s = _service(7);
      await s.markShown(await s.unseen());
      expect(await _unseen(_service(7)), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(ReleaseNotesService.seenKey), 7);
    });

    test('offered at most once per run', () async {
      final s = _service(7);
      await s.markShown(const []);
      expect(await _unseen(s), isEmpty);
    });

    test('signing in marks everything installed as seen', () async {
      await _service(7).markAllSeen();
      expect(await _unseen(_service(7)), isEmpty);
    });

    test('a build without notes shows nothing', () async {
      SharedPreferences.setMockInitialValues({ReleaseNotesService.seenKey: 7});
      expect(await _unseen(_service(8)), isEmpty);
    });
  });

  group('sheet and history screen', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<void> pump(WidgetTester tester, Widget home, Locale locale) =>
        tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(Brightness.light),
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: home,
          ),
        );

    Widget opener(ReleaseNotesService s, List<ReleaseNote> notes) => Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              WhatsNewSheet.show(context, notes: notes, service: s),
          child: const Text('open'),
        ),
      ),
    );

    testWidgets('one build: subtitle names it, no headings', (tester) async {
      final s = _service(7);
      final notes = parseReleaseNotes(_sample).take(1).toList();
      await pump(tester, opener(s, notes), const Locale('tr'));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Yenilikler'), findsOneWidget);
      expect(find.text('Sürüm 1.1.0 (7) ile gelenler'), findsOneWidget);
      expect(find.text('Yedi'), findsOneWidget);
      expect(find.text('Yedinci'), findsOneWidget);

      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.text('Yenilikler'), findsNothing);
    });

    testWidgets('skipped builds: count and a heading per build', (
      tester,
    ) async {
      final s = _service(7);
      final notes = parseReleaseNotes(_sample).take(2).toList();
      await pump(tester, opener(s, notes), const Locale('en'));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('2 updates since you last opened Lunchly'), findsOne);
      expect(find.text('Version 1.1.0 (7)'), findsOneWidget);
      expect(find.text('Version 1.0.0 (6)'), findsOneWidget);
      expect(find.text('Seven'), findsOneWidget);
      expect(find.text('Six'), findsOneWidget);
    });

    testWidgets('see all opens every build, installed one marked', (
      tester,
    ) async {
      final s = _service(6);
      final notes = parseReleaseNotes(_sample).skip(1).take(1).toList();
      await pump(tester, opener(s, notes), const Locale('tr'));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tüm yenilikleri gör'));
      await tester.pumpAndSettle();

      expect(find.byType(WhatsNewScreen), findsOneWidget);
      expect(find.text('Sürüm 1.1.0 (7)'), findsOneWidget);
      expect(find.text('Sürüm 1.0.0 (4)'), findsOneWidget);
      expect(find.text('Yüklü'), findsOneWidget);
      final pill = tester.getCenter(find.text('Yüklü')).dy;
      final six = tester.getCenter(find.text('Sürüm 1.0.0 (6)')).dy;
      expect((pill - six).abs(), lessThan(20));
    });
  });
}
