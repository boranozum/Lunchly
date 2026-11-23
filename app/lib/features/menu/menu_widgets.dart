import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/app_permissions.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import 'menu_repository.dart';
import 'share_intake.dart' show shareSheetAvailable;

String menuCategoryLabel(AppLocalizations l10n, MenuCategory category) =>
    switch (category) {
      MenuCategory.soup => l10n.menuCatSoup,
      MenuCategory.main => l10n.menuCatMain,
      MenuCategory.side => l10n.menuCatSide,
      MenuCategory.dessert => l10n.menuCatDessert,
      MenuCategory.other => l10n.menuCatOther,
    };

String menuAddLabel(AppLocalizations l10n, MenuCategory category) =>
    switch (category) {
      MenuCategory.soup => l10n.menuAddSoup,
      MenuCategory.main => l10n.menuAddMain,
      MenuCategory.side => l10n.menuAddSide,
      MenuCategory.dessert => l10n.menuAddDessert,
      MenuCategory.other => l10n.menuAddOther,
    };

/// "Ayşe · 09:52" style time of a published menu.
String menuTime(BuildContext context, DateTime at) =>
    DateFormat.Hm(AppLocalizations.of(context).localeName).format(at.toLocal());

/// Today's published menu (design: Main, "Yemekhane menüsü").
class MenuCard extends StatelessWidget {
  const MenuCard({super.key, required this.menu, this.byLine, this.onChange});

  final Menu menu;

  /// Overrides "Added by X · 09:52".
  final String? byLine;

  /// Shows a "change menu" button when set.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final by =
        byLine ??
        l10n.menuCardBy(
          menu.publishedByName ?? '—',
          menuTime(context, menu.publishedAt),
        );
    final groups = [
      for (final category in MenuCategory.values)
        (
          category,
          [
            for (final item in menu.items)
              if (item.category == category) item.name(lang),
          ],
        ),
    ].where((g) => g.$2.isNotEmpty).toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Title with who uploaded it underneath.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.menuCardTitle,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      by,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (onChange != null) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 32,
                  height: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 16,
                    tooltip: l10n.menuChange,
                    onPressed: onChange,
                    icon: Icon(Icons.edit_outlined, color: c.ink3),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          // One row per category: the label once, then its dishes joined
          // with " · ".
          Table(
            columnWidths: const {
              0: IntrinsicColumnWidth(),
              1: FlexColumnWidth(),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              for (final (i, group) in groups.indexed)
                TableRow(
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        right: 12,
                        bottom: i == groups.length - 1 ? 0 : 10,
                      ),
                      child: Text(
                        menuCategoryLabel(l10n, group.$1),
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.66,
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i == groups.length - 1 ? 0 : 10,
                      ),
                      child: Text(
                        group.$2.join(' · '),
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 13,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dashed "no menu yet" card with the add button (design: Main, noMenu).
class MenuEmptyCard extends StatelessWidget {
  const MenuEmptyCard({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(
          side: BorderSide(color: c.border2, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.photo_camera_outlined, size: 24, color: c.ink3),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.menuEmptyTitle,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.menuEmptyBody,
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: TextButton(
                      onPressed: onAdd,
                      style: TextButton.styleFrom(
                        backgroundColor: c.accentSoft,
                        foregroundColor: c.accentInk,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontFamily: fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(l10n.menuAdd),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum MenuSource { gallery, manual }

/// "Add today's menu" sheet (design: MenuFlow, source).
Future<MenuSource?> showMenuSourceSheet(BuildContext context) {
  return showLunchlySheet<MenuSource>(
    context,
    builder: (sheetContext) {
      final c = LunchlyColors.of(sheetContext);
      final l10n = AppLocalizations.of(sheetContext);
      final steps = [
        l10n.menuHowTo1,
        l10n.menuHowTo2,
        shareSheetAvailable ? l10n.menuHowTo3Share : l10n.menuHowTo3,
      ];
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 20),
            Text(
              l10n.menuSourceTitle,
              style: TextStyle(
                color: c.ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.48,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.menuSourceBody,
              style: TextStyle(
                color: c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < steps.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: c.surface,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              color: c.accentInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            steps[i],
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            AccentButton(
              icon: Icons.image_outlined,
              label: l10n.menuPickGallery,
              onPressed: () =>
                  Navigator.of(sheetContext).pop(MenuSource.gallery),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.menuPickLimit(maxMenuImages),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            OutlinePillButton(
              label: l10n.menuManual,
              onPressed: () =>
                  Navigator.of(sheetContext).pop(MenuSource.manual),
            ),
          ],
        ),
      );
    },
  );
}

/// A screenshot picked for reading.
typedef MenuImage = ({Uint8List bytes, String extension});

/// Picks up to [max] menu screenshots from the gallery (one story each);
/// empty if cancelled. Files in other formats are left out with a message.
Future<List<MenuImage>> pickMenuScreenshots(
  BuildContext context, {
  int max = maxMenuImages,
}) async {
  if (max < 1) return const [];
  final allowed = await ensurePermission(context, AppPermission.photos);
  if (!allowed || !context.mounted) return const [];
  final l10n = AppLocalizations.of(context);
  // Screenshots are tall; keep enough pixels for small text. Resizing makes
  // iOS return JPEG instead of HEIC.
  const maxWidth = 1440.0, maxHeight = 3200.0, quality = 90;
  final picker = ImagePicker();
  // pickMultiImage takes a limit of 2 or more only.
  final files = max == 1
      ? [
          ?await picker.pickImage(
            source: ImageSource.gallery,
            maxWidth: maxWidth,
            maxHeight: maxHeight,
            imageQuality: quality,
          ),
        ]
      : await picker.pickMultiImage(
          maxWidth: maxWidth,
          maxHeight: maxHeight,
          imageQuality: quality,
          limit: max,
        );
  final images = <MenuImage>[];
  var skipped = false;
  for (final file in files.take(max)) {
    final ext = file.name.split('.').last.toLowerCase();
    if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(ext)) {
      skipped = true;
      continue;
    }
    images.add((bytes: await file.readAsBytes(), extension: ext));
  }
  if (skipped && context.mounted) showMessage(context, l10n.errorPhotoFormat);
  return images;
}

/// The design's big accent pill button (56px, glow).
class AccentButton extends StatelessWidget {
  const AccentButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: c.accentGlow,
              offset: const Offset(0, 8),
              blurRadius: 24,
            ),
          ],
        ),
        child: SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: busy ? null : onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
              disabledBackgroundColor: c.accent,
              disabledForegroundColor: c.onAccent,
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: busy
                ? LunchlyDots(color: c.onAccent)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 20),
                        const SizedBox(width: 8),
                      ],
                      Flexible(child: Text(label, textAlign: TextAlign.center)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Bordered surface pill button.
class OutlinePillButton extends StatelessWidget {
  const OutlinePillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 48,
    this.fontSize = 16,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.ink,
          side: BorderSide(color: c.border),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
