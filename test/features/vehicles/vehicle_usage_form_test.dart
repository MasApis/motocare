import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:motocare/core/save_status.dart';
import 'package:motocare/core/vehicle_usage.dart';
import 'package:motocare/features/auth/repositories/auth_repository.dart';
import 'package:motocare/features/auth/viewmodels/auth_providers.dart';
import 'package:motocare/features/dashboard/views/dashboard_screen.dart';
import 'package:motocare/features/vehicles/services/vehicle_setup_drafts.dart';
import 'package:motocare/main.dart';
import 'package:motocare/features/notifications/viewmodels/notification_providers.dart';
import 'package:motocare/features/vehicles/models/vehicle_component_model.dart';
import 'package:motocare/features/vehicles/models/vehicle_model.dart';
import 'package:motocare/features/vehicles/repositories/vehicle_repository.dart';
import 'package:motocare/features/vehicles/viewmodels/vehicle_providers.dart';
import 'package:motocare/features/vehicles/views/vehicle_form_screen.dart';

class _Vehicles extends Fake implements VehicleRepository {
  void Function()? onFirstSaved;
  Vehicle? saved;
  int? editedKm;
  Map<String, int?> initialKms = {};
  bool firstMotorSaved = false;

  @override
  Future<Vehicle?> getVehicle(String vehicleId) async => saved;

  @override
  Stream<List<VehicleComponent>> watchComponents(String vehicleId) =>
      Stream.value(
        initialKms.entries
            .map(
              (e) => VehicleComponent(
                type: e.key,
                intervalKm: 2000,
                lastServiceKm: e.value,
                baselineKm: e.value,
              ),
            )
            .toList(),
      );

  @override
  Future<SaveResult<String>> addVehicle({
    required String brand,
    required String model,
    required int currentKm,
    String? name,
    String? plate,
    VehicleUsage usage = const VehicleUsage(),
    Map<String, int>? customIntervals,
    Map<String, int?> initialServiceKms = const {},
    bool firstMotor = false,
  }) async {
    initialKms = Map.of(initialServiceKms);
    firstMotorSaved = firstMotor;
    saved = Vehicle(
      id: 'motor',
      name: name ?? '',
      brand: brand,
      model: model,
      currentKm: currentKm,
      createdAt: DateTime(2026),
      usage: VehicleUsage.fromMap(usage.toMap()),
    );
    if (firstMotor) onFirstSaved?.call();
    return (value: 'motor', status: SaveStatus.synced);
  }

  @override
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
    initialKms.addAll(initialServiceKms);
    editedKm = currentKm;
    saved = saved!.copyWith(usage: usage, currentKm: currentKm);
    return SaveStatus.synced;
  }
}

class _Scheduler extends Fake implements NotificationScheduler {
  final refreshed = <String>[];
  @override
  Future<void> refreshForVehicle(String vehicleId, {bool forceEnabled = false}) async =>
      refreshed.add(vehicleId);
  @override
  Future<void> syncSelectedVehicleNotifications() async {}
}

class _Drafts extends Fake implements VehicleSetupDrafts {
  final data = <String, Map<String, Object?>>{};
  @override
  Future<Map<String, Object?>> read(String uid) async => data[uid] ?? {};
  @override
  Future<void> write(String uid, Map<String, Object?> draft) async {
    data[uid] = draft;
  }

  @override
  Future<void> clear(String uid) async {
    data.remove(uid);
  }
}

class _User extends Fake implements User {
  @override
  String get uid => 'pemilik-uji';
}

class _Registration extends Fake implements AuthRepository {
  final auth = StreamController<User?>.broadcast();
  final setup = StreamController<bool>.broadcast();
  User? signedIn;
  bool pending = false;
  int registrations = 0;
  @override
  Stream<User?> authStateChanges() async* {
    yield signedIn;
    yield* auth.stream;
  }

  @override
  Stream<bool> watchFirstMotorSetup(User user) async* {
    yield pending;
    yield* setup.stream;
  }

  @override
  Future<void> createUserWithEmailAndPassword(
    String email,
    String password,
  ) async {
    registrations++;
    pending = true;
    signedIn = _User();
    auth.add(signedIn);
  }
}

void main() {
  testWidgets(
    'Daftar membuka setup, memulihkan draf setelah dibuka ulang, lalu masuk Beranda',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final account = _Registration();
      final drafts = _Drafts();
      final vehicles = _Vehicles()
        ..onFirstSaved = () {
          account.pending = false;
          account.setup.add(false);
        };
      addTearDown(account.auth.close);
      addTearDown(account.setup.close);
      Widget app() => ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(account),
          vehicleRepositoryProvider.overrideWithValue(vehicles),
          vehicleSetupDraftsProvider.overrideWithValue(drafts),
          notificationSchedulerProvider.overrideWithValue(_Scheduler()),
          vehiclesStreamProvider.overrideWith((_) => Stream.value([])),
        ],
        child: const MotoCareApp(),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daftar Akun'));
      await tester.pumpAndSettle();
      expect(find.text('Langkah 1 dari 3 · Buat akun'), findsOneWidget);
      for (final (i, value) in [
        'contoh@example.test',
        'motor12345',
        'motor12345',
      ].indexed) {
        await tester.enterText(find.byType(TextFormField).at(i), value);
      }
      final register = find.text('Daftar & lanjut ke motor');
      await tester.ensureVisible(register);
      await tester.tap(register);
      await tester.pumpAndSettle();
      expect(find.text('Langkah 2 dari 3'), findsOneWidget);
      final km = find.widgetWithText(TextField, 'Misal: 14280');
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(km, 250, scrollable: scroll);
      await tester.enterText(km, '11500');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final next = find.text('Lanjut ke perawatan');
      await tester.scrollUntilVisible(next, 250, scrollable: scroll);
      await Scrollable.ensureVisible(tester.element(next), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('Langkah 3 dari 3'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Langkah 3 dari 3'), findsOneWidget);
      expect(find.text('11.500 km pada panel motor'), findsOneWidget);
      final save = find.text('Simpan & Pantau Motor');
      await tester.scrollUntilVisible(save, 250, scrollable: scroll);
      await Scrollable.ensureVisible(tester.element(save), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(account.registrations, 1);
      expect(vehicles.firstMotorSaved, isTrue);
      expect(vehicles.saved!.currentKm, 11500);
      expect(drafts.data, isEmpty);
    },
  );

  testWidgets(
    'tambah, validasi, buka ulang dan kosongkan perkiraan tanpa mengubah KM total',
    (tester) async {
      final vehicles = _Vehicles();
      final scheduler = _Scheduler();
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Scaffold()),
          GoRoute(path: '/add', builder: (_, _) => const VehicleFormScreen()),
          GoRoute(
            path: '/edit',
            builder: (_, _) => const VehicleFormScreen(vehicleId: 'motor'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vehicleRepositoryProvider.overrideWithValue(vehicles),
            notificationSchedulerProvider.overrideWithValue(scheduler),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      unawaited(router.push<void>('/add'));
      await tester.pumpAndSettle();

      Future<void> reveal(Finder finder) async {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          finder,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
      }

      final km = find.widgetWithText(TextField, 'Misal: 14280');
      await reveal(km);
      await tester.enterText(km, '10000');
      await reveal(find.text('Ojek'));
      await tester.tap(find.text('Ojek'));
      await reveal(find.text('Per bulan'));
      await tester.tap(find.text('Per bulan'));
      await tester.pumpAndSettle();
      final estimate = find.widgetWithText(TextField, 'Contoh: 600');
      await reveal(estimate);
      await tester.enterText(estimate, '-3');
      final next = find.text('Lanjut ke perawatan');
      await reveal(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(vehicles.saved, isNull);
      expect(find.textContaining('Isi perkiraan jarak'), findsWidgets);
      await tester.drag(find.byType(ListView), const Offset(0, 650));
      await tester.pumpAndSettle();
      await reveal(estimate);
      await tester.enterText(estimate, '750');
      await reveal(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Isi KM').first);
      await tester.pumpAndSettle();
      final oil = find.descendant(
        of: find.byKey(const ValueKey('baseline-engine_oil')),
        matching: find.byType(TextField),
      );
      await tester.enterText(oil, '12000');
      final save = find.text('Simpan & Pantau Motor');
      await reveal(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(vehicles.saved, isNull);
      expect(find.textContaining('Isi KM penggantian Oli Mesin'), findsWidgets);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await reveal(estimate);
      expect(tester.widget<TextField>(estimate).controller!.text, '750');
      await reveal(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      await reveal(oil);
      await tester.enterText(oil, '8500');
      await reveal(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(vehicles.saved!.currentKm, 10000);
      expect(vehicles.initialKms['engine_oil'], 8500);
      expect(vehicles.initialKms['v_belt'], isNull);
      expect(vehicles.saved!.usage.estimatedDailyKm, 25);

      unawaited(router.push<void>('/edit'));
      await tester.pumpAndSettle();
      await reveal(estimate);
      expect(tester.widget<TextField>(estimate).controller!.text, '750');
      expect(vehicles.saved!.usage.purpose, RidingPurpose.taxi);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Per bulan'))
            .selected,
        isTrue,
      );
      await tester.enterText(estimate, '');
      await reveal(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      await reveal(oil);
      expect(tester.widget<TextField>(oil).controller!.text, '8500');
      final update = find.text('Simpan Perubahan');
      await reveal(update);
      await tester.tap(update);
      await tester.pumpAndSettle();
      expect(vehicles.saved!.usage.distanceKm, isNull);
      expect(vehicles.saved!.usage.purpose, RidingPurpose.taxi);
      expect(vehicles.editedKm, isNull);
      expect(scheduler.refreshed, ['motor', 'motor']);
    },
  );
}
