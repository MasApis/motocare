import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/core/chat_prompt_builder.dart';
import 'package:motocare/core/vehicle_components.dart';

void main() {
  group('ChatPromptBuilder', () {
    test('validateUserMessage menolak pesan kosong atau hanya spasi', () {
      expect(ChatPromptBuilder.validateUserMessage(null), isNotNull);
      expect(ChatPromptBuilder.validateUserMessage(''), isNotNull);
      expect(ChatPromptBuilder.validateUserMessage('   '), isNotNull);
    });

    test('validateUserMessage menolak pesan melebihi batas 300 karakter', () {
      final validMessage = 'A' * 300;
      final tooLongMessage = 'A' * 301;

      expect(ChatPromptBuilder.validateUserMessage(validMessage), isNull);
      expect(ChatPromptBuilder.validateUserMessage(tooLongMessage), contains('300'));
    });

    test('validateUserMessage menerima pesan valid', () {
      expect(
        ChatPromptBuilder.validateUserMessage('Motor saya gredek saat tarikan awal.'),
        isNull,
      );
    });

    test('ComponentContextSummary.fromKm menghitung status dengan benar', () {
      final summary = ComponentContextSummary.fromKm(
        type: ComponentType.engineOil,
        intervalKm: 2000,
        lastServiceKm: 1000,
        currentKm: 1500,
      );

      expect(summary.remainingKm, 1500);
      expect(summary.healthPercent, 75);
      expect(summary.statusLabel, 'Belum perlu diganti');
    });

    test('konteks komponen belum diketahui tidak memakai angka rekaan', () {
      final summary = ComponentContextSummary.fromKm(
        type: ComponentType.vBelt,
        intervalKm: 20000,
        lastServiceKm: null,
        currentKm: 11500,
      );

      expect(summary.remainingKm, isNull);
      expect(summary.healthPercent, isNull);
      expect(summary.statusLabel, 'Riwayat awal belum diketahui');
    });

    test('trimHistory mempertahankan seluruh pesan jika panjang <= 10', () {
      final history = List.generate(5, (i) => 'Pesan $i');
      final trimmed = ChatPromptBuilder.trimHistory(history);

      expect(trimmed.length, 5);
      expect(trimmed, equals(history));
    });

    test('trimHistory hanya mengambil 10 pesan percakapan terakhir jika panjang > 10', () {
      final history = List.generate(20, (i) => 'Pesan $i');
      final trimmed = ChatPromptBuilder.trimHistory(history);

      expect(ChatPromptBuilder.maxHistoryMessages, 10);
      expect(trimmed.length, 10);
      expect(trimmed.first, 'Pesan 10');
      expect(trimmed.last, 'Pesan 19');
    });

    test('cleanResponseText membersihkan simbol markdown tebal, miring, header, dan tabel', () {
      const rawText = '''
# Diagnosa Motor
**Penyebab Utama:**
* Roller peyang
* Kampas kopling tipis
| Komponen | Status |
|---|---|
| CVT | Kotor |
''';

      final cleaned = ChatPromptBuilder.cleanResponseText(rawText);

      expect(cleaned, isNot(contains('**')));
      expect(cleaned, isNot(contains('# ')));
      expect(cleaned, isNot(contains('|---|')));
      expect(cleaned, contains('Penyebab Utama:'));
      expect(cleaned, contains('Roller peyang'));
    });
  });
}
