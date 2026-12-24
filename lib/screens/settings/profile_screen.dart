import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_theme.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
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

    // Patuhi clean memory rules
    nameController.dispose();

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

            const Divider(height: 48),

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

            const SizedBox(height: 48),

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
