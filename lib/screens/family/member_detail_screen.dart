import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../core/money.dart';
import '../../core/offline_write.dart';
import '../../core/transaction_logic.dart';
import '../../models/member_model.dart';
import '../../models/transaction_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../transactions/add_transaction_screen.dart';
import '../transactions/transaction_detail_screen.dart';
import '../../services/invite_service.dart';
import '../../services/member_service.dart';
import 'edit_member_dialog.dart';
import '../onboarding/onboarding_screen.dart';
import '../transactions/transaction_widgets.dart';

/// Halaman satu anggota: saldo besar, ringkasan per bulan, transaksi
/// terakhirnya. Gaya mengikuti acuan dashboard/keluarga.
class MemberDetailScreen extends ConsumerWidget {
  final String memberId;

  const MemberDetailScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(membersProvider).value ?? [];
    final transactions = ref.watch(transactionsProvider).value ?? [];
    final categories = ref.watch(categoriesProvider).value ?? [];
    final user = ref.watch(currentUserDocProvider).value;
    final member = members.where((m) => m.id == memberId).firstOrNull;

    return Scaffold(
      backgroundColor: DuitColors.background,
      appBar: AppBar(
        leadingWidth: 76,
        leading: const DuitBackButton(),
        backgroundColor: DuitColors.background,
        foregroundColor: DuitColors.ink,
        elevation: 0,
        title: const Text(
          'Detail anggota',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: member == null
          ? const FriendlyState(
              icon: Icons.person_off_outlined,
              title: 'Anggota tidak ditemukan',
              message: 'Mungkin anggota ini sudah tidak aktif.',
            )
          : Builder(
              builder: (context) {
                final balance = memberBalance(member, transactions);
                final mine =
                    transactions
                        .where(
                          (t) =>
                              t.forMemberId == member.id ||
                              t.fromMemberId == member.id ||
                              t.toMemberId == member.id,
                        )
                        .toList()
                      ..sort((a, b) => b.date.compareTo(a.date));
                final now = DateTime.now();
                final months = [
                  for (var i = 0; i < 6; i++) DateTime(now.year, now.month - i),
                ];
                final isParent = user?.isAdmin ?? false;
                final canRemoveChild =
                    (user?.isRegularMember ?? false) && member.isChild;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                  children: [
                    Row(
                      children: [
                        MemberAvatar(member: member, radius: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                member.name,
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                  color: DuitColors.ink,
                                ),
                              ),
                              Text(
                                _roleLabel(member, member.id == user?.memberId),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: DuitColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isParent && user?.familyId != null) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(54),
                          ),
                          onPressed: () => showEditMemberDialog(
                            context,
                            ref,
                            member: member,
                            familyId: user!.familyId!,
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          label: const Text('Ubah nama & warna'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (member.isChild)
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                            ),
                            onPressed: () => _claimChild(
                              context,
                              ref,
                              member,
                              user!.familyId!,
                              user.uid,
                            ),
                            icon: const Icon(Icons.key_outlined, size: 20),
                            label: const Text('Sudah bisa catat sendiri'),
                          ),
                        )
                      else if (member.id != user?.memberId)
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(54),
                            ),
                            onPressed: () => _returnToChild(
                              context,
                              ref,
                              member,
                              user!.familyId!,
                            ),
                            icon: const Icon(
                              Icons.child_care_outlined,
                              size: 20,
                            ),
                            label: const Text('Kembalikan jadi profil anak'),
                          ),
                        ),
                      if (member.id != user?.memberId) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: DuitColors.expense,
                              minimumSize: const Size.fromHeight(54),
                            ),
                            onPressed: () => _removeMember(
                              context,
                              ref,
                              member,
                              members,
                              user!,
                            ),
                            icon: const Icon(
                              Icons.person_remove_outlined,
                              size: 20,
                            ),
                            label: Text('Hapus ${member.name} dari keluarga'),
                          ),
                        ),
                      ],
                    ],
                    if (canRemoveChild && user?.familyId != null) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: DuitColors.expense,
                            minimumSize: const Size.fromHeight(54),
                          ),
                          onPressed: () => _removeMember(
                            context,
                            ref,
                            member,
                            members,
                            user!,
                          ),
                          icon: const Icon(
                            Icons.person_remove_outlined,
                            size: 20,
                          ),
                          label: Text('Hapus ${member.name} dari keluarga'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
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
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                16,
                                20,
                                17,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Saldo ${member.name}',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: DuitColors.onBlueMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatRupiah(balance),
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
                                        child: _Figure(
                                          label: 'Saldo awal',
                                          value: formatRupiah(
                                            member.openingBalance,
                                          ),
                                        ),
                                      ),
                                      if (user != null &&
                                          canRecordFor(user, member))
                                        TextButton(
                                          onPressed: () => _editOpeningBalance(
                                            context,
                                            ref,
                                            member,
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            minimumSize: const Size(0, 48),
                                          ),
                                          child: const Text('Ubah saldo awal'),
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
                    const SizedBox(height: 20),
                    const Text(
                      'Uang di mana saja',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Builder(
                      builder: (context) {
                        final perJenis = walletBalances(member, transactions);
                        final rows = <(String, int)>[
                          ('Tunai', perJenis['tunai']!),
                          ('E-wallet', perJenis['ewallet']!),
                          ('Bank / ATM', perJenis['bank']!),
                          if (perJenis['']! != 0)
                            ('Belum dipilih', perJenis['']!),
                        ];
                        return DuitCard(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            children: [
                              for (var i = 0; i < rows.length; i++) ...[
                                if (i > 0)
                                  const Divider(
                                    height: 1,
                                    color: DuitColors.divider,
                                  ),
                                Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 52,
                                  ),
                                  alignment: Alignment.center,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          rows[i].$1,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            color: DuitColors.muted,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        formatRupiah(rows[i].$2),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: DuitColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Ringkasan per bulan',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DuitCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          for (var i = 0; i < months.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                height: 1,
                                color: DuitColors.divider,
                              ),
                            _MonthRow(
                              label: formatBulanTahun(months[i]),
                              income: _monthTotal(
                                mine,
                                member.id,
                                months[i],
                                income: true,
                              ),
                              expense: _monthTotal(
                                mine,
                                member.id,
                                months[i],
                                income: false,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Transaksi terakhir',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (mine.isEmpty)
                      DuitCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            const Text(
                              'Belum ada transaksi untuk anggota ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                color: DuitColors.muted,
                              ),
                            ),
                            if (user != null && canRecordFor(user, member)) ...[
                              const SizedBox(height: 16),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(220, 54),
                                ),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AddTransactionScreen(
                                      initialMemberId: member.id,
                                    ),
                                  ),
                                ),
                                child: Text('Catat untuk ${member.name}'),
                              ),
                            ],
                          ],
                        ),
                      )
                    else
                      DuitCard(
                        child: Column(
                          children: [
                            for (var i = 0; i < mine.take(10).length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  indent: 70,
                                  color: DuitColors.divider,
                                ),
                              TransactionRow(
                                transaction: mine[i],
                                categoryName: mine[i].isTransfer
                                    ? 'Transfer'
                                    : categories
                                              .where(
                                                (c) =>
                                                    c.id == mine[i].categoryId,
                                              )
                                              .firstOrNull
                                              ?.name ??
                                          mine[i].title,
                                owner: members
                                    .where(
                                      (m) =>
                                          m.id ==
                                          (mine[i].fromMemberId ??
                                              mine[i].forMemberId),
                                    )
                                    .firstOrNull,
                                counterparty: members
                                    .where((m) => m.id == mine[i].toMemberId)
                                    .firstOrNull,
                                recorder: user == null
                                    ? 'Keluarga'
                                    : recorderName(mine[i], members, user),
                                dateLabel: dayGroupLabel(mine[i].date, now),
                                categoryIcon: true,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TransactionDetailScreen(
                                      transactionId: mine[i].id,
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

  String _roleLabel(MemberModel member, bool isSelf) {
    final base = member.label.trim().isNotEmpty
        ? member.label.trim()
        : member.name;
    final kind = switch (member.access) {
      AccessLevel.admin => 'pengelola',
      AccessLevel.member => 'anggota',
      AccessLevel.child => 'tanpa akun, dicatat keluarga',
    };
    return '$base · $kind${isSelf ? ' · kamu' : ''}';
  }

  Future<void> _claimChild(
    BuildContext context,
    WidgetRef ref,
    MemberModel member,
    String familyId,
    String uid,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${member.name} sudah bisa catat sendiri?'),
        content: Text(
          'Buat kode khusus untuk ${member.name}. Ia memasang aplikasi, '
          'membuat akun, lalu memasukkan kode itu. Saldo dan riwayat '
          '${member.name} tetap sama, tidak mulai dari nol. Sesudah itu '
          'ia mencatat untuk dirinya sendiri.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buat kode'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final service = InviteService();
      final invite = await service.createInvite(
        familyId: familyId,
        role: MemberRole.sibling,
        memberName: member.name,
        memberId: member.id,
        access: AccessLevel.member,
        label: member.label,
        createdBy: uid,
      );
      if (!context.mounted) return;
      final fullCode = service.formatInviteString(familyId, invite.code);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Kode untuk ${member.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Berikan kode ini hanya kepada yang bersangkutan. '
                'Berlaku 3 hari dan hanya sekali pakai.',
              ),
              const SizedBox(height: 16),
              SelectableText(
                fullCode,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: fullCode));
                Navigator.pop(ctx);
              },
              child: const Text('Salin & tutup'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(e, fallback: 'Kode belum bisa dibuat.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _returnToChild(
    BuildContext context,
    WidgetRef ref,
    MemberModel member,
    String familyId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Kembalikan ${member.name} jadi profil anak?'),
        content: Text(
          'Akun ${member.name} dilepas dari keluarga ini dan botnya '
          'dicabut. Saldo dan riwayat tetap sama, dan anggota lain '
          'bisa mencatat untuknya lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, kembalikan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(memberServiceProvider)
          .returnToChild(familyId: familyId, target: member);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${member.name} jadi profil anak lagi.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(e, fallback: 'Belum bisa mengubah profil.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _removeMember(
    BuildContext context,
    WidgetRef ref,
    MemberModel member,
    List<MemberModel> members,
    dynamic user,
  ) async {
    final adminCount = members.where((m) => m.isAdmin && m.isActive).length;
    final blocked = MemberService.removeBlockReason(
      target: member,
      myMemberId: user.memberId as String,
      adminCount: adminCount,
      actorAccess: user.effectiveAccess ?? AccessLevel.member,
    );
    if (blocked != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(blocked)));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus ${member.name} dari keluarga?'),
        content: Text(
          'Kalau ${member.name} belum punya catatan, profilnya dihapus. '
          'Kalau sudah punya riwayat, profilnya dinonaktifkan: nama dan '
          'saldo lama tetap tampil, tetapi ia tidak bisa masuk, mencatat, '
          'atau memakai bot lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DuitColors.expense,
              minimumSize: const Size(120, 52),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final deleted = await ref
          .read(memberServiceProvider)
          .removeOrDeactivate(
            familyId: user.familyId as String,
            target: member,
            myMemberId: user.memberId as String,
            adminCount: adminCount,
            actorAccess: user.effectiveAccess ?? AccessLevel.member,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleted
                ? '${member.name} dihapus.'
                : '${member.name} dinonaktifkan, riwayatnya tetap ada.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                e,
                fallback: 'Belum bisa menghapus anggota.',
              ),
            ),
          ),
        );
      }
    }
  }

  int _monthTotal(
    List<TransactionModel> transactions,
    String memberId,
    DateTime month, {
    required bool income,
  }) {
    var total = 0;
    for (final t in transactions) {
      if (t.date.year != month.year || t.date.month != month.month) continue;
      if (income && t.isIncome && t.forMemberId == memberId) {
        total += t.amount;
      }
      if (!income && t.isExpense && t.forMemberId == memberId) {
        total += t.amount;
      }
    }
    return total;
  }

  Future<void> _editOpeningBalance(
    BuildContext context,
    WidgetRef ref,
    MemberModel member,
  ) async {
    var values = member.effectiveOpeningBalances;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Uang ${member.name} saat ini'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Titik mulai saldo. Tidak dihitung pemasukan bulan ini.',
                style: TextStyle(fontSize: 14, color: DuitColors.muted),
              ),
              const SizedBox(height: 16),
              OpeningBalancesForm(
                initial: values,
                onChanged: (v) => values = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(minimumSize: const Size(80, 52)),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(minimumSize: const Size(120, 52)),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved != true || !context.mounted) return;
    final user = ref.read(currentUserDocProvider).value;
    if (user?.familyId == null) return;
    final opening = {for (final key in walletKeys) key: values[key] ?? 0};
    try {
      final synced = await ref
          .read(memberServiceProvider)
          .updateMember(
            familyId: user!.familyId!,
            memberId: member.id,
            data: {
              'openingBalances': opening,
              'openingBalance': opening.values.fold(0, (a, b) => a + b),
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              savedSyncMessage(
                synced: synced,
                syncedText: 'Saldo awal tersimpan.',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(e, fallback: 'Gagal menyimpan. Coba lagi.'),
            ),
          ),
        );
      }
    }
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final String value;
  const _Figure({required this.label, required this.value});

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

class _MonthRow extends StatelessWidget {
  final String label;
  final int income;
  final int expense;
  const _MonthRow({
    required this.label,
    required this.income,
    required this.expense,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: DuitColors.ink,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                signedRupiah(income, isIncome: true),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.income,
                ),
              ),
              Text(
                signedRupiah(expense, isIncome: false),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.expense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
