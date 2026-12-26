import 'dart:io';

import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/wa_bot_link.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/models/wa_link_model.dart';
import 'package:duitkita/screens/family/wa_bot_screen.dart';
import 'package:duitkita/services/wa_link_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeWaLinkService extends WaLinkService {
  _FakeWaLinkService(this.links);

  final List<WaLinkModel> links;
  final List<String> createdFor = [];
  final List<String> revokedFor = [];

  @override
  Stream<List<WaLinkModel>> watchLinks(String familyId) =>
      Stream.value(links);

  @override
  Future<String> createLinkCode({
    required String familyId,
    required String memberId,
    required String createdBy,
  }) async {
    createdFor.add(memberId);
    return 'ABCD1234';
  }

  @override
  Future<void> revokeLink({
    required String familyId,
    required String memberId,
  }) async {
    revokedFor.add(memberId);
  }
}

void main() {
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

  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(
        File(
          'assets/fonts/Inter.ttf',
        ).readAsBytes().then((b) => ByteData.sublistView(b)),
      );
    await loader.load();
  });

  final openedTexts = <String?>[];
  var openSucceeds = true;

  Future<_FakeWaLinkService> pump(
    WidgetTester tester, {
    required UserModel user,
  }) async {
    openedTexts.clear();
    openSucceeds = true;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _FakeWaLinkService([
      const WaLinkModel(memberId: 'papa', phone: '6281234567890'),
      const WaLinkModel(
        memberId: 'kakak',
        phone: '6281234560003',
        revoked: true,
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: duitTheme(),
        home: WaBotScreen(
          user: user,
          members: members,
          service: fake,
          openChat: (text) async {
            openedTexts.add(text);
            return openSucceeds;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('orang tua: status tersamar, buat kode, cabut', (tester) async {
    final fake = await pump(
      tester,
      user: UserModel(
        uid: 'uid-papa',
        name: 'Papa',
        email: 'papa@contoh.id',
        familyId: 'keluarga',
        role: UserRole.parent,
        memberId: 'papa',
      ),
    );

    expect(find.text('Terhubung • 0812••••7890'), findsOneWidget);
    expect(find.text('Nomor bot: 0851-5744-3676'), findsOneWidget);

    // Tombol utama membuka chat bot tanpa teks terisi.
    await tester.tap(find.text('Buka chat bot'));
    await tester.pumpAndSettle();
    expect(openedTexts, [null]);
    expect(find.text('Belum terhubung'), findsNWidgets(2));
    expect(find.text('Fafa'), findsNothing);
    await expectLater(
      find.byType(WaBotScreen),
      matchesGoldenFile('goldens/bot-whatsapp.png'),
    );

    // Buat kode untuk Mama menampilkan pesan daftar besar.
    await tester.tap(find.text('Buat kode').first);
    await tester.pumpAndSettle();
    expect(fake.createdFor, ['mama']);
    expect(find.text('daftar ABCD1234'), findsOneWidget);
    expect(find.text('Salin pesan'), findsOneWidget);

    // Daftar lewat WhatsApp membuka chat dengan pesan terisi.
    await tester.tap(find.text('Daftar lewat WhatsApp'));
    await tester.pumpAndSettle();
    expect(openedTexts, [null, 'daftar ABCD1234']);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    // Cabut nomor Papa dengan konfirmasi.
    await tester.tap(find.text('Cabut'));
    await tester.pumpAndSettle();
    expect(find.text('Cabut nomor Papa?'), findsOneWidget);
    await tester.tap(find.text('Cabut').last);
    await tester.pumpAndSettle();
    expect(fake.revokedFor, ['papa']);
  });

  testWidgets('Kakak hanya mengelola dirinya', (tester) async {
    await pump(
      tester,
      user: UserModel(
        uid: 'uid-kakak',
        name: 'Kakak',
        email: 'kakak@contoh.id',
        familyId: 'keluarga',
        role: UserRole.sibling,
        memberId: 'kakak',
      ),
    );
    // Hanya satu tombol Buat kode (milik Kakak), Papa terhubung tanpa
    // tombol Cabut untuk Kakak.
    expect(find.text('Buat kode'), findsOneWidget);
    expect(find.text('Cabut'), findsNothing);
  });

  testWidgets('WhatsApp gagal dibuka: pesan ramah + nomor terlihat',
      (tester) async {
    await pump(
      tester,
      user: UserModel(
        uid: 'uid-papa',
        name: 'Papa',
        email: 'papa@contoh.id',
        familyId: 'keluarga',
        role: UserRole.parent,
        memberId: 'papa',
      ),
    );
    openSucceeds = false;
    await tester.tap(find.text('Buka chat bot'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('WhatsApp belum bisa dibuka'),
      findsOneWidget,
    );
    expect(find.text('Nomor bot: 0851-5744-3676'), findsOneWidget);
  });

  test('tautan bot wa.me benar dan ter-encode', () {
    expect(waBotUri().toString(), 'https://wa.me/6285157443676');
    expect(
      waBotUri('daftar ABCD1234').toString(),
      'https://wa.me/6285157443676?text=daftar+ABCD1234',
    );
  });

  test('maskPhone dan codeHash', () {
    expect(
      const WaLinkModel(memberId: 'x', phone: '6281234567890').maskedPhone,
      '0812••••7890',
    );
    expect(WaLinkService.codeHash('abcd1234').length, 64);
    expect(
      WaLinkService.codeHash('abcd1234'),
      WaLinkService.codeHash('ABCD1234'),
    );
  });
}
