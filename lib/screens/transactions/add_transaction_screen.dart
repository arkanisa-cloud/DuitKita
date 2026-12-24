import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_icons.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';
import '../../core/money.dart';
import '../../core/transaction_logic.dart';
import '../../models/category_model.dart';
import '../../models/member_model.dart';
import '../../models/transaction_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/transaction_provider.dart';
import '../settings/category_settings_screen.dart';
import 'transaction_widgets.dart';

const _walletOptions = ['Tunai', 'E-wallet', 'Bank'];
const _quickAmounts = [10000, 20000, 50000, 100000];

/// Form tambah dan ubah transaksi, mengikuti acuan desain 02.
class AddTransactionScreen extends ConsumerStatefulWidget {
  final TransactionModel? existing;

  /// Pemilik awal, mis. dari shortcut "Catat Adek" di dashboard.
  final String? initialMemberId;

  const AddTransactionScreen({super.key, this.existing, this.initialMemberId});

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late TransactionType _type;
  String? _categoryId;
  String? _memberId;
  late DateTime _date;
  late String _wallet;
  bool _saving = false;
  String? _errorText;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing?.type ?? TransactionType.expense;
    _categoryId = existing?.categoryId;
    _memberId = existing?.forMemberId ?? widget.initialMemberId;
    _date = existing?.date ?? DateTime.now();
    _wallet = (existing?.wallet.isNotEmpty ?? false)
        ? existing!.wallet
        : _walletOptions.first;
    if (existing != null) {
      _amountController.text = _formatThousands(existing.amount);
      _noteController.text = existing.note;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _formatThousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  void _addQuickAmount(int addition) {
    final current = parseRupiah(_amountController.text) ?? 0;
    _amountController.text = _formatThousands(current + addition);
    _amountController.selection = TextSelection.collapsed(
      offset: _amountController.text.length,
    );
    setState(() => _errorText = null);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickWallet() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Sumber dana',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            for (final option in _walletOptions)
              ListTile(
                minTileHeight: 56,
                title: Text(option, style: const TextStyle(fontSize: 16)),
                trailing: option == _wallet
                    ? const Icon(Icons.check, color: DuitColors.blue)
                    : null,
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _wallet = picked);
  }

  Future<void> _save({
    required List<MemberModel> allowedMembers,
    required List<CategoryModel> categories,
  }) async {
    final amount = parseRupiah(_amountController.text);
    final memberId =
        _memberId ?? (allowedMembers.isEmpty ? null : allowedMembers.first.id);
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    if (amount == null) {
      setState(() => _errorText = 'Isi jumlahnya dulu ya.');
      return;
    }
    if (category == null) {
      setState(() => _errorText = 'Pilih kategorinya dulu ya.');
      return;
    }
    if (memberId == null) {
      setState(() => _errorText = 'Pilih untuk siapa dulu ya.');
      return;
    }
    final user = ref.read(currentUserDocProvider).value;
    if (user?.familyId == null) {
      setState(() => _errorText = 'Data keluarga belum termuat. Coba lagi.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final service = ref.read(transactionServiceProvider);
      if (_isEdit) {
        await service.updateTransaction(
          familyId: user!.familyId!,
          transactionId: widget.existing!.id,
          data: {
            'title': category.name,
            'amount': amount,
            'type': _type,
            'categoryId': category.id,
            'forMemberId': memberId,
            'note': _noteController.text.trim(),
            'wallet': _wallet,
            'date': _date,
          },
        );
      } else {
        await service.createTransaction(
          familyId: user!.familyId!,
          title: category.name,
          amount: amount,
          type: _type,
          categoryId: category.id,
          forMemberId: memberId,
          date: _date,
          note: _noteController.text.trim(),
          wallet: _wallet,
          createdByMemberId: user.memberId,
        );
      }
      navigator.pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isEdit ? 'Perubahan tersimpan.' : 'Transaksi tersimpan.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = friendlyErrorMessage(
            e,
            fallback: 'Gagal menyimpan. Coba lagi.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserDocProvider).value;
    final membersAsync = ref.watch(membersProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: DuitColors.background,
      appBar: AppBar(
        backgroundColor: DuitColors.background,
        foregroundColor: DuitColors.ink,
        elevation: 0,
        title: Text(
          _isEdit ? 'Ubah transaksi' : 'Tambah transaksi',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FriendlyState(
          icon: Icons.cloud_off,
          title: 'Data keluarga belum termuat',
          message: 'Periksa koneksi lalu coba lagi.',
          actionLabel: 'Coba lagi',
          onAction: () => ref.invalidate(membersProvider),
        ),
        data: (members) {
          if (user == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final allowed = recordableMembers(user, members);
          final selectedMemberId =
              _memberId ??
              (allowed.where((m) => m.id == user.memberId).firstOrNull?.id ??
                  (allowed.isEmpty ? null : allowed.first.id));
          return categoriesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => FriendlyState(
              icon: Icons.cloud_off,
              title: 'Kategori belum termuat',
              message: 'Periksa koneksi lalu coba lagi.',
              actionLabel: 'Coba lagi',
              onAction: () => ref.invalidate(categoriesProvider),
            ),
            data: (allCategories) {
              final categories = allCategories
                  .where((c) => c.type == _type && !c.isArchived)
                  .toList();
              return _buildForm(
                allowedMembers: allowed,
                selectedMemberId: selectedMemberId,
                categories: categories,
                allCategories: allCategories,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildForm({
    required List<MemberModel> allowedMembers,
    required String? selectedMemberId,
    required List<CategoryModel> categories,
    required List<CategoryModel> allCategories,
  }) {
    final isToday =
        _date.year == DateTime.now().year &&
        _date.month == DateTime.now().month &&
        _date.day == DateTime.now().day;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        SegmentedButton<TransactionType>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          segments: const [
            ButtonSegment(
              value: TransactionType.expense,
              icon: Icon(Icons.arrow_downward),
              label: Text('Pengeluaran'),
            ),
            ButtonSegment(
              value: TransactionType.income,
              icon: Icon(Icons.arrow_upward),
              label: Text('Pemasukan'),
            ),
          ],
          selected: {_type},
          onSelectionChanged: (selection) {
            setState(() {
              _type = selection.first;
              _categoryId = null;
              _errorText = null;
            });
          },
        ),
        const SizedBox(height: 24),
        const Center(
          child: Text(
            'Jumlah',
            style: TextStyle(fontSize: 15, color: DuitColors.muted),
          ),
        ),
        TextField(
          controller: _amountController,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [_ThousandsFormatter()],
          style: const TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w800,
            color: DuitColors.ink,
          ),
          decoration: const InputDecoration(
            hintText: 'Rp 0',
            hintStyle: TextStyle(color: DuitColors.muted),
            border: InputBorder.none,
            filled: false,
          ),
          onChanged: (_) => setState(() => _errorText = null),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final quick in _quickAmounts)
              ActionChip(
                label: Text('+ ${quick ~/ 1000} rb'),
                labelStyle: const TextStyle(
                  fontSize: 15,
                  color: DuitColors.ink,
                ),
                backgroundColor: Colors.white,
                side: const BorderSide(color: DuitColors.line),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                onPressed: () => _addQuickAmount(quick),
              ),
          ],
        ),
        const SizedBox(height: 28),
        const Text(
          'Untuk siapa?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: DuitColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        if (allowedMembers.isEmpty)
          const Text(
            'Belum ada anggota yang bisa kamu catatkan.',
            style: TextStyle(fontSize: 15, color: DuitColors.muted),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final member in allowedMembers)
                _MemberChoice(
                  member: member,
                  label:
                      member.id ==
                          ref.read(currentUserDocProvider).value?.memberId
                      ? 'Saya (${member.name})'
                      : member.name,
                  selected: member.id == selectedMemberId,
                  onTap: () => setState(() {
                    _memberId = member.id;
                    _errorText = null;
                  }),
                ),
            ],
          ),
        const SizedBox(height: 28),
        const Text(
          'Kategori',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: DuitColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        if (categories.isEmpty)
          const Text(
            'Belum ada kategori untuk jenis ini. Buat lewat Kustom di bawah.',
            style: TextStyle(fontSize: 15, color: DuitColors.muted),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 16,
              crossAxisSpacing: 8,
              childAspectRatio: 0.82,
            ),
            itemCount: categories.length + 1,
            itemBuilder: (context, index) {
              if (index == categories.length) {
                return _CategoryChoice(
                  label: 'Kustom',
                  initial: '+',
                  color: DuitColors.blue,
                  selected: false,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CategorySettingsScreen(),
                    ),
                  ),
                );
              }
              final category = categories[index];
              return _CategoryChoice(
                label: category.name,
                initial: category.name.isEmpty
                    ? '?'
                    : category.name[0].toUpperCase(),
                color: parseHexColor(category.color),
                selected: category.id == _categoryId,
                onTap: () => setState(() {
                  _categoryId = category.id;
                  _errorText = null;
                }),
              );
            },
          ),
        const SizedBox(height: 24),
        DuitCard(
          child: Column(
            children: [
              _FormRow(
                label: 'Tanggal',
                value: isToday
                    ? 'Hari ini, ${formatTanggal(_date)}'
                    : formatTanggal(_date),
                onTap: _pickDate,
              ),
              const Divider(height: 1, color: DuitColors.line),
              _FormRow(
                label: 'Sumber dana',
                value: _wallet,
                onTap: _pickWallet,
              ),
              const Divider(height: 1, color: DuitColors.line),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 110,
                      child: Text(
                        'Keterangan',
                        style: TextStyle(fontSize: 15, color: DuitColors.muted),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _noteController,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontSize: 15,
                          color: DuitColors.ink,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Boleh kosong',
                          hintStyle: TextStyle(color: DuitColors.muted),
                          border: InputBorder.none,
                          filled: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
              : () => _save(
                  allowedMembers: allowedMembers,
                  categories: allCategories,
                ),
          style: FilledButton.styleFrom(
            backgroundColor: DuitColors.blue,
            minimumSize: const Size.fromHeight(60),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: _saving
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_isEdit ? 'Simpan perubahan' : 'Simpan transaksi'),
        ),
      ],
    );
  }
}

class _MemberChoice extends StatelessWidget {
  final MemberModel member;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MemberChoice({
    required this.member,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE3EEFA) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? DuitColors.blue : DuitColors.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MemberAvatar(member: member, radius: 18),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: DuitColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChoice extends StatelessWidget {
  final String label;
  final String initial;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChoice({
    required this.label,
    required this.initial,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: DuitColors.blue, width: 2)
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              if (selected)
                const Positioned(
                  right: -2,
                  top: -2,
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: DuitColors.blue,
                    child: Icon(Icons.check, size: 13, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: DuitColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _FormRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 15, color: DuitColors.muted),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: DuitColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Nominal selalu tampil berformat ribuan saat diketik.
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final value = int.tryParse(digits);
    if (value == null) return oldValue;
    final buffer = StringBuffer('Rp ');
    final text = value.toString();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write('.');
      buffer.write(text[i]);
    }
    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
