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
  var images = const <MenuImage>[];
  if (source == MenuSource.gallery) {
    images = await pickMenuScreenshots(context);
    if (images.isEmpty || !context.mounted) return;
  }
  await openMenuFlow(
    context,
    repository: repository,
    memberships: memberships,
    groupId: groupId,
    myName: myName,
    images: images,
    clock: clock,
  );
}

/// Opens the menu flow on [images] (or manual entry when empty). Starts on
/// [groupId]; with several groups the intake step lets the user pick another
/// one, and says when that group already has today's menu.
Future<void> openMenuFlow(
  BuildContext context, {
  required MenuRepository repository,
  required List<Membership> memberships,
  required String groupId,
  required String myName,
  required List<MenuImage> images,
  DateTime Function() clock = DateTime.now,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => MenuFlowScreen(
      repository: repository,
      memberships: memberships,
      groupId: groupId,
      myName: myName,
      images: images,
      clock: clock,
    ),
  ),
);

/// Hands images shared into Lunchly to the menu flow that is open, so the
/// cafeteria's second story joins the first. Returns false when no flow is
/// open or it can't take images now (manual entry, already published): the
/// caller then opens a new flow.
bool addToOpenMenuFlow(List<MenuImage> images) =>
    _MenuFlowScreenState._open?._acceptShared(images) ?? false;

enum _Step { intake, reading, failed, review, manual, published }

enum _Failure { notFound, error, limit, tooLarge }

enum _PublishChoice { add, replace }

/// A screenshot in the flow and, once uploaded, its storage path.
class _Shot {
  _Shot(this.image);

  final MenuImage image;
  String? path;
}

class _Row {
  _Row(
    this.id,
    this.category, {
    String tr = '',
    String en = '',
    this.unsure = false,
    this.fresh = false,
  }) : tr = TextEditingController(text: tr),
       en = TextEditingController(text: en);

  final int id;
  final MenuCategory category;
  final TextEditingController tr;
  final TextEditingController en;
  bool unsure;

  /// Came from the screenshot added last.
  bool fresh;

  void dispose() {
    tr.dispose();
    en.dispose();
  }
}

/// Dishes of [base] followed by those of [extra] not on it yet, by category.
/// Mirrors publish_menu's 'add' mode.
({List<MenuItem> items, int added, int skipped}) mergeMenuItems(
  List<MenuItem> base,
  List<MenuItem> extra,
) {
  final seen = {for (final i in base) dishKey(i.nameTr)};
  final fresh = <MenuItem>[];
  var skipped = 0;
  for (final i in extra) {
    if (seen.add(dishKey(i.nameTr))) {
      fresh.add(i);
    } else {
      skipped++;
    }
  }
  return (
    items: [
      for (final cat in MenuCategory.values) ...[
        for (final i in base)
          if (i.category == cat) i,
        for (final i in fresh)
          if (i.category == cat) i,
      ],
    ],
    added: fresh.length,
    skipped: skipped,
  );
}

/// Read screenshots (or type the menu), check it, and publish it.
class MenuFlowScreen extends StatefulWidget {
  const MenuFlowScreen({
    super.key,
    required this.repository,
    required this.memberships,
    required this.groupId,
    required this.myName,
    this.images = const [],
    this.clock = DateTime.now,
  });

  final MenuRepository repository;
  final List<Membership> memberships;

  /// The group picked first (the one open on Today).
  final String groupId;
  final String myName;

  /// The screenshots to read (at most [maxMenuImages] are kept); empty
  /// starts manual entry.
  final List<MenuImage> images;
  final DateTime Function() clock;

  @override
  State<MenuFlowScreen> createState() => _MenuFlowScreenState();
}

class _MenuFlowScreenState extends State<MenuFlowScreen> {
  /// The flow on screen, for images shared while it is open.
  static _MenuFlowScreenState? _open;

  late _Step _step;
  late String _groupId = widget.groupId;
  late final List<_Shot> _shots = [
    for (final image in widget.images.take(maxMenuImages)) _Shot(image),
  ];
  late final DateTime _day = DateUtils.dateOnly(widget.clock());

  /// Today's menus of the user's groups, to add to (or replace) one.
  Map<String, Menu> _existing = const {};

  /// The group the shots' uploaded paths belong to.
  String? _uploadedFor;
  int _stage = 0;
  Timer? _stageTimer;
  _Failure _failure = _Failure.notFound;

  /// Reading only screenshots added during review.
  bool _adding = false;

  /// What the last added screenshot contributed.
  ({int added, int skipped})? _addedNote;

  /// Images shared while a read was running.
  final List<MenuImage> _queued = [];

  final List<_Row> _rows = [];
  int _nextId = 0;
  bool _publishing = false;
  List<MenuItem> _published = const [];

  /// Set when the dishes were added to a menu someone else published.
  ({int added, String? firstBy})? _addedToMenu;

  @override
  void initState() {
    super.initState();
    _open = this;
    if (_shots.isEmpty) {
      _step = _Step.manual;
      _rows.add(_Row(_nextId++, MenuCategory.soup));
    } else {
      _step = _Step.intake;
    }
    _loadExisting();
  }

  @override
  void dispose() {
    if (_open == this) _open = null;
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

  int get _room => maxMenuImages - _shots.length;

  /// Uploads the shots that have no path for the current group yet.
  Future<void> _upload(List<_Shot> shots) async {
    if (_uploadedFor != _groupId) {
      for (final s in _shots) {
        s.path = null;
      }
      _uploadedFor = _groupId;
    }
    for (final s in shots) {
      s.path ??= await widget.repository.uploadImage(
        _groupId,
        s.image.bytes,
        s.image.extension,
      );
    }
  }

  void _startStages() {
    _stageTimer?.cancel();
    setState(() => _stage = 1);
    // Reading and translating happen in one call; move the list along
    // while it runs.
    _stageTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _step == _Step.reading) setState(() => _stage = 2);
    });
  }

  static _Failure _failureOf(Object e) => switch (e) {
    MenuReadException(code: 'menu_read_limit') => _Failure.limit,
    MenuReadException(code: 'menu_images_too_large') => _Failure.tooLarge,
    _ => _Failure.error,
  };

  /// Reads all screenshots together.
  Future<void> _read() async {
    if (_shots.isEmpty) return;
    final shots = List.of(_shots);
    _stageTimer?.cancel();
    setState(() {
      _step = _Step.reading;
      _adding = false;
      _stage = 0;
    });
    try {
      await _upload(shots);
      if (!mounted) return;
      _startStages();
      final dishes = await widget.repository.read(_groupId, [
        for (final s in shots) s.path!,
      ]);
      _stageTimer?.cancel();
      if (!mounted || _step != _Step.reading) return;
      if (dishes.isEmpty) {
        _fail(_Failure.notFound);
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
        _addedNote = null;
        _step = _Step.review;
      });
      _takeQueued();
    } catch (e) {
      debugPrint('menu: read failed: $e');
      _stageTimer?.cancel();
      if (!mounted || _step != _Step.reading) return;
      _fail(_failureOf(e));
    }
  }

  void _fail(_Failure failure) {
    setState(() {
      _step = _Step.failed;
      _failure = failure;
      // Shared while reading: kept for the next try.
      _shots.addAll([for (final i in _queued.take(_room)) _Shot(i)]);
      _queued.clear();
    });
  }

  /// Images shared while reading, now that the list is there.
  void _takeQueued() {
    if (_queued.isEmpty) return;
    final images = List.of(_queued);
    _queued.clear();
    unawaited(_addShots(images));
  }

  /// Picks more screenshots during review and adds their dishes.
  Future<void> _pickMore() async {
    final images = await pickMenuScreenshots(context, max: _room);
    if (images.isEmpty || !mounted) return;
    await _addShots(images);
  }

  /// Reads [images] on their own and adds the dishes not on the list yet,
  /// keeping the user's edits to the rows already there.
  Future<void> _addShots(List<MenuImage> images) async {
    final l10n = AppLocalizations.of(context);
    if (_room <= 0) {
      showMessage(context, l10n.menuShotsFull(maxMenuImages));
      return;
    }
    if (images.length > _room) {
      showMessage(context, l10n.menuShotsFull(maxMenuImages));
    }
    final added = [for (final i in images.take(_room)) _Shot(i)];
    _stageTimer?.cancel();
    setState(() {
      _shots.addAll(added);
      _step = _Step.reading;
      _adding = true;
      _stage = 0;
    });

    void backToReview(String? message) {
      _stageTimer?.cancel();
      setState(() {
        if (message != null) _shots.removeWhere(added.contains);
        _step = _Step.review;
        _adding = false;
      });
      if (message != null) showMessage(context, message);
    }

    try {
      await _upload(added);
      if (!mounted) return;
      _startStages();
      final dishes = await widget.repository.read(_groupId, [
        for (final s in added) s.path!,
      ]);
      if (!mounted || _step != _Step.reading) return;
      if (dishes.isEmpty) {
        backToReview(l10n.menuNotFoundTitle);
        return;
      }
      final seen = {for (final r in _rows) dishKey(r.tr.text)};
      var count = 0, skipped = 0;
      for (final r in _rows) {
        r.fresh = false;
      }
      for (final d in dishes) {
        if (!seen.add(dishKey(d.nameTr))) {
          skipped++;
          continue;
        }
        count++;
        _rows.add(
          _Row(
            _nextId++,
            d.category,
            tr: d.nameTr,
            en: d.nameEn,
            unsure: d.unsure,
            fresh: true,
          ),
        );
      }
      _addedNote = (added: count, skipped: skipped);
      backToReview(null);
      _takeQueued();
    } catch (e) {
      debugPrint('menu: adding a screenshot failed: $e');
      if (!mounted || _step != _Step.reading) return;
      backToReview(switch (_failureOf(e)) {
        _Failure.limit => l10n.menuReadLimitBody,
        _Failure.tooLarge => l10n.menuImagesTooLarge,
        _ => l10n.menuReadErrorBody,
      });
    }
  }

  /// An image shared into Lunchly while this flow is open.
  bool _acceptShared(List<MenuImage> images) {
    if (!mounted || images.isEmpty) return false;
    if (_step == _Step.manual || _step == _Step.published) return false;
    // Close a sheet or zoomed image on top of the flow.
    final route = ModalRoute.of(context);
    if (route != null) Navigator.of(context).popUntil((r) => r == route);
    final l10n = AppLocalizations.of(context);
    switch (_step) {
      case _Step.review:
        unawaited(_addShots(images));
      case _Step.reading:
        _queued.addAll(images);
      case _Step.intake || _Step.failed:
        if (_room <= 0) {
          showMessage(context, l10n.menuShotsFull(maxMenuImages));
          break;
        }
        final take = images.take(_room).toList();
        setState(() {
          _shots.addAll([for (final i in take) _Shot(i)]);
          _step = _Step.intake;
        });
        showMessage(
          context,
          images.length > take.length
              ? l10n.menuShotsFull(maxMenuImages)
              : l10n.menuSharedAdded(_shots.length, maxMenuImages),
        );
      case _Step.manual || _Step.published:
        break;
    }
    return true;
  }

  void _replaceRows(List<_Row> rows) {
    for (final r in _rows) {
      r.dispose();
    }
    _rows
      ..clear()
      ..addAll(rows);
  }

  /// Intake: more screenshots before reading.
  Future<void> _pickExtra() async {
    final images = await pickMenuScreenshots(context, max: _room);
    if (images.isEmpty || !mounted) return;
    setState(() {
      _shots.addAll([for (final i in images.take(_room)) _Shot(i)]);
    });
  }

  void _removeShot(_Shot shot) {
    if (_shots.length <= 1) return;
    setState(() => _shots.remove(shot));
  }

  /// After a failed read: start over with other screenshots.
  Future<void> _pickOther() async {
    final images = await pickMenuScreenshots(context);
    if (images.isEmpty || !mounted) return;
    setState(() {
      _shots
        ..clear()
        ..addAll([for (final i in images) _Shot(i)]);
      _uploadedFor = null;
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
    var add = false;
    if (existing != null) {
      final choice = await showLunchlySheet<_PublishChoice>(
        context,
        builder: (sheetContext) => _AddSheet(
          current: existing,
          incoming: [
            for (final r in filled)
              MenuItem(category: r.category, nameTr: r.tr.text.trim()),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      add = choice == _PublishChoice.add;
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
        imagePaths: _step == _Step.manual
            ? const []
            : [
                for (final s in _shots)
                  if (s.path != null) s.path!,
              ],
        items: items,
        add: add,
      );
      if (!mounted) return;
      final merged = add ? mergeMenuItems(existing!.items, items) : null;
      setState(() {
        _published = merged?.items ?? items;
        _addedToMenu = merged == null
            ? null
            : (added: merged.added, firstBy: existing!.publishedByName);
        _step = _Step.published;
      });
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _zoom(int index) {
    if (_shots.isEmpty) return;
    final images = [for (final s in _shots) s.image];
    showDialog<void>(
      context: context,
      builder: (dialogContext) => GestureDetector(
        onTap: () => Navigator.of(dialogContext).pop(),
        child: PageView(
          controller: PageController(
            initialPage: index.clamp(0, images.length - 1),
          ),
          children: [
            for (final image in images)
              InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image.memory(image.bytes)),
              ),
          ],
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
      _Step.reading => (
        _adding ? l10n.menuFlowAddingTitle : l10n.menuFlowReadingTitle,
        date,
      ),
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
      Text(
        _shots.length > 1 ? l10n.menuIntakeTitleMany : l10n.menuIntakeTitle,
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
      const SizedBox(height: 20),
      _Eyebrow(l10n.menuShotsLabel(_shots.length, maxMenuImages)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, shot) in _shots.indexed)
            _ShotTile(
              shot: shot,
              index: i,
              onZoom: () => _zoom(i),
              onRemove: _shots.length > 1 ? () => _removeShot(shot) : null,
            ),
          if (_room > 0)
            Semantics(
              button: true,
              label: l10n.menuShotAddLabel,
              excludeSemantics: true,
              child: Material(
                color: Colors.transparent,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: c.border2, width: 1.5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: InkWell(
                  onTap: _pickExtra,
                  customBorder: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SizedBox(
                    width: 76,
                    height: 135,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add, size: 20, color: c.accentInk),
                        const SizedBox(height: 6),
                        Text(
                          l10n.menuShotAdd,
                          style: TextStyle(
                            color: c.accentInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
    final count = _shots.length;
    final labels = _adding
        ? [
            l10n.menuStageUploadedNew,
            l10n.menuStageReading,
            l10n.menuStageAdding,
          ]
        : [
            count > 1
                ? l10n.menuStageUploadedMany(count)
                : l10n.menuStageUploaded,
            count > 1 ? l10n.menuStageReadingMany : l10n.menuStageReading,
            l10n.menuStageTranslating,
          ];
    final stacked = !_adding && count > 1;
    return [
      const SizedBox(height: 16),
      Center(
        child: SizedBox(
          width: 220,
          height: 352,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (stacked)
                Transform.translate(
                  offset: const Offset(18, 8),
                  child: Transform.rotate(
                    angle: 0.087,
                    child: Container(
                      width: 192,
                      height: 340,
                      decoration: BoxDecoration(
                        color: c.surface2,
                        border: Border.all(color: c.border2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              _Thumb(
                image: (_adding ? _shots.last : _shots.first).image,
                width: 192,
                height: 340,
                scanning: true,
              ),
              if (stacked)
                Positioned(
                  left: 24,
                  top: 16,
                  child: _Badge(text: l10n.menuImageCount(count)),
                ),
            ],
          ),
        ),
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
                    Expanded(
                      child: Text(
                        labels[i],
                        style: TextStyle(
                          color: i > _stage ? c.ink3 : c.ink,
                          fontSize: 16,
                          fontWeight: i == _stage
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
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
      _Failure.tooLarge => (l10n.menuReadErrorTitle, l10n.menuImagesTooLarge),
    };
    return [
      const SizedBox(height: 32),
      Center(
        child: SizedBox(
          width: 140,
          height: 238,
          child: Stack(
            children: [
              _Thumb(image: _shots.first.image, width: 128, height: 226),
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
    final small = _shots.length > 2;
    final note = _addedNote;
    return [
      if (_step == _Step.review) ...[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  for (final (i, shot) in _shots.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      label: l10n.menuShotZoom(i + 1),
                      excludeSemantics: true,
                      child: _Thumb(
                        image: shot.image,
                        width: small ? 32 : 44,
                        height: small ? 58 : 80,
                        onTap: () => _zoom(i),
                        number: _shots.length > 1 ? i + 1 : null,
                      ),
                    ),
                  ],
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _shots.length > 1
                              ? l10n.menuFoundMany(_rows.length, _shots.length)
                              : l10n.menuFound(_rows.length),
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
              const SizedBox(height: 12),
              if (_room > 0)
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _pickMore,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.accentInk,
                      side: BorderSide(color: c.border2, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(
                      l10n.menuAddShot(_shots.length, maxMenuImages),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
              else
                Text(
                  l10n.menuShotsFull(maxMenuImages),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.check, size: 18, color: c.accentInk),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      note.added == 0
                          ? l10n.menuAddedNone
                          : [
                              l10n.menuAddedNote(note.added),
                              if (note.skipped > 0)
                                l10n.menuAddedSkipped(note.skipped),
                            ].join(' '),
                      style: _bodyStyle(c).copyWith(color: c.ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ] else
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
    final added = _addedToMenu;
    final firstBy = added?.firstBy;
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
        added == null ? l10n.menuPublishedTitle : l10n.menuUpdatedTitle,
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
        added == null
            ? l10n.menuPublishedBody(_group.name)
            : l10n.menuUpdatedBody(_group.name, added.added),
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
        byLine: firstBy != null && firstBy != widget.myName
            ? l10n.menuCardByTwo(firstBy, widget.myName, l10n.menuJustNow)
            : l10n.menuCardBy(widget.myName, l10n.menuJustNow),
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
          AccentButton(
            label: _shots.length > 1
                ? l10n.menuReadMany(_shots.length)
                : l10n.menuRead,
            onPressed: _read,
          ),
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
        final canRetry =
            _failure != _Failure.limit && _failure != _Failure.tooLarge;
        children = [
          AccentButton(label: l10n.menuPickOther, onPressed: _pickOther),
          const SizedBox(height: 8),
          Row(
            children: [
              if (canRetry) ...[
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
        final adding = _existing.containsKey(_groupId);
        children = [
          AccentButton(
            label: adding ? l10n.menuAddToMenu : l10n.menuPublish,
            busy: _publishing,
            onPressed: _filled.isEmpty ? null : _publish,
          ),
          const SizedBox(height: 8),
          Text(
            adding ? l10n.menuAddNote : l10n.menuPublishNote,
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
    this.number,
  });

  final MenuImage image;

  /// Shown in the corner instead of the enlarge icon.
  final int? number;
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
              right: 3,
              bottom: 3,
              child: Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: widget.number == null
                    ? Icon(Icons.open_in_full, size: 12, color: c.ink)
                    : Text(
                        '${widget.number}',
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

/// An intake screenshot: tap to enlarge, with a remove button.
class _ShotTile extends StatelessWidget {
  const _ShotTile({
    required this.shot,
    required this.index,
    required this.onZoom,
    this.onRemove,
  });

  final _Shot shot;
  final int index;
  final VoidCallback onZoom;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: 76,
      height: 135,
      child: Stack(
        children: [
          Semantics(
            button: true,
            label: l10n.menuShotZoom(index + 1),
            excludeSemantics: true,
            child: _Thumb(
              image: shot.image,
              width: 76,
              height: 135,
              onTap: onZoom,
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: l10n.menuShotRemove(index + 1),
                onPressed: onRemove,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Color(0xB81C1A17),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dark pill over an image ("2 görsel").
class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: 24,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xB81C1A17),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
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
                          color: menu == null ? c.live : c.accentInk,
                          text: menu == null
                              ? l10n.menuGroupNoMenu
                              : l10n.menuGroupHasMenuAdd,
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

/// "Will be added to today's menu" note on the intake step.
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
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.add_circle_outline, size: 20, color: c.accentInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.accentInk,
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
        border: Border.all(
          color: row.unsure
              ? c.warn
              : row.fresh
              ? c.accent
              : c.border,
          width: 1.5,
        ),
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
          if (row.fresh) ...[
            const SizedBox(width: 8),
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                l10n.menuFresh,
                style: TextStyle(
                  color: c.accentInk,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.44,
                ),
              ),
            ),
          ],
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

/// Publishing over today's menu: add to it (the default) or replace it.
class _AddSheet extends StatelessWidget {
  const _AddSheet({required this.current, required this.incoming});

  final Menu current;
  final List<MenuItem> incoming;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final merged = mergeMenuItems(current.items, incoming);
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
                color: c.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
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

    final text = [
      l10n.menuAddSheetTotal(merged.items.length),
      if (merged.skipped > 0) l10n.menuAddSheetSkipped(merged.skipped),
      l10n.menuReplaceBody,
    ].join(' ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(
            l10n.menuAddSheetTitle,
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
                eyebrow: l10n.menuAddSheetNew,
                count: l10n.menuAddSheetCount(merged.added),
                by: l10n.menuReplaceYou,
                isNew: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(text, style: _bodyStyle(c)),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(_PublishChoice.add),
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
              child: Text(l10n.menuAddToMenu),
            ),
          ),
          const SizedBox(height: 8),
          OutlinePillButton(
            label: l10n.menuReplaceAll(incoming.length),
            onPressed: () => Navigator.of(context).pop(_PublishChoice.replace),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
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
        ],
      ),
    );
  }
}
