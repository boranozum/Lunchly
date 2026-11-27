import 'package:material_ui/material_ui.dart';

import '../../core/push_notifications.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../menu/menu_widgets.dart';
import 'rating_format.dart';
import 'rating_repository.dart';

String ratingReasonLabel(AppLocalizations l10n, RatingReason r) => switch (r) {
  RatingReason.slow => l10n.ratingReasonSlow,
  RatingReason.taste => l10n.ratingReasonTaste,
  RatingReason.portion => l10n.ratingReasonPortion,
  RatingReason.price => l10n.ratingReasonPrice,
  RatingReason.crowded => l10n.ratingReasonCrowded,
  RatingReason.clean => l10n.ratingReasonClean,
  RatingReason.parking => l10n.ratingReasonParking,
};

/// The Today card after an outside lunch (F-81): asks how it was, then shows
/// the answer with a way to change it. Opens the sheet when the user tapped
/// the rating notification.
class RatingCard extends StatefulWidget {
  const RatingCard({super.key, required this.pollId, required this.repository});

  final int pollId;
  final RatingRepository repository;

  @override
  State<RatingCard> createState() => _RatingCardState();
}

class _RatingCardState extends State<RatingCard> {
  RatingSummary? _summary;
  final _pending = PushNotifications.instance.pendingRating;

  @override
  void initState() {
    super.initState();
    _pending.addListener(_openIfPending);
    _load();
  }

  @override
  void dispose() {
    _pending.removeListener(_openIfPending);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await widget.repository.summary(widget.pollId);
      if (!mounted) return;
      setState(() => _summary = s);
      _openIfPending();
    } catch (e) {
      debugPrint('rating summary: $e');
    }
  }

  void _openIfPending() {
    if (_summary == null || _pending.value != widget.pollId) return;
    _pending.value = null;
    _open();
  }

  void _open([int? choice]) {
    final s = _summary;
    if (s == null || !s.rateable) return;
    showRatingSheet(
      context,
      repository: widget.repository,
      summary: s,
      choice: choice,
      onChanged: (s) {
        if (mounted) setState(() => _summary = s);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    if (s == null || !s.rateable) return const SizedBox.shrink();
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final place = s.placeName ?? l10n.choiceOutside;

    final mine = s.myStars;
    if (mine != null) {
      final notWent = mine == notWentAnswer;
      final text = notWent
          ? l10n.ratingCardNotWent
          : l10n.ratingCardMine(place, starLabel(l10n, mine));
      final lead = notWent
          ? const Text('🍽️', style: TextStyle(fontSize: 20))
          : _StarCount(stars: mine);
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            lead,
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: c.ink2,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: _open,
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              child: Text(l10n.ratingChange),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.ratingEyebrow,
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.88,
            ),
          ),
          const SizedBox(height: 4),
          Semantics(
            header: true,
            child: Text(
              l10n.ratingQuestion(place),
              style: TextStyle(
                color: c.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 16),
          StarPicker(onPick: _open),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _open(notWentAnswer),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                foregroundColor: c.ink2,
              ),
              child: Text(l10n.ratingNotWent),
            ),
          ),
        ],
      ),
    );
  }
}

/// Five stars with a word under each. Tapping one picks it; [selected] fills
/// the stars up to it.
class StarPicker extends StatelessWidget {
  const StarPicker({
    super.key,
    required this.onPick,
    this.selected,
    this.large = false,
  });

  final ValueChanged<int>? onPick;
  final int? selected;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final picked = selected ?? 0;
    return Row(
      children: [
        for (var n = 1; n <= 5; n++)
          Expanded(
            child: Semantics(
              button: true,
              selected: n == picked,
              excludeSemantics: true,
              label: l10n.ratingStarButton(n, starLabel(l10n, n)),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onPick == null ? null : () => onPick!(n),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: large ? 84 : 64),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          n <= picked
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: large ? 44 : 36,
                          color: n <= picked ? c.gold : c.ink3,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          starLabel(l10n, n),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: n == picked ? c.ink : c.ink2,
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: n == picked
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "★ 4,2" with a gold star, or "—" when [text] is null.
class StarAverageText extends StatelessWidget {
  const StarAverageText(this.text, {super.key, required this.style});

  final String? text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final value = text;
    if (value == null) return Text('—', style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '★ ',
            style: TextStyle(color: c.gold),
          ),
          TextSpan(text: value),
        ],
      ),
      style: style,
    );
  }
}

/// "★ 4" in gold.
class _StarCount extends StatelessWidget {
  const _StarCount({required this.stars, this.size = 20});

  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, color: c.gold, size: size),
        const SizedBox(width: 2),
        Text(
          '$stars',
          style: TextStyle(
            color: c.ink,
            fontSize: size * 0.8,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Asks how lunch was (design: Rating). With [choice] (stars, or
/// [notWentAnswer]) the answer is saved right away, as when the user tapped a
/// star on the Today card. Every save
/// is reported through [onChanged], even if the sheet is then dismissed.
Future<void> showRatingSheet(
  BuildContext context, {
  required RatingRepository repository,
  required RatingSummary summary,
  required ValueChanged<RatingSummary> onChanged,
  int? choice,
}) => showLunchlySheet<void>(
  context,
  builder: (_) => _RatingSheet(
    repository: repository,
    summary: summary,
    onChanged: onChanged,
    choice: choice,
  ),
);

enum _Step { ask, reasons, done }

class _RatingSheet extends StatefulWidget {
  const _RatingSheet({
    required this.repository,
    required this.summary,
    required this.onChanged,
    this.choice,
  });

  final RatingRepository repository;
  final RatingSummary summary;
  final ValueChanged<RatingSummary> onChanged;
  final int? choice;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  late RatingSummary _summary = widget.summary;

  /// The place's average before this answer, for "4,0 → 4,2".
  late double? _before = widget.summary.placeAverageWithoutMe;
  _Step _step = _Step.ask;
  bool _busy = false;
  final _reasons = <RatingReason>{};
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.choice case final choice?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _answer(choice));
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<bool> _save(
    int stars, {
    Set<RatingReason> reasons = const {},
    String? note,
  }) async {
    setState(() => _busy = true);
    try {
      final s = await widget.repository.rate(
        _summary.pollId,
        stars,
        reasons: reasons,
        note: note,
      );
      widget.onChanged(s);
      if (mounted) setState(() => _summary = s);
      return true;
    } catch (e, st) {
      if (mounted) showError(context, e, st);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answer(int stars) async {
    if (_busy) return;
    if (!await _save(stars) || !mounted) return;
    setState(() {
      _reasons.clear();
      _note.clear();
      _step = stars != notWentAnswer && stars <= reasonsMaxStars
          ? _Step.reasons
          : _Step.done;
    });
  }

  Future<void> _sendReasons() async {
    if (_busy) return;
    final note = _note.text.trim();
    if (_reasons.isEmpty && note.isEmpty) {
      setState(() => _step = _Step.done);
      return;
    }
    if (await _save(
          _summary.myStars!,
          reasons: _reasons,
          note: note.isEmpty ? null : note,
        ) &&
        mounted) {
      setState(() => _step = _Step.done);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final step = switch (_step) {
      _Step.ask => _ask(context),
      _Step.reasons => _reasonsStep(context),
      _Step.done => _done(context),
    };
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        32 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: l10n.ratingSheetLabel,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [const SheetHandle(), const SizedBox(height: 20), ...step],
        ),
      ),
    );
  }

  TextStyle _title(LunchlyColors c) => TextStyle(
    color: c.ink,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.48,
  );

  List<Widget> _ask(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final place = _summary.placeName ?? l10n.choiceOutside;
    final mine = _summary.myStars;
    return [
      Center(
        child: Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            place.characters.first.toUpperCase(),
            style: TextStyle(
              color: c.accentInk,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Semantics(
        header: true,
        child: Text(
          l10n.ratingQuestion(place),
          textAlign: TextAlign.center,
          style: _title(c),
        ),
      ),
      const SizedBox(height: 20),
      StarPicker(large: true, selected: mine, onPick: _busy ? null : _answer),
      const SizedBox(height: 12),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: _busy ? null : () => _answer(notWentAnswer),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              foregroundColor: c.ink2,
            ),
            child: Text(l10n.ratingNotWent),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              foregroundColor: c.ink3,
            ),
            child: Text(l10n.ratingLater),
          ),
        ],
      ),
    ];
  }

  List<Widget> _reasonsStep(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final place = _summary.placeName ?? l10n.choiceOutside;
    return [
      Text(
        '★ ${_summary.myStars} · ${l10n.ratingSaved(place)}',
        style: TextStyle(
          color: c.ink3,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      Semantics(
        header: true,
        child: Text(l10n.ratingReasonsTitle, style: _title(c)),
      ),
      const SizedBox(height: 8),
      Text(
        l10n.ratingReasonsHint,
        style: TextStyle(
          color: c.ink2,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in RatingReason.values)
            _ReasonChip(
              label: ratingReasonLabel(l10n, r),
              selected: _reasons.contains(r),
              onTap: () => setState(() {
                if (!_reasons.remove(r)) _reasons.add(r);
              }),
            ),
        ],
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _note,
        maxLength: 280,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: l10n.ratingNoteHint,
          counterText: '',
        ),
      ),
      const SizedBox(height: 16),
      AccentButton(
        label: l10n.ratingSend,
        busy: _busy,
        onPressed: _busy ? null : _sendReasons,
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _busy ? null : () => setState(() => _step = _Step.done),
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          foregroundColor: c.ink2,
        ),
        child: Text(l10n.ratingSkip),
      ),
    ];
  }

  List<Widget> _done(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final s = _summary;
    final place = s.placeName ?? l10n.choiceOutside;
    final mine = s.myStars ?? notWentAnswer;
    final (Widget emblem, badge, title, sub) = switch (mine) {
      notWentAnswer => (
        const Text('🍽️', style: TextStyle(fontSize: 32)),
        c.surface2,
        l10n.ratingDoneNotWentTitle,
        l10n.ratingDoneNotWentBody,
      ),
      <= lowMaxStars => (
        _StarCount(stars: mine, size: 32),
        c.vetoSoft,
        l10n.ratingDoneDownTitle,
        l10n.ratingDoneDownBody,
      ),
      _ => (
        _StarCount(stars: mine, size: 32),
        c.goldSoft,
        l10n.ratingDoneUpTitle,
        l10n.ratingDoneUpBody(place),
      ),
    };
    String fmt(double v) => formatStarAverage(l10n, v);
    final after = s.placeAverage;
    final before = _before;
    final score = after == null
        ? null
        : s.notWent || before == null || fmt(before) == fmt(after)
        ? fmt(after)
        : '${fmt(before)} → ${fmt(after)}';
    final most = s.distribution.fold(0, (a, b) => a > b ? a : b);
    final small = TextStyle(
      color: c.ink2,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );

    return [
      Center(
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: badge, shape: BoxShape.circle),
          child: emblem,
        ),
      ),
      const SizedBox(height: 16),
      Semantics(
        header: true,
        child: Text(title, textAlign: TextAlign.center, style: _title(c)),
      ),
      const SizedBox(height: 8),
      Text(
        sub,
        textAlign: TextAlign.center,
        style: small.copyWith(height: 1.5),
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    l10n.ratingGroupVotes,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (s.going > 0)
                  Text(
                    l10n.ratingVotedOf(s.count, s.going),
                    style: TextStyle(
                      color: c.ink3,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(
              label: s.average == null
                  ? l10n.historyRatingNone
                  : l10n.ratingAverageLabel(
                      formatStarAverage(l10n, s.average!),
                      s.count,
                    ),
              excludeSemantics: true,
              child: Row(
                children: [
                  SizedBox(
                    width: 88,
                    child: StarAverageText(
                      s.average == null ? null : fmt(s.average!),
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        for (var n = 5; n >= 1; n--)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 16,
                                  child: Text(
                                    '$n',
                                    style: TextStyle(
                                      color: c.ink3,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: most == 0
                                          ? 0
                                          : s.distribution[n - 1] / most,
                                      minHeight: 6,
                                      color: n <= lowMaxStars ? c.veto : c.gold,
                                      backgroundColor: c.border,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 24,
                                  child: Text(
                                    '${s.distribution[n - 1]}',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      color: c.ink2,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 1, color: c.border),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(l10n.ratingPlaceScore(place), style: small),
                ),
                StarAverageText(
                  score,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      OutlinePillButton(
        label: l10n.ratingOk,
        height: 56,
        onPressed: () => Navigator.of(context).pop(),
      ),
      const SizedBox(height: 8),
      Center(
        child: TextButton(
          onPressed: () => setState(() {
            _before = _summary.placeAverageWithoutMe;
            _step = _Step.ask;
          }),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 44),
            foregroundColor: c.ink3,
          ),
          child: Text(l10n.ratingChangeMine),
        ),
      ),
    ];
  }
}

class _ReasonChip extends StatelessWidget {
  const _ReasonChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.ink : c.surface,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? c.ink : c.border, width: 1.5),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? c.bg : c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
