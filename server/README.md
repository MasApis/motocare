# Server Perantara MotoAI (Cloudflare Workers)

Server kecil ini menyimpan kunci Groq (`GROQ_API_KEY`) sebagai **secret**,
menyusun prompt sistem, membatasi panjang pesan (300 karakter), dan membatasi
laju permintaan (15 pesan/menit per IP dan 300 pesan/hari). Gratis, tanpa VPS,
tanpa kartu kredit. Kalau pendaftaran meminta kartu kredit, berhenti.

## Syarat
- Node.js (sudah terpasang untuk proyek ini)
- Akun Cloudflare gratis

## Langkah deploy (sekali saja)

Jalankan dari folder `server/`:

```bash
cd server
npx wrangler login
```

Buka browser yang muncul dan izinkan akses. Tidak perlu menambahkan kartu kredit.

Buat penyimpanan batas laju (KV), lalu salin `id` yang tercetak ke
`server/wrangler.toml` pada baris `id = "..."`:

```bash
npx wrangler kv namespace create RATE_LIMIT
```

Simpan kunci Groq sebagai secret (tempel kunci saat diminta; tidak disimpan di
repo):

```bash
npx wrangler secret put GROQ_API_KEY
```

Deploy:

```bash
npx wrangler deploy
```

Perintah terakhir menampilkan alamat Worker, misalnya
`https://motocare-chat.nama-anda.workers.dev`. Alamat endpoint chat adalah
alamat itu ditambah `/chat`:

```text
https://motocare-chat.nama-anda.workers.dev/chat
```

## Menghubungkan aplikasi

Di root proyek, isi `dart_defines.json` (file ini masuk `.gitignore`):

```json
{
  "CHAT_PROXY_URL": "https://motocare-chat.nama-anda.workers.dev/chat"
}
```

Lalu jalankan aplikasi:

```bash
flutter run --dart-define-from-file=dart_defines.json
```

Di dalam `dart_defines.json` hanya ada URL server, bukan kunci Groq.

## Test

Tanpa memanggil Groq asli:

```bash
node --test 'server/test/*.test.mjs'
```

Catatan kuota gratis Workers KV: 100.000 baca/hari dan 1.000 tulis/hari.
Setiap chat memakai 2 tulis, jadi batas 300 chat/hari tetap aman.
