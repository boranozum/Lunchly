import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/places/place_search_screen.dart';
import 'package:lunchly/features/places/places_repository.dart';
import 'package:lunchly/features/places/places_screen.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _group = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');

/// Tuesday 24 November 2026.
final _now = DateTime(2026, 11, 24, 9);

class _FakePlaces extends PlacesRepository {
  _FakePlaces({
    List<Place>? places,
    this.stats = const {},
    this.today = const TodayShortlist(),
    this.searchFails = false,
  }) : places = places ?? [],
       super(
         SupabaseClient(
           'http://localhost',
           'test',
           authOptions: const AuthClientOptions(autoRefreshToken: false),
         ),
       );

  final List<Place> places;
  final Map<int, PlaceStats> stats;
  TodayShortlist today;
  final bool searchFails;

  final added = <PlaceDraft>[];
  final updated = <(int, PlaceDraft)>[];
  final archived = <(int, bool)>[];
  final proposed = <(int, int)>[];
  int loads = 0;

  @override
  Future<List<Place>> fetchPlaces(String groupId) async {
    loads++;
    return [...places];
  }

  @override
  Future<Map<int, PlaceStats>> fetchStats(String groupId) async => stats;

  @override
  Future<TodayShortlist> fetchTodayShortlist(
    String groupId,
    DateTime today,
  ) async => this.today;

  @override
  Future<Place> add(String groupId, PlaceDraft draft) async {
    added.add(draft);
    final place = Place(
      id: 100 + added.length,
      name: draft.name,
      cuisine: draft.cuisine,
      walkMinutes: draft.walkMinutes,
      tags: draft.tags,
      googlePlaceId: draft.googlePlaceId,
    );
    places.add(place);
    return place;
  }

  @override
  Future<Place> update(int placeId, PlaceDraft draft) async {
    updated.add((placeId, draft));
    return Place(
      id: placeId,
      name: draft.name,
      cuisine: draft.cuisine,
      walkMinutes: draft.walkMinutes,
      priceLevel: draft.priceLevel,
      tags: draft.tags,
      notes: draft.notes,
    );
  }

  @override
  Future<void> setArchived(int placeId, bool archived) async =>
      this.archived.add((placeId, archived));

  @override
  Future<void> propose(int pollId, int placeId) async =>
      proposed.add((pollId, placeId));

  static const _google = [
    GooglePlace(
      googlePlaceId: 'g-uzak',
      name: 'Uzak Burger',
      cuisine: 'Burger',
      distanceMeters: 4400,
      walkMinutes: 72,
      driveMinutes: 15,
      travelMode: TravelMode.drive,
    ),
    GooglePlace(
      googlePlaceId: 'g-arif',
      name: 'Köfteci Arif',
      cuisine: 'Köfte',
      rating: 4.6,
      priceLevel: 2,
      distanceMeters: 650,
      walkMinutes: 11,
    ),
    GooglePlace(
      googlePlaceId: 'g-durak',
      name: 'Köfte Durağı',
      cuisine: 'Köfte',
      rating: 4.4,
      distanceMeters: 1400,
      walkMinutes: 23,
    ),
  ];

  @override
  Future<List<GooglePlace>> searchGoogle(
    String groupId,
    String query,
    String lang,
  ) async {
    if (searchFails) throw const PlacesSearchUnavailable();
    return _google;
  }

  @override
  Future<List<GooglePlace>> nearby(String groupId, String lang) async =>
      _google;
}

final _places = [
  const Place(
    id: 1,
    name: 'Usta Dürüm',
    cuisine: 'Dürüm & kebap',
    walkMinutes: 6,
    priceLevel: 2,
    tags: {PlaceTag.fast},
  ),
  const Place(
    id: 2,
    name: 'Çorbacı Ömer',
    cuisine: 'Çorba',
    walkMinutes: 3,
    priceLevel: 1,
    tags: {PlaceTag.vegetarianFriendly},
    notes: 'Erken gidin.',
  ),
  const Place(id: 3, name: 'Green Bowl', walkMinutes: 7),
  const Place(id: 4, name: 'Eski Yer', walkMinutes: 4, isArchived: true),
];

final _stats = {
  1: PlaceStats(
    visits: [DateTime(2026, 11, 21), DateTime(2026, 11, 2)],
    thumbsUp: 6,
    ratings: 7,
  ),
  2: PlaceStats(visits: [DateTime(2026, 10, 20)]),
};

Future<void> _pump(
  WidgetTester tester,
  _FakePlaces repo, {
  Widget? home,
}) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      locale: const Locale('tr'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home:
          home ??
          PlacesScreen(group: _group, repository: repo, clock: () => _now),
    ),
  );
  await tester.pumpAndSettle();
}

/// iOS swipe-back: a drag from the left edge.
Future<void> _swipeBack(WidgetTester tester) async {
  await tester.dragFrom(const Offset(4, 420), const Offset(380, 0));
  await tester.pumpAndSettle();
}

/// Searches and adds Köfte Durağı with "propose for today" left on.
Future<void> _addAndPropose(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'köfte');
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Köfte Durağı: listeye ekle'));
  await tester.pumpAndSettle();
  expect(find.text('Bugünkü ankete de öner'), findsOneWidget);
  await tester.tap(find.text('Listeye ekle'));
  await tester.pumpAndSettle();
}

Finder _rowTitles() => find.descendant(
  of: find.byType(InkWell),
  matching: find.byWidgetPredicate(
    (w) =>
        w is Text &&
        const {
          'Usta Dürüm',
          'Çorbacı Ömer',
          'Green Bowl',
          'Eski Yer',
        }.contains(w.data),
  ),
);

List<String> _titles(WidgetTester tester) => [
  for (final e in _rowTitles().evaluate()) (e.widget as Text).data!,
];

void main() {
  testWidgets('list: sorted by walk, facts, today badge', (tester) async {
    final repo = _FakePlaces(
      places: [..._places],
      stats: _stats,
      today: const TodayShortlist(openPollId: 7, placeIds: {1}),
    );
    await _pump(tester, repo);

    expect(find.text('Kızılay Ofis'), findsOneWidget);
    expect(find.text('3 mekân'), findsOneWidget);
    expect(_titles(tester), ['Çorbacı Ömer', 'Usta Dürüm', 'Green Bowl']);
    expect(find.text('Bugün listede'), findsOneWidget);
    expect(find.text('%86'), findsOneWidget); // 6 of 7 👍
    expect(find.text('3 gün önce'), findsOneWidget);
    expect(find.text('5 hafta önce'), findsOneWidget);
    expect(find.text('hiç gidilmedi'), findsOneWidget);
  });

  testWidgets('list: places the group drives to', (tester) async {
    final repo = _FakePlaces(
      places: [
        ..._places,
        const Place(
          id: 5,
          name: 'Uzak Lokanta',
          walkMinutes: 32,
          driveMinutes: 9,
          travelMode: TravelMode.drive,
        ),
      ],
      stats: _stats,
    );
    await _pump(tester, repo);
    expect(find.text('9 dk araba'), findsOneWidget);
    expect(find.byIcon(Icons.directions_car_outlined), findsOneWidget);

    await tester.ensureVisible(find.text('5 dk yürüme'));
    await tester.tap(find.text('5 dk yürüme'));
    await tester.pump();
    expect(_titles(tester), ['Çorbacı Ömer']);
  });

  testWidgets('list: filter, search, sort, archive', (tester) async {
    final repo = _FakePlaces(places: [..._places], stats: _stats);
    await _pump(tester, repo);

    await tester.ensureVisible(find.text('5 dk yürüme'));
    await tester.tap(find.text('5 dk yürüme'));
    await tester.pump();
    expect(_titles(tester), ['Çorbacı Ömer']);

    await tester.ensureVisible(find.text('Uzun süredir gidilmeyen'));
    await tester.tap(find.text('Uzun süredir gidilmeyen'));
    await tester.pump();
    expect(_titles(tester), ['Çorbacı Ömer', 'Green Bowl']);

    await tester.ensureVisible(find.text('Tümü'));
    await tester.tap(find.text('Tümü'));
    await tester.enterText(find.byType(TextField), 'dür');
    await tester.pump();
    expect(_titles(tester), ['Usta Dürüm']);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    // Walk → last visit: never visited first, then longest ago.
    await tester.tap(find.text('Yürüme'));
    await tester.pump();
    expect(find.text('Son gidiş'), findsOneWidget);
    expect(_titles(tester), ['Green Bowl', 'Çorbacı Ömer', 'Usta Dürüm']);

    await tester.ensureVisible(find.text('Arşivdeki 1 mekânı göster'));
    await tester.tap(find.text('Arşivdeki 1 mekânı göster'));
    await tester.pump();
    expect(find.text('Eski Yer'), findsOneWidget);
    expect(find.text('Arşivde'), findsOneWidget);
  });

  testWidgets('empty group: add suggestions near the office', (tester) async {
    final repo = _FakePlaces();
    await _pump(tester, repo);

    expect(find.text('Gidilecek yerleri ekle'), findsOneWidget);
    expect(find.text('0/5 eklendi'), findsOneWidget);
    expect(find.text('Köfte · Google 4,6 · 650 m · 11 dk'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Köfteci Arif: listeye ekle'));
    await tester.pumpAndSettle();
    expect(repo.added.single.googlePlaceId, 'g-arif');
    expect(repo.added.single.walkMinutes, 11);
    expect(find.text('1/5 eklendi'), findsOneWidget);
    expect(find.text('Eklendi'), findsOneWidget);
    expect(find.text('Başka bir yer ara'), findsOneWidget);
  });

  testWidgets('detail: facts, note, visits, propose for today', (tester) async {
    final repo = _FakePlaces(
      places: [..._places],
      stats: _stats,
      today: const TodayShortlist(openPollId: 7),
    );
    await _pump(tester, repo);

    await tester.tap(find.text('Çorbacı Ömer'));
    await tester.pumpAndSettle();
    expect(find.text('Çorba'), findsOneWidget);
    expect(find.text('Vejetaryen dostu'), findsOneWidget);
    expect(find.text('3 dk'), findsOneWidget);
    expect(find.text('₺'), findsOneWidget);
    expect(find.text('Erken gidin.'), findsOneWidget);
    expect(find.text('SON GİDİŞLER'), findsOneWidget);
    expect(find.text('20 Ekim Salı'), findsOneWidget);

    await tester.tap(find.text('Bugün öner'));
    await tester.pumpAndSettle();
    expect(repo.proposed, [(7, 2)]);
    expect(find.text('Bugün önerdin'), findsOneWidget);
    expect(find.text('Çorbacı Ömer bugünkü listeye eklendi.'), findsOneWidget);
  });

  testWidgets('detail: proposal already used today', (tester) async {
    final repo = _FakePlaces(
      places: [..._places],
      stats: _stats,
      today: const TodayShortlist(openPollId: 7, myProposal: 1),
    );
    await _pump(tester, repo);
    await tester.tap(find.text('Green Bowl'));
    await tester.pumpAndSettle();
    expect(find.text('Bugün öner'), findsNothing);
    expect(find.text('Bugünkü önerini kullandın'), findsOneWidget);
  });

  testWidgets('edit: change and save; name is required', (tester) async {
    final repo = _FakePlaces(places: [..._places], stats: _stats);
    await _pump(tester, repo);
    await tester.tap(find.text('Usta Dürüm'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Düzenle'));
    await tester.pumpAndSettle();
    expect(find.text('Mekânı düzenle'), findsOneWidget);

    await tester.tap(find.byTooltip('Bir dakika artır'));
    await tester.tap(find.byTooltip('Araba süresini bir dakika artır'));
    await tester.ensureVisible(find.text('Arabayla'));
    await tester.tap(find.text('Arabayla'));
    await tester.ensureVisible(find.text('Paket servis'));
    await tester.tap(find.text('Paket servis'));
    await tester.pump();
    expect(find.text('7 dk'), findsOneWidget);
    expect(find.text('5 dk'), findsOneWidget, reason: 'driving time starts');
    expect(find.text('Yakın olsa da hep arabayla gidilir.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '   ');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    expect(find.text('Bu alan zorunlu.'), findsOneWidget);
    expect(repo.updated, isEmpty);

    await tester.enterText(find.byType(TextField).first, 'Usta Dürümcü');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final (id, draft) = repo.updated.single;
    expect(id, 1);
    expect(draft.name, 'Usta Dürümcü');
    expect(draft.walkMinutes, 7);
    expect(draft.driveMinutes, 5);
    expect(draft.fixedTravelMode, TravelMode.drive);
    expect(draft.tags, {PlaceTag.fast, PlaceTag.takeaway});
    expect(find.text('Usta Dürümcü'), findsOneWidget, reason: 'detail updated');
  });

  testWidgets('edit: archive', (tester) async {
    final repo = _FakePlaces(places: [..._places], stats: _stats);
    await _pump(tester, repo);
    await tester.tap(find.text('Green Bowl'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Düzenle'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Arşivle'));
    await tester.tap(find.text('Arşivle'));
    await tester.pumpAndSettle();
    expect(repo.archived, [(3, true)]);
    expect(find.text('Arşivde'), findsOneWidget);
  });

  testWidgets('search Google, add with tags and propose', (tester) async {
    final repo = _FakePlaces(
      places: [
        ..._places,
        const Place(id: 9, name: 'Köfteci Arif', googlePlaceId: 'g-arif'),
      ],
      today: const TodayShortlist(openPollId: 7),
    );
    await _pump(tester, repo);
    await tester.tap(find.text('Mekân ekle'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'köfte');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('“köfte” için ofise yakın 3 sonuç'), findsOneWidget);
    expect(
      find.textContaining('4,4 km · 15 dk araba'),
      findsOneWidget,
      reason: 'a far place shows its driving estimate',
    );
    expect(find.text('Listede'), findsOneWidget, reason: 'Arif is in the list');

    await tester.tap(find.byTooltip('Köfte Durağı: listeye ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Bugünkü ankete de öner'), findsOneWidget);
    await tester.tap(find.text('Hızlı'));
    await tester.tap(find.text('Listeye ekle'));
    await tester.pumpAndSettle();

    final draft = repo.added.single;
    expect(draft.googlePlaceId, 'g-durak');
    expect(draft.walkMinutes, 23);
    expect(draft.tags, {PlaceTag.fast});
    expect(repo.proposed, [(7, 101)]);
    expect(find.text('Listede'), findsNWidgets(2));
  });

  testWidgets('search unavailable: add by hand', (tester) async {
    final repo = _FakePlaces(places: [..._places], searchFails: true);
    await _pump(tester, repo);
    await tester.tap(find.text('Mekân ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Pideci');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.textContaining('kullanılamıyor'), findsOneWidget);

    await tester.tap(find.text('Elle ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Yeni mekân'), findsOneWidget);
    expect(find.text('Pideci'), findsOneWidget, reason: 'name prefilled');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.added.single.name, 'Pideci');
    expect(repo.added.single.googlePlaceId, isNull);
    expect(find.text('4 mekân'), findsOneWidget, reason: 'back on the list');
  });

  testWidgets(
    'detail: iOS swipe-back works and the list reloads after a change',
    (tester) async {
      final repo = _FakePlaces(
        places: [..._places],
        stats: _stats,
        today: const TodayShortlist(openPollId: 7),
      );
      await _pump(tester, repo);
      await tester.tap(find.text('Çorbacı Ömer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bugün öner'));
      await tester.pumpAndSettle();
      final loads = repo.loads;

      await _swipeBack(tester);
      expect(find.text('Bugün öner'), findsNothing, reason: 'back on the list');
      expect(find.text('Green Bowl'), findsOneWidget);
      expect(repo.loads, greaterThan(loads), reason: 'reloaded after propose');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'search from the places list: stays open after proposing, swipe goes back',
    (tester) async {
      final repo = _FakePlaces(
        places: [..._places],
        today: const TodayShortlist(openPollId: 7),
      );
      await _pump(tester, repo);
      await tester.tap(find.text('Mekân ekle'));
      await tester.pumpAndSettle();
      await _addAndPropose(tester);
      expect(repo.proposed, [(7, 101)]);
      expect(find.text('Listede'), findsOneWidget, reason: 'still searching');

      await _swipeBack(tester);
      expect(find.text('4 mekân'), findsOneWidget, reason: 'list reloaded');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('search from today\'s "Yer öner" closes after proposing', (
    tester,
  ) async {
    final repo = _FakePlaces(places: [..._places]);
    bool? result;
    await _pump(
      tester,
      repo,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => result = await PlaceSearchScreen.push(
                context,
                group: _group,
                repository: repo,
                googleIdsInList: const {},
                today: const TodayShortlist(openPollId: 7),
                closeOnPropose: true,
              ),
              child: const Text('Bugün'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Bugün'));
    await tester.pumpAndSettle();
    await _addAndPropose(tester);

    expect(repo.proposed, [(7, 101)]);
    expect(result, isTrue);
    expect(find.text('Bugün'), findsOneWidget, reason: 'back on today');
    expect(find.text('Köfte Durağı bugünkü listeye eklendi.'), findsOneWidget);
  });
}
