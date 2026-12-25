import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/family_provider.dart';
import 'auth/login_screen.dart';
import 'family/join_family_screen.dart';
import 'main_shell.dart';
import 'onboarding/onboarding_screen.dart';

/// The 'Brain' of the application routing.
/// This widget acts as the root and decides which screen to show based on the user's authentication state.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Dengar perubahan state autentikasi (Login/Logout) dari Firebase Auth
    final authState = ref.watch(authStateProvider);

    return authState.when(
      data: (user) {
        // Jika user belum login, lemparkan ke halaman Login
        if (user == null) {
          return const LoginScreen();
        }

        // 2. Jika user sudah login, kita perlu memeriksa data dokumen mereka di Firestore
        // Ini berisi dependensi kepada pengguna saat ini, seperti role dan familyId
        final userDocState = ref.watch(currentUserDocProvider);

        return userDocState.when(
          data: (userDoc) {
            // Jika dokumen user belum sinkron atau tidak ada, kembalikan loading
            if (userDoc == null) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            // 3. Logika utama berdasarkan familyId
            // Jika user belum memiliki keluarga, arahkan ke halaman Join Family
            if (userDoc.familyId == null) {
              return const JoinFamilyScreen();
            }

            // Sudah berkeluarga: tur + wizard uang saat ini sekali per
            // akun, sesudah itu dashboard utama.
            return _OnboardingGate(user: userDoc);
          },
          // Ketika dokumen user sedang dimuat dari Firestore
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          // Tangkap error jika terjadi kesalahan membaca dokumen di Firestore
          error: (error, stack) => Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Data akun belum termuat. Periksa koneksi lalu buka lagi aplikasinya.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        );
      },
      // Ketika mengecek state awal Firebase auth
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      // Tangkap masalah autentikasi lainnya
      error: (error, stack) => Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Aplikasi belum bisa dibuka. Periksa koneksi lalu coba lagi.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

/// Penanda tur selesai disimpan lokal per userId, jadi pengguna lama
/// yang belum pernah melihat tur tetap kebagian di login berikutnya.
class _OnboardingGate extends ConsumerStatefulWidget {
  final UserModel user;
  const _OnboardingGate({required this.user});

  @override
  ConsumerState<_OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<_OnboardingGate> {
  bool? _done;

  String get _key => 'tur_selesai_${widget.user.uid}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _done = prefs.getBool(_key) ?? false);
    });
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
    if (mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_done == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_done!) return const MainShell();
    final membersAsync = ref.watch(membersProvider);
    return membersAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      // Gagal memuat anggota tidak boleh mengunci pengguna di tur.
      error: (_, _) => const MainShell(),
      data: (members) => OnboardingScreen(
        user: widget.user,
        members: members,
        onDone: _finish,
      ),
    );
  }
}
