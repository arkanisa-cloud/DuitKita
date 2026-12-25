import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/duit_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../core/money.dart';
import '../../core/transaction_logic.dart';
import '../../models/member_model.dart';
import '../../models/user_model.dart';
import '../../providers/family_provider.dart';

/// Satu tahap tur fitur: ikon besar, judul pendek, dua kalimat sederhana.
class _TourStep {
  final DuitIconKind icon;
  final String title;
  final String body;
  const _TourStep(this.icon, this.title, this.body);
}

const _tourSteps = [
  _TourStep(
    DuitIconKind.home,
    'Selamat datang di DuitKita',
    'Ini catatan uang keluarga. Semua anggota bisa melihat catatannya.',
  ),
  _TourStep(
    DuitIconKind.plus,
    'Catat uang masuk dan keluar',
    'Tekan tombol + besar di tengah bawah. Isi jumlahnya, lalu simpan.',
  ),
  _TourStep(
    DuitIconKind.receipt,
    'Riwayat',
    'Semua catatan ada di Riwayat. Ketuk satu catatan untuk melihat '
        'atau mengubahnya.',
  ),
  _TourStep(
    DuitIconKind.chart,
    'Laporan',
    'Di Laporan kamu bisa melihat uang habis ke mana tiap bulan.',
  ),
  _TourStep(
    DuitIconKind.mail,
    'Catat lewat WhatsApp',
    'Chat ke bot DuitKita, contohnya "belanja dapur 50rb". '
        'Lalu balas YA untuk menyimpan.',
  ),
];

/// Tur fitur bertahap. [onFinish] dipanggil saat Mulai atau Lewati.
/// Dipakai onboarding pertama dan menu "Lihat tur lagi".
class TourScreen extends StatefulWidget {
  final VoidCallback onFinish;
  const TourScreen({super.key, required this.onFinish});

  @override
  State<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends State<TourScreen> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final step = _tourSteps[_step];
    final last = _step == _tourSteps.length - 1;
    return Scaffold(
      backgroundColor: DuitColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onFinish,
                  style: TextButton.styleFrom(
                    foregroundColor: DuitColors.muted,
                    minimumSize: const Size(64, 48),
                    textStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Lewati'),
                ),
              ),
              const Spacer(),
              Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(
                  color: DuitColors.selectedTint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: DuitIcon(
                  step.icon,
                  size: 56,
                  color: DuitColors.blue,
                  strokeWidth: 1.8,
                ),
              ),
              const SizedBox(height: 32),
              Text(
                step.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: DuitColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                step.body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  height: 1.5,
                  color: DuitColors.muted,
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _tourSteps.length; i++)
                    Container(
                      width: i == _step ? 24 : 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: i == _step ? DuitColors.blue : DuitColors.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  if (last) {
                    widget.onFinish();
                  } else {
                    setState(() => _step++);
                  }
                },
                child: Text(last ? 'Mulai' : 'Lanjut'),
              ),
              if (_step > 0)
                TextButton(
                  onPressed: () => setState(() => _step--),
                  style: TextButton.styleFrom(
                    foregroundColor: DuitColors.muted,
                    minimumSize: const Size(64, 48),
                    textStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Kembali'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Isian saldo awal per jenis uang, dipakai wizard dan halaman anggota.
/// [onChanged] menerima map tunai/ewallet/bank setiap ada perubahan.
class OpeningBalancesForm extends StatefulWidget {
  final Map<String, int> initial;
  final ValueChanged<Map<String, int>> onChanged;
  const OpeningBalancesForm({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  @override
  State<OpeningBalancesForm> createState() => _OpeningBalancesFormState();
}

class _OpeningBalancesFormState extends State<OpeningBalancesForm> {
  static const _fields = [
    ('tunai', 'Tunai', 'Uang di dompet'),
    ('ewallet', 'E-wallet', 'DANA, OVO, GoPay'),
    ('bank', 'Bank / ATM', 'Uang di rekening'),
  ];

  late final Map<String, TextEditingController> _controllers = {
    for (final (key, _, _) in _fields)
      key: TextEditingController(
        text: (widget.initial[key] ?? 0) == 0
            ? ''
            : 'Rp ${formatThousands(widget.initial[key]!)}',
      ),
  };

  Map<String, int> get _values => {
    for (final (key, _, _) in _fields)
      key: parseRupiah(_controllers[key]!.text) ?? 0,
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _values.values.fold(0, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (key, label, hint) in _fields) ...[
          Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: DuitColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hint,
            style: const TextStyle(fontSize: 14, color: DuitColors.muted),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controllers[key],
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              ThousandsInputFormatter(),
            ],
            style: const TextStyle(fontSize: 18, color: DuitColors.ink),
            decoration: const InputDecoration(
              hintText: 'Rp 0',
              constraints: BoxConstraints(minHeight: 60),
            ),
            onChanged: (_) {
              setState(() {});
              widget.onChanged(_values);
            },
          ),
          const SizedBox(height: 20),
        ],
        DuitCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Total uangmu',
                  style: TextStyle(fontSize: 16, color: DuitColors.muted),
                ),
              ),
              Text(
                formatRupiah(total),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Onboarding pertama: tur, lalu wizard uang saat ini untuk diri
/// sendiri, lalu tawaran mengisi punya child. [onDone] sesudah semua
/// selesai atau dilewati.
class OnboardingScreen extends ConsumerStatefulWidget {
  final UserModel user;
  final List<MemberModel> members;
  final VoidCallback onDone;
  const OnboardingScreen({
    super.key,
    required this.user,
    required this.members,
    required this.onDone,
  });

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  // 0 tur, 1 wizard sendiri, 2 wizard child.
  int _phase = 0;
  bool _saving = false;
  String? _errorText;
  Map<String, int> _values = const {};

  MemberModel? get _self =>
      widget.members.where((m) => m.id == widget.user.memberId).firstOrNull;

  MemberModel? get _child =>
      widget.members.where((m) => m.role == MemberRole.child).firstOrNull;

  void _nextAfterSelf() {
    if (_child == null) {
      widget.onDone();
    } else {
      setState(() {
        _phase = 2;
        _values = _child!.effectiveOpeningBalances;
        _errorText = null;
      });
    }
  }

  Future<void> _save(MemberModel member, VoidCallback next) async {
    setState(() {
      _saving = true;
      _errorText = null;
    });
    final values = {for (final key in walletKeys) key: _values[key] ?? 0};
    try {
      await ref
          .read(memberServiceProvider)
          .updateMember(
            familyId: widget.user.familyId!,
            memberId: member.id,
            data: {
              'openingBalances': values,
              'openingBalance': values.values.fold(0, (a, b) => a + b),
            },
          );
      if (mounted) {
        setState(() => _saving = false);
        next();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = friendlyErrorMessage(
            e,
            fallback: 'Gagal menyimpan. Coba lagi ya.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == 0) {
      return TourScreen(
        onFinish: () => setState(() {
          _phase = 1;
          _values = _self?.effectiveOpeningBalances ?? const {};
        }),
      );
    }
    final member = _phase == 1 ? _self : _child;
    if (member == null) {
      // Profil belum termuat; jangan kunci pengguna di sini.
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final isSelf = _phase == 1;
    return Scaffold(
      backgroundColor: DuitColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          children: [
            Text(
              isSelf
                  ? 'Uangmu sekarang ada berapa?'
                  : 'Uang ${member.name} sekarang ada berapa?',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: DuitColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isSelf
                  ? 'Isi uang yang kamu punya sekarang. Boleh dikosongkan, '
                        'nanti bisa diubah di halaman Keluarga.'
                  : 'Sekalian isi punya ${member.name}. Boleh dilewati.',
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: DuitColors.muted,
              ),
            ),
            const SizedBox(height: 28),
            OpeningBalancesForm(
              key: ValueKey(member.id),
              initial: member.effectiveOpeningBalances,
              onChanged: (values) => _values = values,
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 16),
              Text(
                _errorText!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: DuitColors.expense,
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () =>
                        _save(member, isSelf ? _nextAfterSelf : widget.onDone),
              child: _saving
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _saving
                  ? null
                  : (isSelf ? _nextAfterSelf : widget.onDone),
              style: TextButton.styleFrom(
                foregroundColor: DuitColors.muted,
                minimumSize: const Size.fromHeight(52),
                textStyle: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Lewati dulu'),
            ),
          ],
        ),
      ),
    );
  }
}
