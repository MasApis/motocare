import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/save_status.dart';

/// Custom exception carrying a user-friendly Indonesian message.
class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

/// Wraps [FirebaseAuth] operations and translates Firebase errors into
/// [AuthException] with friendly Indonesian messages.
class AuthRepository {
  final FirebaseAuth _auth;

  AuthRepository(this._auth);

  final _setupStorage = const FlutterSecureStorage();

  String _setupKey(String email) =>
      'motor_setup_${base64UrlEncode(utf8.encode(email.trim().toLowerCase()))}';

  Stream<bool> watchFirstMotorSetup(User user) async* {
    final key = _setupKey(user.email ?? '');
    var localPending = await _setupStorage.read(key: key) == 'pending';
    // Akun yang sudah masuk tetap dapat membuka Beranda saat HP offline.
    yield localPending;
    final doc = FirebaseFirestore.instance.collection('users').doc(user.uid);
    await for (final snapshot in doc.snapshots(includeMetadataChanges: true)) {
      final pending = snapshot.data()?['firstMotorSetupPending'];
      if (pending is! bool || pending == localPending) continue;
      localPending = pending;
      if (pending) {
        await _setupStorage.write(key: key, value: 'pending');
      } else {
        await _setupStorage.delete(key: key);
      }
      yield pending;
    }
  }

  /// Emits the current user (or `null`) whenever the auth state changes.
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// The currently signed-in user, or `null`.
  User? get currentUser => _auth.currentUser;

  /// Signs in with [email] and [password].
  ///
  /// Throws [AuthException] with an Indonesian message on failure.
  Future<void> signInWithEmailAndPassword(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
        case 'invalid-credential':
        case 'wrong-password':
          throw const AuthException(
            'Email atau kata sandi salah. Periksa kembali dan coba lagi.',
          );
        case 'invalid-email':
          throw const AuthException(
            'Periksa penulisan email, misalnya nama@email.com.',
          );
        case 'user-disabled':
          throw const AuthException(
            'Akun ini telah dinonaktifkan. Hubungi dukungan.',
          );
        case 'too-many-requests':
          throw const AuthException(
            'Terlalu banyak percobaan. Coba lagi nanti.',
          );
        default:
          throw const AuthException(
            'Terjadi kesalahan. Periksa koneksi internet dan coba lagi.',
          );
      }
    }
  }

  /// Creates a new account with [email] and [password].
  ///
  /// Throws [AuthException] with an Indonesian message on failure.
  Future<void> createUserWithEmailAndPassword(
    String email,
    String password,
  ) async {
    // Simpan niat daftar sebelum Auth berpindah layar agar setup dapat dilanjutkan.
    final key = _setupKey(email);
    final alreadyPending = await _setupStorage.read(key: key) == 'pending';
    await _setupStorage.write(key: key, value: 'pending');
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      try {
        await awaitServerAck(
          FirebaseFirestore.instance
              .collection('users')
              .doc(credential.user!.uid)
              .set({'firstMotorSetupPending': true}, SetOptions(merge: true)),
        );
      } on FirebaseException {
        // Penanda di HP tetap tersedia jika penulisan ke server tertunda.
      }
    } on FirebaseAuthException catch (e) {
      if (!alreadyPending) await _setupStorage.delete(key: key);
      switch (e.code) {
        case 'email-already-in-use':
          throw const AuthException(
            'Email ini sudah terdaftar. Silakan masuk atau gunakan email lain.',
          );
        case 'weak-password':
          throw const AuthException(
            'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.',
          );
        case 'invalid-email':
          throw const AuthException(
            'Periksa penulisan email, misalnya nama@email.com.',
          );
        default:
          throw const AuthException(
            'Terjadi kesalahan. Periksa koneksi internet dan coba lagi.',
          );
      }
    }
  }

  /// Signs the current user out.
  Future<void> signOut() => _auth.signOut();
}
