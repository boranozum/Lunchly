import 'dart:io' show SocketException;

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/app_theme_mode.dart';
import 'package:lunchly/core/brand.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/history/history_repository.dart';
import 'package:lunchly/features/rating/rating_repository.dart';
import 'package:lunchly/features/menu/menu_repository.dart';
import 'package:lunchly/features/home/home_screen.dart';
import 'package:lunchly/features/places/places_repository.dart';
import 'package:lunchly/features/poll/people_sheet.dart';
import 'package:lunchly/features/poll/poll_repository.dart';
import 'package:lunchly/features/poll/today_view.dart' show NotSyncedMark;
import 'package:lunchly/features/themes/theme_card.dart';
import 'package:lunchly/features/themes/theme_edge.dart';
import 'package:lunchly/features/home/group_sheet.dart';
import 'package:lunchly/features/whats_new/feature_tour.dart';
import 'package:lunchly/features/whats_new/release_notes.dart';
import 'package:lunchly/features/whats_new/whats_new_sheet.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _office = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');
const _team = Group(id: 'g2', name: 'Yazılım Ekibi', inviteCode: 'R8TW2HC5VE');
const _manual = Group(
  id: 'g1',
  name: 'Kızılay Ofis',
  inviteCode: 'K7XP4MNZ3Q',
  autoPolls: false,
);

Profile _person(String id, String name, [String color = 'terracotta']) =>
    Profile(id: id, displayName: name, locale: 'tr', avatarColor: color);

final _me = _person('u1', 'Boran');
final _members = [
  _me,
  _person('u2', 'Ayşe', 'purple'),
  _person('u3', 'Mehmet', 'green'),
  _person('u4', 'Selin', 'pink'),
];

/// Tuesday 24 November 2026, unless [day] says otherwise.
DateTime _at(int hour, int minute, {int day = 24}) =>
    DateTime(2026, 11, day, hour, minute);

SupabaseClient _client() => SupabaseClient(
  'http://localhost',
  'test',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

/// What the "server" holds for today. Both fake repositories share it.
class _Server {
  /// Seats passed to set_car.
  final cars = <int?>[];

  final savedNames = <String>[];
  Poll? poll;
  final votes = <String, Step1Choice>{'u2': Step1Choice.cafeteria};
  final absent = <String>{'u4'};
  final skipDays = <DateTime, SkipDay>{};
  final cast = <Step1Choice>[];
  final absentCalls = <bool>[];

  /// Away by default ("Genelde katılmıyorum"), joined today, and the calls.
  final watchers = <String>{};
  final joined = <String>{};
  final watcherCalls = <bool>[];
  int joinCalls = 0;

  /// What the server does on any poll action: a watcher joins for the day.
  void joinOnVote() {
    absent.remove('u1');
    if (watchers.contains('u1')) joined.add('u1');
  }

  int forceCloses = 0;
  Object? voteError;

  /// nudge_waiting calls (F-27), and an error to raise instead.
  int nudges = 0;
  Object? nudgeError;

  /// open_poll calls: (opensAt, closesAt, placeIds).
  final opened = <(DateTime?, DateTime, List<int>?)>[];
  int cancels = 0;

  /// No connection: every request fails like a dropped network would.
  bool offline = false;
  void checkOnline() {
    if (offline) throw const SocketException('Failed host lookup');
  }

  /// The server answers, but with an error.
  bool broken = false;

  /// Loading the group's places fails.
  bool placesBroken = false;

  // Step 2
  final candidates = <Candidate>[];
  final approvals = <int, Map<String, bool>>{};
  final lastVisits = <int, DateTime>{};
  final ratings = <int, double>{};
  bool superUsedThisWeek = false;
  final vetoes = <int>[];
  final proposals = <int>[];
}

Place _place(int id, String name, {String? cuisine, int? walk, int? price}) =>
    Place(
      id: id,
      name: name,
      cuisine: cuisine,
      walkMinutes: walk,
      priceLevel: price,
    );

final _usta = _place(1, 'Usta Dürüm', cuisine: 'Dürüm', walk: 6, price: 2);
final _bereket = _place(2, 'Lokanta Bereket', cuisine: 'Ev yemekleri', walk: 4);
final _pide = _place(3, 'Pide Fırını', cuisine: 'Pide', walk: 11, price: 1);

/// Usta Dürüm (favourite, Ayşe ✓), Lokanta Bereket (rotation, Mehmet ⭐),
/// Pide Fırını (proposed by Mehmet).
_Server _withShortlist(_Server server) {
  server.candidates.addAll([
    Candidate(place: _usta, source: CandidateSource.favourite),
    Candidate(place: _bereket, source: CandidateSource.rotation),
    Candidate(place: _pide, source: CandidateSource.proposal, proposedBy: 'u3'),
  ]);
  server.approvals.addAll({
    1: {'u2': false},
    2: {'u3': true},
  });
  server.lastVisits[2] = DateTime(2026, 11, 3);
  return server;
}

Poll _openPoll() =>
    Poll(id: 7, opensAt: _at(10, 30), closesAt: _at(11, 45), isClosed: false);

class _FakePolls extends PollRepository {
  _FakePolls(this.server) : super(_client());
  final _Server server;

  @override
  String get myId => 'u1';

  @override
  Future<TodaySnapshot> fetchToday(String groupId, DateTime today) async {
    server.checkOnline();
    if (server.broken) throw const PostgrestException(message: 'boom');
    return TodaySnapshot(
      poll: server.poll,
      members: _members,
      votes: {...server.votes},
      absent: {...server.absent},
      watchers: {...server.watchers},
      joined: {...server.joined},
      skipDays: {...server.skipDays},
      candidates: [...server.candidates],
      approvals: {
        for (final e in server.approvals.entries) e.key: {...e.value},
      },
      lastVisits: {...server.lastVisits},
      ratings: {...server.ratings},
      superUsedThisWeek: server.superUsedThisWeek,
    );
  }

  @override
  Future<void> setApproval(int pollId, int placeId, bool approved) async {
    server.checkOnline();
    server.joinOnVote();
    if (approved) {
      (server.approvals[placeId] ??= {})['u1'] ??= false;
    } else {
      server.approvals[placeId]?.remove('u1');
    }
  }

  @override
  Future<void> setSuperLike(int pollId, int? placeId) async {
    for (final users in server.approvals.values) {
      if (users['u1'] == true) users['u1'] = false;
    }
    if (placeId != null) (server.approvals[placeId] ??= {})['u1'] = true;
  }

  @override
  Future<void> veto(int pollId, int placeId) async {
    server.vetoes.add(placeId);
    final i = server.candidates.indexWhere((c) => c.place.id == placeId);
    final c = server.candidates[i];
    server.candidates[i] = c.copyWith(vetoedBy: [...c.vetoedBy, 'u1']);
  }

  @override
  Future<void> castStep1Vote(int pollId, Step1Choice choice) async {
    server.checkOnline();
    if (server.voteError != null) throw server.voteError!;
    server.cast.add(choice);
    server.votes['u1'] = choice;
    server.joinOnVote();
  }

  @override
  Future<void> forceClose(int pollId) async {
    server.forceCloses++;
    server.poll = Poll(
      id: pollId,
      opensAt: _at(10, 30),
      closesAt: _at(11, 45),
      isClosed: true,
      outcome: PollOutcome.cafeteria,
      closeReason: CloseReason.forced,
      closedAt: _at(11, 0),
      closedBy: 'u1',
    );
  }

  @override
  Future<int> nudgeWaiting(int pollId) async {
    if (server.nudgeError != null) throw server.nudgeError!;
    server.nudges++;
    final p = server.poll!;
    server.poll = Poll(
      id: p.id,
      opensAt: p.opensAt,
      closesAt: p.closesAt,
      isClosed: false,
      nudgedAt: _at(11, 38),
      nudgedBy: 'u1',
    );
    return 1;
  }

  @override
  Future<void> openPoll(
    String groupId, {
    required DateTime closesAt,
    DateTime? opensAt,
    List<int>? placeIds,
  }) async {
    server.opened.add((opensAt, closesAt, placeIds));
    server.poll = Poll(
      id: 8,
      opensAt: opensAt ?? _at(11, 7),
      closesAt: closesAt,
      isClosed: false,
      isManual: true,
      openedBy: 'u1',
    );
    server.candidates
      ..clear()
      ..addAll([
        for (final p in [_usta, _bereket, _pide])
          if (placeIds == null || placeIds.contains(p.id))
            Candidate(place: p, source: CandidateSource.manual),
      ]);
  }

  @override
  Future<void> cancelPoll(int pollId) async {
    server.cancels++;
    server.poll = null;
    server.candidates.clear();
  }

  @override
  VoidCallback watch(
    String groupId, {
    required int? pollId,
    required VoidCallback onChange,
  }) => () {};
}

class _FakeMenus extends MenuRepository {
  _FakeMenus() : super(_client());

  @override
  Future<Map<String, Menu>> fetchMenus(
    List<String> groupIds,
    DateTime day,
  ) async => {};
}

class _FakePlaces extends PlacesRepository {
  _FakePlaces(this.server) : super(_client());
  final _Server server;

  @override
  Future<List<Place>> fetchPlaces(String groupId) async {
    if (server.placesBroken) throw const PostgrestException(message: 'boom');
    return [
      _usta,
      _bereket,
      _pide,
      _place(4, 'Çorbacı Ömer', cuisine: 'Çorba', walk: 3),
    ];
  }

  @override
  Future<Map<int, PlaceStats>> fetchStats(String groupId) async => {
    1: PlaceStats(visits: [DateTime(2026, 11, 20)]),
  };

  @override
  Future<void> propose(int pollId, int placeId) async {
    server.proposals.add(placeId);
    server.candidates.add(
      Candidate(
        place: _place(4, 'Çorbacı Ömer', cuisine: 'Çorba', walk: 3),
        source: CandidateSource.proposal,
        proposedBy: 'u1',
      ),
    );
  }
}

class _FakeGroups extends GroupRepository {
  _FakeGroups(this.server) : super(_client());
  final _Server server;

  @override
  Future<void> setCar(int? seats) async => server.cars.add(seats);

  @override
  Future<Map<String, int>> fetchMemberCounts(Iterable<String> groupIds) async =>
      {'g1': 4, 'g2': 14};

  @override
  Future<int> countPlaces(String groupId) async => 24;

  @override
  Future<Profile> saveMyProfile({
    required String displayName,
    required String locale,
    required String avatarColor,
  }) async {
    server.savedNames.add(displayName);
    return Profile(
      id: 'u1',
      displayName: displayName,
      locale: locale,
      avatarColor: avatarColor,
    );
  }

  @override
  Future<bool> isAbsent(String groupId, DateTime day) async =>
      server.absent.contains('u1');

  @override
  Future<void> setAbsent(String groupId, DateTime day, bool absent) async {
    server.absentCalls.add(absent);
    if (absent) {
      server.absent.add('u1');
      server.joined.remove('u1');
      server.votes.remove('u1');
    } else {
      server.absent.remove('u1');
    }
  }

  @override
  Future<DayStatus> fetchDayStatus(String groupId, DateTime day) async =>
      DayStatus(
        absent: server.absent.contains('u1'),
        watcher: server.watchers.contains('u1'),
        joined: server.joined.contains('u1'),
      );

  @override
  Future<void> joinDay(String groupId, DateTime day) async {
    server.joinCalls++;
    server.absent.remove('u1');
    server.joined.add('u1');
  }

  @override
  Future<void> setAwayByDefault(String groupId, bool on) async {
    server.watcherCalls.add(on);
    if (on) {
      server.watchers.add('u1');
      if (server.votes.containsKey('u1')) server.joined.add('u1');
    } else {
      server.watchers.remove('u1');
      server.joined.remove('u1');
    }
  }
}

void _fakeNotificationPermission() {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    return call.method == 'checkPermissionStatus' ? 1 : null; // granted
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

Future<List<Group>> _pump(
  WidgetTester tester,
  _Server server, {
  DateTime? now,
  String role = 'admin',
  Group group = _office,
  bool openGroupSheet = false,
  // On by default: the open poll's steam dots loop forever otherwise, and
  // pumpAndSettle would never return. They still show, at rest.
  bool reduceMotion = true,
  // Off to keep what an earlier pump saved on the device (F-103 cache).
  bool resetPrefs = true,
  ReleaseNotesService? releaseNotes,
  VoidCallback? onGroupsChanged,
  // Bumping it replaces the home screen, as reloading the groups does.
  ValueNotifier<int>? homeGeneration,
}) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  if (resetPrefs) SharedPreferences.setMockInitialValues({});
  _fakeNotificationPermission();
  final selected = <Group>[];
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
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: ValueListenableBuilder<int>(
        valueListenable: homeGeneration ?? ValueNotifier(0),
        builder: (context, generation, _) => HomeScreen(
          key: ValueKey(generation),
          profile: _me,
          memberships: [
            Membership(group: group, role: role),
            const Membership(group: _team, role: 'member'),
          ],
          active: Membership(group: group, role: role),
          repository: _FakeGroups(server),
          pollRepository: _FakePolls(server),
          placesRepository: _FakePlaces(server),
          menuRepository: _FakeMenus(),
          historyRepository: HistoryRepository(_client()),
          ratingRepository: RatingRepository(_client()),
          onGroupSelected: selected.add,
          onGroupsChanged: onGroupsChanged ?? () {},
          openGroupSheet: openGroupSheet,
          releaseNotes: releaseNotes,
          clock: () => now ?? _at(11, 7),
        ),
      ),
    ),
  );
  if (reduceMotion) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }
  return selected;
}

/// Opens the group sheet from the header pill.
Future<void> _openGroupSheet(WidgetTester tester) async {
  await tester.tap(
    find.bySemanticsLabel('Kızılay Ofis: grup ayarları ve grup değiştirme'),
  );
  await tester.pumpAndSettle();
}

/// Lets the controller's debounced reload run.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

Finder _rich(String text) => find.textContaining(text, findRichText: true);

/// The logo's steam dots in the time pill: the open-poll indicator.
Finder get _liveDots => find.byType(LunchlyDots);

void main() {
  group('open poll', () {
    testWidgets('header, voters and tiles', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);

      expect(find.text('Salı, 24 Kasım'), findsOneWidget);
      expect(find.text('11:45'), findsOneWidget);
      expect(find.text('· 38 dk'), findsOneWidget);
      // Selin is out: 3 available, Ayşe voted.
      expect(_rich('1/3 oy verdi · Selin katılmıyor'), findsOneWidget);
      expect(find.text('1 · YEMEKHANE Mİ, DIŞARI MI?'), findsOneWidget);
      expect(find.bySemanticsLabel('Yemekhane, 1 oy'), findsOneWidget);
      expect(find.bySemanticsLabel('Dışarı, 0 oy'), findsOneWidget);
    });

    testWidgets('tapping the voters row lists who voted and who is out', (
      tester,
    ) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);

      await tester.tap(_rich('1/3 oy verdi'));
      await tester.pumpAndSettle();

      final sheet = find.byType(PeopleSheet);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('Kimler var?'), findsOneWidget);
      expect(
        inSheet('1 oy verdi · 2 bekleniyor · 1 katılmıyor'),
        findsOneWidget,
      );
      expect(inSheet('OY VERDİ · 1'), findsOneWidget);
      expect(inSheet('Ayşe'), findsOneWidget);
      expect(inSheet('Yemekhane'), findsOneWidget);
      expect(inSheet('HENÜZ OY VERMEDİ · 2'), findsOneWidget);
      expect(inSheet('Sen'), findsOneWidget);
      expect(inSheet('Oy vermedin'), findsOneWidget);
      expect(inSheet('Mehmet'), findsOneWidget);
      expect(inSheet('Bekleniyor'), findsOneWidget);
      expect(inSheet('BUGÜN KATILMIYOR · 1'), findsOneWidget);
      expect(inSheet('Selin'), findsOneWidget);
      expect(
        inSheet('Oylar grupta herkese açık. Anket kapanana kadar değişebilir.'),
        findsOneWidget,
      );
    });

    testWidgets('my vote shows in the sheet with my choice', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);
      await tester.tap(find.text('Dışarı'));
      await _settle(tester);

      await tester.tap(_rich('2/3 oy verdi'));
      await tester.pumpAndSettle();

      final sheet = find.byType(PeopleSheet);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('OY VERDİ · 2'), findsOneWidget);
      expect(inSheet('Sen'), findsOneWidget);
      expect(inSheet('Dışarı'), findsOneWidget);
      expect(inSheet('HENÜZ OY VERMEDİ · 1'), findsOneWidget);
      expect(inSheet('Oy vermedin'), findsNothing);
    });

    testWidgets('steam dots stand in for the clock while voting', (
      tester,
    ) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);

      expect(_liveDots, findsOneWidget);
      expect(find.byIcon(Icons.schedule), findsNothing);
      // The pill still reads its status; the dots add nothing to it.
      final pill = tester.getSemantics(find.bySemanticsLabel('Anket saatleri'));
      expect(pill.value, '11:45 · 38 dk');
      expect(pill.childrenCount, 0);
    });

    testWidgets('the dots loop unless motion is reduced', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server, reduceMotion: false);

      expect(_liveDots, findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testWidgets('the dots stay while I am out today', (tester) async {
      final server = _Server()
        ..poll = _openPoll()
        ..absent.add('u1');
      await _pump(tester, server);

      expect(find.text('Bugün katılmıyorsun'), findsOneWidget);
      expect(_liveDots, findsOneWidget);
      expect(find.byIcon(Icons.schedule), findsNothing);
    });

    testWidgets('voting shows right away and is saved', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);

      await tester.tap(find.text('Dışarı'));
      await tester.pump();
      expect(find.bySemanticsLabel('Dışarı, 1 oy'), findsOneWidget);
      expect(server.cast, [Step1Choice.outside]);
      await _settle(tester);
      expect(_rich('2/3 oy verdi'), findsOneWidget);
    });

    testWidgets('a vote the server rejects is undone', (tester) async {
      final server = _Server()
        ..poll = _openPoll()
        ..voteError = const PostgrestException(message: 'poll_closed');
      await _pump(tester, server);

      await tester.tap(find.text('Dışarı'));
      await tester.pump();
      await _settle(tester);
      expect(find.bySemanticsLabel('Dışarı, 0 oy'), findsOneWidget);
      expect(find.text('Anket kapandı; oyun kaydedilmedi.'), findsOneWidget);
    });

    testWidgets('going out, then back in', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);

      await tester.scrollUntilVisible(find.text('Bugün katılmıyorum'), 200);
      await tester.tap(find.text('Bugün katılmıyorum'));
      await _settle(tester);
      expect(server.absentCalls, [true]);
      await tester.scrollUntilVisible(find.text('Katılıyorum'), -200);
      expect(find.text('Bugün katılmıyorsun'), findsOneWidget);
      expect(_rich('Sen ve Selin katılmıyorsunuz'), findsOneWidget);
      expect(_liveDots, findsOneWidget);

      // Voting is blocked while out.
      await tester.tap(find.text('Yemekhane'));
      await tester.pumpAndSettle();
      expect(server.cast, isEmpty);
      expect(find.textContaining('“Katılıyorum”a dokun'), findsOneWidget);

      await tester.tap(find.text('Katılıyorum'));
      await _settle(tester);
      expect(server.absentCalls, [true, false]);
      expect(find.text('Bugün katılmıyorsun'), findsNothing);
      expect(_liveDots, findsOneWidget);
    });

    testWidgets('admin closes the poll from the group sheet', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);

      await _openGroupSheet(tester);
      await tester.ensureVisible(find.text('Anketi şimdi kapat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anketi şimdi kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Anket şimdi kapansın mı?'), findsOneWidget);
      await tester.tap(find.text('Kapat'));
      await tester.pumpAndSettle();

      expect(server.forceCloses, 1);
      expect(find.text('BUGÜN YEMEKHANEDEYİZ'), findsOneWidget);
      expect(_liveDots, findsNothing);
      expect(find.text('Anket erken kapatıldı'), findsOneWidget);
      expect(
        find.text(
          'Anketi erken kapattın (11:00). O ana kadar verilen oylar sayıldı.',
        ),
        findsOneWidget,
      );
      expect(find.text('Afiyet olsun!'), findsOneWidget);
    });
  });

  group('watcher: away by default (frames 153–157)', () {
    testWidgets('a watcher is not counted; a vote joins for today', (
      tester,
    ) async {
      final server = _Server()
        ..poll = _openPoll()
        ..watchers.add('u1');
      await _pump(tester, server);

      expect(find.text('Bu grupta izleyicisin'), findsOneWidget);
      // Ayşe voted; Mehmet waits; Selin is out; I'm watching.
      expect(_rich('1/2 oy verdi'), findsOneWidget);
      expect(_rich('Sen izliyorsun · Selin katılmıyor'), findsOneWidget);
      expect(find.text('Bugün katılmıyorum'), findsNothing);

      await tester.tap(find.text('Dışarı'));
      await tester.pump();
      expect(
        find.text('Bugün katılıyorsun. Yarın yine izleyici olursun.'),
        findsOneWidget,
      );
      await _settle(tester);
      expect(server.cast, [Step1Choice.outside]);
      expect(server.joined, {'u1'});
      expect(find.text('Bu grupta izleyicisin'), findsNothing);
      expect(find.text('Yarın yine izleyici olursun.'), findsOneWidget);
      expect(_rich('2/3 oy verdi'), findsOneWidget);
    });

    testWidgets('"Bugün katılıyorum" joins without voting', (tester) async {
      final server = _Server()
        ..poll = _openPoll()
        ..watchers.add('u1');
      await _pump(tester, server);

      await tester.tap(find.text('Bugün katılıyorum'));
      await _settle(tester);
      expect(server.joinCalls, 1);
      expect(server.absentCalls, isEmpty);
      expect(find.text('Bugün katılıyorsun'), findsOneWidget);
      expect(_rich('1/3 oy verdi'), findsOneWidget);
    });

    testWidgets('turned on from the group sheet', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);
      await _openGroupSheet(tester);

      expect(find.text('Bugün katılmıyorum'), findsOneWidget);
      await tester.tap(find.text('Genelde katılmıyorum'));
      await tester.pumpAndSettle();
      expect(server.watcherCalls, [true]);
      expect(
        find.text('İzleyici oldun. Oy verdiğin gün katılmış sayılırsın.'),
        findsOneWidget,
      );
      // The today row turns into "Bugün katılıyorum", off.
      // The Today banner behind the sheet shows it too.
      expect(find.text('Bugün katılmıyorum'), findsNothing);
      expect(find.text('Bugün katılıyorum'), findsNWidgets(2));
      final today = tester.widget<Switch>(find.byType(Switch).first);
      expect(today.value, isFalse);

      // Joining from the sheet.
      await tester.tap(find.text('Bugün katılıyorum').last);
      await tester.pumpAndSettle();
      expect(server.joinCalls, 1);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
      await _settle(tester);
    });

    testWidgets('turned on after voting keeps today joined', (tester) async {
      final server = _Server()
        ..poll = _openPoll()
        ..votes['u1'] = Step1Choice.outside;
      await _pump(tester, server);
      await _openGroupSheet(tester);

      await tester.tap(find.text('Genelde katılmıyorum'));
      await tester.pumpAndSettle();
      expect(
        find.text('İzleyici oldun. Bugün oy verdiğin için bugün katılıyorsun.'),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
      await _settle(tester);
    });

    testWidgets('the people sheet lists watchers on their own', (tester) async {
      final server = _Server()
        ..poll = _openPoll()
        ..watchers.add('u3');
      await _pump(tester, server);

      expect(_rich('1/2 oy verdi'), findsOneWidget);
      expect(_rich('Selin katılmıyor · 1 izliyor'), findsOneWidget);
      await tester.tap(_rich('1/2 oy verdi'));
      await tester.pumpAndSettle();
      final sheet = find.byType(PeopleSheet);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.textContaining(text));

      expect(inSheet('İZLİYOR · 1'), findsOneWidget);
      expect(inSheet('· 1 izliyor'), findsOneWidget);
      expect(inSheet('Genelde katılmıyorlar.'), findsOneWidget);
      expect(inSheet('HENÜZ OY VERMEDİ · 1'), findsOneWidget);
    });
  });

  group('nudge everyone waiting (F-27)', () {
    /// Opens the people sheet from the voters row.
    Future<Finder> openSheet(WidgetTester tester) async {
      await tester.tap(_rich('1/3 oy verdi'));
      await tester.pumpAndSettle();
      return find.byType(PeopleSheet);
    }

    Finder inSheet(Finder sheet, String text) =>
        find.descendant(of: sheet, matching: find.text(text));

    testWidgets('greyed out before the last 10 minutes; a tap says when', (
      tester,
    ) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);
      final sheet = await openSheet(tester);

      final button = inSheet(sheet, 'Bekleyenleri dürt');
      await tester.ensureVisible(button);
      expect(button, findsOneWidget);
      expect(
        inSheet(
          sheet,
          'Anketin son 10 dakikasında açılır · 11:35. Her ankette bir kez.',
        ),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(server.nudges, 0);
      expect(
        find.text('Dürtme anketin son 10 dakikasında açılır.'),
        findsOneWidget,
      );
    });

    testWidgets('in the window an admin nudges once, then sees who did', (
      tester,
    ) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server, now: _at(11, 38));
      final sheet = await openSheet(tester);

      // Mehmet is waiting; I am too, but I'm not nudged by my own tap.
      expect(
        inSheet(
          sheet,
          '1 kişiye senin adınla bildirim gider. Her ankette bir kez.',
        ),
        findsOneWidget,
      );
      final button = inSheet(sheet, 'Bekleyenleri dürt');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await _settle(tester);

      expect(server.nudges, 1);
      expect(find.text('1 kişiye bildirim gitti.'), findsOneWidget);
      expect(inSheet(sheet, 'Bekleyenleri dürt'), findsNothing);
      expect(
        inSheet(sheet, 'Bekleyenleri sen dürttün · 11:38'),
        findsOneWidget,
      );
    });

    testWidgets('a poll of 10 minutes or less opens it in the last 5', (
      tester,
    ) async {
      final server = _Server()
        ..poll = Poll(
          id: 7,
          opensAt: _at(11, 35),
          closesAt: _at(11, 45),
          isClosed: false,
        );
      await _pump(tester, server, now: _at(11, 38));
      final sheet = await openSheet(tester);

      expect(
        inSheet(
          sheet,
          'Anketin son 5 dakikasında açılır · 11:40. Her ankette bir kez.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('members see no button', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server, now: _at(11, 38), role: 'member');
      final sheet = await openSheet(tester);
      expect(inSheet(sheet, 'Bekleyenleri dürt'), findsNothing);
    });

    testWidgets('after a nudge everyone sees who nudged', (tester) async {
      final server = _Server();
      server.poll = Poll(
        id: 7,
        opensAt: _at(10, 30),
        closesAt: _at(11, 45),
        isClosed: false,
        nudgedAt: _at(11, 38),
        nudgedBy: 'u2',
      );
      await _pump(tester, server, now: _at(11, 40), role: 'member');
      final sheet = await openSheet(tester);
      expect(
        inSheet(sheet, 'Ayşe bekleyenleri dürttü · 11:38'),
        findsOneWidget,
      );
    });

    testWidgets('a refused nudge shows the server reason', (tester) async {
      final server = _Server()
        ..poll = _openPoll()
        ..nudgeError = const PostgrestException(message: 'nudge_already_sent');
      await _pump(tester, server, now: _at(11, 38));
      final sheet = await openSheet(tester);

      final button = inSheet(sheet, 'Bekleyenleri dürt');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        find.text('Bu ankette bekleyenler zaten dürtüldü.'),
        findsOneWidget,
      );
    });
  });

  group('what\'s new after an update', () {
    ReleaseNotesService notes() => ReleaseNotesService(
      loadJson: () async =>
          '[{"build": 5, "version": "1.0.0", '
          '"date": "2026-11-26", "items": [{"icon": "play", '
          '"tr": {"title": "Anketi sen aç", "body": "Gövde"}, '
          '"en": {"title": "Open it", "body": "Body"}}]}]',
      installedBuild: () async => 5,
    );

    testWidgets('shows once the day has loaded', (tester) async {
      await _pump(tester, _Server(), now: _at(9, 0), releaseNotes: notes());
      expect(find.byType(WhatsNewSheet), findsOneWidget);
      expect(find.text('Anketi sen aç'), findsOneWidget);
    });

    testWidgets('waits while the open poll needs my vote', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server, releaseNotes: notes());
      expect(find.byType(WhatsNewSheet), findsNothing);
    });

    ReleaseNotesService withTour() => ReleaseNotesService(
      loadJson: () async => '''
[{"build": 8, "version": "1.0.0", "date": "2026-11-28",
  "tour": [
    {"audience": "admin", "art": "car_seats", "action": "transport", "skip_if": "car_seats_enabled",
     "tr": {"eyebrow": "YENİ", "title": "Yönetici sayfası", "body": "Gövde", "cta": "Ulaşım’da aç"},
     "en": {"eyebrow": "NEW", "title": "Admin page", "body": "Body", "cta": "Open"}},
    {"audience": "member", "art": "car_seats", "action": "next",
     "tr": {"eyebrow": "YENİ", "title": "Üye sayfası", "body": "Gövde", "cta": "Devam"},
     "en": {"eyebrow": "NEW", "title": "Member page", "body": "Body", "cta": "Continue"}}
  ],
  "items": [{"icon": "car", "tr": {"title": "Arabalar ve koltuklar", "body": "Gövde"},
             "en": {"title": "Cars and seats", "body": "Body"}}]}]
''',
      installedBuild: () async => 8,
    );
    const carsOff = Group(
      id: 'g1',
      name: 'Kızılay Ofis',
      inviteCode: 'K7XP4MNZ3Q',
      carSeatsEnabled: false,
    );

    testWidgets('a big feature: its tour first, then the list', (tester) async {
      await _pump(
        tester,
        _Server(),
        now: _at(9, 0),
        group: carsOff,
        releaseNotes: withTour(),
      );
      expect(find.byType(FeatureTourScreen), findsOneWidget);
      expect(find.text('Yönetici sayfası'), findsOneWidget);
      expect(find.byType(WhatsNewSheet), findsNothing);

      await tester.tap(find.text('Geç'));
      await tester.pumpAndSettle();
      expect(find.byType(FeatureTourScreen), findsNothing);
      expect(find.byType(WhatsNewSheet), findsOneWidget);
      expect(find.text('Arabalar ve koltuklar'), findsOneWidget);
    });

    testWidgets('members get the member page', (tester) async {
      await _pump(
        tester,
        _Server(),
        now: _at(9, 0),
        role: 'member',
        group: carsOff,
        releaseNotes: withTour(),
      );
      expect(find.text('Üye sayfası'), findsOneWidget);
      expect(find.text('Yönetici sayfası'), findsNothing);
    });

    testWidgets('a change made from the tour reloads the groups only after '
        'the tour and the list (reloading replaces the home screen)', (
      tester,
    ) async {
      final server = _Server();
      var reloads = 0;
      await _pump(
        tester,
        server,
        now: _at(9, 0),
        onGroupsChanged: () => reloads++,
        releaseNotes: ReleaseNotesService(
          loadJson: () async => '''
[{"build": 8, "version": "1.0.0", "date": "2026-11-28",
  "tour": [
    {"audience": "all", "art": "car_profile", "action": "car_profile", "skip_if": "has_car",
     "tr": {"eyebrow": "ARABAN VAR MI?", "title": "Arabanı profiline ekle", "body": "Gövde", "cta": "Arabanı ekle"},
     "en": {"eyebrow": "CAR?", "title": "Add your car", "body": "Body", "cta": "Add your car"}}
  ],
  "items": [{"icon": "car", "tr": {"title": "Arabalar ve koltuklar", "body": "Gövde"},
             "en": {"title": "Cars and seats", "body": "Body"}}]}]
''',
          installedBuild: () async => 8,
        ),
      );
      await tester.tap(find.text('Arabanı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arabam var'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(server.cars, [5]);
      expect(find.byType(FeatureTourScreen), findsNothing);
      expect(find.byType(WhatsNewSheet), findsOneWidget);
      expect(reloads, 0);

      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(reloads, 1);
    });

    testWidgets('the group sheet button does nothing once the home screen '
        'behind the tour was replaced', (tester) async {
      final generation = ValueNotifier(0);
      await _pump(
        tester,
        _Server(),
        now: _at(9, 0),
        homeGeneration: generation,
        releaseNotes: ReleaseNotesService(
          loadJson: () async => '''
[{"build": 10, "version": "1.0.0", "date": "2026-12-10",
  "tour": [
    {"audience": "all", "art": "watcher", "action": "group_sheet",
     "tr": {"eyebrow": "YENİ", "title": "İzleyici", "body": "Gövde", "cta": "Grubu aç"},
     "en": {"eyebrow": "NEW", "title": "Watcher", "body": "Body", "cta": "Open group"}}
  ],
  "items": [{"icon": "car", "tr": {"title": "İzleyici modu", "body": "Gövde"},
             "en": {"title": "Watcher mode", "body": "Body"}}]}]
''',
          installedBuild: () async => 10,
        ),
      );
      expect(find.byType(FeatureTourScreen), findsOneWidget);

      generation.value++;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grubu aç'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FeatureTourScreen), findsNothing);
      expect(find.byType(GroupSheet), findsNothing);
    });

    testWidgets('admins of a group with cars already on get no tour', (
      tester,
    ) async {
      await _pump(tester, _Server(), now: _at(9, 0), releaseNotes: withTour());
      expect(find.byType(FeatureTourScreen), findsNothing);
      expect(find.byType(WhatsNewSheet), findsOneWidget);
    });
  });

  testWidgets('before the poll opens', (tester) async {
    await _pump(tester, _Server(), now: _at(9, 0));
    expect(find.text('10:30'), findsOneWidget);
    expect(find.text('açılış'), findsOneWidget);
    expect(find.text('1 sa 30 dk sonra · 10:30'), findsOneWidget);
    expect(find.text('Bugün katılmıyorum'), findsOneWidget);
    expect(_liveDots, findsNothing);
  });

  testWidgets('open time passed, poll not there yet', (tester) async {
    await _pump(tester, _Server(), now: _at(10, 31));
    expect(find.text('Anket açılıyor…'), findsWidgets);
    expect(_liveDots, findsNothing);
  });

  testWidgets('public holiday', (tester) async {
    final server = _Server()
      ..skipDays[DateTime(2026, 11, 24)] = const SkipDay(
        nameTr: 'Test Bayramı',
        nameEn: 'Test Holiday',
      );
    await _pump(tester, server);
    expect(find.text('Test Bayramı'), findsOneWidget);
    expect(find.text('Tatil'), findsOneWidget);
    expect(_liveDots, findsNothing);
    expect(_rich('Çarşamba 25 Kasım, 10:30'), findsOneWidget);
  });

  testWidgets('weekend: next poll is Monday', (tester) async {
    await _pump(tester, _Server(), now: _at(12, 0, day: 28));
    expect(find.text('Çalışma günü değil'), findsOneWidget);
    expect(_rich('Pazartesi 30 Kasım, 10:30'), findsOneWidget);
  });

  testWidgets('closed early because everyone voted', (tester) async {
    final server = _Server()
      ..poll = Poll(
        id: 7,
        opensAt: _at(10, 30),
        closesAt: _at(11, 45),
        isClosed: true,
        closedAt: _at(11, 5),
        outcome: PollOutcome.cafeteria,
        closeReason: CloseReason.allVoted,
      );
    await _pump(tester, server, now: _at(11, 20));
    expect(find.text('BUGÜN YEMEKHANEDEYİZ'), findsOneWidget);
    expect(find.text('1 Yemekhane'), findsOneWidget);
    expect(find.text('Dışarı 0'), findsOneWidget);
    // The pill shows when it actually closed, not the scheduled 11:45.
    expect(find.text('11:05'), findsOneWidget);
    expect(find.text('kapandı'), findsOneWidget);
    expect(_liveDots, findsNothing);
  });

  testWidgets('closed on Friday: next poll names the day', (tester) async {
    final server = _Server()
      ..poll = Poll(
        id: 7,
        opensAt: _at(10, 30, day: 27),
        closesAt: _at(11, 45, day: 27),
        isClosed: true,
        closedAt: _at(11, 45, day: 27),
        outcome: PollOutcome.outside,
        closeReason: CloseReason.deadline,
      );
    server.votes.clear();
    await _pump(tester, server, now: _at(12, 0, day: 27));
    expect(find.text('11:45'), findsOneWidget);
    await tester.tap(find.text('11:45'));
    await tester.pumpAndSettle();
    expect(find.text('Kapandı'), findsOneWidget);
    expect(find.text('KAPANDI'), findsOneWidget);
    expect(find.text('Cumartesi–Pazar'), findsOneWidget);
    expect(find.text('Pazartesi, 30 Kasım'), findsOneWidget);
    // Monday is three days away, so it isn't tagged as tomorrow.
    expect(find.text('Yarın'), findsNothing);
  });

  group('schedule sheet from the time pill', () {
    testWidgets('open poll: window, next polls and edit for admins', (
      tester,
    ) async {
      await _pump(tester, _Server()..poll = _openPoll());
      // No status bar at the bottom any more.
      expect(_rich('kapanışa'), findsNothing);

      await tester.tap(find.text('· 38 dk'));
      await tester.pumpAndSettle();

      expect(find.text('ANKET SAATLERİ'), findsOneWidget);
      expect(find.text('Açık · 38 dk kaldı'), findsOneWidget);
      expect(find.text('AÇILDI'), findsOneWidget);
      expect(find.text('KAPANIŞ'), findsOneWidget);
      expect(find.text('Henüz oy vermedin'), findsOneWidget);
      expect(find.text('SONRAKİ ANKETLER'), findsOneWidget);
      expect(find.text('Çarşamba, 25 Kasım'), findsOneWidget);
      expect(find.text('Yarın'), findsOneWidget);
      expect(find.text('Cumartesi–Pazar'), findsOneWidget);
      expect(find.text('Anket yok'), findsOneWidget);
      // Wed, Thu, Fri, Mon.
      expect(find.text('10:30–11:45'), findsNWidgets(4));
      expect(find.text('Saatleri düzenle'), findsOneWidget);
    });

    testWidgets('after voting it says votes can still change', (tester) async {
      await _pump(tester, _Server()..poll = _openPoll());
      await tester.tap(find.text('Dışarı'));
      await _settle(tester);
      await tester.tap(find.text('· 38 dk'));
      await tester.pumpAndSettle();
      expect(
        find.text('Oylarını kapanışa kadar değiştirebilirsin'),
        findsOneWidget,
      );
    });

    testWidgets('members cannot edit the times', (tester) async {
      await _pump(tester, _Server()..poll = _openPoll(), role: 'member');
      await tester.tap(find.text('· 38 dk'));
      await tester.pumpAndSettle();
      expect(find.text('ANKET SAATLERİ'), findsOneWidget);
      expect(find.text('Saatleri düzenle'), findsNothing);
    });

    testWidgets('before opening, with a holiday ahead', (tester) async {
      final server = _Server()
        ..skipDays[DateTime(2026, 11, 26)] = const SkipDay(
          nameTr: 'Test Bayramı',
          nameEn: 'Test Holiday',
        );
      await _pump(tester, server, now: _at(9, 0));
      await tester.tap(find.text('açılış'));
      await tester.pumpAndSettle();

      expect(find.text('1 sa 30 dk sonra açılıyor'), findsOneWidget);
      expect(find.text('AÇILIŞ'), findsOneWidget);
      expect(find.text('Açılınca bildirim gelecek'), findsOneWidget);
      expect(find.text('Perşembe, 26 Kasım'), findsOneWidget);
      expect(find.text('Test Bayramı'), findsOneWidget);
    });

    testWidgets('holiday today', (tester) async {
      final server = _Server()
        ..skipDays[DateTime(2026, 11, 24)] = const SkipDay(
          nameTr: 'Test Bayramı',
          nameEn: 'Test Holiday',
        );
      await _pump(tester, server);
      await tester.tap(find.text('Tatil'));
      await tester.pumpAndSettle();

      expect(
        _rich('Bugün anket yok. Resmî tatil: Test Bayramı.'),
        findsOneWidget,
      );
      expect(find.text('AÇILIŞ'), findsNothing);
      expect(find.text('Çarşamba, 25 Kasım'), findsOneWidget);
    });
  });

  testWidgets('33: group sheet for an admin', (tester) async {
    final server = _Server()..poll = _openPoll();
    await _pump(tester, server);
    await _openGroupSheet(tester);

    // Selector for the active group, then its settings.
    expect(find.text('4 üye · Yönetici'), findsOneWidget);
    expect(find.text('Yazılım Ekibi'), findsNothing);
    expect(find.text('K7XP4 MNZ3Q'), findsOneWidget);
    expect(find.text('4 üye'), findsOneWidget);
    expect(find.text('24 mekân'), findsOneWidget);
    expect(find.text('Grup ayarları'), findsOneWidget);
    expect(find.text('Gruptan ayrıl'), findsOneWidget);
    // Global settings stay in the profile sheet.
    expect(find.text('Tema'), findsNothing);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(server.absentCalls, [true]);
    // The toast shows on top of the open sheet, not behind it.
    expect(
      find.text('Bugün katılmıyor olarak işaretlendin.').hitTestable(),
      findsOneWidget,
    );
    await _settle(tester);
  });

  testWidgets('14: profile sheet holds only global settings', (tester) async {
    await _pump(tester, _Server()..poll = _openPoll());
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();

    expect(find.text('PROFİLİN'), findsOneWidget);
    expect(find.text('Davet kodu'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(find.text('Grup ayarları'), findsNothing);

    await tester.ensureVisible(find.text('Koyu'));
    await tester.tap(find.text('Koyu'));
    await tester.pumpAndSettle();
    expect(appThemeMode.value, ThemeMode.dark);
    await setThemeMode(ThemeMode.system);
  });

  testWidgets('99: edit my name from the profile sheet', (tester) async {
    final server = _Server()..poll = _openPoll();
    await _pump(tester, server);
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();
    expect(find.text('Profili düzenle'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Boran Ö ');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(server.savedNames, ['Boran Ö']);
    expect(find.text('Boran Ö'), findsOneWidget);
    expect(find.text('Profilin güncellendi.'), findsOneWidget);
  });

  testWidgets('34: members do not see the admin rows', (tester) async {
    await _pump(tester, _Server()..poll = _openPoll(), role: 'member');
    await _openGroupSheet(tester);
    expect(find.text('4 üye · Üye'), findsOneWidget);
    expect(find.text('Grup ayarları'), findsNothing);
    expect(find.text('Anketi şimdi kapat'), findsNothing);
  });

  testWidgets('no "close now" without an open poll', (tester) async {
    await _pump(tester, _Server(), now: _at(9, 0));
    await _openGroupSheet(tester);
    expect(find.text('Grup ayarları'), findsOneWidget);
    expect(find.text('Anketi şimdi kapat'), findsNothing);
  });

  testWidgets('88: switch groups with the selector', (tester) async {
    final selected = await _pump(tester, _Server());
    await _openGroupSheet(tester);

    await tester.tap(
      find.bySemanticsLabel(RegExp('^Kızılay Ofis, .*Grubu değiştir')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Grup seç'), findsOneWidget);
    expect(find.text('14 üye · Üye'), findsOneWidget);
    expect(find.text('Davet kodu'), findsNothing);

    // The active group goes back to its settings.
    await tester.tap(find.text('Kızılay Ofis').last);
    await tester.pumpAndSettle();
    expect(find.text('Grup seç'), findsNothing);
    expect(find.text('Davet kodu'), findsOneWidget);
    expect(selected, isEmpty);

    await tester.tap(
      find.bySemanticsLabel(RegExp('^Kızılay Ofis, .*Grubu değiştir')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yazılım Ekibi'));
    await tester.pumpAndSettle();
    expect(selected, [_team]);
    expect(find.text('Grup seç'), findsNothing);
  });

  testWidgets('reopens the group sheet after switching in it', (tester) async {
    await _pump(tester, _Server(), openGroupSheet: true);
    expect(find.text('4 üye · Yönetici'), findsOneWidget);
    expect(find.text('Davet kodu'), findsOneWidget);
  });

  group('step 2', () {
    Future<void> showStep2(WidgetTester tester) async {
      await tester.scrollUntilVisible(find.text('Usta Dürüm'), 200);
      await tester.pumpAndSettle();
    }

    testWidgets('shortlist with sources, scores and the leader', (
      tester,
    ) async {
      final server = _withShortlist(_Server()..poll = _openPoll());
      await _pump(tester, server);
      await showStep2(tester);

      expect(find.text('2 · DIŞARI ÇIKARSAK NEREYE?'), findsOneWidget);
      expect(find.text('Süper beğeni · 1 hak'), findsOneWidget);
      expect(find.text('Veto · 1 hak'), findsOneWidget);
      expect(find.text('Favori'), findsOneWidget);
      expect(find.text('Rotasyon · 3 hafta önce'), findsOneWidget);
      expect(find.text('Mehmet önerdi'), findsOneWidget);
      // Bereket: Mehmet's super-like = 2 points, in the lead.
      await tester.scrollUntilVisible(find.text('Lokanta Bereket'), 200);
      expect(find.bySemanticsLabel('2 puan'), findsOneWidget);
      expect(find.text('Önde'), findsOneWidget);
      expect(find.textContaining('Puanlar eşit'), findsNothing);
    });

    group('themed day (F-45)', () {
      final antep = _place(9, 'Antep Sofrası', cuisine: 'Kebap', walk: 9);
      Poll themed({bool closed = false, String key = 'antep'}) => Poll(
        id: 7,
        opensAt: _at(10, 30),
        closesAt: _at(11, 45),
        isClosed: closed,
        closedAt: closed ? _at(11, 45) : null,
        outcome: closed ? PollOutcome.outside : null,
        closeReason: closed ? CloseReason.deadline : null,
        winnerPlaceId: closed ? 9 : null,
        theme: ThemeDay(
          titleTr: 'Gaziantep’in kurtuluş günü',
          titleEn: 'Gaziantep’s liberation day',
          cuisineKey: key,
        ),
      );
      _Server server(Poll poll) => _withShortlist(
        _Server()..poll = poll,
      )..candidates.add(Candidate(place: antep, source: CandidateSource.theme));

      testWidgets('a card, and one decorated option voted on like the rest', (
        tester,
      ) async {
        final s = server(themed());
        await _pump(tester, s);
        expect(find.text('Gaziantep’in kurtuluş günü'), findsOneWidget);
        expect(find.text('Antep Sofrası bugün oylamada.'), findsOneWidget);

        final label = find.text('Tema · Antep mutfağı');
        await tester.scrollUntilVisible(label, 200);
        await tester.pumpAndSettle();
        expect(label, findsOneWidget);
        // Off the screen the card is gone: this edge is the option's.
        final option = find.ancestor(
          of: label,
          matching: find.byType(ThemeDecorated),
        );
        expect(
          find.descendant(of: option, matching: find.byType(ThemeEdgeStrip)),
          findsOneWidget,
        );
        final plain = find.ancestor(
          of: find.text('Mehmet önerdi'),
          matching: find.byType(ThemeDecorated),
        );
        expect(
          find.descendant(of: plain, matching: find.byType(ThemeEdgeStrip)),
          findsNothing,
        );

        final approve = find.bySemanticsLabel('Antep Sofrası: uygun');
        await tester.scrollUntilVisible(approve, 100);
        await tester.ensureVisible(approve);
        await tester.pumpAndSettle();
        await tester.tap(approve);
        await tester.pumpAndSettle();
        expect(s.approvals[9], {'u1': false});
      });

      testWidgets('a cuisine this build doesn\'t know: plain option', (
        tester,
      ) async {
        await _pump(tester, server(themed(key: 'new_one')));
        expect(find.byType(ThemeCard), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Tema'), 200);
        expect(find.byType(ThemeEdgeStrip), findsNothing);
      });

      testWidgets('no card without a themed place, or once closed', (
        tester,
      ) async {
        await _pump(tester, _withShortlist(_Server()..poll = themed()));
        expect(find.byType(ThemeCard), findsNothing);

        final s = server(
          themed(closed: true),
        )..votes.addAll({'u1': Step1Choice.outside, 'u3': Step1Choice.outside});
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, s, now: _at(12, 0));
        expect(find.text('BUGÜN DIŞARIDAYIZ'), findsOneWidget);
        expect(find.byType(ThemeCard), findsNothing);
      });

      testWidgets('largest text size', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 3.1;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pump(tester, server(themed()));
        await tester.scrollUntilVisible(find.text('Tema · Antep mutfağı'), 200);
        expect(find.byType(ThemeDish), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });

    group('tie at the top', () {
      Future<void> showBereket(WidgetTester tester) async {
        await tester.scrollUntilVisible(find.text('Lokanta Bereket'), 200);
        await tester.pumpAndSettle();
      }

      testWidgets('least recently visited leads', (tester) async {
        // Usta Dürüm: two approvals, never visited; Bereket: super-like,
        // visited 3 weeks ago.
        final server = _withShortlist(_Server()..poll = _openPoll());
        server.approvals[1] = {'u2': false, 'u3': false};
        await _pump(tester, server);
        await showStep2(tester);

        expect(find.text('Önde'), findsOneWidget);
        expect(
          find.text('Puanlar eşit · daha uzun süredir gidilmedi'),
          findsOneWidget,
        );
        expect(find.text('Berabere'), findsNothing);
      });

      testWidgets('then the higher rating', (tester) async {
        final server = _withShortlist(_Server()..poll = _openPoll());
        server.approvals[1] = {'u2': false, 'u3': false};
        server.lastVisits[1] = DateTime(2026, 11, 3);
        server.ratings.addAll({1: 2, 2: 4.5});
        await _pump(tester, server);
        await showBereket(tester);

        expect(find.text('Önde'), findsOneWidget);
        expect(
          find.text('Puanlar eşit · ortalama yıldızı daha yüksek'),
          findsOneWidget,
        );
      });

      testWidgets('then the super-like', (tester) async {
        // Neither visited: Bereket's super-like puts it ahead.
        final server = _withShortlist(_Server()..poll = _openPoll());
        server.approvals[1] = {'u2': false, 'u4': false};
        server.lastVisits.clear();
        await _pump(tester, server);
        await showBereket(tester);

        expect(find.text('Önde'), findsOneWidget);
        expect(find.text('Puanlar eşit · süper beğeni aldı'), findsOneWidget);
      });

      testWidgets('still level: shown as a tie, no draw', (tester) async {
        // Both super-liked, neither visited.
        final server = _withShortlist(_Server()..poll = _openPoll());
        server.approvals[1] = {'u2': true};
        server.lastVisits.clear();
        await _pump(tester, server);
        await showBereket(tester);

        expect(find.text('Berabere'), findsNWidgets(2));
        expect(find.text('Önde'), findsNothing);
        expect(find.textContaining('Puanlar eşit'), findsNothing);
        expect(find.textContaining('kura'), findsNothing);
      });
    });

    testWidgets('approve, then super-like; veto is then blocked', (
      tester,
    ) async {
      final server = _withShortlist(_Server()..poll = _openPoll());
      await _pump(tester, server);
      await showStep2(tester);

      await tester.tap(find.bySemanticsLabel('Usta Dürüm: uygun'));
      await tester.pump();
      expect(server.approvals[1], {'u2': false, 'u1': false});
      expect(
        find.bySemanticsLabel('Usta Dürüm: uygun, geri al'),
        findsOneWidget,
      );

      // Now level with Bereket and ahead on last visit; the caption that
      // says so makes Usta Dürüm's card taller.
      expect(
        find.text('Puanlar eşit · daha uzun süredir gidilmedi'),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byTooltip('Pide Fırını: süper beğen (+2)'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Pide Fırını: süper beğen (+2)'));
      await tester.pumpAndSettle();
      expect(server.approvals[3], {'u1': true});
      expect(
        find.text(
          'Pide Fırını süper beğenildi: +2 puan. Bu haftaki hakkını kullandın.',
        ),
        findsOneWidget,
      );
      expect(find.text('Süper beğeni · bugün kullandın'), findsOneWidget);
      expect(find.text('Veto · bugün kullanılamaz'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Usta Dürüm: veto et'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Usta Dürüm: veto et'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Vetoyu başka bir gün kullanabilirsin'),
        findsOneWidget,
      );
      expect(server.vetoes, isEmpty);

      // Taking the super-like back keeps the approval.
      await tester.ensureVisible(
        find.byTooltip('Pide Fırını: süper beğeniyi geri al'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Pide Fırını: süper beğeniyi geri al'));
      await tester.pumpAndSettle();
      expect(server.approvals[3], {'u1': false});
      expect(
        find.text('Süper beğeni geri alındı. Hakkın duruyor.'),
        findsOneWidget,
      );
    });

    testWidgets('veto asks first, then takes 2 points off; the place stays', (
      tester,
    ) async {
      final server = _withShortlist(_Server()..poll = _openPoll());
      await _pump(tester, server);
      await showStep2(tester);
      // Bereket (Mehmet ⭐, 2) leads Usta Dürüm (Ayşe ✓, 1).
      expect(find.bySemanticsLabel('2 puan'), findsOneWidget);

      await tester.tap(find.byTooltip('Lokanta Bereket: veto et'));
      await tester.pumpAndSettle();
      expect(find.text('Lokanta Bereket veto edilsin mi?'), findsOneWidget);
      expect(
        find.text(
          'Bugünkü puanı 2 düşer: 2 → 0. Listede kalır, oyları silinmez.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Veto et'));
      await tester.pumpAndSettle();

      expect(server.vetoes, [2]);
      expect(server.approvals[2], {'u3': true}, reason: 'votes are kept');
      expect(find.text('Lokanta Bereket'), findsOneWidget);
      expect(find.text('Veto: Sen · −2'), findsOneWidget);
      expect(find.bySemanticsLabel('0 puan'), findsWidgets);
      expect(find.byTooltip('Lokanta Bereket: veto ettin'), findsOneWidget);
      expect(find.text('Veto · bugün kullandın'), findsOneWidget);
      expect(find.text('Süper beğeni · bugün kullanılamaz'), findsOneWidget);
    });

    testWidgets('vetoes stack and can push a score below zero', (tester) async {
      final server = _withShortlist(_Server()..poll = _openPoll());
      final i = server.candidates.indexWhere((c) => c.place.id == 3);
      server.candidates[i] = server.candidates[i].copyWith(
        vetoedBy: ['u2', 'u4'],
      );
      await _pump(tester, server);
      await showStep2(tester);
      await tester.scrollUntilVisible(find.text('Veto: Ayşe, Selin · −4'), 200);

      expect(find.text('Pide Fırını'), findsOneWidget);
      expect(find.bySemanticsLabel('−4 puan'), findsOneWidget);
      expect(find.text('−4'), findsOneWidget);
    });

    testWidgets('the only place on the list can be vetoed', (tester) async {
      final server = _Server()..poll = _openPoll();
      server.candidates.add(
        Candidate(place: _usta, source: CandidateSource.favourite),
      );
      await _pump(tester, server);
      await showStep2(tester);

      await tester.tap(find.byTooltip('Usta Dürüm: veto et'));
      await tester.pumpAndSettle();
      expect(find.text('Usta Dürüm veto edilsin mi?'), findsOneWidget);
    });

    testWidgets('super-like already used this week', (tester) async {
      final server = _withShortlist(_Server()..poll = _openPoll())
        ..superUsedThisWeek = true;
      await _pump(tester, server);
      await showStep2(tester);
      expect(find.text('Süper beğeni · bu hafta kullandın'), findsOneWidget);
      await tester.tap(find.byTooltip('Usta Dürüm: süper beğen (+2)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pazartesi yenilenir'), findsOneWidget);
      expect(server.approvals[1], {'u2': false});
    });

    testWidgets('out today: Step 2 is blocked too', (tester) async {
      final server = _withShortlist(_Server()..poll = _openPoll())
        ..absent.add('u1');
      await _pump(tester, server);
      await showStep2(tester);
      await tester.tap(find.bySemanticsLabel('Usta Dürüm: uygun'));
      await tester.pumpAndSettle();
      expect(find.textContaining('“Katılıyorum”a dokun'), findsOneWidget);
      expect(server.approvals[1], {'u2': false});
    });

    testWidgets('propose a place for today', (tester) async {
      final server = _withShortlist(_Server()..poll = _openPoll());
      await _pump(tester, server);
      await tester.scrollUntilVisible(_rich('Yer öner'), 200);
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(_rich('Yer öner'));
      await tester.pumpAndSettle();

      expect(find.text('Bugün için yer öner'), findsOneWidget);
      expect(find.text('UZUN SÜREDİR GİDİLMEYEN'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Çorbacı Ömer: bugün için öner'));
      await tester.pumpAndSettle();

      expect(server.proposals, [4]);
      expect(
        find.text('Çorbacı Ömer bugünkü listeye eklendi.'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Çorbacı Ömer'), 200);
      expect(find.text('Bugün önerdin'), findsOneWidget);
    });

    Future<void> openPropose(WidgetTester tester) async {
      await tester.scrollUntilVisible(_rich('Yer öner'), 200);
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(_rich('Yer öner'));
      await tester.pumpAndSettle();
    }

    testWidgets('propose: places that fail to load can be retried', (
      tester,
    ) async {
      final server = _withShortlist(_Server()..poll = _openPoll())
        ..placesBroken = true;
      await _pump(tester, server);
      await openPropose(tester);
      expect(find.text('Mekânlar yüklenemedi.'), findsOneWidget);
      expect(find.text('Bugünkü anket yüklenemedi.'), findsNothing);

      server.placesBroken = false;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Mekânlar yüklenemedi.'), findsNothing);
      expect(find.text('Çorbacı Ömer'), findsOneWidget);
    });

    testWidgets('propose: a failed Google search says so', (tester) async {
      final server = _withShortlist(_Server()..poll = _openPoll())
        ..placesBroken = true;
      await _pump(tester, server);
      await openPropose(tester);
      await tester.tap(find.text('Listede yok mu? Google’da ara'));
      await tester.pumpAndSettle();
      expect(find.text('Bir şeyler ters gitti. Tekrar dene.'), findsOneWidget);
    });

    testWidgets('a long place name shows in full', (tester) async {
      const name = 'Kebapçı Mahmut Usta Ocakbaşı ve Izgara Salonu';
      final server = _Server()..poll = _openPoll();
      server.candidates.add(
        Candidate(place: _place(9, name), source: CandidateSource.favourite),
      );
      server.approvals[9] = {'u2': false}; // in the lead, so with its badge
      await _pump(tester, server);
      await tester.scrollUntilVisible(find.text(name), 200);
      final text = tester.renderObject<RenderParagraph>(find.text(name));
      expect(text.didExceedMaxLines, isFalse);
      expect(find.text('Önde'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty shortlist', (tester) async {
      await _pump(tester, _Server()..poll = _openPoll());
      await tester.scrollUntilVisible(
        find.textContaining('henüz yer yok'),
        200,
      );
      expect(_rich('Yer öner'), findsOneWidget);
    });
  });

  group('result', () {
    Poll closed(
      PollOutcome outcome, {
      int? winner,
      CloseReason? reason,
      TieBreak? tieBreak,
    }) => Poll(
      id: 7,
      opensAt: _at(10, 30),
      closesAt: _at(11, 45),
      isClosed: true,
      closedAt: _at(11, 45),
      outcome: outcome,
      closeReason: reason ?? CloseReason.deadline,
      winnerPlaceId: winner,
      tieBreak: tieBreak,
    );

    testWidgets('outside: winner, breakdown, directions', (tester) async {
      final server = _withShortlist(_Server())
        ..votes.addAll({'u1': Step1Choice.outside, 'u3': Step1Choice.outside})
        ..poll = closed(PollOutcome.outside, winner: 2);
      await _pump(tester, server, now: _at(12, 0));

      expect(find.text('BUGÜN DIŞARIDAYIZ'), findsOneWidget);
      expect(find.text('Lokanta Bereket'), findsWidgets);
      expect(find.text('Mehmet süper beğendi'), findsOneWidget);
      expect(find.text('Yol tarifi · 4 dk'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('NASIL KARAR VERİLDİ'), 200);
      expect(find.text('1 Yemekhane'), findsOneWidget);
      expect(find.text('Dışarı 2'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Pide Fırını'), 200);
      expect(find.bySemanticsLabel('Kazanan'), findsOneWidget);
    });

    testWidgets('a vetoed place keeps its row with a negative score', (
      tester,
    ) async {
      final server = _withShortlist(_Server())
        ..votes.addAll({'u1': Step1Choice.outside, 'u3': Step1Choice.outside})
        ..poll = closed(PollOutcome.outside, winner: 2);
      final i = server.candidates.indexWhere((c) => c.place.id == 3);
      server.candidates[i] = server.candidates[i].copyWith(vetoedBy: ['u4']);
      await _pump(tester, server, now: _at(12, 0));

      await tester.scrollUntilVisible(find.text('veto · Selin · −2'), 200);
      expect(find.text('Pide Fırını'), findsOneWidget);
      expect(find.text('−2 puan'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'bar clamps at zero');
    });

    testWidgets('your own super-like on the winner', (tester) async {
      final server = _withShortlist(_Server())
        ..votes.addAll({'u1': Step1Choice.outside, 'u3': Step1Choice.outside})
        ..poll = closed(PollOutcome.outside, winner: 2);
      server.approvals[2] = {'u1': true};
      await _pump(tester, server, now: _at(12, 0));
      expect(find.text('Süper beğendin'), findsOneWidget);
      expect(find.textContaining('Sen süper'), findsNothing);
    });

    testWidgets('tie between two places', (tester) async {
      final server = _withShortlist(_Server())
        ..votes.addAll({'u1': Step1Choice.outside})
        ..poll = closed(
          PollOutcome.outside,
          winner: 1,
          tieBreak: TieBreak.lastVisit,
        );
      server.approvals[1] = {'u2': false, 'u1': false};
      await _pump(tester, server, now: _at(12, 0));
      expect(find.text('Berabere: 2–2'), findsOneWidget);
      // Usta Dürüm never visited, Bereket 3 weeks ago.
      expect(
        find.text(
          'Lokanta Bereket ile eşitti. En uzun süredir gidilmeyen yer kazandı.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tie decided by the super-like', (tester) async {
      final server = _withShortlist(_Server())
        ..votes.addAll({'u1': Step1Choice.outside})
        ..poll = closed(
          PollOutcome.outside,
          winner: 2,
          tieBreak: TieBreak.superLike,
        );
      server.approvals[1] = {'u2': false, 'u1': false};
      await _pump(tester, server, now: _at(12, 0));
      expect(
        find.text('Usta Dürüm ile eşitti. Süper beğeni alan yer kazandı.'),
        findsOneWidget,
      );
    });

    testWidgets('three-way tie drawn at random', (tester) async {
      final server = _withShortlist(_Server())
        ..votes.addAll({'u1': Step1Choice.outside})
        ..poll = closed(
          PollOutcome.outside,
          winner: 3,
          tieBreak: TieBreak.random,
        );
      server.approvals[1] = {'u2': true};
      server.approvals[3] = {'u1': true};
      await _pump(tester, server, now: _at(12, 0));
      expect(
        find.text(
          'Usta Dürüm, Lokanta Bereket ile eşitti. Diğer kurallar eşitliği '
          'bozmadığı için yer kura ile seçildi.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('no tie: no tie notice', (tester) async {
      final server = _withShortlist(_Server())
        ..votes.addAll({'u1': Step1Choice.outside})
        ..poll = closed(PollOutcome.outside, winner: 2);
      await _pump(tester, server, now: _at(12, 0));
      expect(find.textContaining('ile eşitti'), findsNothing);
    });

    testWidgets('outside won but fell back to the cafeteria', (tester) async {
      final server = _Server()
        ..votes.addAll({'u1': Step1Choice.outside, 'u3': Step1Choice.outside})
        ..poll = closed(PollOutcome.cafeteria);
      await _pump(tester, server, now: _at(12, 0));
      expect(find.text('BUGÜN YEMEKHANEDEYİZ'), findsOneWidget);
      expect(find.text('Yemekhaneye dönüldü'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Bugünkü listede yer yoktu.'),
        200,
      );
    });

    testWidgets('no decision', (tester) async {
      final server = _Server()
        ..votes.clear()
        ..poll = closed(PollOutcome.noDecision);
      await _pump(tester, server, now: _at(12, 0));
      expect(find.text('Karar çıkmadı'), findsOneWidget);
      expect(
        find.text('Süper beğeni ve veto hakların duruyor'),
        findsOneWidget,
      );
      expect(find.text('Sonraki anket: Çarşamba 10:30'), findsOneWidget);
      expect(find.text('NASIL KARAR VERİLDİ'), findsNothing);
    });
  });

  testWidgets('weather card; bad weather explains what changes', (
    tester,
  ) async {
    final server = _Server()
      ..poll = Poll(
        id: 7,
        opensAt: _at(10, 30),
        closesAt: _at(11, 45),
        isClosed: false,
        isBadWeather: true,
        weather: PollWeather.fromJson({
          'current': {
            'temp': 3.2,
            'feels_like': 0.4,
            'precip': 1.5,
            'code': 63,
          },
          'noon': {'temp': 4.4, 'feels_like': 1.2, 'precip': 2, 'code': 63},
          'max_walk_bad': 5,
        }),
      );
    await _pump(tester, server);
    expect(find.text('12:00 · 4°'), findsOneWidget);
    expect(find.text('Yağmurlu · 2 mm/sa · hissedilen 1°'), findsOneWidget);
    expect(find.text('Kötü hava'), findsOneWidget);
    expect(
      find.text('Eşitlikte yemekhane · en fazla 5 dk yürüyüş'),
      findsOneWidget,
    );
  });

  group('largest text size', () {
    for (final size in const [Size(390, 844), Size(320, 568)]) {
      testWidgets('the poll can be reached and voted on ($size)', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 3.1;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final server = _withShortlist(_Server()..poll = _openPoll());
        await _pump(tester, server);
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // The title scrolls away with the poll instead of filling the screen.
        final cafeteria = find.bySemanticsLabel('Yemekhane, 1 oy');
        await tester.scrollUntilVisible(cafeteria, 200);
        await tester.pumpAndSettle();
        await tester.tap(cafeteria);
        await tester.pumpAndSettle();
        expect(server.cast, [Step1Choice.cafeteria]);

        final approve = find.bySemanticsLabel('Usta Dürüm: uygun');
        await tester.scrollUntilVisible(approve, 200);
        await tester.ensureVisible(approve);
        await tester.pumpAndSettle();
        await tester.tap(approve);
        await tester.pumpAndSettle();
        expect(server.approvals[1], contains('u1'));
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('on a tablet the content keeps a readable width', (tester) async {
    await _pump(tester, _Server()..poll = _openPoll());
    tester.view.physicalSize =
        const Size(1032, 1376) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();

    final left = tester.getTopLeft(find.bySemanticsLabel('Yemekhane, 1 oy'));
    final right = tester.getTopRight(find.bySemanticsLabel('Dışarı, 0 oy'));
    expect(right.dx - left.dx, 600); // 640 less the 20 margins
    expect(left.dx, tester.getTopLeft(find.text('Bugün öğlen?')).dx);
  });

  testWidgets('a refresh the server fails says so, and can be retried', (
    tester,
  ) async {
    final server = _Server()..poll = _openPoll();
    await _pump(tester, server);
    expect(find.textContaining('Güncellenemedi'), findsNothing);

    server.broken = true;
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(
      find.text('Güncellenemedi. 11:07 itibarıyla olan durum gösteriliyor.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Yemekhane, 1 oy'), findsOneWidget);

    server.broken = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Güncellenemedi'), findsNothing);
  });

  group('offline (F-103)', () {
    final notSynced = find.byType(NotSyncedMark);

    /// Waits out the retry timer, which tries the server again.
    Future<void> retry(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
    }

    testWidgets('a fresh start offline shows the last known state', (
      tester,
    ) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);
      // Start over without a connection.
      await tester.pumpWidget(const SizedBox());
      server.offline = true;
      await _pump(tester, server, resetPrefs: false);

      expect(find.text('Bugünkü anket yüklenemedi.'), findsNothing);
      expect(find.bySemanticsLabel('Yemekhane, 1 oy'), findsOneWidget);
      expect(_rich('1/3 oy verdi · Selin katılmıyor'), findsOneWidget);
      expect(
        _rich('Çevrimdışı · Son bilinen durum gösteriliyor'),
        findsOneWidget,
      );
      // The countdown gives way to when the data was fetched.
      expect(find.text('· son güncelleme 11:07'), findsOneWidget);
      expect(find.text('· 38 dk'), findsNothing);
    });

    testWidgets('without anything saved, the load error shows', (tester) async {
      final server = _Server()
        ..poll = _openPoll()
        ..offline = true;
      await _pump(tester, server);

      expect(find.text('Bugünkü anket yüklenemedi.'), findsOneWidget);
    });

    testWidgets('a vote cast offline waits, then syncs', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);
      server.offline = true;

      await tester.tap(find.text('Dışarı'));
      await tester.pumpAndSettle();
      expect(server.cast, isEmpty);
      expect(
        find.bySemanticsLabel('Dışarı, 1 oy, Senkronize edilmedi'),
        findsOneWidget,
      );
      expect(notSynced, findsOneWidget);
      expect(
        _rich('Çevrimdışı · 1 değişiklik bağlanınca gönderilecek'),
        findsOneWidget,
      );

      // Changing my mind offline keeps one change.
      await tester.tap(find.text('Yemekhane'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Yemekhane, 2 oy, Senkronize edilmedi'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Dışarı, 0 oy'), findsOneWidget);
      expect(_rich('1 değişiklik'), findsOneWidget);

      server.offline = false;
      await retry(tester);
      expect(server.cast, [Step1Choice.cafeteria]);
      expect(notSynced, findsNothing);
      expect(_rich('Çevrimdışı'), findsNothing);
      expect(find.bySemanticsLabel('Yemekhane, 2 oy'), findsOneWidget);
      expect(find.text('· 38 dk'), findsOneWidget);
    });

    testWidgets('a queued vote the server rejects is dropped', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);
      server.offline = true;
      await tester.tap(find.text('Dışarı'));
      await tester.pumpAndSettle();
      expect(notSynced, findsOneWidget);

      server
        ..offline = false
        ..voteError = const PostgrestException(message: 'poll_closed');
      await retry(tester);
      expect(find.text('Anket kapandı; oyun kaydedilmedi.'), findsOneWidget);
      expect(notSynced, findsNothing);
      expect(find.bySemanticsLabel('Dışarı, 0 oy'), findsOneWidget);
      expect(_rich('Çevrimdışı'), findsNothing);
    });

    testWidgets('queued votes survive a restart', (tester) async {
      final server = _Server()..poll = _openPoll();
      await _pump(tester, server);
      server.offline = true;
      await tester.tap(find.text('Dışarı'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, server, resetPrefs: false);
      expect(
        find.bySemanticsLabel('Dışarı, 1 oy, Senkronize edilmedi'),
        findsOneWidget,
      );

      server.offline = false;
      await retry(tester);
      expect(server.cast, [Step1Choice.outside]);
      expect(notSynced, findsNothing);
    });

    testWidgets('approvals queue; super-likes and vetoes need a connection', (
      tester,
    ) async {
      final server = _withShortlist(_Server()..poll = _openPoll());
      await _pump(tester, server);
      await tester.scrollUntilVisible(find.text('Usta Dürüm'), 200);
      await tester.pumpAndSettle();
      server.offline = true;

      await tester.tap(find.bySemanticsLabel('Usta Dürüm: uygun'));
      await tester.pumpAndSettle();
      expect(server.approvals[1], {'u2': false});
      expect(
        find.bySemanticsLabel('Usta Dürüm: uygun, geri al'),
        findsOneWidget,
      );
      expect(notSynced, findsOneWidget);

      await tester.ensureVisible(
        find.byTooltip('Pide Fırını: süper beğen (+2)'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Pide Fırını: süper beğen (+2)'));
      await tester.pumpAndSettle();
      expect(
        find.text('Çevrimdışısın. Bunun için bağlantı gerekiyor.'),
        findsOneWidget,
      );
      expect(server.approvals[3], isNull);

      server.offline = false;
      await retry(tester);
      expect(server.approvals[1], {'u2': false, 'u1': false});
      expect(notSynced, findsNothing);
    });
  });

  group('manual polls', () {
    testWidgets('107: no poll in a manual group; admins can open one', (
      tester,
    ) async {
      await _pump(tester, _Server(), group: _manual);
      expect(find.text('Bu grupta anketler elle açılır'), findsOneWidget);
      expect(find.text('Bugün anket açılmadı'), findsOneWidget);
      expect(find.text('Anket aç'), findsOneWidget);
      expect(find.text('Anket açılıyor…'), findsNothing);
      expect(_rich('Sonraki anket'), findsNothing);
    });

    testWidgets('108: members only learn an admin opens it', (tester) async {
      await _pump(tester, _Server(), group: _manual, role: 'member');
      expect(find.text('Bugün anket açılmadı'), findsOneWidget);
      expect(find.text('Anket aç'), findsNothing);
      expect(find.textContaining('yöneticiler anketi açar'), findsOneWidget);
    });

    testWidgets('110–113: open now with two picked places', (tester) async {
      final server = _Server();
      await _pump(tester, server, group: _manual);
      await tester.tap(find.text('Anket aç'));
      await tester.pumpAndSettle();

      // 1: menu, skipped.
      expect(find.text('Yemekhane menüsü'), findsOneWidget);
      await tester.tap(find.text('Menüsüz devam et'));
      await tester.pumpAndSettle();

      // 2: places, picked by hand; one is not enough.
      expect(find.text('Hangi mekânlar oylansın?'), findsOneWidget);
      await tester.tap(find.text('Ben seçeyim'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usta Dürüm'));
      await tester.pump();
      expect(find.text('1 mekân seçili'), findsOneWidget);
      await tester.tap(find.text('Devam'));
      await tester.pump();
      expect(find.text('En az 2 mekân seç.'), findsOneWidget);
      await tester.tap(find.text('Lokanta Bereket'));
      await tester.pump();
      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();

      // 3: times, from now for 10 minutes.
      expect(find.text('Ne zaman açılsın?'), findsOneWidget);
      expect(find.text('11:17'), findsOneWidget);
      expect(find.text('2 mekân seçildi'), findsOneWidget);
      await tester.tap(find.text('+15 dk'));
      await tester.pump();
      expect(find.text('11:22'), findsOneWidget);
      await tester.tap(find.text('Anketi şimdi aç'));
      await tester.pumpAndSettle();

      final (opensAt, closesAt, placeIds) = server.opened.single;
      expect(opensAt, isNull);
      expect(closesAt, _at(11, 22));
      expect(placeIds, [1, 2]);
      expect(
        find.text('Anket açıldı. Herkese bildirim gidiyor.'),
        findsOneWidget,
      );
      expect(find.text('Yönetici seçti'), findsNothing);
      expect(find.text('Boran seçti'), findsWidgets);
    });

    testWidgets('114–115: schedule for later, then cancel', (tester) async {
      final server = _Server();
      await _pump(tester, server, group: _manual);
      await tester.tap(find.text('Anket aç'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menüsüz devam et'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devam')); // the app picks
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saat seç'));
      await tester.pump();
      // Earliest later start: the next 5-minute mark 5+ minutes away.
      expect(find.text('11:15'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Başlangıcı 5 dakika ileri al'));
      await tester.pump();
      expect(find.text('11:20'), findsOneWidget);
      expect(find.text('11:30'), findsOneWidget);
      await tester.tap(find.text('Anketi planla · 11:20'));
      await tester.pumpAndSettle();

      final (opensAt, closesAt, placeIds) = server.opened.single;
      expect(opensAt, _at(11, 20));
      expect(closesAt, _at(11, 30));
      expect(placeIds, isNull);

      // The Today screen waits for the start.
      expect(find.text('Anket açılıyor · Boran planladı'), findsOneWidget);
      expect(
        find.text('Kapanış saati 11:30.', findRichText: true),
        findsNothing,
      );
      expect(find.textContaining('Kapanış saati 11:30.'), findsOneWidget);
      await tester.ensureVisible(find.text('Anketi iptal et'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anketi iptal et'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İptal et'));
      await tester.pumpAndSettle();
      expect(server.cancels, 1);
      expect(find.text('Bugün anket açılmadı'), findsOneWidget);
    });

    testWidgets('109: weekend in an automatic group asks first', (
      tester,
    ) async {
      final server = _Server();
      await _pump(tester, server, now: _at(12, 0, day: 28));
      expect(find.text('Çalışma günü değil'), findsOneWidget);
      await tester.tap(find.text('Anket aç'));
      await tester.pumpAndSettle();
      expect(find.text('Bugün anket günü değil'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(find.text('Yemekhane menüsü'), findsNothing);

      await tester.tap(find.text('Anket aç'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yine de anket aç'));
      await tester.pumpAndSettle();
      expect(find.text('Yemekhane menüsü'), findsOneWidget);
    });

    testWidgets('no "Anket aç" for members on a weekend', (tester) async {
      await _pump(tester, _Server(), now: _at(12, 0, day: 28), role: 'member');
      expect(find.text('Anket aç'), findsNothing);
    });
  });
}
