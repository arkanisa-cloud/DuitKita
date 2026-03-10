import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import '../../providers/analytics_provider.dart';
import '../../providers/transaction_provider.dart';

/// Halaman Report / Analytics
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  // Rupiah Formatter Setup
  final _currencyFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  /// Helper Color Caching untuk deterministik warna section pie chart berdasarkan index list kategori
  final List<Color> _chartColors = [
    Colors.blue,
    Colors.orange,
    Colors.purple,
    Colors.pink,
    Colors.teal,
    Colors.amber,
    Colors.indigo,
    Colors.lime,
    Colors.brown,
  ];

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
          ref.read(reportTimeRangeProvider.notifier).state = TimeRangeOption.thisMonth;
       }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Membaca state async data analytics siap pakai
    final analyticsAsync = ref.watch(analyticsProvider);
    final timeOption = ref.watch(reportTimeRangeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan & Analitik'),
        elevation: 0,
      ),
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
                          child: Text('Bulan Ini', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        DropdownMenuItem(
                          value: TimeRangeOption.lastMonth,
                          child: Text('Bulan Lalu', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        DropdownMenuItem(
                          value: TimeRangeOption.custom,
                          child: Text('Periode Custom', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                      onChanged: (val) {
                        if (val == TimeRangeOption.custom) {
                           _pickCustomRange(context);
                        } else if (val != null) {
                           ref.read(reportTimeRangeProvider.notifier).state = val;
                           // Reset custom memory since user shifted
                           ref.read(reportCustomRangeProvider.notifier).state = null;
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
                         Icon(Icons.bar_chart, size: 80, color: Colors.grey[300]),
                         const SizedBox(height: 16),
                         Text('Tidak ada data pada periode ini.', style: TextStyle(color: Colors.grey[600], fontSize: 16)),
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
                          padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
                          child: Text('Pemasukan vs Pengeluaran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        _buildIncomeVsExpenseBar(data.totalIncome, data.totalExpense),

                        const SizedBox(height: 32),
                        const Divider(height: 32, thickness: 1.5),

                        // C: Category Segment Breakdown (Pie Chart + Legend)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 8),
                          child: Text('Distribusi Pengeluaran Kategori', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        _buildCategoryPieChartSection(data.categoryBreakdown, data.totalExpense),

                     ],
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, trace) => Center(child: Text('Gagal menghitung analitik: $e\n\n$trace')),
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
              child: _MetricCard(
                title: 'Saldo Bersih',
                value: _currencyFormatter.format(data.balance),
                color: data.balance >= 0 ? Colors.green[800]! : Colors.red[800]!,
                icon: Icons.account_balance_wallet,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                children: [
                  _MetricCard(
                    title: 'Rata-Rata Harian',
                    value: _currencyFormatter.format(data.avgDailySpending),
                    color: Colors.red[700]!,
                    icon: Icons.money_off,
                    isSmall: true,
                  ),
                  const SizedBox(height: 8),
                  _MetricCard(
                    title: 'Rasio Tabungan',
                    value: '${data.savingsPercentage.toStringAsFixed(1)}%',
                    color: data.savingsPercentage >= 20 ? Colors.green[600]! : Colors.blueGrey,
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

  /// Membangun grafik batang ganda Pemasukan vs Pengeluaran.
  Widget _buildIncomeVsExpenseBar(double income, double expense) {
    // Membutuhkan limit max agar chart memiliki rongga yang proporsional di atas (buffer 20%)
    final maxY = (income > expense ? income : expense) * 1.2;

    return AspectRatio(
      aspectRatio: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY == 0 ? 1000 : maxY,
            barTouchData: BarTouchData(
               touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => Colors.blueGrey,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                   return BarTooltipItem(
                     _currencyFormatter.format(rod.toY), // Transform hover UI with Rupiah Formatter
                     const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)
                   );
                }
               ),
            ),
            titlesData: FlTitlesData(
              show: true,
               bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (double value, TitleMeta meta) {
                    const style = TextStyle(fontWeight: FontWeight.bold, fontSize: 14);
                    Widget text;
                    switch (value.toInt()) {
                      case 0: text = const Text('Pemasukan', style: style); break;
                      case 1: text = const Text('Pengeluaran', style: style); break;
                      default: text = const Text(''); break;
                    }
                    return SideTitleWidget(space: 16, meta: meta, child: text);
                  },
                ),
              ),
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)), // Hide raw nominals (keeps it clean)
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY > 0 ? (maxY / 4) : 1000,
              getDrawingHorizontalLine: (val) => FlLine(color: Colors.grey[300], strokeWidth: 1),
            ),
            barGroups: [
               BarChartGroupData(
                x: 0,
                barRods: [
                  BarChartRodData(
                    toY: income, 
                    color: Colors.green,
                    width: 32,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ]
               ),
               BarChartGroupData(
                x: 1,
                barRods: [
                  BarChartRodData(
                    toY: expense, 
                    color: Colors.red,
                    width: 32,
                     borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ]
               ),
            ]
          ),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutBack,
        ),
      ),
    );
  }

  /// Membangun chart pie menggunakan persimpangan list categories yang sedang di observe oleh Provider asli (category Breakdown).
  Widget _buildCategoryPieChartSection(Map<String, double> categoryBreakdown, double totalExpense) {
     if (categoryBreakdown.isEmpty || totalExpense == 0) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Text('Tidak ada pengeluaran untuk dianalsis.'),
          ),
        );
     }

     return Consumer( // Wrap via localized Consumer to read `categoriesProvider` dynamically bridging category data inside pie widget
       builder: (context, ref, child) {
          final categoriesList = ref.watch(categoriesProvider).value ?? [];
          
          // Mapping breakdown id menjadi record objek kategori
          List<PieChartSectionData> pieSections = [];
          List<Widget> legendRows = [];
          
          int colorIndex = 0;
          categoryBreakdown.forEach((catId, amount) {
             // Temukan metadata nama dengan reaktif list
             final categoryLabel = categoriesList.firstWhere(
               (c) => c.id == catId, 
               orElse: () => throw Error(),
             );
             // Fail safe name catch
             String finalName = 'Terhapus';
             try { finalName = categoryLabel.name; } catch (_) {}

             final color = _chartColors[colorIndex % _chartColors.length];
             colorIndex++;
             
             final percentage = (amount / totalExpense) * 100;

             // Rakit chart Pie logic
             pieSections.add(
                PieChartSectionData(
                  color: color,
                  value: amount,
                  title: '${percentage.toStringAsFixed(1)}%',
                  radius: 70,
                  titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  titlePositionPercentageOffset: 0.6,
                ),
             );
             
             // Rakit visualisasi list Legend UI bawah
             legendRows.add(
               Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                     children: [
                       Container(width: 16, height: 16, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                       const SizedBox(width: 8),
                       Expanded(child: Text(finalName, style: const TextStyle(fontWeight: FontWeight.w600))),
                       Text(_currencyFormatter.format(amount), style: TextStyle(color: Colors.grey[800])),
                       const SizedBox(width: 8),
                       Text('(${percentage.toStringAsFixed(1)}%)', style: const TextStyle(fontWeight: FontWeight.bold)),
                     ],
                  ),
               )
             );
          });

          return Column(
            children: [
               // Komponen Canvas fl_chart
               SizedBox(
                 height: 250,
                 child: PieChart(
                    PieChartData(
                       sections: pieSections,
                       centerSpaceRadius: 50,
                       sectionsSpace: 4,
                       startDegreeOffset: 180,
                    ),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCirc,
                 ),
               ),
               // Legenda
               Padding(
                 padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                 child: Column(children: legendRows),
               )
            ],
          );
       },
     );
  }
}

/// Utility Class Container Metrik
class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;
  final bool isSmall;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(isSmall ? 12.0 : 20.0),
      decoration: BoxDecoration(
         color: color.withOpacity(0.1),
         borderRadius: BorderRadius.circular(16),
         border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         mainAxisAlignment: MainAxisAlignment.center,
         children: [
           Row(
             children: [
               Icon(icon, color: color, size: isSmall ? 18 : 24),
               const SizedBox(width: 8),
               Expanded(
                 child: Text(
                   title, 
                   style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: isSmall ? 12 : 14),
                   maxLines: 1,
                   overflow: TextOverflow.ellipsis,
                 ),
               ),
             ],
           ),
           SizedBox(height: isSmall ? 8 : 16),
           Text(
             value, 
             style: TextStyle(
               color: color, 
               fontWeight: FontWeight.bold, 
               fontSize: isSmall ? 16 : 22,
             ),
             maxLines: 1,
             overflow: TextOverflow.clip,
           ),
         ],
      ),
    );
  }
}
