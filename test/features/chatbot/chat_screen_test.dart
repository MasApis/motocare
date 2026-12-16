import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:motocare/core/chat_prompt_builder.dart';
import 'package:motocare/core/connection_checker.dart';
import 'package:motocare/features/auth/providers/auth_providers.dart';
import 'package:motocare/features/chatbot/data/chat_repository.dart';
import 'package:motocare/features/chatbot/data/api_key_store.dart';
import 'package:motocare/features/chatbot/providers/api_key_providers.dart';
import 'package:motocare/features/chatbot/providers/chat_providers.dart';
import 'package:motocare/features/chatbot/providers/connection_providers.dart';
import 'package:motocare/features/chatbot/ui/chat_screen.dart';

/// Fake ChatRepository untuk pengujian widget
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({this.shouldThrow = false, this.reply = 'Kemungkinan penyebab: CVT mungkin kotor.'});

  bool shouldThrow;
  String reply;
  int callCount = 0;
  Completer<String>? completer;

  @override
  Future<String> sendMessage({
    required String systemInstruction,
    required List<({String role, String text})> history,
    required String userMessage,
  }) async {
    callCount++;
    if (completer != null) {
      return completer!.future;
    }
    if (shouldThrow) {
      throw const ChatException(
        'Koneksi internet terputus. Mohon periksa sambungan internet Anda dan coba lagi.',
      );
    }
    return reply;
  }
}

/// Penyimpanan kunci palsu agar widget test tidak menyentuh Android Keystore.
class FakeApiKeyStore implements ApiKeyStore {
  FakeApiKeyStore([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> save(String key) async => value = key;

  @override
  Future<void> clear() async => value = null;
}

void main() {
  /// Pemeriksa koneksi palsu agar widget test tidak benar-benar
  /// melakukan DNS lookup ke internet.
  ConnectionChecker fakeChecker({required bool online}) => ConnectionChecker(
        lookup: (host) async => online
            ? [InternetAddress('127.0.0.1')]
            : <InternetAddress>[],
      );

  testWidgets('ChatScreen menampilkan empty state dan contoh pertanyaan awal',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang di MotoAI!'), findsOneWidget);
    expect(find.text('Contoh Pertanyaan:'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Mengirim pertanyaan menampilkan bubble user dan balasan AI beserta disclaimer',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final inputFinder = find.byType(TextField);
    await tester.enterText(inputFinder, 'Tarikan motor saya berat');
    await tester.pump();

    // Tekan kirim
    final sendButtonFinder = find.byTooltip('Kirim Pertanyaan');
    expect(sendButtonFinder, findsOneWidget);
    await tester.tap(sendButtonFinder);

    // Pump untuk state loading
    await tester.pump();
    expect(find.text('Tarikan motor saya berat'), findsOneWidget);

    // Pump dan settle untuk menerima respon AI
    await tester.pumpAndSettle();

    // Verifikasi bubble AI dan disclaimer
    expect(find.text('Kemungkinan penyebab: CVT mungkin kotor.'), findsOneWidget);
    expect(find.text('Analisis MotoAI'), findsOneWidget);
    expect(find.text(ChatPromptBuilder.disclaimerText), findsOneWidget);
  });

  testWidgets('Menampilkan bubble pesan error ramah saat terjadi kendala jaringan',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository(shouldThrow: true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final inputFinder = find.byType(TextField);
    await tester.enterText(inputFinder, 'Kenapa motor mati mendadak?');
    await tester.pump();

    final sendButtonFinder = find.byTooltip('Kirim Pertanyaan');
    await tester.tap(sendButtonFinder);
    await tester.pumpAndSettle();

    expect(find.text('MotoAI belum bisa membalas'), findsOneWidget);
    expect(
      find.text('Koneksi internet terputus. Mohon periksa sambungan internet Anda dan coba lagi.'),
      findsOneWidget,
    );
  });

  testWidgets('Tombol kirim nonaktif saat input kosong dan tombol refresh membersihkan riwayat obrolan',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tombol kirim nonaktif saat input kosong
    final sendButtonFinder = find.widgetWithIcon(IconButton, Symbols.send);
    final iconButton = tester.widget<IconButton>(sendButtonFinder);
    expect(iconButton.onPressed, isNull);

    // Ketik pesan dan kirim
    final inputFinder = find.byType(TextField);
    await tester.enterText(inputFinder, 'V-belt bunyi decit');
    await tester.pump();

    final activeIconButton = tester.widget<IconButton>(sendButtonFinder);
    expect(activeIconButton.onPressed, isNotNull);

    await tester.tap(sendButtonFinder);
    await tester.pumpAndSettle();

    // Pesan muncul dan tombol refresh/mulai obrolan baru terlihat
    expect(find.text('V-belt bunyi decit'), findsOneWidget);
    final refreshButtonFinder = find.byTooltip('Mulai Obrolan Baru');
    expect(refreshButtonFinder, findsOneWidget);

    // Tekan tombol refresh
    await tester.tap(refreshButtonFinder);
    await tester.pumpAndSettle();

    // Riwayat kembali kosong (empty state)
    expect(find.text('Selamat Datang di MotoAI!'), findsOneWidget);
    expect(find.text('V-belt bunyi decit'), findsNothing);
  });

  testWidgets('Tombol refresh nonaktif saat menunggu jawaban AI',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository()..completer = Completer<String>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'V-belt bunyi decit');
    await tester.pump();
    await tester.tap(find.byTooltip('Kirim Pertanyaan'));
    await tester.pump();

    final refreshFinder = find.widgetWithIcon(IconButton, Symbols.refresh);
    expect(tester.widget<IconButton>(refreshFinder).onPressed, isNull);

    fakeRepo.completer!.complete('Jawaban selesai');
    await tester.pumpAndSettle();

    expect(tester.widget<IconButton>(refreshFinder).onPressed, isNotNull);
  });

  testWidgets('Ketuk dua kali kartu contoh hanya mengirim satu permintaan',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository()..completer = Completer<String>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final example = find.text(
      'Motor bergetar atau tersendat saat mulai berjalan (sering disebut gredek).',
    );
    await tester.tap(example);
    await tester.tap(example);
    await tester.pump();

    expect(fakeRepo.callCount, 1);

    fakeRepo.completer!.complete('Jawaban selesai');
    await tester.pumpAndSettle();
  });

  testWidgets('Badge berubah menjadi Internet terputus saat jaringan tidak tersedia',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: false),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Internet terputus'), findsOneWidget);
    expect(find.text('Internet tersambung'), findsNothing);
  });

  testWidgets('Badge berubah menjadi Internet tersambung saat jaringan tersedia',
      (WidgetTester tester) async {
    final fakeRepo = FakeChatRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore('gsk_uji')),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Internet tersambung'), findsOneWidget);
    expect(find.text('Internet terputus'), findsNothing);
  });

  testWidgets('Menampilkan ajakan mengatur kunci saat kunci belum ada',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(FakeChatRepository()),
          apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore()),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chat AI butuh kunci API'), findsOneWidget);
    expect(find.text('Atur Kunci API'), findsOneWidget);
    // Kolom ketik disembunyikan selama kunci belum diatur.
    expect(find.byType(TextField), findsNothing);
    // Empty state biasa tidak ditampilkan.
    expect(find.text('Selamat Datang di MotoAI!'), findsNothing);
  });

  testWidgets('Chat normal saat kunci sudah diatur',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(FakeChatRepository()),
          apiKeyStoreProvider.overrideWithValue(
            FakeApiKeyStore('gsk_sudah_diatur'),
          ),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(
          home: ChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang di MotoAI!'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Chat AI butuh kunci API'), findsNothing);
  });
}
