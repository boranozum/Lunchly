import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/push_notifications.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/rating/rating_repository.dart';
import 'package:lunchly/features/rating/rating_sheet.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Usta Dürüm had a 5★ and a 1★ before today; 3 people went.
class _FakeRatings extends RatingRepository {
  _FakeRatings()
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  int? mine;
  final calls = <(int?, Set<RatingReason>, String?)>[];

  RatingSummary get _summary {
    final stars = mine != null && mine! > 0 ? mine : null;
    return RatingSummary(
      pollId: 7,
      rateable: true,
      placeName: 'Usta Dürüm',
      myStars: mine,
      going: 3,
      count: stars == null ? 0 : 1,
      average: stars?.toDouble(),
      distribution: [for (var n = 1; n <= 5; n++) n == stars ? 1 : 0],
      placeCount: 2 + (stars == null ? 0 : 1),
      placeAverage: (6 + (stars ?? 0)) / (2 + (stars == null ? 0 : 1)),
    );
  }

  @override
  Future<RatingSummary> summary(int pollId) async => _summary;

  @override
  Future<RatingSummary> rate(
    int pollId,
    int? stars, {
    Set<RatingReason> reasons = const {},
    String? note,
  }) async {
    calls.add((stars, {...reasons}, note));
    mine = stars;
    return _summary;
  }
}

Future<_FakeRatings> _pump(WidgetTester tester) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  final repo = _FakeRatings();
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
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: RatingCard(pollId: 7, repository: repo),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('4★ from the card saves and shows the group result', (
    tester,
  ) async {
    final repo = await _pump(tester);
    expect(find.text('Usta Dürüm nasıldı?'), findsOneWidget);
    for (final label in ['Kötü', 'İdare eder', 'İyi', 'Çok iyi', 'Harika']) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('Çok iyi'));
    await tester.pumpAndSettle();

    expect(repo.calls.single.$1, 4);
    expect(find.text('Teşekkürler!'), findsOneWidget);
    expect(find.text('Ne daha iyi olabilirdi?'), findsNothing);
    expect(find.text('1/3 kişi oy verdi'), findsOneWidget);
    expect(find.text('★ 4,0'), findsOneWidget);
    expect(find.text('★ 3,0 → 3,3'), findsOneWidget);

    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(find.text('Usta Dürüm için “Çok iyi” dedin'), findsOneWidget);
  });

  testWidgets('2★ asks what could be better, then sends reasons and a note', (
    tester,
  ) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('İdare eder'));
    await tester.pumpAndSettle();

    expect(find.text('Ne daha iyi olabilirdi?'), findsOneWidget);
    await tester.tap(find.text('Servis yavaştı'));
    await tester.enterText(find.byType(TextField), 'Çok bekledik');
    await tester.tap(find.text('Gönder'));
    await tester.pumpAndSettle();

    expect(repo.calls.map((c) => c.$1), [2, 2]);
    expect(repo.calls.last.$2, {RatingReason.slow});
    expect(repo.calls.last.$3, 'Çok bekledik');
    expect(find.text('Not aldık'), findsOneWidget);
  });

  testWidgets('3★ asks for reasons but isn\'t a low rating', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('İyi'));
    await tester.pumpAndSettle();
    expect(find.text('Ne daha iyi olabilirdi?'), findsOneWidget);

    await tester.tap(find.text('Geç'));
    await tester.pumpAndSettle();
    expect(repo.calls.single.$1, 3);
    expect(find.text('Teşekkürler!'), findsOneWidget);
    expect(find.text('Not aldık'), findsNothing);
  });

  testWidgets('didn\'t go, then change my vote', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Gitmedim'));
    await tester.pumpAndSettle();
    expect(repo.calls.single.$1, notWentAnswer);
    expect(find.text('Anlaşıldı'), findsOneWidget);

    await tester.tap(find.text('Oyumu değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Harika').last);
    await tester.pumpAndSettle();
    expect(repo.mine, 5);
    expect(find.text('Teşekkürler!'), findsOneWidget);
  });

  testWidgets('a tapped rating notification opens the sheet', (tester) async {
    PushNotifications.instance.pendingRating.value = 7;
    addTearDown(() => PushNotifications.instance.pendingRating.value = null);
    await _pump(tester);

    expect(find.text('Sonra'), findsOneWidget);
    expect(PushNotifications.instance.pendingRating.value, isNull);
  });
}
