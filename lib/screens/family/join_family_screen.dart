import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../core/exceptions.dart';

/// Screen untuk User yang telah tergabung pada auth Firebase
/// tetapi belum mempunyai familyId dalam relasi dokumennya di collection 'users'.
/// Digunakan oleh Sibling / anggota keluarga ketika memasukkan Invite Code.
class JoinFamilyScreen extends ConsumerStatefulWidget {
  const JoinFamilyScreen({super.key});

  @override
  ConsumerState<JoinFamilyScreen> createState() => _JoinFamilyScreenState();
}

class _JoinFamilyScreenState extends ConsumerState<JoinFamilyScreen> {
  // Key pembungkus form
  final _formKey = GlobalKey<FormState>();

  // Controller isian dari kolom text
  final _inviteCodeController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    // Patuhi Clean Code agar garbage collector mudah membuang input controller yang tak lagi dipakai
    _inviteCodeController.dispose();
    super.dispose();
  }

  /// Fungsi masuk ke keluarga baru yang telah ada via FamilyService
  Future<void> _joinFamily() async {
    // Hanya berjalan jika string lolos dari persyaratan rules fungsi 'validator'
    if (!_formKey.currentState!.validate()) return;

    // Kunci tombol "Gabung Keluarga"
    setState(() => _isLoading = true);

    try {
      // Ambil FamilyService via metode read (menggunakan ref Provider)
      // Ini adalah praktik standar Dependency Injection di Riverpod
      final familyService = ref.read(familyServiceProvider);

      // Kita memerlukan properti 'name' dari userDoc milik pengguna ini untuk ditambahkan sebagai bagian keluarga
      final userDoc = ref.read(currentUserDocProvider).value;

      if (userDoc == null) {
        throw const AuthException(
          'Data identitas user anda belum siap. Silakan ulang beberapa saat.',
        );
      }

      // Panggil service untuk join berdasarkan nilai string dan data nama user.
      await familyService.joinFamily(
        rawInviteInput: _inviteCodeController.text.trim(),
        name: userDoc.name,
      );

      // PERHATIKAN: Setelah service joinFamily berhasil, service tersebut menyimpan (SetOptions merge)
      // data baru ke Firestore. Riverpod yang senantiasa mendengarkan currentUserDocProvider (di AuthGate)
      // akan mendapatkan snapshot terbaru di mana familyId != null.
      // Dengan demikian, aplikasi secara otomatis pindah ke HomeScreen (Dashboard)
      // tanpa bantuan fungsi Navigator.push(context, route).
    } on AppException catch (e) {
      // Custom Error (termasuk InvalidInviteFormatException, dll.)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    } catch (e) {
      // Skenario terburuk tangkap exception secara luas
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gabung belum berhasil. Periksa kode dan koneksi lalu coba lagi.',
            ),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    } finally {
      if (mounted) {
        // Matikan animasi loading bar agar tombol aktif lagi jika gagal
        setState(() => _isLoading = false);
      }
    }
  }

  /// Memfasilitasi User untuk logout seandainya saja mereka salah login,
  /// karena pada tahap ini mereka aslinya terhitung 'Logged In' terhadap Firebase, namun belum utuh (no Family)
  Future<void> _logout() async {
    // Memanggil AuthService untuk logout via ref provider
    final authService = ref.read(authServiceProvider);
    await authService.logout();

    // AuthGate akan mendeteksi session auth Firebase lenyap sehingga mendepak rute menuju LoginScreen kembali.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 76,
        leading: const DuitBackButton(),
        title: const Text('Gabung keluarga'),
        actions: [TextButton(onPressed: _logout, child: const Text('Keluar'))],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: DuitLogo(size: 72)),
                    const SizedBox(height: 20),
                    const Text(
                      'Masukkan kode undangan',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Kode ini dibuat oleh Papa atau Mama dari menu '
                      'Keluarga di aplikasi mereka.',
                      style: TextStyle(fontSize: 15, color: DuitColors.muted),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Kode undangan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _inviteCodeController,
                      decoration: const InputDecoration(
                        hintText: 'Tempel kode di sini',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Kode undangan tidak boleh kosong';
                        }
                        if (!value.contains(':')) {
                          return 'Kode belum lengkap. Salin seluruh kode dari Papa atau Mama.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isLoading ? null : _joinFamily,
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Gabung keluarga'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
