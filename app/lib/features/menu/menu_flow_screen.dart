import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import 'menu_repository.dart';
import 'menu_widgets.dart';

/// Opens the "add today's menu" flow: the source sheet, then the gallery or
/// manual entry (design: MenuFlow).
Future<void> startMenuUpload(
  BuildContext context, {
  required MenuRepository repository,
  required List<Membership> memberships,
  required String groupId,
  required String myName,
  DateTime Function() clock = DateTime.now,
}) async {
  final source = await showMenuSourceSheet(context);
  if (source == null || !context.mounted) return;
  MenuImage? image;
  if (source == MenuSource.gallery) {
    image = await pickMenuScreenshot(context);
    if (image == null || !context.mounted) return;
  }
  await openMenuFlow(
    context,
    repository: repository,
    memberships: memberships,
    groupId: groupId,
    myName: myName,
    image: image,
    clock: clock,
  );
}

/// Opens the menu flow on [image] (or manual entry when null). Starts on
/// [groupId]; with several groups the intake step lets the user pick another
/// one, and warns when that group already has today's menu.
Future<void> openMenuFlow(
  BuildContext context, {
  required MenuRepository repository,
  required List<Membership> memberships,
  required String groupId,
  required String myName,
  required MenuImage? image,
  DateTime Function() clock = DateTime.now,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => MenuFlowScreen(
      repository: repository,
      memberships: memberships,
      groupId: groupId,
      myName: myName,
      image: image,
      clock: clock,
    ),
  ),
);

enum _Step { intake, reading, failed, review, manual, published }

enum _Failure { notFound, error, limit }

class _Row {
  _Row(
    this.id,
    this.category, {
    String tr = '',
    String en = '',
    this.unsure = false,
  }) : tr = TextEditingController(text: tr),
       en = TextEditingController(text: en);

  final int id;
  final MenuCategory category;
  final TextEditingController tr;
  final TextEditingController en;
  bool unsure;

  void dispose() {
    tr.dispose();
    en.dispose();
  }
}

/// Read a screenshot (or type the menu), check it, and publish it.
class MenuFlowScreen extends StatefulWidget {
  const MenuFlowScreen({
    super.key,
    required this.repository,
    required this.memberships,
    required this.groupId,
    required this.myName,
    this.image,
    this.clock = DateTime.now,
  });

  final MenuRepository repository;
  final List<Membership> memberships;

  /// The group picked first (the one open on Today).
  final String groupId;
  final String myName;

  /// The screenshot to read; null starts manual entry.
  final MenuImage? image;
  final DateTime Function() clock;

  @override
  State<MenuFlowScreen> createState() => _MenuFlowScreenState();
}

class _MenuFlowScreenState extends State<MenuFlowScreen> {
  late _Step _step;
  late String _groupId = widget.groupId;
  late MenuImage? _image = widget.image;
  late final DateTime _day = DateUtils.dateOnly(widget.clock());

  /// Today's menus of the user's groups, to warn before replacing one.
  Map<String, Menu> _existing = const {};

  String? _uploadedPath;
  String? _uploadedFor;
  int _stage = 0;
  Timer? _stageTimer;
  _Failure _failure = _Failure.notFound;

  final List<_Row> _rows = [];
  int _nextId = 0;
  bool _publishing = false;
  List<MenuItem> _published = const [];

  @override
  void initState() {
    super.initState();
    if (_image == null) {
      _step = _Step.manual;
      _rows.add(_Row(_nextId++, MenuCategory.soup));
    } else {
      _step = _Step.intake;
    }
    _loadExisting();
  }

  @override
  void dispose() {
    _stageTimer?.cancel();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExisting() async {
    try {
      final menus = await widget.repository.fetchMenus([
        for (final m in widget.memberships) m.group.id,
      ], _day);
      if (mounted) setState(() => _existing = menus);
    } catch (e) {
      debugPrint('menu: could not load today\'s menus: $e');
    }
  }

  Group get _group =>
      widget.memberships.firstWhere((m) => m.group.id == _groupId).group;

  Future<void> _read() async {
    final image = _image;
    if (image == null) return;
    _stageTimer?.cancel();
    setState(() {
      _step = _Step.reading;
      _stage = 0;
    });
    try {
      if (_uploadedPath == null || _uploadedFor != _groupId) {
        _uploadedPath = await widget.repository.uploadImage(
          _groupId,
          image.bytes,
          image.extension,
        );
        _uploadedFor = _groupId;
      }
      if (!mounted) return;
      setState(() => _stage = 1);
      // Reading and translating happen in one call; move the list along
      // while it runs.
      _stageTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && _step == _Step.reading) setState(() => _stage = 2);
      });
      final dishes = await widget.repository.read(_groupId, _uploadedPath!);
      _stageTimer?.cancel();
      if (!mounted || _step != _Step.reading) return;
      if (dishes.isEmpty) {
        setState(() {
          _step = _Step.failed;
          _failure = _Failure.notFound;
        });
        return;
      }
      setState(() {
        _replaceRows([
          for (final d in dishes)
            _Row(
              _nextId++,
              d.category,
              tr: d.nameTr,
              en: d.nameEn,
              unsure: d.unsure,
            ),
        ]);
        _step = _Step.review;
      });
    } catch (e) {
      debugPrint('menu: read failed: $e');
      _stageTimer?.cancel();
      if (!mounted || _step != _Step.reading) return;
      setState(() {
        _step = _Step.failed;
        _failure = e is MenuReadException && e.code == 'menu_read_limit'
            ? _Failure.limit
            : _Failure.error;
      });
    }
  }

  void _replaceRows(List<_Row> rows) {
    for (final r in _rows) {
      r.dispose();
    }
    _rows
      ..clear()
      ..addAll(rows);
  }

  Future<void> _pickOther() async {
    final image = await pickMenuScreenshot(context);
    if (image == null || !mounted) return;
    setState(() {
      _image = image;
      _uploadedPath = null;
      _step = _Step.intake;
    });
  }

  void _toManual() {
    setState(() {
      _replaceRows([_Row(_nextId++, MenuCategory.soup)]);
      _step = _Step.manual;
    });
  }

  List<_Row> get _filled => [
    for (final r in _rows)
      if (r.tr.text.trim().isNotEmpty) r,
  ];

  Future<void> _publish() async {
    final filled = _filled;
    if (filled.isEmpty || _publishing) return;
    final existing = _existing[_groupId];
    if (existing != null) {
      final ok = await _confirmReplace(existing, filled.length);
      if (!ok || !mounted) return;
    }
    setState(() => _publishing = true);
    try {
      // Fill in missing English names; Turkish is shown if this fails.
      final missing = [
        for (final r in filled)
          if (r.en.text.trim().isEmpty) r,
      ];
      if (missing.isNotEmpty) {
        try {
          final names = await widget.repository.translate(_groupId, [
            for (final r in missing) r.tr.text.trim(),
          ]);
          for (var i = 0; i < missing.length; i++) {
            if (names[i].isNotEmpty) missing[i].en.text = names[i];
          }
        } catch (e) {
          debugPrint('menu: translation skipped: $e');
        }
      }
      final items = [
        for (final cat in MenuCategory.values)
          for (final r in filled)
            if (r.category == cat)
              MenuItem(
                category: cat,
                nameTr: r.tr.text.trim(),
                nameEn: r.en.text.trim(),
              ),
      ];
      await widget.repository.publish(
        groupId: _groupId,
        day: _day,
        imagePath: _step == _Step.manual ? null : _uploadedPath,
        items: items,
      );
      if (!mounted) return;
      setState(() {
        _published = items;
        _step = _Step.published;
      });
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<bool> _confirmReplace(Menu current, int newCount) async {
    final result = await showLunchlySheet<bool>(
      context,
      builder: (sheetContext) =>
          _ReplaceSheet(current: current, newCount: newCount),
    );
    return result ?? false;
  }

  void _zoom() {
    final image = _image;
    if (image == null) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => GestureDetector(
        onTap: () => Navigator.of(dialogContext).pop(),
        child: InteractiveViewer(
          maxScale: 5,
          child: Center(child: Image.memory(image.bytes)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final date = DateFormat('EEEE, d MMMM', l10n.localeName).format(_day);
    final (title, sub) = switch (_step) {
      _Step.intake => (l10n.menuFlowAddTitle, date),
      _Step.reading => (l10n.menuFlowReadingTitle, date),
      _Step.failed => (l10n.menuFlowFailedTitle, date),
      _Step.review => (l10n.menuFlowReviewTitle, '${_group.name} · $date'),
      _Step.manual => (l10n.menuFlowManualTitle, '${_group.name} · $date'),
      _Step.published => ('', ''),
    };

    final body = switch (_step) {
      _Step.intake => _intake(context),
      _Step.reading => _reading(context),
      _Step.failed => _failed(context),
      _Step.review || _Step.manual => _editor(context),
      _Step.published => _publishedView(context),
    };

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.menuClose,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.close, color: c.ink2),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        if (title.isNotEmpty)
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        if (sub.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.ink3,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: body,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _footer(context),
    );
  }

  // ---------------------------------------------------------------- intake
  List<Widget> _intake(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final existing = _existing[_groupId];
    return [
      Row(
        children: [
          _Thumb(image: _image!, width: 96, height: 170, onTap: _zoom),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.menuIntakeTitle,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.48,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(l10n.menuIntakeBody, style: _bodyStyle(c)),
              ],
            ),
          ),
        ],
      ),
      if (widget.memberships.length > 1) ...[
        const SizedBox(height: 20),
        _Eyebrow(l10n.menuForGroup),
        const SizedBox(height: 12),
        for (final m in widget.memberships) ...[
          _GroupOption(
            group: m.group,
            selected: m.group.id == _groupId,
            menu: _existing[m.group.id],
            onTap: () => setState(() => _groupId = m.group.id),
          ),
          const SizedBox(height: 8),
        ],
      ],
      if (existing != null) ...[
        const SizedBox(height: 12),
        _Note(
          title: l10n.menuReplaceWarnTitle,
          body: l10n.menuReplaceWarnBody(
            existing.publishedByName ?? '—',
            menuTime(context, existing.publishedAt),
            existing.items.length,
          ),
        ),
      ],
    ];
  }

  // --------------------------------------------------------------- reading
  List<Widget> _reading(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.menuStageUploaded,
      l10n.menuStageReading,
      l10n.menuStageTranslating,
    ];
    return [
      const SizedBox(height: 16),
      Center(
        child: _Thumb(image: _image!, width: 192, height: 340, scanning: true),
      ),
      const SizedBox(height: 24),
      Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Center(
                        child: i < _stage
                            ? Icon(Icons.check, size: 20, color: c.live)
                            : i == _stage
                            ? const LunchlyDots(width: 22)
                            : Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: c.border2,
                                  shape: BoxShape.circle,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      labels[i],
                      style: TextStyle(
                        color: i > _stage ? c.ink3 : c.ink,
                        fontSize: 16,
                        fontWeight: i == _stage
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }

  // ---------------------------------------------------------------- failed
  List<Widget> _failed(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final (title, body) = switch (_failure) {
      _Failure.notFound => (l10n.menuNotFoundTitle, l10n.menuNotFoundBody),
      _Failure.error => (l10n.menuReadErrorTitle, l10n.menuReadErrorBody),
      _Failure.limit => (l10n.menuReadErrorTitle, l10n.menuReadLimitBody),
    };
    return [
      const SizedBox(height: 32),
      Center(
        child: SizedBox(
          width: 140,
          height: 238,
          child: Stack(
            children: [
              _Thumb(image: _image!, width: 128, height: 226),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: c.warnSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.bg, width: 4),
                  ),
                  child: Icon(Icons.search_off, size: 24, color: c.warn),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      Text(
        title,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: c.ink,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.48,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        body,
        textAlign: TextAlign.center,
        style: _bodyStyle(c).copyWith(fontSize: 16),
      ),
    ];
  }

  // ---------------------------------------------------------- review/manual
  List<Widget> _editor(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final unsure = _rows.where((r) => r.unsure).length;
    return [
      if (_step == _Step.review)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: l10n.menuZoom,
                child: _Thumb(
                  image: _image!,
                  width: 56,
                  height: 100,
                  onTap: _zoom,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.menuFound(_rows.length),
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(l10n.menuReviewHint, style: _bodyStyle(c)),
                    if (unsure > 0) ...[
                      const SizedBox(height: 4),
                      _Dot(
                        color: c.warn,
                        text: l10n.menuUnsureCount(unsure),
                        bold: true,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        )
      else
        Text(l10n.menuManualHint, style: _bodyStyle(c)),
      for (final cat in MenuCategory.values) ...[
        const SizedBox(height: 20),
        _Eyebrow(menuCategoryLabel(l10n, cat)),
        for (final r in _rows.where((r) => r.category == cat)) ...[
          const SizedBox(height: 8),
          _ItemRow(
            key: ValueKey(r.id),
            row: r,
            categoryLabel: menuCategoryLabel(l10n, cat),
            onOk: () => setState(() => r.unsure = false),
            onDelete: () => setState(() {
              _rows.remove(r);
              r.dispose();
            }),
            onChanged: () => setState(() {}),
          ),
        ],
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() => _rows.add(_Row(_nextId++, cat))),
            style: TextButton.styleFrom(
              foregroundColor: c.accentInk,
              minimumSize: const Size(0, 36),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.add, size: 16),
            label: Text(menuAddLabel(l10n, cat)),
          ),
        ),
      ],
    ];
  }

  // -------------------------------------------------------------- published
  List<Widget> _publishedView(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return [
      const SizedBox(height: 40),
      Center(
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: c.accent,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: c.accentGlow,
                offset: const Offset(0, 12),
                blurRadius: 32,
              ),
            ],
          ),
          child: Icon(Icons.check, size: 44, color: c.onAccent),
        ),
      ),
      const SizedBox(height: 24),
      Text(
        l10n.menuPublishedTitle,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: c.ink,
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.64,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        l10n.menuPublishedBody(_group.name),
        textAlign: TextAlign.center,
        style: _bodyStyle(c).copyWith(fontSize: 16),
      ),
      const SizedBox(height: 24),
      MenuCard(
        menu: Menu(
          id: 0,
          groupId: _groupId,
          publishedAt: widget.clock(),
          items: _published,
        ),
        byLine: l10n.menuCardBy(widget.myName, l10n.menuJustNow),
      ),
    ];
  }

  // ----------------------------------------------------------------- footer
  Widget? _footer(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final List<Widget> children;
    switch (_step) {
      case _Step.intake:
        children = [
          AccentButton(label: l10n.menuRead, onPressed: _read),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            style: TextButton.styleFrom(
              foregroundColor: c.ink2,
              minimumSize: const Size.fromHeight(44),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.cancel),
          ),
        ];
      case _Step.reading:
        children = [
          SizedBox(
            height: 56,
            child: Center(
              child: Text(
                l10n.menuReadingNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ];
      case _Step.failed:
        children = [
          AccentButton(label: l10n.menuPickOther, onPressed: _pickOther),
          const SizedBox(height: 8),
          Row(
            children: [
              if (_failure != _Failure.limit) ...[
                Expanded(
                  child: OutlinePillButton(
                    label: l10n.retry,
                    height: 44,
                    fontSize: 13,
                    onPressed: _read,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: OutlinePillButton(
                  label: l10n.menuManual,
                  height: 44,
                  fontSize: 13,
                  onPressed: _toManual,
                ),
              ),
            ],
          ),
        ];
      case _Step.review || _Step.manual:
        final replacing = _existing.containsKey(_groupId);
        children = [
          AccentButton(
            label: replacing ? l10n.menuChange : l10n.menuPublish,
            busy: _publishing,
            onPressed: _filled.isEmpty ? null : _publish,
          ),
          const SizedBox(height: 8),
          Text(
            replacing ? l10n.menuReplaceNote : l10n.menuPublishNote,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ];
      case _Step.published:
        children = [
          AccentButton(
            label: l10n.menuBackToToday,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ];
    }
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

TextStyle _bodyStyle(LunchlyColors c) => TextStyle(
  color: c.ink2,
  fontSize: 13,
  fontWeight: FontWeight.w500,
  height: 1.5,
);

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

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.text, this.bold = false});

  final Color color;
  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ],
  );
}

/// The screenshot, rounded; optionally with the scanning line.
class _Thumb extends StatefulWidget {
  const _Thumb({
    required this.image,
    required this.width,
    required this.height,
    this.onTap,
    this.scanning = false,
  });

  final MenuImage image;
  final double width;
  final double height;
  final VoidCallback? onTap;
  final bool scanning;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.scanning) _scan.repeat(reverse: true);
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion && _scan.isAnimating) _scan.stop();
    final child = Container(
      width: widget.width,
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface2,
        border: Border.all(color: c.border2),
        borderRadius: BorderRadius.circular(widget.width < 80 ? 12 : 16),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(widget.image.bytes, fit: BoxFit.cover),
          if (widget.scanning && !reduceMotion)
            AnimatedBuilder(
              animation: _scan,
              builder: (context, _) => Positioned(
                left: 0,
                right: 0,
                top: _scan.value * (widget.height - 4),
                height: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.accent,
                    boxShadow: [
                      BoxShadow(
                        color: c.accentGlow,
                        blurRadius: 16,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (widget.onTap != null)
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(Icons.open_in_full, size: 12, color: c.ink),
              ),
            ),
        ],
      ),
    );
    return widget.onTap == null
        ? child
        : GestureDetector(onTap: widget.onTap, child: child);
  }
}

class _GroupOption extends StatelessWidget {
  const _GroupOption({
    required this.group,
    required this.selected,
    required this.menu,
    required this.onTap,
  });

  final Group group;
  final bool selected;
  final Menu? menu;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final status = menu == null
        ? l10n.menuGroupNoMenu
        : l10n.menuGroupHasMenu(
            menu!.publishedByName ?? '—',
            menuTime(context, menu!.publishedAt),
          );
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: Material(
        color: selected ? c.accentSoft : c.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: selected ? c.accent : c.border, width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  GroupBadge(group: group, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.name,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _Dot(
                          color: menu == null ? c.live : c.warn,
                          text: status,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? c.accent : c.border2,
                        width: 2,
                      ),
                    ),
                    child: selected
                        ? Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: c.accent,
                              shape: BoxShape.circle,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.warnSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.error_outline, size: 20, color: c.warn),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.warn,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(body, style: _bodyStyle(c)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.row,
    required this.categoryLabel,
    required this.onOk,
    required this.onDelete,
    required this.onChanged,
  });

  final _Row row;
  final String categoryLabel;
  final VoidCallback onOk;
  final VoidCallback onDelete;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final label = categoryLabel.toLowerCase();
    final name = row.tr.text.trim();
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: row.unsure ? c.warnSoft : c.surface,
        border: Border.all(color: row.unsure ? c.warn : c.border, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Field(
                  controller: row.tr,
                  hint: l10n.menuNameTrHint,
                  semanticLabel: '$label, ${l10n.menuNameTrHint}',
                  big: true,
                  onChanged: onChanged,
                ),
                _Field(
                  controller: row.en,
                  hint: l10n.menuNameEnHint,
                  semanticLabel: '$label, ${l10n.menuNameEnHint}',
                  big: false,
                  onChanged: onChanged,
                ),
                if (row.unsure) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.menuUnsureItem,
                    style: TextStyle(
                      color: c.warn,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (row.unsure)
            SizedBox(
              height: 36,
              child: FilledButton(
                onPressed: onOk,
                style: FilledButton.styleFrom(
                  backgroundColor: c.warn,
                  foregroundColor: c.bg,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(l10n.menuItemOk),
              ),
            ),
          IconButton(
            tooltip: l10n.menuItemDelete(
              name.isEmpty ? l10n.menuEmptyRow : name,
            ),
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline, size: 18, color: c.ink3),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.semanticLabel,
    required this.big,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final String semanticLabel;
  final bool big;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final style = TextStyle(
      fontFamily: fontFamily,
      color: big ? c.ink : c.ink3,
      fontSize: big ? 16 : 13,
      fontWeight: big ? FontWeight.w700 : FontWeight.w500,
    );
    return Semantics(
      label: semanticLabel,
      textField: true,
      child: TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        maxLength: 120,
        textCapitalization: TextCapitalization.sentences,
        style: style,
        decoration: InputDecoration(
          isDense: true,
          counterText: '',
          hintText: hint,
          hintStyle: style.copyWith(color: c.ink3, fontWeight: FontWeight.w500),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
        ),
      ),
    );
  }
}

class _ReplaceSheet extends StatelessWidget {
  const _ReplaceSheet({required this.current, required this.newCount});

  final Menu current;
  final int newCount;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    Widget box({
      required String eyebrow,
      required String count,
      required String by,
      required bool isNew,
    }) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isNew ? c.accentSoft : c.surface2,
          border: isNew ? Border.all(color: c.accent, width: 1.5) : null,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: TextStyle(
                color: isNew ? c.accentInk : c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.66,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              count,
              style: TextStyle(
                color: isNew ? c.ink : c.ink3,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                decoration: isNew ? null : TextDecoration.lineThrough,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              by,
              style: TextStyle(
                color: isNew ? c.ink2 : c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(
            l10n.menuReplaceSheetTitle,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              box(
                eyebrow: l10n.menuReplaceCurrent,
                count: l10n.menuDishCount(current.items.length),
                by: '${current.publishedByName ?? '—'} · ${menuTime(context, current.publishedAt)}',
                isNew: false,
              ),
              const SizedBox(width: 8),
              box(
                eyebrow: l10n.menuReplaceNew,
                count: l10n.menuDishCount(newCount),
                by: l10n.menuReplaceYou,
                isNew: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(l10n.menuReplaceBody, style: _bodyStyle(c)),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(l10n.menuReplaceConfirm),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(
              foregroundColor: c.ink2,
              minimumSize: const Size.fromHeight(48),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }
}
