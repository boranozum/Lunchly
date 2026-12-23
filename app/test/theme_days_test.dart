import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/core/widgets.dart';
import 'package:lunchly/features/places/place_widgets.dart';
import 'package:lunchly/features/themes/cuisine.dart';
import 'package:lunchly/features/themes/cuisine_field.dart';
import 'package:lunchly/features/themes/cuisine_sheet.dart';
import 'package:lunchly/features/themes/theme_card.dart';
import 'package:lunchly/features/themes/theme_day.dart';
import 'package:lunchly/features/themes/theme_edge.dart';
import 'package:lunchly/features/themes/theme_style.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:lunchly/l10n/app_localizations_en.dart';
import 'package:lunchly/l10n/app_localizations_tr.dart';
import 'package:material_ui/material_ui.dart';

/// Every migration, in order: later ones may change the lists.
String _migrations() {
  final files =
      Directory('../supabase/migrations')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return files.map((f) => f.readAsStringSync()).join('\n');
}

/// The quoted values of the last [constraint] list in the migrations.
Set<String> _keysIn(String sql, String constraint) {
  final start = sql.lastIndexOf('constraint $constraint check');
  expect(start, isNot(-1), reason: constraint);
  final list = sql.substring(start, sql.indexOf(RegExp(r'\)\)|\]'), start));
  return {for (final m in RegExp("'([a-z_]+)'").allMatches(list)) m[1]!};
}

Widget _app(Widget home, {double textScale = 1}) => MaterialApp(
  theme: buildTheme(Brightness.light),
  locale: const Locale('tr'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(body: home),
);

/// The field on a page of its own, keeping what it's told.
class _Host extends StatefulWidget {
  const _Host(this.keys, this.calls);
  final List<String> keys;
  final List<List<String>> calls;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late List<String> _keys = widget.keys;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: CuisineField(
      keys: _keys,
      onChanged: (keys) {
        widget.calls.add(keys);
        setState(() => _keys = keys);
      },
    ),
  );
}

Future<List<List<String>>> _pumpField(
  WidgetTester tester, [
  List<String> keys = const [],
]) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  final calls = <List<String>>[];
  await tester.pumpWidget(_app(_Host(keys, calls)));
  return calls;
}

Future<void> _openSheet(WidgetTester tester, [String button = 'Ekle']) async {
  await tester.tap(find.text(button));
  await tester.pumpAndSettle();
  expect(find.byType(CuisineSheet), findsOneWidget);
}

Finder _inSheet(String text) =>
    find.descendant(of: find.byType(CuisineSheet), matching: find.text(text));

Future<void> _tapChip(WidgetTester tester, String label) async {
  await tester.ensureVisible(_inSheet(label));
  await tester.pumpAndSettle();
  await tester.tap(_inSheet(label));
  await tester.pumpAndSettle();
}

List<String> _chips(WidgetTester tester) => [
  for (final c in tester.widgetList<PlaceChip>(find.byType(PlaceChip))) c.label,
];

void main() {
  final tr = AppLocalizationsTr();
  final en = AppLocalizationsEn();

  group('every cuisine', () {
    test('is what the database accepts, on places and theme days', () {
      final sql = _migrations();
      final keys = {for (final c in Cuisine.values) c.key};
      expect(_keysIn(sql, 'places_cuisine_keys_known'), keys);
      expect(_keysIn(sql, 'theme_days_cuisine_key_known'), keys);
    });

    test('has a style, a drawing and a name in both languages', () {
      expect(themeStyles.keys.toSet(), {
        for (final c in Cuisine.values) c.key,
        'vegetarian',
      });
      for (final style in themeStyles.values) {
        expect(File(style.asset).existsSync(), isTrue, reason: style.asset);
      }
      for (final c in Cuisine.values) {
        expect(c.label(tr), isNotEmpty, reason: c.key);
        expect(c.label(en), isNotEmpty, reason: c.key);
      }
    });
  });

  test('the option says which cuisine the day is about', () {
    ThemeDay day({String? key, String? tag}) =>
        ThemeDay(titleTr: 't', titleEn: 'e', cuisineKey: key, placeTag: tag);
    expect(themeLabel(tr, day(key: 'antep')), 'Tema · Antep mutfağı');
    expect(themeLabel(tr, day(key: 'italian')), 'Tema · İtalyan mutfağı');
    expect(themeLabel(tr, day(key: 'pizza')), 'Tema · Pizza');
    expect(themeLabel(tr, day(key: 'home_cooking')), 'Tema · Ev yemekleri');
    expect(
      themeLabel(tr, day(tag: 'vegetarian-friendly')),
      'Tema · Vejetaryen',
    );
    expect(themeLabel(en, day(key: 'karadeniz')), 'Theme · Black Sea food');
    // A cuisine added after this build, and a poll without its day.
    expect(themeLabel(tr, day(key: 'new_one')), 'Tema');
    expect(themeLabel(tr, null), 'Tema');
  });

  test('search ignores Turkish letters and matches word starts', () {
    expect(foldTurkish('ÇİĞ Işık'), 'cig isik');
    expect(wordStartsWith('Ev yemekleri', 'yem'), isTrue);
    expect(wordStartsWith('Ev yemekleri', 'mek'), isFalse);
    expect(wordStartsWith('çibörek', foldTurkish('cibo')), isTrue);
  });

  group('theme card', () {
    const antep = ThemeDay(
      titleTr: 'Gaziantep’in kurtuluş günü',
      titleEn: 'Gaziantep’s liberation day',
      cuisineKey: 'antep',
    );

    testWidgets('names the day and the place, with its drawing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const ThemeCard(day: antep, placeName: 'Antep Sofrası')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gaziantep’in kurtuluş günü'), findsOneWidget);
      expect(find.text('Antep Sofrası bugün oylamada.'), findsOneWidget);
      expect(find.byType(ThemeEdgeStrip), findsOneWidget);
      expect(find.byType(ThemeDish), findsOneWidget);
    });

    testWidgets('large text gets the dish\'s room', (tester) async {
      await tester.pumpWidget(
        _app(
          const ThemeCard(day: antep, placeName: 'Antep Sofrası'),
          textScale: 2,
        ),
      );
      expect(find.byType(ThemeEdgeStrip), findsOneWidget);
      expect(find.byType(ThemeDish), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a cuisine this build doesn\'t know has no drawing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const ThemeCard(
            day: ThemeDay(
              titleTr: 'Yeni gün',
              titleEn: 'New day',
              cuisineKey: 'new_one',
            ),
            placeName: 'Bir Yer',
          ),
        ),
      );
      expect(find.text('Yeni gün'), findsOneWidget);
      expect(find.byType(ThemeEdgeStrip), findsNothing);
      expect(find.byType(ThemeDish), findsNothing);
    });
  });

  group('cuisine picker', () {
    testWidgets('adding, removing, and removing from the field', (
      tester,
    ) async {
      final calls = await _pumpField(tester, ['erzurum']);
      expect(find.text('Erzurum'), findsOneWidget);
      await _openSheet(tester);
      expect(find.text('1/3'), findsOneWidget);
      expect(_chips(tester), hasLength(Cuisine.values.length));

      await _tapChip(tester, 'Pizza');
      expect(calls.last, ['erzurum', 'pizza']);
      expect(find.text('2/3'), findsOneWidget);
      await _tapChip(tester, 'Erzurum');
      expect(calls.last, ['pizza']);

      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.byType(CuisineSheet), findsNothing);
      expect(find.text('Erzurum'), findsNothing);
      await tester.tap(find.byTooltip('Pizza mutfağını kaldır'));
      await tester.pump();
      expect(calls.last, isEmpty);
      expect(find.text('Pizza'), findsNothing);
    });

    testWidgets('three at most: a fourth says so and changes nothing', (
      tester,
    ) async {
      final calls = await _pumpField(tester, ['pizza', 'italian']);
      await _openSheet(tester);
      await _tapChip(tester, 'Hamburger');
      expect(calls.single, ['pizza', 'italian', 'burger']);
      expect(find.text('3/3'), findsOneWidget);
      expect(
        find.text('3 mutfak seçtin. Değiştirmek için birini kaldır.'),
        findsOneWidget,
      );

      await _tapChip(tester, 'Adana');
      expect(calls, hasLength(1));
      expect(
        find.text('En fazla 3 mutfak seçebilirsin. Önce birini kaldır.'),
        findsOneWidget,
      );
      // Let the message go before using the button under it.
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.text('Değiştir'), findsOneWidget);
      expect(find.text('Ekle'), findsNothing);
    });

    testWidgets('search finds cuisines by name and by dish', (tester) async {
      await _pumpField(tester);
      await _openSheet(tester);
      final search = find.byType(TextField);

      await tester.enterText(search, 'tantuni');
      await tester.pump();
      expect(_chips(tester), ['Mersin · tantuni']);
      expect(find.text('DÜNYA'), findsNothing);

      await tester.enterText(search, 'CAG');
      await tester.pump();
      expect(_chips(tester), ['Erzurum · cağ kebap']);

      await tester.enterText(search, 'izm');
      await tester.pump();
      expect(_chips(tester), ['İzmir']);

      await tester.enterText(search, 'fondü ');
      await tester.pump();
      expect(_chips(tester), isEmpty);
      expect(find.text('“fondü” bulunamadı'), findsOneWidget);
    });

    testWidgets('a cuisine this build doesn\'t know is kept', (tester) async {
      final calls = await _pumpField(tester, ['new_one']);
      await _openSheet(tester);
      await _tapChip(tester, 'Van');
      expect(calls.last, ['new_one', 'van']);
    });

    testWidgets('tapping the backdrop closes it and keeps the choice', (
      tester,
    ) async {
      final calls = await _pumpField(tester);
      await _openSheet(tester);
      await _tapChip(tester, 'Van');
      await tester.tapAt(const Offset(195, 10));
      await tester.pumpAndSettle();
      expect(find.byType(CuisineSheet), findsNothing);
      expect(calls.last, ['van']);
      expect(find.text('Van'), findsOneWidget);
    });

    testWidgets('dragging the handle down closes it', (tester) async {
      await _pumpField(tester);
      await _openSheet(tester);
      await tester.dragFrom(
        tester.getCenter(find.byType(SheetHandle)),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CuisineSheet), findsNothing);
    });

    testWidgets('fits a small phone with the keyboard and large text', (
      tester,
    ) async {
      final calls = <List<String>>[];
      tester.view.physicalSize =
          const Size(320, 568) * tester.view.devicePixelRatio;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(_Host(const [], calls), textScale: 2));
      await _openSheet(tester);
      tester.view.viewInsets = FakeViewPadding(
        bottom: 220 * tester.view.devicePixelRatio,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _tapChip(tester, 'Pizza');
      expect(calls.last, ['pizza']);
    });
  });
}
