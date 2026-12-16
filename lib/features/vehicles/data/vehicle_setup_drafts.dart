import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Draf lokal per akun. Urutan tulis dijaga saat pengguna cepat berpindah langkah.
class VehicleSetupDrafts {
  final _storage = const FlutterSecureStorage();
  Future<void> _pending = Future.value();

  Future<Map<String, Object?>> read(String uid) async {
    await _pending;
    final raw = await _storage.read(key: 'first_motor_draft_$uid');
    if (raw == null) return {};
    final data = jsonDecode(raw);
    return data is Map<String, Object?> ? data : {};
  }

  Future<void> write(String uid, Map<String, Object?> data) => _queue(
    () =>
        _storage.write(key: 'first_motor_draft_$uid', value: jsonEncode(data)),
  );

  Future<void> clear(String uid) =>
      _queue(() => _storage.delete(key: 'first_motor_draft_$uid'));

  Future<void> _queue(Future<void> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.catchError((Object _) {});
    return next;
  }
}
