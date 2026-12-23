import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoDatePicker, GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/settings/group_settings_screen.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _group = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'ABCDEFGHJK');
const _kizilay = LatLng(39.9208, 32.8541);

class _Saved {
  _Saved(this.name, this.schedule, this.office);
  final String name;
  final GroupSchedule schedule;
  final LatLng? office;
}

class _FakeRepo extends GroupRepository {
  _FakeRepo()
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final saved = <_Saved>[];
  final left = <String>[];
  final autoPolls = <bool>[];
  final themes = <bool>[];
  Object? themesError;

  @override
  Future<void> setThemesEnabled(String groupId, bool on) async {
    if (themesError != null) throw themesError!;
    themes.add(on);
  }

  @override
  Future<void> setAutoPolls(String groupId, bool on) async {
    autoPolls.add(on);
  }

  String? failWith;

  @override
  Future<GroupSettings> fetchGroupSettings(String groupId) async =>
      const GroupSettings(
        id: 'g1',
        name: 'Kızılay Ofis',
        inviteCode: 'ABCDEFGHJK',
        schedule: GroupSchedule(),
        office: _kizilay,
        memberCount: 8,
        adminCount: 2,
        holidayExceptions: 1,
      );

  @override
  Future<int> countPlaces(String groupId) async => 12;

  @override
  Future<String?> placeLabel(LatLng point, {required String lang}) async =>
      'Kızılay, Çankaya';

  @override
  Future<Group> updateGroupSettings(
    String groupId, {
    required String name,
    required GroupSchedule schedule,
    required LatLng? office,
  }) async {
    if (failWith != null) throw PostgrestException(message: failWith!);
    saved.add(_Saved(name, schedule, office));
    return Group(id: groupId, name: name, inviteCode: 'ABCDEFGHJK');
  }

  @override
  Future<void> leaveGroup(String groupId) async => left.add(groupId);

  /// Whether someone else is also an admin (otherwise leaving asks for an
  /// heir first).
  bool otherAdmin = true;
  final handedTo = <String>[];
  final deleted = <String>[];

  @override
  String get myId => 'u1';

  @override
  Future<List<GroupMember>> fetchMembers(String groupId) async => [
    _member('u1', 'Boran', admin: true),
    _member('u2', 'Ayşe', admin: otherAdmin),
    _member('u3', 'Mehmet'),
  ];

  @override
  Future<void> handOverAndLeave(String groupId, String heirId) async {
    handedTo.add(heirId);
    left.add(groupId);
  }

  @override
  Future<void> deleteGroup(String groupId) async => deleted.add(groupId);

  final weather = <WeatherThresholds>[];
  final travel = <TravelLimits>[];

  @override
  Future<void> updateTravelSettings(String groupId, TravelLimits t) async =>
      travel.add(t);
  final overrides = <(DateTime, bool?, String?)>[];

  @override
  Future<void> updateWeatherSettings(
    String groupId,
    WeatherThresholds w,
  ) async => weather.add(w);

  @override
  Future<HolidayCalendar> fetchHolidayCalendar(
    String groupId, {
    required Set<int> workdays,
    DateTime? today,
  }) async {
    final opened = {
      for (final o in overrides)
        if (o.$2 == false) o.$1,
    };
    final bayram = [
      DateTime(2027, 3, 9),
      DateTime(2027, 3, 10),
      DateTime(2027, 3, 11),
    ];
    final closed = [
      ClosedDay(date: DateTime(2026, 12, 11), note: 'Ofis taşınması'),
    ].where((d) => !overrides.any((o) => o.$1 == d.date && o.$2 == null));
    return HolidayCalendar(
      holidays: [
        UpcomingHoliday(
          dates: [DateTime(2027, 1, 1)],
          nameTr: 'Yılbaşı',
          pollOpen: opened.contains(DateTime(2027, 1, 1)),
        ),
        UpcomingHoliday(
          dates: bayram,
          nameTr: 'Ramazan Bayramı',
          pollOpen: bayram.every(opened.contains),
        ),
      ],
      closedDays: [...closed],
    );
  }

  @override
  Future<void> setHolidayOverride(
    String groupId,
    DateTime date, {
    required bool? skipped,
    String? note,
  }) async => overrides.add((date, skipped, note));
}

GroupMember _member(String id, String name, {bool admin = false}) =>
    GroupMember(
      profile: Profile(
        id: id,
        displayName: name,
        locale: 'tr',
        avatarColor: 'terracotta',
      ),
      role: admin ? 'admin' : 'member',
      joinedAt: DateTime(2026, 11, 2),
    );

/// Blank tiles, so the map never touches the network.
class _NoTiles extends TileProvider {
  static final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_png);
}

class _Calls {
  int changed = 0;
  int left = 0;
}

Future<(_FakeRepo, _Calls)> _pump(
  WidgetTester tester, {
  bool openTravel = false,
}) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  final repo = _FakeRepo();
  final calls = _Calls();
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
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => GroupSettingsScreen(
                    group: _group,
                    repository: repo,
                    onChanged: () => calls.changed++,
                    onLeft: () => calls.left++,
                    mapTileProvider: _NoTiles(),
                    openTravel: openTravel,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return (repo, calls);
}

Future<void> _pickTime(WidgetTester tester, int hour, int minute) async {
  await tester.pumpAndSettle();
  tester
      .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
      .onDateTimeChanged(DateTime(2024, 1, 1, hour, minute));
  await tester.tap(find.text('Tamam'));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Geri').first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('68: shows the group, its sections and values', (tester) async {
    await _pump(tester);
    expect(find.text('Grup ayarları'), findsOneWidget);
    expect(find.text('Kızılay Ofis'), findsNWidgets(2), reason: 'subtitle');
    expect(find.text('Yöneticisin · 8 üye · 2 yönetici'), findsOneWidget);
    for (final title in ['GRUP', 'ANKET', 'ÜYELER', 'TEHLİKELİ BÖLGE']) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Kızılay, Çankaya'), findsOneWidget);
    expect(find.text('12 mekân'), findsOneWidget);
    expect(find.text('10:30–11:45'), findsOneWidget);
    expect(find.text('1 istisna'), findsOneWidget);
    expect(find.text('Yağmur / < 5°C'), findsOneWidget);
    expect(find.text('8 kişi'), findsOneWidget);
    expect(find.text('Herkes için, geri alınamaz'), findsOneWidget);
  });

  testWidgets('116: turning automatic polls off greys the poll times', (
    tester,
  ) async {
    final (repo, _) = await _pump(tester);
    expect(find.text('Her gün otomatik aç'), findsOneWidget);
    expect(find.text('10:30–11:45'), findsOneWidget);
    await tester.tap(find.text('Her gün otomatik aç'));
    await tester.pumpAndSettle();
    expect(repo.autoPolls, [false]);
    expect(find.text('Elle açılır'), findsOneWidget);
    expect(find.text('10:30–11:45'), findsNothing);
    expect(
      find.text('Kapalı: anketi yöneticiler gerektiğinde açar.'),
      findsOneWidget,
    );
  });

  testWidgets('160: turning themed days off and on', (tester) async {
    final (repo, _) = await _pump(tester);
    final row = find.text('Temalı günler');
    await tester.ensureVisible(row);
    expect(find.textContaining('Özel günlerde listeden'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(repo.themes, [false]);
    expect(
      find.text('Kapalı: özel günlerde ankete tema mekânı eklenmez.'),
      findsOneWidget,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(repo.themes, [false, true]);
    expect(find.textContaining('Özel günlerde listeden'), findsOneWidget);
  });

  testWidgets('160: a failed change goes back', (tester) async {
    final (repo, _) = await _pump(tester);
    repo.themesError = const PostgrestException(message: 'not_an_admin');
    final row = find.text('Temalı günler');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(repo.themes, isEmpty);
    expect(find.textContaining('Özel günlerde listeden'), findsOneWidget);
  });

  testWidgets('68: rows not built yet say so', (tester) async {
    final (repo, _) = await _pump(tester);
    for (final row in ['Mekânlar']) {
      await tester.ensureVisible(find.text(row));
      await tester.tap(find.text(row));
      await tester.pumpAndSettle();
      expect(find.text('Bu bölüm yakında geliyor.'), findsOneWidget);
    }
    expect(repo.saved, isEmpty);
  });

  testWidgets('bad weather: step the thresholds and save', (tester) async {
    final (repo, _) = await _pump(tester);
    await tester.ensureVisible(find.text('Kötü hava eşiği'));
    await tester.tap(find.text('Kötü hava eşiği'));
    await tester.pumpAndSettle();

    expect(find.text('5°'), findsOneWidget);
    expect(find.text('35°'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Soğuk değerini artır'));
    await tester.tap(find.bySemanticsLabel('Yağış değerini azalt'));
    await tester.pumpAndSettle();
    expect(find.text('6°'), findsOneWidget);
    expect(find.text('0.5 mm'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Yağış değerini azalt'));
    await tester.pumpAndSettle();
    expect(find.text('0.5 mm'), findsOneWidget, reason: 'no lower than 0.5');

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.weather.single.feelsLikeMin, 6);
    expect(repo.weather.single.precipMmH, 0.5);
    expect(find.text('Yağmur / < 6°C'), findsOneWidget);
  });

  testWidgets('"Ulaşım\'da aç" opens settings straight on Ulaşım; back '
      'returns to settings', (tester) async {
    await _pump(tester, openTravel: true);
    expect(
      find.bySemanticsLabel('Yürüme sınırı değerini azalt'),
      findsOneWidget,
    );
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('15 dk yürüyüş · 15 dk araba'), findsOneWidget);
  });

  testWidgets('travel: walking and driving limits', (tester) async {
    final (repo, _) = await _pump(tester);
    expect(find.text('15 dk yürüyüş · 15 dk araba'), findsOneWidget);
    await tester.ensureVisible(find.text('Ulaşım'));
    await tester.tap(find.text('Ulaşım'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Yürüme sınırı değerini azalt'));
    await tester.tap(find.bySemanticsLabel('Araba sınırı değerini artır'));
    await tester.tap(find.bySemanticsLabel('Araba sınırı değerini artır'));
    await tester.pumpAndSettle();
    expect(find.text('14 dk'), findsOneWidget);
    expect(find.text('17 dk'), findsOneWidget);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(
      repo.travel.single,
      const TravelLimits(maxWalkMinutes: 14, maxDriveMinutes: 17),
    );
    expect(find.text('14 dk yürüyüş · 17 dk araba'), findsOneWidget);
  });

  testWidgets('holidays: open the poll on a Bayram, remove a closed day', (
    tester,
  ) async {
    final (repo, _) = await _pump(tester);
    await tester.ensureVisible(find.text('Tatil günleri'));
    await tester.tap(find.text('Tatil günleri'));
    await tester.pumpAndSettle();

    expect(find.text('Ramazan Bayramı'), findsOneWidget);
    expect(find.text('9–11 Mart · anket yok'), findsOneWidget);
    expect(find.text('Ofis taşınması'), findsOneWidget);
    expect(find.text('Cuma, 11 Aralık · grup için kapalı'), findsOneWidget);

    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    expect(repo.overrides.map((o) => (o.$1.day, o.$2)), [
      (9, false),
      (10, false),
      (11, false),
    ]);
    expect(find.text('9–11 Mart · anket açılacak'), findsOneWidget);

    await tester.tap(find.byTooltip('Ofis taşınması gününü kaldır'));
    await tester.pumpAndSettle();
    expect(repo.overrides.last, (DateTime(2026, 12, 11), null, null));
    expect(find.text('Ofis taşınması'), findsNothing);

    await _back(tester);
    expect(find.text('3 istisna'), findsOneWidget);
  });

  testWidgets('68: rename trims, saves, and tells home on the way back', (
    tester,
  ) async {
    final (repo, calls) = await _pump(tester);
    await tester.tap(find.text('Grup adı'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Bu alan zorunlu.'), findsOneWidget);
    expect(repo.saved, isEmpty);

    await tester.enterText(find.byType(TextField), '  Ulus Ofis ');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.name, 'Ulus Ofis');
    expect(repo.saved.single.office, _kizilay, reason: 'office kept');
    expect(find.text('Ulus Ofis'), findsNWidgets(2));
    expect(find.text('Kaydedildi.'), findsOneWidget);
    expect(calls.changed, 0, reason: 'home refreshes when leaving settings');

    await _back(tester);
    expect(calls.changed, 1);
  });

  testWidgets('71: change days and a time, then save', (tester) async {
    final (repo, calls) = await _pump(tester);
    await tester.tap(find.text('Anket saatleri'));
    await tester.pumpAndSettle();
    expect(find.text('BİR İŞ GÜNÜ'), findsOneWidget);
    expect(find.text('11:35'), findsOneWidget, reason: 'nudge 10 min before');
    expect(find.textContaining('Europe/Istanbul'), findsOneWidget);

    await tester.tap(find.text('Cum'));
    await tester.pump();
    await tester.tap(find.text('11:45').first);
    await _pickTime(tester, 12, 15);
    expect(find.text('12:05'), findsOneWidget, reason: 'timeline follows');

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.schedule.toRpcParams(), {
      'p_workdays': [1, 2, 3, 4],
      'p_poll_open_time': '10:30',
      'p_menu_reminder_time': '10:45',
      'p_poll_close_time': '12:15',
    });
    expect(find.text('10:30–12:15'), findsOneWidget, reason: 'back on 68');

    await _back(tester);
    expect(calls.changed, 1);
  });

  testWidgets('71: an invalid schedule cannot be saved', (tester) async {
    final (repo, _) = await _pump(tester);
    await tester.tap(find.text('Anket saatleri'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('11:45').first);
    await _pickTime(tester, 10, 0);
    expect(
      find.text('Saatler sırayla olmalı: açılış, menü hatırlatması, kapanış.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.saved, isEmpty);
  });

  testWidgets('71: a server error is shown and the page stays', (tester) async {
    final (repo, calls) = await _pump(tester);
    repo.failWith = 'not_an_admin';
    await tester.tap(find.text('Anket saatleri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('BİR İŞ GÜNÜ'), findsOneWidget);
    expect(repo.saved, isEmpty);

    await _back(tester);
    await _back(tester);
    expect(calls.changed, 0);
  });

  testWidgets('office: saves the current pin', (tester) async {
    final (repo, _) = await _pump(tester);
    await tester.tap(find.text('Ofis konumu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.office, _kizilay);
    expect(find.text('Yöneticisin · 8 üye · 2 yönetici'), findsOneWidget);
  });

  testWidgets('68: leaving asks first, then closes settings', (tester) async {
    final (repo, calls) = await _pump(tester);
    await tester.ensureVisible(find.text('Gruptan ayrıl'));
    await tester.tap(find.text('Gruptan ayrıl'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(repo.left, isEmpty);

    await tester.tap(find.text('Gruptan ayrıl'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayrıl'));
    await tester.pumpAndSettle();
    expect(repo.left, ['g1']);
    expect(calls.left, 1);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('68: the only admin picks an heir before leaving', (
    tester,
  ) async {
    final (repo, calls) = await _pump(tester);
    repo.otherAdmin = false;
    await tester.ensureVisible(find.text('Gruptan ayrıl'));
    await tester.tap(find.text('Gruptan ayrıl'));
    await tester.pumpAndSettle();

    expect(find.text('Ayrılmadan önce yönetici seç'), findsOneWidget);
    expect(find.text('Önce bir yönetici seç'), findsOneWidget);
    await tester.tap(find.text('Mehmet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mehmet yönetici olsun ve ayrıl'));
    await tester.pumpAndSettle();

    expect(repo.handedTo, ['u3']);
    expect(repo.left, ['g1']);
    expect(calls.left, 1);
  });

  testWidgets('68: deleting needs the group name typed', (tester) async {
    final (repo, calls) = await _pump(tester);
    await tester.ensureVisible(find.text('Grubu sil'));
    await tester.tap(find.text('Grubu sil'));
    await tester.pumpAndSettle();

    expect(find.text('Kızılay Ofis silinsin mi?'), findsOneWidget);
    expect(find.text('8 üye gruptan çıkarılır'), findsOneWidget);
    await tester.tap(find.text('Grubu kalıcı olarak sil'));
    await tester.pumpAndSettle();
    expect(repo.deleted, isEmpty, reason: 'disabled until the name matches');

    await tester.enterText(find.byType(TextField), 'Kızılay Ofis');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grubu kalıcı olarak sil'));
    await tester.pumpAndSettle();
    expect(repo.deleted, ['g1']);
    expect(calls.left, 1);
    expect(find.text('Grup silindi.'), findsOneWidget);
  });
}
