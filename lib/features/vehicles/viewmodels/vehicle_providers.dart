import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/save_status.dart';
import '../../../core/vehicle_usage.dart';
import '../../auth/viewmodels/auth_providers.dart';
import '../../notifications/viewmodels/notification_providers.dart';
import '../models/vehicle_component_model.dart';
import '../models/vehicle_model.dart';
import '../repositories/vehicle_repository.dart';
import '../services/vehicle_setup_drafts.dart';

/// Provider instance VehicleRepository
final vehicleRepositoryProvider = Provider<VehicleRepository>((ref) {
  return VehicleRepository();
});

final vehicleSetupDraftsProvider = Provider<VehicleSetupDrafts>((ref) => VehicleSetupDrafts());

/// Stream seluruh kendaraan pengguna
final vehiclesStreamProvider = StreamProvider<List<Vehicle>>((ref) {
  final uid = ref.watch(authStateProvider).asData?.value?.uid;
  if (uid == null) return Stream.value([]);
  final repository = ref.watch(vehicleRepositoryProvider);
  return repository.watchVehicles();
});

/// Notifier untuk menyimpan ID kendaraan yang dipilih di carousel / dashboard
class SelectedVehicleIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? vehicleId) {
    state = vehicleId;
  }
}

final selectedVehicleIdProvider =
    NotifierProvider<SelectedVehicleIdNotifier, String?>(
  SelectedVehicleIdNotifier.new,
);

/// Kendaraan aktif yang terpilih
final selectedVehicleProvider = Provider<Vehicle?>((ref) {
  final vehiclesAsync = ref.watch(vehiclesStreamProvider);
  final selectedId = ref.watch(selectedVehicleIdProvider);

  return vehiclesAsync.when(
    data: (vehicles) {
      if (vehicles.isEmpty) return null;
      if (selectedId == null) return vehicles.first;
      return vehicles.firstWhere(
        (v) => v.id == selectedId,
        orElse: () => vehicles.first,
      );
    },
    loading: () => null,
    error: (_, _) => null,
  );
});

/// Stream komponen untuk kendaraan tertentu
final vehicleComponentsStreamProvider =
    StreamProvider.family<List<VehicleComponent>, String>((ref, vehicleId) {
  final repository = ref.watch(vehicleRepositoryProvider);
  return repository.watchComponents(vehicleId);
});

/// Stream komponen untuk kendaraan aktif
final selectedVehicleComponentsProvider =
    StreamProvider<List<VehicleComponent>>((ref) {
  final selectedVehicle = ref.watch(selectedVehicleProvider);
  if (selectedVehicle == null) {
    return Stream.value([]);
  }
  final repository = ref.watch(vehicleRepositoryProvider);
  return repository.watchComponents(selectedVehicle.id);
});

/// Controller untuk mengeksekusi aksi penambahan, perubahan, dan penghapusan motor
class VehicleController {
  VehicleController(this._ref);

  final Ref _ref;

  VehicleRepository get _repository => _ref.read(vehicleRepositoryProvider);

  Future<SaveResult<String>> addVehicle({
    required String brand,
    required String model,
    String? name,
    String? plate,
    required int currentKm,
    VehicleUsage usage = const VehicleUsage(),
    Map<String, int>? customIntervals,
    Map<String, int?> initialServiceKms = const {},
    bool firstMotor = false,
  }) async {
    final result = await _repository.addVehicle(
      brand: brand,
      model: model,
      name: name,
      plate: plate,
      currentKm: currentKm,
      usage: usage,
      firstMotor: firstMotor,
      initialServiceKms: initialServiceKms,
      customIntervals: customIntervals,
    );
    unawaited(_ref.read(notificationSchedulerProvider).refreshForVehicle(result.value));
    return result;
  }

  Future<SaveStatus> updateVehicle({
    required String vehicleId,
    required String brand,
    required String model,
    String? name,
    String? plate,
    int? currentKm,
    VehicleUsage? usage,
    Map<String, int>? customIntervals,
    Map<String, int?> initialServiceKms = const {},
  }) async {
    final status = await _repository.updateVehicle(
      vehicleId: vehicleId,
      brand: brand,
      model: model,
      name: name,
      plate: plate,
      currentKm: currentKm,
      usage: usage,
      initialServiceKms: initialServiceKms,
      customIntervals: customIntervals,
    );
    unawaited(_ref.read(notificationSchedulerProvider).refreshForVehicle(vehicleId));
    return status;
  }

  Future<SaveStatus> deleteVehicle(String vehicleId) async {
    final status = await _repository.deleteVehicle(vehicleId);
    try {
      await _ref.read(notificationSchedulerProvider).cancelForVehicle(vehicleId);
    } catch (_) {}
    return status;
  }

  Future<SaveStatus> updateComponentInterval({
    required String vehicleId,
    required String componentType,
    required int intervalKm,
  }) async {
    return _repository.updateComponentInterval(
      vehicleId: vehicleId,
      componentType: componentType,
      intervalKm: intervalKm,
    );
  }
}

final vehicleControllerProvider = Provider<VehicleController>((ref) {
  return VehicleController(ref);
});
