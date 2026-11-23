import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/menu/menu_flow_screen.dart';
import 'package:lunchly/features/menu/menu_repository.dart';
import 'package:lunchly/features/menu/share_intake.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _office = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');
const _team = Group(id: 'g2', name: 'Yazılım Ekibi', inviteCode: 'R8TW2HC5VE');

// A 1×1 transparent PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

final _today = DateTime(2026, 11, 24, 9, 50);

class _FakeSource implements ShareSource {
  _FakeSource([this.launch = const []]);

  final List<SharedFile> launch;
  final controller = StreamController<List<SharedFile>>.broadcast();
  int resets = 0;

  @override
  Future<List<SharedFile>> initial() async => launch;

  @override
  Stream<List<SharedFile>> stream() => controller.stream;

  @override
  Future<void> reset() async => resets++;
}

SharedFile _image(String path) =>
    (path: path, mimeType: 'image/png', isImage: true);

/// Files on "disk", by path.
final _files = <String, Uint8List>{};

ShareIntake _intake(ShareSource source, {DateTime? now}) => ShareIntake(
  source: source,
  clock: () => now ?? _today,
  readFile: (path) async =>
      _files[path] ?? (throw const FileSystemExceptionStub()),
  fileExists: (path) async => _files.containsKey(path),
);

class FileSystemExceptionStub implements Exception {
  const FileSystemExceptionStub();
}

class _FakeMenus extends MenuRepository {
  _FakeMenus({this.existing = const {}})
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final Map<String, Menu> existing;
  final uploads = <({String groupId, int size, String ext})>[];
  final reads = <List<String>>[];
  final published = <({String groupId, bool add})>[];

  @override
  Future<Map<String, Menu>> fetchMenus(
    List<String> groupIds,
    DateTime day,
  ) async => existing;

  @override
  Future<String> uploadImage(
    String groupId,
    Uint8List bytes,
    String extension,
  ) async {
    uploads.add((groupId: groupId, size: bytes.length, ext: extension));
    return '$groupId/${uploads.length}.$extension';
  }

  @override
  Future<List<ReadDish>> read(String groupId, List<String> imagePaths) async {
    reads.add(imagePaths);
    return [
      const ReadDish(
        category: MenuCategory.soup,
        nameTr: 'Ezogelin çorbası',
        nameEn: 'Ezogelin soup',
      ),
      if (reads.length > 1)
        const ReadDish(
          category: MenuCategory.dessert,
          nameTr: 'Sütlaç',
          nameEn: 'Rice pudding',
        ),
    ];
  }

  @override
  Future<void> publish({
    required String groupId,
    required DateTime day,
    required List<String> imagePaths,
    required List<MenuItem> items,
    bool add = false,
  }) async => published.add((groupId: groupId, add: add));
}

/// A stand-in for Today that opens the menu flow like the home screen does.
Future<void> _home(
  WidgetTester tester,
  ShareIntake intake,
  _FakeMenus menus, {
  List<Membership> memberships = const [
    Membership(group: _office, role: 'admin'),
    Membership(group: _team, role: 'member'),
  ],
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
      home: Builder(
        builder: (context) => ShareIntakeListener(
          intake: intake,
          onImages: (images) => openMenuFlow(
            context,
            repository: menus,
            memberships: memberships,
            groupId: memberships.first.group.id,
            myName: 'Boran',
            images: images,
            clock: () => _today,
          ),
          child: const Scaffold(body: Text('Bugün')),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _files
      ..clear()
      ..['/cache/story.png'] = _png;
  });

  group('ShareIntake', () {
    test('keeps an image shared at launch and hands it over once', () async {
      final source = _FakeSource([_image('/cache/story.png')]);
      final intake = _intake(source);
      await intake.init();

      expect(intake.pending.value, ['/cache/story.png']);
      expect(source.resets, 1);

      final image = (await intake.take()).single;
      expect(image.extension, 'png');
      expect(image.bytes, _png);
      expect(intake.pending.value, isNull);
      expect(await intake.take(), isEmpty);
    });

    test('ignores shares without an image', () async {
      final source = _FakeSource([
        (path: 'https://instagram.com/x', mimeType: null, isImage: false),
        (path: '/cache/clip.mp4', mimeType: 'video/mp4', isImage: false),
      ]);
      final intake = _intake(source);
      await intake.init();

      expect(intake.pending.value, isNull);
      expect(source.resets, 1, reason: 'not delivered again');
    });

    test('picks up a share while the app is running', () async {
      final source = _FakeSource();
      final intake = _intake(source);
      await intake.init();
      expect(intake.pending.value, isNull);

      source.controller.add([
        (path: '/cache/note.txt', mimeType: 'text/plain', isImage: false),
        (path: '/cache/story.png', mimeType: 'image/png', isImage: false),
      ]);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(intake.pending.value, ['/cache/story.png']);
    });

    test('a share survives a restart the same day only', () async {
      await _intake(_FakeSource([_image('/cache/story.png')])).init();

      final again = _intake(_FakeSource());
      await again.init();
      expect(again.pending.value, ['/cache/story.png']);

      // Not taken today; the next day it's gone.
      final tomorrow = _intake(
        _FakeSource(),
        now: _today.add(const Duration(days: 1)),
      );
      await tomorrow.init();
      expect(tomorrow.pending.value, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
    });

    test('taking a share forgets the saved copy', () async {
      final intake = _intake(_FakeSource([_image('/cache/story.png')]));
      await intake.init();
      await intake.take();

      final again = _intake(_FakeSource());
      await again.init();
      expect(again.pending.value, isNull);
    });

    test('keeps every image of a share, and adds up shares not taken yet, '
        'to 4', () async {
      for (final n in ['a', 'b', 'c', 'd', 'e']) {
        _files['/cache/$n.png'] = _png;
      }
      final source = _FakeSource([
        _image('/cache/a.png'),
        (path: '/cache/clip.mp4', mimeType: 'video/mp4', isImage: false),
        _image('/cache/b.png'),
      ]);
      final intake = _intake(source);
      await intake.init();
      expect(intake.pending.value, ['/cache/a.png', '/cache/b.png']);

      // The second story, shared before Today took the first.
      source.controller.add([
        _image('/cache/b.png'),
        _image('/cache/c.png'),
        _image('/cache/d.png'),
        _image('/cache/e.png'),
      ]);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(intake.pending.value, [
        '/cache/a.png',
        '/cache/b.png',
        '/cache/c.png',
        '/cache/d.png',
      ]);
      expect(await intake.take(), hasLength(4));
    });

    test('leaves out unusable files when others are fine', () async {
      _files['/cache/IMG_1.heic'] = _png;
      final intake = _intake(
        _FakeSource([_image('/cache/IMG_1.heic'), _image('/cache/story.png')]),
      );
      await intake.init();
      expect(await intake.take(), hasLength(1));
    });

    test('rejects formats the upload does not take', () async {
      _files['/cache/IMG_1.heic'] = _png;
      final intake = _intake(_FakeSource([_image('/cache/IMG_1.heic')]));
      await intake.init();
      await expectLater(intake.take(), throwsA(isA<UnsupportedShare>()));
    });

    test('rejects images over the 10 MB bucket limit', () async {
      _files['/cache/big.jpg'] = Uint8List(ShareIntake.maxBytes + 1);
      final intake = _intake(_FakeSource([_image('/cache/big.jpg')]));
      await intake.init();
      await expectLater(intake.take(), throwsA(isA<UnsupportedShare>()));
    });

    test('does nothing where the share sheet is not set up', () async {
      final source = _FakeSource([_image('/cache/story.png')]);
      final intake = ShareIntake(source: source, enabled: false);
      await intake.init();
      expect(intake.pending.value, isNull);
      expect(source.resets, 0);
    });
  });

  group('ShareIntakeListener', () {
    testWidgets(
      'a share opens the menu flow with the image; a member picks the group '
      'that already has a menu and confirms replacing it',
      (tester) async {
        final menus = _FakeMenus(
          existing: {
            'g2': Menu(
              id: 7,
              groupId: 'g2',
              publishedAt: DateTime(2026, 11, 24, 9, 52),
              publishedByName: 'Ayşe',
              items: const [
                MenuItem(category: MenuCategory.main, nameTr: 'Pilav'),
              ],
            ),
          },
        );
        final source = _FakeSource();
        final intake = _intake(source);
        await intake.init();
        await _home(tester, intake, menus);
        expect(find.text('Bugün'), findsOneWidget);

        // Shared from Instagram while Lunchly is open.
        source.controller.add([_image('/cache/story.png')]);
        await tester.pumpAndSettle();

        // Straight to the intake step, image preselected, no source sheet.
        expect(find.text('Bugünün menüsü bu mu?'), findsOneWidget);
        expect(find.text('Galeriden ekran görüntüleri seç'), findsNothing);
        expect(find.text('HANGİ GRUP İÇİN?'), findsOneWidget);
        expect(find.text('Bugünün menüsüne eklenecek'), findsNothing);

        // The user is only a member of Yazılım Ekibi: members add menus too.
        await _tapText(tester, 'Yazılım Ekibi');
        expect(find.text('Bugünün menüsüne eklenecek'), findsOneWidget);

        await _tapText(tester, 'Menüyü oku');
        expect(menus.uploads.single, (
          groupId: 'g2',
          size: _png.length,
          ext: 'png',
        ));

        await _tapText(tester, 'Menüye ekle');
        expect(find.text('Bugünün menüsüne eklensin mi?'), findsOneWidget);
        await tester.tap(find.text('Menüye ekle').last);
        await tester.pumpAndSettle();
        expect(menus.published, [(groupId: 'g2', add: true)]);
        expect(find.text('Menü güncellendi'), findsOneWidget);
      },
    );

    testWidgets('a share from before sign-in opens once Today shows', (
      tester,
    ) async {
      // Shared at launch; the user then signs in and reaches Today.
      final intake = _intake(_FakeSource([_image('/cache/story.png')]));
      await intake.init();
      final menus = _FakeMenus();
      await _home(
        tester,
        intake,
        menus,
        memberships: const [Membership(group: _office, role: 'member')],
      );

      expect(find.text('Bugünün menüsü bu mu?'), findsOneWidget);
      // One group: no group pick.
      expect(find.text('HANGİ GRUP İÇİN?'), findsNothing);
      await _tapText(tester, 'Menüyü oku');
      await _tapText(tester, 'Menüyü yayınla');
      expect(menus.published, [(groupId: 'g1', add: false)]);
    });

    testWidgets('the next story shared joins the flow that is open', (
      tester,
    ) async {
      final source = _FakeSource([_image('/cache/story.png')]);
      final intake = _intake(source);
      await intake.init();
      final menus = _FakeMenus();
      await _home(tester, intake, menus);
      expect(find.text('Bugünün menüsü bu mu?'), findsOneWidget);

      // Before reading: it joins the screenshots.
      _files['/cache/second.jpg'] = _png;
      source.controller.add([_image('/cache/second.jpg')]);
      await tester.pumpAndSettle();
      expect(find.text('Bugünün menüsü bunlar mı?'), findsOneWidget);
      expect(
        find.text('Paylaşılan görsel bu menüye eklendi · 2/4'),
        findsOneWidget,
      );
      await _tapText(tester, '2 görseli oku');
      expect(menus.reads.single, ['g1/1.png', 'g1/2.jpg']);

      // During review: its new dishes are added.
      _files['/cache/third.png'] = _png;
      source.controller.add([_image('/cache/third.png')]);
      await tester.pumpAndSettle();
      expect(menus.reads.last, ['g1/3.png']);
      expect(find.text('2 yemek · 3 görsel'), findsOneWidget);
      expect(find.byType(MenuFlowScreen), findsOneWidget);

      // Closing the flow goes back to Today.
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Bugün'), findsOneWidget);
      expect(find.byType(MenuFlowScreen), findsNothing);
    });

    testWidgets('after publishing, a new share opens a new flow', (
      tester,
    ) async {
      final source = _FakeSource([_image('/cache/story.png')]);
      final intake = _intake(source);
      await intake.init();
      final menus = _FakeMenus();
      await _home(
        tester,
        intake,
        menus,
        memberships: const [Membership(group: _office, role: 'member')],
      );
      await _tapText(tester, 'Menüyü oku');
      await _tapText(tester, 'Menüyü yayınla');
      expect(find.text('Menü yayınlandı'), findsOneWidget);

      _files['/cache/second.png'] = _png;
      source.controller.add([_image('/cache/second.png')]);
      await tester.pumpAndSettle();
      expect(find.text('Bugünün menüsü bu mu?'), findsOneWidget);
      expect(find.byType(MenuFlowScreen), findsOneWidget);
    });

    testWidgets('an unusable image explains instead of opening the flow', (
      tester,
    ) async {
      _files['/cache/IMG_1.heic'] = _png;
      final intake = _intake(_FakeSource([_image('/cache/IMG_1.heic')]));
      await intake.init();
      await _home(tester, intake, _FakeMenus());

      expect(find.byType(MenuFlowScreen), findsNothing);
      expect(
        find.textContaining('Paylaşılan görseli açamadık'),
        findsOneWidget,
      );
    });
  });
}
