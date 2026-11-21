import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/dev_accounts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Session _session(String id, String token) => Session(
  accessToken: 'access-$id',
  refreshToken: token,
  tokenType: 'bearer',
  user: User(
    id: id,
    email: '$id@test.dev',
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-11-21T00:00:00Z',
  ),
);

/// Plays the auth client: refresh tokens map to the session they give.
class _FakeAuth {
  final events = StreamController<AuthState>.broadcast(sync: true);
  final valid = <String, Session>{};
  Session? current;

  void signIn(Session s) {
    current = s;
    events.add(AuthState(AuthChangeEvent.signedIn, s));
  }

  void signOut() {
    current = null;
    events.add(const AuthState(AuthChangeEvent.signedOut, null));
  }

  Future<void> setSession(String token) async {
    final s = valid[token];
    if (s == null) {
      // Like gotrue: a dead token drops the current session too.
      signOut();
      throw const AuthApiException('Invalid Refresh Token');
    }
    current = s;
    events.add(AuthState(AuthChangeEvent.tokenRefreshed, s));
  }
}

Future<DevAccounts> _store(_FakeAuth auth) async => DevAccounts(
  prefs: await SharedPreferences.getInstance(),
  storageKey: 'dev_accounts:test',
  authStates: auth.events.stream,
  currentSession: () => auth.current,
  setSession: auth.setSession,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('remembers each account that signs in, and persists them', () async {
    final auth = _FakeAuth();
    final store = await _store(auth);
    auth.signIn(_session('a', 'ta1'));
    auth.signIn(_session('b', 'tb1'));

    expect(store.accounts.map((a) => a.email), ['a@test.dev', 'b@test.dev']);
    expect(store.currentUserId, 'b');

    final reloaded = await _store(_FakeAuth());
    expect(reloaded.accounts.map((a) => a.refreshToken), ['ta1', 'tb1']);
  });

  test('switching uses the saved token and keeps the rotated one', () async {
    final auth = _FakeAuth();
    final store = await _store(auth);
    auth.signIn(_session('a', 'ta1'));
    auth.signIn(_session('b', 'tb1'));
    auth.valid['ta1'] = _session('a', 'ta2');

    await store.switchTo('a');

    expect(auth.current!.user.id, 'a');
    expect(store.currentUserId, 'a');
    expect(
      store.accounts.firstWhere((x) => x.userId == 'a').refreshToken,
      'ta2',
    );
    expect(store.accounts, hasLength(2));
  });

  test('a real sign-out forgets only that account', () async {
    final auth = _FakeAuth();
    final store = await _store(auth);
    auth.signIn(_session('a', 'ta1'));
    auth.signIn(_session('b', 'tb1'));

    auth.signOut();

    expect(store.accounts.map((a) => a.userId), ['a']);
    expect(store.currentUserId, isNull);
  });

  test('a dead token is forgotten and the previous account restored', () async {
    final auth = _FakeAuth();
    final store = await _store(auth);
    auth.signIn(_session('a', 'ta1'));
    auth.signIn(_session('b', 'tb1'));
    auth.valid['tb1'] = _session('b', 'tb2');

    await expectLater(store.switchTo('a'), throwsA(isA<AuthException>()));

    expect(auth.current!.user.id, 'b');
    expect(store.currentUserId, 'b');
    expect(store.accounts.map((a) => a.userId), ['b']);
    expect(store.isSwitching, isFalse);
  });

  test('signing in while adding ends adding', () async {
    final auth = _FakeAuth();
    final store = await _store(auth);
    auth.signIn(_session('a', 'ta1'));
    store.startAdding();
    expect(store.isAdding, isTrue);

    auth.signIn(_session('b', 'tb1'));

    expect(store.isAdding, isFalse);
  });
}
