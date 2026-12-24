import 'package:duitkita/core/enums.dart';
import 'package:duitkita/core/transaction_logic.dart';
import 'package:duitkita/models/member_model.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:duitkita/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

MemberModel member(String id, String name, MemberRole role, {String? userId}) {
  return MemberModel(
    id: id,
    name: name,
    role: role,
    color: '#1565C0',
    userId: userId,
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
}) {
  return TransactionModel(
    id: id,
    title: title,
    amount: 50000,
    type: type,
    categoryId: categoryId,
    forMemberId: forMemberId,
    createdBy: createdBy,
    createdByMemberId: createdByMemberId,
    date: date ?? DateTime(2026, 12, 24),
    note: note,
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

    test('Papa bisa semua', () {
      expect(recordableMembers(papaUser, members).length, 3);
      expect(
        canModifyTransaction(
          papaUser,
          tx(id: 'a', forMemberId: 'kakak'),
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
}
