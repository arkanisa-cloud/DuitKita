import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums.dart';

class MemberModel {
  final String id;
  final String name;
  final MemberRole role; // 'parent' | 'sibling' | 'child'
  final String color; // '#HEX'
  final String? userId; // UID akun login, kosong untuk profil tanpa akun

  /// Saldo awal rupiah: titik mulai, bukan pemasukan bulan berjalan.
  /// Data lama tanpa field ini terbaca 0.
  final int openingBalance;

  /// Warna pilihan sendiri lewat pengaturan; mengalahkan warna bawaan
  /// nama panggilan. Data lama tanpa field ini terbaca false.
  final bool colorCustom;
  final bool isActive;
  final DateTime? createdAt; // Nullable, handled by serverTimestamp

  MemberModel({
    required this.id,
    required this.name,
    required this.role,
    required this.color,
    this.userId,
    this.openingBalance = 0,
    this.colorCustom = false,
    this.isActive = true,
    this.createdAt,
  });

  bool get isParent => role == MemberRole.parent;
  bool get isSibling => role == MemberRole.sibling;
  bool get isChild => role == MemberRole.child;

  factory MemberModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MemberModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      role: MemberRole.values.firstWhere(
        (e) => e.name == data['role'],
        orElse: () => MemberRole.child,
      ),
      color: data['color'] as String? ?? '#4CAF50',
      userId: data['userId'] as String?,
      openingBalance: (data['openingBalance'] as num?)?.round() ?? 0,
      colorCustom: data['colorCustom'] as bool? ?? false,
      isActive: data['isActive'] as bool? ?? true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'role': role.name,
      'color': color,
      'userId': userId,
      'openingBalance': openingBalance,
      'colorCustom': colorCustom,
      'isActive': isActive,
      // createdAt is handled by serverTimestamp in service layer
    };
  }
}
