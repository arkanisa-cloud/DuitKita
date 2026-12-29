import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/duit_theme.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../core/wa_bot_link.dart';
import '../../models/member_model.dart';
import '../../models/user_model.dart';
import '../../models/wa_link_model.dart';
import '../../models/wa_private_bot_model.dart';
import '../../services/wa_link_service.dart';

/// Layar Bot WhatsApp, dua pilihan: nomor bot disediakan (daftar
/// pakai kode, orang tua mengelola semua anggota dewasa, Kakak
/// hanya dirinya) dan nomor bot sendiri keluarga (hubungkan pakai
/// QR, hanya orang tua yang menghubungkan/memutuskan, Kakak hanya
/// melihat status).
class WaBotScreen extends StatelessWidget {
  final UserModel user;
  final List<MemberModel> members;
  final WaLinkService service;

  /// Pembuka chat bot, bisa diganti saat test.
  final Future<bool> Function(String? text) openChat;

  WaBotScreen({
    super.key,
    required this.user,
    required this.members,
    WaLinkService? service,
    this.openChat = openWaBotChat,
  }) : service = service ?? WaLinkService();

  bool _canManage(MemberModel member) =>
      user.role == UserRole.parent || member.id == user.memberId;

  Future<void> _openChat(BuildContext context, [String? text]) async {
    final opened = await openChat(text);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'WhatsApp belum bisa dibuka. Salin pesannya lalu kirim '
            'ke bot $waBotNumberDisplay.',
          ),
        ),
      );
    }
  }

  Future<void> _createCode(BuildContext context, MemberModel member) async {
    try {
      final code = await service.createLinkCode(
        familyId: user.familyId!,
        memberId: member.id,
        createdBy: user.uid,
      );
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Kode bot untuk ${member.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Dari nomor WhatsApp yang akan dipakai, kirim pesan '
                'ini ke bot DuitKita ($waBotNumberDisplay):',
                style: TextStyle(fontSize: 15, color: DuitColors.ink),
              ),
              const SizedBox(height: 16),
              SelectableText(
                'daftar $code',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: DuitColors.ink,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Kode berlaku 1 hari dan hanya sekali pakai. '
                'Jangan berikan ke orang di luar keluarga.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: DuitColors.muted),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: DuitColors.blue,
                ),
                onPressed: () => _openChat(ctx, 'daftar $code'),
                child: const Text('Daftar lewat WhatsApp'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pesan daftar sudah terisi, tinggal tekan kirim.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: DuitColors.muted),
              ),
            ],
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(96, 52)),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(140, 52)),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: 'daftar $code'));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Pesan daftar tersalin.')),
                );
              },
              child: const Text('Salin pesan'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                e,
                fallback: 'Kode bot belum bisa dibuat. Coba lagi sebentar.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _revoke(BuildContext context, MemberModel member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cabut nomor ${member.name}?'),
        content: const Text(
          'Nomor itu tidak bisa lagi mencatat atau bertanya lewat bot. '
          'Untuk menghubungkan lagi, buat kode baru.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(96, 52)),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DuitColors.expense,
              minimumSize: const Size(120, 52),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cabut'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await service.revokeLink(familyId: user.familyId!, memberId: member.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nomor ${member.name} dicabut dari bot.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                e,
                fallback: 'Belum bisa mencabut. Coba lagi sebentar.',
              ),
            ),
          ),
        );
      }
    }
  }


  bool get _isParent => user.role == UserRole.parent;

  Future<void> _pairPrivate(BuildContext context) async {
    try {
      await service.requestPrivatePairing(
        familyId: user.familyId!,
        requestedBy: user.uid,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Menyiapkan QR. Tunggu sebentar ya.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                e,
                fallback: 'QR belum bisa disiapkan. Coba lagi sebentar.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _disconnectPrivate(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Putuskan bot nomor sendiri?'),
        content: const Text(
          'Sesi bot nomor sendiri dihapus dari server. Keluarga '
          'tetap bisa memakai nomor bot yang disediakan.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(96, 52)),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DuitColors.expense,
              minimumSize: const Size(120, 52),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Putuskan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await service.requestPrivateDisconnect(
        familyId: user.familyId!,
        requestedBy: user.uid,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bot nomor sendiri diputuskan.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                e,
                fallback: 'Belum bisa memutuskan. Coba lagi sebentar.',
              ),
            ),
          ),
        );
      }
    }
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w700,
      color: DuitColors.ink,
    ),
  );

  Widget _privateBotCard(BuildContext context) {
    return StreamBuilder<WaPrivateBotModel>(
      stream: service.watchPrivateBot(user.familyId!),
      builder: (context, snapshot) {
        final bot = snapshot.data ?? const WaPrivateBotModel();
        final waiting = bot.status == 'menunggu_qr';
        return DuitCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle('Nomor bot sendiri'),
              const SizedBox(height: 6),
              const Text(
                'Keluarga memakai nomor WhatsApp khusus bot milik '
                'sendiri. Siapkan nomor khusus untuk bot, jangan '
                'nomor pribadi Papa atau Mama.',
                style: TextStyle(fontSize: 15, color: DuitColors.muted),
              ),
              const SizedBox(height: 14),
              if (snapshot.hasError)
                const Text(
                  'Status bot nomor sendiri belum termuat. Periksa '
                  'koneksi lalu kembali lagi.',
                  style: TextStyle(fontSize: 15, color: DuitColors.ink),
                )
              else if (bot.isConnected) ...[
                Text(
                  'Terhubung • ${bot.maskedPhone ?? ''}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: DuitColors.income,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Bot ini hanya melayani anggota keluarga ini yang '
                  'nomornya sudah terdaftar di bawah.',
                  style: TextStyle(fontSize: 14, color: DuitColors.muted),
                ),
              ] else if (waiting) ...[
                if (bot.hasFreshQr) ...[
                  Center(
                    child: Image.memory(
                      base64Decode(bot.qrPng!.split(',').last),
                      width: 240,
                      height: 240,
                      fit: BoxFit.contain,
                      semanticLabel: 'Kode QR menghubungkan bot nomor sendiri',
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Di HP nomor khusus bot, buka WhatsApp > '
                    'Perangkat tertaut > Tautkan perangkat, lalu '
                    'pindai QR ini. QR berganti otomatis.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: DuitColors.muted),
                  ),
                ] else
                  const Text(
                    'Menyiapkan QR. Tunggu sebentar, QR akan muncul '
                    'di sini dan berganti otomatis.',
                    style: TextStyle(fontSize: 15, color: DuitColors.ink),
                  ),
              ] else
                const Text(
                  'Belum terhubung.',
                  style: TextStyle(fontSize: 15, color: DuitColors.muted),
                ),
              const SizedBox(height: 14),
              if (!_isParent)
                const Text(
                  'Menghubungkan dan memutuskan bot nomor sendiri '
                  'hanya bisa dilakukan Papa atau Mama.',
                  style: TextStyle(fontSize: 14, color: DuitColors.muted),
                )
              else if (bot.isConnected || waiting)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: DuitColors.expense,
                  ),
                  onPressed: () => _disconnectPrivate(context),
                  child: const Text('Putuskan'),
                )
              else
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: DuitColors.blue,
                  ),
                  onPressed: () => _pairPrivate(context),
                  child: const Text('Hubungkan nomor sendiri'),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final adults = members.where((m) => m.role != MemberRole.child).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Bot WhatsApp')),
      body: SafeArea(
        child: StreamBuilder<List<WaLinkModel>>(
          stream: service.watchLinks(user.familyId!),
          builder: (context, snapshot) {
            final links = {
              for (final link in snapshot.data ?? <WaLinkModel>[])
                link.memberId: link,
            };
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                _sectionTitle('Nomor bot disediakan'),
                const SizedBox(height: 6),
                const Text(
                  'Nomor yang terhubung bisa mencatat dan bertanya '
                  'saldo lewat chat ke bot DuitKita.',
                  style: TextStyle(fontSize: 15, color: DuitColors.muted),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: DuitColors.blue,
                  ),
                  onPressed: () => _openChat(context),
                  child: const Text('Buka chat bot'),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: SelectableText(
                    'Nomor bot: $waBotNumberDisplay',
                    style: TextStyle(fontSize: 14, color: DuitColors.muted),
                  ),
                ),
                const SizedBox(height: 14),
                if (snapshot.hasError)
                  const DuitCard(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Status bot belum termuat. Periksa koneksi lalu '
                      'kembali lagi.',
                      style: TextStyle(fontSize: 15, color: DuitColors.ink),
                    ),
                  )
                else
                  DuitCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: [
                        for (var i = 0; i < adults.length; i++) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              indent: 62,
                              color: DuitColors.divider,
                            ),
                          _memberRow(context, adults[i], links[adults[i].id]),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                const Text(
                  'Cara menghubungkan: buat kode, lalu dari nomor '
                  'WhatsApp anggota itu kirim "daftar KODE" ke bot '
                  '0851-5744-3676. Nomor lama otomatis terganti.',
                  style: TextStyle(fontSize: 14, color: DuitColors.muted),
                ),
                const SizedBox(height: 22),
                _privateBotCard(context),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _memberRow(
    BuildContext context,
    MemberModel member,
    WaLinkModel? link,
  ) {
    final linked = link?.isLinked ?? false;
    final canManage = _canManage(member);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          MemberAvatar(member: member, radius: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: DuitColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  linked
                      ? 'Terhubung • ${link!.maskedPhone}'
                      : 'Belum terhubung',
                  style: TextStyle(
                    fontSize: 13,
                    color: linked ? DuitColors.income : DuitColors.muted,
                    fontWeight: linked ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (canManage && linked)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(84, 52),
                foregroundColor: DuitColors.expense,
              ),
              onPressed: () => _revoke(context, member),
              child: const Text('Cabut'),
            )
          else if (canManage)
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(104, 52),
                backgroundColor: DuitColors.blue,
              ),
              onPressed: () => _createCode(context, member),
              child: const Text('Buat kode'),
            ),
        ],
      ),
    );
  }
}
