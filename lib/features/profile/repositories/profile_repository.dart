import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/validators.dart';
import '../models/user_profile_model.dart';

/// Pesan error ramah untuk aksi di halaman profil.
class ProfileException implements Exception {
  const ProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Baca/tulis profil pengguna (`users/{uid}`) dan aksi akun Firebase Auth (F9).
class ProfileRepository {
  ProfileRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw const ProfileException('Sesi berakhir. Silakan masuk lagi.');
    }
    return user;
  }

  /// Profil pengguna yang sedang masuk, diperbarui langsung saat berubah.
  Stream<UserProfile> watchProfile(String uid) {
    final email = _auth.currentUser?.email;
    return _userDoc(uid).snapshots().map(
      (snap) => UserProfile.fromMap(uid, snap.data(), fallbackEmail: email),
    );
  }

  /// Melengkapi dokumen profil saat masuk: email, nama bawaan, dan waktu masuk.
  ///
  /// Field `disabled` tidak pernah ditulis di sini (hanya admin yang boleh).
  Future<void> ensureProfile(User user) async {
    final doc = _userDoc(user.uid);
    final data = <String, Object?>{
      'email': user.email ?? '',
      'lastLoginAt': FieldValue.serverTimestamp(),
    };
    try {
      final snap = await doc.get();
      final current = snap.data();
      final name = current?['displayName'];
      if (name is! String || name.trim().isEmpty) {
        data['displayName'] = defaultDisplayName(user.email);
      }
      if (current?['createdAt'] == null) {
        data['createdAt'] = user.metadata.creationTime != null
            ? Timestamp.fromDate(user.metadata.creationTime!)
            : FieldValue.serverTimestamp();
      }
    } catch (e) {
      // Offline: tetap tulis email dan waktu masuk; nama bawaan dari email.
      debugPrint('Profil belum bisa dibaca, dilengkapi nanti: $e');
    }
    try {
      await doc.set(data, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Profil belum bisa dilengkapi: $e');
    }
  }

  Future<void> updateDisplayName(String name) async {
    final error = validateDisplayName(name);
    if (error != null) throw ProfileException(error);
    final user = _requireUser();
    final trimmed = name.trim();
    try {
      await _userDoc(user.uid)
          .set({'displayName': trimmed}, SetOptions(merge: true));
      await user.updateDisplayName(trimmed);
    } on FirebaseException catch (e) {
      debugPrint('Gagal mengubah nama: $e');
      throw const ProfileException(
        'Nama belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    final user = _requireUser();
    try {
      await _userDoc(user.uid)
          .set({'notificationsEnabled': enabled}, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      debugPrint('Gagal menyimpan pengaturan pengingat: $e');
      throw const ProfileException(
        'Pengaturan belum berhasil disimpan. Coba lagi.',
      );
    }
  }

  /// Memastikan kata sandi saat ini benar sebelum aksi sensitif.
  Future<void> _reauthenticate(User user, String currentPassword) async {
    final email = user.email;
    if (email == null) {
      throw const ProfileException(
        'Akun ini tidak memakai email dan kata sandi.',
      );
    }
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: currentPassword),
      );
    } on FirebaseAuthException catch (e) {
      throw ProfileException(_authMessage(e.code));
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final error = validateNewPassword(newPassword, currentPassword);
    if (error != null) throw ProfileException(error);
    final user = _requireUser();
    await _reauthenticate(user, currentPassword);
    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw ProfileException(_authMessage(e.code));
    }
  }

  Future<void> sendPasswordReset() async {
    final email = _requireUser().email;
    if (email == null || email.isEmpty) {
      throw const ProfileException('Akun ini tidak punya email.');
    }
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw ProfileException(_authMessage(e.code));
    }
  }

  /// Menghapus akun sendiri: [deleteVehicle] dipanggil untuk tiap motor,
  /// lalu dokumen profil dan akun login dihapus.
  Future<void> deleteAccount({
    required String currentPassword,
    required List<String> vehicleIds,
    required Future<void> Function(String vehicleId) deleteVehicle,
  }) async {
    final user = _requireUser();
    await _reauthenticate(user, currentPassword);
    try {
      for (final id in vehicleIds) {
        await deleteVehicle(id);
      }
      await _userDoc(user.uid).delete();
      await user.delete();
    } on FirebaseAuthException catch (e) {
      throw ProfileException(_authMessage(e.code));
    } on FirebaseException catch (e) {
      debugPrint('Gagal menghapus akun: $e');
      throw const ProfileException(
        'Akun belum berhasil dihapus. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }

  /// `true` jika ada dokumen `admins/{uid}` (dibuat manual di Firebase Console).
  Stream<bool> watchIsAdmin(String uid) => _firestore
      .collection('admins')
      .doc(uid)
      .snapshots()
      .map((snap) => snap.exists)
      .handleError((Object e) => debugPrint('Status admin tidak terbaca: $e'));

  static String _authMessage(String code) {
    switch (code) {
      case 'wrong-password':
      case 'invalid-credential':
      case 'user-mismatch':
        return 'Kata sandi saat ini salah.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.';
      case 'requires-recent-login':
        return 'Demi keamanan, keluar lalu masuk lagi, kemudian ulangi.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Coba lagi saat tersambung.';
      default:
        return 'Terjadi kesalahan. Periksa koneksi internet dan coba lagi.';
    }
  }
}
