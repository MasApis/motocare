import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/viewmodels/auth_providers.dart';
import '../../notifications/viewmodels/notification_providers.dart';
import '../../vehicles/viewmodels/vehicle_providers.dart';
import '../models/user_profile_model.dart';
import '../repositories/profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(),
);

/// Profil pengguna yang sedang masuk (`null` saat belum masuk).
final currentProfileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(authStateProvider).asData?.value?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watchProfile(uid);
});

/// `true` jika akun yang masuk terdaftar di koleksi `admins`.
final isAdminProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(authStateProvider).asData?.value?.uid;
  if (uid == null) return Stream.value(false);
  return ref.watch(profileRepositoryProvider).watchIsAdmin(uid);
});

/// Dijalankan sekali per akun saat masuk untuk melengkapi dokumen profil.
final profileBootstrapProvider = FutureProvider.family<void, User>(
  (ref, user) => ref.read(profileRepositoryProvider).ensureProfile(user),
);

/// Aksi halaman profil & pengaturan (ViewModel F9).
class ProfileViewModel {
  ProfileViewModel(this._ref);

  final Ref _ref;

  ProfileRepository get _repo => _ref.read(profileRepositoryProvider);

  Future<void> updateDisplayName(String name) => _repo.updateDisplayName(name);

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _repo.changePassword(
    currentPassword: currentPassword,
    newPassword: newPassword,
  );

  Future<void> sendPasswordReset() => _repo.sendPasswordReset();

  /// Menyalakan/mematikan pengingat servis, lalu menyusun ulang jadwal di HP.
  Future<void> setNotificationsEnabled(bool enabled) async {
    await _repo.setNotificationsEnabled(enabled);
    final scheduler = _ref.read(notificationSchedulerProvider);
    final vehicles = _ref.read(vehiclesStreamProvider).asData?.value ?? [];
    for (final vehicle in vehicles) {
      if (enabled) {
        await scheduler.refreshForVehicle(vehicle.id, forceEnabled: true);
      } else {
        await scheduler.cancelForVehicle(vehicle.id);
      }
    }
  }

  Future<void> deleteAccount(String currentPassword) async {
    final vehicles = _ref.read(vehiclesStreamProvider).asData?.value ?? [];
    final scheduler = _ref.read(notificationSchedulerProvider);
    final vehicleRepo = _ref.read(vehicleRepositoryProvider);
    await _repo.deleteAccount(
      currentPassword: currentPassword,
      vehicleIds: vehicles.map((v) => v.id).toList(),
      deleteVehicle: (id) async {
        await scheduler.cancelForVehicle(id);
        await vehicleRepo.deleteVehicle(id);
      },
    );
  }

  Future<void> signOut() => _ref.read(authRepositoryProvider).signOut();
}

final profileViewModelProvider = Provider<ProfileViewModel>(
  ProfileViewModel.new,
);
