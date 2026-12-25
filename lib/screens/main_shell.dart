import 'package:material_ui/material_ui.dart';

import '../core/duit_icons.dart';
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
      floatingActionButton: Container(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(
          color: DuitColors.blue,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x551565C0),
              blurRadius: 12,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
            ),
            child: const Center(
              child: DuitIcon(
                DuitIconKind.plus,
                size: 28,
                color: Colors.white,
                strokeWidth: 2.2,
              ),
            ),
          ),
        ),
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

  /// Kunci per item untuk sorotan tur fitur, urutan Beranda, Transaksi,
  /// Laporan, Keluarga.
  final List<GlobalKey>? itemKeys;

  const DuitBottomNav({
    super.key,
    required this.index,
    required this.onChanged,
    this.itemKeys,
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
            _item(0, DuitIconKind.home, 'Beranda'),
            _item(1, DuitIconKind.swap, 'Transaksi'),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text(
                  'Tambah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: DuitColors.blue,
                  ),
                ),
              ),
            ),
            _item(2, DuitIconKind.chart, 'Laporan'),
            _item(3, DuitIconKind.family, 'Keluarga'),
          ],
        ),
      ),
    );
  }

  Widget _item(int itemIndex, DuitIconKind icon, String label) {
    final selected = index == itemIndex;
    final color = selected ? DuitColors.blue : DuitColors.navInactive;
    return Expanded(
      key: itemKeys?[itemIndex],
      child: InkWell(
        onTap: () => onChanged(itemIndex),
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? DuitColors.selectedTint
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: DuitIcon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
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
