import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'release_notes.dart';

/// "Yenilikler" after an update (design frames 1–4): the builds the user
/// hasn't seen yet, newest first. With more than one, each build gets its
/// own heading. "Tüm yenilikleri gör" opens [WhatsNewScreen].
class WhatsNewSheet extends StatelessWidget {
  const WhatsNewSheet({super.key, required this.notes, required this.service});

  final List<ReleaseNote> notes;
  final ReleaseNotesService service;

  static Future<void> show(
    BuildContext context, {
    required List<ReleaseNote> notes,
    required ReleaseNotesService service,
  }) => showLunchlySheet<void>(
    context,
    builder: (_) => WhatsNewSheet(notes: notes, service: service),
  );

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final many = notes.length > 1;
    final first = notes.first;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(Icons.auto_awesome, color: c.accent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.whatsNewTitle,
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.48,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            many
                                ? l10n.whatsNewSubtitleMany(notes.length)
                                : l10n.whatsNewSubtitleOne(
                                    first.version,
                                    '${first.build}',
                                  ),
                            style: TextStyle(
                              color: c.ink3,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, note) in notes.indexed) ...[
                    if (i > 0) const SizedBox(height: 22),
                    if (many) ...[
                      _BuildHeading(note: note, lang: lang),
                      const SizedBox(height: 16),
                    ],
                    for (final (j, item) in note.items.indexed) ...[
                      if (j > 0) const SizedBox(height: 16),
                      _ItemRow(item: item, lang: lang),
                    ],
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: many ? c.border : Colors.transparent),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryCtaButton(
                  label: l10n.whatsNewOk,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () {
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    WhatsNewScreen.push(navigator.context, service: service);
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: c.accentInk,
                    textStyle: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(l10n.whatsNewSeeAll),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuildHeading extends StatelessWidget {
  const _BuildHeading({required this.note, required this.lang});

  final ReleaseNote note;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              l10n.appVersion(note.version, '${note.build}'),
              style: TextStyle(
                color: c.ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            DateFormat('d MMMM y', lang).format(note.date),
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.lang});

  final ReleaseNoteItem item;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(item.iconData, size: 20, color: c.accentInk),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.titleIn(lang),
                style: TextStyle(
                  color: c.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.bodyIn(lang),
                style: TextStyle(
                  color: c.ink2,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Every build's notes (design frame 6), from the profile sheet's
/// "Yenilikler" row, the version footer, or the sheet's "see all".
class WhatsNewScreen extends StatefulWidget {
  const WhatsNewScreen({super.key, required this.service});

  final ReleaseNotesService service;

  static Future<void> push(
    BuildContext context, {
    ReleaseNotesService? service,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          WhatsNewScreen(service: service ?? ReleaseNotesService.instance),
    ),
  );

  @override
  State<WhatsNewScreen> createState() => _WhatsNewScreenState();
}

class _WhatsNewScreenState extends State<WhatsNewScreen> {
  late final Future<(List<ReleaseNote>, int)> _data = (() async =>
      (await widget.service.all(), await widget.service.installed()))();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 44,
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .backButtonTooltip,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.chevron_left, size: 26, color: c.ink2),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.whatsNewTitle,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder(
                future: _data,
                builder: (context, snap) {
                  final data = snap.data;
                  if (data == null) return const SizedBox.shrink();
                  final (notes, installed) = data;
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    itemCount: notes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 16),
                    itemBuilder: (context, i) => _NoteCard(
                      note: notes[i],
                      lang: lang,
                      installed: notes[i].build == installed,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.lang,
    required this.installed,
  });

  final ReleaseNote note;
  final String lang;
  final bool installed;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.appVersion(note.version, '${note.build}'),
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      DateFormat('d MMMM y', lang).format(note.date),
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (installed)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    l10n.whatsNewInstalled,
                    style: TextStyle(
                      color: c.accentInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          for (final item in note.items) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.titleIn(lang),
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.bodyIn(lang),
                        style: TextStyle(
                          color: c.ink2,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
