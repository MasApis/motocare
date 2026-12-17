import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:motocare/core/chat_prompt_builder.dart';
import 'package:motocare/core/connection_checker.dart';
import 'package:motocare/features/auth/viewmodels/auth_providers.dart';
import 'package:motocare/features/chatbot/repositories/chat_repository.dart';
import 'package:motocare/features/chatbot/viewmodels/chat_providers.dart';
import 'package:motocare/features/chatbot/viewmodels/connection_providers.dart';
import 'package:motocare/features/chatbot/views/chat_screen.dart';

/// Fake ChatRepository untuk pengujian widget
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({
    this.shouldThrow = false,
    this.reply = 'Kemungkinan penyebab: CVT mungkin kotor.',
  });

  bool shouldThrow;
  String reply;
  int callCount = 0;
  Completer<String>? completer;

  @override
  Future<String> sendMessage({
    required String vehicleName,
    required String brand,
    required String model,
    required int currentKm,
    required List<ComponentContextSummary> components,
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

void main() {
  /// Pemeriksa koneksi palsu agar widget test tidak benar-benar
  /// melakukan DNS lookup ke internet.
  ConnectionChecker fakeChecker({required bool online}) => ConnectionChecker(
    lookup: (host) async =>
        online ? [InternetAddress('127.0.0.1')] : <InternetAddress>[],
  );

  testWidgets('ChatScreen menampilkan empty state dan contoh pertanyaan awal', (
    WidgetTester tester,
  ) async {
    final fakeRepo = FakeChatRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(home: ChatScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang di MotoAI!'), findsOneWidget);
    expect(find.text('Contoh Pertanyaan:'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets(
    'Mengirim pertanyaan menampilkan bubble user dan balasan AI beserta disclaimer',
    (WidgetTester tester) async {
      final fakeRepo = FakeChatRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            connectionCheckerProvider.overrideWithValue(
              fakeChecker(online: true),
            ),
          ],
          child: const MaterialApp(home: ChatScreen()),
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
      expect(
        find.text('Kemungkinan penyebab: CVT mungkin kotor.'),
        findsOneWidget,
      );
      expect(find.text('Analisis MotoAI'), findsOneWidget);
      expect(find.text(ChatPromptBuilder.disclaimerText), findsOneWidget);
    },
  );

  testWidgets(
    'Menampilkan bubble pesan error ramah saat terjadi kendala jaringan',
    (WidgetTester tester) async {
      final fakeRepo = FakeChatRepository(shouldThrow: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            connectionCheckerProvider.overrideWithValue(
              fakeChecker(online: true),
            ),
          ],
          child: const MaterialApp(home: ChatScreen()),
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
        find.text(
          'Koneksi internet terputus. Mohon periksa sambungan internet Anda dan coba lagi.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Tombol kirim nonaktif saat input kosong dan tombol refresh membersihkan riwayat obrolan',
    (WidgetTester tester) async {
      final fakeRepo = FakeChatRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            connectionCheckerProvider.overrideWithValue(
              fakeChecker(online: true),
            ),
          ],
          child: const MaterialApp(home: ChatScreen()),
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
    },
  );

  testWidgets('Tombol refresh nonaktif saat menunggu jawaban AI', (
    WidgetTester tester,
  ) async {
    final fakeRepo = FakeChatRepository()..completer = Completer<String>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(home: ChatScreen()),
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

  testWidgets('Ketuk dua kali kartu contoh hanya mengirim satu permintaan', (
    WidgetTester tester,
  ) async {
    final fakeRepo = FakeChatRepository()..completer = Completer<String>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(fakeRepo),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(home: ChatScreen()),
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

  testWidgets(
    'Titik status abu-abu dan teks Offline saat jaringan tidak tersedia',
    (WidgetTester tester) async {
      final fakeRepo = FakeChatRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            connectionCheckerProvider.overrideWithValue(
              fakeChecker(online: false),
            ),
          ],
          child: const MaterialApp(home: ChatScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('MotoAI offline'), findsOneWidget);
      // Status tidak hanya lewat warna: ada teks Offline.
      expect(find.text('Offline · periksa internet'), findsOneWidget);
    },
  );

  testWidgets(
    'Titik hijau tanpa tulisan Internet tersambung saat jaringan tersedia',
    (WidgetTester tester) async {
      final fakeRepo = FakeChatRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            connectionCheckerProvider.overrideWithValue(
              fakeChecker(online: true),
            ),
          ],
          child: const MaterialApp(home: ChatScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('MotoAI online'), findsOneWidget);
      expect(find.textContaining('Internet tersambung'), findsNothing);
      expect(find.textContaining('Offline'), findsNothing);
    },
  );

  testWidgets('Layar chat langsung siap tanpa teks kunci API', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(FakeChatRepository()),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          connectionCheckerProvider.overrideWithValue(
            fakeChecker(online: true),
          ),
        ],
        child: const MaterialApp(home: ChatScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang di MotoAI!'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Symbols.key), findsNothing);
    expect(find.textContaining('Kunci API'), findsNothing);
    expect(find.textContaining('kode akses'), findsNothing);
    expect(find.textContaining('Kode akses'), findsNothing);
    expect(find.byTooltip('Atur kode akses AI'), findsNothing);
  });
}
