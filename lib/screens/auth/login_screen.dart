import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      // Tangkap Error general yang tidak terduga
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan tidak terduga: $e'),
            backgroundColor: Colors.red,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login DuitKita')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.account_balance_wallet,
                  size: 80,
                  color: Colors.blue,
                ),
                const SizedBox(height: 32),

                // Form input untuk Email pengguna
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Email tidak boleh kosong';
                    }
                    if (!value.contains('@')) {
                      return 'Format email tidak valid'; // Validasi format email secara sederhana
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Form input untuk Password
                TextFormField(
                  controller: _passwordController,
                  obscureText: true, // Menyembunyikan teks ketikan
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Password tidak boleh kosong';
                    }
                    if (value.length < 6) {
                      return 'Password minimal 6 karakter'; // Validasi password
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Tombol aksi Login
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: _isLoading
                      ? null
                      : _login, // Matikan fungsi tombol jika loading
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Login', style: TextStyle(fontSize: 16)),
                ),
                const SizedBox(height: 16),

                // Navigasi ke halaman Register
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                    );
                  },
                  child: const Text('Belum punya akun? Daftar disini'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
