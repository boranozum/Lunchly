import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoDatePicker, GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/brand.dart';
import 'package:lunchly/core/brand_app_icon.dart';
import 'package:lunchly/core/brand_badge.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/group/group_setup_flow.dart';
import 'package:lunchly/features/onboarding/onboarding_widgets.dart';
import 'package:latlong2/latlong.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _group = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'ABCDEFGHJK');

class _FakeRepo extends GroupRepository {
  _FakeRepo()
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final joined = <String>[];
  final created = <String>[];
  final schedules = <GroupSchedule>[];
  final offices = <LatLng?>[];
  final searches = <String>[];

  final autoPollsSent = <bool>[];

  @override
  Future<Group> joinGroup(String inviteCode) async {
    joined.add(inviteCode);
    if (inviteCode != 'ABCDEFGHJK') {
      throw const PostgrestException(message: 'invalid_invite_code');
    }
    return _group;
  }

  @override
  Future<Group> createGroup(
    String name, {
    GroupSchedule schedule = const GroupSchedule(),
    LatLng? office,
    bool autoPolls = true,
  }) async {
    created.add(name);
    autoPollsSent.add(autoPolls);
    schedules.add(schedule);
    offices.add(office);
    return _group;
  }

  @override
  Future<List<PlaceResult>> searchPlaces(
    String query, {
    required String lang,
    LatLng? near,
  }) async {
    searches.add(query);
    if (!query.toLowerCase().contains('kızılay')) return const [];
    return const [
      PlaceResult(
        name: 'Kızılay Meydanı',
        address: 'Kızılay, Çankaya/Ankara',
        point: _kizilay,
      ),
    ];
  }

  @override
  Future<String?> placeLabel(LatLng point, {required String lang}) async =>
      'Bahçelievler, Çankaya';
}

const _kizilay = LatLng(39.9208, 32.8541);
const _here = LatLng(39.9255, 32.8366);

/// Blank tiles, so the map never touches the network.
class _NoTiles extends TileProvider {
  static final _png = Uint8List.fromList(const [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0x15,
    0xC4,
    0x89,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x44,
    0x41,
    0x54,
    0x78,
    0x9C,
    0x63,
    0x00,
    0x01,
    0x00,
    0x00,
    0x05,
    0x00,
    0x01,
    0x0D,
    0x0A,
    0x2D,
    0xB4,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ]);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_png);
}

const _permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
const _notification = 17, _locationWhenInUse = 5, _denied = 0, _granted = 1;

/// Fakes the permission plugin: every permission has [status], and a request
/// answers [answer]. Returns the plugin calls received.
List<MethodCall> _fakePermissions(int status, {int answer = _granted}) {
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_permissions, (call) async {
    calls.add(call);
    return switch (call.method) {
      'checkPermissionStatus' => status,
      'requestPermissions' => {
        for (final p in (call.arguments as List).cast<int>()) p: answer,
      },
      _ => null,
    };
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_permissions, null));
  return calls;
}

List<MethodCall> _fakeNotificationPermission(int status) =>
    _fakePermissions(status);

Iterable<MethodCall> _requests(List<MethodCall> calls, int permission) =>
    calls.where(
      (c) =>
          c.method == 'requestPermissions' &&
          (c.arguments as List).contains(permission),
    );

/// Fakes the device position. Returns how often it was asked for.
List<MethodCall> _fakePosition(LatLng at) {
  final calls = <MethodCall>[];
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    calls.add(call);
    return switch (call.method) {
      'getCurrentPosition' => {
        'latitude': at.latitude,
        'longitude': at.longitude,
        'timestamp': 0,
        'accuracy': 5.0,
        'altitude': 0.0,
        'heading': 0.0,
        'speed': 0.0,
        'speed_accuracy': 0.0,
      },
      _ => null,
    };
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return calls;
}

Future<void> _joinWithValidCode(WidgetTester tester) async {
  await tester.tap(find.text('Davet koduyla katıl'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), 'ABCDEFGHJK');
  await tester.tap(find.text('Gruba katıl'));
  await tester.pumpAndSettle();
}

/// 28 → 29: names the group and continues to the location step.
Future<void> _toLocation(WidgetTester tester) async {
  await tester.tap(find.text('Yeni grup oluştur'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), 'Kızılay Ofis');
  await tester.tap(find.text('Devam'));
  await tester.pumpAndSettle();
}

/// On 29: searches "Kızılay" and picks the result.
Future<void> _searchAndPick(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'Kızılay');
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Kızılay Meydanı'));
  await tester.pumpAndSettle();
}

/// 28 → 29 → 30: names the group, picks the office, continues to the
/// schedule step.
Future<void> _toSchedule(WidgetTester tester) async {
  await _toLocation(tester);
  await _searchAndPick(tester);
  await tester.tap(find.text('Konumu onayla'));
  await tester.pumpAndSettle();
}

/// Picks [hour]:[minute] in the open time-wheel sheet and confirms it.
Future<void> _pickTime(WidgetTester tester, int hour, int minute) async {
  await tester.pumpAndSettle();
  tester
      .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
      .onDateTimeChanged(DateTime(2024, 1, 1, hour, minute));
  await tester.tap(find.text('Tamam'));
  await tester.pumpAndSettle();
}

Future<(_FakeRepo, List<Group>)> _pump(
  WidgetTester tester, {
  bool reduceMotion = true,
}) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  final repo = _FakeRepo();
  final done = <Group>[];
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
      // Reduced motion, like most tests: the badge and pickers stay still.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: GroupSetupFlow(
        displayName: 'Boran',
        repository: repo,
        onDone: done.add,
        mapTileProvider: _NoTiles(),
      ),
    ),
  );
  return (repo, done);
}

void main() {
  // Real text widths, so layout checks hold: the test font's square glyphs
  // wrap far more than the app's. The invite code's monospace face is close
  // enough in Jakarta Bold.
  setUpAll(() async {
    for (final family in [fontFamily, 'monospace']) {
      final loader = FontLoader(family);
      for (final weight in ['Medium', 'Bold']) {
        final bytes = File('assets/fonts/PlusJakartaSans-$weight.ttf')
            .readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }
  });

  testWidgets('25 → 26: choose, then join with a cleaned-up code', (
    tester,
  ) async {
    _fakeNotificationPermission(_granted);
    final (repo, done) = await _pump(tester);
    expect(find.text('Merhaba Boran! Şimdi bir grup lazım.'), findsOneWidget);
    expect(find.text('Farklı e-postayla giriş yap'), findsOneWidget);

    await tester.tap(find.text('Davet koduyla katıl'));
    await tester.pumpAndSettle();
    expect(find.text('Davet kodunu gir'), findsOneWidget);

    // Lower case, dash, and ambiguous characters (0 O 1 I L) are dropped.
    await tester.enterText(find.byType(TextField), 'abcde-0O1IL-fghjk');
    await tester.pump();
    expect(find.text('ABCDE FGHJK'), findsOneWidget);

    await tester.tap(find.text('Gruba katıl'));
    await tester.pumpAndSettle();
    expect(repo.joined, ['ABCDEFGHJK']);
    expect(done, [_group]);
  });

  testWidgets('27: wrong code shows the inline error', (tester) async {
    final (repo, done) = await _pump(tester);
    await tester.tap(find.text('Davet koduyla katıl'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ZZZZZZZZZZ');
    await tester.tap(find.text('Gruba katıl'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Davet kodu hatalı. Kod yenilenmiş olabilir; gruptan güncel kodu iste.',
      ),
      findsOneWidget,
    );
    expect(done, isEmpty);

    // Editing clears the error.
    await tester.enterText(find.byType(TextField), 'ZZZZ');
    await tester.pump();
    expect(find.textContaining('Davet kodu hatalı'), findsNothing);
  });

  testWidgets('incomplete code does not call the server', (tester) async {
    final (repo, _) = await _pump(tester);
    await tester.tap(find.text('Davet koduyla katıl'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ABCDE');
    await tester.tap(find.text('Gruba katıl'));
    await tester.pumpAndSettle();
    expect(repo.joined, isEmpty);
  });

  testWidgets('28: name the new group', (tester) async {
    final (repo, done) = await _pump(tester);
    await tester.tap(find.text('Yeni grup oluştur'));
    await tester.pumpAndSettle();
    expect(find.text('Grubun adı ne?'), findsOneWidget);
    expect(find.text('Yeni grup · 1/3'), findsOneWidget);

    await tester.tap(find.text('Devam'));
    await tester.pump();
    expect(find.text('Bu alan zorunlu.'), findsOneWidget);
    expect(repo.created, isEmpty);

    await tester.enterText(find.byType(TextField), '  Kızılay Ofis  ');
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();
    expect(find.text('Ofis nerede?'), findsOneWidget, reason: 'goes to 29');
    expect(repo.created, isEmpty, reason: 'created only after the schedule');
  });

  testWidgets('29: permission granted → the pin starts where the user is', (
    tester,
  ) async {
    final permissions = _fakePermissions(_denied, answer: _granted);
    final positions = _fakePosition(_here);
    final (repo, _) = await _pump(tester);
    await _toLocation(tester);

    expect(find.text('Yeni grup · 2/3'), findsOneWidget);
    expect(
      _requests(permissions, _locationWhenInUse),
      hasLength(1),
      reason: 'the system prompt shows as the step opens',
    );
    expect(
      positions.where((c) => c.method == 'getCurrentPosition'),
      isNotEmpty,
    );
    expect(find.text('Bahçelievler, Çankaya'), findsOneWidget);
    expect(
      find.text('Pini sürükleyerek binanın girişine taşı'),
      findsOneWidget,
    );

    await tester.tap(find.text('Konumu onayla'));
    await tester.pumpAndSettle();
    expect(find.text('Yeni grup · 3/3'), findsOneWidget);
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    expect(repo.offices, [_here]);
  });

  testWidgets('29: permission denied → no pin until one is picked', (
    tester,
  ) async {
    final permissions = _fakePermissions(_denied, answer: _denied);
    final positions = _fakePosition(_here);
    final (repo, _) = await _pump(tester);
    await _toLocation(tester);

    expect(_requests(permissions, _locationWhenInUse), hasLength(1));
    expect(positions, isEmpty);
    expect(find.text('Henüz konum seçilmedi'), findsOneWidget);
    expect(find.byType(MarkerLayer), findsNothing, reason: 'no default pin');

    // Confirming without a pin stays on 29 and says what to do.
    await tester.tap(find.text('Konumu onayla'));
    await tester.pump();
    expect(find.text('Ofis nerede?'), findsOneWidget);
    expect(
      find.text('Adres ara ya da haritaya dokunarak pin koy'),
      findsNWidgets(2),
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await _searchAndPick(tester);
    expect(repo.searches, ['Kızılay']);
    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.text('Henüz konum seçilmedi'), findsNothing);

    await tester.tap(find.text('Konumu onayla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    expect(repo.offices, [_kizilay]);
  });

  testWidgets('29: tapping the map drops the pin there', (tester) async {
    final (repo, _) = await _pump(tester); // no permission plugin
    await _toLocation(tester);
    expect(find.byType(MarkerLayer), findsNothing);

    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    // The map waits out its double-tap window before reporting a tap.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.text('Bahçelievler, Çankaya'), findsOneWidget);

    await tester.tap(find.text('Konumu onayla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    final office = repo.offices.single!;
    // The map opens on all of Turkey, centred near 39.0, 35.2.
    expect(office.latitude, closeTo(39.0, 0.5));
    expect(office.longitude, closeTo(35.2, 0.5));
  });

  testWidgets('29: no search results', (tester) async {
    await _pump(tester);
    await _toLocation(tester);
    await tester.enterText(find.byType(TextField), 'Nowhere');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Sonuç bulunamadı.'), findsOneWidget);
  });

  testWidgets('29: back from 30 keeps the pin and does not ask again', (
    tester,
  ) async {
    final permissions = _fakePermissions(_denied, answer: _denied);
    await _pump(tester);
    await _toSchedule(tester);
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Ofis nerede?'), findsOneWidget);
    expect(find.text('Kızılay Meydanı'), findsOneWidget);
    expect(_requests(permissions, _locationWhenInUse), hasLength(1));
  });

  testWidgets('30: defaults create the group as shown', (tester) async {
    final (repo, done) = await _pump(tester);
    await _toSchedule(tester);
    expect(find.text('Yeni grup · 3/3'), findsOneWidget);
    expect(find.text('İş günleri'), findsOneWidget);
    for (final day in ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text('10:30'), findsOneWidget);
    expect(find.text('10:45'), findsOneWidget);
    expect(find.text('11:45'), findsOneWidget);

    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    expect(repo.created, ['Kızılay Ofis']);
    final schedule = repo.schedules.single;
    expect(schedule.workdays, {1, 2, 3, 4, 5});
    expect(schedule.toRpcParams(), {
      'p_workdays': [1, 2, 3, 4, 5],
      'p_poll_open_time': '10:30',
      'p_menu_reminder_time': '10:45',
      'p_poll_close_time': '11:45',
    });
    expect(repo.offices, [_kizilay]);
    expect(repo.autoPollsSent, [true]);
    expect(find.text('Grubun hazır'), findsOneWidget, reason: 'goes to 31');
    expect(done, isEmpty);
  });

  testWidgets('118: without automatic polls no schedule is asked', (
    tester,
  ) async {
    final (repo, _) = await _pump(tester);
    await _toSchedule(tester);
    expect(find.text('Her gün otomatik aç'), findsOneWidget);
    expect(find.text('İş günleri'), findsOneWidget);

    await tester.tap(find.text('Her gün otomatik aç'));
    await tester.pumpAndSettle();
    expect(find.text('İş günleri'), findsNothing);
    expect(find.text('10:30'), findsNothing);
    expect(
      find.textContaining('Anket saatleri ve günleri sorulmaz'),
      findsOneWidget,
    );

    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    expect(repo.created, ['Kızılay Ofis']);
    expect(repo.autoPollsSent, [false]);
    expect(find.text('Grubun hazır'), findsOneWidget);
  });

  testWidgets('31: the logo badge celebrates the new group, at rest', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    await _toSchedule(tester);
    await tester.tap(find.text('Grubu oluştur'));
    // Reduced motion: nothing to wait for, so this settles at once.
    await tester.pumpAndSettle();

    expect(find.byType(LunchlyBadge), findsOneWidget);
    final bowl = find.descendant(
      of: find.byType(LunchlyBadge),
      matching: find.byType(LunchlyBowl),
    );
    expect(tester.widget<LunchlyBowl>(bowl).rise, 1, reason: 'dots at rest');
    expect(tester.getSize(bowl), const Size.square(72));
    // Decorative: the group name is the heading.
    expect(
      find.descendant(
        of: find.byType(LunchlyBadge),
        matching: find.byWidgetPredicate((w) => w is ExcludeSemantics),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text('Kızılay Ofis')),
      isSemantics(label: 'Kızılay Ofis', isHeader: true),
    );
    semantics.dispose();
  });

  testWidgets('31: with motion the badge plays once, then rests', (
    tester,
  ) async {
    await _pump(tester, reduceMotion: false);
    await _toSchedule(tester);
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pump();
    await tester.pump();
    final bowl = find.byType(LunchlyBowl);
    expect(tester.widget<LunchlyBowl>(bowl).rise, lessThan(1));

    // No endless loop: this would time out otherwise.
    await tester.pumpAndSettle();
    expect(tester.widget<LunchlyBowl>(bowl).rise, 1);
  });

  testWidgets('31: on a small phone the code stays above the share button', (
    tester,
  ) async {
    await _pump(tester);
    await _toSchedule(tester);
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    // Only this step is checked at the small size.
    tester.view.physicalSize =
        const Size(360, 640) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();

    expect(find.byType(LunchlyBadge), findsOneWidget);
    final code = tester.getRect(find.text('ABCDE FGHJK'));
    final share = tester.getRect(
      find.widgetWithText(PrimaryCtaButton, 'Davet kodunu paylaş'),
    );
    // The scrolling body ends where the footer starts, 16 px above the button.
    expect(code.bottom, lessThanOrEqualTo(share.top - 16));
  });

  testWidgets('30: toggle work days and change a time', (tester) async {
    final (repo, _) = await _pump(tester);
    await _toSchedule(tester);

    await tester.tap(find.text('Cum'));
    await tester.tap(find.text('Cmt'));
    await tester.pump();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Cumartesi')),
      isSemantics(label: 'Cumartesi', isButton: true, isToggled: true),
    );

    await tester.tap(find.text('11:45'));
    await tester.pumpAndSettle();
    await _pickTime(tester, 12, 15);
    expect(find.text('12:15'), findsOneWidget);

    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    expect(repo.schedules.single.toRpcParams(), {
      'p_workdays': [1, 2, 3, 4, 6],
      'p_poll_open_time': '10:30',
      'p_menu_reminder_time': '10:45',
      'p_poll_close_time': '12:15',
    });
  });

  testWidgets('30: invalid schedule shows why and does not create', (
    tester,
  ) async {
    final (repo, _) = await _pump(tester);
    await _toSchedule(tester);

    // Close before the menu reminder.
    await tester.tap(find.text('11:45'));
    await tester.pumpAndSettle();
    await _pickTime(tester, 10, 40);
    const orderError =
        'Saatler sırayla olmalı: açılış, menü hatırlatması, kapanış.';
    expect(find.text(orderError), findsOneWidget);
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    expect(repo.created, isEmpty);

    // Fix the close, then drop every work day.
    await tester.tap(find.text('10:40'));
    await tester.pumpAndSettle();
    await _pickTime(tester, 11, 45);
    expect(find.text(orderError), findsNothing);
    for (final day in ['Pzt', 'Sal', 'Çar', 'Per', 'Cum']) {
      await tester.tap(find.text(day));
    }
    await tester.pump();
    expect(find.text('En az bir iş günü seç.'), findsOneWidget);
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();
    expect(repo.created, isEmpty);
  });

  testWidgets('30: back returns to the name, which is kept', (tester) async {
    await _pump(tester);
    await _toSchedule(tester);
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Grubun adı ne?'), findsOneWidget);
    expect(find.text('Kızılay Ofis'), findsOneWidget);
  });

  testWidgets('31: group ready, copy the code, share later', (tester) async {
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    _fakeNotificationPermission(_granted); // already decided: skip 32

    final (_, done) = await _pump(tester);
    await _toSchedule(tester);
    await tester.tap(find.text('Grubu oluştur'));
    await tester.pumpAndSettle();

    expect(find.text('Kızılay Ofis'), findsOneWidget);
    expect(find.text('ABCDE FGHJK'), findsOneWidget);
    expect(find.text('Davet kodunu paylaş'), findsOneWidget);
    expect(find.byTooltip('Geri'), findsNothing);

    await tester.tap(find.text('Kodu kopyala'));
    await tester.pump();
    expect(copied, 'ABCDEFGHJK');
    expect(find.text('Kopyalandı'), findsOneWidget);
    expect(find.text('Davet kodu kopyalandı.'), findsOneWidget);

    await tester.tap(find.text('Sonra paylaşırım'));
    await tester.pumpAndSettle();
    expect(done, [_group]);

    // Location was granted, so the location step asked Geolocator for a fix;
    // tests have no plugin, so let its 10 s time limit run out.
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('32: after joining, ask for notifications', (tester) async {
    final calls = _fakeNotificationPermission(_denied);
    final (_, done) = await _pump(tester);
    await _joinWithValidCode(tester);

    expect(find.text('Kararı kaçırma'), findsOneWidget);
    expect(find.text('Anket açıldı'), findsOneWidget);
    expect(find.text('Kızılay Ofis grubuna katıldın.'), findsOneWidget);
    expect(done, isEmpty);
    // Each sample notification carries the real app icon.
    expect(find.byType(LunchlyAppIcon), findsNWidgets(4));
    expect(find.byIcon(Icons.restaurant), findsNothing);

    await tester.tap(find.text('Bildirimlere izin ver'));
    await tester.pumpAndSettle();
    expect(_requests(calls, _notification), hasLength(1));
    expect(done, [_group]);
  });

  testWidgets('32: "Not now" finishes without the system prompt', (
    tester,
  ) async {
    final calls = _fakeNotificationPermission(_denied);
    final (_, done) = await _pump(tester);
    await _joinWithValidCode(tester);

    await tester.tap(find.text('Şimdi değil'));
    await tester.pumpAndSettle();
    expect(_requests(calls, _notification), isEmpty);
    expect(done, [_group]);
  });

  testWidgets('32 is skipped when notifications are already decided', (
    tester,
  ) async {
    _fakeNotificationPermission(_granted);
    final (_, done) = await _pump(tester);
    await _joinWithValidCode(tester);
    expect(find.text('Kararı kaçırma'), findsNothing);
    expect(done, [_group]);
  });

  testWidgets('back returns to the choice', (tester) async {
    await _pump(tester);
    expect(find.byTooltip('Geri'), findsNothing, reason: 'no back on 25');

    await tester.tap(find.text('Yeni grup oluştur'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Merhaba Boran! Şimdi bir grup lazım.'), findsOneWidget);
  });
}
