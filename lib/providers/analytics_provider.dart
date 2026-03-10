import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'transaction_provider.dart';

/// Enum time range untuk laporan
enum TimeRangeOption { thisMonth, lastMonth, custom }

/// Provider state tipe seleksi drop drown laporan
final reportTimeRangeProvider = StateProvider<TimeRangeOption>((ref) => TimeRangeOption.thisMonth);

/// Provider penahan Custom DateRange picker saat 'custom' didefinisikan
final reportCustomRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

/// Helper model yang membungkus hasil perhitungan data mentah menjadi bentuk agnostik
class AnalyticsData {
  final double totalIncome;
  final double totalExpense;
  final double balance;
  final double avgDailySpending;
  final double savingsPercentage;
  final Map<DateTime, Map<String, double>> dailyTrends;
  final Map<String, double> categoryBreakdown;

  AnalyticsData({
    required this.totalIncome,
    required this.totalExpense,
    required this.balance,
    required this.avgDailySpending,
    required this.savingsPercentage,
    required this.dailyTrends,
    required this.categoryBreakdown,
  });
}

/// Provider sentral untuk Analytics Data.
/// Ia mendengarkan reaktif terhadap transactionsProvider dan parameter filter waktu.
/// Setiap kali transactions di database berubah, data baru dikalkulasi ulang sebelum menggapai UI layer!
final analyticsProvider = Provider<AsyncValue<AnalyticsData>>((ref) {
  final transactionsAsync = ref.watch(transactionsProvider);
  final timeOption = ref.watch(reportTimeRangeProvider);
  final customRange = ref.watch(reportCustomRangeProvider);

  return transactionsAsync.when(
    data: (transactions) {
      final now = DateTime.now();
      DateTime startDate;
      DateTime endDate;

      // 1. Tentukan Time Range Filtering
      if (timeOption == TimeRangeOption.thisMonth) {
        startDate = DateTime(now.year, now.month, 1);
        endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
      } else if (timeOption == TimeRangeOption.lastMonth) {
        startDate = DateTime(now.year, now.month - 1, 1);
        endDate = DateTime(now.year, now.month, 0, 23, 59, 59);
      } else {
        if (customRange != null) {
          startDate = customRange.start;
          endDate = DateTime(customRange.end.year, customRange.end.month, customRange.end.day, 23, 59, 59);
        } else {
          // Jika memilih custom tapi valuenya null, biarkan saja kembali ke current month as default safe-zone.
          startDate = DateTime(now.year, now.month, 1);
          endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        }
      }

      // 2. Lakukan Filter 
      final filteredTransactions = transactions.where((t) {
        return t.date.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
               t.date.isBefore(endDate.add(const Duration(seconds: 1)));
      }).toList();

      // 3. Kalkulasi Metrics Dasar
      double totalInc = 0;
      double totalExp = 0;

      for (var t in filteredTransactions) {
        if (t.isIncome) {
           totalInc += t.amount;
        } else if (t.isExpense) {
           totalExp += t.amount;
        }
      }

      final balance = totalInc - totalExp;
      
      // Menghitung savings percentage: ratio persentase saldo dari total income yang ada
      final savingsPercentage = totalInc > 0 ? (balance / totalInc) * 100 : 0.0;

      // Menghitung rata-rata pengeluaran harian
      final durationDays = endDate.difference(startDate).inDays + 1;
      final avgDaily = durationDays > 0 ? (totalExp / durationDays) : totalExp;

      // 4. Kalkulasi Trend Harian (Untuk Bar Chart)
      // Struktur Data: Map<DateTime_NoTime, Map<'income'|'expense', amount>>
      final Map<DateTime, Map<String, double>> trends = {};
      
      // Buat range tanggal kosong untuk konsistensi di chart walaupun harinya nol transaksi.
      for (int i = 0; i < durationDays; i++) {
        final d = startDate.add(Duration(days: i));
        final keyDate = DateTime(d.year, d.month, d.day);
        trends[keyDate] = {'income': 0.0, 'expense': 0.0};
      }
      
      for (var t in filteredTransactions) {
        final keyDate = DateTime(t.date.year, t.date.month, t.date.day);
        if (trends.containsKey(keyDate)) {
          if (t.isIncome) {
             trends[keyDate]!['income'] = (trends[keyDate]!['income'] ?? 0) + t.amount;
          } else {
             trends[keyDate]!['expense'] = (trends[keyDate]!['expense'] ?? 0) + t.amount;
          }
        }
      }

      // 5. Kalkulasi Breakdown Category Khusus Pengeluaran (Untuk Pie Chart)
      final Map<String, double> categoryBd = {};
      for (var t in filteredTransactions.where((e) => e.isExpense)) {
          categoryBd[t.categoryId] = (categoryBd[t.categoryId] ?? 0) + t.amount;
      }

      return AsyncValue.data(AnalyticsData(
        totalIncome: totalInc,
        totalExpense: totalExp,
        balance: balance,
        avgDailySpending: avgDaily,
        savingsPercentage: savingsPercentage,
        dailyTrends: trends,
        categoryBreakdown: categoryBd,
      ));
    },
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
  );
});
