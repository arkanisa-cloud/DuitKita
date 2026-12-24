import 'package:duitkita/core/enums.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/providers/analytics_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;

/// Dataset tetap laporan Malam 4. Angka Desember mengikuti contoh
/// acuan desain 04 (masuk Rp 9.200.000, keluar Rp 5.275.000) supaya
/// total per anggota/kategori bisa dicek dengan hitungan tangan.
void main() {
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
    title: id,
    amount: amount,
    type: type,
    categoryId: categoryId,
    forMemberId: memberId,
    fromMemberId: fromMemberId,
    toMemberId: toMemberId,
    createdBy: 'u-$memberId',
    date: date,
  );

  final transactions = [
    // Desember 2026 (periode utama).
    tx(
      'gaji-des',
      TransactionType.income,
      8500000,
      'gaji',
      'papa',
      DateTime(2026, 12, 1),
    ),
    tx(
      'pemberian-des',
      TransactionType.income,
      500000,
      'pemberian',
      'mama',
      DateTime(2026, 12, 3),
    ),
    tx(
      'saku-des',
      TransactionType.income,
      200000,
      'uang-saku',
      'kakak',
      DateTime(2026, 12, 4),
    ),
    tx(
      'belanja-besar',
      TransactionType.expense,
      1900000,
      'belanja-dapur',
      'mama',
      DateTime(2026, 12, 2),
    ),
    tx(
      'belanja-kecil',
      TransactionType.expense,
      250000,
      'belanja-dapur',
      'mama',
      DateTime(2026, 12, 20),
    ),
    tx(
      'tagihan-des',
      TransactionType.expense,
      1200000,
      'tagihan',
      'mama',
      DateTime(2026, 12, 5),
    ),
    tx(
      'makan-des',
      TransactionType.expense,
      875000,
      'makan-jajan',
      'kakak',
      DateTime(2026, 12, 9),
    ),
    tx(
      'transport-des',
      TransactionType.expense,
      650000,
      'transport',
      'papa',
      DateTime(2026, 12, 15),
    ),
    tx(
      'sekolah-des',
      TransactionType.expense,
      400000,
      'sekolah',
      'adek',
      DateTime(2026, 12, 12),
    ),
    // Transfer Papa ke Adek: tidak boleh masuk laporan sama sekali.
    tx(
      'transfer-des',
      TransactionType.transfer,
      300000,
      '',
      'papa',
      DateTime(2026, 12, 10),
      fromMemberId: 'papa',
      toMemberId: 'adek',
    ),
    // November 2026 (periode sebelumnya): masuk 8.000.000,
    // keluar 4.220.000, jadi Desember naik 15% dan 25%.
    tx(
      'gaji-nov',
      TransactionType.income,
      8000000,
      'gaji',
      'papa',
      DateTime(2026, 11, 1),
    ),
    tx(
      'belanja-nov',
      TransactionType.expense,
      4220000,
      'belanja-dapur',
      'mama',
      DateTime(2026, 11, 25),
    ),
    tx(
      'transfer-nov',
      TransactionType.transfer,
      999000,
      '',
      'mama',
      DateTime(2026, 11, 26),
      fromMemberId: 'mama',
      toMemberId: 'kakak',
    ),
    // Di luar kedua periode.
    tx(
      'makan-jan',
      TransactionType.expense,
      777000,
      'makan-jajan',
      'kakak',
      DateTime(2027, 1, 2),
    ),
  ];
  const memberIds = ['papa', 'mama', 'kakak', 'adek'];

  AnalyticsData december() => summarizeTransactions(
    transactions,
    DateTime(2026, 12, 1),
    DateTime(2026, 12, 31),
    memberIds: memberIds,
  );

  group('laporan Desember 2026', () {
    test('ringkasan periode cocok hitungan tangan', () {
      final s = december();
      expect(s.totalIncome, 9200000);
      expect(s.totalExpense, 5275000);
      expect(s.balance, 3925000);
      expect(s.avgDailySpending, closeTo(5275000 / 31, 0.001));
      expect(s.savingsPercentage, closeTo(3925000 / 9200000 * 100, 0.001));
    });

    test('perbandingan dengan November, transfer tidak ikut', () {
      final s = december();
      expect(s.previousIncome, 8000000);
      expect(s.previousExpense, 4220000);
      expect(s.incomeChangePercent, closeTo(15, 0.001));
      expect(s.expenseChangePercent, closeTo(25, 0.001));
    });

    test('pengeluaran per kategori terurut terbesar', () {
      final s = december();
      expect(
        s.expenseCategories.map((c) => (c.categoryId, c.amount)).toList(),
        [
          ('belanja-dapur', 2150000),
          ('tagihan', 1200000),
          ('makan-jajan', 875000),
          ('transport', 650000),
          ('sekolah', 400000),
        ],
      );
    });

    test('pemasukan per kategori terurut terbesar', () {
      final s = december();
      expect(s.incomeCategories.map((c) => (c.categoryId, c.amount)).toList(), [
        ('gaji', 8500000),
        ('pemberian', 500000),
        ('uang-saku', 200000),
      ]);
    });

    test('per anggota terurut pengeluaran terbesar, Adek tetap muncul', () {
      final s = december();
      expect(
        s.memberTotals
            .map((m) => (m.memberId, m.income, m.expense, m.net))
            .toList(),
        [
          ('mama', 500000, 3350000, -2850000),
          ('kakak', 200000, 875000, -675000),
          ('papa', 8500000, 650000, 7850000),
          ('adek', 0, 400000, -400000),
        ],
      );
    });

    test('lima pengeluaran terbesar, transfer bukan pengeluaran', () {
      final s = december();
      expect(s.largestExpenses.map((t) => t.id).toList(), [
        'belanja-besar',
        'tagihan-des',
        'makan-des',
        'transport-des',
        'sekolah-des',
      ]);
    });
  });

  group('periode', () {
    test('bulan ini, bulan lalu, dan rentang bebas', () {
      final now = DateTime(2026, 12, 24);
      expect(reportRange(TimeRangeOption.thisMonth, null, now), (
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
      ));
      expect(reportRange(TimeRangeOption.lastMonth, null, now), (
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 30),
      ));
      final custom = DateTimeRange(
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 10),
      );
      expect(reportRange(TimeRangeOption.custom, custom, now), (
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 10),
      ));
    });

    test('periode sebelumnya: bulan penuh dan rentang bebas', () {
      expect(
        previousReportRange(DateTime(2026, 12, 1), DateTime(2026, 12, 31)),
        (DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
      );
      expect(previousReportRange(DateTime(2027, 1, 1), DateTime(2027, 1, 31)), (
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
      ));
      // 10 hari bebas dibandingkan 10 hari tepat sebelumnya.
      expect(
        previousReportRange(DateTime(2026, 12, 1), DateTime(2026, 12, 10)),
        (DateTime(2026, 11, 21), DateTime(2026, 11, 30)),
      );
    });

    test('rentang bebas 1-10 Desember hanya menghitung isinya', () {
      final s = summarizeTransactions(
        transactions,
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 10),
        memberIds: memberIds,
      );
      expect(s.totalIncome, 9200000);
      expect(s.totalExpense, 1900000 + 1200000 + 875000);
      expect(s.avgDailySpending, closeTo(3975000 / 10, 0.001));
      // Pembanding 21-30 Nov: ada pengeluaran, tidak ada pemasukan.
      expect(s.previousIncome, 0);
      expect(s.incomeChangePercent, isNull);
      expect(s.previousExpense, 4220000);
    });

    test('periode kosong aman dan anggota tetap nol', () {
      final s = summarizeTransactions(
        const [],
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
        memberIds: memberIds,
      );
      expect(s.totalIncome, 0);
      expect(s.totalExpense, 0);
      expect(s.savingsPercentage, 0);
      expect(s.incomeChangePercent, isNull);
      expect(s.expenseChangePercent, isNull);
      expect(s.largestExpenses, isEmpty);
      expect(s.memberTotals.length, 4);
      expect(
        s.memberTotals.every((m) => m.income == 0 && m.expense == 0),
        isTrue,
      );
    });
  });
}
