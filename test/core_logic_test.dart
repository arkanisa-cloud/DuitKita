import 'package:duitkita/core/default_categories.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/money.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/providers/analytics_provider.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel tx({
  required int amount,
  required TransactionType type,
  String categoryId = 'sys-makan-jajan',
  DateTime? date,
}) {
  return TransactionModel(
    id: 't$amount${type.name}',
    title: 'uji',
    amount: amount,
    type: type,
    categoryId: categoryId,
    forMemberId: 'm1',
    createdBy: 'u1',
    date: date ?? DateTime(2026, 12, 10),
  );
}

void main() {
  group('formatRupiah dan parseRupiah', () {
    test('format ribuan tanpa desimal', () {
      expect(formatRupiah(75000), 'Rp 75.000');
      expect(formatRupiah(1500000), 'Rp 1.500.000');
      expect(formatRupiah(0), 'Rp 0');
    });

    test('parse menerima titik ribuan dan awalan Rp', () {
      expect(parseRupiah('75000'), 75000);
      expect(parseRupiah('75.000'), 75000);
      expect(parseRupiah('Rp 1.500.000'), 1500000);
    });

    test('parse menolak kosong, nol, dan bukan angka', () {
      expect(parseRupiah(''), isNull);
      expect(parseRupiah('0'), isNull);
      expect(parseRupiah('abc'), isNull);
    });
  });

  group('balanceOf', () {
    test('pemasukan dikurangi pengeluaran', () {
      final result = balanceOf([
        tx(amount: 5000000, type: TransactionType.income),
        tx(amount: 75000, type: TransactionType.expense),
        tx(amount: 25000, type: TransactionType.expense),
      ]);
      expect(result, 4900000);
    });

    test('kosong berarti nol', () {
      expect(balanceOf(const []), 0);
    });
  });

  group('summarizeTransactions', () {
    final transactions = [
      tx(
        amount: 5000000,
        type: TransactionType.income,
        categoryId: 'sys-gaji',
        date: DateTime(2026, 12, 1),
      ),
      tx(
        amount: 300000,
        type: TransactionType.expense,
        categoryId: 'sys-belanja-dapur',
        date: DateTime(2026, 12, 2),
      ),
      tx(
        amount: 100000,
        type: TransactionType.expense,
        categoryId: 'sys-belanja-dapur',
        date: DateTime(2026, 12, 2),
      ),
      tx(
        amount: 50000,
        type: TransactionType.expense,
        categoryId: 'sys-transport',
        date: DateTime(2026, 12, 3),
      ),
      // Di luar periode: tidak boleh ikut terhitung.
      tx(
        amount: 999000,
        type: TransactionType.expense,
        date: DateTime(2026, 11, 30),
      ),
    ];

    test('ringkasan bulan Desember', () {
      final s = summarizeTransactions(
        transactions,
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
      );
      expect(s.totalIncome, 5000000);
      expect(s.totalExpense, 450000);
      expect(s.balance, 4550000);
      expect(s.savingsPercentage, closeTo(91, 0.001));
      expect(s.avgDailySpending, closeTo(450000 / 31, 0.001));
    });

    test('pengelompokan kategori pengeluaran', () {
      final s = summarizeTransactions(
        transactions,
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
      );
      expect(s.categoryBreakdown['sys-belanja-dapur'], 400000);
      expect(s.categoryBreakdown['sys-transport'], 50000);
      expect(s.categoryBreakdown.containsKey('sys-gaji'), isFalse);
    });

    test('tren harian mencakup semua hari dalam periode', () {
      final s = summarizeTransactions(
        transactions,
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
      );
      expect(s.dailyTrends.length, 31);
      expect(s.dailyTrends[DateTime(2026, 12, 2)]!['expense'], 400000);
      expect(s.dailyTrends[DateTime(2026, 12, 25)]!['expense'], 0);
    });

    test('periode kosong tidak membagi dengan nol', () {
      final s = summarizeTransactions(
        const [],
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
      );
      expect(s.balance, 0);
      expect(s.savingsPercentage, 0);
      expect(s.avgDailySpending, 0);
    });
  });

  group('kategori bawaan', () {
    test('sesuai daftar yang disetujui', () {
      final expense = defaultCategories
          .where((c) => c.type == TransactionType.expense)
          .map((c) => c.name)
          .toList();
      final income = defaultCategories
          .where((c) => c.type == TransactionType.income)
          .map((c) => c.name)
          .toList();
      expect(expense, [
        'Belanja dapur',
        'Makan & jajan',
        'Transport',
        'Sekolah',
        'Tagihan',
        'Kesehatan',
        'Lainnya',
      ]);
      expect(income, ['Gaji', 'Uang saku', 'Pemberian', 'Lainnya']);
    });

    test('id unik agar seeding tidak menggandakan', () {
      final ids = defaultCategories.map((c) => c.id).toSet();
      expect(ids.length, defaultCategories.length);
    });
  });
}
