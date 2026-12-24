import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../models/transaction_model.dart';
import 'family_provider.dart';
import 'transaction_provider.dart';

/// Enum time range untuk laporan
enum TimeRangeOption { thisMonth, lastMonth, custom }

/// Provider state tipe seleksi dropdown laporan
final reportTimeRangeProvider = StateProvider<TimeRangeOption>(
  (ref) => TimeRangeOption.thisMonth,
);

/// Provider penahan Custom DateRange picker saat 'custom' dipilih
final reportCustomRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

/// Total satu kategori pada periode laporan.
class CategoryTotal {
  final String categoryId;
  final int amount;
  const CategoryTotal(this.categoryId, this.amount);
}

/// Total masuk/keluar satu anggota pada periode laporan.
class MemberTotal {
  final String memberId;
  final int income;
  final int expense;
  const MemberTotal(this.memberId, this.income, this.expense);
  int get net => income - expense;
}

/// Hasil perhitungan laporan. Total uang bilangan bulat rupiah;
/// rata-rata dan persentase memang pecahan. Transfer tidak pernah
/// masuk hitungan pemasukan/pengeluaran.
class AnalyticsData {
  final int totalIncome;
  final int totalExpense;
  final int balance;
  final double avgDailySpending;
  final double savingsPercentage;

  /// Terurut nominal terbesar dulu.
  final List<CategoryTotal> expenseCategories;
  final List<CategoryTotal> incomeCategories;

  /// Semua anggota yang diketahui, terurut pengeluaran terbesar dulu.
  final List<MemberTotal> memberTotals;

  /// Paling banyak 5 transaksi pengeluaran terbesar pada periode.
  final List<TransactionModel> largestExpenses;

  /// Total periode sebelumnya (lihat [previousReportRange]) dan
  /// perubahan persennya. Persen null bila periode sebelumnya nol,
  /// karena naik dari nol tidak punya persen yang jujur.
  final int previousIncome;
  final int previousExpense;
  final double? incomeChangePercent;
  final double? expenseChangePercent;

  const AnalyticsData({
    required this.totalIncome,
    required this.totalExpense,
    required this.balance,
    required this.avgDailySpending,
    required this.savingsPercentage,
    required this.expenseCategories,
    required this.incomeCategories,
    required this.memberTotals,
    required this.largestExpenses,
    required this.previousIncome,
    required this.previousExpense,
    required this.incomeChangePercent,
    required this.expenseChangePercent,
  });
}

/// Pemasukan dikurangi pengeluaran; transfer tidak dihitung.
/// Saldo anggota/keluarga yang utuh ada di transaction_logic
/// (memberBalance/familyBalance, termasuk saldo awal).
int balanceOf(Iterable<TransactionModel> transactions) {
  var total = 0;
  for (final t in transactions) {
    if (t.isIncome) total += t.amount;
    if (t.isExpense) total -= t.amount;
  }
  return total;
}

/// Periode pembanding tepat sebelum [start]-[end]: bulan kalender
/// sebelumnya bila rentangnya satu bulan penuh, selain itu rentang
/// sepanjang yang sama yang berakhir sehari sebelum [start].
(DateTime, DateTime) previousReportRange(DateTime start, DateTime end) {
  final startDay = DateTime(start.year, start.month, start.day);
  final endDay = DateTime(end.year, end.month, end.day);
  final isFullMonth =
      startDay.day == 1 &&
      endDay == DateTime(startDay.year, startDay.month + 1, 0);
  if (isFullMonth) {
    return (
      DateTime(startDay.year, startDay.month - 1, 1),
      DateTime(startDay.year, startDay.month, 0),
    );
  }
  final days = endDay.difference(startDay).inDays + 1;
  final prevEnd = startDay.subtract(const Duration(days: 1));
  return (prevEnd.subtract(Duration(days: days - 1)), prevEnd);
}

double? _changePercent(int current, int previous) =>
    previous == 0 ? null : (current - previous) / previous * 100;

List<CategoryTotal> _sortedCategories(Map<String, int> totals) {
  final list = totals.entries.map((e) => CategoryTotal(e.key, e.value)).toList()
    ..sort((a, b) {
      final byAmount = b.amount.compareTo(a.amount);
      return byAmount != 0 ? byAmount : a.categoryId.compareTo(b.categoryId);
    });
  return list;
}

/// Ringkasan transaksi dalam rentang [start] sampai [end] (inklusif),
/// dihitung di client dari semua transaksi keluarga. Fungsi murni
/// agar bisa di-unit-test tanpa Firebase. [memberIds] memastikan
/// anggota tanpa transaksi tetap muncul dengan angka nol.
AnalyticsData summarizeTransactions(
  List<TransactionModel> transactions,
  DateTime start,
  DateTime end, {
  List<String> memberIds = const [],
}) {
  final startDay = DateTime(start.year, start.month, start.day);
  final endDay = DateTime(end.year, end.month, end.day, 23, 59, 59);
  bool inRange(TransactionModel t, DateTime from, DateTime to) =>
      !t.date.isBefore(from) && !t.date.isAfter(to);

  var totalIncome = 0;
  var totalExpense = 0;
  final expenseByCategory = <String, int>{};
  final incomeByCategory = <String, int>{};
  final incomeByMember = <String, int>{for (final id in memberIds) id: 0};
  final expenseByMember = <String, int>{for (final id in memberIds) id: 0};
  final expenses = <TransactionModel>[];

  for (final t in transactions) {
    if (t.isTransfer || !inRange(t, startDay, endDay)) continue;
    if (t.isIncome) {
      totalIncome += t.amount;
      incomeByCategory[t.categoryId] =
          (incomeByCategory[t.categoryId] ?? 0) + t.amount;
      incomeByMember[t.forMemberId] =
          (incomeByMember[t.forMemberId] ?? 0) + t.amount;
      expenseByMember.putIfAbsent(t.forMemberId, () => 0);
    } else {
      totalExpense += t.amount;
      expenseByCategory[t.categoryId] =
          (expenseByCategory[t.categoryId] ?? 0) + t.amount;
      expenseByMember[t.forMemberId] =
          (expenseByMember[t.forMemberId] ?? 0) + t.amount;
      incomeByMember.putIfAbsent(t.forMemberId, () => 0);
      expenses.add(t);
    }
  }

  final (prevStart, prevEnd) = previousReportRange(start, end);
  final prevEndDay = DateTime(
    prevEnd.year,
    prevEnd.month,
    prevEnd.day,
    23,
    59,
    59,
  );
  var previousIncome = 0;
  var previousExpense = 0;
  for (final t in transactions) {
    if (t.isTransfer || !inRange(t, prevStart, prevEndDay)) continue;
    if (t.isIncome) {
      previousIncome += t.amount;
    } else {
      previousExpense += t.amount;
    }
  }

  final memberTotals =
      incomeByMember.keys
          .map(
            (id) => MemberTotal(
              id,
              incomeByMember[id] ?? 0,
              expenseByMember[id] ?? 0,
            ),
          )
          .toList()
        ..sort((a, b) {
          final byExpense = b.expense.compareTo(a.expense);
          if (byExpense != 0) return byExpense;
          final byIncome = b.income.compareTo(a.income);
          return byIncome != 0 ? byIncome : a.memberId.compareTo(b.memberId);
        });

  expenses.sort((a, b) {
    final byAmount = b.amount.compareTo(a.amount);
    if (byAmount != 0) return byAmount;
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });

  final balance = totalIncome - totalExpense;
  final durationDays = endDay.difference(startDay).inDays + 1;

  return AnalyticsData(
    totalIncome: totalIncome,
    totalExpense: totalExpense,
    balance: balance,
    avgDailySpending: durationDays > 0 ? totalExpense / durationDays : 0,
    savingsPercentage: totalIncome > 0 ? (balance / totalIncome) * 100 : 0,
    expenseCategories: _sortedCategories(expenseByCategory),
    incomeCategories: _sortedCategories(incomeByCategory),
    memberTotals: memberTotals,
    largestExpenses: expenses.take(5).toList(),
    previousIncome: previousIncome,
    previousExpense: previousExpense,
    incomeChangePercent: _changePercent(totalIncome, previousIncome),
    expenseChangePercent: _changePercent(totalExpense, previousExpense),
  );
}

/// Rentang tanggal periode laporan terpilih.
(DateTime, DateTime) reportRange(
  TimeRangeOption option,
  DateTimeRange? custom,
  DateTime now,
) {
  return switch (option) {
    TimeRangeOption.thisMonth => (
      DateTime(now.year, now.month, 1),
      DateTime(now.year, now.month + 1, 0),
    ),
    TimeRangeOption.lastMonth => (
      DateTime(now.year, now.month - 1, 1),
      DateTime(now.year, now.month, 0),
    ),
    TimeRangeOption.custom when custom != null => (custom.start, custom.end),
    TimeRangeOption.custom => (
      DateTime(now.year, now.month, 1),
      DateTime(now.year, now.month + 1, 0),
    ),
  };
}

/// Provider analitik: mendengarkan transaksi, anggota, dan pilihan
/// periode, lalu menghitung ulang ringkasannya di client.
final analyticsProvider = Provider<AsyncValue<AnalyticsData>>((ref) {
  final transactionsAsync = ref.watch(transactionsProvider);
  final members = ref.watch(membersProvider).value ?? [];
  final timeOption = ref.watch(reportTimeRangeProvider);
  final customRange = ref.watch(reportCustomRangeProvider);

  return transactionsAsync.when(
    data: (transactions) {
      final (start, end) = reportRange(timeOption, customRange, DateTime.now());
      return AsyncValue.data(
        summarizeTransactions(
          transactions,
          start,
          end,
          memberIds: members.map((m) => m.id).toList(),
        ),
      );
    },
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
  );
});
