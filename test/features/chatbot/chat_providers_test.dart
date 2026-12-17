import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/core/chat_prompt_builder.dart';
import 'package:motocare/core/vehicle_components.dart';
import 'package:motocare/features/auth/viewmodels/auth_providers.dart';
import 'package:motocare/features/chatbot/repositories/chat_repository.dart';
import 'package:motocare/features/chatbot/models/chat_message_model.dart';
import 'package:motocare/features/chatbot/viewmodels/chat_providers.dart';
import 'package:motocare/features/vehicles/models/vehicle_component_model.dart';
import 'package:motocare/features/vehicles/models/vehicle_model.dart';
import 'package:motocare/features/vehicles/viewmodels/vehicle_providers.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChatRepository implements ChatRepository {
  int callCount = 0;
  Completer<String>? completer;
  ChatException? exception;
  String? lastVehicleName;
  String? lastBrand;
  String? lastModel;
  int? lastCurrentKm;
  List<ComponentContextSummary>? lastComponents;
  List<({String role, String text})>? lastHistory;

  @override
  Future<String> sendMessage({
    required String vehicleName,
    required String brand,
    required String model,
    required int currentKm,
    required List<ComponentContextSummary> components,
    required List<({String role, String text})> history,
    required String userMessage,
  }) {
    callCount++;
    lastVehicleName = vehicleName;
    lastBrand = brand;
    lastModel = model;
    lastCurrentKm = currentKm;
    lastComponents = components;
    lastHistory = history;
    if (exception != null) return Future.error(exception!);
    return completer?.future ?? Future.value('Jawaban AI');
  }
}

void main() {
  group('ChatNotifier', () {
    test('riwayat kosong saat pengguna keluar akun', () async {
      final authController = StreamController<User?>();
      addTearDown(authController.close);
      final repo = _FakeChatRepository();
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => authController.stream),
          chatRepositoryProvider.overrideWithValue(repo),
          selectedVehicleProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);

      final authSub = container.listen(authStateProvider, (_, _) {});
      addTearDown(authSub.close);

      authController.add(_FakeUser('uid-a'));
      await Future<void>.delayed(Duration.zero);

      await container
          .read(chatNotifierProvider.notifier)
          .sendMessage('Motor gredek');
      expect(container.read(chatNotifierProvider).messages, isNotEmpty);

      authController.add(null);
      await Future<void>.delayed(Duration.zero);

      expect(container.read(chatNotifierProvider).messages, isEmpty);
      expect(container.read(chatNotifierProvider).isLoading, isFalse);
    });

    test('mengabaikan kirim kedua saat masih menunggu jawaban', () async {
      final authController = StreamController<User?>();
      addTearDown(authController.close);
      final repo = _FakeChatRepository()..completer = Completer<String>();
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => authController.stream),
          chatRepositoryProvider.overrideWithValue(repo),
          selectedVehicleProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);

      final authSub = container.listen(authStateProvider, (_, _) {});
      addTearDown(authSub.close);

      authController.add(_FakeUser('uid-a'));
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(chatNotifierProvider.notifier);
      final first = notifier.sendMessage('Pertama');
      await Future<void>.delayed(Duration.zero);
      expect(container.read(chatNotifierProvider).isLoading, isTrue);

      final second = notifier.sendMessage('Kedua');
      await Future<void>.delayed(Duration.zero);

      expect(repo.callCount, 1);
      expect(
        container
            .read(chatNotifierProvider)
            .messages
            .where((m) => m.isUser)
            .map((m) => m.text),
        ['Pertama'],
      );

      repo.completer!.complete('Jawaban');
      await first;
      await second;
      expect(container.read(chatNotifierProvider).isLoading, isFalse);
    });

    test(
      'mengirim pesan sukses dan menulis peran user/assistant langsung',
      () async {
        final authController = StreamController<User?>();
        addTearDown(authController.close);
        final repo = _FakeChatRepository();
        final container = ProviderContainer(
          overrides: [
            authStateProvider.overrideWith((ref) => authController.stream),
            chatRepositoryProvider.overrideWithValue(repo),
            selectedVehicleProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        final authSub = container.listen(authStateProvider, (_, _) {});
        addTearDown(authSub.close);

        authController.add(_FakeUser('uid-a'));
        await Future<void>.delayed(Duration.zero);

        final notifier = container.read(chatNotifierProvider.notifier);
        await notifier.sendMessage('Pertama');

        final state = container.read(chatNotifierProvider);
        expect(state.messages, hasLength(2));
        expect(state.messages.first.isUser, isTrue);
        expect(state.messages.first.text, 'Pertama');
        expect(state.messages.last.isUser, isFalse);
        expect(state.messages.last.text, 'Jawaban AI');
        expect(state.messages.last.status, ChatMessageStatus.sent);
        expect(state.isLoading, isFalse);
        expect(repo.lastHistory, isEmpty);

        await notifier.sendMessage('Kedua');

        expect(repo.lastHistory!.map((m) => m.role).toList(), [
          'user',
          'assistant',
        ]);
        expect(repo.lastHistory!.map((m) => m.text).toList(), [
          'Pertama',
          'Jawaban AI',
        ]);
      },
    );

    test(
      'menampilkan pesan error ramah saat repository melempar ChatException',
      () async {
        final authController = StreamController<User?>();
        addTearDown(authController.close);
        final repo = _FakeChatRepository()
          ..exception = const ChatException(
            'Kuota gratis tercapai, coba lagi nanti.',
          );
        final container = ProviderContainer(
          overrides: [
            authStateProvider.overrideWith((ref) => authController.stream),
            chatRepositoryProvider.overrideWithValue(repo),
            selectedVehicleProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        final authSub = container.listen(authStateProvider, (_, _) {});
        addTearDown(authSub.close);

        authController.add(_FakeUser('uid-a'));
        await Future<void>.delayed(Duration.zero);

        await container
            .read(chatNotifierProvider.notifier)
            .sendMessage('Motor mati mendadak');

        final state = container.read(chatNotifierProvider);
        expect(state.isLoading, isFalse);
        expect(state.messages, hasLength(2));
        expect(state.messages.last.isUser, isFalse);
        expect(state.messages.last.status, ChatMessageStatus.error);
        expect(
          state.messages.last.text,
          'Kuota gratis tercapai, coba lagi nanti.',
        );
      },
    );

    test('hapus riwayat saat memuat membuang jawaban yang terlambat', () async {
      final authController = StreamController<User?>();
      addTearDown(authController.close);
      final repo = _FakeChatRepository()..completer = Completer<String>();
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => authController.stream),
          chatRepositoryProvider.overrideWithValue(repo),
          selectedVehicleProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);

      final authSub = container.listen(authStateProvider, (_, _) {});
      addTearDown(authSub.close);

      authController.add(_FakeUser('uid-a'));
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(chatNotifierProvider.notifier);
      final pending = notifier.sendMessage('Pertama');
      await Future<void>.delayed(Duration.zero);
      expect(container.read(chatNotifierProvider).isLoading, isTrue);

      notifier.clearHistory();
      expect(container.read(chatNotifierProvider).messages, isEmpty);
      expect(container.read(chatNotifierProvider).isLoading, isFalse);

      repo.completer!.complete('Jawaban terlambat');
      await pending;

      expect(container.read(chatNotifierProvider).messages, isEmpty);
      expect(container.read(chatNotifierProvider).isLoading, isFalse);
    });

    test('menunggu data komponen agar konteks motor tidak kosong', () async {
      final authController = StreamController<User?>();
      addTearDown(authController.close);
      final componentsController = StreamController<List<VehicleComponent>>();
      addTearDown(componentsController.close);
      final repo = _FakeChatRepository();
      final vehicle = Vehicle(
        id: 'v1',
        name: 'Vario Harian',
        brand: 'Honda',
        model: 'Vario 160',
        currentKm: 1200,
        createdAt: DateTime(2026, 1, 1),
      );
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => authController.stream),
          chatRepositoryProvider.overrideWithValue(repo),
          selectedVehicleProvider.overrideWithValue(vehicle),
          vehicleComponentsStreamProvider.overrideWith(
            (ref, id) => componentsController.stream,
          ),
        ],
      );
      addTearDown(container.dispose);

      final authSub = container.listen(authStateProvider, (_, _) {});
      addTearDown(authSub.close);

      authController.add(_FakeUser('uid-a'));
      await Future<void>.delayed(Duration.zero);

      final pending = container
          .read(chatNotifierProvider.notifier)
          .sendMessage('Motor gredek');
      await Future<void>.delayed(Duration.zero);
      expect(repo.callCount, 0);

      componentsController.add([
        const VehicleComponent(
          type: ComponentType.engineOil,
          intervalKm: 2000,
          lastServiceKm: 0,
          baselineKm: 0,
        ),
        const VehicleComponent(
          type: ComponentType.gearOil,
          intervalKm: 8000,
          lastServiceKm: 0,
          baselineKm: 0,
        ),
        const VehicleComponent(
          type: ComponentType.vBelt,
          intervalKm: 20000,
          lastServiceKm: 0,
          baselineKm: 0,
        ),
      ]);
      await pending;

      expect(repo.callCount, 1);
      expect(repo.lastVehicleName, 'Vario Harian');
      expect(repo.lastBrand, 'Honda');
      expect(repo.lastModel, 'Vario 160');
      expect(repo.lastCurrentKm, 1200);
      final oil = repo.lastComponents!.firstWhere(
        (c) => c.type == ComponentType.engineOil,
      );
      expect(oil.remainingKm, 800);
      expect(oil.healthPercent, 40);
      expect(oil.statusLabel, 'Belum perlu diganti');
    });
  });
}
