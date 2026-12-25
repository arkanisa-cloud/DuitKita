import 'dart:io';

import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/providers/family_provider.dart';
import 'package:duitkita/screens/onboarding/onboarding_screen.dart';
import 'package:duitkita/services/member_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeMemberService extends MemberService {
  final List<Map<String, dynamic>> updates = [];

  @override
  Future<bool> updateMember({
    required String familyId,
    required String memberId,
    required Map<String, dynamic> data,
  }) async {
    updates.add({'memberId': memberId, ...data});
    return true;
  }
}

void main() {
  final members = [
    MemberModel(
      id: 'mama',
      name: 'Mama',
      role: MemberRole.parent,
      color: '#B84A6B',
      userId: 'uid-mama',
      openingBalance: 75000,
    ),
    MemberModel(
      id: 'fafa',
      name: 'Fafa',
      role: MemberRole.child,
      color: '#9C5E10',
    ),
  ];
  final user = UserModel(
    uid: 'uid-mama',
    name: 'Mama',
    email: 'mama@contoh.id',
    familyId: 'keluarga',
    role: UserRole.parent,
    memberId: 'mama',
  );

  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(
        File('assets/fonts/Inter.ttf')
            .readAsBytes()
            .then((b) => ByteData.sublistView(b)),
      );
    await loader.load();
  });

  Future<_FakeMemberService> pump(
    WidgetTester tester, {
    required VoidCallback onDone,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _FakeMemberService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [memberServiceProvider.overrideWithValue(fake)],
        child: MaterialApp(
          theme: duitTheme(),
          home: OnboardingScreen(user: user, members: members, onDone: onDone),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('tur lima tahap, lalu wizard, simpan map dan total benar', (
    tester,
  ) async {
    var done = false;
    final fake = await pump(tester, onDone: () => done = true);

    expect(find.text('Selamat datang di DuitKita'), findsOneWidget);
    await expectLater(
      find.byType(OnboardingScreen),
      matchesGoldenFile('goldens/tur-1.png'),
    );
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Catat uang masuk dan keluar'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat'), findsOneWidget);
    await expectLater(
      find.byType(OnboardingScreen),
      matchesGoldenFile('goldens/tur-3.png'),
    );
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Laporan'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Catat lewat WhatsApp'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();

    // Wizard sendiri: saldo lama 75.000 ter-prefill sebagai Tunai.
    expect(find.text('Uangmu sekarang ada berapa?'), findsOneWidget);
    expect(find.text('Rp 75.000'), findsWidgets);
    await expectLater(
      find.byType(OnboardingScreen),
      matchesGoldenFile('goldens/wizard-saldo.png'),
    );
    // Tambah E-wallet 50.000.
    await tester.enterText(find.byType(TextField).at(1), '50000');
    await tester.pumpAndSettle();
    expect(find.text('Rp 125.000'), findsOneWidget);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(fake.updates.single['memberId'], 'mama');
    expect(fake.updates.single['openingBalances'], {
      'tunai': 75000,
      'ewallet': 50000,
      'bank': 0,
    });
    expect(fake.updates.single['openingBalance'], 125000);

    // Tawaran mengisi punya Fafa, dilewati.
    expect(find.text('Uang Fafa sekarang ada berapa?'), findsOneWidget);
    await tester.tap(find.text('Lewati dulu'));
    await tester.pumpAndSettle();
    expect(done, isTrue);
  });

  testWidgets('lewati tur tetap lanjut ke wizard saldo', (tester) async {
    var done = false;
    await pump(tester, onDone: () => done = true);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Uangmu sekarang ada berapa?'), findsOneWidget);
    expect(done, isFalse);
  });
}
