import 'package:material_ui/material_ui.dart';

import '../../core/category_icons.dart';
import '../../core/money.dart';
import '../../models/member_model.dart';
import '../../models/transaction_model.dart';

/// Palet acuan desain final Arkan (design/DESIGN.md).
class DuitColors {
  DuitColors._();
  static const blue = Color(0xFF1565C0);
  static const background = Color(0xFFF4F7FB);
  static const ink = Color(0xFF10243E);
  static const muted = Color(0xFF5B6B7F);
  static const line = Color(0xFFE2EAF3);
  static const income = Color(0xFF1E7A46);
  static const expense = Color(0xFFC0392B);
}

/// Warna identitas anggota dari acuan desain, dipakai bila nama cocok;
/// selain itu warna tersimpan anggota yang dipakai.
Color memberColor(MemberModel member) {
  switch (member.name.trim().toLowerCase()) {
    case 'papa':
      return const Color(0xFF1D6FB8);
    case 'mama':
      return const Color(0xFFB84A6B);
    case 'kakak':
      return const Color(0xFF2E7D5B);
    case 'adek':
      return const Color(0xFF9C5E10);
    default:
      return parseHexColor(member.color);
  }
}

class MemberAvatar extends StatelessWidget {
  final MemberModel member;
  final double radius;

  const MemberAvatar({super.key, required this.member, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final name = member.name.trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: memberColor(member),
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.8,
        ),
      ),
    );
  }
}

/// Satu baris transaksi di riwayat dan dashboard: pemilik selalu terlihat,
/// pencatat hanya disebut bila berbeda dari pemilik.
class TransactionRow extends StatelessWidget {
  final TransactionModel transaction;
  final String categoryName;
  final MemberModel? owner;
  final String recorder;
  final VoidCallback onTap;

  const TransactionRow({
    super.key,
    required this.transaction,
    required this.categoryName,
    required this.owner,
    required this.recorder,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.isIncome;
    final ownerName = owner?.name ?? 'Keluarga';
    final subtitle = recorder == ownerName
        ? ownerName
        : '$ownerName • dicatat $recorder';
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
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      color: DuitColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${isIncome ? '+' : '-'}${formatRupiah(transaction.amount)}',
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

/// Kartu putih radius 20 dengan garis tipis, gaya acuan desain.
class DuitCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const DuitCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DuitColors.line),
      ),
      child: child,
    );
  }
}

class FriendlyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const FriendlyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: DuitColors.muted),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: DuitColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: DuitColors.muted),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: DuitColors.blue,
                  minimumSize: const Size(160, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
