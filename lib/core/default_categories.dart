import 'enums.dart';

/// Kategori bawaan sistem, dibuat otomatis saat keluarga dibuat.
/// Daftar disetujui Arkan 23 Desember 2026. Id tetap (deterministik) supaya
/// seeding ulang tidak menggandakan kategori.
class DefaultCategory {
  final String id;
  final String name;
  final TransactionType type;
  final String icon;
  final String color;

  const DefaultCategory(this.id, this.name, this.type, this.icon, this.color);
}

const defaultCategories = <DefaultCategory>[
  // Pengeluaran
  DefaultCategory(
    'sys-belanja-dapur',
    'Belanja dapur',
    TransactionType.expense,
    'shopping',
    '#2E7D32',
  ),
  DefaultCategory(
    'sys-makan-jajan',
    'Makan & jajan',
    TransactionType.expense,
    'food',
    '#EF6C00',
  ),
  DefaultCategory(
    'sys-transport',
    'Transport',
    TransactionType.expense,
    'transport',
    '#1565C0',
  ),
  DefaultCategory(
    'sys-sekolah',
    'Sekolah',
    TransactionType.expense,
    'school',
    '#6A1B9A',
  ),
  DefaultCategory(
    'sys-tagihan',
    'Tagihan',
    TransactionType.expense,
    'bill',
    '#C62828',
  ),
  DefaultCategory(
    'sys-kesehatan',
    'Kesehatan',
    TransactionType.expense,
    'health',
    '#00838F',
  ),
  DefaultCategory(
    'sys-lainnya-keluar',
    'Lainnya',
    TransactionType.expense,
    'category',
    '#607D8B',
  ),
  // Pemasukan
  DefaultCategory(
    'sys-gaji',
    'Gaji',
    TransactionType.income,
    'salary',
    '#2E7D32',
  ),
  DefaultCategory(
    'sys-uang-saku',
    'Uang saku',
    TransactionType.income,
    'wallet',
    '#1565C0',
  ),
  DefaultCategory(
    'sys-pemberian',
    'Pemberian',
    TransactionType.income,
    'gift',
    '#AD1457',
  ),
  DefaultCategory(
    'sys-lainnya-masuk',
    'Lainnya',
    TransactionType.income,
    'category',
    '#607D8B',
  ),
];
