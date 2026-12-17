import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/features/dashboard/views/dashboard_screen.dart';
import 'package:motocare/features/notifications/viewmodels/notification_providers.dart';
import 'package:motocare/features/odometer/viewmodels/odometer_providers.dart';
import 'package:motocare/features/profile/models/user_profile_model.dart';
import 'package:motocare/features/profile/viewmodels/profile_providers.dart';
import 'package:motocare/features/vehicles/models/vehicle_model.dart';
import 'package:motocare/features/vehicles/viewmodels/vehicle_providers.dart';

const _me = UserProfile(uid: 'u1', email: 'budi@uji.test', displayName: 'Budi');

final _vehicle = Vehicle(
  id: 'v1',
  name: 'Honda Vario 160',
  brand: 'Honda',
  model: 'Vario 160',
  currentKm: 1000,
  createdAt: DateTime(2026, 1, 1),
);

class _FakeScheduler extends Fake implements NotificationScheduler {
  @override
  Future<void> syncSelectedVehicleNotifications() async {}
}

class _FakePermissionNotifier extends NotificationPermissionNotifier {
  @override
  AsyncValue<bool> build() => const AsyncValue.data(true);

  @override
  Future<bool> requestPermission() async => true;
}

Widget _app({
  required List<Vehicle> vehicles,
  Stream<UserProfile?>? profileStream,
}) {
  return ProviderScope(
    overrides: [
      currentProfileProvider.overrideWith(
        (ref) => profileStream ?? Stream.value(_me),
      ),
      vehiclesStreamProvider.overrideWith((ref) => Stream.value(vehicles)),
      notificationPermissionProvider.overrideWith(
        _FakePermissionNotifier.new,
      ),
      notificationSchedulerProvider.overrideWithValue(_FakeScheduler()),
      odometerLogsStreamProvider(
        _vehicle.id,
      ).overrideWith((ref) => Stream.value([])),
      vehicleComponentsStreamProvider(
        _vehicle.id,
      ).overrideWith((ref) => Stream.value([])),
    ],
    child: const MaterialApp(home: DashboardScreen()),
  );
}

void main() {
  group('Sapaan Beranda (F2)', () {
    testWidgets('menampilkan sapaan dan avatar inisial saat belum ada motor', (
      tester,
    ) async {
      await tester.pumpWidget(_app(vehicles: []));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Budi'), findsOneWidget);
      expect(find.byType(CircleAvatar), findsOneWidget);
      expect(find.text('Belum Ada Motor Terdaftar'), findsOneWidget);
    });

    testWidgets('menampilkan sapaan saat sudah ada motor', (tester) async {
      await tester.pumpWidget(_app(vehicles: [_vehicle]));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Budi'), findsOneWidget);
      expect(find.text('Kendaraan Anda (1)'), findsOneWidget);
    });

    testWidgets('tidak menampilkan sapaan saat profil belum termuat', (
      tester,
    ) async {
      final controller = StreamController<UserProfile?>();
      addTearDown(controller.close);

      await tester.pumpWidget(
        _app(vehicles: [], profileStream: controller.stream),
      );
      await tester.pump();

      expect(find.textContaining('Halo,'), findsNothing);
      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.byTooltip('Pengaturan & Opsi Motor'), findsOneWidget);
    });
  });
}
