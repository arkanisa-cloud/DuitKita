import '../models/member_model.dart';
import '../models/transaction_model.dart';
import '../models/user_model.dart';
import 'enums.dart';

/// Hak catat/ubah mengikuti Firestore Rules: parent semua anggota,
/// sibling (Kakak) hanya dirinya dan child (Adek). Semua boleh melihat.
bool canRecordFor(UserModel user, MemberModel target) {
  if (user.role == UserRole.parent) return true;
  return target.id == user.memberId || target.role == MemberRole.child;
}

bool canModifyTransaction(
  UserModel user,
  TransactionModel transaction,
  List<MemberModel> members,
) {
  if (user.role == UserRole.parent) return true;
  if (transaction.forMemberId == user.memberId) return true;
  final owner = members.where((m) => m.id == transaction.forMemberId);
  return owner.isNotEmpty && owner.first.role == MemberRole.child;
}

/// Anggota yang boleh dipilih sebagai pemilik transaksi di form.
List<MemberModel> recordableMembers(UserModel user, List<MemberModel> members) {
  return members.where((m) => canRecordFor(user, m)).toList();
}

/// Nama pencatat untuk ditampilkan. Transaksi baru menyimpan
/// createdByMemberId; transaksi lama hanya punya UID, jadi bila UID itu
/// milik pengguna yang sedang login, namanya diambil dari profilnya.
String recorderName(
  TransactionModel transaction,
  List<MemberModel> members,
  UserModel currentUser,
) {
  final byMemberId = members.where(
    (m) => m.id == transaction.createdByMemberId,
  );
  if (byMemberId.isNotEmpty) return byMemberId.first.name;
  final byUserId = members.where((m) => m.userId == transaction.createdBy);
  if (byUserId.isNotEmpty) return byUserId.first.name;
  if (transaction.createdBy == currentUser.uid) {
    final self = members.where((m) => m.id == currentUser.memberId);
    if (self.isNotEmpty) return self.first.name;
    return currentUser.name;
  }
  return 'Keluarga';
}

class TransactionFilter {
  final String query;
  final String? memberId;
  final String? categoryId;
  final TransactionType? type;
  final DateTime? from;
  final DateTime? to;

  const TransactionFilter({
    this.query = '',
    this.memberId,
    this.categoryId,
    this.type,
    this.from,
    this.to,
  });

  int get activeCount =>
      (memberId != null ? 1 : 0) +
      (categoryId != null ? 1 : 0) +
      (type != null ? 1 : 0) +
      (from != null || to != null ? 1 : 0);
}

/// Filter riwayat di client: data keluarga kecil, dan query Firestore
/// berkombinasi filter+urut akan menuntut composite index.
List<TransactionModel> filterTransactions(
  List<TransactionModel> transactions, {
  required TransactionFilter filter,
  required Map<String, String> categoryNames,
  required Map<String, String> memberNames,
}) {
  final q = filter.query.trim().toLowerCase();
  final from = filter.from == null
      ? null
      : DateTime(filter.from!.year, filter.from!.month, filter.from!.day);
  final to = filter.to == null
      ? null
      : DateTime(filter.to!.year, filter.to!.month, filter.to!.day, 23, 59, 59);
  final result = transactions.where((t) {
    if (filter.memberId != null && t.forMemberId != filter.memberId) {
      return false;
    }
    if (filter.categoryId != null && t.categoryId != filter.categoryId) {
      return false;
    }
    if (filter.type != null && t.type != filter.type) return false;
    if (from != null && t.date.isBefore(from)) return false;
    if (to != null && t.date.isAfter(to)) return false;
    if (q.isNotEmpty) {
      final haystack = [
        t.title,
        t.note,
        categoryNames[t.categoryId] ?? '',
        memberNames[t.forMemberId] ?? '',
      ].join(' ').toLowerCase();
      if (!haystack.contains(q)) return false;
    }
    return true;
  }).toList();
  result.sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    return (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
  });
  return result;
}

/// Kelompokkan transaksi (sudah terurut terbaru) per hari kalender.
Map<DateTime, List<TransactionModel>> groupTransactionsByDay(
  List<TransactionModel> transactions,
) {
  final groups = <DateTime, List<TransactionModel>>{};
  for (final t in transactions) {
    final day = DateTime(t.date.year, t.date.month, t.date.day);
    groups.putIfAbsent(day, () => []).add(t);
  }
  return groups;
}

const _monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const _dayNames = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String formatBulanTahun(DateTime date) =>
    '${_monthNames[date.month - 1]} ${date.year}';

String formatTanggal(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

const _monthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// "24 Des 2026", untuk baris form yang sempit (acuan 02).
String formatTanggalSingkat(DateTime date) =>
    '${date.day} ${_monthShort[date.month - 1]} ${date.year}';

String formatTanggalLengkap(DateTime date) =>
    '${_dayNames[date.weekday - 1]}, ${formatTanggal(date)}';

String dayGroupLabel(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(day.year, day.month, day.day);
  if (target == today) return 'Hari ini';
  if (target == today.subtract(const Duration(days: 1))) return 'Kemarin';
  if (target.year == today.year) {
    return '${target.day} ${_monthNames[target.month - 1]}';
  }
  return formatTanggal(target);
}
