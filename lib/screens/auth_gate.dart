import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_provider.dart';
import 'auth/login_screen.dart';
import 'family/join_family_screen.dart';
import 'main_shell.dart';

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

            // Jika user sudah memiliki keluarga, masuk ke halaman HomeScreen (Dashboard Utama)
            return const MainShell();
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
