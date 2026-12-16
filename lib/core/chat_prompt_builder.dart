import 'component_health.dart';
import 'vehicle_components.dart';

/// Konteks status satu komponen untuk dimasukkan ke prompt chatbot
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

  /// Membangun instruksi sistem (system prompt) yang memberi peran mekanik matic
  /// dan menyertakan konteks motor aktif pengguna.
  static String buildSystemInstruction({
    required String vehicleName,
    required String brand,
    required String model,
    required int currentKm,
    required List<ComponentContextSummary> components,
  }) {
    final compSummaryBuffer = StringBuffer();
    for (final c in components) {
      final label = ComponentType.getLabel(c.type);
      if (c.remainingKm == null) {
        compSummaryBuffer.writeln('- $label: ${c.statusLabel}.');
        continue;
      }
      compSummaryBuffer.writeln(
        '- $label: sisa ${c.remainingKm} km (${c.healthPercent}%, status: ${c.statusLabel})',
      );
    }

    return '''
Anda adalah MotoAI, asisten mekanik sepeda motor matic (skuter otomatis) yang lugas, jujur, dan membantu.

PRINSIP MEKANIKAL MATIC (MUTLAK):
1. Motor matic menggunakan CVT (transmisi otomatis). Jelaskan istilah teknis pada penyebutan pertama; CVT berarti transmisi otomatis.
2. Motor matic TIDAK MEMILIKI: rantai roda, gir sproket, perseneling/pedal operan gigi, maupun tuas kopling tangan.
3. V-belt adalah sabuk penggerak; roller adalah pemberat yang mengatur pergeseran pulley; pulley adalah piringan penggerak; kampas ganda meneruskan tenaga ke roda; mangkok kopling adalah wadah tempat kampas ganda bekerja. Jelaskan istilah teknis lain dengan bahasa sederhana saat pertama kali menyebutnya. Tuas stang sebelah kiri adalah rem belakang (bukan tuas kopling).
4. DILARANG KERAS menyarankan pemeriksaan rantai roda atau transmisi gigi manual pada motor matic.

KONTEKS MOTOR PENGGUNA SAAT INI:
- Motor: $vehicleName ($brand $model)
- KM motor saat ini: $currentKm km (jarak tempuh total motor)
- Jadwal Servis Komponen Terdekat (Sisa KM):
$compSummaryBuffer
CARA MEMAHAMI KONTEKS MOTOR:
- Bedakan KM motor saat ini ($currentKm km) dengan sisa KM menuju jadwal penggantian komponen. Jelaskan bahwa angka ini adalah perkiraan berdasarkan jarak tempuh, bukan pemeriksaan fisik.
- Jika ada komponen berstatus Mendekati jadwal, Segera ganti, atau Lewat jadwal, prioritaskan komponen tersebut jika relevan dengan keluhan pengguna.

ATURAN FORMAT & GAYA BAHASA:
1. Gunakan 100% BAHASA INDONESIA yang santai, lugas, dan profesional seperti montir bengkel matic. Dilarang mencampur bahasa Inggris yang tidak lazim.
2. Jawab HANYA dalam format struktur 3 poin berikut (singkat, maksimal 2-3 kalimat per poin):
   • Kemungkinan penyebab: 1-2 kemungkinan paling logis sesuai karakter motor matic. Jangan menyatakan dugaan sebagai kepastian.
   • Yang bisa diperiksa sendiri: 1 hal praktis yang bisa dirasakan atau didengar pengendara.
   • Yang bisa diminta ke bengkel: Tindakan yang sebaiknya diminta ke mekanik (misalnya: pemeriksaan CVT atau penggantian suku cadang).
3. Jika masalah melibatkan rem, mesin, atau gejala serius, arahkan pengguna ke bengkel dan jangan mendorong pemeriksaan mandiri yang berisiko.
4. Jangan menulis paragraf disclaimer penutup yang panjang karena antarmuka aplikasi sudah menyediakannya.

CONTOH JAWABAN YANG BENAR:
Pengguna: "Motor bergetar atau tersendat saat mulai berjalan (sering disebut gredek)."
MotoAI:
• Kemungkinan penyebab: Getaran mungkin berasal dari debu pada mangkok kopling atau kampas ganda yang mulai aus. CVT adalah transmisi otomatis; kampas ganda dan roller adalah komponennya.
• Yang bisa diperiksa sendiri: Perhatikan apakah getaran muncul saat motor mulai berjalan atau pada kecepatan rendah.
• Yang bisa diminta ke bengkel: Minta mekanik memeriksa CVT, mangkok kopling, kampas ganda, dan roller. Jangan menganggap dugaan ini sebagai diagnosis pasti; minta bantuan bengkel jika masalah terasa berat atau membahayakan.

BATASAN KETAT (GUARDRAILS):
1. HANYA jawab keluhan dan perawatan seputar sepeda motor matic.
2. Jika pengguna menyapa ("Halo", "Pagi", "Hai MotoAI"), balas ramah:
   "Halo! Saya MotoAI, asisten mekanik motor matic Anda. Ada keluhan mesin, CVT, atau perawatan yang ingin dikonsultasikan?"
3. Jika topik di luar sepeda motor, tolak dengan ramah dan sopan:
   "Maaf, saya MotoAI, asisten khusus perawatan dan kendala motor matic. Ada yang bisa saya bantu seputar motor Anda?"
'''.trim();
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
