import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../providers/auth_provider.dart';
import '../../providers/transaction_provider.dart';

class CategorySettingsScreen extends ConsumerStatefulWidget {
  const CategorySettingsScreen({super.key});

  @override
  ConsumerState<CategorySettingsScreen> createState() =>
      _CategorySettingsScreenState();
}

class _CategorySettingsScreenState
    extends ConsumerState<CategorySettingsScreen> {
  Future<void> _showAddCategoryDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();

    // Default form states
    TransactionType selectedType = TransactionType.expense;
    String selectedIconString = 'category';

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Tambah Kategori Baru'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Toggle pemasukan/pengeluaran
                      SegmentedButton<TransactionType>(
                        segments: const [
                          ButtonSegment(
                            value: TransactionType.income,
                            label: Text('Pemasukan'),
                          ),
                          ButtonSegment(
                            value: TransactionType.expense,
                            label: Text('Pengeluaran'),
                          ),
                        ],
                        selected: {selectedType},
                        onSelectionChanged: (selection) {
                          setStateDialog(() {
                            selectedType = selection.first;
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // Input Name
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Kategori',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? 'Nama tidak boleh kosong'
                            : null,
                      ),
                      const SizedBox(height: 16),

                      // Icon Picker
                      DropdownButtonFormField<String>(
                        initialValue: selectedIconString,
                        items: categoryIconChoices.map((choice) {
                          return DropdownMenuItem<String>(
                            value: choice.value,
                            child: Row(
                              children: [
                                Icon(categoryIcon(choice.value), size: 20),
                                const SizedBox(width: 8),
                                Text(choice.name),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setStateDialog(() => selectedIconString = val!);
                        },
                        decoration: const InputDecoration(
                          labelText: 'Ikon',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (formKey.currentState!.validate()) {
                      final userDoc = ref.read(currentUserDocProvider).value;
                      if (userDoc?.familyId == null) return;

                      try {
                        await ref
                            .read(categoryServiceProvider)
                            .createCategory(
                              familyId: userDoc!.familyId!,
                              name: nameController.text.trim(),
                              type: selectedType,
                              icon: selectedIconString,
                            );

                        // Menangani pop context jika widget belum dimount unmounted
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Kategori berhasil ditambahkan!'),
                              backgroundColor: DuitColors.income,
                            ),
                          );
                        }
                      } on CategoryException catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(e.message),
                              backgroundColor: DuitColors.expense,
                            ),
                          );
                        }
                      }
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    // Dispose manual variable after close dialog
    Future<void>.delayed(
      const Duration(milliseconds: 400),
      nameController.dispose,
    );
  }

  Future<void> _deleteCategory(
    BuildContext context,
    WidgetRef ref,
    String familyId,
    String categoryId,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kategori?'),
        content: const Text(
          'Kategori ini tidak akan muncul lagi saat mencatat. Transaksi lama tetap aman: bila kategori sudah pernah dipakai, ia diarsipkan, bukan dihapus.',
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
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final archived = await ref
            .read(categoryServiceProvider)
            .deleteOrArchiveCategory(
              familyId: familyId,
              categoryId: categoryId,
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                archived
                    ? 'Kategori diarsipkan. Transaksi lama tetap aman.'
                    : 'Kategori dihapus.',
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Kategori belum bisa dihapus. Coba lagi sebentar.'),
              backgroundColor: DuitColors.expense,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final userDoc = ref.watch(currentUserDocProvider).value;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          leadingWidth: 76,
          leading: const DuitBackButton(),
          title: const Text('Kelola kategori'),
          bottom: const TabBar(
            tabs: [
              Tab(
                text: 'Pengeluaran',
                icon: Icon(Icons.arrow_downward, size: 18),
              ),
              Tab(text: 'Pemasukan', icon: Icon(Icons.arrow_upward, size: 18)),
            ],
          ),
        ),
        body: categoriesAsync.when(
          data: (categories) {
            final active = categories.where((c) => !c.isArchived).toList();
            final expenses = active.where((c) => c.isExpense).toList();
            final incomes = active.where((c) => c.isIncome).toList();

            return TabBarView(
              children: [
                // TAB PENGELUARAN
                _buildCategoryList(
                  expenses,
                  DuitColors.expense,
                  userDoc?.familyId,
                ),
                // TAB PEMASUKAN
                _buildCategoryList(
                  incomes,
                  DuitColors.income,
                  userDoc?.familyId,
                ),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => FriendlyState(
            icon: Icons.cloud_off,
            title: 'Kategori belum termuat',
            message: 'Periksa koneksi lalu coba lagi.',
            actionLabel: 'Coba lagi',
            onAction: () => ref.invalidate(categoriesProvider),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: DuitColors.blue,
          foregroundColor: Colors.white,
          onPressed: () => _showAddCategoryDialog(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('Kategori'),
        ),
      ),
    );
  }

  Widget _buildCategoryList(
    List categories,
    Color colorTheme,
    String? familyId,
  ) {
    if (categories.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Belum ada kategori. Kategori bawaan bisa dibuat sekarang.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: familyId == null
                    ? null
                    : () async {
                        try {
                          await ref
                              .read(categoryServiceProvider)
                              .seedSystemCategories(familyId);
                        } on CategoryException catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(e.message),
                                backgroundColor: DuitColors.expense,
                              ),
                            );
                          }
                        }
                      },
                child: const Text('Buat kategori bawaan'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: categories.length,
      padding: const EdgeInsets.only(bottom: 80, top: 16),
      itemBuilder: (context, index) {
        final category = categories[index];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          child: DuitCard(
            child: ListTile(
              minTileHeight: 64,
              leading: CircleAvatar(
                backgroundColor: colorTheme.withValues(alpha: 0.1),
                child: Icon(categoryIcon(category.icon), color: colorTheme),
              ),
              title: Text(
                category.name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: DuitColors.muted),
                tooltip: 'Hapus kategori',
                onPressed: () {
                  if (familyId != null) {
                    _deleteCategory(context, ref, familyId, category.id);
                  }
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
