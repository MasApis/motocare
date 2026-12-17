import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/validators.dart';

/// Profil pengguna yang disimpan di dokumen `users/{uid}` (F9).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    this.notificationsEnabled = true,
    this.disabled = false,
    this.createdAt,
    this.lastLoginAt,
  });

  final String uid;
  final String email;
  final String displayName;

  /// Pengingat servis lokal (F6) aktif atau tidak. Bawaan: aktif.
  final bool notificationsEnabled;

  /// Diatur admin. Akun nonaktif tidak bisa membuka data motornya.
  final bool disabled;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  /// Huruf pertama nama untuk avatar.
  String get initial =>
      displayName.trim().isEmpty ? '?' : displayName.trim()[0].toUpperCase();

  factory UserProfile.fromMap(
    String uid,
    Map<String, Object?>? data, {
    String? fallbackEmail,
  }) {
    final map = data ?? const <String, Object?>{};
    final email = map['email'] is String
        ? map['email'] as String
        : (fallbackEmail ?? '');
    final name = map['displayName'];
    return UserProfile(
      uid: uid,
      email: email,
      displayName: name is String && name.trim().isNotEmpty
          ? name.trim()
          : defaultDisplayName(email),
      notificationsEnabled: map['notificationsEnabled'] != false,
      disabled: map['disabled'] == true,
      createdAt: _toDate(map['createdAt']),
      lastLoginAt: _toDate(map['lastLoginAt']),
    );
  }

  static DateTime? _toDate(Object? value) =>
      value is Timestamp ? value.toDate() : null;
}
