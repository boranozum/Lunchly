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

/// Usta Dürüm had one 👍 and one 👎 before today; 3 people went.
class _FakeRatings extends RatingRepository {
  _FakeRatings()
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  LunchRating? mine;
  final calls = <(LunchRating?, Set<RatingReason>, String?)>[];

  RatingSummary get _summary => RatingSummary(
    pollId: 7,
    rateable: true,
    placeName: 'Usta Dürüm',
    myRating: mine,
    going: 3,
    ups: mine == LunchRating.up ? 1 : 0,
    downs: mine == LunchRating.down ? 1 : 0,
    placeUps: 1 + (mine == LunchRating.up ? 1 : 0),
    placeDowns: 1 + (mine == LunchRating.down ? 1 : 0),
  );

  @override
  Future<RatingSummary> summary(int pollId) async => _summary;

  @override
  Future<RatingSummary> rate(
    int pollId,
    LunchRating? rating, {
    Set<RatingReason> reasons = const {},
    String? note,
  }) async {
    calls.add((rating, {...reasons}, note));
    mine = rating;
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
  testWidgets('👍 from the card saves and shows the group result', (
    tester,
  ) async {
    final repo = await _pump(tester);
    expect(find.text('Usta Dürüm nasıldı?'), findsOneWidget);

    await tester.tap(find.text('Beğendim'));
    await tester.pumpAndSettle();

    expect(repo.calls.single.$1, LunchRating.up);
    expect(find.text('Teşekkürler!'), findsOneWidget);
    expect(find.text('1/3 kişi oy verdi'), findsOneWidget);
    expect(find.text('%50 → %67'), findsOneWidget);

    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(find.text('Usta Dürüm mekânını beğendin'), findsOneWidget);
  });

  testWidgets('👎 asks why, then sends reasons and a note', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Beğenmedim'));
    await tester.pumpAndSettle();

    expect(find.text('Neyi beğenmedin?'), findsOneWidget);
    await tester.tap(find.text('Servis yavaştı'));
    await tester.enterText(find.byType(TextField), 'Çok bekledik');
    await tester.tap(find.text('Gönder'));
    await tester.pumpAndSettle();

    expect(repo.calls.map((c) => c.$1), [LunchRating.down, LunchRating.down]);
    expect(repo.calls.last.$2, {RatingReason.slow});
    expect(repo.calls.last.$3, 'Çok bekledik');
    expect(find.text('Not aldık'), findsOneWidget);
  });

  testWidgets('didn\'t go, then change my vote', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Gitmedim'));
    await tester.pumpAndSettle();
    expect(repo.calls.single.$1, LunchRating.notWent);
    expect(find.text('Anlaşıldı'), findsOneWidget);

    await tester.tap(find.text('Oyumu değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beğendim').last);
    await tester.pumpAndSettle();
    expect(repo.mine, LunchRating.up);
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
