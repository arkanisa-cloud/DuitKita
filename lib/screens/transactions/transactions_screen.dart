import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/enums.dart';
import '../../core/transaction_logic.dart';
import '../../models/category_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import 'add_transaction_screen.dart';
import 'transaction_detail_screen.dart';
import 'transaction_widgets.dart';

/// Riwayat lengkap, mengikuti acuan desain 03: cari, filter anggota,
/// kelompok per hari. Filter jenis/kategori/tanggal di lembar filter.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _memberId;
  String? _categoryId;
  TransactionType? _type;
  DateTime? _from;
  DateTime? _to;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  TransactionFilter get _filter => TransactionFilter(
    query: _query,
    memberId: _memberId,
    categoryId: _categoryId,
    type: _type,
    from: _from,
    to: _to,
  );

  Future<void> _openFilterSheet(List<CategoryModel> categories) async {
    var type = _type;
    var categoryId = _categoryId;
    var from = _from;
    var to = _to;
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Saring transaksi',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: DuitColors.ink,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Jenis',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Semua'),
                      selected: type == null,
                      onSelected: (_) => setSheetState(() => type = null),
                    ),
                    ChoiceChip(
                      label: const Text('Pengeluaran'),
                      selected: type == TransactionType.expense,
                      onSelected: (_) =>
                          setSheetState(() => type = TransactionType.expense),
                    ),
                    ChoiceChip(
                      label: const Text('Pemasukan'),
                      selected: type == TransactionType.income,
                      onSelected: (_) =>
                          setSheetState(() => type = TransactionType.income),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Kategori',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: categoryId,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Semua kategori'),
                    ),
                    for (final category in categories)
                      DropdownMenuItem(
                        value: category.id,
                        child: Text(
                          '${category.name} (${category.isIncome ? 'pemasukan' : 'pengeluaran'})',
                        ),
                      ),
                  ],
                  onChanged: (value) => setSheetState(() => categoryId = value),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Tanggal',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: DuitColors.ink,
                  ),
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    from == null || to == null
                        ? 'Semua tanggal'
                        : '${formatTanggal(from!)} sampai ${formatTanggal(to!)}',
                  ),
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      initialDateRange: from != null && to != null
                          ? DateTimeRange(start: from!, end: to!)
                          : null,
                    );
                    if (picked != null) {
                      setSheetState(() {
                        from = picked.start;
                        to = picked.end;
                      });
                    }
                  },
                ),
                if (from != null || to != null)
                  TextButton(
                    onPressed: () => setSheetState(() {
                      from = null;
                      to = null;
                    }),
                    child: const Text('Hapus rentang tanggal'),
                  ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                        ),
                        onPressed: () {
                          setSheetState(() {
                            type = null;
                            categoryId = null;
                            from = null;
                            to = null;
                          });
                        },
                        child: const Text('Atur ulang'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: DuitColors.blue,
                          minimumSize: const Size.fromHeight(54),
                        ),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Terapkan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        _type = type;
        _categoryId = categoryId;
        _from = from;
        _to = to;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final members = ref.watch(membersProvider).value ?? [];
    final categories = ref.watch(categoriesProvider).value ?? [];
    final user = ref.watch(currentUserDocProvider).value;
    final extraFilters = _filter.activeCount - (_memberId != null ? 1 : 0);

    return Scaffold(
      backgroundColor: DuitColors.background,
      appBar: AppBar(
        backgroundColor: DuitColors.background,
        foregroundColor: DuitColors.ink,
        elevation: 0,
        title: const Text(
          'Transaksi',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _openFilterSheet(categories),
            icon: const Icon(Icons.tune, color: DuitColors.blue),
            label: Text(
              extraFilters > 0 ? 'Saring ($extraFilters)' : 'Saring',
              style: const TextStyle(
                color: DuitColors.blue,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: DuitColors.blue,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Cari kategori atau keterangan',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: DuitColors.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: DuitColors.line),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _MemberFilterChip(
                  label: 'Semua',
                  selected: _memberId == null,
                  onTap: () => setState(() => _memberId = null),
                ),
                for (final member in members)
                  _MemberFilterChip(
                    label: member.name,
                    selected: _memberId == member.id,
                    onTap: () => setState(() => _memberId = member.id),
                  ),
              ],
            ),
          ),
          Expanded(
            child: transactionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => FriendlyState(
                icon: Icons.cloud_off,
                title: 'Riwayat belum termuat',
                message: 'Periksa koneksi lalu coba lagi.',
                actionLabel: 'Coba lagi',
                onAction: () => ref.invalidate(transactionsProvider),
              ),
              data: (transactions) {
                if (user == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final filtered = filterTransactions(
                  transactions,
                  filter: _filter,
                  categoryNames: {for (final c in categories) c.id: c.name},
                  memberNames: {for (final m in members) m.id: m.name},
                );
                if (filtered.isEmpty) {
                  final hasFilter =
                      _query.isNotEmpty || _filter.activeCount > 0;
                  return FriendlyState(
                    icon: Icons.receipt_long,
                    title: hasFilter
                        ? 'Tidak ada yang cocok'
                        : 'Belum ada transaksi',
                    message: hasFilter
                        ? 'Coba kata lain atau longgarkan saringannya.'
                        : 'Ketuk tombol tambah untuk mencatat yang pertama.',
                    actionLabel: hasFilter ? 'Hapus saringan' : null,
                    onAction: hasFilter
                        ? () => setState(() {
                            _query = '';
                            _searchController.clear();
                            _memberId = null;
                            _categoryId = null;
                            _type = null;
                            _from = null;
                            _to = null;
                          })
                        : null,
                  );
                }
                final groups = groupTransactionsByDay(filtered);
                final now = DateTime.now();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                  children: [
                    for (final entry in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
                        child: Text(
                          dayGroupLabel(entry.key, now),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: DuitColors.ink,
                          ),
                        ),
                      ),
                      DuitCard(
                        child: Column(
                          children: [
                            for (var i = 0; i < entry.value.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  indent: 68,
                                  color: DuitColors.line,
                                ),
                              TransactionRow(
                                transaction: entry.value[i],
                                categoryName:
                                    categories
                                        .where(
                                          (c) =>
                                              c.id == entry.value[i].categoryId,
                                        )
                                        .firstOrNull
                                        ?.name ??
                                    entry.value[i].title,
                                owner: members
                                    .where(
                                      (m) => m.id == entry.value[i].forMemberId,
                                    )
                                    .firstOrNull,
                                recorder: recorderName(
                                  entry.value[i],
                                  members,
                                  user,
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TransactionDetailScreen(
                                      transactionId: entry.value[i].id,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MemberFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        labelStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : DuitColors.ink,
        ),
        selectedColor: DuitColors.blue,
        backgroundColor: Colors.white,
        side: const BorderSide(color: DuitColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
