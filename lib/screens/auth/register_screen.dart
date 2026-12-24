import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_theme.dart';
import '../../providers/auth_provider.dart';
import '../../core/exceptions.dart';

/// Halaman untuk pengguna melakukan registrasi sebuah akun.
/// Pada skenario DuitKita, karena user baru yang mendaftar akan mendirikan keluarganya
/// sendiri, servis pendaftaran akan otomatis menetapkan peran/role sebagai 'parent'.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  // Key form untuk mendeteksi status seluruh input di layar Pendaftaran ini.
  final _formKey = GlobalKey<FormState>();

  // Inisialisasi controller untuk kolom nama, email, dan password.
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  // Status memuat (loading status) untuk memberikan visual respons ketika servis sedang berjalan.
  bool _isLoading = false;
  bool _showPassword = false;

  @override
  void dispose() {
    // Praktik terbaik Clean Code: Mencegah Memory Leak dengan membuang (dispose) Controllers.
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Fungsi untuk mendaftarkan akun ke backend
  Future<void> _register() async {
    // Cek jika ada input yang tidak sesuai aturan validator di TextFormField.
    if (!_formKey.currentState!.validate()) return;

    // Aktifkan progress loading bar / disabled tombol pendaftaran.
    setState(() => _isLoading = true);

    try {
      // Dapatkan akses fungsi Auth Services melalui ref (Riverpod Provide)
      // Ini memastikan kita tidak mengikat logika dengan kelas AuthService secara langsung (Loose Coupling)
      final authService = ref.read(authServiceProvider);

      // AuthService.register otomatis membuat Family baru dan menetapkannya sebagai 'parent' (lihat auth_service.dart)
      await authService.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Riverpod secara reaktif memantau setiap state sehingga AuthGate yang kita tulis
      // di auth_gate.dart otomatis melompat ke arah HomeScreen.
      // Kita hanya perlu membersihkan tumpukan route dari navigasi register kembali ke original root (AuthGate)
      if (mounted) {
        Navigator.pop(context);
      }
    } on AuthException catch (e) {
      // Tampilkan error terstruktur dari Custom Exception kita
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    } catch (e) {
      // Tangkap error anonim jika terdapat case di luar skenario FirebaseAuth
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Daftar belum berhasil. Periksa koneksi lalu coba lagi.',
            ),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    } finally {
      // Apapun yang terjadi, stop putaran loading spinner agar tombol dapat diklik lagi jika gagal.
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 76,
        leading: const DuitBackButton(),
        title: const Text('Daftar dan buat keluarga'),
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
                      'Buat akun keluarga',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Akun ini jadi orang tua pertama di keluargamu. '
                      'Anggota lain bisa gabung dengan kode undangan.',
                      style: TextStyle(fontSize: 15, color: DuitColors.muted),
                    ),
                    const SizedBox(height: 24),
                    const _FieldLabel('Nama panggilan'),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Misalnya Papa atau Mama',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Nama tidak boleh kosong';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    const _FieldLabel('Email'),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        hintText: 'nama@email.com',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Email tidak boleh kosong';
                        }
                        if (!value.contains('@')) {
                          return 'Format email tidak valid';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    const _FieldLabel('Kata sandi'),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_showPassword,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        hintText: 'Minimal 6 karakter',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _showPassword
                              ? 'Sembunyikan kata sandi'
                              : 'Lihat kata sandi',
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Kata sandi tidak boleh kosong';
                        }
                        if (value.length < 6) {
                          return 'Kata sandi minimal 6 karakter';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isLoading ? null : _register,
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Daftar'),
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

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: DuitColors.ink,
        ),
      ),
    );
  }
}
