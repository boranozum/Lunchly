import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/settings/members_screen.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _group = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');

GroupMember _member(String id, String name, {bool admin = false}) =>
    GroupMember(
      profile: Profile(
        id: id,
        displayName: name,
        locale: 'tr',
        avatarColor: 'terracotta',
      ),
      role: admin ? 'admin' : 'member',
      joinedAt: DateTime(2026, 11, 2),
    );

class _FakeRepo extends GroupRepository {
  _FakeRepo()
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  List<GroupMember> members = [
    _member('u1', 'Boran', admin: true),
    _member('u2', 'Ayşe'),
    _member('u3', 'Mehmet'),
  ];
  final roles = <(String, String)>[];
  final removed = <String>[];
  int regenerated = 0;

  @override
  String get myId => 'u1';

  @override
  Future<List<GroupMember>> fetchMembers(String groupId) async => members;

  @override
  Future<void> setMemberRole(String groupId, String userId, String role) async {
    roles.add((userId, role));
    members = [
      for (final m in members)
        m.profile.id == userId
            ? GroupMember(profile: m.profile, role: role, joinedAt: m.joinedAt)
            : m,
    ];
  }

  @override
  Future<void> removeMember(String groupId, String userId) async {
    removed.add(userId);
    members = [
      for (final m in members)
        if (m.profile.id != userId) m,
    ];
  }

  @override
  Future<String> regenerateInviteCode(String groupId) async {
    regenerated++;
    return 'NEWCODE123';
  }
}

Future<(_FakeRepo, List<int>)> _pump(
  WidgetTester tester, {
  bool isAdmin = true,
}) async {
  tester.view.physicalSize =
      const Size(390, 844) * tester.view.devicePixelRatio;
  addTearDown(tester.view.reset);
  final repo = _FakeRepo();
  final changes = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      locale: const Locale('tr'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MembersScreen(
        group: _group,
        isAdmin: isAdmin,
        repository: repo,
        onChanged: () => changes.add(1),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (repo, changes);
}

void main() {
  testWidgets('lists members with the invite code', (tester) async {
    await _pump(tester);
    expect(find.text('K7XP4 MNZ3Q'), findsOneWidget);
    expect(find.text('3 ÜYE · 1 YÖNETİCİ'), findsOneWidget);
    expect(find.text('Boran (sen)'), findsOneWidget);
    expect(find.text('Ayşe'), findsOneWidget);
    expect(find.text('Yönetici'), findsOneWidget);
    expect(find.text('Davet kodunu yenile'), findsOneWidget);
  });

  testWidgets('an admin makes someone admin', (tester) async {
    final (repo, changes) = await _pump(tester);
    await tester.tap(find.text('Ayşe'));
    await tester.pumpAndSettle();
    expect(find.text('Gruptan çıkar'), findsOneWidget);

    await tester.tap(find.text('Yönetici yap'));
    await tester.pumpAndSettle();
    expect(repo.roles, [('u2', 'admin')]);
    expect(changes, hasLength(1));
    expect(find.text('Ayşe artık yönetici.'), findsOneWidget);
    expect(find.text('3 ÜYE · 2 YÖNETİCİ'), findsOneWidget);
  });

  testWidgets('removing asks first', (tester) async {
    final (repo, _) = await _pump(tester);
    await tester.tap(find.text('Mehmet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gruptan çıkar'));
    await tester.pumpAndSettle();
    expect(find.text('Mehmet gruptan çıkarılsın mı?'), findsOneWidget);

    await tester.tap(find.text('Çıkar'));
    await tester.pumpAndSettle();
    expect(repo.removed, ['u3']);
    expect(find.text('Mehmet'), findsNothing);
    expect(find.text('Mehmet gruptan çıkarıldı.'), findsOneWidget);
  });

  testWidgets('you can\'t open your own row', (tester) async {
    final (repo, _) = await _pump(tester);
    await tester.tap(find.text('Boran (sen)'));
    await tester.pumpAndSettle();
    expect(find.text('Gruptan çıkar'), findsNothing);
    expect(find.textContaining('Kendi rolünü burada'), findsOneWidget);
    expect(repo.roles, isEmpty);
  });

  testWidgets('a new invite code replaces the old one', (tester) async {
    final (repo, changes) = await _pump(tester);
    await tester.tap(find.text('Davet kodunu yenile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yenile'));
    await tester.pumpAndSettle();
    expect(repo.regenerated, 1);
    expect(find.text('NEWCO DE123'), findsOneWidget);
    expect(changes, hasLength(1));
  });

  testWidgets('members see the list but no admin actions', (tester) async {
    final (repo, _) = await _pump(tester, isAdmin: false);
    expect(find.text('Davet kodunu yenile'), findsNothing);
    await tester.tap(find.text('Ayşe'));
    await tester.pumpAndSettle();
    expect(find.text('Gruptan çıkar'), findsNothing);
    expect(repo.roles, isEmpty);
  });

  testWidgets('members get no role hint on their own row', (tester) async {
    await _pump(tester, isAdmin: false);
    await tester.tap(find.text('Boran (sen)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kendi rolünü burada'), findsNothing);
  });
}
