import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_icons.dart';
import '../../core/exceptions.dart';
import '../../core/money.dart';
import '../../core/transaction_logic.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import 'add_transaction_screen.dart';
import 'transaction_widgets.dart';

/// Detail satu transaksi, mengikuti acuan desain 03b.
class TransactionDetailScreen extends ConsumerWidget {
  final String transactionId;

  const TransactionDetailScreen({super.key, required this.transactionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final members = ref.watch(membersProvider).value ?? [];
    final categories = ref.watch(categoriesProvider).value ?? [];
    final user = ref.watch(currentUserDocProvider).value;

    return Scaffold(
      backgroundColor: DuitColors.background,
      appBar: AppBar(
        backgroundColor: DuitColors.background,
        foregroundColor: DuitColors.ink,
        elevation: 0,
        title: const Text(
          'Detail transaksi',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: transactionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FriendlyState(
          icon: Icons.cloud_off,
          title: 'Transaksi belum termuat',
          message: 'Periksa koneksi lalu coba lagi.',
          actionLabel: 'Coba lagi',
          onAction: () => ref.invalidate(transactionsProvider),
        ),
        data: (transactions) {
          final transaction = transactions
              .where((t) => t.id == transactionId)
              .firstOrNull;
          if (transaction == null || user == null) {
            return const FriendlyState(
              icon: Icons.receipt_long,
              title: 'Transaksi tidak ditemukan',
              message: 'Mungkin transaksi ini sudah dihapus.',
            );
          }
          final category = categories
              .where((c) => c.id == transaction.categoryId)
              .firstOrNull;
          final owner = members
              .where((m) => m.id == transaction.forMemberId)
              .firstOrNull;
          final categoryName = category?.name ?? transaction.title;
          final categoryColor = parseHexColor(category?.color ?? '#1565C0');
          final canModify = canModifyTransaction(user, transaction, members);
          final isIncome = transaction.isIncome;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              DuitCard(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: categoryColor.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        categoryName.isEmpty
                            ? '?'
                            : categoryName[0].toUpperCase(),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: categoryColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      categoryName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isIncome ? 'Pemasukan' : 'Pengeluaran',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isIncome
                            ? DuitColors.income
                            : DuitColors.expense,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${isIncome ? '+' : '-'}${formatRupiah(transaction.amount)}',
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: DuitColors.line),
                    _DetailRow(
                      label: 'Untuk',
                      value: owner?.name ?? 'Keluarga',
                      trailing: owner == null
                          ? null
                          : MemberAvatar(member: owner, radius: 16),
                    ),
                    _DetailRow(
                      label: 'Dicatat oleh',
                      value: recorderName(transaction, members, user),
                    ),
                    _DetailRow(
                      label: 'Tanggal',
                      value: formatTanggalLengkap(transaction.date),
                    ),
                    if (transaction.wallet.isNotEmpty)
                      _DetailRow(
                        label: 'Sumber dana',
                        value: transaction.wallet,
                      ),
                  ],
                ),
              ),
              if (transaction.note.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                DuitCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Keterangan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: DuitColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        transaction.note.trim(),
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.45,
                          color: DuitColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              if (canModify) ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                AddTransactionScreen(existing: transaction),
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: DuitColors.blue,
                          minimumSize: const Size.fromHeight(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('Ubah'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _confirmDelete(context, ref),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFDECEA),
                          foregroundColor: DuitColors.expense,
                          minimumSize: const Size.fromHeight(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  owner?.id == user.memberId
                      ? 'Kamu bisa mengubah transaksi ini karena milikmu.'
                      : 'Kamu bisa mengubah transaksi ini karena milik ${owner?.name ?? 'keluarga'}.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: DuitColors.muted),
                ),
              ] else
                Text(
                  'Transaksi ini milik ${owner?.name ?? 'keluarga'}. Hanya Papa dan Mama yang bisa mengubahnya.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: DuitColors.muted),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final user = ref.read(currentUserDocProvider).value;
    final transactions = ref.read(transactionsProvider).value ?? [];
    final transaction = transactions
        .where((t) => t.id == transactionId)
        .firstOrNull;
    if (user?.familyId == null || transaction == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus transaksi ini?'),
        content: Text(
          '${transaction.title} ${formatRupiah(transaction.amount)} akan dihapus. Kamu masih bisa membatalkannya sesaat setelah itu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: DuitColors.expense),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final service = ref.read(transactionServiceProvider);
    try {
      await service.deleteTransaction(
        familyId: user!.familyId!,
        transactionId: transaction.id,
      );
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Transaksi dihapus.'),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () async {
              try {
                await service.restoreTransaction(
                  familyId: user.familyId!,
                  transaction: transaction,
                );
                messenger.showSnackBar(
                  const SnackBar(content: Text('Transaksi dikembalikan.')),
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      friendlyErrorMessage(
                        e,
                        fallback: 'Gagal mengembalikan. Coba lagi.',
                      ),
                    ),
                  ),
                );
              }
            },
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(e, fallback: 'Gagal menghapus. Coba lagi.'),
          ),
        ),
      );
    }
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;

  const _DetailRow({required this.label, required this.value, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 15, color: DuitColors.muted),
          ),
          const Spacer(),
          if (trailing != null) ...[trailing!, const SizedBox(width: 8)],
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 15,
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
