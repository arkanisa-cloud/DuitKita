import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/csv_export.dart';
import '../../core/download_file.dart';
import '../../core/duit_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/money.dart';
import '../../core/enums.dart';
import '../../models/member_model.dart';
import '../../core/exceptions.dart';
import '../../providers/auth_provider.dart';
import '../../core/transaction_logic.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../settings/category_settings_screen.dart';
import '../settings/profile_screen.dart';
import '../../services/invite_service.dart';
import 'edit_member_dialog.dart';
import 'wa_bot_screen.dart';
import 'member_detail_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../onboarding/spotlight_tour.dart';

/// Provider lokal untuk memanggil InviteService
final inviteServiceProvider = Provider<InviteService>((ref) {
  return InviteService();
});

/// Halaman untuk melihat dan mengelola Anggota Keluarga.
/// Parent memiliki otorisasi untuk Generate Invite Code bagi orang lain.
class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  /// Fungsi asinkron bagi Parent untuk membuat token validasi (Invite Code)
  Future<void> _generateInvite(
    BuildContext context,
    WidgetRef ref,
    String familyId,
    String uid, {
    required bool parentOnly,
  }) async {
    // Kode menentukan profil tujuan: Papa/Mama orang tua, Kakak sibling.
    final profiles = parentOnly
        ? const ['Papa', 'Mama']
        : const ['Papa', 'Mama', 'Kakak'];
    final profile = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Kode ini untuk siapa?'),
        children: [
          for (final name in profiles)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, name),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  name == 'Kakak'
                      ? 'Kakak — hanya mencatat untuk dirinya dan Adek'
                      : '$name — orang tua, mencatat untuk dirinya dan Adek',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
        ],
      ),
    );
    if (profile == null || !context.mounted) return;
    try {
      final inviteService = ref.read(inviteServiceProvider);
      final invite = await inviteService.createInvite(
        familyId: familyId,
        role: profile == 'Kakak' ? MemberRole.sibling : MemberRole.parent,
        memberName: profile,
        createdBy: uid,
      );

      final fullInviteCode = inviteService.formatInviteString(
        familyId,
        invite.code,
      );

      // Pastikan widget masih ada sebelum me-render Dialog
      if (!context.mounted) return;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Kode undangan untuk $profile'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Berikan kode ini kepada anggota keluarga yang akan gabung:',
              ),
              const SizedBox(height: 16),
              SelectableText(
                fullInviteCode,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.0,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Berlaku 3 hari dan hanya sekali pakai.',
                style: TextStyle(color: DuitColors.muted, fontSize: 14),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                // Menyalin ke Clipboard
                Clipboard.setData(ClipboardData(text: fullInviteCode));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Kode undangan tersalin.')),
                );
              },
              child: const Text('Salin & tutup'),
            ),
          ],
        ),
      );
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Kode undangan belum bisa dibuat. Coba lagi sebentar.',
            ),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    }
  }

  Future<void> _addMember(
    BuildContext context,
    WidgetRef ref,
    String familyId, {
    required AccessLevel actorAccess,
  }) async {
    final childOnly = actorAccess == AccessLevel.member;
    final nameController = TextEditingController();
    final labelController = TextEditingController();
    final balanceController = TextEditingController();
    var access = AccessLevel.child;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => AlertDialog(
          title: Text(childOnly ? 'Tambah profil anak' : 'Tambah anggota'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  childOnly
                      ? 'Profil anak tidak punya akun dan dicatat oleh '
                            'anggota lain. Boleh banyak profil anak.'
                      : 'Nama dan panggilan bebas, misalnya Papa, Kakak, '
                            'Suami, atau Anak kos. Boleh banyak anggota '
                            'sejenis.',
                  style: const TextStyle(fontSize: 14, color: DuitColors.muted),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama panggilan',
                    hintText: 'Adek',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: labelController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Panggilan di keluarga',
                    hintText: 'Kakak',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Jenis anggota',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option
                        in childOnly
                            ? const [AccessLevel.child]
                            : AccessLevel.values)
                      ChoiceChip(
                        label: Text(option.humanLabel),
                        selected: access == option,
                        onSelected: (_) => setSheetState(() => access = option),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  switch (access) {
                    AccessLevel.admin =>
                      'Bisa mengundang, mengatur anggota, dan bot. '
                          'Setelah ditambah, beri kode undangannya.',
                    AccessLevel.member =>
                      'Mencatat untuk dirinya dan profil anak. '
                          'Setelah ditambah, beri kode undangannya.',
                    AccessLevel.child =>
                      'Tidak punya akun; dicatat oleh anggota lain.',
                  },
                  style: const TextStyle(fontSize: 14, color: DuitColors.muted),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: balanceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Saldo awal (Rp, boleh kosong)',
                    hintText: '0',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tambah'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !context.mounted) return;
    final name = nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi nama panggilannya dulu ya.')),
      );
      return;
    }
    final label = labelController.text.trim().isEmpty
        ? name
        : labelController.text.trim();
    try {
      final memberId = await ref
          .read(memberServiceProvider)
          .addMember(
            familyId: familyId,
            name: name,
            label: label,
            access: access,
            role: access.legacyRole,
            color: switch (name.toLowerCase()) {
              'papa' => '#1D6FB8',
              'mama' => '#B84A6B',
              'kakak' => '#2E7D5B',
              'adek' => '#9C5E10',
              _ => switch (access) {
                AccessLevel.admin => '#1D6FB8',
                AccessLevel.member => '#2E7D5B',
                AccessLevel.child => '#9C5E10',
              },
            },
            openingBalance: int.tryParse(balanceController.text) ?? 0,
          );
      if (!context.mounted) return;
      if (access == AccessLevel.child) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$name ditambahkan.')));
        return;
      }
      // Anggota berakun: undangan terikat profil yang baru dibuat.
      final uid = ref.read(currentUserDocProvider).value?.uid;
      if (uid == null) return;
      final inviteService = ref.read(inviteServiceProvider);
      final invite = await inviteService.createInvite(
        familyId: familyId,
        role: access.legacyRole,
        memberName: name,
        memberId: memberId,
        access: access,
        label: label,
        createdBy: uid,
      );
      if (!context.mounted) return;
      final fullCode = inviteService.formatInviteString(familyId, invite.code);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Kode undangan untuk $name'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Minta $name memasang aplikasi, membuat akun, lalu '
                'memasukkan kode ini:',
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
              const SizedBox(height: 8),
              const Text(
                'Berlaku 3 hari dan hanya sekali pakai.',
                style: TextStyle(color: DuitColors.muted, fontSize: 14),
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
              friendlyErrorMessage(e, fallback: 'Gagal menambah. Coba lagi.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Kamu perlu masuk lagi dengan email dan kata sandi untuk '
          'melihat keuangan keluarga.',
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
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authServiceProvider).logout();
    }
  }

  /// Ekspor CSV per periode. Di web berkas langsung terunduh; di HP
  /// isinya disalin agar bisa ditempel/dibagikan (tanpa dependency berat).
  Future<void> _exportCsv(
    BuildContext context,
    WidgetRef ref,
    List<MemberModel> members,
  ) async {
    final now = DateTime.now();
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Ekspor transaksi (CSV)'),
        children: [
          for (final (value, label) in [
            ('bulan-ini', 'Bulan ini'),
            ('bulan-lalu', 'Bulan lalu'),
            ('semua', 'Semua transaksi'),
            ('pilih', 'Pilih tanggal sendiri'),
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, value),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(label, style: const TextStyle(fontSize: 17)),
              ),
            ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;

    DateTime? from;
    DateTime? to;
    var suffix = 'semua';
    switch (choice) {
      case 'bulan-ini':
        from = DateTime(now.year, now.month);
        to = now;
        suffix = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      case 'bulan-lalu':
        final last = DateTime(now.year, now.month - 1);
        from = last;
        to = DateTime(now.year, now.month, 0);
        suffix = '${last.year}-${last.month.toString().padLeft(2, '0')}';
      case 'pilih':
        final range = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: now,
          helpText: 'Pilih rentang tanggal',
        );
        if (range == null || !context.mounted) return;
        from = range.start;
        to = range.end;
        suffix = 'pilihan';
    }

    final transactions = ref.read(transactionsProvider).value ?? [];
    final categories = ref.read(categoriesProvider).value ?? [];
    final selected = transactionsInRange(transactions, from: from, to: to);
    final csv = buildTransactionsCsv(
      selected,
      memberNames: {for (final m in members) m.id: m.name},
      categoryNames: {for (final c in categories) c.id: c.name},
    );
    final fileName = 'duitkita-transaksi-$suffix.csv';
    final downloaded = await downloadTextFile(fileName, csv);
    if (!context.mounted) return;
    if (!downloaded) {
      await Clipboard.setData(ClipboardData(text: csv));
      if (!context.mounted) return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          downloaded
              ? '${selected.length} transaksi terunduh sebagai $fileName.'
              : '${selected.length} transaksi tersalin. Tempel di '
                    'Excel/Sheets atau bagikan sebagai teks.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(membersProvider);
    final transactions = ref.watch(transactionsProvider).value ?? [];
    final userDoc = ref.watch(currentUserDocProvider).value;
    final isParent = userDoc?.isAdmin ?? false;
    final isRegularMember = userDoc?.isRegularMember ?? false;
    final canAddMember = isParent || isRegularMember;
    final family = ref.watch(familyProvider).value;

    return SafeArea(
      child: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FriendlyState(
          icon: Icons.cloud_off,
          title: 'Anggota belum termuat',
          message: 'Periksa koneksi lalu coba lagi.',
          actionLabel: 'Coba lagi',
          onAction: () => ref.invalidate(membersProvider),
        ),
        data: (members) {
          final total = familyBalance(members, transactions);
          // Bootstrap: Kakak pembuat keluarga boleh mengundang orang
          // tua sampai orang tua pertama bergabung. Setelah itu hanya
          // orang tua yang membuat kode.
          final hasParent = members.any((m) => m.isAdmin);
          final isBootstrapCreator =
              !isParent && !hasParent && family?.createdBy == userDoc?.uid;
          final canInvite = isParent || isBootstrapCreator;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              PageHeader(
                title: 'Keluarga',
                subtitle:
                    '${members.length} anggota • Saldo total ${formatRupiah(total)}',
              ),
              const SizedBox(height: 14),
              if (members.isEmpty)
                DuitCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Text(
                        'Belum ada anggota keluarga.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: DuitColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        canAddMember
                            ? 'Tambahkan anggota pertama, misalnya '
                                  'profil Adek tanpa akun.'
                            : 'Minta pengelola keluarga menambahkan '
                                  'anggota keluarga.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          color: DuitColors.muted,
                        ),
                      ),
                      if (canAddMember && userDoc?.familyId != null) ...[
                        const SizedBox(height: 16),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(200, 54),
                          ),
                          onPressed: () => _addMember(
                            context,
                            ref,
                            userDoc!.familyId!,
                            actorAccess: userDoc.effectiveAccess!,
                          ),
                          child: Text(
                            isRegularMember
                                ? 'Tambah profil anak'
                                : 'Tambah anggota',
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else
                DuitCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      for (var i = 0; i < members.length; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            indent: 62,
                            color: DuitColors.divider,
                          ),
                        InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  MemberDetailScreen(memberId: members[i].id),
                            ),
                          ),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            child: Row(
                              children: [
                                MemberAvatar(member: members[i], radius: 24),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        members[i].name,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: DuitColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _roleLabel(
                                          members[i],
                                          userDoc?.memberId,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: DuitColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  formatRupiah(
                                    memberBalance(members[i], transactions),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: DuitColors.ink,
                                  ),
                                ),
                                if (isParent && userDoc?.familyId != null)
                                  IconButton(
                                    tooltip:
                                        'Ubah nama dan warna ${members[i].name}',
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 22,
                                      color: DuitColors.muted,
                                    ),
                                    onPressed: () => showEditMemberDialog(
                                      context,
                                      ref,
                                      member: members[i],
                                      familyId: userDoc!.familyId!,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              if (canAddMember) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: DuitColors.blue,
                      minimumSize: const Size.fromHeight(56),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: userDoc?.familyId == null
                        ? null
                        : () => _addMember(
                            context,
                            ref,
                            userDoc!.familyId!,
                            actorAccess: userDoc.effectiveAccess!,
                          ),
                    icon: const DuitIcon(
                      DuitIconKind.plus,
                      color: Colors.white,
                      size: 20,
                    ),
                    label: Text(
                      isRegularMember ? 'Tambah profil anak' : 'Tambah anggota',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'Kelola',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: DuitColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              DuitCard(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  children: [
                    _MenuRow(
                      icon: DuitIconKind.grid,
                      title: 'Kelola kategori',
                      subtitle: 'Kategori bawaan + kustom',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CategorySettingsScreen(),
                        ),
                      ),
                    ),
                    const Divider(
                      height: 1,
                      indent: 66,
                      color: DuitColors.divider,
                    ),
                    _MenuRow(
                      icon: DuitIconKind.mail,
                      title: 'Kode undangan',
                      subtitle: canInvite
                          ? isBootstrapCreator
                                ? 'Buat kode untuk Papa dan Mama'
                                : 'Buat kode untuk anggota baru'
                          : 'Hanya orang tua yang bisa membuat',
                      onTap: canInvite && userDoc != null
                          ? () => _generateInvite(
                              context,
                              ref,
                              userDoc.familyId!,
                              userDoc.uid,
                              parentOnly: isBootstrapCreator,
                            )
                          : null,
                    ),
                    const Divider(
                      height: 1,
                      indent: 66,
                      color: DuitColors.divider,
                    ),
                    _MenuRow(
                      icon: DuitIconKind.mail,
                      title: 'Bot WhatsApp',
                      subtitle: 'Hubungkan nomor untuk catat lewat chat',
                      onTap: userDoc == null
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => WaBotScreen(
                                  user: userDoc,
                                  members: members,
                                ),
                              ),
                            ),
                    ),
                    const Divider(
                      height: 1,
                      indent: 66,
                      color: DuitColors.divider,
                    ),
                    _MenuRow(
                      icon: DuitIconKind.download,
                      title: 'Ekspor data (CSV)',
                      subtitle: 'Unduh riwayat transaksi',
                      onTap: () => _exportCsv(context, ref, members),
                    ),
                    const Divider(
                      height: 1,
                      indent: 66,
                      color: DuitColors.divider,
                    ),
                    _MenuRow(
                      icon: DuitIconKind.wallet,
                      title: 'Saldo uang saat ini',
                      subtitle: 'Tunai, e-wallet, dan bank kamu',
                      onTap: userDoc == null
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (ctx) => OpeningBalanceScreen(
                                  user: userDoc,
                                  members: members,
                                  onDone: () => Navigator.pop(ctx),
                                ),
                              ),
                            ),
                    ),
                    const Divider(
                      height: 1,
                      indent: 66,
                      color: DuitColors.divider,
                    ),
                    _MenuRow(
                      icon: DuitIconKind.home,
                      title: 'Lihat tur lagi',
                      subtitle: 'Tur sorot fitur DuitKita',
                      onTap: userDoc == null
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (ctx) => SpotlightTour(
                                  user: userDoc,
                                  members: members,
                                  onDone: () => Navigator.pop(ctx),
                                ),
                              ),
                            ),
                    ),
                    const Divider(
                      height: 1,
                      indent: 66,
                      color: DuitColors.divider,
                    ),
                    _MenuRow(
                      icon: DuitIconKind.tune,
                      title: 'Profil & pengaturan',
                      subtitle: 'Nama keluarga dan akunmu',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ProfileScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: DuitColors.expense,
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: () => _logout(context, ref),
                  child: const Text('Keluar dari akun'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _roleLabel(MemberModel member, String? myMemberId) {
    final base = member.label.trim().isNotEmpty
        ? member.label.trim()
        : member.name;
    final kind = switch (member.access) {
      AccessLevel.admin => 'pengelola',
      AccessLevel.member => 'anggota',
      AccessLevel.child => 'tanpa akun',
    };
    return '$base · $kind${member.id == myMemberId ? ' · kamu' : ''}';
  }
}

class _MenuRow extends StatelessWidget {
  final DuitIconKind icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _MenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: DuitColors.selectedTint,
              child: DuitIcon(icon, color: DuitColors.blue, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: enabled ? DuitColors.ink : DuitColors.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: DuitColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (enabled)
              const DuitIcon(
                DuitIconKind.chevronRight,
                size: 20,
                color: DuitColors.muted,
              ),
          ],
        ),
      ),
    );
  }
}
