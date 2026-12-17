import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../profile/models/user_profile_model.dart';
import '../../profile/repositories/profile_repository.dart';

/// Akses data khusus admin (F10). Firestore rules menolak semua aksi ini
/// bila pemanggil tidak punya dokumen `admins/{uid}`.
class AdminRepository {
  AdminRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Semua pengguna yang profilnya sudah punya email, urut abjad email.
  Stream<List<UserProfile>> watchUsers() => _firestore
      .collection('users')
      .orderBy('email')
      .snapshots()
      .map(
        (snap) => snap.docs
            .map((doc) => UserProfile.fromMap(doc.id, doc.data()))
            .toList(),
      );

  /// Menonaktifkan atau mengaktifkan kembali akun pengguna lain.
  Future<void> setUserDisabled(String uid, bool disabled) async {
    final adminUid = _auth.currentUser?.uid;
    if (adminUid == null) {
      throw const ProfileException('Sesi berakhir. Silakan masuk lagi.');
    }
    if (adminUid == uid) {
      throw const ProfileException(
        'Admin tidak bisa menonaktifkan akunnya sendiri.',
      );
    }
    try {
      await _firestore.collection('users').doc(uid).update({
        'disabled': disabled,
        'disabledBy': adminUid,
        'disabledAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      debugPrint('Gagal mengubah status akun: $e');
      throw ProfileException(
        e.code == 'permission-denied'
            ? 'Akses ditolak. Pastikan akun Anda terdaftar sebagai admin.'
            : 'Status akun belum berhasil diubah. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }
}
