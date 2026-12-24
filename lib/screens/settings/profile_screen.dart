import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_theme.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../core/offline_write.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';

/// Halaman Profil dan Pengaturan
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Logic rename keluarga eksklusif untuk peran Parent
  Future<void> _renameFamily(
    BuildContext context,
    WidgetRef ref,
    String familyId,
    String oldName,
  ) async {
    final nameController = TextEditingController(text: oldName);

    final String? newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Nama Keluarga'),
        content: TextFormField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Nama Keluarga Baru',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                Navigator.pop(ctx, nameController.text.trim());
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    Future<void>.delayed(
      const Duration(milliseconds: 400),
      nameController.dispose,
    );

    if (newName != null && newName != oldName && context.mounted) {
      try {
        await ref
            .read(familyServiceProvider)
            .updateFamilyName(familyId, newName);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nama keluarga berhasil diperbarui!'),
              backgroundColor: DuitColors.income,
            ),
          );
        }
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
                'Nama keluarga belum bisa diubah. Coba lagi sebentar.',
              ),
              backgroundColor: DuitColors.expense,
            ),
          );
        }
      }
    }
  }

  /// Ganti nama akun sendiri. Nama panggilan di keluarga (Papa/Mama/
  /// Kakak/Adek) adalah data anggota: diubah orang tua dari tab
  /// Keluarga, sesuai hak di Firestore Rules.
  Future<void> _editOwnName(
    BuildContext context,
    WidgetRef ref,
    String oldName,
  ) async {
    final controller = TextEditingController(text: oldName);
    String? errorText;
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nama akunmu'),
          content: TextField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Nama',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(120, 52)),
              onPressed: () {
                final name = controller.text.trim();
                if (name.isEmpty) {
                  setDialogState(() => errorText = 'Isi namanya dulu ya.');
                  return;
                }
                Navigator.pop(ctx, name);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 400), controller.dispose);
    if (newName == null || newName == oldName || !context.mounted) return;
    try {
      final synced = await ref.read(authServiceProvider).updateOwnName(newName);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              savedSyncMessage(synced: synced, syncedText: 'Nama tersimpan.'),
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

  Future<void> _resetPassword(
    BuildContext context,
    WidgetRef ref,
    String email,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atur ulang kata sandi?'),
        content: Text(
          'Kami kirim tautan ke $email untuk membuat kata sandi baru. '
          'Kata sandi lama tetap berlaku sampai kamu menggantinya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(150, 52)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kirim email'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(authServiceProvider).sendPasswordReset(email);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cek emailmu ya. Tautan atur ulang kata sandi sudah '
              'dikirim; cek juga folder spam.',
            ),
            duration: Duration(seconds: 7),
          ),
        );
      }
    } on AuthException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch streams secara reaktif, UI akan me-render instan ketika backend merubah data.
    final userDoc = ref.watch(currentUserDocProvider).value;
    final familyAsync = ref.watch(familyProvider);

    if (userDoc == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isParent = userDoc.role == UserRole.parent;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 76,
        leading: const DuitBackButton(),
        title: const Text('Profil & pengaturan'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          children: [
            // Head Profile Section
            const CircleAvatar(
              radius: 44,
              backgroundColor: DuitColors.blue,
              child: Icon(Icons.person_outline, size: 44, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(
              userDoc.name,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              userDoc.email,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: DuitColors.muted),
            ),
            const SizedBox(height: 8),
            Chip(
              backgroundColor: DuitColors.selectedTint,
              side: const BorderSide(color: DuitColors.line),
              label: Text(
                isParent ? 'Orang tua' : 'Kakak',
                style: const TextStyle(
                  color: DuitColors.blue,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(height: 28),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Akunmu',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            DuitCard(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                children: [
                  ListTile(
                    minTileHeight: 68,
                    leading: const Icon(Icons.person_outline, size: 28),
                    title: const Text('Nama akun'),
                    subtitle: Text(userDoc.name),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: 'Ubah nama akun',
                      onPressed: () => _editOwnName(context, ref, userDoc.name),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    indent: 64,
                    color: DuitColors.divider,
                  ),
                  ListTile(
                    minTileHeight: 68,
                    leading: const Icon(Icons.mail_outline, size: 28),
                    title: const Text('Email'),
                    subtitle: Text(userDoc.email),
                  ),
                  const Divider(
                    height: 1,
                    indent: 64,
                    color: DuitColors.divider,
                  ),
                  ListTile(
                    minTileHeight: 68,
                    leading: const Icon(Icons.lock_outline, size: 28),
                    title: const Text('Atur ulang kata sandi'),
                    subtitle: const Text('Lewat tautan di email'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _resetPassword(context, ref, userDoc.email),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isParent
                  ? 'Nama panggilan dan warna anggota diubah dari tab '
                        'Keluarga, ketuk ikon pensil di nama anggota.'
                  : 'Nama panggilan dan warna anggota di keluarga '
                        'diubah oleh Papa atau Mama dari tab Keluarga.',
              style: const TextStyle(fontSize: 14, color: DuitColors.muted),
            ),
            const SizedBox(height: 28),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Keluarga',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Family Control Panel Segment
            familyAsync.when(
              data: (family) {
                if (family == null) return const SizedBox.shrink();

                return DuitCard(
                  child: ListTile(
                    minTileHeight: 72,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: const Icon(Icons.family_restroom, size: 32),
                    title: const Text('Nama Keluarga'),
                    subtitle: Text(
                      family.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    trailing: isParent
                        ? IconButton(
                            icon: const Icon(Icons.edit),
                            tooltip: 'Ubah Nama Keluarga',
                            onPressed: () => _renameFamily(
                              context,
                              ref,
                              family.id,
                              family.name,
                            ),
                          )
                        : null,
                  ),
                );
              },
              loading: () => const Center(child: LinearProgressIndicator()),
              error: (e, _) => const Text(
                'Data keluarga belum termuat. Periksa koneksi lalu coba lagi.',
                style: TextStyle(color: DuitColors.muted),
              ),
            ),

            const SizedBox(height: 32),

            // Danger Section - Logout Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  foregroundColor: DuitColors.expense,
                  side: const BorderSide(color: DuitColors.line),
                ),
                icon: const Icon(Icons.logout),
                label: const Text(
                  'Keluar dari akun',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  // Munculkan dialog konfirmasi exit safety net
                  final bool? logout = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Keluar dari akun?'),
                      content: const Text(
                        'Kamu perlu masuk lagi untuk melihat keuangan keluarga.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Batal'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DuitColors.expense,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text(
                            'Keluar',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (logout == true) {
                    ref.read(authServiceProvider).logout();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
