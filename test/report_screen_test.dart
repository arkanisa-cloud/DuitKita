import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/models/category_model.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/providers/auth_provider.dart';
import 'package:duitkita/providers/family_provider.dart';
import 'package:duitkita/providers/transaction_provider.dart';
import 'package:duitkita/screens/reports/reports_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('laporan: periode, bagian lengkap, ketuk terbesar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 2);
    final lastMonth = DateTime(now.year, now.month - 1, 15);
    final members = [
      MemberModel(
        id: 'papa',
        name: 'Papa',
        role: MemberRole.parent,
        color: '#1D6FB8',
        userId: 'uid-papa',
      ),
      MemberModel(
        id: 'mama',
        name: 'Mama',
        role: MemberRole.parent,
        color: '#B84A6B',
      ),
      MemberModel(
        id: 'adek',
        name: 'Adek',
        role: MemberRole.child,
        color: '#9C5E10',
      ),
    ];
    final categories = [
      CategoryModel(
        id: 'gaji',
        name: 'Gaji',
        type: TransactionType.income,
        icon: 'x',
        color: '#1E7A46',
      ),
      CategoryModel(
        id: 'belanja',
        name: 'Belanja dapur',
        type: TransactionType.expense,
        icon: 'x',
        color: '#1565C0',
      ),
    ];
    TransactionModel tx(
      String id,
      TransactionType type,
      int amount,
      String categoryId,
      String memberId,
      DateTime date, {
      String? fromMemberId,
      String? toMemberId,
    }) => TransactionModel(
      id: id,
      title: categoryId,
      amount: amount,
      type: type,
      categoryId: categoryId,
      forMemberId: memberId,
      fromMemberId: fromMemberId,
      toMemberId: toMemberId,
      createdBy: 'uid-papa',
      createdByMemberId: 'papa',
      date: date,
    );
    final transactions = [
      tx(
        'gaji-ini',
        TransactionType.income,
        1000000,
        'gaji',
        'papa',
        thisMonth,
      ),
      tx(
        'belanja-ini',
        TransactionType.expense,
        400000,
        'belanja',
        'mama',
        thisMonth,
      ),
      // Transfer besar tidak boleh mengubah angka laporan.
      tx(
        'transfer',
        TransactionType.transfer,
        999000,
        '',
        'papa',
        thisMonth,
        fromMemberId: 'papa',
        toMemberId: 'adek',
      ),
      tx(
        'gaji-lalu',
        TransactionType.income,
        500000,
        'gaji',
        'papa',
        lastMonth,
      ),
      tx(
        'belanja-lalu',
        TransactionType.expense,
        200000,
        'belanja',
        'mama',
        lastMonth,
      ),
    ];
    final user = UserModel(
      uid: 'uid-papa',
      name: 'Papa',
      email: 'papa@contoh.id',
      familyId: 'keluarga',
      role: UserRole.parent,
      memberId: 'papa',
    );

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
        child: MaterialApp(
          theme: duitTheme(),
          home: const Scaffold(body: ReportsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+Rp 1.000.000'), findsWidgets);
    expect(find.text('Ringkasan periode'), findsOneWidget);
    expect(find.text('Naik 100% dari Rp 500.000'), findsOneWidget);
    expect(find.text('Naik 100% dari Rp 200.000'), findsOneWidget);
    expect(find.text('60% dari pemasukan'), findsOneWidget);

    for (final section in [
      'Pengeluaran per kategori',
      'Pemasukan per kategori',
      'Per anggota',
      'Pengeluaran terbesar',
    ]) {
      await tester.scrollUntilVisible(find.text(section), 300);
      await tester.pumpAndSettle();
      expect(find.text(section), findsOneWidget);
    }

    // Ketuk pengeluaran terbesar membuka detail transaksi itu.
    await tester.tap(find.text('-Rp 400.000').last);
    await tester.pumpAndSettle();
    expect(find.text('Detail transaksi'), findsOneWidget);
    await tester.tapAt(const Offset(42, 32));
    await tester.pumpAndSettle();

    // Ganti ke bulan lalu: angka ringkasan ikut berubah.
    await tester.scrollUntilVisible(find.text('Bulan lalu'), -300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bulan lalu'));
    await tester.pumpAndSettle();
    expect(find.text('+Rp 500.000'), findsWidgets);
    expect(find.text('-Rp 200.000'), findsWidgets);
  });
}
