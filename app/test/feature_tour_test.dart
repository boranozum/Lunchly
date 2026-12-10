import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/poll/result_view.dart';
import 'package:lunchly/features/whats_new/feature_tour.dart';
import 'package:lunchly/features/whats_new/release_notes.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

TourPage _page(
  String id,
  TourAudience audience, {
  String action = 'next',
  String art = 'car_seats',
  String? skipIf,
}) => TourPage(
  audience: audience,
  art: art,
  action: action,
  skipIf: skipIf,
  texts: {
    'tr': {
      'eyebrow': 'E $id',
      'title': 'Başlık $id',
      'body': 'Gövde $id',
      'cta': 'Düğme $id',
    },
    'en': {
      'eyebrow': 'E $id',
      'title': 'Title $id',
      'body': 'Body $id',
      'cta': 'Button $id',
    },
  },
);

final _admin = _page(
  'admin',
  TourAudience.admin,
  action: 'transport',
  skipIf: 'car_seats_enabled',
);
final _member = _page('member', TourAudience.member);
final _car = _page(
  'car',
  TourAudience.all,
  action: 'car_profile',
  skipIf: 'has_car',
);

ReleaseNote _note(List<TourPage> tour) => ReleaseNote(
  build: 8,
  version: '1.0.0',
  date: DateTime(2026, 11, 28),
  items: const [],
  tour: tour,
);

Widget _app(Widget home) => MaterialApp(
  theme: buildTheme(Brightness.light),
  locale: const Locale('tr'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  group('which tour pages apply', () {
    List<TourPage> pages({
      bool admin = true,
      bool carsOn = false,
      bool hasCar = false,
    }) => tourPagesFor(
      [
        _note([_admin, _member, _car]),
      ],
      admin: admin,
      carSeatsEnabled: carsOn,
      hasCar: hasCar,
    );

    test('admins get the admin page, members the member page', () {
      expect(pages(), [_admin, _car]);
      expect(pages(admin: false), [_member, _car]);
    });

    test('a page is left out when its skip_if already holds', () {
      expect(pages(carsOn: true), [_car]);
      expect(pages(hasCar: true), [_admin]);
      expect(pages(carsOn: true, hasCar: true), isEmpty);
    });

    test('several builds: oldest first', () {
      final older = _page('older', TourAudience.all);
      final notes = [
        _note([_car]),
        ReleaseNote(
          build: 7,
          version: '1.0.0',
          date: DateTime(2026, 11, 27),
          items: const [],
          tour: [older],
        ),
      ];
      expect(
        tourPagesFor(notes, admin: true, carSeatsEnabled: false, hasCar: false),
        [older, _car],
      );
    });
  });

  group('tour screen', () {
    Future<List<String>> pump(
      WidgetTester tester,
      List<TourPage> pages, {
      Future<void> Function(BuildContext)? onTransport,
    }) async {
      final calls = <String>[];
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => FeatureTourScreen.show(
                  context,
                  pages: pages,
                  note: _note(pages),
                  myName: 'Boran',
                  actions: TourActions(
                    onTransport:
                        onTransport ?? (_) async => calls.add('transport'),
                    onCarProfile: (_) async => calls.add('car'),
                    onGroupSheet: (_) async => calls.add('group'),
                  ),
                  group: const Group(
                    id: 'g2',
                    name: 'Yazılım Ekibi',
                    inviteCode: 'R8TW2HC5VE',
                  ),
                ),
                child: const Text('aç'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      return calls;
    }

    testWidgets('the main button runs the action, then goes on', (
      tester,
    ) async {
      final calls = await pump(tester, [_admin, _car]);
      expect(find.text('Yenilikler · Sürüm 1.0.0 (8)'), findsOneWidget);
      expect(find.text('Başlık admin'), findsOneWidget);
      expect(find.bySemanticsLabel('Sayfa 1 / 2'), findsOneWidget);

      await tester.tap(find.text('Düğme admin'));
      await tester.pumpAndSettle();
      expect(calls, ['transport']);
      expect(find.text('Başlık car'), findsOneWidget);

      await tester.tap(find.text('Düğme car'));
      await tester.pumpAndSettle();
      expect(calls, ['transport', 'car']);
      expect(find.byType(FeatureTourScreen), findsNothing);
    });

    testWidgets('"Sonra" goes on without the action; the last page leads '
        'to the other updates', (tester) async {
      final calls = await pump(tester, [_admin, _car]);
      await tester.tap(find.text('Sonra'));
      await tester.pumpAndSettle();
      expect(find.text('Başlık car'), findsOneWidget);
      await tester.tap(find.text('Diğer yenilikler'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.byType(FeatureTourScreen), findsNothing);
    });

    testWidgets('watcher page (design 158): one page, opens the group sheet', (
      tester,
    ) async {
      final watch = _page(
        'watch',
        TourAudience.all,
        art: 'watcher',
        action: 'group_sheet',
      );
      final calls = await pump(tester, [watch]);
      expect(find.text('Yazılım Ekibi'), findsOneWidget);
      expect(find.text('Genelde katılmıyorum'), findsOneWidget);
      expect(find.text('Sen izliyorsun · sonuç yine gelir'), findsOneWidget);
      // One page: no dots; the second button leads to the other updates.
      expect(find.bySemanticsLabel(RegExp('Sayfa')), findsNothing);
      expect(find.text('Diğer yenilikler'), findsOneWidget);

      await tester.tap(find.text('Düğme watch'));
      await tester.pumpAndSettle();
      expect(calls, ['group']);
      expect(find.byType(FeatureTourScreen), findsNothing);
    });

    testWidgets('"Geç" skips the rest', (tester) async {
      final calls = await pump(tester, [_admin, _car]);
      await tester.tap(find.text('Geç'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.byType(FeatureTourScreen), findsNothing);
    });

    testWidgets('a "Devam" page has no second button', (tester) async {
      await pump(tester, [_member, _car]);
      expect(find.text('Düğme member'), findsOneWidget);
      expect(find.text('Sonra'), findsNothing);
      await tester.tap(find.text('Düğme member'));
      await tester.pumpAndSettle();
      expect(find.text('Başlık car'), findsOneWidget);
    });

    testWidgets('the tour waits for the action before going on', (
      tester,
    ) async {
      var done = false;
      await pump(
        tester,
        [_admin, _car],
        onTransport: (_) async {
          await Future<void>.delayed(const Duration(seconds: 1));
          done = true;
        },
      );
      await tester.tap(find.text('Düğme admin'));
      await tester.pump();
      expect(find.text('Başlık admin'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(find.text('Başlık car'), findsOneWidget);
    });
  });

  group('cars-off card on the result', () {
    Future<int> pump(WidgetTester tester, DateTime day) async {
      var opened = 0;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: CarsOffTip(groupId: 'g1', day: day, onOpen: () => opened++),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return opened;
    }

    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('shows how Lunchly could pick drivers, with the switch', (
      tester,
    ) async {
      var opened = 0;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: CarsOffTip(
              groupId: 'g1',
              day: DateTime(2026, 12, 1),
              onOpen: () => opened++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Arabayla gidiyorsunuz'), findsOneWidget);
      await tester.tap(find.text('Ulaşım’da aç'));
      expect(opened, 1);
    });

    testWidgets('dismissed for good', (tester) async {
      await pump(tester, DateTime(2026, 12, 1));
      await tester.tap(find.byTooltip('Bir daha gösterme'));
      await tester.pumpAndSettle();
      expect(find.text('Arabayla gidiyorsunuz'), findsNothing);

      await pump(tester, DateTime(2026, 12, 2));
      expect(find.text('Arabayla gidiyorsunuz'), findsNothing);
    });

    testWidgets('on at most 3 drive days; the same day again still counts '
        'as one', (tester) async {
      for (final d in [1, 1, 2, 3]) {
        await pump(tester, DateTime(2026, 12, d));
        expect(find.text('Arabayla gidiyorsunuz'), findsOneWidget);
      }
      await pump(tester, DateTime(2026, 12, 4));
      expect(find.text('Arabayla gidiyorsunuz'), findsNothing);
    });
  });
}
