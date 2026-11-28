import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/core/widgets.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/home/car_sheet.dart';
import 'package:lunchly/features/places/places_repository.dart';
import 'package:lunchly/features/poll/cars_view.dart';
import 'package:lunchly/features/poll/poll_repository.dart';
import 'package:lunchly/features/poll/result_view.dart';
import 'package:lunchly/features/poll/step2_view.dart';
import 'package:lunchly/features/poll/today_controller.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Cars & seats (F-35): the seat map, the driver's banner, "Yola çıkıyoruz",
// the not-enough-cars result, the open-poll warning and Profile › Araba.

const _group = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');

Profile _person(String id, String name, {int? car}) => Profile(
  id: id,
  displayName: name,
  locale: 'tr',
  avatarColor: 'terracotta',
  carSeats: car,
);

final _members = [
  _person('u1', 'Boran'),
  _person('u2', 'Ayşe'),
  _person('u3', 'Can', car: 4),
  _person('u4', 'Deniz'),
];

final _kebap = Place(
  id: 1,
  name: 'Kebapçı Halil',
  driveMinutes: 12,
  travelMode: TravelMode.drive,
);

/// Tuesday 24 November 2026, 11:50.
final _now = DateTime(2026, 11, 24, 11, 50);

SupabaseClient _client() => SupabaseClient(
  'http://localhost',
  'test',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

class _FakePolls extends PollRepository {
  _FakePolls(this.myId) : super(_client());

  @override
  final String myId;

  Poll poll = Poll(
    id: 7,
    opensAt: DateTime(2026, 11, 24, 10, 30),
    closesAt: DateTime(2026, 11, 24, 11, 45),
    isClosed: true,
    outcome: PollOutcome.outside,
    winnerPlaceId: 1,
    closedAt: DateTime(2026, 11, 24, 11, 45),
  );
  Approvals approvals = {
    1: {'u1': false, 'u2': false, 'u3': false, 'u4': false},
  };
  CarDay cars = CarDay(
    drivers: [
      CarDriver(
        userId: 'u3',
        seats: 4,
        pickOrder: 1,
        rule: DriverRule.lastDrove,
        lastDrove: DateTime(2026, 11, 15),
      ),
    ],
    seats: const [CarSeat(driverId: 'u3', seatNo: 1, userId: 'u2')],
    going: const {'u1': true, 'u2': true, 'u3': true, 'u4': true},
  );
  final calls = <String>[];
  List<Profile> members = _members;

  @override
  Future<TodaySnapshot> fetchToday(String groupId, DateTime today) async =>
      TodaySnapshot(
        poll: poll,
        members: members,
        votes: const {},
        absent: const {},
        skipDays: const {},
        candidates: [
          Candidate(place: _kebap, source: CandidateSource.rotation),
        ],
        approvals: approvals,
        cars: cars,
      );

  @override
  Future<void> takeSeat(int pollId, String driverId, int seatNo) async {
    calls.add('take $driverId $seatNo');
    cars = CarDay(
      drivers: cars.drivers,
      seats: [
        for (final s in cars.seats)
          if (s.userId != myId) s,
        CarSeat(driverId: driverId, seatNo: seatNo, userId: myId),
      ],
      going: cars.going,
    );
  }

  @override
  Future<void> leaveSeat(int pollId) async {
    calls.add('leave');
    cars = CarDay(
      drivers: cars.drivers,
      seats: [
        for (final s in cars.seats)
          if (s.userId != myId) s,
      ],
      going: cars.going,
    );
  }

  @override
  Future<void> setGoing(int pollId, bool going) async {
    calls.add('going $going');
    cars = CarDay(
      drivers: cars.drivers,
      seats: cars.seats,
      going: {...cars.going, myId: going},
    );
  }

  @override
  Future<void> dropCar(int pollId) async => calls.add('drop');

  @override
  Future<int> depart(int pollId) async {
    calls.add('depart');
    return 2;
  }

  @override
  VoidCallback watch(
    String groupId, {
    required int? pollId,
    required VoidCallback onChange,
  }) => () {};
}

class _FakeGroups extends GroupRepository {
  _FakeGroups() : super(_client());

  final calls = <String>[];

  @override
  Future<void> setCar(int? seats) async => calls.add('car $seats');

  @override
  Future<void> setNoCarToday(DateTime day, bool on) async =>
      calls.add('away ${day.day} $on');
}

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

Future<TodayController> _pumpResult(
  WidgetTester tester,
  _FakePolls polls, {
  bool admin = false,
}) async {
  tester.view.physicalSize =
      const Size(390, 1400) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final controller = TodayController(
    group: _group,
    polls: polls,
    groups: _FakeGroups(),
    clock: () => _now,
  );
  addTearDown(controller.dispose);
  await controller.load();
  await tester.pumpWidget(
    _app(
      ListenableBuilder(
        listenable: controller,
        builder: (_, _) => Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ResultView(
              controller: controller,
              repository: _FakeGroups(),
              isAdmin: admin,
            ),
          ),
          bottomNavigationBar: CarDriverFooter.applies(controller)
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: CarDriverFooter(controller: controller),
                )
              : null,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  test('Turkish genitive follows vowel harmony', () {
    expect(
      [
        for (final n in ['Can', 'Ayşe', 'Mehmet', 'İpek', 'Deniz', 'Ufuk'])
          turkishGenitive(n),
      ],
      ['Can’ın', 'Ayşe’nin', 'Mehmet’in', 'İpek’in', 'Deniz’in', 'Ufuk’un'],
    );
    expect(turkishGenitive('Gül'), 'Gül’ün');
    expect(turkishGenitive('Barış'), 'Barış’ın');
    expect(turkishGenitive('Ilgaz'), 'Ilgaz’ın');
  });

  testWidgets('a passenger sees the cars and picks, then leaves, a seat', (
    tester,
  ) async {
    final polls = _FakePolls('u1');
    await _pumpResult(tester, polls);

    expect(find.text('BUGÜN DIŞARIDAYIZ · ARABAYLA'), findsOneWidget);
    expect(find.text('Arabayla 12 dk · 4 puan'), findsOneWidget);
    expect(find.text('ARABALAR'), findsOneWidget);
    expect(find.text('4 kişi geliyor · 4 koltuk'), findsOneWidget);
    expect(find.text('Can’ın arabası'), findsOneWidget);
    expect(find.text('2/4'), findsOneWidget);
    // The breakdown is left out on a driving day.
    expect(find.text('NASIL KARAR VERİLDİ'), findsNothing);
    expect(find.text('Seçildi: en son 9 gün önce aldı'), findsOneWidget);
    expect(find.text('Koltuk seçmedi: Sen, Deniz'), findsOneWidget);
    // Not a driver or an admin: no departure button.
    expect(find.text('Yola çıkıyoruz'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Arka koltuk, boş').first);
    await tester.pumpAndSettle();
    expect(polls.calls, ['take u3 2']);
    expect(find.text('Koltuk seçmedi: Deniz'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Arka koltuk, senin'));
    await tester.pumpAndSettle();
    expect(polls.calls, ['take u3 2', 'leave']);

    // Someone else's seat can't be taken.
    await tester.tap(find.bySemanticsLabel('Ön yolcu koltuğu, Ayşe'));
    await tester.pumpAndSettle();
    expect(polls.calls, ['take u3 2', 'leave']);
  });

  testWidgets('"Bugün gelmiyorum" and back', (tester) async {
    final polls = _FakePolls('u1');
    await _pumpResult(tester, polls);
    await tester.tap(find.text('Bugün gelmiyorum'));
    await tester.pumpAndSettle();
    expect(polls.calls, ['going false']);
    expect(
      find.text('Gelenler listesinden çıktın; koltuğun boşaldı.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Ben de geliyorum'));
    await tester.pumpAndSettle();
    expect(polls.calls, ['going false', 'going true']);
  });

  testWidgets('the driver sees why, departs and can drop the car', (
    tester,
  ) async {
    final polls = _FakePolls('u3');
    await _pumpResult(tester, polls);

    expect(find.text('Bugün arabayı sen alıyorsun'), findsOneWidget);
    expect(
      find.text(
        'Sıra sendeydi: en son 9 gün önce aldın. Arabanda 1 kişi var, '
        '2 koltuk boş. Herkes hazır olunca “Yola çıkıyoruz” de.',
      ),
      findsOneWidget,
    );
    expect(find.text('Senin araban'), findsOneWidget);
    // Drivers don't pick seats or skip the lunch.
    expect(find.text('Bugün gelmiyorum'), findsNothing);

    await tester.tap(find.text('Yola çıkıyoruz'));
    await tester.pumpAndSettle();
    expect(polls.calls, ['depart']);
    expect(find.text('2 kişi boş koltuklara yerleştirildi.'), findsOneWidget);

    await tester.tap(find.text('Bugün alamam'));
    await tester.pumpAndSettle();
    expect(find.text('Bugün arabayı alamıyor musun?'), findsOneWidget);
    await tester.tap(find.text('Evet, bugün alamam'));
    await tester.pumpAndSettle();
    expect(polls.calls, ['depart', 'drop']);
  });

  testWidgets('three cars scroll sideways and are drawn the same length', (
    tester,
  ) async {
    final polls = _FakePolls('u1')
      ..cars = const CarDay(
        drivers: [
          CarDriver(
            userId: 'u3',
            seats: 4,
            pickOrder: 1,
            rule: DriverRule.lastDrove,
          ),
          CarDriver(
            userId: 'u2',
            seats: 2,
            pickOrder: 2,
            rule: DriverRule.lastDrove,
          ),
          CarDriver(
            userId: 'u4',
            seats: 7,
            pickOrder: 3,
            rule: DriverRule.lastDrove,
          ),
        ],
        going: {'u1': true, 'u2': true, 'u3': true, 'u4': true},
      );
    await _pumpResult(tester, polls);

    final cards = [
      for (final t in [
        'Can’ın arabası',
        'Ayşe’nin arabası',
        'Deniz’in arabası',
      ])
        find.ancestor(of: find.text(t), matching: find.byType(Semantics)).first,
    ];
    final heights = [for (final f in cards) tester.getSize(f).height];
    expect(heights.toSet(), hasLength(1));
    // The third car starts off screen, past the first two.
    final screen =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(tester.getTopLeft(cards[2]).dx, greaterThan(screen - 60));
    expect(
      find.ancestor(
        of: find.text('Deniz’in arabası'),
        matching: find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the row opens on my car when it is off screen', (tester) async {
    final polls = _FakePolls('u1')
      ..cars = const CarDay(
        drivers: [
          CarDriver(
            userId: 'u3',
            seats: 4,
            pickOrder: 1,
            rule: DriverRule.lastDrove,
          ),
          CarDriver(
            userId: 'u2',
            seats: 2,
            pickOrder: 2,
            rule: DriverRule.lastDrove,
          ),
          CarDriver(
            userId: 'u4',
            seats: 7,
            pickOrder: 3,
            rule: DriverRule.lastDrove,
          ),
        ],
        seats: [CarSeat(driverId: 'u4', seatNo: 3, userId: 'u1')],
        going: {'u1': true, 'u2': true, 'u3': true, 'u4': true},
      );
    await _pumpResult(tester, polls);
    final screen =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final mine = find
        .ancestor(
          of: find.text('Deniz’in arabası'),
          matching: find.byType(Semantics),
        )
        .first;
    expect(tester.getTopRight(mine).dx, lessThanOrEqualTo(screen));
    expect(tester.getTopLeft(mine).dx, greaterThanOrEqualTo(0));
  });

  testWidgets('no reason when every car was needed', (tester) async {
    final polls = _FakePolls('u3')
      ..cars = const CarDay(
        drivers: [
          CarDriver(
            userId: 'u3',
            seats: 4,
            pickOrder: 1,
            rule: DriverRule.onlyCars,
          ),
        ],
        going: {'u1': true, 'u3': true},
      );
    await _pumpResult(tester, polls);
    expect(find.text('Bugün arabayı sen alıyorsun'), findsOneWidget);
    expect(find.textContaining('Sıra sendeydi'), findsNothing);
  });

  testWidgets('an admin can depart without driving', (tester) async {
    final polls = _FakePolls('u1');
    await _pumpResult(tester, polls, admin: true);
    expect(find.text('Yola çıkıyoruz'), findsOneWidget);
  });

  testWidgets('not enough cars: cafeteria, with the numbers', (tester) async {
    final polls = _FakePolls('u1')
      ..poll = Poll(
        id: 7,
        opensAt: DateTime(2026, 11, 24, 10, 30),
        closesAt: DateTime(2026, 11, 24, 11, 45),
        isClosed: true,
        outcome: PollOutcome.cafeteria,
        closedAt: DateTime(2026, 11, 24, 11, 45),
        notEnoughCars: true,
        fallbackPlaceId: 1,
        fallbackGoing: 8,
        fallbackSeats: 5,
      )
      ..cars = const CarDay();
    await _pumpResult(tester, polls);
    expect(find.text('Yemekhane'), findsWidgets);
    expect(find.text('Arabalar yetmedi'), findsWidgets);
    expect(
      find.text(
        'Kebapçı Halil kazandı ama 8 kişiye 5 koltuk vardı. '
        'Kural gereği yemekhane seçildi.',
      ),
      findsOneWidget,
    );
    expect(find.text('Yemekhaneye dönüldü'), findsNothing);
    expect(find.text('ARABALAR'), findsNothing);
  });

  testWidgets('open poll: the driven-to leader warns when seats fall short', (
    tester,
  ) async {
    tester.view.physicalSize =
        const Size(390, 1400) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final polls = _FakePolls('u1')
      ..poll = Poll(
        id: 7,
        opensAt: DateTime(2026, 11, 24, 10, 30),
        closesAt: DateTime(2026, 11, 24, 12, 45),
        isClosed: false,
      )
      ..cars = const CarDay();
    final controller = TodayController(
      group: _group,
      polls: polls,
      groups: _FakeGroups(),
      clock: () => _now,
    );
    addTearDown(controller.dispose);
    await controller.load();
    // 4 going, Can's 4 seats: enough.
    expect(controller.carShortfall, isNull);

    polls.approvals = {
      1: {'u1': false, 'u2': false, 'u3': false, 'u4': false, 'u5': false},
    };
    await controller.load();
    expect(controller.carShortfall, (going: 5, seats: 4));

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: SingleChildScrollView(
            child: Step2Section(
              controller: controller,
              repository: _FakeGroups(),
              actions: Step2Actions(
                approve: (_) {},
                superLike: (_) {},
                veto: (_) {},
                propose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Koltuklar yetmiyor'), findsOneWidget);
    expect(
      find.text(
        '5 kişi uygun dedi, gelenlerin arabalarında 4 koltuk var. '
        'Böyle kapanırsa yemekhane seçilir.',
      ),
      findsOneWidget,
    );
    expect(find.text('Arabamı ekle'), findsOneWidget);
  });

  testWidgets('many approvers fit the row, the rest as "+N"', (tester) async {
    tester.view.physicalSize =
        const Size(390, 1400) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final people = [for (var i = 1; i <= 12; i++) _person('u$i', 'Kişi $i')];
    for (final superBy in [null, 'u2']) {
      final polls = _FakePolls('u1')
        ..members = people
        ..poll = Poll(
          id: 7,
          opensAt: DateTime(2026, 11, 24, 10, 30),
          closesAt: DateTime(2026, 11, 24, 12, 45),
          isClosed: false,
        )
        ..approvals = {
          1: {for (final p in people) p.id: p.id == superBy},
        }
        ..cars = const CarDay();
      final controller = TodayController(
        group: _group,
        polls: polls,
        groups: _FakeGroups(),
        clock: () => _now,
      );
      addTearDown(controller.dispose);
      await controller.load();
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Step2Section(
                key: ValueKey(superBy),
                controller: controller,
                repository: _FakeGroups(),
                actions: Step2Actions(
                  approve: (_) {},
                  superLike: (_) {},
                  veto: (_) {},
                  propose: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'super: $superBy');
      expect(find.textContaining(RegExp(r'^\+\d+$')), findsOneWidget);
    }
  });

  group('Profile › Araba', () {
    Future<_FakeGroups> open(
      WidgetTester tester, {
      required Profile profile,
      required ValueChanged<Profile?> onResult,
    }) async {
      tester.view.physicalSize =
          const Size(390, 844) * tester.view.devicePixelRatio;
      addTearDown(tester.view.reset);
      final repo = _FakeGroups();
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => onResult(
                  await CarSheet.show(
                    context,
                    profile: profile,
                    repository: repo,
                    today: _now,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Arabam var'), findsOneWidget);
      return repo;
    }

    testWidgets('tapping the backdrop closes it', (tester) async {
      await open(tester, profile: _members[0], onResult: (_) {});
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      expect(find.text('Arabam var'), findsNothing);
    });

    testWidgets('dragging the handle down closes it', (tester) async {
      await open(tester, profile: _members[0], onResult: (_) {});
      await tester.dragFrom(
        tester.getCenter(find.byType(SheetHandle)),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Arabam var'), findsNothing);
    });

    testWidgets('adding a car saves its seats', (tester) async {
      Profile? result;
      final repo = await open(
        tester,
        profile: _members[0],
        onResult: (p) => result = p,
      );
      expect(find.text('Bugün arabam yok'), findsNothing);
      await tester.tap(find.text('Arabam var'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('7'));
      await tester.tap(find.text('Bugün arabam yok'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['car 7', 'away 24 true']);
      expect(result?.carSeats, 7);
      expect(result?.hasCarOn(_now), isFalse);
    });

    testWidgets('nothing changed: closes without saving', (tester) async {
      Profile? result;
      final repo = await open(
        tester,
        profile: _members[2],
        onResult: (p) => result = p,
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      expect(result, isNull);
    });
  });

  group('"Bugün alamam" sheet', () {
    Future<void> open(WidgetTester tester, ValueChanged<bool> onResult) async {
      tester.view.physicalSize =
          const Size(390, 844) * tester.view.devicePixelRatio;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    onResult(await DropCarSheet.show(context, passengers: 3)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Bugün arabayı alamıyor musun?'), findsOneWidget);
    }

    testWidgets('tapping the backdrop closes it, not confirming', (
      tester,
    ) async {
      bool? result;
      await open(tester, (ok) => result = ok);
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      expect(find.text('Bugün arabayı alamıyor musun?'), findsNothing);
      expect(result, isFalse);
    });

    testWidgets('dragging the handle down closes it', (tester) async {
      bool? result;
      await open(tester, (ok) => result = ok);
      await tester.dragFrom(
        tester.getCenter(find.byType(SheetHandle)),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bugün arabayı alamıyor musun?'), findsNothing);
      expect(result, isFalse);
    });
  });
}
