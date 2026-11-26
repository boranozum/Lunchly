import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:async';

import '../../core/app_locale.dart';
import '../../core/brand.dart';
import '../../core/crash_reporting.dart';
import '../../core/push_notifications.dart';
import '../../core/dev_accounts.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../group/profile_setup_screen.dart';
import '../group/group_setup_flow.dart';
import '../history/history_repository.dart';
import '../home/home_screen.dart';
import '../rating/rating_repository.dart';
import '../whats_new/release_notes.dart';
import '../menu/menu_repository.dart';
import '../places/places_repository.dart';
import '../poll/poll_repository.dart';
import 'dev_account_switcher.dart';
import 'sign_in_screen.dart';

/// Routes: sign-in → profile setup → create/join a group → active group's home.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    final dev = DevAccounts.instance; // debug builds only
    return ListenableBuilder(
      listenable: dev ?? const AlwaysStoppedAnimation<void>(null),
      builder: (context, _) => StreamBuilder<AuthState>(
        stream: auth.onAuthStateChange,
        builder: (context, _) {
          final session = auth.currentSession;
          if (session == null || (dev?.isAdding ?? false)) {
            // Someone signing in is new here (or reinstalled): no changelog
            // for builds they never had.
            unawaited(ReleaseNotesService.instance.markAllSeen());
            return const DevSignInOverlay(child: SignInScreen());
          }
          // Keyed by user so switching accounts reloads everything.
          return _UserGate(key: ValueKey(session.user.id));
        },
      ),
    );
  }
}

class _UserData {
  const _UserData(this.profile, this.memberships, this.activeGroupId);

  final Profile? profile;
  final List<Membership> memberships;
  final String? activeGroupId;
}

class _UserGate extends StatefulWidget {
  const _UserGate({super.key});

  @override
  State<_UserGate> createState() => _UserGateState();
}

class _UserGateState extends State<_UserGate> {
  final _repo = GroupRepository(Supabase.instance.client);
  final _polls = PollRepository(Supabase.instance.client);
  final _places = PlacesRepository(Supabase.instance.client);
  final _menus = MenuRepository(Supabase.instance.client);
  final _history = HistoryRepository(Supabase.instance.client);
  final _ratings = RatingRepository(Supabase.instance.client);
  late Future<_UserData> _data = _load();
  StreamSubscription<String>? _opened;

  @override
  void initState() {
    super.initState();
    // A tapped notification opens its group.
    _opened = PushNotifications.instance.openedGroup.listen(_openGroup);
  }

  @override
  void dispose() {
    _opened?.cancel();
    super.dispose();
  }

  Future<_UserData> _load() async {
    try {
      final profile = await _repo.fetchMyProfile();
      if (profile == null) return const _UserData(null, [], null);
      appLocale.value = Locale(profile.locale);
      final memberships = await _repo.fetchMyGroups();
      var saved = await _repo.loadActiveGroupId();
      if (memberships.isNotEmpty) {
        unawaited(
          PushNotifications.instance.register(Supabase.instance.client),
        );
        final launch = PushNotifications.instance.takeLaunchGroupId();
        if (launch != null && memberships.any((m) => m.group.id == launch)) {
          await _repo.saveActiveGroupId(launch);
          saved = launch;
        }
      }
      return _UserData(profile, memberships, saved);
    } catch (e, st) {
      // The error screen in build() shows it; nothing else opens without it.
      if (isUnexpectedError(e)) CrashReporting.recordError(e, st);
      rethrow;
    }
  }

  Future<void> _openGroup(String groupId) async {
    final data = await _data;
    for (final m in data.memberships) {
      if (m.group.id == groupId) {
        if (data.activeGroupId != groupId && mounted) await _select(m.group);
        return;
      }
    }
  }

  bool _takeReopenGroupSheet() {
    final reopen = _reopenGroupSheet;
    _reopenGroupSheet = false;
    return reopen;
  }

  // Block body: setState must not return the Future that _load() produces.
  void _reload() => setState(() {
    _data = _load();
  });

  /// Set when the user switched groups inside the group sheet, so the new
  /// home screen reopens it. Read once, by the next home screen.
  bool _reopenGroupSheet = false;

  void _switchInSheet(Group group) {
    _reopenGroupSheet = true;
    _select(group);
  }

  Future<void> _select(Group group) async {
    await _repo.saveActiveGroupId(group.id);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_UserData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          // Same spot and size as the launch screen's bowl.
          return const Scaffold(body: Center(child: LunchlyLoader()));
        }
        if (snapshot.hasError) {
          final l10n = AppLocalizations.of(context);
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(errorMessage(l10n, snapshot.error!)),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _reload, child: Text(l10n.retry)),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data!;
        final profile = data.profile;
        if (profile == null) {
          return ProfileSetupScreen(repository: _repo, onSaved: _reload);
        }
        if (data.memberships.isEmpty) {
          return GroupSetupFlow(
            displayName: profile.displayName,
            repository: _repo,
            onDone: _select,
          );
        }

        // Saved group if still a member, otherwise the first one.
        final active = data.memberships.firstWhere(
          (m) => m.group.id == data.activeGroupId,
          orElse: () => data.memberships.first,
        );
        return HomeScreen(
          key: ValueKey(active.group.id),
          profile: profile,
          memberships: data.memberships,
          active: active,
          repository: _repo,
          pollRepository: _polls,
          placesRepository: _places,
          menuRepository: _menus,
          historyRepository: _history,
          ratingRepository: _ratings,
          onGroupSelected: _select,
          onGroupSwitchedInSheet: _switchInSheet,
          openGroupSheet: _takeReopenGroupSheet(),
          onGroupsChanged: _reload,
          releaseNotes: ReleaseNotesService.instance,
        );
      },
    );
  }
}
