import 'package:material_ui/material_ui.dart';

import '../models/member_model.dart';
import 'category_icons.dart';
import 'money.dart';

/// Sistem visual acuan desain final Arkan (design/DESIGN.md, 24 Des 2026).
/// Satu-satunya sumber warna/tema/widget bersama; layar tidak mengarang
/// warna sendiri. Tanpa dark mode, sesuai acuan.
class DuitColors {
  DuitColors._();
  static const blue = Color(0xFF1565C0);
  static const background = Color(0xFFF4F7FB);
  static const ink = Color(0xFF10243E);
  static const muted = Color(0xFF5B6B7F);
  static const line = Color(0xFFE2EAF3);
  static const income = Color(0xFF1E7A46);
  static const expense = Color(0xFFC0392B);
  static const selectedTint = Color(0xFFE3EEFA);
}

/// Warna identitas anggota dari acuan desain, dipakai bila nama cocok;
/// selain itu warna tersimpan anggota yang dipakai.
Color memberColor(MemberModel member) {
  switch (member.name.trim().toLowerCase()) {
    case 'papa':
      return const Color(0xFF1D6FB8);
    case 'mama':
      return const Color(0xFFB84A6B);
    case 'kakak':
      return const Color(0xFF2E7D5B);
    case 'adek':
      return const Color(0xFF9C5E10);
    default:
      return parseHexColor(member.color);
  }
}

/// Nominal bertanda sesuai acuan: masuk "+Rp …", keluar "−Rp …".
/// Tanda selalu ada, tidak mengandalkan warna saja.
String signedRupiah(int amount, {required bool isIncome}) =>
    '${isIncome ? '+' : '-'}${formatRupiah(amount.abs())}';

ThemeData duitTheme() {
  const scheme = ColorScheme.light(
    primary: DuitColors.blue,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: DuitColors.ink,
    error: DuitColors.expense,
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: DuitColors.background,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        color: DuitColors.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: DuitColors.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: DuitColors.ink,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: DuitColors.ink),
      bodyMedium: TextStyle(fontSize: 15, color: DuitColors.ink),
      bodySmall: TextStyle(fontSize: 14, color: DuitColors.muted),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: DuitColors.background,
      foregroundColor: DuitColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: DuitColors.ink,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: DuitColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(fontSize: 15, color: DuitColors.muted),
      hintStyle: const TextStyle(fontSize: 15, color: DuitColors.muted),
      border: border(DuitColors.line),
      enabledBorder: border(DuitColors.line),
      focusedBorder: border(DuitColors.blue, 2),
      errorBorder: border(DuitColors.expense),
      focusedErrorBorder: border(DuitColors.expense, 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: DuitColors.blue,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: DuitColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: DuitColors.ink,
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        side: const BorderSide(color: DuitColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: DuitColors.blue,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: DuitColors.blue,
      side: const BorderSide(color: DuitColors.line),
      labelStyle: const TextStyle(fontSize: 15, color: DuitColors.ink),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    dividerTheme: const DividerThemeData(color: DuitColors.line, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: DuitColors.ink,
      contentTextStyle: const TextStyle(fontSize: 15, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: DuitColors.ink,
      ),
      contentTextStyle: const TextStyle(fontSize: 15, color: DuitColors.muted),
    ),
  );
}

class MemberAvatar extends StatelessWidget {
  final MemberModel member;
  final double radius;

  const MemberAvatar({super.key, required this.member, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final name = member.name.trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: memberColor(member),
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.8,
        ),
      ),
    );
  }
}

/// Kartu putih radius 20 dengan garis tipis, gaya acuan desain.
class DuitCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const DuitCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DuitColors.line),
      ),
      child: child,
    );
  }
}

/// Logo rumah biru acuan 00-login.
class DuitLogo extends StatelessWidget {
  final double size;
  const DuitLogo({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: DuitColors.blue,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(Icons.home_outlined, color: Colors.white, size: size * 0.42),
    );
  }
}

/// Judul halaman tab sesuai acuan: besar, tinta, subjudul muted.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: DuitColors.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(fontSize: 15, color: DuitColors.muted),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class FriendlyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const FriendlyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: DuitColors.muted),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: DuitColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: DuitColors.muted),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(minimumSize: const Size(160, 52)),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
