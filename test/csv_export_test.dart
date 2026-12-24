import 'package:duitkita/core/csv_export.dart';
import 'package:duitkita/core/enums.dart';
import 'package:duitkita/models/transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel tx({
  required String id,
  required TransactionType type,
  required int amount,
  String forMemberId = 'adek',
  String? fromMemberId,
  String? toMemberId,
  String note = '',
  DateTime? date,
}) {
  return TransactionModel(
    id: id,
    title: 'Belanja dapur',
    amount: amount,
    type: type,
    categoryId: 'sys-belanja',
    forMemberId: forMemberId,
    fromMemberId: fromMemberId,
    toMemberId: toMemberId,
    createdBy: 'uid-kakak',
    createdByMemberId: 'kakak',
    date: date ?? DateTime(2026, 12, 24),
    note: note,
    wallet: 'Tunai',
  );
}

void main() {
  const members = {'papa': 'Papa', 'kakak': 'Kakak', 'adek': 'Adek'};
  const categories = {'sys-belanja': 'Belanja dapur'};

  test('CSV: header Indonesia, tanda nominal, transfer Dari/Ke, kutip aman',
      () {
    final csv = buildTransactionsCsv(
      [
        tx(id: '1', type: TransactionType.expense, amount: 50000,
            note: 'sayur "segar", telur'),
        tx(id: '2', type: TransactionType.income, amount: 100000,
            forMemberId: 'papa'),
        tx(id: '3', type: TransactionType.transfer, amount: 20000,
            forMemberId: 'kakak', fromMemberId: 'kakak', toMemberId: 'adek'),
      ],
      memberNames: members,
      categoryNames: categories,
    );
    expect(csv.startsWith('\uFEFFTanggal,Jenis,Kategori'), isTrue);
    expect(csv, contains('2026-12-24,Pengeluaran,"Belanja dapur","Adek"'));
    expect(csv, contains(',-50000,"sayur ""segar"", telur"'));
    expect(csv, contains(',100000,'));
    expect(csv, contains('Transfer,"Transfer","Kakak","Kakak","Adek"'));
    expect(csv, contains(',20000,'));
  });

  test('rentang periode inklusif di kedua ujung', () {
    final all = [
      tx(id: 'a', type: TransactionType.expense, amount: 1,
          date: DateTime(2026, 11, 30)),
      tx(id: 'b', type: TransactionType.expense, amount: 1,
          date: DateTime(2026, 12, 1)),
      tx(id: 'c', type: TransactionType.expense, amount: 1,
          date: DateTime(2026, 12, 31, 20)),
      tx(id: 'd', type: TransactionType.expense, amount: 1,
          date: DateTime(2027, 1, 1)),
    ];
    final dec = transactionsInRange(all,
        from: DateTime(2026, 12), to: DateTime(2026, 12, 31));
    expect(dec.map((t) => t.id), ['b', 'c']);
    expect(transactionsInRange(all).length, 4);
  });
}
