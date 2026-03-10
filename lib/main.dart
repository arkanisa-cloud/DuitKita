import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PRODUCTION-GRADE MAIN ENTRY POINT
// Features:
//   1. PlatformDispatcher.instance.onError — catches ALL unhandled async errors
//   2. FlutterError.onError — catches framework-level rendering errors
//   3. Custom ErrorWidget.builder — replaces red/grey screen of death
//   4. Firebase + Firestore offline persistence initialization
// ─────────────────────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── 1. GLOBAL ERROR HANDLERS ───────────────────────────────────────────

  // Catch Flutter framework errors (layout, rendering, build phase).
  // In production, you would send these to Crashlytics or Sentry.
  FlutterError.onError = (FlutterErrorDetails details) {
    // Log to console in debug, silently swallow in production.
    FlutterError.presentError(details);
    debugPrint('┌── FlutterError ──────────────────────────');
    debugPrint('│ Exception: ${details.exceptionAsString()}');
    debugPrint('│ Library: ${details.library}');
    debugPrint('│ Stack: ${details.stack}');
    debugPrint('└──────────────────────────────────────────');
  };

  // Catch ALL unhandled asynchronous errors (Futures, Isolates, etc.)
  // This prevents the app from silently crashing due to uncaught zone errors.
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('┌── PlatformDispatcher.onError ─────────────');
    debugPrint('│ Error: $error');
    debugPrint('│ Stack: $stack');
    debugPrint('└───────────────────────────────────────────');
    // Return true to indicate the error has been handled.
    // Return false to let it propagate (crash in debug mode).
    return true;
  };

  // ── 2. REPLACE RED SCREEN OF DEATH ─────────────────────────────────────
  // When a widget throws during build(), Flutter shows a hideous red screen.
  // Replace it with a user-friendly Material 3 fallback widget.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return const _AppErrorWidget();
  };

  // ── 3. FIREBASE INITIALIZATION ─────────────────────────────────────────
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Enable Firestore offline persistence with unlimited cache.
  // This ensures the app works seamlessly even without internet connectivity.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // ── 4. RUN APP ─────────────────────────────────────────────────────────
  runApp(
    const ProviderScope(
      child: DuitKita(),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// ROOT APP WIDGET
// ─────────────────────────────────────────────────────────────────────────────

/// The root [MaterialApp] widget for DuitKita.
/// Configures Material 3 theming, disables the debug banner, and sets
/// [AuthGate] as the home screen (the routing brain of the app).
class DuitKita extends StatelessWidget {
  const DuitKita({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DuitKita',
      debugShowCheckedModeBanner: false,

      // Material 3 dynamic color scheme
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1565C0), // Deep blue brand color
        useMaterial3: true,
        brightness: Brightness.light,
        // Consistent input decoration across all screens
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
          fillColor: Colors.grey.shade50,
        ),
        // Consistent card theme
        cardTheme: CardTheme(
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),

      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF1565C0),
        useMaterial3: true,
        brightness: Brightness.dark,
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
        ),
        cardTheme: CardTheme(
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),

      // Follow system dark/light mode
      themeMode: ThemeMode.system,

      home: const AuthGate(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CUSTOM ERROR WIDGET (Replaces Red/Grey Screen of Death)
// ─────────────────────────────────────────────────────────────────────────────

/// A beautiful, user-friendly error fallback widget shown when a widget
/// throws an exception during its [build] method. This replaces the default
/// red (debug) or grey (release) error screen with a Material 3 design
/// that reassures the user their data is safe.
class _AppErrorWidget extends StatelessWidget {
  const _AppErrorWidget();

  @override
  Widget build(BuildContext context) {
    // We use a Material widget because ErrorWidget can be shown
    // in contexts where no MaterialApp ancestor exists yet.
    return Material(
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 32.0),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Animated error icon with a soft container
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 56,
                  color: Colors.orange.shade700,
                ),
              ),
              const SizedBox(height: 24),

              // Main message
              const Text(
                'Oops, terjadi kesalahan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 12),

              // Reassurance message
              Text(
                'Tenang, data Anda tetap aman.\n'
                'Silakan tutup dan buka kembali aplikasi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.normal,
                  decoration: TextDecoration.none,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),

              // Visual safety badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shield, size: 18, color: Colors.green.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Data offline tersimpan dengan aman',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}