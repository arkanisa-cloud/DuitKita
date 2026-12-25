import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/duit_icons.dart';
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

  Future<void> _forgotPassword() async {
    final emailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    var sending = false;
    String? errorText;
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Lupa kata sandi?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kami kirim tautan ke emailmu untuk membuat kata '
                'sandi baru.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: 'Email',
                  hintText: 'nama@email.com',
                  errorText: errorText,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(150, 52)),
              onPressed: sending
                  ? null
                  : () async {
                      final email = emailController.text.trim();
                      if (!email.contains('@') || !email.contains('.')) {
                        setDialogState(
                          () => errorText =
                              'Format emailnya belum benar. Periksa lagi ya.',
                        );
                        return;
                      }
                      setDialogState(() {
                        sending = true;
                        errorText = null;
                      });
                      try {
                        await ref
                            .read(authServiceProvider)
                            .sendPasswordReset(email);
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on AuthException catch (e) {
                        setDialogState(() {
                          sending = false;
                          errorText = e.message;
                        });
                      } catch (_) {
                        setDialogState(() {
                          sending = false;
                          errorText =
                              'Email belum bisa dikirim. Coba lagi sebentar.';
                        });
                      }
                    },
              child: sending
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Kirim email'),
            ),
          ],
        ),
      ),
    );
    Future<void>.delayed(
      const Duration(milliseconds: 400),
      emailController.dispose,
    );
    if (sent == true && mounted) {
      // Pesan sama terdaftar atau tidak: tidak membocorkan akun siapa.
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cek emailmu ya'),
          content: const Text(
            'Kalau email itu terdaftar, kami sudah mengirim tautan '
            'untuk membuat kata sandi baru. Cek kotak masuk, dan '
            'folder spam bila belum terlihat.',
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(120, 52)),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 36, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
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
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Catatan keuangan keluarga',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: DuitColors.muted),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Selamat datang kembali',
                      style: TextStyle(
                        fontSize: 20,
                        letterSpacing: -0.3,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Masuk untuk melihat keuangan keluarga.',
                      style: TextStyle(fontSize: 14, color: DuitColors.muted),
                    ),
                    const SizedBox(height: 27),
                    const Text(
                      'Email',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: DuitColors.ink,
                      ),
                    ),
                    const SizedBox(height: 7),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        hintText: 'nama@email.com',
                        prefixIcon: Padding(
                          padding: EdgeInsets.only(left: 14, right: 10),
                          child: DuitIcon(
                            DuitIconKind.mail,
                            size: 20,
                            color: DuitColors.muted,
                          ),
                        ),
                        prefixIconConstraints: BoxConstraints(),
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
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Kata sandi',
                            style: TextStyle(
                              fontSize: 14,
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
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(left: 14, right: 10),
                          child: DuitIcon(
                            DuitIconKind.lock,
                            size: 20,
                            color: DuitColors.muted,
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(),
                        suffixIcon: IconButton(
                          tooltip: _showPassword
                              ? 'Sembunyikan kata sandi'
                              : 'Lihat kata sandi',
                          icon: DuitIcon(
                            _showPassword
                                ? DuitIconKind.eyeOff
                                : DuitIconKind.eye,
                            size: 22,
                            color: DuitColors.muted,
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
                    const SizedBox(height: 20),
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
                    const SizedBox(height: 18),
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
                      child: const Text('Buat keluarga baru'),
                    ),
                    const Text(
                      'Untuk yang pertama membuat keluarga.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: DuitColors.muted),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(
                              mode: RegisterMode.joinFamily,
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        'Gabung dengan kode undangan',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Text(
                      'Untuk Papa, Mama, atau Kakak yang sudah diberi kode.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: DuitColors.muted),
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
