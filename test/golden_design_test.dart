import 'dart:io';

import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/transaction_logic.dart';
import 'package:duitkita/models/category_model.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/providers/auth_provider.dart';
import 'package:duitkita/providers/family_provider.dart';
import 'package:duitkita/providers/transaction_provider.dart';
import 'package:duitkita/screens/auth/login_screen.dart';
import 'package:duitkita/screens/main_shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Golden visual acuan FigCraft 00-05 dengan data contoh desain.
/// Jalankan: flutter test --update-goldens test/golden_design_test.dart
void main() {
  // Tanggal dibekukan: golden dibuat 25 Des 2026 dan teks tanggal
  // di layar tidak boleh membuat test gagal di hari lain.
  final now = DateTime(2026, 12, 25, 10);
  setUp(() => duitClock = () => now);
  tearDown(() => duitClock = DateTime.now);
  DateTime day(int offset) =>
      DateTime(now.year, now.month, now.day).subtract(Duration(days: offset));

  final members = [
    MemberModel(id: 'papa', name: 'Papa', role: MemberRole.parent, color: '#1D6FB8'),
    MemberModel(id: 'mama', name: 'Mama', role: MemberRole.parent, color: '#B84A6B'),
    MemberModel(
      id: 'kakak',
      name: 'Kakak',
      role: MemberRole.sibling,
      color: '#2E7D5B',
      userId: 'uid-kakak',
    ),
    MemberModel(id: 'adek', name: 'Adek', role: MemberRole.child, color: '#9C5E10'),
  ];
  CategoryModel cat(String id, String name, TransactionType type, String color) =>
      CategoryModel(id: id, name: name, type: type, icon: 'x', color: color);
  final categories = [
    cat('belanja', 'Belanja dapur', TransactionType.expense, '#1565C0'),
    cat('makan', 'Makan & jajan', TransactionType.expense, '#C0392B'),
    cat('transport', 'Transport', TransactionType.expense, '#9C5E10'),
    cat('sekolah', 'Sekolah', TransactionType.expense, '#1E7A46'),
    cat('tagihan', 'Tagihan', TransactionType.expense, '#6D4C9F'),
    cat('kesehatan', 'Kesehatan', TransactionType.expense, '#00695C'),
    cat('lainnya', 'Lainnya', TransactionType.expense, '#546E7A'),
    cat('gaji', 'Gaji', TransactionType.income, '#1E7A46'),
    cat('pemberian', 'Pemberian', TransactionType.income, '#2E7D5B'),
  ];
  TransactionModel tx(
    String id,
    String catId,
    int amount,
    TransactionType type,
    String member,
    int daysAgo, {
    String? recorder,
    String note = '',
    String wallet = 'Tunai',
  }) => TransactionModel(
    id: id,
    title: catId,
    amount: amount,
    type: type,
    categoryId: catId,
    forMemberId: member,
    createdBy: 'uid-$member',
    createdByMemberId: recorder ?? member,
    date: day(daysAgo),
    note: note,
    wallet: wallet,
    createdAt: day(daysAgo),
  );
  final transactions = [
    tx('1', 'belanja', 250000, TransactionType.expense, 'mama', 0),
    tx(
      '2',
      'sekolah',
      50000,
      TransactionType.expense,
      'adek',
      0,
      recorder: 'kakak',
      note:
          'Uang kegiatan sekolah Adek, dibayar tunai ke wali kelas. '
          'Struk disimpan Mama.',
    ),
    tx('3', 'makan', 35000, TransactionType.expense, 'kakak', 1),
    tx('4', 'transport', 100000, TransactionType.expense, 'papa', 1),
    tx('5', 'gaji', 8500000, TransactionType.income, 'papa', 23),
    tx('6', 'pemberian', 500000, TransactionType.income, 'kakak', 23),
    tx('7', 'belanja', 1900000, TransactionType.expense, 'mama', 10),
    tx('8', 'tagihan', 1200000, TransactionType.expense, 'mama', 12),
    tx('9', 'makan', 840000, TransactionType.expense, 'kakak', 9),
    tx('10', 'transport', 550000, TransactionType.expense, 'papa', 8),
    tx('11', 'sekolah', 350000, TransactionType.expense, 'adek', 7, recorder: 'kakak'),
  ];
  final user = UserModel(
    uid: 'uid-kakak',
    name: 'Kakak',
    email: 'kakak@contoh.id',
    familyId: 'keluarga',
    role: UserRole.sibling,
    memberId: 'kakak',
  );

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserDocProvider.overrideWith((ref) => Stream.value(user)),
          membersProvider.overrideWith((ref) => Stream.value(members)),
          transactionsProvider.overrideWith(
            (ref) => Stream.value(transactions),
          ),
          categoriesProvider.overrideWith((ref) => Stream.value(categories)),
        ],
        child: MaterialApp(theme: duitTheme(), home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(
        File('assets/fonts/Inter.ttf')
            .readAsBytes()
            .then((b) => ByteData.sublistView(b)),
      );
    await loader.load();
  });

  testWidgets('golden 00 login', (tester) async {
    await pump(tester, const LoginScreen());
    await expectLater(
      find.byType(LoginScreen),
      matchesGoldenFile('goldens/00-login.png'),
    );
  });

  testWidgets('golden 01-05 shell', (tester) async {
    await pump(tester, const MainShell());
    await expectLater(
      find.byType(MainShell),
      matchesGoldenFile('goldens/01-dashboard.png'),
    );
    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MainShell),
      matchesGoldenFile('goldens/03-riwayat.png'),
    );
    await tester.tap(find.text('Sekolah').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/03b-detail.png'),
    );
    // Kembali lewat tombol lingkaran kustom di kiri atas.
    await tester.tapAt(const Offset(42, 32));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laporan'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MainShell),
      matchesGoldenFile('goldens/04-laporan.png'),
    );
    await tester.tap(find.text('Keluarga'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MainShell),
      matchesGoldenFile('goldens/05-keluarga.png'),
    );
  });

  testWidgets('golden 02 tambah', (tester) async {
    await pump(tester, const MainShell());
    await tester.tapAt(const Offset(195, 762));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/02-tambah.png'),
    );
  });
}
