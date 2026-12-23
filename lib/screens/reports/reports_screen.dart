import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../providers/analytics_provider.dart';
import 'report_charts.dart';

/// Halaman Report / Analytics
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  /// Menangani aksi pick custom date dari material framework ke Riverpod Provider state
  Future<void> _pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(
        start: DateTime(now.year, now.month, 1),
        end: DateTime(now.year, now.month + 1, 0),
      ),
    );

    if (picked != null) {
      ref.read(reportTimeRangeProvider.notifier).state = TimeRangeOption.custom;
      ref.read(reportCustomRangeProvider.notifier).state = picked;
    } else {
      // rollback back if they cancel picking
      if (ref.read(reportCustomRangeProvider) == null) {
        ref.read(reportTimeRangeProvider.notifier).state =
            TimeRangeOption.thisMonth;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Membaca state async data analytics siap pakai
    final analyticsAsync = ref.watch(analyticsProvider);
    final timeOption = ref.watch(reportTimeRangeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan & Analitik'), elevation: 0),
      body: Column(
        children: [
          // 1. Selector Date Range Segment
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Icon(Icons.date_range, color: Colors.blueAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<TimeRangeOption>(
                      isExpanded: true,
                      value: timeOption,
                      items: const [
                        DropdownMenuItem(
                          value: TimeRangeOption.thisMonth,
                          child: Text(
                            'Bulan Ini',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DropdownMenuItem(
                          value: TimeRangeOption.lastMonth,
                          child: Text(
                            'Bulan Lalu',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DropdownMenuItem(
                          value: TimeRangeOption.custom,
                          child: Text(
                            'Periode Custom',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val == TimeRangeOption.custom) {
                          _pickCustomRange(context);
                        } else if (val != null) {
                          ref.read(reportTimeRangeProvider.notifier).state =
                              val;
                          // Reset custom memory since user shifted
                          ref.read(reportCustomRangeProvider.notifier).state =
                              null;
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // 2. Main Analytics Canvas
          Expanded(
            child: analyticsAsync.when(
              data: (data) {
                // Konsep Empty State UI Visual jika transaksi kosong di rentang waktu terpilih
                if (data.totalIncome == 0 && data.totalExpense == 0) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.bar_chart,
                          size: 80,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Tidak ada data pada periode ini.',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // A: Monthly Summary Cards (Metric KPI)
                      _buildSummaryMetrics(data),

                      // B: Bar Chart Incomes v Expenses
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24.0,
                          vertical: 16,
                        ),
                        child: Text(
                          'Pemasukan vs Pengeluaran',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IncomeExpenseBar(
                        income: data.totalIncome,
                        expense: data.totalExpense,
                      ),

                      const SizedBox(height: 32),
                      const Divider(height: 32, thickness: 1.5),

                      // C: Category Segment Breakdown (Pie Chart + Legend)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24.0,
                          vertical: 8,
                        ),
                        child: Text(
                          'Distribusi Pengeluaran Kategori',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      CategoryPieSection(
                        categoryBreakdown: data.categoryBreakdown,
                        totalExpense: data.totalExpense,
                      ),
                    ],
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, trace) => Center(
                child: Text('Gagal menghitung analitik: $e\n\n$trace'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Membangun Deretan Kartu Metrik Ringkasan. (Grid atau Column terintegrasi)
  Widget _buildSummaryMetrics(AnalyticsData data) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
      child: Row(
        children: [
          Expanded(
            child: MetricCard(
              title: 'Saldo Bersih',
              value: formatRupiah(data.balance),
              color: data.balance >= 0 ? Colors.green[800]! : Colors.red[800]!,
              icon: Icons.account_balance_wallet,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              children: [
                MetricCard(
                  title: 'Rata-Rata Harian',
                  value: formatRupiah(data.avgDailySpending.round()),
                  color: Colors.red[700]!,
                  icon: Icons.money_off,
                  isSmall: true,
                ),
                const SizedBox(height: 8),
                MetricCard(
                  title: 'Rasio Tabungan',
                  value: '${data.savingsPercentage.toStringAsFixed(1)}%',
                  color: data.savingsPercentage >= 20
                      ? Colors.green[600]!
                      : Colors.blueGrey,
                  icon: Icons.savings,
                  isSmall: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
