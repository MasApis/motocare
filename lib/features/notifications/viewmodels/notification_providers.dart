import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/odometer_calculator.dart';
import '../../../core/red_zone_calculator.dart';
import '../../odometer/viewmodels/odometer_providers.dart';
import '../../profile/viewmodels/profile_providers.dart';
import '../../vehicles/models/vehicle_component_model.dart';
import '../../vehicles/models/vehicle_model.dart';
import '../../vehicles/viewmodels/vehicle_providers.dart';
import '../services/notification_service.dart';

/// Provider singleton NotificationService
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// State status izin notifikasi (true: diizinkan, false: belum/ditolak)
class NotificationPermissionNotifier extends Notifier<AsyncValue<bool>> {
  @override
  AsyncValue<bool> build() {
    _checkPermission();
    return const AsyncValue.loading();
  }

  Future<void> _checkPermission() async {
    final service = ref.read(notificationServiceProvider);
    try {
      final granted = await service.isPermissionGranted();
      state = AsyncValue.data(granted);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Meminta izin notifikasi ke sistem
  Future<bool> requestPermission() async {
    final service = ref.read(notificationServiceProvider);
    try {
      final granted = await service.requestPermission();
      state = AsyncValue.data(granted);
      return granted;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final notificationPermissionProvider =
    NotifierProvider<NotificationPermissionNotifier, AsyncValue<bool>>(
  NotificationPermissionNotifier.new,
);

/// Manager penjadwalan dan sinkronisasi notifikasi F6
class NotificationScheduler {
  NotificationScheduler(this._ref);

  final Ref _ref;

  NotificationService get _service => _ref.read(notificationServiceProvider);

  /// Menjadwalkan ulang notifikasi untuk seluruh komponen pada kendaraan tertentu
  Future<void> syncNotificationsForVehicle({
    required Vehicle vehicle,
    required List<VehicleComponent> components,
    required double dailyAverageKm,
  }) async {
    // Pastikan service terinisialisasi
    await _service.initialize();

    for (final comp in components) {
      final serviceKm = comp.lastServiceKm;
      if (serviceKm == null) {
        await _service.cancelNotification(vehicle.id, comp.type);
        continue;
      }
      final isRed = calculateKmToRedZone(
        intervalKm: comp.intervalKm,
        currentKm: vehicle.currentKm,
        lastServiceKm: serviceKm,
      ) <= 0;

      if (isRed) {
        // Tampilkan langsung sekali per komponen sampai di-reset (servis dicatat).
        // Penanda disimpan di Firestore, jadi tidak muncul lagi setelah app ditutup.
        if (comp.lastRedNotifiedKm != vehicle.currentKm) {
          await _service.showImmediateRedZoneNotification(
            vehicleId: vehicle.id,
            vehicleName: vehicle.displayName,
            componentType: comp.type,
          );
          await _ref.read(vehicleRepositoryProvider).markRedZoneNotified(
                vehicleId: vehicle.id,
                componentType: comp.type,
                km: vehicle.currentKm,
              );
        }
      } else {
        // Jika belum merah, hitung tanggal masuk zona merah
        final redZoneDate = upcomingRedZoneDate(
          intervalKm: comp.intervalKm,
          currentKm: vehicle.currentKm,
          lastServiceKm: serviceKm,
          dailyAverageKm: dailyAverageKm,
        );
        if (redZoneDate == null) {
          await _service.cancelNotification(vehicle.id, comp.type);
          continue;
        }

        await _service.scheduleRedZoneNotification(
          vehicleId: vehicle.id,
          vehicleName: vehicle.displayName,
          componentType: comp.type,
          redZoneDate: redZoneDate,
        );
      }
    }
  }

  /// Menjadwalkan ulang untuk kendaraan aktif yang sedang dimuat
  Future<void> syncSelectedVehicleNotifications() async {
    final vehicle = _ref.read(selectedVehicleProvider);
    if (vehicle != null) await refreshForVehicle(vehicle.id);
  }

  /// [forceEnabled] dipakai saat pengguna baru saja menyalakan pengingat,
  /// sebelum profil terbaru selesai dibaca.
  Future<void> refreshForVehicle(
    String vehicleId, {
    bool forceEnabled = false,
  }) async {
    try {
      // Pengingat dimatikan di Profil & Pengaturan (F9): batalkan saja.
      final profile = _ref.read(currentProfileProvider).asData?.value;
      if (!forceEnabled && profile != null && !profile.notificationsEnabled) {
        await cancelForVehicle(vehicleId);
        return;
      }
      final vehicles = _ref.read(vehicleRepositoryProvider);
      final odometers = _ref.read(odometerRepositoryProvider);
      final vehicle = await vehicles.getVehicle(vehicleId);
      if (vehicle == null) return;
      final components = await vehicles.getComponents(vehicleId);
      if (components.isEmpty) return;
      final logs = await odometers.getOdometerLogs(vehicleId);
      await syncNotificationsForVehicle(
        vehicle: vehicle,
        components: components,
        dailyAverageKm: calculateDailyAverageKm(
          logs.map((log) => log.toOdometerEntry()).toList(),
          estimatedDailyKm: vehicle.usage.estimatedDailyKm,
        ),
      );
    } catch (e) {
      debugPrint('Jadwal pengingat motor belum bisa diperbarui: $e');
    }
  }

  /// Membatalkan seluruh notifikasi untuk kendaraan tertentu (misal saat dihapus)
  Future<void> cancelForVehicle(String vehicleId) async {
    await _service.cancelAllForVehicle(vehicleId);
  }

  /// Mode Uji Coba Sementara (5 detik)
  Future<void> triggerTestNotification(String vehicleName) async {
    await _service.scheduleTestNotification(
      vehicleName: vehicleName,
      componentName: 'Oli Mesin',
      delaySeconds: 5,
    );
  }
}

final notificationSchedulerProvider = Provider<NotificationScheduler>((ref) {
  return NotificationScheduler(ref);
});
