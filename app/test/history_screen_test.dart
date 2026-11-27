import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/brand.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/history/history_repository.dart';
import 'package:lunchly/features/history/history_screen.dart';
import 'package:lunchly/features/menu/menu_repository.dart';
import 'package:lunchly/features/poll/poll_repository.dart';
import 'package:lunchly/features/rating/rating_repository.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _group = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');

class _FakeHistory extends HistoryRepository {
  _FakeHistory(this.days)
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final List<HistoryDay> days;
  final detailsFor = <int>[];

  @override
  Future<List<HistoryDay>> fetchDays(
    String groupId, {
    DateTime? before,
  }) async => before == null ? days : const [];

  @override
  Future<HistoryDetail> fetchDetail(String groupId, HistoryDay day) async {
    detailsFor.add(day.pollId!);
    return HistoryDetail(
      candidates: const [
        HistoryCandidate(
          placeId: 1,
          name: 'Usta Dürüm',
          score: 6,
          superLikedBy: ['Can'],
        ),
        HistoryCandidate(placeId: 2, name: 'Mantı Evi', score: 3),
        HistoryCandidate(placeId: 4, name: 'Kebapçı Sıfır', score: 0),
        HistoryCandidate(
          placeId: 3,
          name: 'Green Bowl',
          score: -2,
          vetoedBy: ['Ayşe'],
        ),
      ],
      menu: day.isCafeteria
          ? Menu(
              id: 1,
              groupId: 'g1',
              publishedAt: DateTime(2026, 11, 23, 9),
              items: const [
                MenuItem(category: MenuCategory.soup, nameTr: 'Ezogelin'),
                MenuItem(category: MenuCategory.main, nameTr: 'Tavuk sote'),
              ],
            )
          : null,
      reasons: const {RatingReason.slow: 2, RatingReason.price: 1},
      notes: const ['Çok bekledik'],
    );
  }
}

// Today is Tuesday 24 November 2026.
final _days = [
  HistoryDay(
    pollId: 1,
    date: DateTime(2026, 11, 24),
    kind: HistoryKind.outside,
    winnerName: 'Usta Dürüm',
    outsideVotes: 6,
    cafeteriaVotes: 3,
    mySuperWon: true,
    ratingCount: 4,
    ratingAverage: 4.25,
  ),
  HistoryDay(
    pollId: 2,
    date: DateTime(2026, 11, 23),
    kind: HistoryKind.cafeteria,
    outsideVotes: 3,
    cafeteriaVotes: 5,
    isBadWeather: true,
  ),
  HistoryDay(
    pollId: 3,
    date: DateTime(2026, 11, 20),
    kind: HistoryKind.outside,
    winnerName: 'Lokanta Bereket',
    outsideVotes: 7,
    cafeteriaVotes: 2,
    tieBreak: TieBreak.lastVisit,
  ),
  HistoryDay(
    pollId: 4,
    date: DateTime(2026, 11, 17),
    kind: HistoryKind.fallback,
    outsideVotes: 4,
    cafeteriaVotes: 2,
  ),
  HistoryDay(
    pollId: 5,
    date: DateTime(2026, 11, 12),
    kind: HistoryKind.noDecision,
    outsideVotes: 0,
    cafeteriaVotes: 0,
  ),
];

Future<_FakeHistory> _pump(
  WidgetTester tester, {
  List<HistoryDay>? days,
}) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  final repo = _FakeHistory(days ?? _days);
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
      home: HistoryScreen(
        group: _group,
        repository: repo,
        clock: () => DateTime(2026, 11, 24, 14),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('groups days by week with results', (tester) async {
    await _pump(tester);
    expect(find.text('BU HAFTA'), findsOneWidget);
    expect(find.text('GEÇEN HAFTA · 16–20 KASIM'), findsOneWidget);
    expect(find.text('9–13 KASIM'), findsOneWidget);

    expect(find.text('Usta Dürüm'), findsOneWidget);
    expect(find.text('Dışarı 6–3'), findsOneWidget);
    expect(find.text('★ 4,3'), findsOneWidget);
    expect(find.text('⭐'), findsOneWidget);
    expect(find.text('Yemekhane 5–3 · kötü hava'), findsOneWidget);
    expect(
      find.text('Dışarı 7–2 · eşitlik: en uzun süredir gidilmeyen'),
      findsOneWidget,
    );
    expect(find.text('Dışarı kazandı, yer yoktu → yemekhane'), findsOneWidget);
    expect(find.text('Karar çıkmadı'), findsOneWidget);
  });

  testWidgets('filters', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Yemekhane').first);
    await tester.pumpAndSettle();
    expect(find.text('Usta Dürüm'), findsNothing);
    expect(find.text('Yemekhane 5–3 · kötü hava'), findsOneWidget);
    expect(find.text('Dışarı kazandı, yer yoktu → yemekhane'), findsOneWidget);

    await tester.ensureVisible(find.text('Süper beğenim kazandı'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Süper beğenim kazandı'));
    await tester.pumpAndSettle();
    expect(find.text('Usta Dürüm'), findsOneWidget);
    expect(find.text('Karar çıkmadı'), findsNothing);
  });

  testWidgets('a day opens with scores, vetoes and ratings', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Usta Dürüm'));
    await tester.pumpAndSettle();

    expect(repo.detailsFor, [1]);
    expect(find.text('1. ADIM · YEMEKHANE / DIŞARI'), findsOneWidget);
    expect(find.text('⭐ Can'), findsOneWidget);
    expect(find.text('🚫 veto · Ayşe'), findsOneWidget);
    expect(find.text('−2'), findsOneWidget, reason: 'vetoed: score − 2');
    expect(find.text('Mantı Evi'), findsOneWidget);
    expect(find.text('Kebapçı Sıfır'), findsNothing);
    expect(find.text('Değerlendirme'), findsOneWidget);
    expect(find.text('4 kişi değerlendirdi'), findsOneWidget);
    expect(
      find.text('Nedenler: Servis yavaştı ×2, Pahalı'),
      findsOneWidget,
    );
    expect(find.text('“Çok bekledik”'), findsOneWidget);
  });

  testWidgets('a cafeteria day shows the menu, not place scores', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Yemekhane 5–3 · kötü hava'));
    await tester.pumpAndSettle();

    expect(
      find.text('Dışarı kazanmadığı için yer oyları sayılmadı.'),
      findsOneWidget,
    );
    expect(find.text('⭐ Can'), findsNothing);
    expect(find.text('Yemekhane menüsü: Ezogelin, Tavuk sote'), findsOneWidget);
  });

  testWidgets('holiday and closed days: a grey bowl, no day sheet', (
    tester,
  ) async {
    final repo = await _pump(
      tester,
      days: [
        _days.first,
        HistoryDay.fromJson({
          'poll_id': null,
          'poll_date': '2026-11-19',
          'skip_kind': 'holiday',
          'skip_name_tr': 'Cumhuriyet Bayramı',
          'skip_name_en': 'Republic Day',
        }),
        HistoryDay.fromJson({
          'poll_id': null,
          'poll_date': '2026-11-18',
          'skip_kind': 'closed',
          'skip_name_tr': null,
          'skip_name_en': null,
        }),
        _days.last,
      ],
    );
    expect(find.text('Resmî tatil'), findsOneWidget);
    expect(find.text('Cumhuriyet Bayramı · Anket açılmadı'), findsOneWidget);
    expect(find.text('Ofis kapalı'), findsOneWidget);
    expect(find.text('Anket açılmadı'), findsOneWidget);
    // Holiday, closed and no-decision rows show the logo at rest.
    expect(find.byType(LunchlyBowl), findsNWidgets(3));

    await tester.tap(find.text('Resmî tatil'));
    await tester.pump();
    expect(find.text('Tatil günü: anket açılmadı.'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(repo.detailsFor, isEmpty);
    expect(find.text('1. ADIM · YEMEKHANE / DIŞARI'), findsNothing);

    await tester.tap(find.text('Dışarı').first);
    await tester.pumpAndSettle();
    expect(find.text('Resmî tatil'), findsNothing);
    expect(find.text('Ofis kapalı'), findsNothing);
  });

  testWidgets('empty history', (tester) async {
    await _pump(tester, days: const []);
    expect(find.text('Henüz geçmiş yok'), findsOneWidget);
  });
}
