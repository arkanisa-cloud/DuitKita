import 'dart:io';

import 'package:duitkita/core/duit_theme.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/wa_bot_link.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:duitkita/models/wa_link_model.dart';
import 'package:duitkita/models/wa_private_bot_model.dart';
import 'package:duitkita/screens/family/wa_bot_screen.dart';
import 'package:duitkita/services/wa_link_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeWaLinkService extends WaLinkService {
  _FakeWaLinkService(this.links, {this.privateBot = const WaPrivateBotModel()});

  final List<WaLinkModel> links;
  final WaPrivateBotModel privateBot;
  final List<String> createdFor = [];
  final List<String> revokedFor = [];
  final List<String> privateRequests = [];

  @override
  Stream<WaPrivateBotModel> watchPrivateBot(String familyId) =>
      Stream.value(privateBot);

  @override
  Future<void> requestPrivatePairing({
    required String familyId,
    required String requestedBy,
  }) async {
    privateRequests.add('pair');
  }

  @override
  Future<void> requestPrivateDisconnect({
    required String familyId,
    required String requestedBy,
  }) async {
    privateRequests.add('disconnect');
  }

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
    WaPrivateBotModel privateBot = const WaPrivateBotModel(),
  }) async {
    openedTexts.clear();
    openSucceeds = true;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _FakeWaLinkService(
      [
        const WaLinkModel(memberId: 'papa', phone: '6281234567890'),
        const WaLinkModel(
          memberId: 'kakak',
          phone: '6281234560003',
          revoked: true,
        ),
      ],
      privateBot: privateBot,
    );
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

  testWidgets('dua pilihan bot: nomor disediakan dan nomor sendiri',
      (tester) async {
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
    expect(find.text('Nomor bot disediakan'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Nomor bot sendiri'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('jangan nomor pribadi'), findsOneWidget);
    await tester.tap(find.text('Hubungkan nomor sendiri'));
    await tester.pumpAndSettle();
    expect(fake.privateRequests, ['pair']);
  });

  testWidgets('QR bot sendiri tampil, Kakak hanya melihat status',
      (tester) async {
    // PNG 1x1 transparan sebagai QR contoh.
    const png = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAgAAAAIACAYAAAD0eNT6AAAAAklEQVR4AewaftIAAAxCSURBVO3Bga3lig4csBnh9t+y8kvI2sBzTkSy+z8BAE6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJzzl4+1Db9jd/NG2/BvdjdfaZuLdje/qm34Hbubr0wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnPOXH7a74d+1zVd2N0+1zRu7m1/UNl/Z3bzRNk/tbn5V2zy1u/nK7oZ/1za/aAIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM5fDmubX7S7+VVt89Tu5itt88bu5qndzRtt81TbfKVt3tjd8N9qm1+0u7loAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcv8B/aHdzUds8tbv5yu7mK23zRtt8ZXcD/6+bAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCc8xf4EW1zUdt8pW3e2N08tbt5o22e2t3A/+8mAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM75y2G7G/5bbfOV3Q3/pm2+0ja/qm2e2t38qt0Nv2MCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOX35Y23DH7uaNtnlqd/NG2zy1u3mjbZ7a3bzRNk/tbt5oG/5N23DHBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5f/nY7oY7djdPtc0bu5un2uaN3c0vaptftbu5aHcD/zcmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADn/OVjbfPU7uaNtnlqd/Or2uYru5tftLt5o21+0e7mjbb5Stt8ZXfzi9rmjd3NV9rmqd3NG23z1O7mKxMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA53T/J/B/qW1+1e7mqba5aHfzlbZ5Y3fzVNt8ZXfzRtt8ZXfzVNu8sbt5qm2+srv5ygQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4Jy//LC24b+1u3mjbZ7a3fyq3c0vaps3djf8m7Z5Y3fzlbb5Sts8tbt5o21+0QQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAOX/5WNs8tbv5VW3zld3NU23zxu7mqbZ5Y3fzi9rmjd3NU7ubr+xu3mibr+xunmqbr7TNG7ubp9rmjd0N/2YCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOX/jE7uYrbfPU7uYru5uv7G74d23z1O7mjd3NU23zRts8tbt5o22e2t3w73Y3v2gCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4Jzu/+RDbfOV3c1TbfOV3c2vapundjdvtM0v2t18pW2+srt5o234b+1unmqbr+xu3mibp3Y3X5kAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJzzl8Pa5qndzRtt81Tb/KrdzVNt85XdzVfaht+yu/lK23ylbZ7a3fDfmgAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA45y8f2938orb5Vbubp9rmjbb5yu7mqbb5yu7mjbZ5anfzRtv8ot3NG23z1O7mjd3NU23zxu7mqbZ5Y3fzVNtcNAEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOOcvH2sb/s3u5o22+cru5itt84vahn+3u7mobfg3u5uLJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDO+cvHdjcXtc1TbfPG7uaptvlK23xld/NG2/yitrmobd7Y3fBvdjdvtM1Tu5s32uap3c1XJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA5/zlY23zld3NRW3z1O7mK7ubN9rmqbb5yu7mK23zxu7mqbZ5Y3fzi9rmjd3NV9qG3zEBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM5fPra7+UVt86t2Nxftbr7SNk+1zRu7m1+0u3mjbZ7a3fyqtvlFu5uvtM1FEwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAc/7ysbb5yu7mqd3NV9rmjbZ5anfzRtt8ZXfDHbubp9qG/1bbvLG74d9MAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJzzl4/tbvg3uxv+W23zxu7morZ5anfzRts8tbt5o22e2t38qrb5Sts8tbt5o21+0QQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4Jy/fKxt+B27m6/sbt5om6+0zUW7G/5bbfPU7uYru5s32oZ/MwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzl9+2O6Gf9c2X9ndPNU2b+xuvtI2T+1u3mibp3Y3F7XNr9rd/KK2eWN3w7+ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCc85fD2uYX7W4u2t280TZP7W7e2N081TZfaZuv7G7e2N081TZfaZuLdjdfaZuLJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDO+Qv8iLZ5Y3fzVNu8sbvh37TNG7ubp3Y3X2mbN3Y3X2mbX7S7eaNtftEEADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcv8B/qG2e2t18ZXfzld3NG23zld3NU23zRts8tbt5o21+Udv8qrbh30wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnPOXw3Y3/Ld2N0+1zRu7m6+0zS/a3bzRNk/tbt5om6fa5iu7mzfa5qndzRtt81TbvLG74d9MAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDO+csPaxt+S9v8orZ5Y3fzVNvw39rdvNE2v6htvrK7+VVt89Tu5isTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOd0/ycAwCkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA50wAgHMmAMA5EwDgnAkAcM4EADhnAgCcMwEAzpkAAOdMAIBzJgDAORMA4JwJAHDOBAA4ZwIAnDMBAM6ZAADnTACAcyYAwDkTAOCcCQBwzgQAOGcCAJwzAQDOmQAA5/wfGlQ5TTEfhE4AAAAASUVORK5CYII=';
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
      privateBot: WaPrivateBotModel(
        status: 'menunggu_qr',
        qrPng: png,
        qrExpiresAt: DateTime.now().add(const Duration(minutes: 1)),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Nomor bot sendiri'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('Perangkat tertaut'), findsOneWidget);
    expect(find.text('Hubungkan nomor sendiri'), findsNothing);
    expect(find.text('Putuskan'), findsNothing);
    expect(
      find.textContaining('hanya bisa dilakukan Papa atau Mama'),
      findsOneWidget,
    );
    // Beri waktu dekode gambar QR sungguhan sebelum golden.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await expectLater(
      find.byType(WaBotScreen),
      matchesGoldenFile('goldens/bot-sendiri-qr.png'),
    );
  });

  testWidgets('bot sendiri terhubung: orang tua bisa memutuskan',
      (tester) async {
    final fake = await pump(
      tester,
      user: UserModel(
        uid: 'uid-mama',
        name: 'Mama',
        email: 'mama@contoh.id',
        familyId: 'keluarga',
        role: UserRole.parent,
        memberId: 'mama',
      ),
      privateBot: const WaPrivateBotModel(
        status: 'terhubung',
        maskedPhone: '0813••••1111',
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Terhubung • 0813••••1111'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Putuskan'));
    await tester.pumpAndSettle();
    expect(find.text('Putuskan bot nomor sendiri?'), findsOneWidget);
    await tester.tap(find.text('Putuskan').last);
    await tester.pumpAndSettle();
    expect(fake.privateRequests, ['disconnect']);
  });
}
