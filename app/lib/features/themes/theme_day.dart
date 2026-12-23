/// The famous day a poll is themed on (F-45), from `public.theme_days`. The
/// place that fits it is the candidate with source `theme`.
class ThemeDay {
  const ThemeDay({
    required this.titleTr,
    required this.titleEn,
    this.cuisineKey,
    this.placeTag,
  });

  final String titleTr;
  final String titleEn;

  /// What the place has: a cuisine key or, for Dünya Vejetaryen Günü, a tag.
  final String? cuisineKey;
  final String? placeTag;

  bool get isVegetarian => placeTag == 'vegetarian-friendly';

  String title(String languageCode) => languageCode == 'en' ? titleEn : titleTr;

  /// The columns [ThemeDay.fromJson] reads.
  static const columns = 'title_tr, title_en, cuisine_key, place_tag';

  factory ThemeDay.fromJson(Map<String, dynamic> json) => ThemeDay(
    titleTr: json['title_tr'] as String,
    titleEn: json['title_en'] as String,
    cuisineKey: json['cuisine_key'] as String?,
    placeTag: json['place_tag'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'title_tr': titleTr,
    'title_en': titleEn,
    'cuisine_key': cuisineKey,
    'place_tag': placeTag,
  };
}
