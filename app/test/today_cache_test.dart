import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/menu/menu_repository.dart';
import 'package:lunchly/features/places/places_repository.dart';
import 'package:lunchly/features/poll/poll_repository.dart';
import 'package:lunchly/features/poll/today_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _snapshot = TodaySnapshot(
  poll: Poll(
    id: 7,
    opensAt: DateTime(2026, 11, 24, 10, 30),
    closesAt: DateTime(2026, 11, 24, 11, 45),
    isClosed: true,
    closedAt: DateTime(2026, 11, 24, 11, 40),
    outcome: PollOutcome.outside,
    closeReason: CloseReason.forced,
    winnerPlaceId: 2,
    tieBreak: TieBreak.lastVisit,
    closedBy: 'u1',
    isBadWeather: true,
    weather: const PollWeather(
      current: WeatherSample(temp: 4, feelsLike: 1, precip: 2, code: 61),
      maxWalkBad: 5,
    ),
  ),
  members: const [
    Profile(
      id: 'u1',
      displayName: 'Boran',
      locale: 'tr',
      avatarColor: 'green',
      avatarPath: 'u1/a.jpg',
    ),
  ],
  votes: const {'u1': Step1Choice.outside},
  absent: const {'u4'},
  skipDays: {DateTime(2026, 12, 31): const SkipDay(nameTr: 'Yılbaşı')},
  candidates: const [
    Candidate(
      place: Place(
        id: 2,
        name: 'Lokanta Bereket',
        walkMinutes: 4,
        travelMode: TravelMode.walk,
        tags: {PlaceTag.fast},
        lat: 39.9,
        lng: 32.8,
      ),
      source: CandidateSource.proposal,
      proposedBy: 'u1',
    ),
  ],
  approvals: const {
    2: {'u1': true},
  },
  lastVisits: {2: DateTime(2026, 11, 3)},
  ratings: const {2: 0.5},
  superUsedThisWeek: true,
  menu: Menu(
    id: 3,
    groupId: 'g1',
    publishedAt: DateTime(2026, 11, 24, 9),
    publishedByName: 'Ayşe',
    items: const [
      MenuItem(
        category: MenuCategory.soup,
        nameTr: 'Mercimek',
        nameEn: 'Lentil',
      ),
      MenuItem(category: MenuCategory.main, nameTr: 'Kuru fasulye'),
    ],
  ),
);

void main() {
  test('a snapshot survives the round trip through JSON', () {
    final json = jsonDecode(jsonEncode(todaySnapshotToJson(_snapshot)));
    final back = todaySnapshotFromJson(json as Map<String, dynamic>);

    final poll = back.poll!;
    expect(poll.id, 7);
    expect(poll.closesAt, DateTime(2026, 11, 24, 11, 45));
    expect(poll.closedAt, DateTime(2026, 11, 24, 11, 40));
    expect(poll.isClosed, isTrue);
    expect(poll.outcome, PollOutcome.outside);
    expect(poll.closeReason, CloseReason.forced);
    expect(poll.tieBreak, TieBreak.lastVisit);
    expect(poll.isBadWeather, isTrue);
    expect(poll.weather!.current!.code, 61);
    expect(poll.weather!.maxWalkBad, 5);
    expect(back.members.single.avatarPath, 'u1/a.jpg');
    expect(back.votes, {'u1': Step1Choice.outside});
    expect(back.absent, {'u4'});
    expect(back.skipDays[DateTime(2026, 12, 31)]!.nameTr, 'Yılbaşı');
    final place = back.candidates.single.place;
    expect(place.name, 'Lokanta Bereket');
    expect(place.tags, {PlaceTag.fast});
    expect(place.travelMinutes, 4);
    expect(back.candidates.single.source, CandidateSource.proposal);
    expect(back.approvals, {
      2: {'u1': true},
    });
    expect(back.lastVisits, {2: DateTime(2026, 11, 3)});
    expect(back.ratings, {2: 0.5});
    expect(back.superUsedThisWeek, isTrue);
    expect(back.menu!.publishedByName, 'Ayşe');
    expect(back.menu!.items.map((i) => i.nameTr), ['Mercimek', 'Kuru fasulye']);
    expect(back.menu!.items.first.nameEn, 'Lentil');
  });

  test('the cache keeps only today, and pending changes per group', () async {
    SharedPreferences.setMockInitialValues({});
    final cache = TodayCache();
    final today = DateTime(2026, 11, 24);
    await cache.write('g1', today, _snapshot, DateTime(2026, 11, 24, 11, 2));

    final cached = await cache.read('g1', today);
    expect(cached!.syncedAt, DateTime(2026, 11, 24, 11, 2));
    expect(cached.snapshot.poll!.id, 7);
    expect(await cache.read('g1', DateTime(2026, 11, 25)), isNull);
    expect(await cache.read('g2', today), isNull);

    await cache.writePending(
      'g1',
      PendingChanges(pollId: 7, step1: Step1Choice.cafeteria)
        ..approvals[2] = false,
    );
    final pending = await cache.readPending('g1');
    expect(pending.pollId, 7);
    expect(pending.step1, Step1Choice.cafeteria);
    expect(pending.approvals, {2: false});
    expect(pending.count, 2);
    expect((await cache.readPending('g2')).isEmpty, isTrue);

    await cache.writePending('g1', PendingChanges());
    expect((await cache.readPending('g1')).isEmpty, isTrue);
  });

  test('the theme and a place\'s cuisines survive the round trip', () {
    final poll = Poll(
      id: 9,
      opensAt: DateTime(2026, 12, 25, 10, 30),
      closesAt: DateTime(2026, 12, 25, 11, 45),
      isClosed: false,
      theme: const ThemeDay(
        titleTr: 'Gaziantep’in kurtuluş günü',
        titleEn: 'Gaziantep’s liberation day',
        cuisineKey: 'antep',
      ),
    );
    final theme = Poll.fromJson(
      jsonDecode(jsonEncode(poll.toJson())) as Map<String, dynamic>,
    ).theme!;
    expect(theme.title('tr'), 'Gaziantep’in kurtuluş günü');
    expect(theme.title('en'), 'Gaziantep’s liberation day');
    expect(theme.cuisineKey, 'antep');
    expect(theme.isVegetarian, isFalse);

    // A key this build doesn't know is kept.
    const place = Place(
      id: 1,
      name: 'Antep Sofrası',
      cuisineKeys: ['antep', 'new_one'],
    );
    final back = Place.fromJson(
      jsonDecode(jsonEncode(place.toJson())) as Map<String, dynamic>,
    );
    expect(back.cuisineKeys, ['antep', 'new_one']);
  });

  test('a poll opened by hand keeps its opener; unknown sources read', () {
    final poll = Poll(
      id: 8,
      opensAt: DateTime(2026, 11, 28, 14),
      closesAt: DateTime(2026, 11, 28, 14, 15),
      isClosed: false,
      isManual: true,
      openedBy: 'u1',
    );
    final back = Poll.fromJson(
      jsonDecode(jsonEncode(poll.toJson())) as Map<String, dynamic>,
    );
    expect(back.isManual, isTrue);
    expect(back.theme, isNull);
    expect(back.openedBy, 'u1');
    expect(back.isScheduledAt(DateTime(2026, 11, 28, 13, 59)), isTrue);
    expect(back.isScheduledAt(DateTime(2026, 11, 28, 14)), isFalse);

    Candidate candidate(String source) => Candidate.fromJson({
      'source': source,
      'places': {'id': 1, 'name': 'Usta Dürüm'},
    });
    expect(candidate('manual').source, CandidateSource.manual);
    expect(candidate('theme').source, CandidateSource.theme);
    expect(candidate('something_new').source, CandidateSource.rotation);
  });
}
