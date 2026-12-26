import 'dart:io';

import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/transaction_logic.dart';
import 'package:duitkita/models/category_model.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/providers/auth_provider.dart';
import 'package:duitkita/providers/family_provider.dart';
import 'package:duitkita/providers/transaction_provider.dart';
import 'package:duitkita/screens/onboarding/onboarding_screen.dart';
import 'package:duitkita/screens/onboarding/spotlight_tour.dart';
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
  // Bekukan tanggal seperti golden desain (25 Des 2026).
  setUp(() => duitClock = () => DateTime(2026, 12, 25, 10));
  tearDown(() => duitClock = DateTime.now);
  final members = [
    MemberModel(
      id: 'papa',
      name: 'Papa',
      role: MemberRole.parent,
      color: '#1D6FB8',
    ),
    MemberModel(
      id: 'mama',
      name: 'Mama',
      role: MemberRole.parent,
      color: '#B84A6B',
      userId: 'uid-mama',
      openingBalance: 75000,
    ),
    MemberModel(
      id: 'kakak',
      name: 'Kakak',
      role: MemberRole.sibling,
      color: '#2E7D5B',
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
  CategoryModel cat(String id, String name, TransactionType type) =>
      CategoryModel(
        id: id,
        name: name,
        type: type,
        icon: 'x',
        color: '#1565C0',
      );
  final categories = [
    cat('sys-belanja-dapur', 'Belanja dapur', TransactionType.expense),
    cat('sys-makan-jajan', 'Makan & jajan', TransactionType.expense),
    cat('sys-gaji', 'Gaji', TransactionType.income),
  ];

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
    List<MemberModel>? membersOverride,
    UserModel? userOverride,
  }) async {
    final useMembers = membersOverride ?? members;
    final useUser = userOverride ?? user;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _FakeMemberService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberServiceProvider.overrideWithValue(fake),
          currentUserDocProvider.overrideWith((ref) => Stream.value(useUser)),
          membersProvider.overrideWith((ref) => Stream.value(useMembers)),
          transactionsProvider.overrideWith((ref) => Stream.value(const [])),
          categoriesProvider.overrideWith((ref) => Stream.value(categories)),
          familyProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(
          theme: duitTheme(),
          home: SpotlightTour(user: useUser, members: useMembers, onDone: onDone),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  Future<void> lanjut(WidgetTester tester) async {
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'tur sorot melewati fitur asli tanpa menyimpan, lalu halaman saldo',
    (tester) async {
      var done = false;
      final fake = await pump(tester, onDone: () => done = true);

      expect(find.text('Tombol catat'), findsOneWidget);
      await expectLater(
        find.byType(SpotlightTour),
        matchesGoldenFile('goldens/tur-sorot-1-tombol.png'),
      );
      await lanjut(tester);
      expect(find.text('Pengeluaran dan pemasukan'), findsOneWidget);
      await expectLater(
        find.byType(SpotlightTour),
        matchesGoldenFile('goldens/tur-sorot-2-form.png'),
      );
      await lanjut(tester);
      expect(find.text('Transfer antaranggota'), findsWidgets);
      await expectLater(
        find.byType(SpotlightTour),
        matchesGoldenFile('goldens/tur-sorot-3-transfer.png'),
      );
      await lanjut(tester);
      expect(find.text('Riwayat'), findsWidgets);
      await lanjut(tester);
      expect(find.text('Laporan'), findsWidgets);
      await lanjut(tester);
      expect(find.text('Keluarga'), findsWidgets);
      await lanjut(tester);
      expect(find.text('Catat lewat WhatsApp'), findsOneWidget);
      expect(find.text('belanja dapur 50rb'), findsOneWidget);
      expect(find.text('Buka chat bot'), findsOneWidget);
      await expectLater(
        find.byType(SpotlightTour),
        matchesGoldenFile('goldens/tur-sorot-4-whatsapp.png'),
      );
      expect(fake.updates, isEmpty);

      await lanjut(tester);
      expect(find.text('Uangmu sekarang ada berapa?'), findsOneWidget);
      expect(find.text('Rp 75.000'), findsWidgets);
      await expectLater(
        find.byType(SpotlightTour),
        matchesGoldenFile('goldens/tur-sorot-5-saldo.png'),
      );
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

      expect(find.text('Uang Fafa sekarang ada berapa?'), findsOneWidget);
      await tester.tap(find.text('Lewati dulu'));
      await tester.pumpAndSettle();
      expect(done, isTrue);
    },
  );

  testWidgets('lewati tur tetap lanjut ke halaman saldo', (tester) async {
    var done = false;
    await pump(tester, onDone: () => done = true);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Uangmu sekarang ada berapa?'), findsOneWidget);
    expect(done, isFalse);
  });

  testWidgets(
    'saldo child sudah terisi: akun kedua tidak ditawari lagi di tur',
    (tester) async {
      var done = false;
      final filled = [
        for (final m in members)
          if (m.id == 'fafa')
            MemberModel(
              id: m.id,
              name: m.name,
              role: m.role,
              color: m.color,
              openingBalance: 20000,
              openingBalances: const {'tunai': 20000, 'ewallet': 0, 'bank': 0},
            )
          else
            m,
      ];
      final fake = await pump(
        tester,
        onDone: () => done = true,
        membersOverride: filled,
        userOverride: UserModel(
          uid: 'uid-papa',
          name: 'Papa',
          email: 'papa@contoh.id',
          familyId: 'keluarga',
          role: UserRole.parent,
          memberId: 'papa',
        ),
      );
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      expect(find.text('Uangmu sekarang ada berapa?'), findsOneWidget);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      // Langsung selesai, tanpa langkah saldo Fafa, dan tidak ada
      // tulisan ke profil Fafa (tidak dobel/menimpa).
      expect(done, isTrue);
      expect(find.text('Uang Fafa sekarang ada berapa?'), findsNothing);
      expect(fake.updates.where((u) => u['memberId'] == 'fafa'), isEmpty);
      // Simpan nilai yang sama menimpa, bukan menjumlah.
      expect(fake.updates.single['openingBalance'],
          (fake.updates.single['openingBalances'] as Map)
              .values
              .fold<int>(0, (a, b) => a + (b as int)));
    },
  );

  testWidgets('menu manual tetap menawarkan saldo child yang terisi',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final filled = [
      for (final m in members)
        if (m.id == 'fafa')
          MemberModel(
            id: m.id,
            name: m.name,
            role: m.role,
            color: m.color,
            openingBalance: 20000,
            openingBalances: const {'tunai': 20000, 'ewallet': 0, 'bank': 0},
          )
        else
          m,
    ];
    var done = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberServiceProvider.overrideWithValue(_FakeMemberService()),
        ],
        child: MaterialApp(
          theme: duitTheme(),
          home: OpeningBalanceScreen(
            user: user,
            members: filled,
            onDone: () => done = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lewati dulu'));
    await tester.pumpAndSettle();
    expect(find.text('Uang Fafa sekarang ada berapa?'), findsOneWidget);
    expect(done, isFalse);
  });
}
