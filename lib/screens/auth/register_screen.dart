import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      // Tangkap error anonim jika terdapat case di luar skenario FirebaseAuth
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan: $e'),
            backgroundColor: Colors.red,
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
      appBar: AppBar(title: const Text('Daftar Akun Baru')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.family_restroom, size: 80, color: Colors.blue),
                const SizedBox(height: 32),

                // Form Nama Lengkap
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Nama tidak boleh kosong';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Form Email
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
                      return 'Format email tidak valid'; // Simple validation
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Form Password
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Password tidak boleh kosong';
                    }
                    // Syarat minimal password Firebase yakni 6 karakter
                    if (value.length < 6) {
                      return 'Password minimal 6 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Tombol Submit Pendaftaran
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: _isLoading ? null : _register,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Daftar', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
