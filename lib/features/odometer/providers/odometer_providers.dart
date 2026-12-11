import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/odometer_calculator.dart';
import '../../../core/save_status.dart';
import '../../notifications/providers/notification_providers.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import '../data/models/odometer_log_model.dart';
import '../data/odometer_repository.dart';

/// Provider instance OdometerRepository
final odometerRepositoryProvider = Provider<OdometerRepository>((ref) {
  return OdometerRepository();
});

/// Stream catatan log odometer untuk kendaraan tertentu
final odometerLogsStreamProvider =
    StreamProvider.family<List<OdometerLog>, String>((ref, vehicleId) {
  final repository = ref.watch(odometerRepositoryProvider);
  return repository.watchOdometerLogs(vehicleId);
});

/// Provider perhitungan rata-rata KM harian (± X km/hari) untuk kendaraan aktif
final selectedVehicleDailyAverageKmProvider = Provider<double?>((ref) {
  final vehicle = ref.watch(selectedVehicleProvider);
  if (vehicle == null) return null;
  final logs = ref.watch(odometerLogsStreamProvider(vehicle.id)).asData?.value;
  if (logs == null) return null;
  final entries = logs.map((l) => l.toOdometerEntry()).toList();
  return calculateDailyAverageKm(entries, estimatedDailyKm: vehicle.usage.estimatedDailyKm);
});

/// Controller untuk menangani input dan pembaruan angka odometer
class OdometerController {
  OdometerController(this._ref);

  final Ref _ref;

  OdometerRepository get _repository => _ref.read(odometerRepositoryProvider);

  /// Menyimpan log odometer baru dan memperbarui currentKm kendaraan
  /// serta memicu penjadwalan ulang notifikasi F6 sesuai docs/SPEC.md
  Future<SaveResult<String>> updateOdometer({
    required String vehicleId,
    required int km,
    required DateTime date,
  }) async {
    final result = await _repository.addOdometerLog(
      vehicleId: vehicleId,
      km: km,
      date: date,
    );

    await _ref.read(notificationSchedulerProvider).refreshForVehicle(vehicleId);

    return result;
  }
}

final odometerControllerProvider = Provider<OdometerController>((ref) {
  return OdometerController(ref);
});
