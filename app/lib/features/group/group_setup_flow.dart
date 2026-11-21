import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_permissions.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'group_repository.dart';
import 'office_location_step.dart';
import 'schedule_editor.dart';

enum GroupSetupStep {
  choice,
  join,
  createName,
  createLocation,
  createSchedule,
  created,
  notify,
}

/// Join a group with an invite code or create one (design boards 25–32).
///
/// Creating asks for a name (28), the office location (29) and the poll
/// schedule (30). It ends on "group ready" (31) to share the invite code. During
/// onboarding it then asks for notifications (32), unless that was already
/// decided. During onboarding it starts at the choice step and shows
/// progress 3/3.
/// From the group switcher it is pushed as a route starting at [initialStep],
/// and pops with the joined/created [Group].
class GroupSetupFlow extends StatefulWidget {
  const GroupSetupFlow({
    super.key,
    required this.repository,
    required this.onDone,
    this.displayName,
    this.initialStep = GroupSetupStep.choice,
    this.onboarding = true,
    this.mapTileProvider,
  });

  final GroupRepository repository;
  final ValueChanged<Group> onDone;
  final String? displayName;
  final GroupSetupStep initialStep;
  final bool onboarding;

  /// Overrides the office map's network tiles (tests).
  final TileProvider? mapTileProvider;

  /// Opens the join or create step from inside the app.
  static Future<Group?> push(
    BuildContext context,
    GroupRepository repository,
    GroupSetupStep step,
  ) {
    return Navigator.of(context).push<Group>(
      MaterialPageRoute(
        builder: (routeContext) => GroupSetupFlow(
          repository: repository,
          initialStep: step,
          onboarding: false,
          onDone: (group) => Navigator.of(routeContext).pop(group),
        ),
      ),
    );
  }

  @override
  State<GroupSetupFlow> createState() => _GroupSetupFlowState();
}

class _GroupSetupFlowState extends State<GroupSetupFlow>
    with SingleTickerProviderStateMixin {
  static const _codeLength = 10;
  static const _maxGroupName = 40;

  /// Steps of "new group" shown in the eyebrow (name, location, schedule).
  static const _createSteps = 3;

  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  late GroupSetupStep _step = widget.initialStep;
  bool _busy = false;
  bool _codeError = false;
  bool _nameTried = false;
  bool _copied = false;
  GroupSchedule _schedule = const GroupSchedule();

  /// The office pin. There is no default: it stays null until the user's
  /// location, a search result or a tap on the map sets it.
  OfficePick? _office;

  /// Location permission is asked once, the first time step 29 opens.
  bool _locationAsked = false;

  /// The joined or created group, once there is one.
  Group? _group;

  String get _code => _codeController.text.replaceAll(' ', '');
  String get _groupName => _nameController.text.trim();

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _shake.dispose();
    super.dispose();
  }

  bool get _canGoBack =>
      const {
        GroupSetupStep.join,
        GroupSetupStep.createName,
        GroupSetupStep.createLocation,
        GroupSetupStep.createSchedule,
      }.contains(_step) &&
      (widget.onboarding || _step != widget.initialStep);

  /// After the group exists there is no going back, only forward.
  bool get _committed =>
      _step == GroupSetupStep.created || _step == GroupSetupStep.notify;

  void _goTo(GroupSetupStep step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _codeError = false;
      _nameTried = false;
    });
  }

  void _back() {
    if (_canGoBack) {
      _goTo(switch (_step) {
        GroupSetupStep.createSchedule => GroupSetupStep.createLocation,
        GroupSetupStep.createLocation => GroupSetupStep.createName,
        _ => GroupSetupStep.choice,
      });
    } else if (!widget.onboarding) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _join() async {
    if (_busy || _code.length != _codeLength) return;
    setState(() => _busy = true);
    try {
      final group = await widget.repository.joinGroup(_code);
      _group = group;
      if (!mounted) return;
      showMessage(
        context,
        AppLocalizations.of(context).joinedGroup(group.name),
      );
      await _askNotificationsOrFinish();
    } on PostgrestException catch (e, st) {
      if (!mounted) return;
      if (e.message == 'invalid_invite_code') {
        setState(() => _codeError = true);
        if (!MediaQuery.of(context).disableAnimations) _shake.forward(from: 0);
      } else {
        showError(context, e, st);
      }
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final code = InviteCodeFormatter.clean(data?.text ?? '');
    if (!mounted) return;
    if (code.length != _codeLength) {
      showMessage(context, AppLocalizations.of(context).clipboardNoCode);
      return;
    }
    _codeController.value = InviteCodeFormatter.format(code);
    setState(() => _codeError = false);
  }

  void _toLocation() {
    if (_groupName.isEmpty) {
      setState(() => _nameTried = true);
      return;
    }
    _goTo(GroupSetupStep.createLocation);
  }

  void _toSchedule() {
    if (_office == null) {
      showMessage(context, AppLocalizations.of(context).locationNoPinHint);
      return;
    }
    _goTo(GroupSetupStep.createSchedule);
  }

  Future<void> _create() async {
    final office = _office;
    if (_busy || !_schedule.isValid || office == null) return;
    setState(() => _busy = true);
    try {
      _group = await widget.repository.createGroup(
        _groupName,
        schedule: _schedule,
        office: office.point,
      );
      if (mounted) _goTo(GroupSetupStep.created);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _finish() => widget.onDone(_group!);

  /// Shows the notification step during onboarding if the system would still
  /// show its prompt; otherwise the flow is done.
  Future<void> _askNotificationsOrFinish() async {
    var ask = false;
    if (widget.onboarding) {
      try {
        ask = (await AppPermission.notifications.status()).isDenied;
      } catch (_) {
        // No permission plugin (e.g. tests): skip the step.
      }
    }
    if (!mounted) return;
    if (ask) {
      _goTo(GroupSetupStep.notify);
    } else {
      _finish();
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _group!.inviteCode));
    if (!mounted) return;
    setState(() => _copied = true);
    showMessage(context, AppLocalizations.of(context).inviteCodeCopied);
  }

  Future<void> _share(BuildContext buttonContext) async {
    final l10n = AppLocalizations.of(context);
    final group = _group!;
    final box = buttonContext.findRenderObject() as RenderBox?;
    final result = await SharePlus.instance.share(
      ShareParams(
        text: l10n.shareInviteText(group.name, group.inviteCode),
        // iPad anchors the share sheet to the button.
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
    if (result.status == ShareResultStatus.success) {
      await _askNotificationsOrFinish();
    }
  }

  Future<void> _allowNotifications() async {
    setState(() => _busy = true);
    try {
      await AppPermission.notifications.request();
    } catch (_) {
      // Whatever the answer, the flow continues; it can be changed later.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) _finish();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);

    return PopScope(
      canPop: !_canGoBack && !_committed,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        switch (_step) {
          case GroupSetupStep.created:
            _askNotificationsOrFinish(); // same as "I'll share it later"
          case GroupSetupStep.notify:
            _finish(); // same as "Not now"
          default:
            if (_canGoBack) _back();
        }
      },
      child: OnboardingScaffold(
        topBar: _step == GroupSetupStep.created
            ? null
            : OnboardingTopBar(
                stage: widget.onboarding ? 3 : null,
                progressLabel: l10n.onboardingProgressGroup,
                showBack: !_committed && (_canGoBack || !widget.onboarding),
                onBack: _busy ? null : _back,
              ),
        body: switch (_step) {
          GroupSetupStep.choice => _buildChoice(c, l10n),
          GroupSetupStep.join => _buildJoin(c, l10n),
          GroupSetupStep.createName => _buildCreateName(c, l10n),
          GroupSetupStep.createLocation => _buildCreateLocation(l10n),
          GroupSetupStep.createSchedule => _buildCreateSchedule(c, l10n),
          GroupSetupStep.created => _buildCreated(c, l10n),
          GroupSetupStep.notify => _buildNotify(c, l10n),
        },
        footer: switch (_step) {
          GroupSetupStep.choice => QuietTextButton(
            label: l10n.useDifferentEmail,
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
          GroupSetupStep.join => PrimaryCtaButton(
            label: l10n.joinCta,
            busy: _busy,
            dimmed: _code.length != _codeLength,
            onPressed: _join,
          ),
          GroupSetupStep.createName => PrimaryCtaButton(
            label: l10n.continueButton,
            dimmed: _groupName.isEmpty,
            onPressed: _toLocation,
          ),
          GroupSetupStep.createLocation => PrimaryCtaButton(
            label: l10n.locationConfirm,
            dimmed: _office == null,
            onPressed: _toSchedule,
          ),
          GroupSetupStep.createSchedule => PrimaryCtaButton(
            label: l10n.createGroupCta,
            busy: _busy,
            dimmed: !_schedule.isValid,
            onPressed: _create,
          ),
          GroupSetupStep.created => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Builder(
                builder: (buttonContext) => PrimaryCtaButton(
                  label: l10n.shareInviteCode,
                  icon: Icons.ios_share,
                  onPressed: () => _share(buttonContext),
                ),
              ),
              const SizedBox(height: 12),
              QuietTextButton(
                label: l10n.shareLater,
                prominent: true,
                onPressed: _askNotificationsOrFinish,
              ),
            ],
          ),
          GroupSetupStep.notify => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryCtaButton(
                label: l10n.allowNotifications,
                busy: _busy,
                onPressed: _allowNotifications,
              ),
              const SizedBox(height: 12),
              QuietTextButton(
                label: l10n.notNow,
                prominent: true,
                onPressed: _busy ? null : _finish,
              ),
            ],
          ),
        },
      ),
    );
  }

  Widget _buildChoice(LunchlyColors c, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          title: l10n.groupChoiceTitle(widget.displayName ?? ''),
          subtitle: Text(l10n.groupChoiceSubtitle),
        ),
        const SizedBox(height: 24),
        _ChoiceCard(
          label: l10n.joinWithCode,
          icon: Icons.key_outlined,
          highlighted: true,
          onTap: () => _goTo(GroupSetupStep.join),
        ),
        const SizedBox(height: 12),
        _ChoiceCard(
          label: l10n.createNewGroup,
          icon: Icons.add,
          onTap: () => _goTo(GroupSetupStep.createName),
        ),
      ],
    );
  }

  Widget _buildJoin(LunchlyColors c, AppLocalizations l10n) {
    final complete = _code.length == _codeLength;
    final borderColor = _codeError ? c.veto : (complete ? c.accent : c.border2);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: BorderSide(color: color, width: 2),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          title: l10n.joinTitle,
          subtitle: Text(l10n.joinSubtitle),
        ),
        const SizedBox(height: 24),
        FieldLabel(l10n.inviteCodeFieldLabel),
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(
            offset: Offset(math.sin(_shake.value * math.pi * 4) * 6, 0),
            child: child,
          ),
          child: TextField(
            controller: _codeController,
            enabled: !_busy,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            keyboardType: TextInputType.visiblePassword,
            inputFormatters: [InviteCodeFormatter()],
            textAlign: TextAlign.center,
            textInputAction: TextInputAction.go,
            style: TextStyle(
              color: c.ink,
              fontFamily: 'monospace',
              fontFamilyFallback: const ['Menlo', 'Courier'],
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: 3.84,
            ),
            decoration: InputDecoration(
              hintText: '••••• •••••',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 20,
              ),
              enabledBorder: border(borderColor),
              disabledBorder: border(borderColor),
              focusedBorder: border(_codeError ? c.veto : c.accent),
            ),
            onChanged: (_) => setState(() => _codeError = false),
            onSubmitted: (_) => _join(),
          ),
        ),
        if (_codeError) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(Icons.error_outline, size: 16, color: c.veto),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.inviteCodeWrong,
                    style: TextStyle(
                      color: c.veto,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : _paste,
            icon: Icon(Icons.content_paste, size: 16, color: c.accentInk),
            label: Text(l10n.pasteFromClipboard),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: const StadiumBorder(),
              backgroundColor: c.accentSoft,
              foregroundColor: c.accentInk,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCreateName(LunchlyColors c, AppLocalizations l10n) {
    final invalid = _nameTried && _groupName.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          eyebrow: l10n.newGroupStep(1, _createSteps),
          title: l10n.createNameTitle,
          subtitle: Text(l10n.createNameSubtitle),
        ),
        const SizedBox(height: 24),
        FieldLabel(l10n.groupNameLabel),
        const SizedBox(height: 8),
        TextField(
          controller: _nameController,
          enabled: !_busy,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(_maxGroupName)],
          textInputAction: TextInputAction.done,
          style: TextStyle(
            color: c.ink,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: l10n.groupNameHint,
            enabledBorder: invalid
                ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: c.veto, width: 1.5),
                  )
                : null,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _toLocation(),
        ),
        if (invalid) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.fieldRequired,
              style: TextStyle(
                color: c.veto,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCreateLocation(AppLocalizations l10n) {
    final autoLocate = !_locationAsked;
    _locationAsked = true;
    return OfficeLocationStep(
      repository: widget.repository,
      eyebrow: l10n.newGroupStep(2, _createSteps),
      initial: _office,
      autoLocate: autoLocate,
      enabled: !_busy,
      tileProvider: widget.mapTileProvider,
      onChanged: (pick) => setState(() => _office = pick),
    );
  }

  Widget _buildCreateSchedule(LunchlyColors c, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          eyebrow: l10n.newGroupStep(3, _createSteps),
          title: l10n.scheduleTitle,
          subtitle: Text(l10n.scheduleSubtitle),
        ),
        const SizedBox(height: 24),
        ScheduleEditor(
          schedule: _schedule,
          enabled: !_busy,
          onChanged: (s) => setState(() => _schedule = s),
        ),
      ],
    );
  }
}

extension on _GroupSetupFlowState {
  Widget _buildCreated(LunchlyColors c, AppLocalizations l10n) {
    final group = _group!;
    final code = group.inviteCode;
    final shownCode = code.length > 5
        ? '${code.substring(0, 5)} ${code.substring(5)}'
        : code;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 48),
        const Center(child: _SuccessBadge()),
        const SizedBox(height: 24),
        Text(
          l10n.groupReadyEyebrow,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.accentInk,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            group.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink,
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.64,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.groupReadyBody(_formatTime(group.pollOpen)),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.ink2,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.border),
            boxShadow: c.shadows,
          ),
          child: Column(
            children: [
              Text(
                l10n.inviteCodeCaption,
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.88,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                shownCode,
                semanticsLabel: code.split('').join(' '),
                style: TextStyle(
                  color: c.ink,
                  fontFamily: 'monospace',
                  fontFamilyFallback: const ['Menlo', 'Courier'],
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.56,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _copy,
                icon: Icon(_copied ? Icons.check : Icons.copy, size: 16),
                label: Text(_copied ? l10n.copied : l10n.copyCode),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: const StadiumBorder(),
                  backgroundColor: c.surface,
                  foregroundColor: c.ink,
                  side: BorderSide(color: c.border),
                  textStyle: const TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.groupReadyAdminNote,
                textAlign: TextAlign.center,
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
    );
  }

  Widget _buildNotify(LunchlyColors c, AppLocalizations l10n) {
    final samples = [
      ('10:30', l10n.notifySamplePollTitle, l10n.notifySamplePollBody),
      ('10:45', l10n.notifySampleMenuTitle, l10n.notifySampleMenuBody),
      ('11:35', l10n.notifySampleNudgeTitle, l10n.notifySampleNudgeBody),
      ('11:45', l10n.notifySampleResultTitle, l10n.notifySampleResultBody),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          title: l10n.notifyTitle,
          subtitle: Text(l10n.notifyBody),
        ),
        const SizedBox(height: 24),
        Semantics(
          label: l10n.notifySamplesLabel,
          container: true,
          child: Column(
            children: [
              for (final (time, title, body) in samples) ...[
                _SampleNotification(time: time, title: title, body: body),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Check mark that pops in, with a soft glow and two twinkling sparkles.
class _SuccessBadge extends StatefulWidget {
  const _SuccessBadge();

  @override
  State<_SuccessBadge> createState() => _SuccessBadgeState();
}

class _SuccessBadgeState extends State<_SuccessBadge>
    with TickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final _spark = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _pop.value = 1;
      _spark.stop();
    } else {
      if (_pop.value == 0) _pop.forward();
      if (!_spark.isAnimating) _spark.repeat();
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _spark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    // Overshoots to 1.08 then settles, like the design's pop.
    final scale = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.6, end: 1.08), weight: 60),
      TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0), weight: 40),
    ]).animate(CurvedAnimation(parent: _pop, curve: Curves.easeOut));

    Widget sparkle(double size, Color color, double phase) => AnimatedBuilder(
      animation: _spark,
      builder: (context, child) {
        final t = (math.sin((_spark.value + phase) * 2 * math.pi) + 1) / 2;
        return Opacity(
          opacity: 0.2 + 0.8 * t,
          child: Transform.scale(scale: 0.8 + 0.3 * t, child: child),
        );
      },
      child: Icon(Icons.auto_awesome, size: size, color: color),
    );

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 120,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: c.accent.withValues(alpha: 0.16),
                      blurRadius: 64,
                      spreadRadius: 24,
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FadeTransition(
                  opacity: _pop,
                  child: ScaleTransition(
                    scale: scale,
                    child: Container(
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
                      child: Icon(Icons.check, size: 48, color: c.onAccent),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(right: -8, top: 0, child: sparkle(24, c.gold, 0)),
            Positioned(left: -8, bottom: 16, child: sparkle(16, c.accent, 0.5)),
          ],
        ),
      ),
    );
  }
}

class _SampleNotification extends StatelessWidget {
  const _SampleNotification({
    required this.time,
    required this.title,
    required this.body,
  });

  final String time;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
        boxShadow: c.shadows,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.restaurant, size: 20, color: c.onAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      time,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    color: c.ink2,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final radius = BorderRadius.circular(24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: highlighted ? c.accentShadows : c.shadows,
      ),
      child: Material(
        color: highlighted ? c.accentSoft : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: highlighted
              ? BorderSide(color: c.accent, width: 2)
              : BorderSide(color: c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: highlighted ? c.accent : c.surface2,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 24,
                    color: highlighted ? c.onAccent : c.ink,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: highlighted ? c.accentInk : c.ink3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps only invite-code characters (the backend's alphabet has no 0/O/1/I/L),
/// upper-cases them, caps at 10, and shows them as `XXXXX XXXXX`.
class InviteCodeFormatter extends TextInputFormatter {
  static final _notAllowed = RegExp(r'[^ABCDEFGHJKMNPQRSTUVWXYZ2-9]');

  static String clean(String input) {
    final code = input.toUpperCase().replaceAll(_notAllowed, '');
    return code.length > 10 ? code.substring(0, 10) : code;
  }

  static TextEditingValue format(String code) {
    final text = code.length > 5
        ? '${code.substring(0, 5)} ${code.substring(5)}'
        : code;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => format(clean(newValue.text));
}

/// 24-hour "HH:mm", as everywhere in the app.
String _formatTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
