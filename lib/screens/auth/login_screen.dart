import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_theme.dart';
import '../../providers/auth_provider.dart';
import '../../core/exceptions.dart';
import 'register_screen.dart';

/// Screen untuk Login user.
/// Menggunakan ConsumerStatefulWidget agar kita bisa membaca provider (ref)
/// sekaligus me-manage local state seperti input controller dan loading indicator.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  // Key untuk memvalidasi status form input
  final _formKey = GlobalKey<FormState>();

  // Controller untuk membaca dan membersihkan inputan teks
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  // State untuk melacak apakah sedang proses login supaya tombol bisa di-disable
  bool _isLoading = false;
  bool _showPassword = false;

  @override
  void dispose() {
    // Jangan lupa membersihkan resource controller ketika widget di-hancurkan (Memory Management Clean Code)
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Fungsi asynchronous untuk melakukan proses login
  Future<void> _login() async {
    // Hentikan proses jika input form tidak valid
    if (!_formKey.currentState!.validate()) return;

    // Set status menjadi loading
    setState(() => _isLoading = true);

    try {
      // Ambil instance AuthService melalui Provider, TANPA memanggilnya secara langsung
      final authService = ref.read(authServiceProvider);

      // Panggil metode login
      await authService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Catatan: Jika berhasil, state Riverpod authStateProvider akan ter-update otomatis
      // dan AuthGate (The Brain) akan otomatis mengalihkan pengguna.
    } on AuthException catch (e) {
      // Tangkap custom AuthException yang berasal dari Service layer kita
      // Tampilkan error yang rapi di dalam SnackBar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    } catch (e) {
      // Tangkap Error general yang tidak terduga
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Masuk belum berhasil. Periksa koneksi lalu coba lagi.',
            ),
            backgroundColor: DuitColors.expense,
          ),
        );
      }
    } finally {
      // Set status menjadi tidak loading, apapun hasil akhir login-nya (berhasil ganti layar/gagal form)
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _forgotPassword() {
    // Alur atur ulang kata sandi belum ada (paket tampilan ramah);
    // jangan pura-pura mengirim email.
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lupa kata sandi?'),
        content: const Text(
          'Atur ulang kata sandi lewat email belum tersedia. '
          'Untuk sementara, minta bantuan anggota keluarga yang masih '
          'bisa masuk, atau coba ingat kata sandi yang dipakai saat daftar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: DuitLogo()),
                    const SizedBox(height: 20),
                    const Text(
                      'DuitKita',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Catatan keuangan keluarga',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: DuitColors.muted),
                    ),
                    const SizedBox(height: 40),
                    const Text(
                      'Selamat datang kembali',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Masuk untuk melihat keuangan keluarga.',
                      style: TextStyle(fontSize: 15, color: DuitColors.muted),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Email',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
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
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Kata sandi',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: DuitColors.ink,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _forgotPassword,
                          child: const Text('Lupa kata sandi?'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_showPassword,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        hintText: '••••••••',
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
                      onPressed: _isLoading ? null : _login,
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Masuk'),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Belum punya akun?',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: DuitColors.muted),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(),
                          ),
                        );
                      },
                      child: const Text('Daftar dan buat keluarga'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(),
                          ),
                        );
                      },
                      child: const Text(
                        'atau gabung dengan kode undangan',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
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
