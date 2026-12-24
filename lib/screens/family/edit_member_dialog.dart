import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_icons.dart';
import '../../core/duit_icons.dart';
import '../../core/duit_theme.dart';
import '../../core/exceptions.dart';
import '../../core/offline_write.dart';
import '../../models/member_model.dart';
import '../../providers/family_provider.dart';

/// Pilihan warna identitas anggota: empat warna acuan desain lebih
/// dulu, lalu warna lain yang tetap terbaca di atas putih.
const memberColorOptions = <(String, String)>[
  ('#1D6FB8', 'Biru'),
  ('#B84A6B', 'Merah muda'),
  ('#2E7D5B', 'Hijau'),
  ('#9C5E10', 'Cokelat'),
  ('#6D4C9F', 'Ungu'),
  ('#00695C', 'Toska'),
  ('#C0392B', 'Merah'),
  ('#546E7A', 'Abu-abu'),
];

String _hexOf(Color color) =>
    '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

/// Ubah nama panggilan dan warna anggota. Hanya orang tua yang
/// memanggil ini; Firestore Rules juga hanya mengizinkan orang tua.
Future<void> showEditMemberDialog(
  BuildContext context,
  WidgetRef ref, {
  required MemberModel member,
  required String familyId,
}) async {
  final nameController = TextEditingController(text: member.name);
  var selected = _hexOf(memberColor(member));
  if (!memberColorOptions.any((o) => o.$1 == selected)) {
    selected = memberColorOptions.first.$1;
  }
  String? errorText;
  var saving = false;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text('Ubah ${member.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Nama panggilan',
                  hintText: 'Papa',
                  errorText: errorText,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Warna identitas',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: DuitColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Warna ini muncul di saldo, riwayat, dan laporan.',
                style: TextStyle(fontSize: 13, color: DuitColors.muted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (hex, label) in memberColorOptions)
                    Semantics(
                      button: true,
                      selected: selected == hex,
                      label: 'Warna $label',
                      child: InkWell(
                        onTap: () => setDialogState(() => selected = hex),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: parseHexColor(hex),
                            shape: BoxShape.circle,
                            border: selected == hex
                                ? Border.all(color: DuitColors.ink, width: 3)
                                : null,
                          ),
                          child: selected == hex
                              ? const Center(
                                  child: DuitIcon(
                                    DuitIconKind.check,
                                    size: 20,
                                    color: Colors.white,
                                    strokeWidth: 2.6,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 52)),
            onPressed: saving
                ? null
                : () async {
                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      setDialogState(
                        () => errorText = 'Isi nama panggilannya dulu ya.',
                      );
                      return;
                    }
                    setDialogState(() {
                      saving = true;
                      errorText = null;
                    });
                    try {
                      final synced = await ref
                          .read(memberServiceProvider)
                          .updateMember(
                            familyId: familyId,
                            memberId: member.id,
                            data: {
                              'name': name,
                              'color': selected,
                              'colorCustom': true,
                            },
                          );
                      if (ctx.mounted) Navigator.pop(ctx, synced);
                    } catch (e) {
                      setDialogState(() {
                        saving = false;
                        errorText = friendlyErrorMessage(
                          e,
                          fallback: 'Gagal menyimpan. Coba lagi.',
                        );
                      });
                    }
                  },
            child: saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
  Future<void>.delayed(
    const Duration(milliseconds: 400),
    nameController.dispose,
  );
  if (saved != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          savedSyncMessage(
            synced: saved,
            syncedText: 'Nama dan warna tersimpan.',
          ),
        ),
      ),
    );
  }
}
