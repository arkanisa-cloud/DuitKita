import 'package:intl/intl.dart';

/// Nominal uang DuitKita selalu bilangan bulat rupiah, tidak pernah desimal.
final _rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String formatRupiah(int amount) => _rupiah.format(amount);

/// Parse nominal dari input pengguna. Menerima "75000", "75.000", "Rp 75.000".
/// Mengembalikan null bila bukan angka positif.
int? parseRupiah(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  final value = int.tryParse(digits);
  if (value == null || value <= 0) return null;
  return value;
}
