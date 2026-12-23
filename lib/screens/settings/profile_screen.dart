import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
              backgroundColor: Colors.green,
            ),
          );
        }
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
              content: Text('Terjadi error unhandled: $e'),
              backgroundColor: Colors.red,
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
      appBar: AppBar(title: const Text('Profil & Pengaturan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            // Head Profile Section
            const CircleAvatar(
              radius: 50,
              backgroundColor: Colors.blueAccent,
              child: Icon(Icons.person, size: 50, color: Colors.white),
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
                  ?.copyWith(color: Colors.grey[700]),
            ),
            const SizedBox(height: 8),
            Chip(
              backgroundColor: isParent ? Colors.purple[100] : Colors.blue[100],
              label: Text(
                userDoc.role?.name.toUpperCase() ?? 'UNKNOWN',
                style: TextStyle(
                  color: isParent ? Colors.purple[900] : Colors.blue[900],
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const Divider(height: 48),

            // Family Control Panel Segment
            familyAsync.when(
              data: (family) {
                if (family == null) return const SizedBox.shrink();

                return Card(
                  elevation: 0,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: ListTile(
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
              error: (e, _) => Text('Gagal sinkronisasi data keluarga: $e'),
            ),

            const SizedBox(height: 48),

            // Danger Section - Logout Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                ),
                icon: const Icon(Icons.logout),
                label: const Text(
                  'Keluar dari Akun (Logout)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  // Munculkan dialog konfirmasi exit safety net
                  final bool? logout = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Logout'),
                      content: const Text(
                        'Apakah anda yakin ingin mengakhiri sesi?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Batal'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text(
                            'Logout',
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
