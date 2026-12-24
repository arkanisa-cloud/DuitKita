import 'package:material_ui/material_ui.dart';

import '../core/duit_theme.dart';
import 'family/members_screen.dart';
import 'home/home_screen.dart';
import 'reports/reports_screen.dart';
import 'transactions/add_transaction_screen.dart';
import 'transactions/transactions_screen.dart';

/// Kerangka navigasi bawah acuan desain: Beranda, Transaksi, Tambah
/// (tengah, besar, berlabel), Laporan, Keluarga.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _go(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(
            onOpenTransactions: () => _go(1),
            onOpenReports: () => _go(2),
            onOpenFamily: () => _go(3),
          ),
          const TransactionsScreen(),
          const ReportsScreen(),
          const MembersScreen(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: DuitColors.blue,
        foregroundColor: Colors.white,
        tooltip: 'Tambah transaksi',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
        ),
        child: const Icon(Icons.add, size: 30),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: DuitBottomNav(index: _index, onChanged: _go),
    );
  }
}

/// Bilah bawah dengan celah tengah untuk tombol Tambah. Dipisah agar
/// bisa di-widget-test tanpa Firebase.
class DuitBottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;

  const DuitBottomNav({
    super.key,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: Colors.white,
      elevation: 0,
      padding: EdgeInsets.zero,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: DuitColors.line)),
        ),
        child: Row(
          children: [
            _item(0, Icons.home_outlined, 'Beranda'),
            _item(1, Icons.swap_horiz, 'Transaksi'),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 34),
                child: Text(
                  'Tambah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: DuitColors.blue,
                  ),
                ),
              ),
            ),
            _item(2, Icons.bar_chart, 'Laporan'),
            _item(3, Icons.people_outline, 'Keluarga'),
          ],
        ),
      ),
    );
  }

  Widget _item(int itemIndex, IconData icon, String label) {
    final selected = index == itemIndex;
    final color = selected ? DuitColors.blue : DuitColors.muted;
    return Expanded(
      child: InkWell(
        onTap: () => onChanged(itemIndex),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? DuitColors.selectedTint
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
