import 'package:material_ui/material_ui.dart';

import '../../core/duit_theme.dart';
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
  final String recorder;
  final String? dateLabel;
  final VoidCallback onTap;

  const TransactionRow({
    super.key,
    required this.transaction,
    required this.categoryName,
    required this.owner,
    required this.recorder,
    this.dateLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.isIncome;
    final ownerName = owner?.name ?? 'Keluarga';
    final parts = [
      ownerName,
      if (recorder != ownerName) 'dicatat $recorder',
      ?dateLabel,
    ];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            if (owner != null)
              MemberAvatar(member: owner!)
            else
              const CircleAvatar(
                radius: 20,
                backgroundColor: DuitColors.blue,
                child: Icon(Icons.people, color: Colors.white, size: 20),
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
                      fontSize: 14,
                      color: DuitColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              signedRupiah(transaction.amount, isIncome: isIncome),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isIncome ? DuitColors.income : DuitColors.expense,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
