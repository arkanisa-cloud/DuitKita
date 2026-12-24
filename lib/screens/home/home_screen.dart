import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enums.dart';
import '../../core/money.dart';
import '../../core/transaction_logic.dart';
import '../../providers/analytics_provider.dart' show balanceOf;
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../transactions/add_transaction_screen.dart';
import '../transactions/transaction_detail_screen.dart';
import '../transactions/transaction_widgets.dart';

/// Dashboard acuan 01: saldo keluarga satu fokus, shortcut, saldo
/// anggota, transaksi terakhir. Saldo awal & transfer menyusul Malam 3,
/// jadi saldo di sini murni pemasukan dikurangi pengeluaran tercatat.
class HomeScreen extends ConsumerWidget {
  final VoidCallback onOpenTransactions;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenFamily;

  const HomeScreen({
    super.key,
    required this.onOpenTransactions,
    required this.onOpenReports,
    required this.onOpenFamily,
  });

  void _soon(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final members = ref.watch(membersProvider).value ?? [];
    final categories = ref.watch(categoriesProvider).value ?? [];
    final user = ref.watch(currentUserDocProvider).value;
    final now = DateTime.now();
    final self = members.where((m) => m.id == user?.memberId).firstOrNull;
    final greetingName = self?.name ?? user?.name ?? '';

    return SafeArea(
      child: transactionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FriendlyState(
          icon: Icons.cloud_off,
          title: 'Dashboard belum termuat',
          message: 'Periksa koneksi lalu coba lagi.',
          actionLabel: 'Coba lagi',
          onAction: () => ref.invalidate(transactionsProvider),
        ),
        data: (transactions) {
          final monthTx = transactions
              .where(
                (t) => t.date.month == now.month && t.date.year == now.year,
              )
              .toList();
          final monthIncome = monthTx
              .where((t) => t.isIncome)
              .fold(0, (sum, t) => sum + t.amount);
          final monthExpense = monthTx
              .where((t) => !t.isIncome)
              .fold(0, (sum, t) => sum + t.amount);
          final sorted = [...transactions]
            ..sort((a, b) {
              final byDate = b.date.compareTo(a.date);
              if (byDate != 0) return byDate;
              return (b.createdAt ?? DateTime(0)).compareTo(
                a.createdAt ?? DateTime(0),
              );
            });
          final recent = sorted.take(5).toList();
          final adek = members
              .where(
                (m) =>
                    m.role == MemberRole.child &&
                    (user == null || canRecordFor(user, m)),
              )
              .firstOrNull;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: PageHeader(
                      title: greetingName.isEmpty
                          ? 'Halo'
                          : 'Halo, $greetingName',
                      subtitle: formatTanggalLengkap(now),
                    ),
                  ),
                  if (self != null) MemberAvatar(member: self, radius: 24),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: DuitColors.blue,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Saldo keluarga',
                      style: TextStyle(fontSize: 15, color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatRupiah(balanceOf(transactions)),
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _MonthFigure(
                            label: 'Masuk bulan ini',
                            value: signedRupiah(monthIncome, isIncome: true),
                          ),
                        ),
                        Expanded(
                          child: _MonthFigure(
                            label: 'Keluar bulan ini',
                            value: signedRupiah(monthExpense, isIncome: false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.swap_horiz,
                      label: 'Transfer',
                      onTap: () => _soon(
                        context,
                        'Transfer segera hadir',
                        'Pindah uang antaranggota sedang disiapkan. '
                            'Sementara, catat sebagai pengeluaran dan '
                            'pemasukan biasa.',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.add,
                      label: 'Catat Adek',
                      onTap: () {
                        if (adek == null) {
                          _soon(
                            context,
                            'Profil Adek belum ada',
                            'Tambahkan profil Adek dulu dari menu '
                                'Keluarga, lalu transaksi untuknya bisa '
                                'dicatat dari sini.',
                          );
                          return;
                        }
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                AddTransactionScreen(initialMemberId: adek.id),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.bar_chart,
                      label: 'Laporan',
                      onTap: onOpenReports,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Saldo anggota',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: DuitColors.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenFamily,
                    child: const Text('Ketuk untuk detail'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (members.isEmpty)
                const DuitCard(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Anggota keluarga belum termuat.',
                    style: TextStyle(fontSize: 15, color: DuitColors.muted),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.55,
                  ),
                  itemCount: members.length,
                  itemBuilder: (context, index) {
                    final member = members[index];
                    final balance = balanceOf(
                      transactions.where((t) => t.forMemberId == member.id),
                    );
                    return InkWell(
                      onTap: onOpenFamily,
                      borderRadius: BorderRadius.circular(20),
                      child: DuitCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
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
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              formatRupiah(balance),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: DuitColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 26),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Transaksi terakhir',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: DuitColors.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenTransactions,
                    child: const Text('Lihat semua'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (recent.isEmpty)
                DuitCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 44,
                        color: DuitColors.muted,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Belum ada transaksi.',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: DuitColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ketuk tombol Tambah di bawah untuk mencatat '
                        'yang pertama.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: DuitColors.muted),
                      ),
                    ],
                  ),
                )
              else
                DuitCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < recent.length; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            indent: 68,
                            color: DuitColors.line,
                          ),
                        TransactionRow(
                          transaction: recent[i],
                          categoryName:
                              categories
                                  .where((c) => c.id == recent[i].categoryId)
                                  .firstOrNull
                                  ?.name ??
                              recent[i].title,
                          owner: members
                              .where((m) => m.id == recent[i].forMemberId)
                              .firstOrNull,
                          recorder: user == null
                              ? 'Keluarga'
                              : recorderName(recent[i], members, user),
                          dateLabel: _relativeDay(recent[i].date, now),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TransactionDetailScreen(
                                transactionId: recent[i].id,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _relativeDay(DateTime date, DateTime now) {
    final day = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return 'Hari ini';
    if (day == today.subtract(const Duration(days: 1))) return 'Kemarin';
    return formatTanggal(date);
  }
}

class _MonthFigure extends StatelessWidget {
  final String label;
  final String value;
  const _MonthFigure({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.white)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _Shortcut extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DuitColors.line),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: DuitColors.blue, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: DuitColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
