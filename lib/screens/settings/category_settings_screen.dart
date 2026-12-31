import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../providers/auth_provider.dart';
import '../../models/category_model.dart';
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
    CategoryModel category,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          category.isSystem
              ? 'Sembunyikan kategori bawaan?'
              : 'Hapus kategori?',
        ),
        content: Text(
          category.isSystem
              ? '${category.name} adalah kategori bawaan, jadi tidak '
                    'dihapus permanen. Ia disembunyikan dari pilihan '
                    'saat mencatat dan bisa dipulihkan kapan saja. '
                    'Transaksi lama tetap aman.'
              : '${category.name} tidak akan muncul lagi saat mencatat. '
                    'Bila sudah pernah dipakai transaksi, ia '
                    'diarsipkan supaya riwayat lama tetap aman dan '
                    'bisa dipulihkan. Bila belum pernah dipakai, ia '
                    'dihapus permanen.',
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
            child: Text(
              category.isSystem ? 'Sembunyikan' : 'Hapus',
              style: const TextStyle(color: Colors.white),
            ),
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
              categoryId: category.id,
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                archived
                    ? '${category.name} disembunyikan. Transaksi lama '
                          'tetap aman dan bisa dipulihkan di bawah.'
                    : '${category.name} dihapus.',
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                e is CategoryException
                    ? e.message
                    : 'Kategori belum bisa dihapus. Coba lagi sebentar.',
              ),
              backgroundColor: DuitColors.expense,
            ),
          );
        }
      }
    }
  }

  Future<void> _restoreCategory(
    BuildContext context,
    WidgetRef ref,
    String familyId,
    CategoryModel category,
  ) async {
    try {
      await ref
          .read(categoryServiceProvider)
          .restoreCategory(familyId: familyId, categoryId: category.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${category.name} dipulihkan.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is CategoryException
                  ? e.message
                  : 'Kategori belum bisa dipulihkan. Coba lagi sebentar.',
            ),
            backgroundColor: DuitColors.expense,
          ),
        );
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
            final expenses = categories.where((c) => c.isExpense).toList();
            final incomes = categories.where((c) => c.isIncome).toList();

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
    List<CategoryModel> categories,
    Color colorTheme,
    String? familyId,
  ) {
    final active = categories.where((c) => !c.isArchived).toList();
    final archived = categories.where((c) => c.isArchived).toList();
    if (active.isEmpty && archived.isEmpty) {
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

    Widget row(CategoryModel category) {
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
            subtitle: Text(
              category.isArchived
                  ? 'Disembunyikan'
                  : category.isSystem
                  ? 'Kategori bawaan'
                  : 'Kategori buatan keluarga',
              style: const TextStyle(fontSize: 13, color: DuitColors.muted),
            ),
            trailing: category.isArchived
                ? TextButton(
                    onPressed: familyId == null
                        ? null
                        : () => _restoreCategory(
                            context,
                            ref,
                            familyId,
                            category,
                          ),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(88, 48),
                    ),
                    child: const Text('Pulihkan'),
                  )
                : IconButton(
                    icon: Icon(
                      category.isSystem
                          ? Icons.visibility_off_outlined
                          : Icons.delete_outline,
                      color: DuitColors.muted,
                    ),
                    tooltip: category.isSystem
                        ? 'Sembunyikan kategori bawaan'
                        : 'Hapus kategori',
                    onPressed: () {
                      if (familyId != null) {
                        _deleteCategory(context, ref, familyId, category);
                      }
                    },
                  ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 96, top: 16),
      children: [
        if (active.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Text(
              'Semua kategori jenis ini sedang disembunyikan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: DuitColors.muted),
            ),
          ),
        for (final category in active) row(category),
        if (archived.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, 8),
            child: Text(
              'Disembunyikan',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: DuitColors.ink,
              ),
            ),
          ),
          for (final category in archived) row(category),
        ],
      ],
    );
  }
}
