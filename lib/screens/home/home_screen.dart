import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../transactions/add_transaction_screen.dart';

// IMPORT 4 HALAMAN YANG SEBELUMNYA "TERSEMBUNYI"
import '../settings/category_settings_screen.dart';
import '../settings/profile_screen.dart';
import '../reports/reports_screen.dart';
import '../family/members_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _selectedMemberFilterId;

  final _currencyFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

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

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('DuitKita Dashboard'),
        // Tombol Logout dipindah ke ProfileScreen agar AppBar lebih bersih
      ),

      // TAMBAHAN BARU: MENU SAMPING (DRAWER)
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.account_balance_wallet,
                      size: 48, color: Colors.white),
                  SizedBox(height: 8),
                  Text('Menu DuitKita',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.bar_chart, color: Colors.blue),
              title: const Text('Laporan & Analitik'),
              onTap: () {
                Navigator.pop(context); // Tutup drawer
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ReportsScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.category, color: Colors.orange),
              title: const Text('Kelola Kategori'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const CategorySettingsScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.family_restroom, color: Colors.green),
              title: const Text('Anggota Keluarga'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const MembersScreen()));
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings, color: Colors.grey),
              title: const Text('Profil & Pengaturan'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ProfileScreen()));
              },
            ),
          ],
        ),
      ),

      body: transactionsAsync.when(
        data: (transactions) {
          final now = DateTime.now();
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

          final filteredTransactions = _selectedMemberFilterId == null
              ? transactions
              : transactions
                  .where((t) => t.forMemberId == _selectedMemberFilterId)
                  .toList();

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Sisa Saldo Bulan Ini',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(
                            _currencyFormatter.format(balance),
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: balance >= 0
                                      ? Colors.green[800]
                                      : Colors.red[800],
                                ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.arrow_downward,
                                          color: Colors.green, size: 16),
                                      const SizedBox(width: 4),
                                      Text('Pemasukan',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(_currencyFormatter.format(totalIncome),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green)),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Row(
                                    children: [
                                      Text('Pengeluaran',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.arrow_upward,
                                          color: Colors.red, size: 16),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(_currencyFormatter.format(totalExpense),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red)),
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
              SliverToBoxAdapter(
                child: membersAsync.when(
                  data: (members) {
                    if (members.isEmpty) return const SizedBox.shrink();
                    return SizedBox(
                      height: 50,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: members.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            final isSelected = _selectedMemberFilterId == null;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: ChoiceChip(
                                label: const Text('Semua'),
                                selected: isSelected,
                                onSelected: (val) {
                                  if (val)
                                    setState(
                                        () => _selectedMemberFilterId = null);
                                },
                              ),
                            );
                          }
                          final member = members[index - 1];
                          final isSelected =
                              _selectedMemberFilterId == member.id;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(member.name),
                              selected: isSelected,
                              backgroundColor: Colors.transparent,
                              onSelected: (val) {
                                setState(() {
                                  _selectedMemberFilterId =
                                      val ? member.id : null;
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
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text('Transaksi Terakhir',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              if (filteredTransactions.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(48.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long,
                            size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text('Belum ada transaksi.',
                            style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final t = filteredTransactions[index];
                      final categoryList =
                          ref.watch(categoriesProvider).value ?? [];

                      String iconName = 'category';
                      try {
                        iconName = categoryList
                            .firstWhere((c) => c.id == t.categoryId)
                            .icon;
                      } catch (_) {}

                      final isIncome = t.isIncome;
                      final sign = isIncome ? '+' : '-';
                      final amountColor = isIncome ? Colors.green : Colors.red;

                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        elevation: 0.5,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: amountColor.withOpacity(0.1),
                            child: Icon(_getCategoryIcon(iconName),
                                color: amountColor),
                          ),
                          title: Text(t.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle:
                              Text(DateFormat('dd MMM yyyy').format(t.date)),
                          trailing: Text(
                            '$sign ${_currencyFormatter.format(t.amount)}',
                            style: TextStyle(
                                color: amountColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 15),
                          ),
                        ),
                      );
                    },
                    childCount: filteredTransactions.length,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, stack) => Center(child: Text('Gagal memuat transaksi: $e')),
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => const AddTransactionScreen()));
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
