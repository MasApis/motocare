import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/core/odometer_calculator.dart';
import 'package:motocare/core/vehicle_usage.dart';

void main() {
  test(
    'profil tersimpan dengan satuan asli dan perkiraan bulanan dibagi 30',
    () {
      const usage = VehicleUsage(
        purpose: RidingPurpose.taxi,
        distanceKm: 750,
        period: DistancePeriod.month,
      );
      final stored = VehicleUsage.fromMap(usage.toMap());
      expect(stored.purpose, RidingPurpose.taxi);
      expect(stored.period, DistancePeriod.month);
      expect(stored.distanceKm, 750);
      expect(stored.estimatedDailyKm, 25);
      expect(
        calculateDailyAverageKm([], estimatedDailyKm: stored.estimatedDailyKm),
        25,
      );
      expect(const VehicleUsage(distanceKm: 12).estimatedDailyKm, 12);
      expect(formatDailyAverageKm(1 / 30), 'Kurang dari 1 km per hari');
    },
  );

  test(
    'motor lama serta perkiraan kosong atau tidak valid memakai nilai awal',
    () {
      for (final raw in [
        null,
        <String, Object?>{},
        {'purpose': 'taxi'},
        {'distanceKm': -1, 'period': 'day'},
        {'distanceKm': 120, 'period': 'unknown'},
      ]) {
        final usage = VehicleUsage.fromMap(raw);
        expect(usage.estimatedDailyKm, isNull);
        expect(
          calculateDailyAverageKm([], estimatedDailyKm: usage.estimatedDailyKm),
          20,
        );
      }
    },
  );

  test('dua pembacaan bulanan asli mengalahkan perkiraan hingga pembacaan berikutnya', () {
    final entries = [
      OdometerEntry(km: 1000, date: DateTime(2026, 7, 1)),
      OdometerEntry(km: 1930, date: DateTime(2026, 8, 1)),
    ];
    final result = resolveDailyMileage(
      entries,
      referenceDate: DateTime(2026, 8, 20),
      estimatedDailyKm: 12,
    );
    expect(result.km, 30);
    expect(result.isEstimate, isFalse);
  });

  test(
    'dua hari belum cukup, tiga hari dengan KM tetap menghasilkan nol terukur',
    () {
      final first = OdometerEntry(km: 100, date: DateTime(2026, 8, 1));
      final now = DateTime(2026, 8, 4);
      expect(
        calculateDailyAverageKm(
          [first, OdometerEntry(km: 110, date: DateTime(2026, 8, 3))],
          referenceDate: now,
          estimatedDailyKm: 12,
        ),
        12,
      );
      expect(
        resolveDailyMileage(
          [first, OdometerEntry(km: 100, date: now)],
          referenceDate: now,
          estimatedDailyKm: 12,
        ),
        (km: 0.0, isEstimate: false),
      );
    },
  );
}
