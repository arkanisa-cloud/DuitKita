import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_icons.dart';
import '../../core/enums.dart';
import '../../core/money.dart';
import '../../core/transaction_logic.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../family/member_detail_screen.dart';
import '../transactions/add_transaction_screen.dart';
import '../transactions/transaction_detail_screen.dart';
import '../transactions/transaction_widgets.dart';

/// Dashboard acuan 01: saldo keluarga satu fokus (saldo awal semua
/// anggota + pemasukan − pengeluaran; transfer tidak mengubah total),
/// shortcut, saldo anggota, transaksi terakhir.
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
              .where((t) => t.isExpense)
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
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: PageHeader(
                      titleSize: 23,
                      title: greetingName.isEmpty
                          ? 'Halo'
                          : 'Halo, $greetingName',
                      subtitle: formatTanggalLengkap(now),
                    ),
                  ),
                  if (self != null) MemberAvatar(member: self, radius: 24),
                ],
              ),
              if (pendingSyncCount(transactions) > 0) ...[
                const SizedBox(height: 12),
                PendingSyncBanner(count: pendingSyncCount(transactions)),
              ],
              const SizedBox(height: 11),
              Container(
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
                        right: -50,
                        bottom: -68,
                        child: Container(
                          width: 128,
                          height: 128,
                          decoration: const BoxDecoration(
                            color: DuitColors.motif,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -34,
                        bottom: -26,
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(
                            color: DuitColors.motifSoft,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 17),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Saldo keluarga',
                              style: TextStyle(
                                fontSize: 15,
                                color: DuitColors.onBlueMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatRupiah(
                                familyBalance(members, transactions),
                              ),
                              style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Divider(color: Color(0x59FFFFFF)),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _MonthFigure(
                                    label: 'Masuk bulan ini',
                                    value: signedRupiah(
                                      monthIncome,
                                      isIncome: true,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _MonthFigure(
                                    label: 'Keluar bulan ini',
                                    value: signedRupiah(
                                      monthExpense,
                                      isIncome: false,
                                    ),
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
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _Shortcut(
                      icon: DuitIconKind.swap,
                      label: 'Transfer',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AddTransactionScreen(
                            initialType: TransactionType.transfer,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Shortcut(
                      icon: DuitIconKind.plus,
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
                      icon: DuitIconKind.chart,
                      label: 'Laporan',
                      onTap: onOpenReports,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Saldo anggota',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: DuitColors.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenFamily,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    child: const Text('Ketuk untuk detail'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (members.isEmpty)
                DuitCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Text(
                        'Anggota keluarga belum termuat.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: DuitColors.muted),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(180, 52),
                        ),
                        onPressed: onOpenFamily,
                        child: const Text('Buka Keluarga'),
                      ),
                    ],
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
                    childAspectRatio: 168 / 90,
                  ),
                  itemCount: members.length,
                  itemBuilder: (context, index) {
                    final member = members[index];
                    final balance = memberBalance(member, transactions);
                    return InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              MemberDetailScreen(memberId: member.id),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(20),
                      child: DuitCard(
                        padding: const EdgeInsets.fromLTRB(16, 11, 12, 7),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                MemberAvatar(member: member, radius: 20),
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
                            const SizedBox(height: 5),
                            Text(
                              formatRupiah(balance),
                              style: const TextStyle(
                                fontSize: 17,
                                letterSpacing: -0.2,
                                fontWeight: FontWeight.w700,
                                color: DuitColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Transaksi terakhir',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: DuitColors.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenTransactions,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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
                        'Catat pemasukan atau pengeluaran pertama '
                        'keluarga dari sini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: DuitColors.muted),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(200, 54),
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddTransactionScreen(),
                          ),
                        ),
                        child: const Text('Catat transaksi'),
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
                            indent: 70,
                            color: DuitColors.divider,
                          ),
                        TransactionRow(
                          transaction: recent[i],
                          categoryName: recent[i].isTransfer
                              ? 'Transfer'
                              : categories
                                        .where(
                                          (c) => c.id == recent[i].categoryId,
                                        )
                                        .firstOrNull
                                        ?.name ??
                                    recent[i].title,
                          owner: members
                              .where(
                                (m) =>
                                    m.id ==
                                    (recent[i].fromMemberId ??
                                        recent[i].forMemberId),
                              )
                              .firstOrNull,
                          counterparty: members
                              .where((m) => m.id == recent[i].toMemberId)
                              .firstOrNull,
                          recorder: user == null
                              ? 'Keluarga'
                              : recorderName(recent[i], members, user),
                          dateLabel: _relativeDay(recent[i].date, now),
                          categoryIcon: true,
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
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: DuitColors.onBlueMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _Shortcut extends StatelessWidget {
  final DuitIconKind icon;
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
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DuitColors.line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A10243E),
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            DuitIcon(icon, color: DuitColors.blue, size: 20),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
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
