import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import 'theme_day.dart';
import 'theme_edge.dart';
import 'theme_style.dart';

/// "Sivas Kongresi’nin yıl dönümü" on Bugün while the poll is open, with the
/// place that joined the vote for it (F-45, design frames 164–179).
class ThemeCard extends StatelessWidget {
  const ThemeCard({super.key, required this.day, required this.placeName});

  final ThemeDay day;
  final String placeName;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final style = ThemeStyle.forDay(day);
    final palette = style?.of(context);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            day.title(Localizations.localeOf(context).languageCode),
            style: TextStyle(
              color: c.ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.themeCardBody(placeName),
          style: TextStyle(
            color: c.ink2,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: palette?.ground ?? c.surface,
          border: Border.all(color: palette?.line ?? c.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: ThemeDecorated(
          style: style,
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
          child: Row(
            children: [
              Expanded(child: text),
              // Large text needs the whole width.
              if (style != null && !isLargeText(context)) ...[
                const SizedBox(width: 12),
                ThemeDish(style: style),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The inside of a [Container] with a 20 px radius and a 1 px border: [child]
/// below the edge of [style], or just padded when [style] is null. The border
/// stays visible all around.
class ThemeDecorated extends StatelessWidget {
  const ThemeDecorated({
    super.key,
    required this.style,
    required this.padding,
    required this.child,
    this.small = false,
  });

  final ThemeStyle? style;

  /// Without the edge; with it, the top makes room for the drawing.
  final EdgeInsets padding;
  final Widget child;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final style = this.style;
    if (style == null) return Padding(padding: padding, child: child);
    return ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ThemeEdgeStrip(style: style, small: small),
          ),
          Padding(
            padding: padding.copyWith(
              top: ThemeEdgeStrip.contentTop(style.edge, small: small),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}
