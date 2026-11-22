import 'package:material_ui/material_ui.dart';

import '../../core/push_notifications.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../menu/menu_widgets.dart';
import 'rating_repository.dart';

String ratingReasonLabel(AppLocalizations l10n, RatingReason r) => switch (r) {
  RatingReason.slow => l10n.ratingReasonSlow,
  RatingReason.taste => l10n.ratingReasonTaste,
  RatingReason.portion => l10n.ratingReasonPortion,
  RatingReason.price => l10n.ratingReasonPrice,
  RatingReason.crowded => l10n.ratingReasonCrowded,
  RatingReason.clean => l10n.ratingReasonClean,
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

  void _open([LunchRating? choice]) {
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

    final mine = s.myRating;
    if (mine != null) {
      final (emoji, text) = switch (mine) {
        LunchRating.up => ('👍', l10n.ratingCardLiked(place)),
        LunchRating.down => ('👎', l10n.ratingCardDisliked(place)),
        LunchRating.notWent => ('🍽️', l10n.ratingCardNotWent),
      };
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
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
          Row(
            children: [
              Expanded(
                child: _ThumbButton(
                  emoji: '👍',
                  label: l10n.ratingUp,
                  height: 64,
                  onTap: () => _open(LunchRating.up),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ThumbButton(
                  emoji: '👎',
                  label: l10n.ratingDown,
                  height: 64,
                  onTap: () => _open(LunchRating.down),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _open(LunchRating.notWent),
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

/// A big 👍 / 👎 choice.
class _ThumbButton extends StatelessWidget {
  const _ThumbButton({
    required this.emoji,
    required this.label,
    required this.onTap,
    this.selected,
    this.height = 128,
  });

  final String emoji;
  final String label;
  final VoidCallback? onTap;

  /// The color of the selected state, or null when not selected.
  final Color? selected;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final tall = height > 80;
    final content = [
      Text(emoji, style: TextStyle(fontSize: tall ? 32 : 20, height: 1)),
      SizedBox(height: tall ? 8 : 4),
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: c.ink,
          fontSize: tall ? 16 : 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ];
    return Semantics(
      button: true,
      selected: selected != null,
      excludeSemantics: true,
      label: label,
      child: Material(
        color: selected?.withValues(alpha: 0.12) ?? c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tall ? 24 : 18),
          side: BorderSide(color: selected ?? c.border, width: 1.5),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tall ? 24 : 18),
          ),
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks how lunch was (design: Rating). With [choice] the answer is saved
/// right away, as when the user tapped 👍 or 👎 on the Today card. Every save
/// is reported through [onChanged], even if the sheet is then dismissed.
Future<void> showRatingSheet(
  BuildContext context, {
  required RatingRepository repository,
  required RatingSummary summary,
  required ValueChanged<RatingSummary> onChanged,
  LunchRating? choice,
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
  final LunchRating? choice;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  late RatingSummary _summary = widget.summary;

  /// The place's 👍 share before this answer, for "%86 → %89".
  late int? _before = widget.summary.placePercentWithoutMe;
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
    LunchRating rating, {
    Set<RatingReason> reasons = const {},
    String? note,
  }) async {
    setState(() => _busy = true);
    try {
      final s = await widget.repository.rate(
        _summary.pollId,
        rating,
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

  Future<void> _answer(LunchRating rating) async {
    if (_busy) return;
    if (!await _save(rating) || !mounted) return;
    setState(() {
      _reasons.clear();
      _note.clear();
      _step = rating == LunchRating.down ? _Step.reasons : _Step.done;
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
          LunchRating.down,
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
    final mine = _summary.myRating;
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
      if (_summary.going > 0) ...[
        const SizedBox(height: 8),
        Text(
          l10n.ratingWentCount(_summary.going),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.ink3,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(
            child: _ThumbButton(
              emoji: '👍',
              label: l10n.ratingUp,
              selected: mine == LunchRating.up ? c.live : null,
              onTap: _busy ? null : () => _answer(LunchRating.up),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ThumbButton(
              emoji: '👎',
              label: l10n.ratingDown,
              selected: mine == LunchRating.down ? c.veto : null,
              onTap: _busy ? null : () => _answer(LunchRating.down),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: _busy ? null : () => _answer(LunchRating.notWent),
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
        '👎 ${l10n.ratingSaved(place)}',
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
    final (emoji, badge, title, sub) = switch (s.myRating) {
      LunchRating.down => (
        '👎',
        c.vetoSoft,
        l10n.ratingDoneDownTitle,
        l10n.ratingDoneDownBody,
      ),
      LunchRating.notWent => (
        '🍽️',
        c.surface2,
        l10n.ratingDoneNotWentTitle,
        l10n.ratingDoneNotWentBody,
      ),
      _ => (
        '👍',
        c.live.withValues(alpha: 0.14),
        l10n.ratingDoneUpTitle,
        l10n.ratingDoneUpBody(place),
      ),
    };
    final voted = s.ups + s.downs;
    final scale = s.going > voted ? s.going : voted;
    final after = s.placePercent;
    final before = _before;
    final score = after == null
        ? '—'
        : s.myRating == LunchRating.notWent || before == null || before == after
        ? '%$after'
        : '%$before → %$after';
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
          child: Text(emoji, style: const TextStyle(fontSize: 32)),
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
                    l10n.ratingVotedOf(voted, s.going),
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
              label: l10n.ratingBarLabel(s.ups, s.downs),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 12,
                  child: ColoredBox(
                    color: c.border,
                    child: scale == 0
                        ? const SizedBox.expand()
                        : Row(
                            children: [
                              if (s.ups > 0)
                                Expanded(
                                  flex: s.ups,
                                  child: ColoredBox(color: c.live),
                                ),
                              if (s.downs > 0)
                                Expanded(
                                  flex: s.downs,
                                  child: ColoredBox(color: c.veto),
                                ),
                              if (scale > voted)
                                Expanded(
                                  flex: scale - voted,
                                  child: const SizedBox(),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '👍 ${s.ups}',
                    style: TextStyle(
                      color: c.live,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '👎 ${s.downs}',
                    style: TextStyle(
                      color: c.veto,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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
                Text(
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
            _before = _summary.placePercentWithoutMe;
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
