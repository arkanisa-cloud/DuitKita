/// Role yang dapat dimiliki oleh user (parent / sibling).
enum UserRole {
  parent,
  sibling,
}

/// Role yang dapat dimiliki oleh member dalam family (parent / sibling / child).
enum MemberRole {
  parent,
  sibling,
  child,
}

/// Tipe transaksi / kategori (income / expense).
enum TransactionType {
  income,
  expense,
}
