import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error_messages.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'annotate_screen.dart';
import 'feedback_repository.dart';

/// Feedback form (design boards 92–98), opened from the profile sheet.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({
    super.key,
    required this.repository,
    required this.authorName,
    this.groupId,
    this.groupName,
    this.previousScreen,
    this.pickImage = _pickFromGallery,
  });

  final FeedbackRepository repository;
  final String authorName;

  /// The group that was open, sent along so the report has its context.
  final String? groupId;
  final String? groupName;

  /// What was on screen before the form opened; offered as the screenshot.
  final ui.Image? previousScreen;

  /// Picks an image from the gallery; tests pass their own.
  final Future<FeedbackImage?> Function() pickImage;

  static Future<void> push(
    BuildContext context, {
    required FeedbackRepository repository,
    required String authorName,
    String? groupId,
    String? groupName,
    ui.Image? previousScreen,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FeedbackScreen(
        repository: repository,
        authorName: authorName,
        groupId: groupId,
        groupName: groupName,
        previousScreen: previousScreen,
      ),
    ),
  );

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

Future<FeedbackImage?> _pickFromGallery() async {
  // Downscaled on the device; iOS returns JPEG (not HEIC) when resizing.
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 85,
  );
  if (file == null) return null;
  final ext = file.name.split('.').last.toLowerCase();
  return FeedbackImage(
    await file.readAsBytes(),
    extension: ext == 'png' ? 'png' : 'jpg',
  );
}

enum _ShotSource { previous, gallery }

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _text = TextEditingController();
  late final Future<FeedbackContext> _context = widget.repository.loadContext();

  FeedbackKind _kind = FeedbackKind.bug;

  // The attached screenshot: decoded for drawing on, plus the original file
  // when it came from the gallery (sent as is if nothing was drawn).
  ui.Image? _shot;
  FeedbackImage? _shotFile;
  _ShotSource? _shotSource;
  List<Stroke> _strokes = const [];

  bool _busy = false;
  bool _offline = false;
  bool _sent = false;
  bool _showInfo = false;

  static const _maxLength = 2000;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      if (_offline) setState(() => _offline = false);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _text.dispose();
    if (_shotSource == _ShotSource.gallery) _shot?.dispose();
    super.dispose();
  }

  bool get _hasText => _text.text.trim().isNotEmpty;

  Future<void> _annotate() async {
    final shot = _shot;
    if (shot == null) return;
    final strokes = await Navigator.of(context).push<List<Stroke>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => AnnotateScreen(image: shot, strokes: _strokes),
      ),
    );
    if (strokes != null && mounted) setState(() => _strokes = strokes);
  }

  Future<void> _usePrevious() async {
    setState(() {
      _clearShot();
      _shot = widget.previousScreen;
      _shotSource = _ShotSource.previous;
    });
    await _annotate();
  }

  Future<void> _pickGallery() async {
    try {
      final file = await widget.pickImage();
      if (file == null || !mounted) return;
      final codec = await ui.instantiateImageCodec(file.bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _clearShot();
        _shot = frame.image;
        _shotFile = file;
        _shotSource = _ShotSource.gallery;
      });
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  void _clearShot() {
    if (_shotSource == _ShotSource.gallery) _shot?.dispose();
    _shot = null;
    _shotFile = null;
    _shotSource = null;
    _strokes = const [];
  }

  Future<FeedbackImage?> _screenshotToSend() async {
    final shot = _shot;
    if (shot == null) return null;
    final file = _shotFile;
    if (file != null && _strokes.isEmpty) return file;
    final png = await flattenToPng(shot, _strokes);
    return FeedbackImage(Uint8List.fromList(png), extension: 'png');
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    if (_busy) return;
    if (!_hasText) {
      showMessage(context, l10n.feedbackNeedText);
      return;
    }
    final locale = Localizations.localeOf(context).languageCode;
    setState(() {
      _busy = true;
      _offline = false;
    });
    try {
      await widget.repository.submit(
        kind: _kind,
        message: _text.text.trim(),
        context: await _context,
        locale: locale,
        groupId: widget.groupId,
        screenshot: await _screenshotToSend(),
      );
      if (mounted) setState(() => _sent = true);
    } catch (e, st) {
      if (!mounted) return;
      if (isNetworkError(e)) {
        setState(() => _offline = true);
      } else {
        showError(context, e, st);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _another() => setState(() {
    _sent = false;
    _kind = FeedbackKind.bug;
    _text.clear();
    _clearShot();
  });

  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final leave = await confirm(
      context,
      title: l10n.feedbackDiscardTitle,
      body: l10n.feedbackDiscardBody,
      confirmLabel: l10n.feedbackDiscard,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final dirty = !_sent && (_hasText || _shot != null);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          bottom: false,
          child: _sent ? _buildSent(c, l10n) : _buildForm(c, l10n, keyboard),
        ),
      ),
    );
  }

  Widget _buildForm(LunchlyColors c, AppLocalizations l10n, double keyboard) {
    final hints = {
      FeedbackKind.bug: l10n.feedbackHintBug,
      FeedbackKind.idea: l10n.feedbackHintIdea,
      FeedbackKind.other: l10n.feedbackHintOther,
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.chevron_left, size: 26, color: c.ink),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.feedbackTitle,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              if (_offline) ...[
                _OfflineBanner(text: l10n.feedbackOffline),
                const SizedBox(height: 20),
              ],
              Text(
                l10n.feedbackIntro,
                style: TextStyle(
                  color: c.ink2,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              _Eyebrow(l10n.feedbackKindHeading),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final (kind, icon, label) in [
                    (
                      FeedbackKind.bug,
                      Icons.bug_report_outlined,
                      l10n.feedbackKindBug,
                    ),
                    (
                      FeedbackKind.idea,
                      Icons.lightbulb_outline,
                      l10n.feedbackKindIdea,
                    ),
                    (
                      FeedbackKind.other,
                      Icons.chat_bubble_outline,
                      l10n.feedbackKindOther,
                    ),
                  ]) ...[
                    if (kind != FeedbackKind.bug) const SizedBox(width: 8),
                    Expanded(
                      child: _KindChoice(
                        icon: icon,
                        label: label,
                        selected: _kind == kind,
                        onTap: () => setState(() => _kind = kind),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              _Eyebrow(l10n.feedbackMessageHeading),
              const SizedBox(height: 8),
              TextField(
                controller: _text,
                minLines: 5,
                maxLines: 8,
                maxLength: _maxLength,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                ),
                decoration: InputDecoration(
                  hintText: hints[_kind],
                  counterStyle: TextStyle(
                    color: c.ink3,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _Eyebrow(l10n.feedbackScreenshotHeading),
              const SizedBox(height: 8),
              if (_shot == null)
                Row(
                  children: [
                    if (widget.previousScreen != null) ...[
                      Expanded(
                        child: _DashedButton(
                          icon: Icons.crop_free,
                          label: l10n.feedbackCapturePrevious,
                          onTap: _usePrevious,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: _DashedButton(
                        icon: Icons.image_outlined,
                        label: l10n.feedbackPickGallery,
                        onTap: _pickGallery,
                      ),
                    ),
                  ],
                )
              else
                _AttachedShot(
                  image: _shot!,
                  strokes: _strokes,
                  title: _shotSource == _ShotSource.previous
                      ? l10n.feedbackShotPrevious
                      : l10n.feedbackShotGallery,
                  subtitle: l10n.feedbackMarks(_strokes.length),
                  editLabel: l10n.feedbackEditMarks,
                  removeLabel: l10n.feedbackRemoveShot,
                  onEdit: _annotate,
                  onRemove: () => setState(_clearShot),
                ),
              const SizedBox(height: 20),
              _SentWith(
                open: _showInfo,
                onToggle: () => setState(() => _showInfo = !_showInfo),
                authorName: widget.authorName,
                groupName: widget.groupName,
                context: _context,
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: c.bg,
            border: Border(top: BorderSide(color: c.border)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            12 +
                (keyboard > 0
                    ? keyboard
                    : MediaQuery.paddingOf(context).bottom + 20),
          ),
          child: PrimaryCtaButton(
            label: _offline ? l10n.retry : l10n.feedbackSend,
            busy: _busy,
            dimmed: !_hasText,
            onPressed: _send,
          ),
        ),
      ],
    );
  }

  Widget _buildSent(LunchlyColors c, AppLocalizations l10n) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        28,
        0,
        28,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: c.live.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_rounded, size: 40, color: c.live),
                ),
                const SizedBox(height: 24),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.feedbackThanksTitle,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Text(
                    l10n.feedbackThanksBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          PrimaryCtaButton(
            label: l10n.feedbackBackToToday,
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 8),
          QuietTextButton(
            label: l10n.feedbackAnother,
            prominent: true,
            onPressed: _another,
          ),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: TextStyle(
        color: LunchlyColors.of(context).ink3,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.88,
      ),
    ),
  );
}

class _KindChoice extends StatelessWidget {
  const _KindChoice({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final fg = selected ? c.accentInk : c.ink2;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.accentSoft : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? c.accent : c.border, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 76,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: fg),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedButton extends StatelessWidget {
  const _DashedButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, maxLines: 2, textAlign: TextAlign.center),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: BorderSide(color: c.border2, width: 1.5),
        foregroundColor: c.ink,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AttachedShot extends StatelessWidget {
  const _AttachedShot({
    required this.image,
    required this.strokes,
    required this.title,
    required this.subtitle,
    required this.editLabel,
    required this.removeLabel,
    required this.onEdit,
    required this.onRemove,
  });

  final ui.Image image;
  final List<Stroke> strokes;
  final String title;
  final String subtitle;
  final String editLabel;
  final String removeLabel;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    const thumbWidth = 52.0;
    final thumbHeight = (thumbWidth * image.height / image.width).clamp(
      52.0,
      120.0,
    );
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: thumbWidth,
              height: thumbHeight,
              child: CustomPaint(painter: _ThumbPainter(image, strokes)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                TextButton(
                  onPressed: onEdit,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 36),
                    foregroundColor: c.accentInk,
                    textStyle: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(editLabel),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: removeLabel,
            onPressed: onRemove,
            icon: Icon(Icons.close, size: 20, color: c.ink3),
          ),
        ],
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.image, this.strokes);

  final ui.Image image;
  final List<Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: image,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
    paintStrokes(canvas, size, strokes);
  }

  @override
  bool shouldRepaint(_ThumbPainter old) =>
      old.image != image || old.strokes != strokes;
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.vetoSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.wifi_off_rounded, size: 20, color: c.veto),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Sent along with it": what's attached besides the message.
class _SentWith extends StatelessWidget {
  const _SentWith({
    required this.open,
    required this.onToggle,
    required this.authorName,
    required this.groupName,
    required this.context,
  });

  final bool open;
  final VoidCallback onToggle;
  final String authorName;
  final String? groupName;
  final Future<FeedbackContext> context;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final label = TextStyle(
      color: c.ink3,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );
    final value = TextStyle(
      color: c.ink,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );
    TableRow row(String k, String v) => TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 12, bottom: 6),
          child: Text(k, style: label),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(v, style: value),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(16),
            child: Semantics(
              expanded: open,
              button: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.feedbackSentWith,
                          style: TextStyle(
                            color: c.ink2,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        open ? Icons.expand_less : Icons.expand_more,
                        size: 20,
                        color: c.ink3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: FutureBuilder(
                future: this.context,
                builder: (context, snap) {
                  final info = snap.data;
                  return Table(
                    columnWidths: const {0: IntrinsicColumnWidth()},
                    children: [
                      row(l10n.feedbackInfoName, authorName),
                      if (groupName != null)
                        row(l10n.feedbackInfoGroup, groupName!),
                      if (info != null) ...[
                        row(
                          l10n.feedbackInfoVersion,
                          '${info.appVersion} (${info.build})',
                        ),
                        row(l10n.feedbackInfoDevice, info.deviceLine),
                      ],
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
