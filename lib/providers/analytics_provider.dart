import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../models/transaction_model.dart';
import 'transaction_provider.dart';

/// Enum time range untuk laporan
enum TimeRangeOption { thisMonth, lastMonth, custom }

/// Provider state tipe seleksi dropdown laporan
final reportTimeRangeProvider = StateProvider<TimeRangeOption>(
  (ref) => TimeRangeOption.thisMonth,
);

/// Provider penahan Custom DateRange picker saat 'custom' dipilih
final reportCustomRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

/// Hasil perhitungan laporan. Total uang bilangan bulat rupiah;
/// rata-rata dan persentase memang pecahan.
class AnalyticsData {
  final int totalIncome;
  final int totalExpense;
  final int balance;
  final double avgDailySpending;
  final double savingsPercentage;
  final Map<DateTime, Map<String, int>> dailyTrends;
  final Map<String, int> categoryBreakdown;

  const AnalyticsData({
    required this.totalIncome,
    required this.totalExpense,
    required this.balance,
    required this.avgDailySpending,
    required this.savingsPercentage,
    required this.dailyTrends,
    required this.categoryBreakdown,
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

/// Ringkasan transaksi dalam rentang [start] sampai [end] (inklusif).
/// Fungsi murni agar bisa di-unit-test tanpa Firebase.
AnalyticsData summarizeTransactions(
  List<TransactionModel> transactions,
  DateTime start,
  DateTime end,
) {
  final startDay = DateTime(start.year, start.month, start.day);
  final endDay = DateTime(end.year, end.month, end.day, 23, 59, 59);
  final filtered = transactions
      .where((t) => !t.date.isBefore(startDay) && !t.date.isAfter(endDay))
      .toList();

  var totalIncome = 0;
  var totalExpense = 0;
  final categoryBreakdown = <String, int>{};
  for (final t in filtered) {
    if (t.isIncome) {
      totalIncome += t.amount;
    } else if (t.isExpense) {
      // Transfer bukan pengeluaran keluarga.
      totalExpense += t.amount;
      categoryBreakdown[t.categoryId] =
          (categoryBreakdown[t.categoryId] ?? 0) + t.amount;
    }
  }

  final balance = totalIncome - totalExpense;
  final durationDays = endDay.difference(startDay).inDays + 1;

  // Tren harian, hari tanpa transaksi tetap muncul dengan nilai 0.
  final dailyTrends = <DateTime, Map<String, int>>{
    for (var i = 0; i < durationDays; i++)
      DateTime(startDay.year, startDay.month, startDay.day + i): {
        'income': 0,
        'expense': 0,
      },
  };
  for (final t in filtered) {
    if (t.isTransfer) continue;
    final key = DateTime(t.date.year, t.date.month, t.date.day);
    final day = dailyTrends[key];
    if (day == null) continue;
    final kind = t.isIncome ? 'income' : 'expense';
    day[kind] = day[kind]! + t.amount;
  }

  return AnalyticsData(
    totalIncome: totalIncome,
    totalExpense: totalExpense,
    balance: balance,
    avgDailySpending: durationDays > 0 ? totalExpense / durationDays : 0,
    savingsPercentage: totalIncome > 0 ? (balance / totalIncome) * 100 : 0,
    dailyTrends: dailyTrends,
    categoryBreakdown: categoryBreakdown,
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

/// Provider analitik: mendengarkan transaksi dan pilihan periode,
/// lalu menghitung ulang ringkasannya.
final analyticsProvider = Provider<AsyncValue<AnalyticsData>>((ref) {
  final transactionsAsync = ref.watch(transactionsProvider);
  final timeOption = ref.watch(reportTimeRangeProvider);
  final customRange = ref.watch(reportCustomRangeProvider);

  return transactionsAsync.when(
    data: (transactions) {
      final (start, end) = reportRange(timeOption, customRange, DateTime.now());
      return AsyncValue.data(summarizeTransactions(transactions, start, end));
    },
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
  );
});
