import 'dart:async';

import 'package:flutter_map/flutter_map.dart' show TileProvider;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../group/office_location_step.dart';
import '../group/auto_polls_switch.dart';
import '../group/schedule_editor.dart';
import '../onboarding/onboarding_widgets.dart';
import 'group_exit.dart';
import 'holidays_screen.dart';
import 'members_screen.dart';
import 'travel_settings_screen.dart';
import 'weather_settings_screen.dart';

String _hhmm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Opens the group's places. [themesEnabled] is the setting as it is on the
/// screen, which the caller's group may not have yet.
typedef OpenPlaces = Future<void> Function({bool? themesEnabled});

/// Group settings for admins (design board 68): name, office, poll times, and
/// links to holidays, weather rules, members, leaving and deleting. Name,
/// office and poll times are editable here; the rest isn't built yet and says
/// so.
class GroupSettingsScreen extends StatefulWidget {
  const GroupSettingsScreen({
    super.key,
    required this.group,
    required this.repository,
    required this.onChanged,
    required this.onLeft,
    this.onOpenPlaces,
    this.mapTileProvider,
    this.openTravel = false,
  });

  final Group group;
  final GroupRepository repository;

  /// After a save, so the rest of the app picks up the new settings.
  final VoidCallback onChanged;

  /// After leaving the group from here.
  final VoidCallback onLeft;

  /// Opens the group's places; the row shows "coming soon" without it.
  final OpenPlaces? onOpenPlaces;

  /// Overrides the map tiles (tests).
  final TileProvider? mapTileProvider;

  /// Opens Ulaşım on top as soon as the settings load (the feature tour's
  /// and the result card's "Ulaşım'da aç").
  final bool openTravel;

  static Future<void> push(
    BuildContext context, {
    required Group group,
    required GroupRepository repository,
    required VoidCallback onChanged,
    required VoidCallback onLeft,
    OpenPlaces? onOpenPlaces,
    bool openTravel = false,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => GroupSettingsScreen(
        group: group,
        repository: repository,
        onChanged: onChanged,
        onLeft: onLeft,
        onOpenPlaces: onOpenPlaces,
        openTravel: openTravel,
      ),
    ),
  );

  @override
  State<GroupSettingsScreen> createState() => _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends State<GroupSettingsScreen> {
  GroupSettings? _settings;
  Object? _error;
  int? _places;
  String? _officeLabel;
  bool _changed = false;
  bool _openedTravel = false;

  GroupRepository get _repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final settings = await _repo.fetchGroupSettings(widget.group.id);
      if (!mounted) return;
      setState(() => _settings = settings);
      _loadOfficeLabel(settings.office);
      if (widget.openTravel && !_openedTravel) {
        _openedTravel = true;
        unawaited(_editTravel());
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
    _loadPlaceCount();
  }

  void _loadPlaceCount() => _repo
      .countPlaces(widget.group.id)
      .then(
        (v) => mounted ? setState(() => _places = v) : null,
        onError: (_) {},
      );

  Future<void> _openPlaces() async {
    await widget.onOpenPlaces!(themesEnabled: _settings?.themesEnabled);
    _loadPlaceCount();
  }

  void _loadOfficeLabel(LatLng? office) {
    if (office == null) {
      setState(() => _officeLabel = null);
      return;
    }
    final lang = Localizations.localeOf(context).languageCode;
    _repo
        .placeLabel(office, lang: lang)
        .then(
          (v) => mounted ? setState(() => _officeLabel = v) : null,
          onError: (_) {},
        );
  }

  void _soon() => showMessage(context, AppLocalizations.of(context).comingSoon);

  /// Saves a change; returns whether it worked (errors are shown).
  Future<bool> _save(GroupSettings next) async {
    try {
      await _repo.updateGroupSettings(
        next.id,
        name: next.name,
        schedule: next.schedule,
        office: next.office,
      );
      if (!mounted) return true;
      final officeMoved = next.office != _settings?.office;
      setState(() {
        _settings = next;
        _changed = true;
      });
      if (officeMoved) _loadOfficeLabel(next.office);
      showMessage(context, AppLocalizations.of(context).settingsSaved);
      return true;
    } catch (e, st) {
      if (mounted) showError(context, e, st);
      return false;
    }
  }

  /// Turns automatic polls on or off, showing the change right away.
  Future<void> _setAutoPolls(bool on) async {
    final before = _settings!;
    setState(() => _settings = before.copyWith(autoPolls: on));
    try {
      await _repo.setAutoPolls(before.id, on);
      if (!mounted) return;
      _changed = true;
      showMessage(context, AppLocalizations.of(context).settingsSaved);
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _settings = before);
      showError(context, e, st);
    }
  }

  /// Turns themed days on or off (F-45), showing the change right away.
  Future<void> _setThemes(bool on) async {
    final before = _settings!;
    setState(() => _settings = before.copyWith(themesEnabled: on));
    try {
      await _repo.setThemesEnabled(before.id, on);
      if (!mounted) return;
      _changed = true;
      showMessage(context, AppLocalizations.of(context).settingsSaved);
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _settings = before);
      showError(context, e, st);
    }
  }

  Future<void> _editName() async {
    final settings = _settings!;
    final name = await showLunchlySheet<String>(
      context,
      builder: (_) => TextEntrySheet(
        label: AppLocalizations.of(context).groupNameLabel,
        hint: AppLocalizations.of(context).groupNameHint,
        maxLength: 60,
        initial: settings.name,
      ),
    );
    if (name == null || name == settings.name || !mounted) return;
    await _save(settings.copyWith(name: name));
  }

  Future<void> _editSchedule() async {
    final settings = _settings!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SchedulePage(
          settings: settings,
          onSave: (schedule) => _save(_settings!.copyWith(schedule: schedule)),
        ),
      ),
    );
  }

  Future<void> _editWeather() async {
    final settings = _settings!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WeatherSettingsPage(
          groupName: settings.name,
          initial: settings.weather,
          onSave: (w) async {
            try {
              await _repo.updateWeatherSettings(settings.id, w);
              if (!mounted) return true;
              setState(() {
                _settings = _settings!.copyWith(weather: w);
                _changed = true;
              });
              showMessage(context, AppLocalizations.of(context).settingsSaved);
              return true;
            } catch (e, st) {
              if (mounted) showError(context, e, st);
              return false;
            }
          },
        ),
      ),
    );
  }

  Future<void> _editTravel() async {
    final settings = _settings!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TravelSettingsPage(
          groupName: settings.name,
          initial: settings.travel,
          carSeatsEnabled: settings.carSeatsEnabled,
          onCarSeatsChanged: (on) async {
            try {
              await _repo.setCarSeatsEnabled(settings.id, on);
              if (!mounted) return true;
              setState(() {
                _settings = _settings!.copyWith(carSeatsEnabled: on);
                _changed = true;
              });
              showMessage(context, AppLocalizations.of(context).settingsSaved);
              return true;
            } catch (e, st) {
              if (mounted) showError(context, e, st);
              return false;
            }
          },
          onSave: (t) async {
            try {
              await _repo.updateTravelSettings(settings.id, t);
              if (!mounted) return true;
              setState(() {
                _settings = _settings!.copyWith(travel: t);
                _changed = true;
              });
              showMessage(context, AppLocalizations.of(context).settingsSaved);
              return true;
            } catch (e, st) {
              if (mounted) showError(context, e, st);
              return false;
            }
          },
        ),
      ),
    );
  }

  Future<void> _editHolidays() async {
    final settings = _settings!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HolidaysPage(
          groupId: settings.id,
          groupName: settings.name,
          workdays: settings.schedule.workdays,
          repository: _repo,
          onChanged: (count) {
            if (!mounted) return;
            setState(() {
              _settings = _settings!.copyWith(holidayExceptions: count);
              _changed = true;
            });
          },
        ),
      ),
    );
  }

  Future<void> _editOffice() async {
    final settings = _settings!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _OfficePage(
          settings: settings,
          label: _officeLabel,
          repository: _repo,
          tileProvider: widget.mapTileProvider,
          onSave: (pick) => _save(_settings!.copyWith(office: pick.point)),
        ),
      ),
    );
  }

  Group get _currentGroup => switch (_settings) {
    final GroupSettings s => Group(
      id: s.id,
      name: s.name,
      inviteCode: s.inviteCode,
    ),
    null => widget.group,
  };

  Future<void> _leave() async {
    final left = await leaveGroupFlow(
      context,
      group: _currentGroup,
      repository: _repo,
      isAdmin: true,
    );
    if (!left || !mounted) return;
    Navigator.of(context).pop();
    widget.onLeft();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final deleted = await deleteGroupFlow(
      context,
      group: _currentGroup,
      repository: _repo,
      memberCount: _settings?.memberCount ?? 1,
    );
    if (!deleted || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    widget.onLeft();
    messenger.showSnackBar(SnackBar(content: Text(l10n.groupDeleted)));
  }

  Future<void> _openMembers() async {
    await MembersScreen.push(
      context,
      group: _currentGroup,
      isAdmin: true,
      repository: _repo,
      onChanged: () => _changed = true,
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = _settings;
    final name = settings?.name ?? widget.group.name;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _changed) widget.onChanged();
      },
      child: SettingsScaffold(
        title: l10n.groupSettings,
        subtitle: name,
        body: settings == null
            ? (_error == null
                  ? const Padding(
                      padding: EdgeInsets.only(top: 64),
                      child: Center(child: LunchlyLoader(size: 72)),
                    )
                  : _LoadError(onRetry: _load))
            : _buildBody(settings),
      ),
    );
  }

  Widget _buildBody(GroupSettings s) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final group = Group(id: s.id, name: s.name, inviteCode: s.inviteCode);
    final roleLine = [
      l10n.settingsYouAreAdmin,
      l10n.memberCount(s.memberCount),
      l10n.settingsAdminCount(s.adminCount),
    ].join(' · ');
    final degrees = formatThreshold(s.weather.feelsLikeMin);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            GroupBadge(group: group, size: 56),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.48,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    roleLine,
                    style: TextStyle(
                      color: c.ink3,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsSection(
          title: l10n.settingsSectionGroup,
          rows: [
            SettingsRow(label: l10n.groupNameLabel, onTap: _editName),
            SettingsRow(
              label: l10n.settingsOfficeRow,
              value: s.office == null
                  ? l10n.settingsOfficeNotSet
                  : (_officeLabel ?? ''),
              onTap: _editOffice,
            ),
            SettingsRow(
              label: l10n.placesRow,
              value: _places == null ? null : l10n.placeCount(_places!),
              onTap: widget.onOpenPlaces == null ? _soon : _openPlaces,
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsSection(
          title: l10n.settingsSectionPoll,
          rows: [
            AutoPollsSwitch(
              value: s.autoPolls,
              onChanged: _setAutoPolls,
              card: false,
            ),
            // Without automatic polls these don't apply; they stay editable
            // for when it's turned back on (design board 116).
            Opacity(
              opacity: s.autoPolls ? 1 : 0.5,
              child: SettingsRow(
                label: l10n.settingsPollTimesRow,
                value: s.autoPolls
                    ? '${_hhmm(s.schedule.pollOpen)}–${_hhmm(s.schedule.pollClose)}'
                    : l10n.settingsPollTimesManual,
                onTap: _editSchedule,
              ),
            ),
            Opacity(
              opacity: s.autoPolls ? 1 : 0.5,
              child: SettingsRow(
                label: l10n.settingsHolidaysRow,
                value: l10n.settingsHolidayExceptions(s.holidayExceptions),
                onTap: _editHolidays,
              ),
            ),
            SettingsRow(
              label: l10n.settingsBadWeatherRow,
              value: l10n.settingsBadWeatherValue(degrees),
              onTap: _editWeather,
            ),
            SettingsRow(
              label: l10n.settingsTravelRow,
              value: l10n.settingsTravelValue(
                s.travel.maxWalkMinutes,
                s.travel.maxDriveMinutes,
              ),
              onTap: _editTravel,
            ),
            GroupSwitchRow(
              label: l10n.themesLabel,
              hint: s.themesEnabled ? l10n.themesOnHint : l10n.themesOffHint,
              value: s.themesEnabled,
              onChanged: _setThemes,
              card: false,
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsSection(
          title: l10n.settingsSectionMembers,
          rows: [
            SettingsRow(
              label: l10n.settingsMembersRow,
              value: l10n.settingsPeopleCount(s.memberCount),
              onTap: _openMembers,
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsSection(
          title: l10n.settingsSectionDanger,
          danger: true,
          rows: [
            SettingsRow(
              label: l10n.leaveGroup,
              danger: true,
              chevron: false,
              onTap: _leave,
            ),
            SettingsRow(
              label: l10n.settingsDeleteGroup,
              hint: l10n.settingsDeleteGroupHint,
              danger: true,
              chevron: false,
              onTap: _delete,
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Poll times (board 71)
// -----------------------------------------------------------------------------

class _SchedulePage extends StatefulWidget {
  const _SchedulePage({required this.settings, required this.onSave});

  final GroupSettings settings;
  final Future<bool> Function(GroupSchedule schedule) onSave;

  @override
  State<_SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<_SchedulePage> {
  late GroupSchedule _schedule = widget.settings.schedule;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy || !_schedule.isValid) return;
    setState(() => _busy = true);
    final ok = await widget.onSave(_schedule);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final s = _schedule;
    final settings = widget.settings;
    int minutes(TimeOfDay t) => t.hour * 60 + t.minute;
    TimeOfDay at(int m) => TimeOfDay(hour: (m ~/ 60) % 24, minute: m % 60);
    // Never before opening; the times can be out of order while editing.
    final close = minutes(s.pollClose);
    final nudgeAt = close - settings.voteNudgeMinutes;
    final nudge = at(
      nudgeAt < minutes(s.pollOpen) && minutes(s.pollOpen) <= close
          ? minutes(s.pollOpen)
          : nudgeAt.clamp(0, close),
    );
    final timeline = [
      (s.pollOpen, l10n.settingsTimelineOpen, true),
      (s.menuReminder, l10n.settingsTimelineMenu, false),
      (nudge, l10n.settingsTimelineNudge, false),
      (s.pollClose, l10n.settingsTimelineClose, true),
      (settings.ratingPrompt, l10n.settingsTimelineRate, false),
    ];

    return SettingsScaffold(
      title: l10n.settingsPollTimesRow,
      subtitle: settings.name,
      footer: PrimaryCtaButton(
        label: l10n.settingsSave,
        busy: _busy,
        dimmed: !s.isValid,
        onPressed: _save,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScheduleEditor(
            schedule: s,
            enabled: !_busy,
            onChanged: (next) => setState(() => _schedule = next),
          ),
          const SizedBox(height: 24),
          _SectionTitle(l10n.settingsTimelineHeading),
          const SizedBox(height: 12),
          for (var i = 0; i < timeline.length; i++)
            _TimelineEntry(
              time: _hhmm(timeline[i].$1),
              text: timeline[i].$2,
              strong: timeline[i].$3,
              last: i == timeline.length - 1,
            ),
          const SizedBox(height: 16),
          Text(
            l10n.settingsScheduleFootnote(settings.timezone),
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.time,
    required this.text,
    required this.strong,
    required this.last,
  });

  final String time;
  final String text;
  final bool strong;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(width: 8),
          SizedBox(
            width: 12,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: strong ? c.accent : c.border2,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last ? Colors.transparent : c.border,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(
                      time,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        color: c.ink2,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Office location (reuses the onboarding step, board 29)
// -----------------------------------------------------------------------------

class _OfficePage extends StatefulWidget {
  const _OfficePage({
    required this.settings,
    required this.label,
    required this.repository,
    required this.onSave,
    this.tileProvider,
  });

  final GroupSettings settings;
  final String? label;
  final GroupRepository repository;
  final Future<bool> Function(OfficePick pick) onSave;
  final TileProvider? tileProvider;

  @override
  State<_OfficePage> createState() => _OfficePageState();
}

class _OfficePageState extends State<_OfficePage> {
  late OfficePick? _pick = widget.settings.office == null
      ? null
      : (point: widget.settings.office!, label: widget.label);
  bool _busy = false;

  Future<void> _save() async {
    final pick = _pick;
    if (_busy) return;
    if (pick == null) {
      showMessage(context, AppLocalizations.of(context).locationNoPinHint);
      return;
    }
    setState(() => _busy = true);
    final ok = await widget.onSave(pick);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsScaffold(
      title: l10n.settingsOfficeRow,
      subtitle: widget.settings.name,
      footer: PrimaryCtaButton(
        label: l10n.settingsSave,
        busy: _busy,
        dimmed: _pick == null,
        onPressed: _save,
      ),
      body: OfficeLocationStep(
        repository: widget.repository,
        eyebrow: widget.settings.name,
        initial: _pick,
        autoLocate: false,
        enabled: !_busy,
        tileProvider: widget.tileProvider,
        onChanged: (pick) => setState(() => _pick = pick),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Rename
// -----------------------------------------------------------------------------

/// A one-field sheet (a name, a note). Pops the trimmed text; with
/// [optional] an empty answer pops "".
class TextEntrySheet extends StatefulWidget {
  const TextEntrySheet({
    super.key,
    required this.label,
    required this.hint,
    required this.maxLength,
    this.initial = '',
    this.optional = false,
  });

  final String label;
  final String hint;
  final int maxLength;
  final String initial;
  final bool optional;

  @override
  State<TextEntrySheet> createState() => _TextEntrySheetState();
}

class _TextEntrySheetState extends State<TextEntrySheet> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty && !widget.optional) {
      setState(() => _error = AppLocalizations.of(context).fieldRequired);
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            FieldLabel(widget.label),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: widget.maxLength,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: widget.hint,
                errorText: _error,
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),
            PrimaryCtaButton(label: l10n.settingsSave, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Shared settings building blocks
// -----------------------------------------------------------------------------

/// Settings page layout: back button with a centered title and subtitle, a
/// scrolling body, and an optional footer pinned above the keyboard.
class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.body,
    this.footer,
  });

  final String title;
  final String subtitle;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final footer = this.footer;
    return Scaffold(
      backgroundColor: c.bg,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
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
                  Expanded(
                    child: Column(
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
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
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
                    child: body,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: footer == null
          ? null
          : Padding(
              padding: EdgeInsets.only(bottom: keyboard),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: SafeArea(
                  top: false,
                  bottom: keyboard == 0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: footer,
                  ),
                ),
              ),
            ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.danger = false});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          color: danger ? c.veto : c.ink3,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.88,
        ),
      ),
    );
  }
}

/// A titled card of rows with dividers between them.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    required this.rows,
    this.danger = false,
  });

  final String title;
  final List<Widget> rows;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(title, danger: danger),
        const SizedBox(height: 8),
        Material(
          color: c.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: c.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A tappable settings row: label (and hint), value, chevron.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    required this.onTap,
    this.value,
    this.hint,
    this.chevron = true,
    this.danger = false,
  });

  final String label;
  final VoidCallback onTap;
  final String? value;
  final String? hint;
  final bool chevron;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: danger ? c.veto : c.ink,
                        fontSize: 16,
                        fontWeight: danger ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    if (hint != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        hint!,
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
              if (value != null && value!.isNotEmpty) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: c.ink3,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              if (chevron) ...[
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 20, color: c.ink3),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(Icons.cloud_off, color: c.ink3, size: 32),
          const SizedBox(height: 12),
          Text(
            l10n.settingsLoadFailed,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink2,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
