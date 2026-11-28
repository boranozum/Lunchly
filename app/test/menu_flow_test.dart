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
import 'package:lunchly/features/menu/menu_widgets.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _office = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');
const _team = Group(id: 'g2', name: 'Yazılım Ekibi', inviteCode: 'R8TW2HC5VE');

// A 1×1 transparent PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _FakeMenus extends MenuRepository {
  _FakeMenus({
    this.existing = const {},
    this.dishes = const [],
    this.laterDishes = const [],
    this.readError,
    this.translation = const [],
  }) : super(
         SupabaseClient(
           'http://localhost',
           'test',
           authOptions: const AuthClientOptions(autoRefreshToken: false),
         ),
       );

  final Map<String, Menu> existing;

  /// What the first read returns...
  final List<ReadDish> dishes;

  /// ...and the reads after it, in order (then [dishes] again).
  final List<List<ReadDish>> laterDishes;
  final Object? readError;
  final List<String> translation;

  final uploads = <String>[];
  final reads = <List<String>>[];
  final translated = <List<String>>[];
  final published =
      <
        ({
          String groupId,
          List<String> imagePaths,
          List<MenuItem> items,
          bool add,
        })
      >[];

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
    uploads.add(groupId);
    return '$groupId/${uploads.length}.$extension';
  }

  @override
  Future<List<ReadDish>> read(String groupId, List<String> imagePaths) async {
    reads.add(imagePaths);
    if (readError != null) throw readError!;
    final n = reads.length - 2;
    return n >= 0 && n < laterDishes.length ? laterDishes[n] : dishes;
  }

  @override
  Future<List<String>> translate(String groupId, List<String> names) async {
    translated.add(names);
    return translation;
  }

  @override
  Future<void> publish({
    required String groupId,
    required DateTime day,
    required List<String> imagePaths,
    required List<MenuItem> items,
    bool add = false,
  }) async {
    published.add((
      groupId: groupId,
      imagePaths: imagePaths,
      items: items,
      add: add,
    ));
  }
}

Future<void> _open(
  WidgetTester tester,
  _FakeMenus menus, {
  bool withImage = true,
  int images = 1,
  List<Membership>? memberships,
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
      home: MenuFlowScreen(
        repository: menus,
        memberships:
            memberships ??
            const [
              Membership(group: _office, role: 'admin'),
              Membership(group: _team, role: 'member'),
            ],
        groupId: _office.id,
        myName: 'Boran',
        images: [
          if (withImage)
            for (var i = 0; i < images; i++) (bytes: _png, extension: 'png'),
        ],
        clock: () => DateTime(2026, 11, 24, 9, 50),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Menu _menuBy(String name, int count) => Menu(
  id: 7,
  groupId: _office.id,
  publishedAt: DateTime(2026, 11, 24, 9, 52),
  publishedByName: name,
  items: [
    for (var i = 0; i < count; i++)
      MenuItem(category: MenuCategory.main, nameTr: 'Yemek $i'),
  ],
);

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('reads a screenshot, flags unclear dishes, publishes', (
    tester,
  ) async {
    final menus = _FakeMenus(
      dishes: const [
        ReadDish(
          category: MenuCategory.soup,
          nameTr: 'Ezogelin çorbası',
          nameEn: 'Ezogelin soup',
        ),
        ReadDish(
          category: MenuCategory.main,
          nameTr: 'Etli kuru fasulye',
          nameEn: 'White beans with meat',
          unsure: true,
        ),
      ],
    );
    await _open(tester, menus);

    expect(find.text('Bugünün menüsü bu mu?'), findsOneWidget);
    expect(find.text('HANGİ GRUP İÇİN?'), findsOneWidget);
    expect(find.text('Bugün için henüz menü yok'), findsNWidgets(2));

    // Pick the other group before reading.
    await _tapText(tester, 'Yazılım Ekibi');
    await _tapText(tester, 'Menüyü oku');

    expect(menus.uploads, ['g2']);
    expect(menus.reads, [
      ['g2/1.png'],
    ]);
    expect(find.text('2 yemek bulundu'), findsOneWidget);
    expect(find.text('1 tanesinden emin değiliz'), findsOneWidget);
    expect(find.text('Görselde net değil, kontrol et'), findsOneWidget);

    await _tapText(tester, 'Doğru');
    expect(find.text('Görselde net değil, kontrol et'), findsNothing);

    await _tapText(tester, 'Menüyü yayınla');
    expect(menus.translated, isEmpty, reason: 'English names were read');
    expect(menus.published, hasLength(1));
    final sent = menus.published.single;
    expect(sent.groupId, 'g2');
    expect(sent.imagePaths, ['g2/1.png']);
    expect(sent.add, isFalse);
    expect(
      [for (final i in sent.items) i.nameTr],
      ['Ezogelin çorbası', 'Etli kuru fasulye'],
    );
    expect(find.text('Menü yayınlandı'), findsOneWidget);
    expect(find.text('Boran yükledi · şimdi'), findsOneWidget);
  });

  testWidgets('no menu in the image offers retry, other image and manual', (
    tester,
  ) async {
    final menus = _FakeMenus();
    await _open(tester, menus);
    await _tapText(tester, 'Menüyü oku');

    expect(find.text('Bu görselde menü bulamadık'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
    expect(find.text('Başka görsel seç'), findsOneWidget);

    await _tapText(tester, 'Elle yaz');
    expect(find.text('Menüyü elle yaz'), findsOneWidget);
  });

  testWidgets('the daily read limit hides retry', (tester) async {
    final menus = _FakeMenus(
      readError: const MenuReadException('menu_read_limit'),
    );
    await _open(tester, menus);
    await _tapText(tester, 'Menüyü oku');

    expect(find.text('Menüyü şu an okuyamadık'), findsOneWidget);
    expect(
      find.textContaining('Bugün çok sayıda menü okuttun'),
      findsOneWidget,
    );
    expect(find.text('Tekrar dene'), findsNothing);
  });

  testWidgets('manual entry translates empty English names when publishing', (
    tester,
  ) async {
    final menus = _FakeMenus(translation: const ['Lentil soup']);
    await _open(tester, menus, withImage: false);

    expect(find.text('Menüyü elle yaz'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Mercimek çorbası');
    await tester.pumpAndSettle();
    await _tapText(tester, 'Menüyü yayınla');

    expect(menus.translated, [
      ['Mercimek çorbası'],
    ]);
    final item = menus.published.single.items.single;
    expect(item.nameTr, 'Mercimek çorbası');
    expect(item.nameEn, 'Lentil soup');
    expect(menus.published.single.imagePaths, isEmpty);
  });

  testWidgets('over an existing menu, adding is the default', (tester) async {
    final menus = _FakeMenus(
      existing: {
        'g1': Menu(
          id: 7,
          groupId: 'g1',
          publishedAt: DateTime(2026, 11, 24, 9, 52),
          publishedByName: 'Ayşe',
          items: const [
            MenuItem(category: MenuCategory.soup, nameTr: 'Ezogelin çorbası'),
            MenuItem(category: MenuCategory.main, nameTr: 'Tavuk sote'),
          ],
        ),
      },
      dishes: const [
        ReadDish(
          category: MenuCategory.dessert,
          nameTr: 'Sütlaç',
          nameEn: 'Rice pudding',
        ),
        ReadDish(
          category: MenuCategory.soup,
          nameTr: 'EZOGELİN ÇORBASI',
          nameEn: 'Ezogelin soup',
        ),
      ],
    );
    await _open(
      tester,
      menus,
      memberships: const [Membership(group: _office, role: 'admin')],
    );

    expect(find.text('Bugünün menüsüne eklenecek'), findsOneWidget);
    expect(
      find.textContaining('Menüyü Ayşe yükledi (09:52 · 2 yemek)'),
      findsOneWidget,
    );

    await _tapText(tester, 'Menüyü oku');
    expect(
      find.text('Mevcut menüye eklenir, aynı yemekler atlanır'),
      findsOneWidget,
    );
    await _tapText(tester, 'Menüye ekle');
    expect(find.text('Bugünün menüsüne eklensin mi?'), findsOneWidget);
    expect(find.text('+1 yemek'), findsOneWidget);
    expect(
      find.textContaining('Eklenince 3 yemek olur. 1 yemek zaten menüde'),
      findsOneWidget,
    );

    await _tapText(tester, 'Vazgeç');
    expect(menus.published, isEmpty);

    await _tapText(tester, 'Menüye ekle');
    await tester.tap(find.text('Menüye ekle').last);
    await tester.pumpAndSettle();
    final sent = menus.published.single;
    expect(sent.add, isTrue);
    expect(sent.imagePaths, ['g1/1.png']);
    expect(find.text('Menü güncellendi'), findsOneWidget);
    expect(find.textContaining('1 yemek eklendi'), findsOneWidget);
    expect(find.text('Ayşe ve Boran yükledi · şimdi'), findsOneWidget);
    // The card shows the whole menu: soup, main, then the new dessert.
    expect(find.text('Sütlaç'), findsOneWidget);
    expect(find.text('Tavuk sote'), findsOneWidget);
  });

  testWidgets('the sheet can still replace the whole menu', (tester) async {
    final menus = _FakeMenus(
      existing: {'g1': _menuBy('Ayşe', 4)},
      dishes: const [
        ReadDish(
          category: MenuCategory.soup,
          nameTr: 'Tarhana',
          nameEn: 'Tarhana soup',
        ),
      ],
    );
    await _open(
      tester,
      menus,
      memberships: const [Membership(group: _office, role: 'admin')],
    );
    await _tapText(tester, 'Menüyü oku');
    await _tapText(tester, 'Menüye ekle');
    await _tapText(tester, 'Hepsini değiştir (1 yemek)');
    expect(menus.published.single.add, isFalse);
    expect(find.text('Menü yayınlandı'), findsOneWidget);
  });

  testWidgets('reads several screenshots together in one call', (tester) async {
    final menus = _FakeMenus(
      dishes: const [
        ReadDish(
          category: MenuCategory.main,
          nameTr: 'Tavuk sote',
          nameEn: 'Chicken sauté',
        ),
        ReadDish(category: MenuCategory.dessert, nameTr: 'Sütlaç', nameEn: ''),
      ],
    );
    await _open(
      tester,
      menus,
      images: 3,
      memberships: const [Membership(group: _office, role: 'admin')],
    );

    expect(find.text('Bugünün menüsü bunlar mı?'), findsOneWidget);
    expect(find.text('EKRAN GÖRÜNTÜLERİ · 3/4'), findsOneWidget);

    // Drop the third one.
    await tester.tap(find.byTooltip('3. görseli çıkar'));
    await tester.pumpAndSettle();
    expect(find.text('EKRAN GÖRÜNTÜLERİ · 2/4'), findsOneWidget);

    await _tapText(tester, '2 görseli oku');
    expect(menus.reads, [
      ['g1/1.png', 'g1/2.png'],
    ]);
    expect(find.text('2 yemek · 2 görsel'), findsOneWidget);
    expect(
      find.text('Başka hikâye ekle (tatlılar, yan yemekler…) · 2/4'),
      findsOneWidget,
    );

    await _tapText(tester, 'Menüyü yayınla');
    expect(menus.published.single.imagePaths, ['g1/1.png', 'g1/2.png']);
  });

  testWidgets('a story shared during review adds only its new dishes', (
    tester,
  ) async {
    final menus = _FakeMenus(
      dishes: const [
        ReadDish(
          category: MenuCategory.soup,
          nameTr: 'Ezogelin çorbası',
          nameEn: 'Ezogelin soup',
        ),
        ReadDish(
          category: MenuCategory.side,
          nameTr: 'Bulgur pilavı',
          nameEn: 'Bulgur pilaf',
        ),
      ],
      laterDishes: const [
        [
          ReadDish(
            category: MenuCategory.side,
            nameTr: 'Bulgur Pilavı',
            nameEn: 'Bulgur pilaf',
          ),
          ReadDish(
            category: MenuCategory.dessert,
            nameTr: 'Sütlaç',
            nameEn: '',
          ),
          ReadDish(category: MenuCategory.other, nameTr: 'Ayran', nameEn: ''),
        ],
      ],
    );
    await _open(
      tester,
      menus,
      memberships: const [Membership(group: _office, role: 'admin')],
    );
    await _tapText(tester, 'Menüyü oku');

    // The user fixes a dish, then shares the dessert story.
    await tester.enterText(
      find.widgetWithText(TextField, 'Ezogelin çorbası'),
      'Ezogelin',
    );
    await tester.pumpAndSettle();
    expect(addToOpenMenuFlow([(bytes: _png, extension: 'png')]), isTrue);
    await tester.pumpAndSettle();

    expect(menus.reads.last, ['g1/2.png'], reason: 'only the new image');
    expect(find.text('4 yemek · 2 görsel'), findsOneWidget);
    expect(
      find.text(
        'Yeni görselden 2 yemek eklendi. 1 tanesi zaten listede olduğu için '
        'atlandı.',
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'Ezogelin'), findsOneWidget);
    await tester.dragUntilVisible(
      find.widgetWithText(TextField, 'Ayran'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    expect(find.text('YENİ'), findsNWidgets(2));

    await _tapText(tester, 'Menüyü yayınla');
    expect(
      [for (final i in menus.published.single.items) i.nameTr],
      ['Ezogelin', 'Bulgur pilavı', 'Sütlaç', 'Ayran'],
    );
  });

  testWidgets('a story that is not a menu is dropped, the list stays', (
    tester,
  ) async {
    final menus = _FakeMenus(
      dishes: const [
        ReadDish(category: MenuCategory.main, nameTr: 'Mantı', nameEn: ''),
      ],
      laterDishes: const [[]],
    );
    await _open(
      tester,
      menus,
      memberships: const [Membership(group: _office, role: 'admin')],
    );
    await _tapText(tester, 'Menüyü oku');
    addToOpenMenuFlow([(bytes: _png, extension: 'png')]);
    await tester.pumpAndSettle();

    expect(find.text('Bu görselde menü bulamadık'), findsOneWidget);
    expect(find.text('1 yemek bulundu'), findsOneWidget);
  });

  test('dishKey and mergeMenuItems follow Turkish case rules', () {
    expect(dishKey('  BULGUR   PİLAVI '), dishKey('Bulgur pilavı'));
    expect(dishKey('İskender'), isNot(dishKey('Iskender')));
    final merged = mergeMenuItems(
      const [
        MenuItem(category: MenuCategory.main, nameTr: 'Tavuk sote'),
        MenuItem(category: MenuCategory.dessert, nameTr: 'Sütlaç'),
      ],
      const [
        MenuItem(category: MenuCategory.soup, nameTr: 'Tarhana'),
        MenuItem(category: MenuCategory.dessert, nameTr: 'SÜTLAÇ'),
      ],
    );
    expect(
      [for (final i in merged.items) i.nameTr],
      ['Tarhana', 'Tavuk sote', 'Sütlaç'],
    );
    expect((merged.added, merged.skipped), (1, 1));
  });

  testWidgets('the Today card shows English names, falling back to Turkish', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: MenuCard(
            menu: Menu(
              id: 1,
              groupId: 'g1',
              publishedAt: DateTime(2026, 11, 24, 9, 52),
              publishedByName: 'Ayşe',
              items: const [
                MenuItem(
                  category: MenuCategory.soup,
                  nameTr: 'Ezogelin çorbası',
                  nameEn: 'Ezogelin soup',
                ),
                MenuItem(category: MenuCategory.dessert, nameTr: 'Sütlaç'),
                MenuItem(
                  category: MenuCategory.soup,
                  nameTr: 'Yayla çorbası',
                  nameEn: 'Yogurt soup',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Cafeteria menu'), findsOneWidget);
    expect(find.text('Added by Ayşe · 09:52'), findsOneWidget);
    // One row per category: the label once, its dishes joined with " · ".
    expect(find.text('Ezogelin soup · Yogurt soup'), findsOneWidget);
    expect(find.text('SOUP'), findsOneWidget);
    expect(find.text('Sütlaç'), findsOneWidget);
    expect(find.text('DESSERT'), findsOneWidget);
  });
}
