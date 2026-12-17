import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/models/user_profile_model.dart';
import '../../profile/viewmodels/profile_providers.dart';
import '../repositories/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(),
);

/// Daftar pengguna untuk admin. Kosong bila akun bukan admin.
final adminUsersProvider = StreamProvider<List<UserProfile>>((ref) {
  final isAdmin = ref.watch(isAdminProvider).asData?.value ?? false;
  if (!isAdmin) return Stream.value(const []);
  return ref.watch(adminRepositoryProvider).watchUsers();
});

/// Kata kunci pencarian di halaman Kelola Pengguna.
class AdminSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final adminSearchProvider = NotifierProvider<AdminSearchNotifier, String>(
  AdminSearchNotifier.new,
);

/// Daftar pengguna setelah disaring nama/email.
final filteredAdminUsersProvider = Provider<AsyncValue<List<UserProfile>>>((
  ref,
) {
  final query = ref.watch(adminSearchProvider).trim().toLowerCase();
  return ref
      .watch(adminUsersProvider)
      .whenData(
        (users) => query.isEmpty
            ? users
            : users
                  .where(
                    (u) =>
                        u.email.toLowerCase().contains(query) ||
                        u.displayName.toLowerCase().contains(query),
                  )
                  .toList(),
      );
});
