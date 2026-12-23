import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../services/invite_service.dart';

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
    String uid,
  ) async {
    try {
      // Kita asumsikan default mengundang Sibling untuk simplicity app saat ini
      // Di versi lebih mature bisa diberikan pop-up pemilihan Role.
      final inviteService = ref.read(inviteServiceProvider);

      final invite = await inviteService.createInvite(
        familyId: familyId,
        role: MemberRole.sibling,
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
          title: const Text('Kode Undangan Berhasil Dibuat'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Berikan kode berikut kepada anggota keluarga baru Anda:',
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
                'Berlaku hingga 7 hari.',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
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
                  const SnackBar(
                    content: Text('Kode undangan disalin ke clipboard!'),
                  ),
                );
              },
              child: const Text('Copy & Tutup'),
            ),
          ],
        ),
      );
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat invite: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Membaca state async list anggota keluarga
    final membersAsync = ref.watch(membersProvider);
    // Membaca user saat ini untuk identifikasi Role (Parent?)
    final userDoc = ref.watch(currentUserDocProvider).value;

    final isParent = userDoc?.role == UserRole.parent;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anggota Keluarga'),
        actions: [
          // Render tombol invite cuma jika user tersebut adalah Parent
          if (isParent && userDoc != null)
            IconButton(
              icon: const Icon(Icons.person_add),
              tooltip: 'Undang Anggota',
              onPressed: () =>
                  _generateInvite(context, ref, userDoc.familyId!, userDoc.uid),
            ),
        ],
      ),
      body: membersAsync.when(
        data: (members) {
          if (members.isEmpty) {
            return const Center(child: Text('Belum ada anggota keluarga.'));
          }

          return ListView.builder(
            itemCount: members.length,
            padding: const EdgeInsets.all(16.0),
            itemBuilder: (context, index) {
              final member = members[index];
              final memberColor = parseHexColor(
                member.color,
                fallback: Colors.green,
              );

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: memberColor.withValues(alpha: 0.2),
                    child: Text(
                      member.name.isNotEmpty
                          ? member.name[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: memberColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    member.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    member.role.name.toUpperCase(),
                    style: TextStyle(
                      color: member.isParent
                          ? Colors.purple[700]
                          : Colors.grey[700],
                      fontWeight: member.isParent
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Gagal memuat anggota: $e')),
      ),
    );
  }
}
