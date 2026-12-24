import 'package:material_ui/material_ui.dart';

import '../models/member_model.dart';
import 'category_icons.dart';
import 'duit_icons.dart';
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
  static const motif = Color(0xFF1D76D1);
  static const motifSoft = Color(0xFF2B84DB);
  static const onBlueMuted = Color(0xFFDCEBFA);
  static const divider = Color(0xFFE8EEF5);
  static const placeholder = Color(0xFF8A99AD);
  static const navInactive = Color(0xFF68788C);
  static const segmentTrack = Color(0xFFE8EEF5);
}

/// Warna identitas anggota: pilihan sendiri (colorCustom) menang,
/// lalu warna acuan desain bila nama cocok, terakhir warna tersimpan.
Color memberColor(MemberModel member) {
  if (member.colorCustom) return parseHexColor(member.color);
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
    fontFamily: 'Inter',
    colorScheme: scheme,
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: DuitColors.background,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: DuitColors.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w700,
        color: DuitColors.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: DuitColors.ink,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: DuitColors.ink),
      bodyMedium: TextStyle(fontSize: 15, color: DuitColors.ink),
      bodySmall: TextStyle(fontSize: 13, color: DuitColors.muted),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: DuitColors.background,
      foregroundColor: DuitColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 12,
      toolbarHeight: 64,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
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
      hintStyle: const TextStyle(fontSize: 15, color: DuitColors.placeholder),
      border: border(DuitColors.line),
      enabledBorder: border(DuitColors.line),
      focusedBorder: border(DuitColors.blue, 2),
      errorBorder: border(DuitColors.expense),
      focusedErrorBorder: border(DuitColors.expense, 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: DuitColors.blue,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: DuitColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: DuitColors.ink,
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        side: const BorderSide(color: DuitColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: DuitColors.blue,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: DuitColors.blue,
      side: const BorderSide(color: DuitColors.line),
      labelStyle: const TextStyle(fontSize: 14, color: DuitColors.ink),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    dividerTheme: const DividerThemeData(
      color: DuitColors.divider,
      thickness: 1,
      space: 1,
    ),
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
        fontWeight: FontWeight.w700,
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
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A10243E),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.29),
      child: Container(
        width: size,
        height: size,
        color: DuitColors.blue,
        child: Stack(
          children: [
            Positioned(
              right: -size * 0.25,
              bottom: -size * 0.25,
              child: Container(
                width: size * 0.75,
                height: size * 0.75,
                decoration: const BoxDecoration(
                  color: DuitColors.motif,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Center(
              child: DuitIcon(
                DuitIconKind.home,
                size: size * 0.46,
                color: Colors.white,
                strokeWidth: 1.7,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Judul halaman tab sesuai acuan: besar, tinta, subjudul muted.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final double titleSize;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.titleSize = 24,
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
                style: TextStyle(
                  fontSize: titleSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: DuitColors.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(fontSize: 14, color: DuitColors.muted),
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

/// Tombol kembali lingkaran putih acuan FigCraft (sentuh 48px, chevron tipis).
class DuitBackButton extends StatelessWidget {
  const DuitBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 20),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: DuitColors.line)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => Navigator.maybePop(context),
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: DuitIcon(
                DuitIconKind.chevronLeft,
                size: 22,
                color: DuitColors.ink,
                strokeWidth: 2.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pita "belum tersinkron" untuk dashboard/riwayat: catatan offline
/// sudah aman di HP dan terkirim sendiri saat ada internet.
class PendingSyncBanner extends StatelessWidget {
  final int count;
  const PendingSyncBanner({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF0D9A0)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 24,
              color: Color(0xFF8A5A00),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    count == 1
                        ? '1 catatan belum tersinkron'
                        : '$count catatan belum tersinkron',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: DuitColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Sudah aman tersimpan di HP ini. Akan terkirim '
                    'sendiri saat ada internet.',
                    style: TextStyle(fontSize: 13, color: DuitColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Label kecil per transaksi yang belum tersinkron.
class PendingSyncChip extends StatelessWidget {
  const PendingSyncChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFF0D9A0)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 13, color: Color(0xFF8A5A00)),
          SizedBox(width: 4),
          Text(
            'Belum tersinkron',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF8A5A00),
            ),
          ),
        ],
      ),
    );
  }
}
