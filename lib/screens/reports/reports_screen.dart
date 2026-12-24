import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/duit_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/money.dart';
import '../../core/transaction_logic.dart';
import '../../models/category_model.dart';
import '../../models/member_model.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../transactions/add_transaction_screen.dart';
import '../transactions/transaction_detail_screen.dart';

/// Laporan acuan 04: ringkasan masuk/keluar/selisih, bar horizontal
/// terurut berlabel langsung (nama, nominal, persen) untuk kategori
/// dan anggota, pengeluaran terbesar, dan perbandingan periode.
/// Tanpa pie. Transfer tidak masuk hitungan.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  Future<void> _pickCustomRange(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(
        start: DateTime(now.year, now.month, 1),
        end: DateTime(now.year, now.month + 1, 0),
      ),
      helpText: 'Pilih rentang tanggal laporan',
      saveText: 'Pakai',
    );
    if (picked != null) {
      ref.read(reportCustomRangeProvider.notifier).state = picked;
      ref.read(reportTimeRangeProvider.notifier).state = TimeRangeOption.custom;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(analyticsProvider);
    final timeOption = ref.watch(reportTimeRangeProvider);
    final customRange = ref.watch(reportCustomRangeProvider);
    final members = ref.watch(membersProvider).value ?? [];
    final categories = ref.watch(categoriesProvider).value ?? [];
    final now = DateTime.now();
    final (start, end) = reportRange(timeOption, customRange, now);
    final periodLabel = switch (timeOption) {
      TimeRangeOption.thisMonth => formatBulanTahun(now),
      TimeRangeOption.lastMonth => formatBulanTahun(
        DateTime(now.year, now.month - 1),
      ),
      TimeRangeOption.custom =>
        '${formatTanggalSingkat(start)} - ${formatTanggalSingkat(end)}',
    };

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          PageHeader(
            title: 'Laporan',
            trailing: TextButton(
              onPressed: () => _pickCustomRange(context, ref),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text(periodLabel)),
                  const DuitIcon(
                    DuitIconKind.chevronRight,
                    size: 18,
                    color: DuitColors.blue,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PeriodChip(
                  label: 'Bulan ini',
                  selected: timeOption == TimeRangeOption.thisMonth,
                  onTap: () {
                    ref.read(reportTimeRangeProvider.notifier).state =
                        TimeRangeOption.thisMonth;
                    ref.read(reportCustomRangeProvider.notifier).state = null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PeriodChip(
                  label: 'Bulan lalu',
                  selected: timeOption == TimeRangeOption.lastMonth,
                  onTap: () {
                    ref.read(reportTimeRangeProvider.notifier).state =
                        TimeRangeOption.lastMonth;
                    ref.read(reportCustomRangeProvider.notifier).state = null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PeriodChip(
                  label: 'Pilih tanggal',
                  selected: timeOption == TimeRangeOption.custom,
                  onTap: () => _pickCustomRange(context, ref),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          analyticsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => FriendlyState(
              icon: Icons.cloud_off,
              title: 'Laporan belum termuat',
              message: 'Periksa koneksi lalu coba lagi.',
              actionLabel: 'Coba lagi',
              onAction: () => ref.invalidate(transactionsProvider),
            ),
            data: (data) {
              if (data.totalIncome == 0 && data.totalExpense == 0) {
                return FriendlyState(
                  icon: Icons.bar_chart,
                  title: 'Belum ada data',
                  message:
                      'Tidak ada pemasukan atau pengeluaran pada '
                      'periode ini. Coba periode lain, atau catat '
                      'transaksi pertama keluarga.',
                  actionLabel: 'Catat transaksi',
                  onAction: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddTransactionScreen(),
                    ),
                  ),
                );
              }
              return _ReportBody(
                data: data,
                members: members,
                categories: categories,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  final AnalyticsData data;
  final List<MemberModel> members;
  final List<CategoryModel> categories;

  const _ReportBody({
    required this.data,
    required this.members,
    required this.categories,
  });

  MemberModel? _member(String id) =>
      members.where((m) => m.id == id).firstOrNull;

  CategoryModel? _category(String id) =>
      categories.where((c) => c.id == id).firstOrNull;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SummaryCard(data: data),
        const SizedBox(height: 20),
        const _SectionTitle('Ringkasan periode'),
        const SizedBox(height: 10),
        DuitCard(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: Column(
            children: [
              _InfoRow(
                label: 'Sisa periode ini',
                value: signedRupiah(data.balance, isIncome: data.balance >= 0),
              ),
              _InfoRow(
                label: 'Rata-rata pengeluaran per hari',
                value: formatRupiah(data.avgDailySpending.round()),
              ),
              _InfoRow(
                label: 'Persentase tabungan',
                value: data.totalIncome == 0
                    ? 'Belum bisa dihitung'
                    : '${data.savingsPercentage.round()}% dari pemasukan',
              ),
              _InfoRow(
                label: 'Pemasukan dibanding periode sebelumnya',
                value: _comparison(
                  data.totalIncome,
                  data.previousIncome,
                  data.incomeChangePercent,
                ),
              ),
              _InfoRow(
                label: 'Pengeluaran dibanding periode sebelumnya',
                value: _comparison(
                  data.totalExpense,
                  data.previousExpense,
                  data.expenseChangePercent,
                ),
                last: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Pengeluaran per kategori'),
        const SizedBox(height: 10),
        _CategoryBars(
          totals: data.expenseCategories,
          total: data.totalExpense,
          emptyText: 'Belum ada pengeluaran pada periode ini.',
          categoryOf: _category,
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Pemasukan per kategori'),
        const SizedBox(height: 10),
        _CategoryBars(
          totals: data.incomeCategories,
          total: data.totalIncome,
          emptyText: 'Belum ada pemasukan pada periode ini.',
          categoryOf: _category,
        ),
        const SizedBox(height: 20),
        const _SectionTitle(
          'Per anggota',
          subtitle: 'Terurut dari pengeluaran terbesar',
        ),
        const SizedBox(height: 10),
        _MemberBars(data: data, memberOf: _member),
        const SizedBox(height: 20),
        const _SectionTitle('Pengeluaran terbesar'),
        const SizedBox(height: 10),
        if (data.largestExpenses.isEmpty)
          const DuitCard(
            padding: EdgeInsets.all(20),
            child: Text(
              'Belum ada pengeluaran pada periode ini.',
              style: TextStyle(fontSize: 15, color: DuitColors.muted),
            ),
          )
        else
          DuitCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            child: Column(
              children: [
                for (var i = 0; i < data.largestExpenses.length; i++)
                  _LargestRow(
                    rank: i + 1,
                    title:
                        _category(data.largestExpenses[i].categoryId)?.name ??
                        'Kategori lama',
                    subtitle: [
                      _member(data.largestExpenses[i].forMemberId)?.name ??
                          'Keluarga',
                      formatTanggalSingkat(data.largestExpenses[i].date),
                      if (data.largestExpenses[i].note.isNotEmpty)
                        data.largestExpenses[i].note,
                    ].join(' • '),
                    amount: data.largestExpenses[i].amount,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TransactionDetailScreen(
                          transactionId: data.largestExpenses[i].id,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  String _comparison(int current, int previous, double? percent) {
    if (percent == null) {
      return current == 0
          ? 'Belum ada pada dua periode ini'
          : 'Baru ada pada periode ini';
    }
    final rounded = percent.round();
    final word = rounded > 0
        ? 'Naik $rounded%'
        : rounded < 0
        ? 'Turun ${-rounded}%'
        : 'Sama seperti';
    return '$word dari ${formatRupiah(previous)}';
  }
}

class _SummaryCard extends StatelessWidget {
  final AnalyticsData data;
  const _SummaryCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DuitColors.blue,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x261565C0),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -52,
              bottom: -66,
              child: Container(
                width: 110,
                height: 110,
                decoration: const BoxDecoration(
                  color: DuitColors.motif,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 15),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryFigure(
                          label: 'Masuk',
                          value: signedRupiah(data.totalIncome, isIncome: true),
                        ),
                      ),
                      Expanded(
                        child: _SummaryFigure(
                          label: 'Keluar',
                          value: signedRupiah(
                            data.totalExpense,
                            isIncome: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(color: Color(0x59FFFFFF)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Selisih periode ini',
                          style: TextStyle(
                            fontSize: 13,
                            color: DuitColors.onBlueMuted,
                          ),
                        ),
                      ),
                      Text(
                        signedRupiah(data.balance, isIncome: data.balance >= 0),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBars extends StatelessWidget {
  final List<CategoryTotal> totals;
  final int total;
  final String emptyText;
  final CategoryModel? Function(String id) categoryOf;

  const _CategoryBars({
    required this.totals,
    required this.total,
    required this.emptyText,
    required this.categoryOf,
  });

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) {
      return DuitCard(
        padding: const EdgeInsets.all(20),
        child: Text(
          emptyText,
          style: const TextStyle(fontSize: 15, color: DuitColors.muted),
        ),
      );
    }
    final maxAmount = totals.first.amount;
    return DuitCard(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(
        children: [
          for (var i = 0; i < totals.length; i++)
            _BarRow(
              label: categoryOf(totals[i].categoryId)?.name ?? 'Kategori lama',
              value: formatRupiah(totals[i].amount),
              percent: total == 0 ? 0 : totals[i].amount / total * 100,
              // Panjang bar terhadap kategori terbesar, seperti acuan 04;
              // persen di label adalah bagian dari total.
              fraction: maxAmount == 0 ? 0 : totals[i].amount / maxAmount,
              color: _categoryColor(categoryOf(totals[i].categoryId), i),
            ),
        ],
      ),
    );
  }

  Color _categoryColor(CategoryModel? category, int index) {
    if (category != null && category.color.isNotEmpty) {
      return parseHexColor(category.color);
    }
    return _barColors[index % _barColors.length];
  }
}

class _MemberBars extends StatelessWidget {
  final AnalyticsData data;
  final MemberModel? Function(String id) memberOf;

  const _MemberBars({required this.data, required this.memberOf});

  @override
  Widget build(BuildContext context) {
    if (data.memberTotals.isEmpty) {
      return const DuitCard(
        padding: EdgeInsets.all(20),
        child: Text(
          'Belum ada anggota pada laporan ini.',
          style: TextStyle(fontSize: 15, color: DuitColors.muted),
        ),
      );
    }
    var maxAmount = 0;
    for (final m in data.memberTotals) {
      if (m.income > maxAmount) maxAmount = m.income;
      if (m.expense > maxAmount) maxAmount = m.expense;
    }
    double fraction(int amount) => maxAmount == 0 ? 0 : amount / maxAmount;
    double share(int amount, int total) =>
        total == 0 ? 0 : amount / total * 100;

    return DuitCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        children: [
          for (var i = 0; i < data.memberTotals.length; i++) ...[
            if (i > 0) const Divider(height: 24),
            Builder(
              builder: (context) {
                final total = data.memberTotals[i];
                final member = memberOf(total.memberId);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (member != null) ...[
                          MemberAvatar(member: member, radius: 16),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            member?.name ?? 'Keluarga',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: DuitColors.ink,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    _BarRow(
                      label: 'Masuk',
                      value: signedRupiah(total.income, isIncome: true),
                      percent: share(total.income, data.totalIncome),
                      fraction: fraction(total.income),
                      color: DuitColors.income,
                      compact: true,
                    ),
                    _BarRow(
                      label: 'Keluar',
                      value: signedRupiah(total.expense, isIncome: false),
                      percent: share(total.expense, data.totalExpense),
                      fraction: fraction(total.expense),
                      color: DuitColors.expense,
                      compact: true,
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Satu bar horizontal berlabel langsung: nama, nominal, persen.
class _BarRow extends StatelessWidget {
  final String label;
  final String value;
  final double percent;
  final double fraction;
  final Color color;
  final bool compact;

  const _BarRow({
    required this.label,
    required this.value,
    required this.percent,
    required this.fraction,
    required this.color,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final percentText = '${percent.round()}%';
    return Semantics(
      label: '$label $value, $percentText',
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 5 : 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: compact ? 13 : 14,
                        fontWeight: compact ? FontWeight.w400 : FontWeight.w700,
                        color: compact ? DuitColors.muted : DuitColors.ink,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: DuitColors.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 38,
                    child: Text(
                      percentText,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13,
                        color: DuitColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: fraction.clamp(0, 1),
                  minHeight: 8,
                  backgroundColor: DuitColors.divider,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LargestRow extends StatelessWidget {
  final int rank;
  final String title;
  final String subtitle;
  final int amount;
  final VoidCallback onTap;

  const _LargestRow({
    required this.rank,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: DuitColors.selectedTint,
                child: Text(
                  '$rank',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: DuitColors.blue,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: DuitColors.muted,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                signedRupiah(amount, isIncome: false),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.expense,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool last;

  const _InfoRow({required this.label, required this.value, this.last = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: last
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: DuitColors.divider)),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: DuitColors.muted),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: DuitColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  const _SectionTitle(this.title, {this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: DuitColors.ink,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: const TextStyle(fontSize: 13, color: DuitColors.muted),
          ),
        ],
      ],
    );
  }
}

const _barColors = [
  Color(0xFF1565C0),
  Color(0xFF6A4C93),
  Color(0xFFC0392B),
  Color(0xFF9C5E10),
  Color(0xFF2E7D5B),
  Color(0xFFB84A6B),
  Color(0xFF1D6FB8),
];

class _PeriodChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? DuitColors.blue : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? DuitColors.blue : DuitColors.line,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? Colors.white : DuitColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryFigure extends StatelessWidget {
  final String label;
  final String value;
  const _SummaryFigure({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: DuitColors.onBlueMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            letterSpacing: -0.2,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
