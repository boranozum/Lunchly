import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/core/error_messages.dart';
import 'package:lunchly/core/theme.dart';
import 'package:lunchly/features/group/group_repository.dart';
import 'package:lunchly/features/home/profile_sheet.dart';
import 'package:lunchly/l10n/app_localizations.dart';
import 'package:lunchly/l10n/app_localizations_tr.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _me = Profile(
  id: 'u1',
  displayName: 'Boran',
  locale: 'tr',
  avatarColor: 'terracotta',
);

const _office = Group(id: 'g1', name: 'Kızılay Ofis', inviteCode: 'K7XP4MNZ3Q');
const _home = Group(id: 'g2', name: 'Ev', inviteCode: 'EVEVEVEVEV');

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

  /// Answers to checkAccountDeletion, in order; the last one repeats.
  List<AccountDeletionCheck> checks = [
    const AccountDeletionCheck(handOver: [], deleted: []),
  ];
  int checkCalls = 0;

  /// What deleteMyAccount throws, or null to succeed.
  Object? deleteError;
  int deleteCalls = 0;

  final handedOver = <(String, String)>[];

  @override
  String get myId => 'u1';

  @override
  Future<AccountDeletionCheck> checkAccountDeletion() async {
    final i = checkCalls < checks.length ? checkCalls : checks.length - 1;
    checkCalls++;
    return checks[i];
  }

  @override
  Future<void> deleteMyAccount() async {
    deleteCalls++;
    final e = deleteError;
    if (e != null) throw e;
  }

  @override
  Future<List<GroupMember>> fetchMembers(String groupId) async => [
    _member('u1', 'Boran', admin: true),
    _member('u2', 'Ayşe'),
  ];

  @override
  Future<void> handOverAndLeave(String groupId, String heirId) async {
    handedOver.add((groupId, heirId));
  }
}

/// Opens the profile sheet from a button; returns how often the app signed
/// out after a deletion.
Future<List<int>> _pump(WidgetTester tester, _FakeRepo repo) async {
  final signedOut = [0];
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
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => ProfileSheet.show(
                context,
                profile: _me,
                repository: repo,
                onAccountDeleted: () async => signedOut[0]++,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return signedOut;
}

Future<void> _tapDeleteRow(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Hesabı sil'));
  await tester.tap(find.text('Hesabı sil'));
  await tester.pumpAndSettle();
}

Finder get _confirmButton =>
    find.widgetWithText(FilledButton, 'Hesabımı kalıcı olarak sil');

Future<void> _typeAndConfirm(WidgetTester tester, String word) async {
  await tester.enterText(find.byType(TextField), word);
  await tester.pump();
  await tester.ensureVisible(_confirmButton);
  await tester.tap(_confirmButton);
  await tester.pumpAndSettle();
}

void main() {
  setUp(
    () => PackageInfo.setMockInitialValues(
      appName: 'Lunchly',
      packageName: 'com.boranozum.lunchly',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    ),
  );

  testWidgets('the row sits under sign out, with its hint', (tester) async {
    await _pump(tester, _FakeRepo());

    expect(find.text('Hesabı sil'), findsOneWidget);
    expect(find.text('Profilin ve oyların silinir'), findsOneWidget);
    final signOutY = tester.getCenter(find.text('Çıkış yap')).dy;
    final deleteY = tester.getCenter(find.text('Hesabı sil')).dy;
    expect(deleteY, greaterThan(signOutY));
  });

  testWidgets('confirming deletes the account and signs out', (tester) async {
    final repo = _FakeRepo()
      ..checks = [
        const AccountDeletionCheck(
          handOver: [],
          deleted: [Membership(group: _home, role: 'admin')],
        ),
      ];
    final signedOut = await _pump(tester, repo);

    await _tapDeleteRow(tester);
    expect(find.text('Hesabın silinsin mi?'), findsOneWidget);
    expect(find.text('Yalnız olduğun gruplar da silinir: Ev'), findsOneWidget);

    // Nothing happens until the word is typed.
    await tester.ensureVisible(_confirmButton);
    expect(tester.widget<FilledButton>(_confirmButton).onPressed, isNull);

    await _typeAndConfirm(tester, 'sil');

    expect(repo.deleteCalls, 1);
    expect(signedOut[0], 1);
    expect(find.text('Hesabın silinsin mi?'), findsNothing);
    expect(
      find.text('Hesabı sil'),
      findsNothing,
      reason: 'profile sheet closed',
    );
  });

  testWidgets('the only admin hands over first, then deletes', (tester) async {
    final repo = _FakeRepo()
      ..checks = [
        const AccountDeletionCheck(
          handOver: [Membership(group: _office, role: 'admin')],
          deleted: [],
        ),
        const AccountDeletionCheck(handOver: [], deleted: []),
      ];
    final signedOut = await _pump(tester, repo);

    await _tapDeleteRow(tester);
    expect(find.text('Önce yöneticiliği devret'), findsOneWidget);
    expect(find.text('Kızılay Ofis'), findsOneWidget);
    expect(find.text('Hesabın silinsin mi?'), findsNothing);

    // The usual leave flow: pick an heir and hand over.
    await tester.tap(find.text('Kızılay Ofis'));
    await tester.pumpAndSettle();
    expect(find.text('Ayrılmadan önce yönetici seç'), findsOneWidget);
    await tester.tap(find.text('Ayşe'));
    await tester.pump();
    await tester.tap(find.text('Ayşe yönetici olsun ve ayrıl'));
    await tester.pumpAndSettle();

    expect(repo.handedOver, [('g1', 'u2')]);
    expect(find.text('Hesabın silinsin mi?'), findsOneWidget);

    await _typeAndConfirm(tester, 'SİL');
    expect(repo.deleteCalls, 1);
    expect(signedOut[0], 1);
  });

  testWidgets('a server-side last_admin leads back to handing over', (
    tester,
  ) async {
    final repo = _FakeRepo()
      ..deleteError = const AccountDeletionBlocked(['g1'])
      ..checks = [
        const AccountDeletionCheck(handOver: [], deleted: []),
        const AccountDeletionCheck(
          handOver: [Membership(group: _office, role: 'admin')],
          deleted: [],
        ),
      ];
    final signedOut = await _pump(tester, repo);

    await _tapDeleteRow(tester);
    await _typeAndConfirm(tester, 'sil');

    expect(repo.deleteCalls, 1);
    expect(signedOut[0], 0);
    expect(find.text('Önce yöneticiliği devret'), findsOneWidget);
    expect(find.text('Kızılay Ofis'), findsOneWidget);
  });

  testWidgets('a failure keeps the user signed in and says so', (tester) async {
    final repo = _FakeRepo()..deleteError = Exception('boom');
    final signedOut = await _pump(tester, repo);

    await _tapDeleteRow(tester);
    await _typeAndConfirm(tester, 'sil');

    expect(signedOut[0], 0);
    expect(find.text('Bir şeyler ters gitti. Tekrar dene.'), findsOneWidget);
    expect(find.text('Hesabın silinsin mi?'), findsOneWidget);
  });

  test('last_admin maps to a hand-over message', () {
    expect(
      errorMessage(AppLocalizationsTr(), const AccountDeletionBlocked(['g1'])),
      AppLocalizationsTr().errorAccountLastAdmin,
    );
  });
}
