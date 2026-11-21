import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// An account that has signed in on this device, with its latest refresh
/// token.
@immutable
class DevAccount {
  const DevAccount({
    required this.userId,
    required this.email,
    required this.refreshToken,
  });

  factory DevAccount.fromJson(Map<String, dynamic> json) => DevAccount(
    userId: json['user_id'] as String,
    email: json['email'] as String,
    refreshToken: json['refresh_token'] as String,
  );

  final String userId;
  final String email;
  final String refreshToken;

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'email': email,
    'refresh_token': refreshToken,
  };
}

/// Debug builds only: lets one device switch between test accounts
/// without asking for a new email code each time.
///
/// Every session the app gets is remembered by its refresh token. Switching
/// calls `setSession` with the saved token, which leaves the other accounts'
/// sessions valid on the server. Only a real sign-out (which revokes the
/// session) or a dead token forgets an account. Accounts are stored per
/// Supabase URL, so local and hosted accounts don't mix.
///
/// Refresh tokens are full credentials. That's why this exists only when
/// [kDebugMode] is true; [instance] is always null in release builds.
class DevAccounts extends ChangeNotifier {
  DevAccounts({
    required this._prefs,
    required String storageKey,
    required Stream<AuthState> authStates,
    required Session? Function() currentSession,
    required this._setSession,
  }) : _key = storageKey,
       _currentSession = currentSession {
    _load();
    final session = currentSession();
    if (session != null) _remember(session);
    _sub = authStates.listen(_onAuthState);
  }

  static DevAccounts? instance;

  /// Starts remembering accounts. Does nothing outside debug builds.
  static Future<void> init(String supabaseUrl) async {
    if (!kDebugMode) return;
    final auth = Supabase.instance.client.auth;
    instance = DevAccounts(
      prefs: await SharedPreferences.getInstance(),
      storageKey: 'dev_accounts:$supabaseUrl',
      authStates: auth.onAuthStateChange,
      currentSession: () => auth.currentSession,
      setSession: (token) => auth.setSession(token),
    );
  }

  final SharedPreferences _prefs;
  final String _key;
  final Session? Function() _currentSession;
  final Future<void> Function(String refreshToken) _setSession;
  late final StreamSubscription<AuthState> _sub;

  final _accounts = <String, DevAccount>{};
  String? _currentUserId;
  bool _switching = false;
  bool _adding = false;

  /// Saved accounts, sorted by email.
  List<DevAccount> get accounts =>
      _accounts.values.toList()..sort((a, b) => a.email.compareTo(b.email));

  String? get currentUserId => _currentUserId;

  bool get isSwitching => _switching;

  /// True while the sign-in screen is shown to add another account on top
  /// of a signed-in one.
  bool get isAdding => _adding;

  void startAdding() {
    _adding = true;
    notifyListeners();
  }

  void cancelAdding() {
    _adding = false;
    notifyListeners();
  }

  /// Switches to [userId]'s saved session. If its token no longer works
  /// (the user was deleted or the session revoked), the account is forgotten,
  /// the previous account is restored, and the error is rethrown.
  Future<void> switchTo(String userId) async {
    final target = _accounts[userId];
    if (target == null || _switching || userId == _currentUserId) return;
    final previous = _currentUserId == null ? null : _accounts[_currentUserId!];
    _switching = true;
    _adding = false;
    notifyListeners();
    try {
      await _setSession(target.refreshToken);
    } catch (_) {
      _accounts.remove(userId);
      await _save();
      // A failed refresh signs out the current session locally. Its token
      // is still valid on the server, so take it back.
      if (previous != null && _currentSession() == null) {
        try {
          await _setSession(previous.refreshToken);
        } catch (_) {
          _accounts.remove(previous.userId);
          await _save();
        }
      }
      rethrow;
    } finally {
      _switching = false;
      notifyListeners();
    }
  }

  /// Forgets a saved account without touching its session.
  Future<void> forget(String userId) async {
    if (_accounts.remove(userId) == null) return;
    await _save();
    notifyListeners();
  }

  void _onAuthState(AuthState state) {
    final session = state.session;
    if (session != null) {
      if (state.event == AuthChangeEvent.signedIn) _adding = false;
      _remember(session);
      notifyListeners();
    } else if (state.event == AuthChangeEvent.signedOut && !_switching) {
      // A real sign-out revokes the session, so its saved token is dead.
      final id = _currentUserId;
      _currentUserId = null;
      if (id != null && _accounts.remove(id) != null) unawaited(_save());
      notifyListeners();
    }
  }

  void _remember(Session session) {
    _currentUserId = session.user.id;
    final token = session.refreshToken;
    if (token == null || token.isEmpty) return;
    _accounts[session.user.id] = DevAccount(
      userId: session.user.id,
      email: session.user.email ?? session.user.id,
      refreshToken: token,
    );
    unawaited(_save());
  }

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      for (final item in jsonDecode(raw) as List) {
        final account = DevAccount.fromJson(item as Map<String, dynamic>);
        _accounts[account.userId] = account;
      }
    } catch (_) {
      // Corrupt or old format: start over.
    }
  }

  Future<void> _save() => _prefs.setString(
    _key,
    jsonEncode([for (final a in _accounts.values) a.toJson()]),
  );

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
