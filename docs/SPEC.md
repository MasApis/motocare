# SPEC: MotoCare v2

| | |
|---|---|
| **Nama Proyek** | MotoCare |
| **Jenis** | Aplikasi mobile Android (Flutter) |
| **Mata kuliah** | Pemrograman Perangkat Bergerak |
| **Versi SPEC** | 2.5 |
| **Penulis** | Abdul |

Dokumen ini adalah sumber kebenaran pengembangan. Jika kode dan SPEC berbeda, SPEC dianggap benar sampai diubah secara sengaja.

---

## 1. Ringkasan

MotoCare membantu pemilik **motor matic** memantau sisa usia pakai komponen (oli mesin, oli gardan, V-belt), mencatat servis, diingatkan sebelum komponen habis, dan bertanya keluhan motor ke asisten AI.

### 1.1 Tujuan
- Pemilik motor tahu kapan harus servis tanpa menghafal jadwal.
- Riwayat servis dan pengeluaran tercatat rapi per motor.
- Aplikasi siap dipakai banyak orang (rilis publik) setelah tugas kuliah.

### 1.2 Target Pengguna
Pemilik motor matic harian: mahasiswa, pekerja, pengemudi ojek online.

### 1.3 Ruang Lingkup
- **Termasuk:** F1 sampai F10 (bagian 5).
- **Tidak termasuk:** motor non-matic (bebek/sport), iOS, pembayaran, marketplace bengkel, sensor odometer otomatis (OBD/GPS).

---

## 2. Keputusan Teknis

| Hal | Keputusan |
|-----|-----------|
| Framework | Flutter (Dart), Android saja |
| State management | **Riverpod** (`flutter_riverpod`) |
| Backend | **Firebase**: Authentication (email + password) dan Cloud Firestore (offline persistence aktif) |
| Navigasi | `go_router` |
| AI | LLM via **Groq Cloud API** (model default `openai/gpt-oss-120b`, daftar fallback ada di server perantara `server/`) gratis tanpa kartu kredit. **Kunci Groq disimpan sebagai secret di server perantara Cloudflare Workers** (bukan di APK/aplikasi); pengguna tidak mengisi kunci. Aplikasi hanya menerima URL server lewat `--dart-define-from-file=dart_defines.json` (`CHAT_PROXY_URL`). Prompt sistem dan batas panjang pesan (300 karakter) ada di server perantara. Firebase AI Logic (Gemini) dan Cloud Functions/Vertex AI tidak dipakai |
| Notifikasi | `flutter_local_notifications`, notifikasi dijadwalkan pada tanggal tertentu (tanpa background service) |
| PDF | `pdf` + `printing` (atau `share_plus`) |
| UI/UX | Desain dari **Google Stitch** (export zip) di `docs/design/` (tiap layar: `screen.png` + `code.html`); peta layar ke fitur di `docs/design/SCREENS.md`; aturan visual di `docs/DESIGN.md` (MotoSense Design System). `code.html` hanya acuan nilai dan tata letak, bukan kode yang disalin ke Flutter |
| Test | `flutter_test`; paket test tambahan hanya dengan persetujuan |
| Lint | `flutter_lints` + `flutter analyze` |

Versi paket dicek terbaru saat scaffolding, lalu dikunci di `pubspec.yaml`.

### 2.1 Aturan Inti Perhitungan
Semua aturan ini ditulis sebagai **fungsi murni di `lib/core/`** dengan unit test, tanpa bergantung pada Firebase atau UI.

**Komponen** (tiap motor punya tiga): `engine_oil` (oli mesin), `gear_oil` (oli gardan), `v_belt`.

**Interval default** (asumsi awal, **verifikasi dengan buku manual motor**, dapat diubah pengguna per motor):

| Komponen | Interval default |
|----------|------------------|
| Oli mesin | 2.000 km |
| Oli gardan | 8.000 km |
| V-belt | 20.000 km |

**Rumus:**
- `km_terpakai = km_sekarang - km_servis_terakhir`
- `sisa_km = interval - km_terpakai`
- `persen = clamp(sisa_km / interval, 0, 1) × 100`

**Warna indikator** (asumsi, konstanta di satu tempat):

| Persen | Warna |
|--------|-------|
| > 30% | Hijau (Belum perlu diganti) |
| 10% sampai 30% | Kuning (Mendekati jadwal) |
| < 10% | Merah (Segera ganti); jika jarak penggantian terlampaui, tampilkan "Lewat jadwal" |

Label tersebut menjelaskan perkiraan jadwal penggantian berdasarkan jarak tempuh, bukan kondisi fisik atau jaminan keamanan motor.

**Pemakaian per motor.** Saat menambah atau mengubah motor, pengguna dapat memilih Ojek, Harian/pribadi, atau Jarang dipakai. Pengguna juga dapat memasukkan perkiraan jarak dalam km bulat positif per hari atau per bulan. Kedua isian opsional. Simpan angka dan satuan aslinya. Untuk perkiraan awal, bagi jarak bulanan dengan 30. Pilihan penggunaan mendeskripsikan kebiasaan pemilik. Hanya isian jarak dan catatan KM memengaruhi perkiraan tanggal.

**Rata-rata KM per hari.** Gunakan selisih KM total dibagi selisih hari dari catatan tertua dan terbaru dalam 30 hari terakhir, dengan jarak minimal 3 hari. Untuk pencatatan bulanan, bila riwayat dalam rentang itu belum cukup, gunakan juga pembacaan sebelumnya jika berjarak 28–31 hari dari pembacaan terbaru. Jika data belum mencukupi, gunakan perkiraan pemilik motor. Jika perkiraan juga kosong, gunakan 20 km/hari. Beranda menandai angka sementara sebagai “Perkiraan awal”. Mengubah perkiraan tidak mengubah KM total atau persentase komponen.

**Tanggal masuk zona merah:** `hari ini + ((sisa_km - 10% × interval) / rata2_harian)` hari. Jika sudah merah, dianggap hari ini.

Beranda menampilkan perkiraan tanggal mencapai sisa 10% pada kartu komponen yang masih di atas batas tersebut. Hitung kembali pengingat untuk motor yang disimpan saat profil pemakaian, KM, atau servisnya berubah. Jika pembacaan membuktikan motor menempuh 0 km per hari, tunda perkiraan tanggal dan pengingat untuk komponen yang belum merah sampai ada pemakaian lagi.

**Validasi odometer:** KM baru tidak boleh lebih kecil dari KM terakhir.

**Riwayat awal komponen.** Untuk oli mesin, oli gardan, dan V-belt, simpan KM total saat terakhir diganti sebagai `baselineKm` (0 sampai KM motor saat ini). Pilihan **Belum tahu** disimpan sebagai `null`. Sampai ada nilai awal atau catatan penggantian, kartu menampilkan “Riwayat awal belum diketahui”, tanpa persen, sisa KM, tanggal perkiraan, atau pengingat. Chat AI juga menerima status tersebut. Bila ada catatan penggantian, gunakan KM dari catatan itu. Mengubah nilai awal tidak mengubah riwayat servis. Setelah catatan penggantian terakhir dihapus, gunakan lagi nilai awal, termasuk bila belum diketahui. Data motor lama mempertahankan angka yang telah tersimpan.

**Aturan servis (F5), DITUNDA sampai Tahap 7b; kode F5 saat ini belum mengikutinya:**
- Satu catatan servis = satu kunjungan ke bengkel, berisi satu atau lebih **item**.
- Item bertipe **komponen** (oli mesin, oli gardan, V-belt) atau **part lain** (bebas, mis. roller, kampas ganda, busi, filter udara, kampas rem).
- Oli mesin dan oli gardan hanya bisa **diganti**. V-belt (CVT) bisa **diganti** atau **dibersihkan**. Part lain selalu dianggap diganti.
- Hanya komponen yang **diganti** yang mereset kartunya: `lastServiceKm` = KM servis. **Dibersihkan** tidak mereset, tetapi tetap tercatat di riwayat.
- Part lain tidak memengaruhi kartu mana pun; hanya tercatat di riwayat.
- "Servis CVT" di MotoCare = item V-belt (diganti atau dibersihkan) ditambah part lain yang diganti, jika ada.
- Saat catatan dihapus, `lastServiceKm` tiap komponen dihitung ulang: KM dari catatan "diganti" untuk komponen itu dengan KM tertinggi yang tersisa; jika tidak ada, kembali ke `baselineKm`.

---

## 3. Arsitektur

```
View (widget) → ViewModel (provider Riverpod) → Repository → Service / Firestore / Firebase Auth
                      ↓
              core/ (fungsi murni perhitungan)
```

```
motocare/
├── lib/
│   ├── core/            # perhitungan, konstanta (interval, warna), util format
│   ├── features/
│   │   ├── auth/        # models/, services/, repositories/, viewmodels/, views/
│   │   ├── vehicles/
│   │   ├── dashboard/
│   │   ├── odometer/
│   │   ├── service/     # input servis + riwayat
│   │   ├── notifications/
│   │   ├── chatbot/
│   │   └── reports/
│   ├── shared/          # tema, widget bersama
│   └── main.dart
├── test/
├── docs/{SPEC.md, DESIGN.md}
└── AGENTS.md
```

Isi tiap folder fitur:
- `models/`: kelas data dan konversi dari/ke Firestore.
- `services/`: akses sumber data mentah selain repository (penyimpanan aman di HP, notifikasi lokal, pembuat PDF).
- `repositories/`: baca/tulis data fitur (Firestore, Groq API) untuk dipakai viewmodel.
- `viewmodels/`: state dan logika layar (provider/Notifier Riverpod).
- `views/`: layar dan widget.

Aturan: view tidak memanggil Firestore langsung; semua lewat viewmodel dan repository.

---

## 4. Desain Data (Firestore)

```
users/{uid}: firstMotorSetupPending (opsional; true setelah mendaftar, false saat motor pertama tersimpan),
             email, displayName, notificationsEnabled (bawaan true), createdAt, lastLoginAt   ← ditulis pemilik (F9)
             disabled, disabledBy, disabledAt                                               ← hanya ditulis admin (F10)
admins/{uid}: role (bebas)   ← dibuat MANUAL di Firebase Console; aplikasi tidak bisa menulisnya
  └─ vehicles/{vehicleId}:  name, brand, model, plate (opsional), currentKm, createdAt, usage (opsional)
       │  usage: { purpose?: "taxi" | "personal" | "occasional", distanceKm?: integer > 0, period?: "day" | "month" }
       ├─ components/{type}:   type, intervalKm, lastServiceKm (kompatibilitas data lama),
       │                       baselineKm (integer atau null), recordedServiceKm (KM dari catatan penggantian, atau null),
       │                       lastRedNotifiedKm (KM saat notifikasi zona merah terakhir tampil)
       ├─ odometerLogs/{id}:   km, date
       └─ serviceRecords/{id}: date, km, location, price (rupiah, integer; total satu kunjungan), note, items[]
            items[] = { kind: "component" | "part", componentType (jika kind = component: engine_oil | gear_oil | v_belt),
                        action: "replaced" | "cleaned", name (wajib jika kind = part), brand (opsional) }
```

> Skema `serviceRecords` dan `baselineKm` di atas telah aktif dan diimplementasikan pada revisi F5.

- Semua data berada di bawah `users/{uid}`; **security rules** hanya mengizinkan pemilik `uid` yang login membaca dan menulis datanya.
- Pengecualian admin (F10): akun yang punya dokumen `admins/{uid}` boleh **membaca** dokumen profil `users/{uid}` semua pengguna dan **hanya mengubah** field `disabled`, `disabledBy`, `disabledAt` milik akun lain. Admin **tidak bisa** membaca motor, odometer, atau riwayat servis pengguna lain.
- Pemilik tidak bisa mengubah field `disabled*` miliknya. Jika `disabled == true`, rules menolak akses ke `vehicles` dan sub-koleksinya (profil tetap bisa dibaca agar aplikasi bisa menampilkan pesan "Akun dinonaktifkan").
- `admins/{uid}` hanya bisa dibaca pemiliknya dan tidak bisa ditulis dari aplikasi.
- `price` disimpan sebagai bilangan bulat rupiah.
- Menghapus kendaraan menghapus seluruh sub-koleksinya.

---

## 5. Fitur dan Kriteria Selesai

Fitur dianggap **selesai** jika semua kriterianya terpenuhi, test terkait lulus, `flutter analyze` bersih, dan sudah dicek di HP.

#### F1. Autentikasi
**Kriteria selesai:**
- Daftar memandu pengguna melalui tiga langkah: Buat akun, Kenali motormu, Perawatan awal. Masuk kembali dengan setup yang belum selesai melanjutkan form. Draf motor disimpan lokal per akun pada HP yang sama. Akun lama dan akun yang selesai setup langsung membuka Beranda.
- Pengguna bisa daftar dan masuk dengan email + password; pesan error ramah (email dipakai, password lemah, password salah).
- Sesi bertahan setelah aplikasi ditutup dan dibuka lagi.
- Ada tombol Keluar.
- Layar utama hanya bisa dibuka setelah masuk.
- Security rules Firestore terpasang dan diuji: pengguna lain tidak bisa membaca data kita.

#### F2. Multi-Kendaraan dan Carousel
**Kriteria selesai:**
- Form Tambah/Ubah Motor menyediakan pilihan penggunaan dan perkiraan jarak per hari atau per bulan. Saat dibuka ulang, form menampilkan angka dan satuan asli. Motor lama dapat digunakan dan dilengkapi lewat Ubah Motor.
- Form yang sama digunakan untuk motor pertama, tambah, dan ubah motor. Form menampilkan konversi perkiraan ke km/hari, ringkasan sebelum simpan, tombol kembali dengan isian tetap, dan pilihan KM penggantian awal atau Belum tahu untuk masing-masing komponen.
- Pengguna bisa menambah, mengubah, menghapus motor (hapus dengan konfirmasi). Pilihan model matic tersedia sebagai preset dan bisa diketik manual.
- Dashboard menampilkan carousel kartu yang bisa digeser kiri/kanan; berganti motor mengganti seluruh data dashboard.
- Saat motor dibuat, tiga komponen dibuat otomatis dengan interval default.
- Interval tiap komponen bisa diubah per motor.
- Kondisi tanpa motor menampilkan empty state yang mengajak menambah motor.
- Beranda menyapa pengguna dengan nama tampilan ("Halo, <nama>") dan menampilkan avatar inisial sebagai hiasan.

#### F3. Dashboard Motor Health Card
**Kriteria selesai:**
- Tiga kartu (oli mesin, oli gardan, V-belt) tampil dengan progress bar (sesuai desain), persen, dan sisa KM.
- Warna dinamis sesuai aturan bagian 2.1; penanda tidak hanya warna (ada teks status: Aman / Peringatan / Batas habis).
- Perhitungan memakai fungsi di `core/` dengan unit test (termasuk batas 30%, 10%, 0%, dan KM melebihi interval).
- Tampilan mengikuti layar beranda di `docs/design/` dan `docs/DESIGN.md`.

#### F4. Hybrid Odometer
**Kriteria selesai:**
- Pengguna dapat mencatat KM total harian atau bulanan. Perubahan KM total lewat Ubah Motor juga masuk riwayat. Mengubah profil saja tidak membuat catatan KM.
- Perkiraan awal per motor dan rata-rata dari riwayat mengikuti bagian 2.1, termasuk bila dua pembacaan bulanan berjarak 31 hari. Pengingat memakai pemakaian motor yang bersangkutan.
- Pengguna bisa memasukkan KM terbaru dengan form singkat (tanggal default hari ini).
- Validasi: KM tidak boleh turun; input non-angka ditolak dengan pesan jelas.
- Setelah disimpan, dashboard langsung diperbarui.
- Rata-rata KM harian dihitung sesuai bagian 2.1 dan terlihat di layar (mis. "± 25 km/hari"), ada unit test untuk kasus data kurang.

#### F5. Interactive Service Input dan Riwayat
> **Status:** Revisi F5 telah selesai diimplementasikan (multi-item per kunjungan servis, aksi diganti/dibersihkan, part lain, dan baselineKm).

**Kriteria selesai:**
- Menekan kartu komponen (atau tab Catat) membuka form catat servis; komponen dari kartu yang ditekan sudah terpilih. Isian: KM (default KM sekarang), tanggal, nama bengkel, total biaya, catatan opsional.
- Pengguna bisa memilih **satu atau lebih komponen** (oli mesin, oli gardan, V-belt/CVT). Oli selalu "diganti"; V-belt memilih "Diganti" atau "Dibersihkan". Komponen yang diganti punya merek opsional.
- Ada bagian **"Part lain yang diganti"**: nol atau lebih baris (nama part wajib, merek opsional) dengan tombol tambah dan hapus baris.
- Validasi: minimal satu item; harga tidak boleh negatif (0 diperbolehkan untuk servis gratis); input tidak valid ditolak dengan pesan jelas.
- Setelah disimpan: satu catatan masuk "Riwayat Servis"; hanya komponen yang **diganti** yang `lastServiceKm`-nya terisi dan kartunya kembali 100%. Komponen yang **dibersihkan** dan part lain tidak mengubah kartu (aturan servis, bagian 2.1).
- Tiap catatan di riwayat menampilkan daftar item dengan label "diganti" atau "dibersihkan", total biaya, dan bengkel.
- Test untuk aturan reset: komponen diganti vs dibersihkan, beberapa komponen sekaligus, hanya part lain, hapus catatan, dan kembali ke `baselineKm`.
- Riwayat Servis menampilkan daftar terbaru dulu, bisa difilter per motor, dengan format rupiah dan tanggal Indonesia.
- Catatan servis bisa dihapus (dengan konfirmasi); kartu komponen kembali menghitung dari servis sebelumnya.

#### F6. Smart Push Notification (Lokal)
**Kriteria selesai:**
- Setiap odometer baru atau servis baru memicu perhitungan ulang tanggal masuk zona merah tiap komponen, dan notifikasi lama dibatalkan lalu dijadwalkan ulang.
- Notifikasi muncul pada tanggal tersebut pukul 08:00 waktu lokal, tanpa membuka aplikasi, menyebut nama motor dan komponen.
- Jika komponen sudah merah saat KM diinput, notifikasi muncul langsung (sekali per komponen sampai di-reset).
- Izin notifikasi diminta dengan sopan; jika ditolak, aplikasi tetap jalan dan menjelaskan dampaknya.
- Logika penjadwalan (hitung tanggal) punya unit test.

#### F7. Chatbot Diagnosa (AI Assistant)
**Kriteria selesai:**
- Tampilan seperti chat bubble; pengguna mengetik keluhan, AI membalas dugaan penyebab dan saran.
- AI diberi peran ahli mekanik motor matic dan konteks motor aktif (model, KM sekarang, status komponen).
- Setiap jawaban disertai pengingat singkat bahwa ini dugaan dan perlu dicek bengkel untuk masalah serius; pertanyaan di luar topik motor ditolak dengan sopan.
- Ada status mengetik/loading, pesan gagal yang ramah saat offline atau API error, dan batas panjang pesan.
- **Kunci Groq disimpan di server perantara** (secret Cloudflare Workers), bukan di dalam aplikasi/APK. Pengguna tidak mengisi kunci dan layar Chat langsung siap dipakai. Build memakai URL server lewat `--dart-define-from-file` (`CHAT_PROXY_URL`). Server menyimpan prompt sistem, membatasi panjang pesan 300 karakter, dan membatasi laju (15 pesan/menit per IP dan 300 pesan/hari).
- Berjalan 100% gratis tanpa kartu kredit: tidak ada layanan yang membutuhkan Blaze atau langganan berbayar.
- Hemat kuota gratis: batas panjang pesan (300 karakter), hanya 10 pesan terakhir termasuk pesan baru yang dikirim sebagai konteks, tombol kirim nonaktif saat menunggu jawaban.
- Saat kuota atau batas laju tercapai, tampil pesan ramah ("coba lagi nanti"), bukan error teknis.
- Riwayat chat cukup di memori sesi (tidak disimpan permanen pada versi ini).

#### F8. Laporan Bulanan PDF
**Kriteria selesai:**
- Halaman Laporan menampilkan total pengeluaran servis bulan terpilih (mis. "Pengeluaran September: Rp 150.000") dan bisa berganti bulan.
- Tombol "Unduh Laporan PDF" membuat PDF berisi tabel riwayat satu baris per kunjungan (tanggal, ringkasan item seperti "Oli Mesin (diganti), V-Belt (dibersihkan), Roller (diganti)", bengkel, total biaya) dan total bulan.
- File bisa dibuka atau dibagikan dari HP (cara simpan mengikuti aturan penyimpanan Android, diputuskan di rencana).
- Bulan tanpa data menampilkan pesan yang jelas, bukan PDF kosong.
- Perhitungan total punya unit test.

#### F9. Kelola Profil & Pengaturan
**Kriteria selesai:**
- Menu ⚙️ di Beranda punya "Profil & Pengaturan" yang membuka halaman `/profile`.
- Pengguna bisa mengubah nama tampilan (2–40 karakter); email tampil tetapi tidak bisa diubah.
- Ganti kata sandi meminta kata sandi lama; kata sandi baru minimal 8 karakter, berisi huruf dan angka, dan harus berbeda dari yang lama. Ada tombol kirim email reset kata sandi.
- Saklar "Pengingat servis" menyalakan/mematikan notifikasi lokal F6 untuk semua motor; pilihan tersimpan di `users/{uid}.notificationsEnabled`.
- Tidak ada pengaturan kunci API Groq di halaman ini; kunci dipegang server perantara (F7).
- Tombol keluar dengan konfirmasi; pengguna biasa bisa menghapus akunnya sendiri (wajib kata sandi; menghapus semua motor dan sub-koleksinya, dokumen profil, lalu akun Auth).
- Tampilan admin berbeda: judul "Profil & Pengaturan Admin", lencana "Admin", bagian "Panel Admin", dan tanpa tombol hapus akun.
- Validasi nama dan kata sandi punya unit test; perbedaan tampilan admin/pengguna punya widget test.

#### F10. Admin Kelola Pengguna
**Kriteria selesai:**
- Akun menjadi admin bila ada dokumen `admins/{uid}` (dibuat manual di Firebase Console; tidak ada pendaftaran admin dari aplikasi).
- Halaman `/admin` hanya untuk admin; akun lain melihat pesan "Halaman ini khusus admin."
- Admin melihat jumlah akun (total, aktif, nonaktif), daftar pengguna (nama, email, tanggal daftar, status berupa teks), dan bisa mencari berdasarkan nama/email.
- Admin bisa menonaktifkan dan mengaktifkan kembali akun lain (dengan konfirmasi), tetapi tidak akun sendiri.
- Akun nonaktif melihat layar "Akun dinonaktifkan" dan rules menolak akses ke data motornya.
- Batas paket Spark: admin tidak bisa menghapus akun Auth pengguna lain (butuh Admin SDK/Cloud Functions). Pengguna baru muncul di daftar setelah membuka aplikasi versi ini sekali.
- Rules diuji di Firebase Emulator (`pengujian/k6/security.js`, kasus 12–27).

### 5.1 Layar
Halaman Profil & Pengaturan (F9) dan Kelola Pengguna (F10) **tidak punya desain Stitch**; keduanya memakai komponen tema dari `docs/DESIGN.md`. Tata letak layar lain mengikuti `docs/design/` (10 layar; lihat `docs/design/SCREENS.md` untuk peta layar ke fitur dan daftar elemen yang belum ada di SPEC). Tampilan meniru desain, tetapi fitur hanya yang ada di SPEC ini: elemen desain tanpa fitur di SPEC **dihilangkan dari layar** (bukan tombol mati atau placeholder).

---

## 6. Kebutuhan Non-Fungsional

- **Performa:** dashboard tampil kurang dari 2 detik; gulir dan carousel lancar di HP kelas menengah.
- **Offline:** dashboard, odometer, dan riwayat tetap bisa dipakai tanpa internet (Firestore offline persistence). Menyimpan data saat offline juga bisa: data langsung tersimpan di HP, tampil di layar, lalu dikirim ke Firestore otomatis saat internet tersambung (termasuk kalau aplikasi ditutup dulu). Batasnya: login pertama dan Chat AI tetap butuh internet, dan HP yang belum pernah membuka aplikasi ini tidak punya salinan data untuk ditampilkan.
- **Keamanan:** security rules, tidak ada rahasia di repositori, validasi semua input.
- **Aksesibilitas:** kontras memadai, teks mengikuti ukuran font sistem, target sentuh ≥ 48dp.
- **Lokalisasi:** seluruh teks bahasa Indonesia; format rupiah dan tanggal `id_ID`.

## 7. Strategi Pengujian

- **Unit test:** seluruh fungsi di `core/` (persen, warna, rata-rata harian, tanggal zona merah, total laporan).
- **Widget test:** kartu kesehatan (warna dan teks per kondisi), form servis (validasi).
- **Uji manual di HP asli:** tiap fitur sesuai daftar cek di PANDUAN.

## 8. Risiko dan Mitigasi

| Risiko | Mitigasi |
|--------|----------|
| Kunci Groq terbaca dari APK | Kunci disimpan sebagai secret di server perantara, tidak pernah masuk APK/repositori; batasi kuota di konsol Groq dan rotasi bila bocor |
| Kuota gratis Groq habis atau berubah | Batasi panjang pesan, konteks, dan laju di server perantara; pesan ramah saat limit; opsi model/kunci lain nanti jika pengguna bertambah |
| Interval komponen tidak akurat | Bisa diubah pengguna; tampilkan catatan "sesuaikan dengan buku manual" |
| Notifikasi tidak muncul (penghemat baterai HP tertentu) | Beri panduan di aplikasi; uji di HP asli |
| Scope terlalu besar | Satu fitur per tahap; selesai F1 sampai F5 dulu sebagai inti |
| Aturan penyimpanan file Android berubah-ubah | Putuskan di rencana, uji di HP asli |

## 9. Kriteria Keberhasilan

- F1 sampai F10 berjalan di HP asli tanpa crash.
- Pengguna baru bisa menambah motor dan melihat dashboard dalam kurang dari 2 menit.
- Cakupan test pada fungsi di `core/` minimal 80%.
- Tidak ada rahasia di repositori.

## 10. Urutan Pengerjaan

Scaffolding + Firebase → Tema dari desain → F1 → F2 → F3 → F4 → F5 → F6 → F7 → F8 → F9 → F10 → Verifikasi akhir → Persiapan rilis (opsional).

## 11. Keputusan Terbuka

- Interval default dan ambang warna (bagian 2.1) masih asumsi; verifikasi dengan buku manual motor.
- Rilis publik: App Check produksi (di Android memakai Play Integrity) dan apakah kuota gratis Groq cukup; mungkin perlu kunci/kuota tambahan. Cek ketentuan penggunaan data pada tier gratis sebelum rilis.
- Apakah rilis publik butuh fitur tambahan (kebijakan privasi); lihat Tahap 12 di panduan. Hapus akun sendiri sudah ada di F9.
