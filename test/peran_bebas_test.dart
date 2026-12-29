import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/providers/auth_provider.dart';
import 'package:duitkita/providers/family_provider.dart';
import 'package:duitkita/providers/transaction_provider.dart';
import 'package:duitkita/screens/family/member_detail_screen.dart';
import 'package:duitkita/screens/family/members_screen.dart';
import 'package:duitkita/services/member_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

MemberModel m(String id, String name, AccessLevel access, {String? label}) =>
    MemberModel(
      id: id,
      name: name,
      role: access.legacyRole,
      access: access,
      label: label ?? name,
      color: '#1D6FB8',
      userId: access == AccessLevel.child ? null : 'uid-$id',
    );

void main() {
  final members = [
    m('papa', 'Budi', AccessLevel.admin, label: 'Papa'),
    m('kakak1', 'Arkan', AccessLevel.member, label: 'Kakak'),
    m('kakak2', 'Sinta', AccessLevel.member, label: 'Kakak'),
    m('kos', 'Rian', AccessLevel.member, label: 'Anak kos'),
    m('fafa', 'Fafa', AccessLevel.child, label: 'Adek'),
    m('dede', 'Dede', AccessLevel.child, label: 'Adek'),
  ];
  final admin = UserModel(
    uid: 'uid-papa', name: 'Budi', email: 'budi@contoh.id',
    familyId: 'keluarga', role: UserRole.parent,
    access: AccessLevel.admin, memberId: 'papa',
  );

  test('akses terpisah dari label; data lama termigrasi saat dibaca', () {
    expect(accessFromData(null, 'parent'), AccessLevel.admin);
    expect(accessFromData(null, 'sibling'), AccessLevel.member);
    expect(accessFromData(null, 'child'), AccessLevel.child);
    expect(members.where((x) => x.label == 'Kakak'), hasLength(2));
    expect(members.where((x) => x.isChild), hasLength(2));
    expect(admin.isAdmin, isTrue);
  });

  test('penjaga hapus: diri sendiri dan pengelola terakhir ditolak', () {
    expect(
      MemberService.removeBlockReason(
        target: members[0], myMemberId: 'papa', adminCount: 2),
      isNotNull,
    );
    expect(
      MemberService.removeBlockReason(
        target: members[0], myMemberId: 'kakak1', adminCount: 1),
      isNotNull,
    );
    expect(
      MemberService.removeBlockReason(
        target: members[1], myMemberId: 'papa', adminCount: 1),
      isNull,
    );
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserDocProvider.overrideWith((ref) => Stream.value(admin)),
          membersProvider.overrideWith((ref) => Stream.value(members)),
          transactionsProvider.overrideWith(
            (ref) => Stream.value(const <TransactionModel>[]),
          ),
          categoriesProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp(theme: duitTheme(), home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('keluarga bebas: banyak kakak/adek dan label tampil',
      (tester) async {
    await pump(tester, const Scaffold(body: MembersScreen()));
    expect(find.textContaining('Anak kos'), findsWidgets);
    expect(find.textContaining('Kakak · anggota'), findsNWidgets(2));
    await tester.scrollUntilVisible(find.text('Tambah anggota'), 200);
    await tester.tap(find.text('Tambah anggota').last);
    await tester.pumpAndSettle();
    expect(find.text('Jenis anggota'), findsOneWidget);
    expect(find.text('Pengelola keluarga'), findsOneWidget);
    expect(find.text('Profil anak (tanpa akun)'), findsOneWidget);
    expect(find.text('Panggilan di keluarga'), findsOneWidget);
  });

  testWidgets('profil anak: tombol klaim dan hapus untuk pengelola',
      (tester) async {
    await pump(tester, const MemberDetailScreen(memberId: 'fafa'));
    expect(find.text('Sudah bisa catat sendiri'), findsOneWidget);
    expect(find.text('Hapus Fafa dari keluarga'), findsOneWidget);
    await tester.tap(find.text('Sudah bisa catat sendiri'));
    await tester.pumpAndSettle();
    expect(find.textContaining('riwayat Fafa tetap sama'), findsOneWidget);
  });
}
