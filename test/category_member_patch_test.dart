import 'dart:io';

import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/models/category_model.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/providers/auth_provider.dart';
import 'package:duitkita/providers/family_provider.dart';
import 'package:duitkita/providers/transaction_provider.dart';
import 'package:duitkita/screens/family/member_detail_screen.dart';
import 'package:duitkita/screens/family/members_screen.dart';
import 'package:duitkita/screens/settings/category_settings_screen.dart';
import 'package:duitkita/services/category_service.dart';
import 'package:duitkita/services/member_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

MemberModel member(String id, String name, AccessLevel access) => MemberModel(
  id: id,
  name: name,
  role: access.legacyRole,
  access: access,
  label: name,
  color: '#1D6FB8',
  userId: access == AccessLevel.child ? null : 'uid-$id',
);

class FakeCategoryService extends CategoryService {
  String? removedId;
  String? restoredId;

  @override
  Future<bool> deleteOrArchiveCategory({
    required String familyId,
    required String categoryId,
  }) async {
    removedId = categoryId;
    return true;
  }

  @override
  Future<void> restoreCategory({
    required String familyId,
    required String categoryId,
  }) async {
    restoredId = categoryId;
  }
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(
        File(
          'assets/fonts/Inter.ttf',
        ).readAsBytes().then((b) => ByteData.sublistView(b)),
      );
    await loader.load();
  });

  final members = [
    member('papa', 'Papa', AccessLevel.admin),
    member('kakak', 'Kakak', AccessLevel.member),
    member('fafa', 'Fafa', AccessLevel.child),
  ];
  final kakak = UserModel(
    uid: 'uid-kakak',
    name: 'Kakak',
    email: 'kakak@contoh.id',
    familyId: 'keluarga',
    role: UserRole.sibling,
    access: AccessLevel.member,
    memberId: 'kakak',
  );
  final categories = [
    CategoryModel(
      id: 'sys-transport',
      name: 'Transport',
      type: TransactionType.expense,
      icon: 'car',
      color: '#1565C0',
      isSystem: true,
    ),
    CategoryModel(
      id: 'hobi',
      name: 'Hobi',
      type: TransactionType.expense,
      icon: 'star',
      color: '#607D8B',
    ),
    CategoryModel(
      id: 'sys-sekolah',
      name: 'Sekolah',
      type: TransactionType.expense,
      icon: 'book',
      color: '#2E7D5B',
      isSystem: true,
      isArchived: true,
    ),
  ];

  test('keputusan kategori: bawaan/dipakai arsip, custom kosong hapus', () {
    expect(
      categoryShouldArchive(isSystem: true, hasTransactions: false),
      isTrue,
    );
    expect(
      categoryShouldArchive(isSystem: true, hasTransactions: true),
      isTrue,
    );
    expect(
      categoryShouldArchive(isSystem: false, hasTransactions: true),
      isTrue,
    );
    expect(
      categoryShouldArchive(isSystem: false, hasTransactions: false),
      isFalse,
    );
  });

  test('anggota biasa hanya boleh menghapus profil anak', () {
    expect(
      MemberService.removeBlockReason(
        target: members[2],
        myMemberId: 'kakak',
        adminCount: 1,
        actorAccess: AccessLevel.member,
      ),
      isNull,
    );
    expect(
      MemberService.removeBlockReason(
        target: members[0],
        myMemberId: 'kakak',
        adminCount: 1,
        actorAccess: AccessLevel.member,
      ),
      contains('hanya bisa menghapus profil anak'),
    );
    expect(
      MemberService.removeBlockReason(
        target: members[1],
        myMemberId: 'papa',
        adminCount: 1,
        actorAccess: AccessLevel.member,
      ),
      contains('hanya bisa menghapus profil anak'),
    );
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    FakeCategoryService? categoryService,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserDocProvider.overrideWith((ref) => Stream.value(kakak)),
          membersProvider.overrideWith((ref) => Stream.value(members)),
          transactionsProvider.overrideWith(
            (ref) => Stream.value(const <TransactionModel>[]),
          ),
          categoriesProvider.overrideWith((ref) => Stream.value(categories)),
          if (categoryService != null)
            categoryServiceProvider.overrideWithValue(categoryService),
        ],
        child: MaterialApp(theme: duitTheme(), home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Kakak bisa tambah profil anak, bukan anggota dewasa', (
    tester,
  ) async {
    await pump(tester, const Scaffold(body: MembersScreen()));
    await tester.scrollUntilVisible(find.text('Tambah profil anak'), 200);
    expect(find.text('Tambah profil anak'), findsOneWidget);
    expect(find.text('Tambah anggota'), findsNothing);
    await tester.tap(find.text('Tambah profil anak'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah profil anak'), findsWidgets);
    expect(find.text('Profil anak (tanpa akun)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Pengelola keluarga'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Anggota'), findsNothing);
  });

  testWidgets('Kakak melihat hapus Adek, tidak untuk dewasa', (tester) async {
    await pump(tester, const MemberDetailScreen(memberId: 'fafa'));
    expect(find.text('Hapus Fafa dari keluarga'), findsOneWidget);
    expect(find.text('Sudah bisa catat sendiri'), findsNothing);

    await pump(tester, const MemberDetailScreen(memberId: 'papa'));
    expect(find.text('Hapus Papa dari keluarga'), findsNothing);
  });

  testWidgets('kategori bawaan disembunyikan dan terarsip bisa pulih', (
    tester,
  ) async {
    final service = FakeCategoryService();
    await pump(
      tester,
      const CategorySettingsScreen(),
      categoryService: service,
    );
    expect(find.text('Kategori bawaan'), findsWidgets);
    expect(find.text('Disembunyikan'), findsWidgets);
    expect(find.text('Pulihkan'), findsOneWidget);
    await expectLater(
      find.byType(CategorySettingsScreen),
      matchesGoldenFile('goldens/kategori-arsip.png'),
    );
    await tester.tap(find.byTooltip('Sembunyikan kategori bawaan'));
    await tester.pumpAndSettle();
    expect(find.text('Sembunyikan kategori bawaan?'), findsOneWidget);
    expect(find.textContaining('tidak dihapus permanen'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sembunyikan'));
    await tester.pumpAndSettle();
    expect(service.removedId, 'sys-transport');

    await tester.tap(find.text('Pulihkan'));
    await tester.pumpAndSettle();
    expect(service.restoredId, 'sys-sekolah');
  });
}
