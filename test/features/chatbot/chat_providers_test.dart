import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/features/auth/providers/auth_providers.dart';
import 'package:motocare/features/chatbot/data/chat_repository.dart';
import 'package:motocare/features/chatbot/providers/chat_providers.dart';
import 'package:motocare/features/vehicles/providers/vehicle_providers.dart';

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

  @override
  Future<String> sendMessage({
    required String systemInstruction,
    required List<({String role, String text})> history,
    required String userMessage,
  }) {
    callCount++;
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
  });
}
