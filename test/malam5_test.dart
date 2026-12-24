import 'dart:async';

import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/exceptions.dart';
import 'package:duitkita/core/offline_write.dart';
import 'package:duitkita/core/transaction_logic.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/providers/auth_provider.dart';
import 'package:duitkita/providers/family_provider.dart';
import 'package:duitkita/providers/transaction_provider.dart';
import 'package:duitkita/screens/auth/login_screen.dart';
import 'package:duitkita/screens/family/members_screen.dart';
import 'package:duitkita/screens/transactions/transaction_widgets.dart';
import 'package:duitkita/services/auth_service.dart';
import 'package:duitkita/services/member_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Malam 5: offline belum tersinkron, lupa kata sandi, ubah nama/warna
/// anggota. Tanpa Firebase asli: logika murni + fake service.
void main() {
  group('waitWriteAck (offline)', () {
    test('server mengakui cepat: tersinkron', () async {
      expect(await waitWriteAck(Future.value()), isTrue);
    });

    test('tidak ada pengakuan (mode pesawat): tersimpan lokal', () async {
      final never = Completer<void>();
      final synced = await waitWriteAck(
        never.future,
        grace: const Duration(milliseconds: 30),
      );
      expect(synced, isFalse);
      // Error yang datang belakangan tidak jadi error tak tertangani.
      never.completeError(StateError('permission-denied'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });

    test('error dalam masa tunggu dilempar', () async {
      await expectLater(
        waitWriteAck(Future.error(StateError('permission-denied'))),
        throwsStateError,
      );
    });

    test('pesan simpan jujur soal sinkron', () {
      expect(
        savedSyncMessage(synced: true, syncedText: 'Transaksi tersimpan.'),
        'Transaksi tersimpan.',
      );
      expect(
        savedSyncMessage(synced: false, syncedText: 'Transaksi tersimpan.'),
        contains('Akan tersinkron'),
      );
    });
  });

  TransactionModel tx(String id, {bool pending = false}) => TransactionModel(
    id: id,
    title: 'Belanja dapur',
    amount: 50000,
    type: TransactionType.expense,
    categoryId: 'belanja',
    forMemberId: 'mama',
    createdBy: 'uid-mama',
    date: DateTime(2026, 12, 24),
    pendingSync: pending,
  );

  test('pendingSyncCount hanya menghitung yang belum tersinkron', () {
    expect(pendingSyncCount([tx('1'), tx('2', pending: true), tx('3')]), 1);
    expect(pendingSyncCount(const []), 0);
  });

  test('warna pilihan sendiri mengalahkan warna bawaan nama', () {
    final mama = MemberModel(
      id: 'mama',
      name: 'Mama',
      role: MemberRole.parent,
      color: '#00695C',
      colorCustom: true,
    );
    expect(memberColor(mama), const Color(0xFF00695C));
    // Data lama tanpa colorCustom tetap warna acuan desain.
    final lama = MemberModel(
      id: 'mama',
      name: 'Mama',
      role: MemberRole.parent,
      color: '#1D6FB8',
    );
    expect(memberColor(lama), const Color(0xFFB84A6B));
  });

  group('lupa kata sandi tidak membocorkan akun', () {
    test('email tidak terdaftar disamarkan sebagai sukses', () {
      expect(passwordResetErrorMessage('user-not-found'), isNull);
      expect(passwordResetErrorMessage('invalid-credential'), isNull);
    });
    test('error lain tetap dijelaskan ramah', () {
      expect(passwordResetErrorMessage('invalid-email'), isNotNull);
      expect(passwordResetErrorMessage('too-many-requests'), isNotNull);
      expect(
        passwordResetErrorMessage('network-request-failed'),
        contains('internet'),
      );
    });
  });

  testWidgets('baris + pita belum tersinkron terlihat', (tester) async {
    final mama = MemberModel(
      id: 'mama',
      name: 'Mama',
      role: MemberRole.parent,
      color: '#B84A6B',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: duitTheme(),
        home: Scaffold(
          body: Column(
            children: [
              const PendingSyncBanner(count: 2),
              TransactionRow(
                transaction: tx('1', pending: true),
                categoryName: 'Belanja dapur',
                owner: mama,
                recorder: 'Mama',
                onTap: () {},
              ),
              TransactionRow(
                transaction: tx('2'),
                categoryName: 'Belanja dapur',
                owner: mama,
                recorder: 'Mama',
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('2 catatan belum tersinkron'), findsOneWidget);
    expect(find.text('Belum tersinkron'), findsOneWidget);
    expect(find.byType(PendingSyncChip), findsOneWidget);
  });

  testWidgets('lupa kata sandi dari Login mengirim email atur ulang', (
    tester,
  ) async {
    final fake = _FakeAuthService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(fake)],
        child: MaterialApp(theme: duitTheme(), home: const LoginScreen()),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'nama@email.com'),
      'papa@contoh.id',
    );
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Kami kirim tautan ke emailmu untuk membuat kata '
        'sandi baru.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Kirim email'));
    await tester.pumpAndSettle();
    expect(fake.resetEmails, ['papa@contoh.id']);
    // Pesan sukses tidak menyatakan email terdaftar.
    expect(find.textContaining('Kalau email itu terdaftar'), findsOneWidget);
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
  });

  testWidgets('orang tua bisa ubah nama & warna; Kakak tidak', (tester) async {
    final members = [
      MemberModel(
        id: 'papa',
        name: 'Papa',
        role: MemberRole.parent,
        color: '#1D6FB8',
        userId: 'uid-papa',
      ),
      MemberModel(
        id: 'kakak',
        name: 'Kakak',
        role: MemberRole.sibling,
        color: '#2E7D5B',
        userId: 'uid-kakak',
      ),
    ];
    Future<void> pump(UserModel user, _FakeMemberService fake) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            currentUserDocProvider.overrideWith((ref) => Stream.value(user)),
            membersProvider.overrideWith((ref) => Stream.value(members)),
            transactionsProvider.overrideWith(
              (ref) => Stream.value(const <TransactionModel>[]),
            ),
            memberServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: duitTheme(),
            home: const Scaffold(body: MembersScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Kakak: tidak ada tombol ubah anggota (rules orang tua saja).
    final fakeKakak = _FakeMemberService();
    await pump(
      UserModel(
        uid: 'uid-kakak',
        name: 'Kakak',
        email: 'kakak@contoh.id',
        familyId: 'keluarga',
        role: UserRole.sibling,
        memberId: 'kakak',
      ),
      fakeKakak,
    );
    expect(find.byIcon(Icons.edit_outlined), findsNothing);

    // Papa: ubah nama Kakak + pilih warna ungu, simpan.
    final fakePapa = _FakeMemberService();
    await pump(
      UserModel(
        uid: 'uid-papa',
        name: 'Papa',
        email: 'papa@contoh.id',
        familyId: 'keluarga',
        role: UserRole.parent,
        memberId: 'papa',
      ),
      fakePapa,
    );
    expect(find.byIcon(Icons.edit_outlined), findsNWidgets(2));
    await tester.tap(find.byTooltip('Ubah nama dan warna Kakak'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama panggilan'),
      'Kakak Arkan',
    );
    await tester.tap(find.bySemanticsLabel('Warna Ungu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(fakePapa.updates, hasLength(1));
    expect(fakePapa.updates.single.$1, 'kakak');
    expect(fakePapa.updates.single.$2['name'], 'Kakak Arkan');
    expect(fakePapa.updates.single.$2['color'], '#6D4C9F');
    expect(fakePapa.updates.single.$2['colorCustom'], isTrue);
    expect(find.text('Nama dan warna tersimpan.'), findsOneWidget);
  });
}

class _FakeAuthService extends AuthService {
  final resetEmails = <String>[];

  @override
  Future<void> sendPasswordReset(String email) async {
    resetEmails.add(email);
  }
}

class _FakeMemberService extends MemberService {
  final updates = <(String, Map<String, dynamic>)>[];

  @override
  Future<bool> updateMember({
    required String familyId,
    required String memberId,
    required Map<String, dynamic> data,
  }) async {
    updates.add((memberId, data));
    return true;
  }
}
