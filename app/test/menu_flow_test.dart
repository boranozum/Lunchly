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
  final List<ReadDish> dishes;
  final Object? readError;
  final List<String> translation;

  final uploads = <String>[];
  final reads = <String>[];
  final translated = <List<String>>[];
  final published =
      <({String groupId, String? imagePath, List<MenuItem> items})>[];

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
    return '$groupId/1.$extension';
  }

  @override
  Future<List<ReadDish>> read(String groupId, String imagePath) async {
    reads.add(imagePath);
    if (readError != null) throw readError!;
    return dishes;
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
    required String? imagePath,
    required List<MenuItem> items,
  }) async {
    published.add((groupId: groupId, imagePath: imagePath, items: items));
  }
}

Future<void> _open(
  WidgetTester tester,
  _FakeMenus menus, {
  bool withImage = true,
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
        image: withImage ? (bytes: _png, extension: 'png') : null,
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
    expect(menus.reads, ['g2/1.png']);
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
    expect(sent.imagePath, 'g2/1.png');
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
    expect(menus.published.single.imagePath, isNull);
  });

  testWidgets('publishing over an existing menu asks first', (tester) async {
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

    expect(find.text('Bugünün menüsü zaten var'), findsOneWidget);
    expect(find.textContaining('Ayşe 09:52’de 4 yemekle'), findsOneWidget);

    await _tapText(tester, 'Menüyü oku');
    await _tapText(tester, 'Menüyü değiştir');
    expect(find.text('Bugünün menüsü değiştirilsin mi?'), findsOneWidget);

    await _tapText(tester, 'Vazgeç');
    expect(menus.published, isEmpty);

    await _tapText(tester, 'Menüyü değiştir');
    await _tapText(tester, 'Değiştir');
    expect(menus.published, hasLength(1));
    expect(find.text('Menü yayınlandı'), findsOneWidget);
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
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Cafeteria menu'), findsOneWidget);
    expect(find.text('Added by Ayşe · 09:52'), findsOneWidget);
    expect(find.text('Ezogelin soup'), findsOneWidget);
    expect(find.text('Sütlaç'), findsOneWidget);
    expect(find.text('DESSERT'), findsOneWidget);
  });
}
