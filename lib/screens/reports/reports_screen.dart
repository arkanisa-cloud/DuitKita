import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_theme.dart';
import '../../core/money.dart';
import '../../core/transaction_logic.dart';
import '../../models/transaction_model.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';

/// Laporan acuan 04: ringkasan masuk/keluar/selisih, pengeluaran per
/// kategori sebagai bar horizontal terurut berlabel langsung, dan
/// tabel masuk/keluar per anggota. Tanpa pie.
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
    final transactions = ref.watch(transactionsProvider).value ?? [];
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
        '${formatTanggal(start)} – ${formatTanggal(end)}',
    };
    final periodTx = transactions
        .where(
          (t) =>
              !t.date.isBefore(DateTime(start.year, start.month, start.day)) &&
              !t.date.isAfter(
                DateTime(end.year, end.month, end.day, 23, 59, 59),
              ),
        )
        .toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageHeader(
            title: 'Laporan',
            trailing: TextButton(
              onPressed: () => _pickCustomRange(context, ref),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(periodLabel),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              _PeriodChip(
                label: 'Bulan ini',
                selected: timeOption == TimeRangeOption.thisMonth,
                onTap: () {
                  ref.read(reportTimeRangeProvider.notifier).state =
                      TimeRangeOption.thisMonth;
                  ref.read(reportCustomRangeProvider.notifier).state = null;
                },
              ),
              _PeriodChip(
                label: 'Bulan lalu',
                selected: timeOption == TimeRangeOption.lastMonth,
                onTap: () {
                  ref.read(reportTimeRangeProvider.notifier).state =
                      TimeRangeOption.lastMonth;
                  ref.read(reportCustomRangeProvider.notifier).state = null;
                },
              ),
              _PeriodChip(
                label: 'Pilih tanggal',
                selected: timeOption == TimeRangeOption.custom,
                onTap: () => _pickCustomRange(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 18),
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
                return const FriendlyState(
                  icon: Icons.bar_chart,
                  title: 'Belum ada data',
                  message:
                      'Tidak ada transaksi pada periode ini. '
                      'Coba periode lain, atau catat transaksi pertama '
                      'dari tombol Tambah.',
                );
              }
              final sortedCategories = data.categoryBreakdown.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: DuitColors.blue,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryFigure(
                                label: 'Masuk',
                                value: signedRupiah(
                                  data.totalIncome,
                                  isIncome: true,
                                ),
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
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Selisih periode ini',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Text(
                              signedRupiah(
                                data.balance,
                                isIncome: data.balance >= 0,
                              ),
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  const Text(
                    'Pengeluaran per kategori',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: DuitColors.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (sortedCategories.isEmpty)
                    const DuitCard(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Belum ada pengeluaran pada periode ini.',
                        style: TextStyle(fontSize: 15, color: DuitColors.muted),
                      ),
                    )
                  else
                    DuitCard(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                      child: Column(
                        children: [
                          for (var i = 0; i < sortedCategories.length; i++)
                            _CategoryBar(
                              name:
                                  categories
                                      .where(
                                        (c) => c.id == sortedCategories[i].key,
                                      )
                                      .firstOrNull
                                      ?.name ??
                                  'Kategori lama',
                              amount: sortedCategories[i].value,
                              fraction: data.totalExpense == 0
                                  ? 0
                                  : sortedCategories[i].value /
                                        data.totalExpense,
                              color: _barColors[i % _barColors.length],
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 26),
                  const Text(
                    'Per anggota',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: DuitColors.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DuitCard(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Spacer(),
                            SizedBox(
                              width: 104,
                              child: Text(
                                'Masuk',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: DuitColors.muted,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 104,
                              child: Text(
                                'Keluar',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: DuitColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        for (final member in members)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                MemberAvatar(member: member, radius: 18),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    member.name,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: DuitColors.ink,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                SizedBox(
                                  width: 104,
                                  child: Text(
                                    _memberTotal(
                                      periodTx,
                                      member.id,
                                      income: true,
                                    ),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: DuitColors.income,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 104,
                                  child: Text(
                                    _memberTotal(
                                      periodTx,
                                      member.id,
                                      income: false,
                                    ),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: DuitColors.expense,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _memberTotal(
    List<TransactionModel> periodTx,
    String memberId, {
    required bool income,
  }) {
    var total = 0;
    for (final t in periodTx) {
      if (t.forMemberId == memberId && t.isIncome == income) {
        total += t.amount;
      }
    }
    return total == 0 ? formatRupiah(0) : signedRupiah(total, isIncome: income);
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
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : DuitColors.ink,
      ),
      selectedColor: DuitColors.blue,
      backgroundColor: Colors.white,
      side: const BorderSide(color: DuitColors.line),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      onSelected: (_) => onTap(),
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
        Text(label, style: const TextStyle(fontSize: 15, color: Colors.white)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _CategoryBar extends StatelessWidget {
  final String name;
  final int amount;
  final double fraction;
  final Color color;

  const _CategoryBar({
    required this.name,
    required this.amount,
    required this.fraction,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (fraction * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: DuitColors.ink,
                  ),
                ),
              ),
              Text(
                formatRupiah(amount),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                child: Text(
                  '$percent%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 14, color: DuitColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction.clamp(0, 1),
              minHeight: 10,
              backgroundColor: DuitColors.line,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}
