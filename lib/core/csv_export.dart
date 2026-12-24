import '../models/transaction_model.dart';

/// Bangun CSV transaksi berbahasa Indonesia untuk dibuka di Excel/Sheets.
/// Pemasukan positif, pengeluaran negatif, transfer apa adanya dengan
/// kolom Dari/Ke. BOM di awal agar Excel membaca UTF-8 dengan benar.
String buildTransactionsCsv(
  List<TransactionModel> transactions, {
  required Map<String, String> memberNames,
  required Map<String, String> categoryNames,
}) {
  String esc(String value) => '"${value.replaceAll('"', '""')}"';
  String date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  final sorted = [...transactions]..sort((a, b) => a.date.compareTo(b.date));
  final rows = <String>[
    'Tanggal,Jenis,Kategori,Untuk,Dari,Ke,Dicatat oleh,Sumber dana,'
        'Nominal (Rp),Keterangan',
  ];
  for (final t in sorted) {
    final jenis = switch (t.type.name) {
      'income' => 'Pemasukan',
      'transfer' => 'Transfer',
      _ => 'Pengeluaran',
    };
    final nominal = t.isExpense ? -t.amount : t.amount;
    rows.add([
      date(t.date),
      jenis,
      esc(t.isTransfer ? 'Transfer' : (categoryNames[t.categoryId] ?? t.title)),
      esc(memberNames[t.forMemberId] ?? ''),
      esc(memberNames[t.fromMemberId] ?? ''),
      esc(memberNames[t.toMemberId] ?? ''),
      esc(memberNames[t.createdByMemberId] ?? ''),
      esc(t.wallet),
      '$nominal',
      esc(t.note),
    ].join(','));
  }
  return '\uFEFF${rows.join('\r\n')}\r\n';
}

/// Saring transaksi dalam rentang tanggal inklusif (null = tanpa batas).
List<TransactionModel> transactionsInRange(
  List<TransactionModel> transactions, {
  DateTime? from,
  DateTime? to,
}) {
  final start = from == null ? null : DateTime(from.year, from.month, from.day);
  final end = to == null
      ? null
      : DateTime(to.year, to.month, to.day, 23, 59, 59);
  return transactions.where((t) {
    if (start != null && t.date.isBefore(start)) return false;
    if (end != null && t.date.isAfter(end)) return false;
    return true;
  }).toList();
}
