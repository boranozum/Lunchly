import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../poll/poll_repository.dart' show dateKey;

/// Dish categories, in the order the menu shows them.
enum MenuCategory { soup, main, side, dessert, other }

/// The most screenshots one menu keeps (and one read takes).
const maxMenuImages = 4;

/// How dish names are compared when adding to a menu: case (Turkish rules),
/// surrounding and repeated spaces don't matter. Matches the database's
/// private.dish_key().
String dishKey(String name) => name
    .trim()
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ');

/// One dish on a published menu.
class MenuItem {
  const MenuItem({required this.category, required this.nameTr, this.nameEn});

  final MenuCategory category;
  final String nameTr;
  final String? nameEn;

  /// The name in the app's language (English falls back to Turkish).
  String name(String languageCode) =>
      languageCode == 'en' && (nameEn?.isNotEmpty ?? false) ? nameEn! : nameTr;

  factory MenuItem.fromJson(Map<String, dynamic> json) => MenuItem(
    category:
        MenuCategory.values.asNameMap()[json['category']] ?? MenuCategory.other,
    nameTr: json['name_tr'] as String,
    nameEn: json['name_en'] as String?,
  );
}

/// A group's published cafeteria menu for one day (F-52).
class Menu {
  const Menu({
    required this.id,
    required this.groupId,
    required this.publishedAt,
    required this.items,
    this.publishedByName,
    this.imagePaths = const [],
  });

  final int id;
  final String groupId;
  final DateTime publishedAt;
  final String? publishedByName;

  /// The screenshots the menu was read from (storage paths).
  final List<String> imagePaths;

  /// Dishes in the order they were published.
  final List<MenuItem> items;

  static const columns =
      'id, group_id, image_paths, published_at, '
      'publisher:profiles(display_name), '
      'menu_items(category, name_tr, name_en, position)';

  factory Menu.fromJson(Map<String, dynamic> json) {
    final rows = [
      for (final r in (json['menu_items'] as List? ?? const []))
        r as Map<String, dynamic>,
    ]..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
    return Menu(
      id: json['id'] as int,
      groupId: json['group_id'] as String,
      publishedAt: DateTime.parse(json['published_at'] as String).toLocal(),
      publishedByName:
          (json['publisher'] as Map<String, dynamic>?)?['display_name']
              as String?,
      imagePaths: [
        for (final p in (json['image_paths'] as List? ?? const [])) '$p',
      ],
      items: [for (final r in rows) MenuItem.fromJson(r)],
    );
  }

  /// The shape [Menu.fromJson] reads (for the offline cache).
  Map<String, dynamic> toJson() => {
    'id': id,
    'group_id': groupId,
    'image_paths': imagePaths,
    'published_at': publishedAt.toUtc().toIso8601String(),
    'publisher': publishedByName == null
        ? null
        : {'display_name': publishedByName},
    'menu_items': [
      for (final (i, item) in items.indexed)
        {
          'category': item.category.name,
          'name_tr': item.nameTr,
          'name_en': item.nameEn,
          'position': i,
        },
    ],
  };
}

/// A dish as read from the screenshot, before the uploader checks it.
class ReadDish {
  const ReadDish({
    required this.category,
    required this.nameTr,
    required this.nameEn,
    this.unsure = false,
  });

  final MenuCategory category;
  final String nameTr;
  final String nameEn;

  /// Hard to read on the image; the uploader should check it.
  final bool unsure;

  factory ReadDish.fromJson(Map<String, dynamic> json) => ReadDish(
    category:
        MenuCategory.values.asNameMap()[json['category']] ?? MenuCategory.other,
    nameTr: json['name_tr'] as String? ?? '',
    nameEn: json['name_en'] as String? ?? '',
    unsure: json['unsure'] == true,
  );
}

/// Errors from the `menu` Edge Function, by code (menu_read_limit,
/// menu_read_failed, not_a_member, ...).
class MenuReadException implements Exception {
  const MenuReadException(this.code);

  final String code;

  @override
  String toString() => 'MenuReadException($code)';
}

class MenuRepository {
  MenuRepository(this._client);

  final SupabaseClient _client;

  static const bucket = 'menu-images';

  /// Today's menus for several groups, by group id (missing = none yet).
  Future<Map<String, Menu>> fetchMenus(
    List<String> groupIds,
    DateTime day,
  ) async {
    if (groupIds.isEmpty) return {};
    final rows = await _client
        .from('menus')
        .select(Menu.columns)
        .inFilter('group_id', groupIds)
        .eq('menu_date', dateKey(day));
    return {
      for (final row in rows) row['group_id'] as String: Menu.fromJson(row),
    };
  }

  /// Uploads a screenshot to `menu-images/<group>/` and returns its path.
  Future<String> uploadImage(
    String groupId,
    Uint8List bytes,
    String extension,
  ) async {
    final ext = extension.toLowerCase() == 'jpeg'
        ? 'jpg'
        : extension.toLowerCase();
    final contentType = switch (ext) {
      'jpg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => throw ArgumentError.value(extension, 'extension'),
    };
    final path = '$groupId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    return path;
  }

  /// Reads the dishes from uploaded screenshots, all together (F-51): a dish
  /// shown on two of them comes back once. Returns an empty list when the
  /// images don't show a menu.
  Future<List<ReadDish>> read(String groupId, List<String> imagePaths) async {
    final data = await _invoke({
      'action': 'read',
      'group_id': groupId,
      'image_paths': imagePaths,
    });
    if (data['found'] != true) return const [];
    return [
      for (final r in (data['items'] as List? ?? const []))
        ReadDish.fromJson(r as Map<String, dynamic>),
    ];
  }

  /// English names for dishes typed in Turkish, in the same order.
  Future<List<String>> translate(String groupId, List<String> names) async {
    final data = await _invoke({
      'action': 'translate',
      'group_id': groupId,
      'names': names,
    });
    final out = data['names_en'] as List? ?? const [];
    return [
      for (var i = 0; i < names.length; i++) i < out.length ? '${out[i]}' : '',
    ];
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    try {
      final res = await _client.functions.invoke('menu', body: body);
      return res.data as Map<String, dynamic>;
    } on FunctionException catch (e) {
      final details = e.details;
      final code = details is Map ? details['error'] as String? : null;
      throw MenuReadException(code ?? 'menu_read_failed');
    }
  }

  /// Publishes the group's menu for [day] (F-52). With [add], dishes not on
  /// today's menu yet are added to it (the server skips repeats); otherwise
  /// [items] replace it.
  Future<void> publish({
    required String groupId,
    required DateTime day,
    required List<String> imagePaths,
    required List<MenuItem> items,
    bool add = false,
  }) => _client.rpc<void>(
    'publish_menu',
    params: {
      'p_group_id': groupId,
      'p_menu_date': dateKey(day),
      'p_image_paths': imagePaths,
      'p_mode': add ? 'add' : 'replace',
      'p_items': [
        for (final i in items)
          {
            'category': i.category.name,
            'name_tr': i.nameTr,
            'name_en': i.nameEn ?? '',
          },
      ],
    },
  );
}
