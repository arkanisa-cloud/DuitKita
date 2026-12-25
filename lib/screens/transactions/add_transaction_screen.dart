import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_icons.dart';
import '../../core/duit_icons.dart';
import '../../core/enums.dart';
import '../../core/exceptions.dart';

import 'package:uuid/uuid.dart';

import '../../core/money.dart';
import '../../core/offline_write.dart';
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

  /// Jenis awal, mis. transfer dari shortcut dashboard.
  final TransactionType? initialType;

  /// Kunci sorotan tur fitur pada pilihan jenis dan bagian transfer.
  final GlobalKey? tourSegmentKey;
  final GlobalKey? tourTransferKey;

  const AddTransactionScreen({
    super.key,
    this.existing,
    this.initialMemberId,
    this.initialType,
    this.tourSegmentKey,
    this.tourTransferKey,
  });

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
  String? _fromId;
  String? _toId;
  bool _walletSeeded = false;
  late DateTime _date;
  late String _wallet;
  bool _saving = false;

  /// Id dokumen dibuat sekali per form: simpan ulang/retry menulis
  /// dokumen yang sama, transaksi tidak dobel.
  final String _draftId = const Uuid().v4();
  String? _errorText;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing?.type ?? widget.initialType ?? TransactionType.expense;
    _categoryId = existing?.categoryId;
    _memberId = existing?.forMemberId ?? widget.initialMemberId;
    _fromId = existing?.fromMemberId;
    _toId = existing?.toMemberId;
    _date = existing?.date ?? DateTime.now();
    _wallet = (existing?.wallet.isNotEmpty ?? false)
        ? existing!.wallet
        : _walletOptions.first;
    if (existing != null) {
      _amountController.text = formatThousands(existing.amount);
      _noteController.text = existing.note;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _addQuickAmount(int addition) {
    final current = parseRupiah(_amountController.text) ?? 0;
    _amountController.text = formatThousands(current + addition);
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
    final isTransfer = _type == TransactionType.transfer;
    if (isTransfer &&
        _fromId != ref.read(currentUserDocProvider).value?.memberId) {
      setState(
        () => _errorText = 'Transfer hanya bisa dari dirimu sendiri ya.',
      );
      return;
    }
    if (isTransfer && (_fromId == null || _toId == null)) {
      setState(() => _errorText = 'Pilih pengirim dan penerimanya dulu ya.');
      return;
    }
    if (isTransfer && _fromId == _toId) {
      setState(() => _errorText = 'Pengirim dan penerima tidak boleh sama ya.');
      return;
    }
    if (!isTransfer && category == null) {
      setState(() => _errorText = 'Pilih kategorinya dulu ya.');
      return;
    }
    if (!isTransfer && memberId == null) {
      setState(() => _errorText = 'Pilih untuk siapa dulu ya.');
      return;
    }
    if (!isTransfer && !allowedMembers.any((m) => m.id == memberId)) {
      setState(
        () => _errorText =
            'Catatan ini milik anggota lain, jadi tidak bisa kamu ubah.',
      );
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
      final bool synced;
      if (_isEdit) {
        synced = await service.updateTransaction(
          familyId: user!.familyId!,
          transactionId: widget.existing!.id,
          data: {
            'title': isTransfer ? 'Transfer' : category!.name,
            'amount': amount,
            'type': _type,
            'categoryId': isTransfer ? '' : category!.id,
            // forMemberId = pengirim, agar hak rules lama tetap berlaku.
            'forMemberId': isTransfer ? _fromId : memberId,
            'fromMemberId': isTransfer ? _fromId : null,
            'toMemberId': isTransfer ? _toId : null,
            'note': _noteController.text.trim(),
            'wallet': _wallet,
            'date': _date,
          },
        );
      } else {
        synced = await service.createTransaction(
          id: _draftId,
          familyId: user!.familyId!,
          title: isTransfer ? 'Transfer' : category!.name,
          amount: amount,
          type: _type,
          categoryId: isTransfer ? '' : category!.id,
          forMemberId: isTransfer ? _fromId! : memberId!,
          fromMemberId: isTransfer ? _fromId : null,
          toMemberId: isTransfer ? _toId : null,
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
            savedSyncMessage(
              synced: synced,
              syncedText: _isEdit
                  ? 'Perubahan tersimpan.'
                  : isTransfer
                  ? 'Transfer tersimpan.'
                  : 'Transaksi tersimpan.',
            ),
          ),
          duration: Duration(seconds: synced ? 4 : 7),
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
    if (!_isEdit && !_walletSeeded) {
      final last = lastWallet(ref.watch(transactionsProvider).value ?? []);
      if (_walletOptions.contains(last)) _wallet = last;
      _walletSeeded = true;
    }

    return Scaffold(
      backgroundColor: DuitColors.background,
      appBar: AppBar(
        leadingWidth: 76,
        leading: const DuitBackButton(),
        backgroundColor: DuitColors.background,
        foregroundColor: DuitColors.ink,
        elevation: 0,
        title: Text(
          _type == TransactionType.transfer
              ? (_isEdit ? 'Ubah transfer' : 'Transfer antaranggota')
              : (_isEdit ? 'Ubah transaksi' : 'Tambah transaksi'),
          style: const TextStyle(fontWeight: FontWeight.w700),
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
          // Transfer selalu dari diri sendiri.
          _fromId ??= user.memberId;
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
                allMembers: members,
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
    required List<MemberModel> allMembers,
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
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
      children: [
        Container(
          key: widget.tourSegmentKey,
          height: 50,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: DuitColors.segmentTrack,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              _TypeSegment(
                label: 'Pengeluaran',
                icon: DuitIconKind.arrowDown,
                activeColor: DuitColors.expense,
                selected: _type == TransactionType.expense,
                onTap: () => setState(() {
                  _type = TransactionType.expense;
                  _categoryId = null;
                  _errorText = null;
                }),
              ),
              _TypeSegment(
                label: 'Pemasukan',
                icon: DuitIconKind.arrowUp,
                activeColor: DuitColors.income,
                selected: _type == TransactionType.income,
                onTap: () => setState(() {
                  _type = TransactionType.income;
                  _categoryId = null;
                  _errorText = null;
                }),
              ),
              _TypeSegment(
                label: 'Transfer',
                icon: DuitIconKind.swap,
                activeColor: DuitColors.blue,
                selected: _type == TransactionType.transfer,
                onTap: () => setState(() {
                  _type = TransactionType.transfer;
                  _errorText = null;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Center(
          child: Text(
            'Jumlah',
            style: TextStyle(fontSize: 14, color: DuitColors.muted),
          ),
        ),
        TextField(
          controller: _amountController,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [ThousandsInputFormatter()],
          style: const TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: DuitColors.ink,
          ),
          decoration: const InputDecoration(
            hintText: 'Rp 0',
            hintStyle: TextStyle(color: DuitColors.placeholder),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            fillColor: Colors.transparent,
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: (_) => setState(() => _errorText = null),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < _quickAmounts.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => _addQuickAmount(_quickAmounts[i]),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: DuitColors.line),
                    ),
                    child: Text(
                      '+ ${_quickAmounts[i] ~/ 1000} rb',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.blue,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 22),
        if (_type == TransactionType.transfer)
          Container(
            key: widget.tourTransferKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dari siapa?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: DuitColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                // Pengirim terkunci diri sendiri: transfer atas nama orang
                // lain tidak boleh.
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final member in allMembers.where(
                      (m) =>
                          m.id ==
                          ref.read(currentUserDocProvider).value?.memberId,
                    ))
                      _MemberChoice(
                        member: member,
                        label: 'Saya (${member.name})',
                        selected: true,
                        onTap: () {},
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Ke siapa?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: DuitColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final member in allMembers.where(
                      (m) =>
                          m.id !=
                          ref.read(currentUserDocProvider).value?.memberId,
                    ))
                      _MemberChoice(
                        member: member,
                        label: member.name,
                        selected: member.id == _toId,
                        onTap: () => setState(() {
                          _toId = member.id;
                          _errorText = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Transfer tidak dihitung pemasukan atau pengeluaran keluarga.',
                  style: TextStyle(fontSize: 13, color: DuitColors.muted),
                ),
              ],
            ),
          )
        else ...[
          const Text(
            'Untuk siapa?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: DuitColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          if (allowedMembers.isEmpty)
            const Text(
              'Belum ada anggota yang bisa kamu catatkan.',
              style: TextStyle(fontSize: 14, color: DuitColors.muted),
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
        ],
        if (_type != TransactionType.transfer) ...[
          const SizedBox(height: 22),
          const Text(
            'Kategori',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: DuitColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          if (categories.isEmpty)
            const Text(
              'Belum ada kategori untuk jenis ini. Buat lewat Kustom di bawah.',
              style: TextStyle(fontSize: 14, color: DuitColors.muted),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 80 / 76,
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
        ],
        const SizedBox(height: 16),
        DuitCard(
          child: Column(
            children: [
              _FormRow(
                label: 'Tanggal',
                value: isToday
                    ? 'Hari ini, ${formatTanggalSingkat(_date)}'
                    : formatTanggalSingkat(_date),
                onTap: _pickDate,
              ),
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: DuitColors.divider,
              ),
              _FormRow(
                label: 'Sumber dana',
                value: _wallet,
                onTap: _pickWallet,
              ),
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: DuitColors.divider,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 104,
                      child: Text(
                        'Keterangan',
                        style: TextStyle(fontSize: 14, color: DuitColors.muted),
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
                          hintStyle: TextStyle(color: DuitColors.placeholder),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          fillColor: Colors.transparent,
                          contentPadding: EdgeInsets.zero,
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
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _saving
              ? null
              : () => _save(
                  allowedMembers: allowedMembers,
                  categories: allCategories,
                ),
          style: FilledButton.styleFrom(
            backgroundColor: DuitColors.blue,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            textStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              fontWeight: FontWeight.w700,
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
              : Text(
                  _isEdit
                      ? 'Simpan perubahan'
                      : _type == TransactionType.transfer
                      ? 'Simpan transfer'
                      : 'Simpan transaksi',
                ),
        ),
      ],
    );
  }
}

class _TypeSegment extends StatelessWidget {
  final String label;
  final DuitIconKind icon;
  final Color activeColor;
  final bool selected;
  final VoidCallback onTap;
  const _TypeSegment({
    required this.label,
    required this.icon,
    required this.activeColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : DuitColors.muted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x1410243E),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DuitIcon(icon, size: 16, color: color, strokeWidth: 2.2),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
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
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE3EEFA) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? DuitColors.blue : DuitColors.line,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MemberAvatar(member: member, radius: 17),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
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
                width: 44,
                height: 44,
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
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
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
                    child: DuitIcon(
                      DuitIconKind.check,
                      size: 12,
                      color: Colors.white,
                      strokeWidth: 2.4,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? DuitColors.ink : DuitColors.muted,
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
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(
                label,
                style: const TextStyle(fontSize: 14, color: DuitColors.muted),
              ),
            ),
            Flexible(
              flex: 3,
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const DuitIcon(
              DuitIconKind.chevronRight,
              size: 18,
              color: DuitColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
