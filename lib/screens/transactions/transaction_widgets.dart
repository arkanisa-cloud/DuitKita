import 'package:material_ui/material_ui.dart';

import '../../core/duit_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/money.dart';
import '../../models/member_model.dart';
import '../../models/transaction_model.dart';

export '../../core/duit_theme.dart';

/// Satu baris transaksi di riwayat dan dashboard: pemilik selalu terlihat,
/// pencatat hanya disebut bila berbeda dari pemilik. [dateLabel] dipakai
/// dashboard ("Mama • Hari ini"); riwayat sudah berkelompok per hari.
class TransactionRow extends StatelessWidget {
  final TransactionModel transaction;
  final String categoryName;
  final MemberModel? owner;

  /// Transfer saja: penerima (owner adalah pengirim).
  final MemberModel? counterparty;
  final String recorder;
  final String? dateLabel;
  final bool categoryIcon;
  final VoidCallback onTap;

  const TransactionRow({
    super.key,
    required this.transaction,
    required this.categoryName,
    required this.owner,
    this.counterparty,
    required this.recorder,
    this.dateLabel,
    this.categoryIcon = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.isIncome;
    final isTransfer = transaction.isTransfer;
    final ownerName = owner?.name ?? 'Keluarga';
    final parts = isTransfer
        ? [
            '$ownerName → ${counterparty?.name ?? 'Keluarga'}',
            if (recorder != ownerName) 'dicatat $recorder',
            ?dateLabel,
          ]
        : [
            ownerName,
            if (recorder != ownerName) 'dicatat $recorder',
            ?dateLabel,
          ];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            if (categoryIcon)
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isTransfer
                      ? const Color(0xFFE3EEFA)
                      : isIncome
                      ? const Color(0xFFE6F4EA)
                      : const Color(0xFFFDECEC),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: DuitIcon(
                    isTransfer
                        ? DuitIconKind.swap
                        : isIncome
                        ? DuitIconKind.arrowUp
                        : DuitIconKind.arrowDown,
                    size: 20,
                    color: isTransfer
                        ? DuitColors.blue
                        : isIncome
                        ? DuitColors.income
                        : DuitColors.expense,
                    strokeWidth: 2.2,
                  ),
                ),
              )
            else if (owner != null)
              MemberAvatar(member: owner!, radius: 22)
            else
              const CircleAvatar(
                radius: 22,
                backgroundColor: DuitColors.blue,
                child: DuitIcon(
                  DuitIconKind.family,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    categoryName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: DuitColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    parts.join(' • '),
                    style: const TextStyle(
                      fontSize: 13,
                      color: DuitColors.muted,
                    ),
                  ),
                  if (transaction.pendingSync) ...[
                    const SizedBox(height: 5),
                    const PendingSyncChip(),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isTransfer
                  ? formatRupiah(transaction.amount)
                  : signedRupiah(transaction.amount, isIncome: isIncome),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isTransfer
                    ? DuitColors.blue
                    : isIncome
                    ? DuitColors.income
                    : DuitColors.expense,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
