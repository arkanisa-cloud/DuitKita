import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

class _CategorySettingsScreenState extends ConsumerState<CategorySettingsScreen> {
  IconData _getCategoryIcon(String iconString) {
    switch (iconString) {
      case 'food':
        return Icons.fastfood;
      case 'transport':
        return Icons.directions_car;
      case 'shopping':
        return Icons.shopping_cart;
      case 'salary':
        return Icons.monetization_on;
      case 'gift':
        return Icons.card_giftcard;
      case 'home':
        return Icons.home;
      case 'health':
        return Icons.local_hospital;
      default:
        return Icons.category;
    }
  }

  Future<void> _showAddCategoryDialog(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    
    // Default form states
    TransactionType selectedType = TransactionType.expense;
    String selectedIconString = 'category';

    final List<Map<String, dynamic>> availableIcons = [
      {'name': 'Makanan', 'value': 'food', 'icon': Icons.fastfood},
      {'name': 'Transport', 'value': 'transport', 'icon': Icons.directions_car},
      {'name': 'Belanja', 'value': 'shopping', 'icon': Icons.shopping_cart},
      {'name': 'Gaji', 'value': 'salary', 'icon': Icons.monetization_on},
      {'name': 'Hadiah', 'value': 'gift', 'icon': Icons.card_giftcard},
      {'name': 'Rumah', 'value': 'home', 'icon': Icons.home},
      {'name': 'Kesehatan', 'value': 'health', 'icon': Icons.local_hospital},
      {'name': 'Lainnya', 'value': 'category', 'icon': Icons.category},
    ];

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
                        value: selectedIconString,
                        items: availableIcons.map((iconData) {
                          return DropdownMenuItem<String>(
                            value: iconData['value'] as String,
                            child: Row(
                              children: [
                                Icon(iconData['icon'] as IconData, size: 20),
                                const SizedBox(width: 8),
                                Text(iconData['name'] as String),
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
                         await ref.read(categoryServiceProvider).createCategory(
                          familyId: userDoc!.familyId!,
                          name: nameController.text.trim(),
                          type: selectedType,
                          icon: selectedIconString,
                        );
                        
                        // Menangani pop context jika widget belum dimount unmounted
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Kategori berhasil ditambahkan!'), backgroundColor: Colors.green),
                          );
                        }
                      } on CategoryException catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                           SnackBar(content: Text(e.message), backgroundColor: Colors.red),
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
    nameController.dispose();
  }

  Future<void> _deleteCategory(BuildContext context, WidgetRef ref, String familyId, String categoryId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kategori?'),
        content: const Text('Kategori ini akan hilang untuk semua anggota. (Transaksi dengan kategori ini tetap ada tapi label kategorinya mungkin hilang)'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true), 
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref.read(categoryServiceProvider).deleteCategory(familyId: familyId, categoryId: categoryId);
        if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Berhasil dihapus')),
            );
        }
      } catch (e) {
         if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Gagal menghapus: $e'), backgroundColor: Colors.red),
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
          title: const Text('Kelola Kategori'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Pengeluaran', icon: Icon(Icons.arrow_upward, size: 16)),
              Tab(text: 'Pemasukan', icon: Icon(Icons.arrow_downward, size: 16)),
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
                _buildCategoryList(expenses, Colors.red, userDoc?.familyId),
                // TAB PEMASUKAN
                _buildCategoryList(incomes, Colors.green, userDoc?.familyId),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Gagal memuat kategori: $e')),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _showAddCategoryDialog(context, ref),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildCategoryList(List categories, Color colorTheme, String? familyId) {
    if (categories.isEmpty) {
      return const Center(child: Text('Belum ada data kategori.'));
    }

    return ListView.builder(
      itemCount: categories.length,
      padding: const EdgeInsets.only(bottom: 80, top: 16),
      itemBuilder: (context, index) {
        final category = categories[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: colorTheme.withOpacity(0.1),
              child: Icon(_getCategoryIcon(category.icon), color: colorTheme),
            ),
            title: Text(category.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.grey),
              onPressed: () {
                if (familyId != null) {
                  _deleteCategory(context, ref, familyId, category.id);
                }
              },
            ),
          ),
        );
      },
    );
  }
}
