import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../../core/save_status.dart';
import '../../../core/service_calculator.dart';
import '../../service/models/service_record_model.dart';
import '../../../core/validators.dart';
import '../../../core/vehicle_components.dart';
import '../../../core/vehicle_usage.dart';
import '../models/vehicle_component_model.dart';
import '../models/vehicle_model.dart';

class VehicleException implements Exception {
  const VehicleException(this.message);
  final String message;

  @override
  String toString() => message;
}

class VehicleRepository {
  VehicleRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String _getRequiredUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const VehicleException('Pengguna belum masuk. Silakan masuk terlebih dahulu.');
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _vehiclesRef([String? uid]) {
    final currentUid = uid ?? _getRequiredUid();
    return _firestore.collection('users').doc(currentUid).collection('vehicles');
  }

  CollectionReference<Map<String, dynamic>> _componentsRef(String vehicleId, [String? uid]) {
    return _vehiclesRef(uid).doc(vehicleId).collection('components');
  }

  /// Menambahkan motor baru beserta 3 komponen default otomatis (SPEC F2 & SPEC 2.1)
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
    try {
      final uid = _getRequiredUid();
      final vehiclesCol = _vehiclesRef(uid);
      final newVehicleDoc = vehiclesCol.doc();
      final vehicleId = newVehicleDoc.id;

      final now = DateTime.now();
      final finalName = (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : '$brand $model'.trim();

      final vehicle = Vehicle(
        id: vehicleId,
        name: finalName,
        brand: brand.trim(),
        model: model.trim(),
        plate: plate?.trim(),
        currentKm: currentKm < 0 ? 0 : currentKm,
        usage: usage,
        createdAt: now,
      );

      final batch = _firestore.batch();
      // 1. Simpan dokumen kendaraan
      batch.set(newVehicleDoc, vehicle.toMap());
      if (firstMotor) {
        batch.set(vehiclesCol.parent!, {'firstMotorSetupPending': false}, SetOptions(merge: true));
      }

      // 2. Buat otomatis 3 komponen default
      final defaultComponents = createDefaultComponents(vehicle.currentKm, initialServiceKms: initialServiceKms);
      final componentsCol = _componentsRef(vehicleId, uid);

      for (final comp in defaultComponents) {
        final interval = customIntervals?[comp.type] ?? comp.intervalKm;
        final compDoc = componentsCol.doc(comp.type);
        batch.set(compDoc, {
          ...comp.toMap(),
          'intervalKm': interval,
        });
      }

      // 3. Simpan log odometer awal saat pendaftaran motor
      final initialOdoDoc = _vehiclesRef(uid).doc(vehicleId).collection('odometerLogs').doc();
      batch.set(initialOdoDoc, {
        'km': vehicle.currentKm,
        'date': Timestamp.fromDate(now),
      });

      final status = await awaitServerAck(batch.commit());
      return (value: vehicleId, status: status);
    } on FirebaseException catch (e) {
      debugPrint('Gagal menambahkan motor: $e');
      throw const VehicleException(
        'Motor belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    } catch (e) {
      if (e is VehicleException) rethrow;
      debugPrint('Gagal menambahkan motor: $e');
      throw const VehicleException(
        'Motor belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }

  /// Memperbarui informasi motor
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
    try {
      final uid = _getRequiredUid();
      final vehicleDoc = _vehiclesRef(uid).doc(vehicleId);

      final finalName = (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : '$brand $model'.trim();

      final dataToUpdate = <String, dynamic>{
        'brand': brand.trim(),
        'model': model.trim(),
        if (usage != null) 'usage': usage.toMap(),
        'name': finalName,
        'plate': plate != null && plate.trim().isNotEmpty ? plate.trim() : FieldValue.delete(),
      };

      final batch = _firestore.batch();
      if (currentKm != null || initialServiceKms.isNotEmpty) {
        final snapshot = await vehicleDoc.get();
        final lastKm = snapshot.data()?['currentKm'];
        if (lastKm is! int) throw const VehicleException('KM terakhir belum bisa dimuat.');
        final totalKm = currentKm ?? lastKm;
        final error = validateOdometerInput(totalKm.toString(), lastKm);
        if (error != null) throw VehicleException(error);
        if (currentKm != null && currentKm != lastKm) {
          dataToUpdate['currentKm'] = currentKm;
          batch.set(vehicleDoc.collection('odometerLogs').doc(), {
            'km': currentKm,
            'date': Timestamp.now(),
          });
        }
        if (initialServiceKms.isNotEmpty) {
          await _updateInitialHistory(batch, vehicleDoc, initialServiceKms, totalKm);
        }
      }

      batch.update(vehicleDoc, dataToUpdate);
      if (customIntervals != null) {
        for (final entry in customIntervals.entries) {
          if (entry.value <= 0) {
            throw const VehicleException('Jarak penggantian harus lebih dari 0 km.');
          }
          batch.set(vehicleDoc.collection('components').doc(entry.key), {
            'type': entry.key,
            'intervalKm': entry.value,
          }, SetOptions(merge: true));
        }
      }
      return await awaitServerAck(batch.commit());
    } on FirebaseException catch (e) {
      debugPrint('Gagal memperbarui data motor: $e');
      throw const VehicleException(
        'Perubahan motor belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    } catch (e) {
      if (e is VehicleException) rethrow;
      debugPrint('Gagal memperbarui data motor: $e');
      throw const VehicleException(
        'Perubahan motor belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }

  /// Nilai awal boleh dikoreksi tanpa menimpa catatan penggantian yang disimpan servis.
  Future<void> _updateInitialHistory(WriteBatch batch, DocumentReference<Map<String, dynamic>> vehicle,
      Map<String, int?> changes, int currentKm) async {
    final components = await vehicle.collection('components').get();
    List<ServiceRecordSummary>? legacyRecords;
    for (final change in changes.entries) {
      final km = change.value;
      if (!ComponentType.values.contains(change.key) || (km != null && (km < 0 || km > currentKm))) {
        throw const VehicleException('KM penggantian harus antara 0 dan KM total motor.');
      }
      final component = components.docs.where((d) => d.id == change.key).firstOrNull;
      final update = <String, Object?>{'baselineKm': km};
      if (component != null && !component.data().containsKey('recordedServiceKm')) {
        // Dokumen lama menyatukan KM awal dan KM dari servis sungguhan.
        // Periksa seluruh riwayat sebelum mengganti nilai awalnya.
        try {
          legacyRecords ??= (await vehicle.collection('serviceRecords').get(const GetOptions(source: Source.server)))
              .docs.map((doc) => ServiceRecord.fromFirestore(doc, fallbackVehicleId: vehicle.id).toSummary()).toList();
        } on FirebaseException catch (e) {
          if (e.code != 'unavailable') rethrow;
          throw const VehicleException('Sambungkan internet untuk memeriksa riwayat motor lama sebelum mengubah KM penggantian awal.');
        }
        update['lastServiceKm'] = ServiceCalculator.calculateComponentLastServiceKmAfterDelete(
          componentType: change.key, baselineKm: null, remainingRecords: legacyRecords,
        );
      }
      batch.set(vehicle.collection('components').doc(change.key), update, SetOptions(merge: true));
    }
  }

  /// Mengubah interval komponen tertentu per motor.
  Future<SaveStatus> updateComponentInterval({
    required String vehicleId,
    required String componentType,
    required int intervalKm,
  }) async {
    try {
      if (intervalKm <= 0) {
        throw const VehicleException(
          'Jarak penggantian harus lebih dari 0 km.',
        );
      }
      final uid = _getRequiredUid();
      final compDoc = _componentsRef(vehicleId, uid).doc(componentType);

      final status = await awaitServerAck(compDoc.set({
        'type': componentType,
        'intervalKm': intervalKm,
      }, SetOptions(merge: true)));
      return status;
    } on FirebaseException catch (e) {
      debugPrint('Gagal memperbarui jarak penggantian komponen: $e');
      throw const VehicleException(
        'Jadwal penggantian belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    } catch (e) {
      if (e is VehicleException) rethrow;
      debugPrint('Gagal memperbarui jarak penggantian komponen: $e');
      throw const VehicleException(
        'Jadwal penggantian belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }

  /// Menghapus motor beserta seluruh subkoleksinya sesuai SPEC bagian 4
  Future<SaveStatus> deleteVehicle(String vehicleId) async {
    try {
      final uid = _getRequiredUid();
      final vehicleDoc = _vehiclesRef(uid).doc(vehicleId);

      // Hapus dokumen di subkoleksi components
      final componentsSnap = await _componentsRef(vehicleId, uid).get();
      // Hapus dokumen di subkoleksi odometerLogs
      final odometerSnap = await vehicleDoc.collection('odometerLogs').get();
      // Hapus dokumen di subkoleksi serviceRecords
      final serviceSnap = await vehicleDoc.collection('serviceRecords').get();

      final batch = _firestore.batch();
      for (final doc in componentsSnap.docs) {
        batch.delete(doc.reference);
      }
      for (final doc in odometerSnap.docs) {
        batch.delete(doc.reference);
      }
      for (final doc in serviceSnap.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(vehicleDoc);

      final status = await awaitServerAck(batch.commit());
      return status;
    } on FirebaseException catch (e) {
      debugPrint('Gagal menghapus motor: $e');
      throw const VehicleException(
        'Motor belum berhasil dihapus. Periksa koneksi internet, lalu coba lagi.',
      );
    } catch (e) {
      if (e is VehicleException) rethrow;
      debugPrint('Gagal menghapus motor: $e');
      throw const VehicleException(
        'Motor belum berhasil dihapus. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }

  /// Stream daftar motor milik pengguna yang login saat ini
  Stream<List<Vehicle>> watchVehicles() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return Stream.value([]);
    }

    return _vehiclesRef(uid)
        .orderBy('createdAt', descending: false)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      return snapshot.docs.map((doc) => Vehicle.fromFirestore(doc)).toList();
    });
  }

  /// Stream daftar komponen untuk motor tertentu
  Stream<List<VehicleComponent>> watchComponents(String vehicleId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return Stream.value([]);
    }

    return _componentsRef(vehicleId, uid)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => VehicleComponent.fromFirestore(doc))
          .toList();
    });
  }

  /// Mengambil data satu motor
  Future<Vehicle?> getVehicle(String vehicleId) async {
    try {
      final uid = _getRequiredUid();
      final doc = await _vehiclesRef(uid).doc(vehicleId).get();
      if (!doc.exists) return null;
      return Vehicle.fromFirestore(doc);
    } catch (_) {
      return null;
    }
  }

  /// Mengambil seluruh komponen untuk suatu motor
  Future<List<VehicleComponent>> getComponents(String vehicleId) async {
    try {
      final uid = _getRequiredUid();
      final snap = await _componentsRef(vehicleId, uid).get();
      return snap.docs
          .map((doc) => VehicleComponent.fromFirestore(doc))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Menandai bahwa notifikasi zona merah untuk komponen ini sudah ditampilkan
  /// pada [km]. Disimpan di Firestore agar tidak muncul lagi setelah aplikasi
  /// ditutup (SPEC F6: sekali per komponen sampai di-reset).
  Future<void> markRedZoneNotified({
    required String vehicleId,
    required String componentType,
    required int km,
  }) async {
    try {
      final uid = _getRequiredUid();
      await awaitServerAck(_componentsRef(vehicleId, uid).doc(componentType).set(
        {'lastRedNotifiedKm': km},
        SetOptions(merge: true),
      ));
    } on FirebaseException catch (e) {
      debugPrint('Gagal menyimpan status pengingat servis: $e');
      throw const VehicleException(
        'Pengingat servis belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
      );
    }
  }
}
