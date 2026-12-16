export const MAX_MESSAGE_LENGTH = 300;
export const MAX_HISTORY_MESSAGES = 10;

const COMPONENT_LABELS = {
  engine_oil: 'Oli Mesin',
  gear_oil: 'Oli Gardan',
  v_belt: 'V-Belt',
};

function cleanText(value, maxLength) {
  return String(value ?? '')
    .replace(/[\r\n\t]+/g, ' ')
    .trim()
    .slice(0, maxLength);
}

function cleanNumber(value, fallback = 0) {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.max(0, Math.trunc(parsed)) : fallback;
}

/** Prompt sistem disimpan di server agar aplikasi tidak perlu membawa prompt. */
export function buildSystemPrompt(vehicle, components) {
  const name = vehicle.name || 'Motor Saya';
  const brand = vehicle.brand || 'Motor';
  const model = vehicle.model || 'Matic';
  const currentKm = vehicle.currentKm;

  const compSummary = components
    .map((c) => {
      const label = COMPONENT_LABELS[c.type] ?? c.type;
      if (c.remainingKm === null) {
        return `- ${label}: ${c.statusLabel}.`;
      }
      return `- ${label}: sisa ${c.remainingKm} km (${c.healthPercent}%, status: ${c.statusLabel})`;
    })
    .join('\n');

  return `Anda adalah MotoAI, asisten mekanik sepeda motor matic (skuter otomatis) yang lugas, jujur, dan membantu.

PRINSIP MEKANIKAL MATIC (MUTLAK):
1. Motor matic menggunakan CVT (transmisi otomatis). Jelaskan istilah teknis pada penyebutan pertama; CVT berarti transmisi otomatis.
2. Motor matic TIDAK MEMILIKI: rantai roda, gir sproket, perseneling/pedal operan gigi, maupun tuas kopling tangan.
3. V-belt adalah sabuk penggerak; roller adalah pemberat yang mengatur pergeseran pulley; pulley adalah piringan penggerak; kampas ganda meneruskan tenaga ke roda; mangkok kopling adalah wadah tempat kampas ganda bekerja. Jelaskan istilah teknis lain dengan bahasa sederhana saat pertama kali menyebutnya. Tuas stang sebelah kiri adalah rem belakang (bukan tuas kopling).
4. DILARANG KERAS menyarankan pemeriksaan rantai roda atau transmisi gigi manual pada motor matic.

KONTEKS MOTOR PENGGUNA SAAT INI:
- Motor: ${name} (${brand} ${model})
- KM motor saat ini: ${currentKm} km (jarak tempuh total motor)
- Jadwal Servis Komponen Terdekat (Sisa KM):
${compSummary}
CARA MEMAHAMI KONTEKS MOTOR:
- Bedakan KM motor saat ini (${currentKm} km) dengan sisa KM menuju jadwal penggantian komponen. Jelaskan bahwa angka ini adalah perkiraan berdasarkan jarak tempuh, bukan pemeriksaan fisik.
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
   "Maaf, saya MotoAI, asisten khusus perawatan dan kendala motor matic. Ada yang bisa saya bantu seputar motor Anda?"`;
}

/**
 * Memvalidasi dan membersihkan permintaan dari aplikasi.
 * Mengembalikan { ok: true, data } atau { ok: false }.
 */
export function validateChatRequest(payload) {
  if (!payload || typeof payload !== 'object') return { ok: false };

  const rawMessages = payload.messages;
  if (!Array.isArray(rawMessages) || rawMessages.length === 0) {
    return { ok: false };
  }
  if (rawMessages.length > MAX_HISTORY_MESSAGES) return { ok: false };

  const messages = [];
  for (const item of rawMessages) {
    if (!item || typeof item !== 'object') return { ok: false };
    const role = item.role;
    if (role !== 'user' && role !== 'assistant') return { ok: false };
    const rawContent = String(item.content ?? '')
      .replace(/[\r\n\t]+/g, ' ')
      .trim();
    if (!rawContent) return { ok: false };
    if (role === 'user' && rawContent.length > MAX_MESSAGE_LENGTH) {
      return { ok: false };
    }
    messages.push({ role, content: rawContent.slice(0, 2000) });
  }
  if (messages.at(-1).role !== 'user') return { ok: false };

  const rawVehicle = payload.vehicle && typeof payload.vehicle === 'object'
    ? payload.vehicle
    : {};
  const vehicle = {
    name: cleanText(rawVehicle.name, 60) || 'Motor Saya',
    brand: cleanText(rawVehicle.brand, 40) || 'Motor',
    model: cleanText(rawVehicle.model, 40) || 'Matic',
    currentKm: cleanNumber(rawVehicle.currentKm),
  };

  const rawComponents = Array.isArray(payload.components)
    ? payload.components
    : [];
  const components = rawComponents
    .filter((c) => c && typeof c === 'object' && COMPONENT_LABELS[c.type])
    .map((c) => {
      const remainingKm = c.remainingKm === null || c.remainingKm === undefined
        ? null
        : cleanNumber(c.remainingKm);
      const healthPercent = c.healthPercent === null || c.healthPercent === undefined
        ? null
        : Math.min(100, cleanNumber(c.healthPercent));
      return {
        type: c.type,
        remainingKm,
        healthPercent,
        statusLabel: cleanText(c.statusLabel, 40) || 'Riwayat awal belum diketahui',
      };
    });

  return { ok: true, data: { messages, vehicle, components } };
}
