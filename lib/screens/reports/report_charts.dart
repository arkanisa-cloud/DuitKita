import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../providers/transaction_provider.dart';

const _chartColors = [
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

/// Kartu metrik ringkasan laporan.
class MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;
  final bool isSmall;

  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(isSmall ? 12 : 20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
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
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: isSmall ? 12 : 14,
                  ),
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

/// Grafik batang pemasukan vs pengeluaran periode terpilih.
class IncomeExpenseBar extends StatelessWidget {
  final int income;
  final int expense;

  const IncomeExpenseBar({
    super.key,
    required this.income,
    required this.expense,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = income > expense ? income : expense;
    final maxY = maxValue == 0 ? 1000.0 : maxValue * 1.2;

    return AspectRatio(
      aspectRatio: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY,
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => Colors.blueGrey,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  return BarTooltipItem(
                    formatRupiah(rod.toY.round()),
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) {
                    const style = TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    );
                    final text = switch (value.toInt()) {
                      0 => const Text('Pemasukan', style: style),
                      1 => const Text('Pengeluaran', style: style),
                      _ => const Text(''),
                    };
                    return SideTitleWidget(space: 16, meta: meta, child: text);
                  },
                ),
              ),
              leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
            ),
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: maxY / 4,
              getDrawingHorizontalLine: (val) =>
                  FlLine(color: Colors.grey[300], strokeWidth: 1),
            ),
            barGroups: [
              BarChartGroupData(
                x: 0,
                barRods: [
                  BarChartRodData(
                    toY: income.toDouble(),
                    color: Colors.green,
                    width: 32,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                ],
              ),
              BarChartGroupData(
                x: 1,
                barRods: [
                  BarChartRodData(
                    toY: expense.toDouble(),
                    color: Colors.red,
                    width: 32,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                ],
              ),
            ],
          ),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutBack,
        ),
      ),
    );
  }
}

/// Pie pengeluaran per kategori beserta legendanya. Kategori terarsip
/// tetap tampil namanya agar laporan lama tidak rusak.
class CategoryPieSection extends ConsumerWidget {
  final Map<String, int> categoryBreakdown;
  final int totalExpense;

  const CategoryPieSection({
    super.key,
    required this.categoryBreakdown,
    required this.totalExpense,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (categoryBreakdown.isEmpty || totalExpense == 0) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Tidak ada pengeluaran untuk dianalisis.'),
        ),
      );
    }

    final categories = ref.watch(categoriesProvider).value ?? [];
    final pieSections = <PieChartSectionData>[];
    final legendRows = <Widget>[];
    var colorIndex = 0;

    for (final entry in categoryBreakdown.entries) {
      final name =
          categories.where((c) => c.id == entry.key).firstOrNull?.name ??
          'Kategori lama';
      final color = _chartColors[colorIndex % _chartColors.length];
      colorIndex++;
      final percentage = (entry.value / totalExpense) * 100;

      pieSections.add(
        PieChartSectionData(
          color: color,
          value: entry.value.toDouble(),
          title: '${percentage.toStringAsFixed(1)}%',
          radius: 70,
          titleStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          titlePositionPercentageOffset: 0.6,
        ),
      );
      legendRows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                formatRupiah(entry.value),
                style: TextStyle(color: Colors.grey[800]),
              ),
              const SizedBox(width: 8),
              Text(
                '(${percentage.toStringAsFixed(1)}%)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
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
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(children: legendRows),
        ),
      ],
    );
  }
}
