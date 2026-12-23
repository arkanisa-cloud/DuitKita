import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/enums.dart';
import '../../core/money.dart';
import '../../core/exceptions.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';

/// Screen atau Bottom Sheet untuk menambahkan transaksi baru ke dalam keluarga.
class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _amountController = TextEditingController();

  TransactionType _selectedType = TransactionType.expense;
  String? _selectedCategoryId;
  String? _selectedMemberId;
  DateTime _selectedDate = DateTime.now();

  bool _isLoading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  /// Membuka DatePicker bawaan material UI.
  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000), // Batas limit awal histori transaksi
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  /// Menyimpan transaksi ke database melalui Riverpod provider (TransactionService).
  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;

    // Validasi pemilihan dropdown
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Silakan pilih kategori')));
      return;
    }

    if (_selectedMemberId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih anggota keluarga')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userDoc = ref.read(currentUserDocProvider).value;
      if (userDoc == null || userDoc.familyId == null) {
        throw const TransactionException('Gagal memuat data sesi keluarga.');
      }

      final amount = parseRupiah(_amountController.text) ?? 0;

      // Memanggil layanan di layer arsitektur backend
      await ref
          .read(transactionServiceProvider)
          .createTransaction(
            familyId: userDoc.familyId!,
            title: _titleController.text.trim(),
            amount: amount,
            type: _selectedType,
            categoryId: _selectedCategoryId!,
            forMemberId: _selectedMemberId!,
            date: _selectedDate,
          );

      if (mounted) {
        Navigator.pop(context); // Tutup form / layar
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaksi berhasil ditambahkan'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on TransactionException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan tidak terduga: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Membaca daftar kategori dan member secara reaktif
    final categoriesAsync = ref.watch(categoriesProvider);
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Transaksi')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Transaction Type Toggle (SegmentedButton)
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                    value: TransactionType.income,
                    label: Text('Pemasukan'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: Text('Pengeluaran'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                ],
                selected: {_selectedType},
                onSelectionChanged: (Set<TransactionType> selection) {
                  setState(() {
                    _selectedType = selection.first;
                    // Reset kategori ketika tipe transaksi berganti agar tidak ada state yg invalid
                    _selectedCategoryId = null;
                  });
                },
              ),
              const SizedBox(height: 24),

              // 2. Amount Input
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Nominal',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.attach_money),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Nominal wajib diisi';
                  }
                  if (parseRupiah(value) == null) {
                    return 'Nominal harus angka lebih dari 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 3. Title Input
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Judul Transaksi',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.edit),
                ),
                validator: (value) =>
                    value == null || value.isEmpty ? 'Judul wajib diisi' : null,
              ),
              const SizedBox(height: 16),

              // 4. Category Picker (Filtered by Type)
              categoriesAsync.when(
                data: (categories) {
                  final filteredCategories = categories
                      .where((c) => c.type == _selectedType && !c.isArchived)
                      .toList();

                  // Jika kategori untuk tipe ini tidak ada, kita bisa beri informasi (walau idealnya ada data bawaan)
                  if (filteredCategories.isEmpty) {
                    return const Text(
                      'Belum ada kategori. Buat dulu di menu Kelola Kategori.',
                    );
                  }

                  return DropdownButtonFormField<String>(
                    initialValue: _selectedCategoryId,
                    items: filteredCategories.map((category) {
                      return DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      );
                    }).toList(),
                    onChanged: (val) =>
                        setState(() => _selectedCategoryId = val),
                    decoration: InputDecoration(
                      labelText: 'Kategori',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: const Icon(Icons.category),
                    ),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error memuat kategori: $e'),
              ),
              const SizedBox(height: 16),

              // 5. Member Picker
              membersAsync.when(
                data: (members) {
                  if (members.isEmpty) {
                    return const Text('Belum ada anggota keluarga');
                  }

                  return DropdownButtonFormField<String>(
                    initialValue: _selectedMemberId,
                    items: members.map((member) {
                      return DropdownMenuItem(
                        value: member.id,
                        child: Text(member.name),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedMemberId = val),
                    decoration: InputDecoration(
                      labelText: 'Untuk Anggota',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: const Icon(Icons.person),
                    ),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error memuat anggota: $e'),
              ),
              const SizedBox(height: 16),

              // 6. Date Picker Button (Looks like a form field)
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Tanggal Transaksi',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    prefixIcon: const Icon(Icons.calendar_today),
                  ),
                  child: Text(
                    DateFormat('dd MMMM yyyy').format(_selectedDate),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // 7. Save Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isLoading ? null : _saveTransaction,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Simpan Transaksi',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
