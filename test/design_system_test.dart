import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/screens/auth/login_screen.dart';
import 'package:duitkita/screens/auth/register_screen.dart';
import 'package:duitkita/screens/main_shell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('nominal bertanda sesuai acuan', () {
    expect(signedRupiah(8500000, isIncome: true), '+Rp 8.500.000');
    expect(signedRupiah(250000, isIncome: false), '-Rp 250.000');
  });

  test('warna identitas anggota sesuai acuan', () {
    MemberModel member(String name) => MemberModel(
      id: name,
      name: name,
      role: MemberRole.parent,
      color: '#000000',
    );
    expect(memberColor(member('Papa')), const Color(0xFF1D6FB8));
    expect(memberColor(member('Mama')), const Color(0xFFB84A6B));
    expect(memberColor(member('Kakak')), const Color(0xFF2E7D5B));
    expect(memberColor(member('Adek')), const Color(0xFF9C5E10));
  });

  testWidgets('login mengikuti acuan 00: logo, label, mata sandi', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: duitTheme(), home: const LoginScreen()),
      ),
    );
    expect(find.text('DuitKita'), findsOneWidget);
    expect(find.text('Catatan keuangan keluarga'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Kata sandi'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Buat keluarga baru'), findsOneWidget);
    expect(find.text('Untuk yang pertama membuat keluarga.'), findsOneWidget);
    expect(find.text('Gabung dengan kode undangan'), findsOneWidget);
    expect(
      find.text('Untuk Papa, Mama, atau Kakak yang sudah diberi kode.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Lihat kata sandi'), findsOneWidget);
  });

  testWidgets('daftar buat keluarga: pilih profil, Kakak bukan orang tua', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: duitTheme(), home: const RegisterScreen()),
      ),
    );
    expect(find.text('Saya adalah'), findsOneWidget);
    expect(find.text('Papa'), findsWidgets);
    expect(find.text('Mama'), findsWidgets);
    expect(
      find.textContaining('Kakak hanya bisa mencatat untuk dirinya'),
      findsOneWidget,
    );
    expect(find.text('Tambahkan profil Adek'), findsOneWidget);
  });

  testWidgets('navigasi bawah 4 tab + Tambah tengah berlabel', (tester) async {
    var tapped = -1;
    await tester.pumpWidget(
      MaterialApp(
        theme: duitTheme(),
        home: Scaffold(
          bottomNavigationBar: DuitBottomNav(
            index: 0,
            onChanged: (i) => tapped = i,
          ),
        ),
      ),
    );
    for (final label in [
      'Beranda',
      'Transaksi',
      'Tambah',
      'Laporan',
      'Keluarga',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Laporan'));
    expect(tapped, 2);
  });
}
