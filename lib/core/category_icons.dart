import 'package:material_ui/material_ui.dart';

/// Satu-satunya pemetaan nama ikon kategori ke IconData, dipakai semua layar.
IconData categoryIcon(String iconName) {
  switch (iconName) {
    case 'food':
      return Icons.fastfood;
    case 'transport':
      return Icons.directions_car;
    case 'shopping':
      return Icons.shopping_cart;
    case 'salary':
      return Icons.monetization_on;
    case 'gift':
      return Icons.card_giftcard;
    case 'home':
      return Icons.home;
    case 'health':
      return Icons.local_hospital;
    case 'school':
      return Icons.school;
    case 'bill':
      return Icons.receipt_long;
    case 'wallet':
      return Icons.account_balance_wallet;
    default:
      return Icons.category;
  }
}

/// Pilihan ikon saat keluarga menambah kategori sendiri.
const categoryIconChoices = <({String name, String value})>[
  (name: 'Makanan', value: 'food'),
  (name: 'Transport', value: 'transport'),
  (name: 'Belanja', value: 'shopping'),
  (name: 'Sekolah', value: 'school'),
  (name: 'Tagihan', value: 'bill'),
  (name: 'Kesehatan', value: 'health'),
  (name: 'Gaji', value: 'salary'),
  (name: 'Uang saku', value: 'wallet'),
  (name: 'Hadiah', value: 'gift'),
  (name: 'Rumah', value: 'home'),
  (name: 'Lainnya', value: 'category'),
];

/// Warna anggota/kategori tersimpan sebagai '#RRGGBB'. Warna rusak jatuh ke
/// biru DuitKita, bukan membuat layar gagal tampil.
Color parseHexColor(String hex, {Color fallback = const Color(0xFF1565C0)}) {
  final value = int.tryParse(hex.replaceAll('#', ''), radix: 16);
  if (value == null) return fallback;
  return Color(0xFF000000 | value);
}
