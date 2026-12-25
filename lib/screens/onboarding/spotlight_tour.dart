import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/duit_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/enums.dart';
import '../../models/member_model.dart';
import '../../models/user_model.dart';
import '../family/members_screen.dart';
import '../home/home_screen.dart';
import '../main_shell.dart';
import '../reports/reports_screen.dart';
import '../transactions/add_transaction_screen.dart';
import '../transactions/transactions_screen.dart';
import 'onboarding_screen.dart';

/// Tur sorot fitur: layar asli diredupkan, fitur yang dijelaskan
/// disorot terang. Pengguna hanya menekan Lanjut/Lewati, tidak disuruh
/// mencoba dan tidak ada catatan yang tersimpan selama tur.
/// Langkah terakhir masuk halaman isi saldo asli.
class SpotlightTour extends ConsumerStatefulWidget {
  final UserModel user;
  final List<MemberModel> members;
  final VoidCallback onDone;
  const SpotlightTour({
    super.key,
    required this.user,
    required this.members,
    required this.onDone,
  });

  @override
  ConsumerState<SpotlightTour> createState() => _SpotlightTourState();
}

class _Step {
  final String title;
  final String body;
  const _Step(this.title, this.body);
}

const _steps = [
  _Step(
    'Tombol catat',
    'Ini tombol untuk mencatat uang. Semua catatan dimulai dari sini.',
  ),
  _Step(
    'Pengeluaran dan pemasukan',
    'Pilih Pengeluaran kalau uang keluar, Pemasukan kalau uang masuk. '
        'Lalu isi jumlah, kategori, dan untuk siapa. Ini hanya contoh, '
        'tidak ada yang tersimpan.',
  ),
  _Step(
    'Transfer antaranggota',
    'Transfer memindahkan uang dari kamu ke anggota lain, misalnya '
        'uang saku. Uangnya berpindah, bukan hilang, dan tidak '
        'dihitung pengeluaran.',
  ),
  _Step(
    'Riwayat',
    'Semua catatan keluarga ada di sini. Ketuk satu catatan untuk '
        'melihat atau mengubahnya.',
  ),
  _Step('Laporan', 'Di sini kamu bisa melihat uang habis ke mana tiap bulan.'),
  _Step(
    'Keluarga',
    'Anggota keluarga, kode undangan, dan pengaturan ada di sini. '
        'Semua anggota bisa melihat semua catatan.',
  ),
  _Step('Catat lewat WhatsApp', ''),
];

class _SpotlightTourState extends ConsumerState<SpotlightTour> {
  int _step = 0;
  Rect? _targetRect;

  final _fabKey = GlobalKey();
  final _segmentKey = GlobalKey();
  final _transferKey = GlobalKey();
  final _navKeys = [for (var i = 0; i < 4; i++) GlobalKey()];

  bool get _isSaldoStep => _step == _steps.length;
  bool get _isWhatsAppStep => _step == _steps.length - 1;

  int get _tabIndex => switch (_step) {
    3 => 1,
    4 => 2,
    5 || 6 => 3,
    _ => 0,
  };

  GlobalKey? get _targetKey => switch (_step) {
    0 => _fabKey,
    1 => _segmentKey,
    2 => _transferKey,
    3 => _navKeys[1],
    4 => _navKeys[2],
    5 => _navKeys[3],
    _ => null,
  };

  void _goTo(int step) {
    setState(() {
      _step = step;
      _targetRect = null;
    });
  }

  void _measureTarget() {
    final key = _targetKey;
    if (key == null) return;
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    if (rect != _targetRect && mounted) {
      setState(() => _targetRect = rect);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isSaldoStep) {
      return OpeningBalanceScreen(
        user: widget.user,
        members: widget.members,
        onDone: widget.onDone,
        childStepOnce: true,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureTarget());
    final showForm = _step == 1 || _step == 2;
    return Scaffold(
      body: Stack(
        children: [
          AbsorbPointer(
            child: showForm
                ? AddTransactionScreen(
                    key: ValueKey(_step),
                    initialType: _step == 2
                        ? TransactionType.transfer
                        : TransactionType.expense,
                    tourSegmentKey: _segmentKey,
                    tourTransferKey: _transferKey,
                  )
                : Scaffold(
                    body: IndexedStack(
                      index: _tabIndex,
                      children: [
                        HomeScreen(
                          onOpenTransactions: () {},
                          onOpenReports: () {},
                          onOpenFamily: () {},
                        ),
                        const TransactionsScreen(),
                        const ReportsScreen(),
                        const MembersScreen(),
                      ],
                    ),
                    floatingActionButton: Container(
                      key: _fabKey,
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
                      child: const Center(
                        child: DuitIcon(
                          DuitIconKind.plus,
                          size: 28,
                          color: Colors.white,
                          strokeWidth: 2.2,
                        ),
                      ),
                    ),
                    floatingActionButtonLocation:
                        FloatingActionButtonLocation.centerDocked,
                    bottomNavigationBar: DuitBottomNav(
                      index: _tabIndex,
                      onChanged: (_) {},
                      itemKeys: _navKeys,
                    ),
                  ),
          ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(
                painter: _SpotlightPainter(_targetRect),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          _tourCard(context),
        ],
      ),
    );
  }

  Widget _tourCard(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final target = _targetRect;
    final cardAtTop = target != null && target.center.dy > size.height * 0.5;
    final card = Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3310243E),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _steps[_step].title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: DuitColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          if (_isWhatsAppStep)
            const _WhatsAppExample()
          else
            Text(
              _steps[_step].body,
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: DuitColors.muted,
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (var i = 0; i <= _steps.length; i++)
                Container(
                  width: i == _step ? 20 : 7,
                  height: 7,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    color: i == _step ? DuitColors.blue : DuitColors.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const Spacer(),
              TextButton(
                onPressed: () => _goTo(_steps.length),
                style: TextButton.styleFrom(
                  foregroundColor: DuitColors.muted,
                  minimumSize: const Size(72, 52),
                  textStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Lewati'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _goTo(_step + 1),
                style: FilledButton.styleFrom(minimumSize: const Size(112, 52)),
                child: const Text('Lanjut'),
              ),
            ],
          ),
        ],
      ),
    );
    if (_isWhatsAppStep) {
      return SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: card,
          ),
        ),
      );
    }
    return Positioned(
      left: 0,
      right: 0,
      top: cardAtTop ? MediaQuery.paddingOf(context).top + 16 : null,
      bottom: cardAtTop ? null : 110,
      child: card,
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? target;
  const _SpotlightPainter(this.target);

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xB310243E);
    if (target == null) {
      canvas.drawRect(Offset.zero & size, dim);
      return;
    }
    final hole = RRect.fromRectAndRadius(
      target!.inflate(8),
      const Radius.circular(20),
    );
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(hole);
    canvas.drawPath(path, dim);
    canvas.drawRRect(
      hole,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.target != target;
}

/// Contoh chat bot di langkah WhatsApp. Ditunjukkan, tidak memaksa coba.
class _WhatsAppExample extends StatelessWidget {
  const _WhatsAppExample();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Bubble(text: 'belanja dapur 50rb', mine: true),
        const _Bubble(
          text:
              'Pengeluaran Rp50.000\nKategori: Belanja dapur\n'
              'Untuk: Mama\n\nBalas YA untuk simpan, BATAL untuk batal.',
          mine: false,
        ),
        const _Bubble(text: 'YA', mine: true),
        const _Bubble(text: 'Tersimpan.', mine: false),
        const SizedBox(height: 12),
        const Text(
          'Contoh lain: "jajan 10rb", "gaji masuk 5jt", '
          '"uang saku untuk adek 20rb".',
          style: TextStyle(fontSize: 15, height: 1.45, color: DuitColors.muted),
        ),
        const SizedBox(height: 8),
        const Text(
          'Chat ke bot 0851-5744-3676. Hanya nomor Papa, Mama, dan '
          'Kakak yang dikenali. Boleh tanya bebas juga, misalnya '
          '"saldo Mama berapa" atau "gimana cara transfer". '
          'Transfer tetap lewat aplikasi.',
          style: TextStyle(fontSize: 15, height: 1.45, color: DuitColors.muted),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => launchUrl(
            Uri.parse('https://wa.me/6285157443676?text=bantuan'),
            mode: LaunchMode.externalApplication,
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: const Text('Buka chat bot'),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool mine;
  const _Bubble({required this.text, required this.mine});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? DuitColors.selectedTint : DuitColors.background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            height: 1.4,
            color: DuitColors.ink,
          ),
        ),
      ),
    );
  }
}
