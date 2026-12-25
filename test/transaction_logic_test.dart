import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/transaction_logic.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

MemberModel member(
  String id,
  String name,
  MemberRole role, {
  String? userId,
  int openingBalance = 0,
  Map<String, int> openingBalances = const {},
}) {
  return MemberModel(
    id: id,
    name: name,
    role: role,
    color: '#1565C0',
    userId: userId,
    openingBalance: openingBalance,
    openingBalances: openingBalances,
  );
}

TransactionModel tx({
  required String id,
  String title = 'Sekolah',
  String categoryId = 'sys-sekolah',
  String forMemberId = 'adek',
  String createdBy = 'uid-kakak',
  String? createdByMemberId,
  TransactionType type = TransactionType.expense,
  DateTime? date,
  String note = '',
  String? fromMemberId,
  String? toMemberId,
  String wallet = '',
  int amount = 50000,
}) {
  return TransactionModel(
    id: id,
    title: title,
    amount: amount,
    type: type,
    categoryId: categoryId,
    forMemberId: forMemberId,
    createdBy: createdBy,
    createdByMemberId: createdByMemberId,
    fromMemberId: fromMemberId,
    toMemberId: toMemberId,
    date: date ?? DateTime(2026, 12, 24),
    note: note,
    wallet: wallet,
  );
}

void main() {
  final papa = member('papa', 'Papa', MemberRole.parent, userId: 'uid-papa');
  final kakak = member(
    'kakak',
    'Kakak',
    MemberRole.sibling,
    userId: 'uid-kakak',
  );
  final adek = member('adek', 'Adek', MemberRole.child);
  final members = [papa, kakak, adek];
  final kakakUser = UserModel(
    uid: 'uid-kakak',
    name: 'Kakak',
    email: 'kakak@uji.test',
    role: UserRole.sibling,
    memberId: 'kakak',
  );
  final papaUser = UserModel(
    uid: 'uid-papa',
    name: 'Papa',
    email: 'papa@uji.test',
    role: UserRole.parent,
    memberId: 'papa',
  );

  group('hak catat dan ubah', () {
    test('Kakak hanya untuk dirinya dan Adek', () {
      expect(recordableMembers(kakakUser, members).map((m) => m.id), [
        'kakak',
        'adek',
      ]);
      expect(canModifyTransaction(kakakUser, tx(id: 'a'), members), isTrue);
      expect(
        canModifyTransaction(
          kakakUser,
          tx(id: 'b', forMemberId: 'papa'),
          members,
        ),
        isFalse,
      );
    });

    test('Papa pun hanya dirinya dan Adek', () {
      expect(recordableMembers(papaUser, members).map((m) => m.id), [
        'papa',
        'adek',
      ]);
      expect(
        canModifyTransaction(
          papaUser,
          tx(id: 'a', forMemberId: 'kakak'),
          members,
        ),
        isFalse,
      );
      expect(
        canModifyTransaction(
          papaUser,
          tx(id: 'b', forMemberId: 'adek'),
          members,
        ),
        isTrue,
      );
    });
  });

  group('nama pencatat', () {
    test('dari createdByMemberId', () {
      expect(
        recorderName(
          tx(id: 'a', createdByMemberId: 'kakak'),
          members,
          papaUser,
        ),
        'Kakak',
      );
    });

    test('transaksi lama milik pengguna login dikenali dari UID', () {
      expect(recorderName(tx(id: 'a'), members, kakakUser), 'Kakak');
    });
  });

  group('filter riwayat', () {
    final transactions = [
      tx(id: 'a', date: DateTime(2026, 12, 24), note: 'Uang kegiatan'),
      tx(
        id: 'b',
        title: 'Gaji',
        categoryId: 'sys-gaji',
        forMemberId: 'papa',
        type: TransactionType.income,
        date: DateTime(2026, 12, 1),
      ),
      tx(
        id: 'c',
        title: 'Transport',
        categoryId: 'sys-transport',
        forMemberId: 'kakak',
        date: DateTime(2026, 11, 20),
      ),
    ];
    const categoryNames = {
      'sys-sekolah': 'Sekolah',
      'sys-gaji': 'Gaji',
      'sys-transport': 'Transport',
    };
    const memberNames = {'papa': 'Papa', 'kakak': 'Kakak', 'adek': 'Adek'};

    List<String> ids(TransactionFilter filter) => filterTransactions(
      transactions,
      filter: filter,
      categoryNames: categoryNames,
      memberNames: memberNames,
    ).map((t) => t.id).toList();

    test('urut terbaru tanpa filter', () {
      expect(ids(const TransactionFilter()), ['a', 'b', 'c']);
    });

    test('cari kata di keterangan dan kategori', () {
      expect(ids(const TransactionFilter(query: 'kegiatan')), ['a']);
      expect(ids(const TransactionFilter(query: 'gaji')), ['b']);
    });

    test('filter anggota, jenis, kategori, rentang tanggal', () {
      expect(ids(const TransactionFilter(memberId: 'papa')), ['b']);
      expect(ids(const TransactionFilter(type: TransactionType.income)), ['b']);
      expect(ids(const TransactionFilter(categoryId: 'sys-transport')), ['c']);
      expect(
        ids(
          TransactionFilter(
            from: DateTime(2026, 12, 1),
            to: DateTime(2026, 12, 31),
          ),
        ),
        ['a', 'b'],
      );
    });
  });

  group('kelompok per hari', () {
    test('label hari ini, kemarin, dan tanggal', () {
      final now = DateTime(2026, 12, 24, 15);
      expect(dayGroupLabel(DateTime(2026, 12, 24), now), 'Hari ini');
      expect(dayGroupLabel(DateTime(2026, 12, 23), now), 'Kemarin');
      expect(dayGroupLabel(DateTime(2026, 12, 1), now), '1 Desember');
      expect(
        formatTanggalLengkap(DateTime(2026, 12, 24)),
        'Kamis, 24 Desember 2026',
      );
    });

    test('transaksi sekelompok di hari yang sama', () {
      final groups = groupTransactionsByDay([
        tx(id: 'a', date: DateTime(2026, 12, 24, 9)),
        tx(id: 'b', date: DateTime(2026, 12, 24, 18)),
        tx(id: 'c', date: DateTime(2026, 12, 23)),
      ]);
      expect(groups.length, 2);
      expect(groups[DateTime(2026, 12, 24)]!.length, 2);
    });
  });

  group('transfer dan saldo', () {
    final papaAwal = member(
      'papa',
      'Papa',
      MemberRole.parent,
      userId: 'uid-papa',
      openingBalance: 1000000,
    );
    final adekAwal = member(
      'adek',
      'Adek',
      MemberRole.child,
      openingBalance: 100000,
    );
    final kakakAwal = member(
      'kakak',
      'Kakak',
      MemberRole.sibling,
      userId: 'uid-kakak',
      openingBalance: 200000,
    );
    final keluarga = [papaAwal, kakakAwal, adekAwal];
    final transfer = tx(
      id: 't1',
      title: 'Transfer',
      categoryId: '',
      forMemberId: 'papa',
      fromMemberId: 'papa',
      toMemberId: 'adek',
      type: TransactionType.transfer,
      amount: 300000,
    );

    test('transfer Papa ke Adek: saldo keduanya berubah, total tetap', () {
      expect(memberBalance(papaAwal, [transfer]), 700000);
      expect(memberBalance(adekAwal, [transfer]), 400000);
      expect(familyBalance(keluarga, [transfer]), 1300000);
      expect(familyBalance(keluarga, []), 1300000);
    });

    test('saldo awal bukan pemasukan; total = awal + masuk - keluar', () {
      final gaji = tx(
        id: 'g',
        forMemberId: 'papa',
        type: TransactionType.income,
        amount: 5000000,
      );
      final belanja = tx(id: 'b', forMemberId: 'adek', amount: 50000);
      expect(
        familyBalance(keluarga, [gaji, belanja, transfer]),
        1300000 + 5000000 - 50000,
      );
      expect(memberBalance(adekAwal, [belanja, transfer]), 350000);
    });

    test('transfer hanya dari diri sendiri, ke siapa pun', () {
      expect(canTransfer(kakakUser, kakak, adek), isTrue);
      expect(canTransfer(kakakUser, kakak, papa), isTrue);
      expect(canTransfer(kakakUser, adek, kakak), isFalse);
      expect(canTransfer(kakakUser, papa, adek), isFalse);
      expect(canTransfer(papaUser, papa, kakak), isTrue);
      expect(canTransfer(papaUser, papa, papa), isFalse);
      // Transfer Papa -> Adek hanya bisa diubah Papa, bukan Kakak.
      expect(canModifyTransaction(kakakUser, transfer, members), isFalse);
      expect(canModifyTransaction(papaUser, transfer, members), isTrue);
    });

    test('rincian saldo per jenis uang', () {
      final mama = member(
        'mama',
        'Mama',
        MemberRole.parent,
        openingBalance: 300000,
        openingBalances: const {
          'tunai': 100000,
          'ewallet': 50000,
          'bank': 150000,
        },
      );
      final hasil = walletBalances(mama, [
        tx(id: 'a', forMemberId: 'mama', wallet: 'Tunai', amount: 20000),
        tx(
          id: 'b',
          forMemberId: 'mama',
          wallet: 'E-wallet',
          amount: 10000,
          type: TransactionType.income,
        ),
        tx(id: 'c', forMemberId: 'mama', amount: 5000),
        tx(id: 'd', forMemberId: 'papa', wallet: 'Bank', amount: 999000),
        transfer,
      ]);
      expect(hasil, {
        'tunai': 80000,
        'ewallet': 60000,
        'bank': 150000,
        '': -5000,
      });
    });

    test('saldo awal lama tanpa map dianggap Tunai', () {
      final lama = member('x', 'X', MemberRole.parent, openingBalance: 75000);
      expect(lama.effectiveOpeningBalances, {
        'tunai': 75000,
        'ewallet': 0,
        'bank': 0,
      });
    });

    test('filter anggota menangkap kedua ujung transfer', () {
      final hasil = filterTransactions(
        [transfer],
        filter: const TransactionFilter(memberId: 'adek'),
        categoryNames: const {},
        memberNames: const {'papa': 'Papa', 'adek': 'Adek'},
      );
      expect(hasil.map((t) => t.id), ['t1']);
    });

    test('sumber dana terakhir jadi bawaan', () {
      expect(
        lastWallet([
          tx(id: 'a', wallet: 'Tunai', date: DateTime(2026, 12, 20)),
          tx(id: 'b', wallet: 'Bank', date: DateTime(2026, 12, 24)),
          tx(id: 'c', date: DateTime(2026, 12, 25)),
        ]),
        'Bank',
      );
      expect(lastWallet([]), '');
    });
  });
}
