import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../transactions/add_transaction_screen.dart';

/// Halaman Dashboard Utama / Beranda
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // State untuk menyimpan filter berdasarkan anggota keluarga (jika dipilih)
  String? _selectedMemberFilterId;

  // Objek formatter uang format Rupiah
  final _currencyFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  /// Helper untuk mencocokkan id kategori dengan list kategori dari Provider, sehingga iconnya dapat tertampil.
  IconData _getCategoryIcon(String iconString) {
    // Pada implementasi produksi sejati, icon maps dapat didefinisikan ke constant map,
    // Di sini kita fallback ke icon dasar
    switch (iconString) {
      case 'food': return Icons.fastfood;
      case 'transport': return Icons.directions_car;
      case 'shopping': return Icons.shopping_cart;
      case 'salary': return Icons.monetization_on;
      case 'gift': return Icons.card_giftcard;
      default: return Icons.category;
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('DuitKita Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              ref.read(authServiceProvider).logout();
            },
          ),
        ],
      ),
      body: transactionsAsync.when(
        data: (transactions) {
          // --- 1. LOGIKA SUMARRY CARD ---
          final now = DateTime.now();
          // Filter transaksi hanya untuk bulan dan tahun ini
          final currentMonthTransactions = transactions.where((t) {
            return t.date.month == now.month && t.date.year == now.year;
          }).toList();

          double totalIncome = 0;
          double totalExpense = 0;

          for (final t in currentMonthTransactions) {
            if (t.isIncome) totalIncome += t.amount;
            if (t.isExpense) totalExpense += t.amount;
          }

          final balance = totalIncome - totalExpense;

          // --- 2. LOGIKA FILTER LIST ---
          // Ambil daftar transaksi sesuai filter (_selectedMemberFilterId)
          final filteredTransactions = _selectedMemberFilterId == null
              ? transactions
              : transactions.where((t) => t.forMemberId == _selectedMemberFilterId).toList();

          return CustomScrollView(
            slivers: [
              // Summary Card Sliver
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sisa Saldo Bulan Ini',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _currencyFormatter.format(balance),
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: balance >= 0 ? Colors.green[800] : Colors.red[800],
                                ),
                          ),
                          const SizedBox(height: 24),
                          // Row terbagi menjadi Income dan Expense
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Income Column
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.arrow_downward, color: Colors.green, size: 16),
                                      const SizedBox(width: 4),
                                      Text('Pemasukan', style: Theme.of(context).textTheme.bodySmall),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _currencyFormatter.format(totalIncome),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                                  ),
                                ],
                              ),
                              // Expense Column
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Row(
                                    children: [
                                      Text('Pengeluaran', style: Theme.of(context).textTheme.bodySmall),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.arrow_upward, color: Colors.red, size: 16),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _currencyFormatter.format(totalExpense),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Filter Member Chips
              SliverToBoxAdapter(
                child: membersAsync.when(
                  data: (members) {
                    if (members.isEmpty) return const SizedBox.shrink();
                    
                    return SizedBox(
                      height: 50,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: members.length + 1, // +1 untuk pill 'Semua'
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            final isSelected = _selectedMemberFilterId == null;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: ChoiceChip(
                                label: const Text('Semua'),
                                selected: isSelected,
                                onSelected: (val) {
                                  if (val) setState(() => _selectedMemberFilterId = null);
                                },
                              ),
                            );
                          }
                          
                          final member = members[index - 1];
                          final isSelected = _selectedMemberFilterId == member.id;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(member.name),
                              selected: isSelected,
                              backgroundColor: Colors.transparent, // Mengisyaratkan warna default
                              onSelected: (val) {
                                setState(() {
                                  _selectedMemberFilterId = val ? member.id : null;
                                });
                              },
                            ),
                          );
                        },
                      ),
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (e, _) => const SizedBox.shrink(),
                ),
              ),

              // Transaction List Header
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Transaksi Terakhir',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              // Transaction ListView Data (SliverList)
              if (filteredTransactions.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(48.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long, size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'Belum ada transaksi.',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final t = filteredTransactions[index];
                      // Ekstrak kategori reaktif melalui Provider
                      final categoryList = ref.watch(categoriesProvider).value ?? [];
                      // Temukan kategori agar kita bisa akses field 'icon', 
                      // jika tidak temukan pakai fallback default.
                      
                      String iconName = 'category';
                      try {
                        iconName = categoryList.firstWhere((c) => c.id == t.categoryId).icon;
                      } catch (_) {}

                      final isIncome = t.isIncome;
                      final sign = isIncome ? '+' : '-';
                      final amountColor = isIncome ? Colors.green : Colors.red;

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        elevation: 0.5,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: amountColor.withOpacity(0.1),
                            child: Icon(_getCategoryIcon(iconName), color: amountColor),
                          ),
                          title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(DateFormat('dd MMM yyyy').format(t.date)),
                          trailing: Text(
                            '$sign ${_currencyFormatter.format(t.amount)}',
                            style: TextStyle(
                              color: amountColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: filteredTransactions.length,
                  ),
                ),
                
               // Spacer khusus bawah (memberikan ruang agar list view tidak terkepung FAB button)
               const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, stack) => Center(child: Text('Gagal memuat transaksi: $e')),
      ),
      
      // Tombol Tambah Transaksi (FAB)
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // Melakukan navigasi layer ke layout Form penambahan transaksi
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AddTransactionScreen(),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
