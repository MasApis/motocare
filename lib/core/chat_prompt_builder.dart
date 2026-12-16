import 'component_health.dart';

/// Konteks status satu komponen untuk dikirim ke server perantara chatbot
class ComponentContextSummary {
  const ComponentContextSummary({
    required this.type,
    required this.remainingKm,
    required this.healthPercent,
    required this.statusLabel,
  });

  final String type;
  final int? remainingKm;
  final int? healthPercent;
  final String statusLabel;

  /// Membuat ringkasan dari data kilometer komponen
  factory ComponentContextSummary.fromKm({
    required String type,
    required int intervalKm,
    required int? lastServiceKm,
    required int currentKm,
  }) {
    if (lastServiceKm == null) {
      return ComponentContextSummary(type: type, remainingKm: null, healthPercent: null,
        statusLabel: 'Riwayat awal belum diketahui');
    }
    final health = calculateComponentHealth(
      intervalKm: intervalKm,
      lastServiceKm: lastServiceKm,
      currentKm: currentKm,
    );

    return ComponentContextSummary(
      type: type,
      remainingKm: health.remainingKm,
      healthPercent: health.remainingPercentage.round(),
      statusLabel: health.statusLabel,
    );
  }
}

/// Builder fungsi murni untuk menyusun instruksi sistem dan konteks motor aktif
class ChatPromptBuilder {
  const ChatPromptBuilder._();

  /// Batas maksimal panjang pesan dari pengguna (dalam karakter)
  static const int maxMessageLength = 300;

  /// Batas maksimal total pesan percakapan (riwayat + pesan baru) yang dikirimkan ke model (hemat kuota)
  static const int maxHistoryMessages = 10;

  /// Disclaimer wajib yang harus selalu disertakan pada jawaban diagnosa
  static const String disclaimerText =
      'Catatan: Diagnosa ini merupakan dugaan awal. Untuk kepastian dan penanganan masalah serius, silakan periksa motor Anda langsung ke bengkel terpercaya.';

  /// Memotong daftar percakapan agar hanya mempertahankan maksimal [maxHistoryMessages] pesan terakhir
  static List<T> trimHistory<T>(List<T> history) {
    if (history.length <= maxHistoryMessages) {
      return history;
    }
    return history.sublist(history.length - maxHistoryMessages);
  }

  /// Memvalidasi input pesan pengguna:
  /// Mengembalikan pesan error jika tidak valid, atau `null` jika valid.
  static String? validateUserMessage(String? input) {
    if (input == null || input.trim().isEmpty) {
      return 'Pertanyaan tidak boleh kosong.';
    }
    if (input.trim().length > maxMessageLength) {
      return 'Pertanyaan maksimal $maxMessageLength karakter.';
    }
    return null;
  }

  /// Membersihkan sisa-sisa simbol markdown (*, **, #, |) dari respon AI agar tampilan chat rapi
  static String cleanResponseText(String text) {
    var cleaned = text;
    // Hapus format bold (**teks**)
    cleaned = cleaned.replaceAll('**', '');
    // Ubah bullet list (* poin atau - poin) menjadi simbol bullet rapi (• poin)
    cleaned = cleaned.replaceAll(RegExp(r'^\s*[\*\-]\s+', multiLine: true), '• ');
    // Hapus sisa tanda bintang tunggal
    cleaned = cleaned.replaceAll('*', '');
    // Hapus header markdown (# Judul)
    cleaned = cleaned.replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '');
    // Bersihkan pemisah baris tabel markdown (|---|)
    cleaned = cleaned.replaceAll(RegExp(r'\|[-:\s|]+\|'), '');
    // Ganti pemisah kolom tabel (|) dengan spasi
    cleaned = cleaned.replaceAll('|', ' ');
    // Rapikan jeda baris yang terlalu renggang
    cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return cleaned.trim();
  }
}
