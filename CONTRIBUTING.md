# Panduan Kontribusi MotoCare

Dokumen ini untuk dua jenis orang:

- **Anda yang baru clone repo ini** dan ingin aplikasinya jalan di HP.
- **Anda yang ingin menyumbang kode** (memperbaiki bug, menambah fitur).

Ikuti dari atas ke bawah. Semua perintah diketik di terminal, dijalankan dari folder `motocare`.

---

## 1. Yang harus terpasang dulu

| Perangkat lunak | Cara cek | Catatan |
|---|---|---|
| Flutter SDK | `flutter --version` | Proyek ini dibuat dengan Flutter 3.47.x (stable) |
| Android SDK | `flutter doctor` | Ikuti saran yang muncul sampai hijau |
| Git | `git --version` | |
| HP Android asli | `flutter devices` | USB debugging harus aktif |

Proyek ini **tidak butuh emulator**. Justru lebih baik pakai HP asli, karena notifikasi dan penyimpanan offline hanya bisa diuji dengan benar di perangkat nyata.

Belum punya Flutter? Ikuti panduan resmi untuk [Linux](https://docs.flutter.dev/get-started/install/linux) atau [Windows](https://docs.flutter.dev/get-started/install/windows).

### HP tidak muncul di `flutter devices`?

1. **Setelan → Tentang ponsel →** ketuk **Nomor bentukan** 7 kali, lalu **Opsi pengembang → Debugging USB** nyalakan.
2. Setelah kabel dicolok, ubah mode USB di notifikasi HP dari *Mengisi daya* ke **Transfer file**.
3. Terima pop-up **Izinkan debugging USB?** (centang *Selalu izinkan*).
4. Masih tidak muncul? Ganti kabel — banyak kabel hanya untuk mengecas, tidak bisa kirim data.

Di Windows, `adb` biasanya tidak ada di PATH. Panggil langsung dari SDK:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices
```

---

## 2. Quickstart (5 menit)

Kalau Anda sudah punya akses ke project Firebase `motocare-d902e`:

```bash
git clone https://github.com/MasApis/motocare.git
cd motocare
flutter pub get
flutterfire configure                          # membuat 2 file rahasia (lihat bagian 3)
cp dart_defines.example.json dart_defines.json # lalu isi kunci Groq Anda di file itu
flutter run --dart-define-from-file=dart_defines.json
```

Setelah aplikasi terbuka, **dashboard kemungkinan masih kosong**. Itu bukan bug: token App Check Anda belum didaftarkan. Kerjakan [bagian 4](#4-app-check-sekali-pasang-tidak-dipikir-lagi) sekali saja, lalu jalankan ulang aplikasinya.

Kalau muncul error di salah satu langkah, lompat ke [tabel error](#10-error-yang-sering-muncul). Hampir semua masalah awal berasal dari bagian 3 dan 4 di bawah.

> **Tidak punya akses ke project `motocare-d902e`?** Minta diundang dulu (lihat [2a](#2a-minta-akses-ke-project-firebase)). Kalau tidak bisa, pakai project Firebase sendiri: [Lampiran A](#lampiran-a-memakai-project-firebase-sendiri).

### 2a. Minta akses ke project Firebase

Anggota tim harus memakai project yang **sama** (`motocare-d902e`). Kalau masing-masing memakai project sendiri, akun dan data tidak tersambung antar anggota.

1. **Pemilik project** membuka Firebase Console → ⚙️ **Project settings → Users and permissions → Add member**, mengisi email Anda, peran **Editor**.
2. **Anda** menerima undangan dari email.
3. Pastikan Firebase CLI login dengan **email yang diundang** — bukan email lain (misalnya email kampus):

   ```bash
   firebase login:list
   ```

   Kalau beda:

   ```bash
   firebase login:add                   # login dengan email yang diundang
   firebase login:use email@anda.com    # jadikan akun aktif
   ```

4. Cek aksesnya. `motocare-d902e` harus muncul di daftar:

   ```bash
   firebase projects:list
   ```

5. Kirim **debug token App Check** HP Anda ke pemilik project lewat chat pribadi (bukan grup, bukan GitHub), atau daftarkan sendiri ([bagian 4](#4-app-check-sekali-pasang-tidak-dipikir-lagi)).

---

## 3. File rahasia (paling sering bikin gagal)

Repo ini **sengaja tidak menyimpan** empat file ini. Tanpa ketiganya yang pertama, aplikasi gagal jalan.

| File | Untuk apa | Didapat dari |
|---|---|---|
| `android/app/google-services.json` | Menghubungkan aplikasi Android ke Firebase | `flutterfire configure` |
| `lib/firebase_options.dart` | Alamat & kunci project untuk kode Dart | `flutterfire configure` |
| `dart_defines.json` | Kunci API Groq untuk fitur Chat AI | Dibuat sendiri (lihat [3b](#3b-kunci-groq-tidak-tersimpan-di-aplikasi)) |
| `android/key.properties` | Tanda tangan APK rilis | Dibuat sendiri (hanya perlu saat build rilis) |

Kabar baiknya: **dua yang pertama dibuat otomatis.** File `firebase.json` di repo sudah menyimpan daftar project dan app ID, jadi cukup satu perintah:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

Perintah itu akan menanyakan project mana yang dipakai. Pilih `motocare-d902e`, lalu platform **Android** saja. Atau langsung tanpa pertanyaan:

```bash
flutterfire configure --project=motocare-d902e --platforms=android
```

> Di Windows, kalau `flutterfire` tidak dikenali, jalankan lewat jalur lengkapnya: `& "$env:LOCALAPPDATA\Pub\Cache\bin\flutterfire.bat" configure ...`

**Cek project-nya benar.** Kedua file harus menyebut `motocare-d902e`:

```bash
grep projectId lib/firebase_options.dart
grep project_id android/app/google-services.json
```

Kalau yang tertulis project lain, aplikasi tetap jalan tapi data tidak pernah terkirim (lihat [tabel error](#10-error-yang-sering-muncul)). Jalankan ulang `flutterfire configure` dengan project yang benar, lalu **hentikan dan jalankan ulang** aplikasi (hot reload `r` tidak cukup).

`flutterfire configure` juga menulis ulang `firebase.json` menjadi satu baris panjang, walau isinya sama. Kembalikan supaya tidak ikut ter-commit:

```bash
git checkout -- firebase.json
```

Setelah selesai, pastikan kedua file benar-benar ada:

```bash
ls android/app/google-services.json lib/firebase_options.dart
```

Kalau file-file itu tidak muncul, `flutter run` akan berhenti dengan pesan seperti:

```
Exception: Gradle build failed. File google-services.json is missing.
```

`flutterfire configure` **aman dijalankan berkali-kali.** Kalau ada yang rusak, jalankan lagi.

### Kalau tidak bisa pakai `flutterfire configure`

Salin contoh yang sudah disiapkan:

```bash
cp lib/firebase_options.example.dart lib/firebase_options.dart
```

Lalu isi semua tulisan `GANTI_...` dengan nilai dari **Firebase Console → Project Settings → General → Your apps**.

Untuk `google-services.json`, unduh dari halaman yang sama: **Project Settings → Your apps → pilih app Android → Download google-services.json**.

**Jangan pernah** men-commit ketiga file itu. Semuanya sudah masuk `.gitignore`, jadi Anda tidak perlu khawatir — cukup jangan paksa dengan `git add -f`.

### 3b. Kunci Groq tidak tersimpan di aplikasi

Fitur Chat AI butuh kunci dari [Groq Console](https://console.groq.com/keys). Ada dua cara kunci masuk ke aplikasi:

| Cara | Untuk siapa | Kunci ikut di APK? |
|---|---|---|
| **Diisi pengguna di layar Chat AI** | APK yang dibagikan / rilis | **Tidak** |
| `--dart-define-from-file=dart_defines.json` | Pengembangan di HP sendiri | Ya |

**Cara utama (dipakai build publik):** kunci ditempel pengguna di layar Chat AI, lalu disimpan terenkripsi di perangkat lewat `flutter_secure_storage` (Android Keystore). Kode membacanya di `lib/features/chatbot/services/api_key_store.dart`. Kalau belum ada, layar Chat menampilkan ajakan *"Chat AI butuh kunci API"* — bukan error teknis.

**Cara pengembangan:** `dart_defines.json` masih didukung sebagai nilai cadangan, karena lebih cepat daripada menempel kunci tiap kali install ulang. Kunci dari flag ini dibaca lewat `String.fromEnvironment`, yang nilainya **diketahui saat kompilasi** — artinya kunci itu **ditempel ke dalam APK saat build**.

Konsekuensinya kalau memakai cara pengembangan:

1. **Harus disertakan setiap kali build.** Kalau lupa, chatbot menampilkan panduan mengatur kunci.
2. **Kunci bisa diambil orang dari APK Anda.** Siapa pun yang memegang file APK bisa mengeluarkannya dengan alat sederhana.

Karena itu, simpan kunci di satu file yang tidak masuk repo:

```bash
cp dart_defines.example.json dart_defines.json
```

Isi `dart_defines.json`:

```json
{
  "GROQ_API_KEY": "gsk_kunci_asli_anda_disini"
}
```

Lalu selalu jalankan dengan:

```bash
flutter run --dart-define-from-file=dart_defines.json
```

File `dart_defines.json` sudah tercantum di `.gitignore`. **Jangan hapus baris itu**, dan jangan pakai `git add -f` untuk file tersebut.

> **Jangan bagikan APK hasil build Anda yang berisi kunci Groq.** Untuk dibagikan, build **tanpa** `--dart-define-from-file`. Pengguna mengisi kuncinya sendiri di layar Chat AI, jadi kuota Anda tidak terpakai dan kunci Anda tidak pernah keluar dari HP Anda.

---

## 4. App Check: sekali pasang, tidak dipikir lagi

MotoCare memakai **Firebase App Check**. Fungsinya memastikan permintaan ke Firestore datang dari aplikasi asli, bukan dari skrip orang lain.

Saat mode debug, App Check memakai **debug token**: kode acak yang dibuat otomatis oleh aplikasi di HP Anda. Token ini **harus didaftarkan** dulu di Firebase Console. Kalau belum, semua permintaan ke Firestore ditolak dan dashboard tampak kosong tanpa penjelasan.

### 4a. Lihat token Anda

1. Colok HP, pastikan terdeteksi:

   ```bash
   flutter devices
   ```

2. Jalankan aplikasi:

   ```bash
   flutter run --dart-define-from-file=dart_defines.json
   ```

3. Buka terminal kedua, lalu:

   ```bash
   adb logcat -s com.google.firebase.appcheck.debug.internal.DebugAppCheckProvider
   ```

   Jika tidak muncul apa-apa, nyalakan dulu log detailnya:

   ```bash
   adb shell setprop log.tag.com.google.firebase.appcheck.debug.internal.DebugAppCheckProvider VERBOSE
   ```

   Lalu tutup dan buka lagi aplikasinya. Anda akan melihat:

   ```
   D DebugAppCheckProvider: Firebase App Check debug token:
                              xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
   ```

   **Salin token itu.**

   Cara lebih cepat: selama token belum terdaftar, log selalu mencetak peringatan berisi token itu di dalam tanda kurung:

   ```
   W DebugAppCheckProvider: Failed to exchange debug token (xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx). ...
   ```

4. Matikan lagi log detail supaya tidak berisik:

   ```bash
   adb shell setprop log.tag.com.google.firebase.appcheck.debug.internal.DebugAppCheckProvider 0
   ```

### 4b. Daftarkan tokennya

Lewat browser — **bukan lewat CLI**:

1. Buka [Firebase Console → App Check → Apps](https://console.firebase.google.com/project/motocare-d902e/appcheck/apps)
2. Cari kartu app `com.hdp.motocare`, klik menu **⋮** → **Manage debug tokens**
3. **Add debug token**
   - Name: nama bebas, misal `HP saya`
   - Token: tempel token dari langkah 4a
4. **Save**

> **Penting:** perintah `firebase appcheck:debugtokens:create` **tidak bisa** mendaftarkan token yang Anda tentukan. Perintah itu membuat token acak baru. Jadi jangan buang waktu di sana — pakai halaman web di atas.

### 4c. Kenapa token berubah

Token debug disimpan di dalam data aplikasi. Kalau aplikasi **di-uninstall** atau **data aplikasi dibersihkan**, tokennya hilang dan dibuat ulang. Artinya Anda harus mendaftarkannya lagi. Ini normal, bukan bug.

### 4d. Token debug tidak berlaku untuk APK rilis

Build rilis memakai **Play Integrity**, bukan debug token. APK rilis yang dipasang manual (sideload) biasanya **gagal** pemeriksaan ini.

**Tapi ini belum jadi masalah.** Status App Check di proyek `motocare-d902e` saat dokumen ini ditulis:

| Layanan | Enforcement |
|---|---|
| `firestore.googleapis.com` | **UNENFORCED** |
| `identitytoolkit.googleapis.com` (Auth) | **UNENFORCED** |
| `firebasestorage.googleapis.com` | UNENFORCED |

Selama masih `UNENFORCED`, APK rilis sideload tetap bisa membaca dan menulis data. Jadi APK rilis **aman dibagikan sekarang**.

Yang berubah kalau enforcement dinyalakan: APK rilis sideload akan tampak rusak (dashboard kosong) padahal kodenya benar. Jangan nyalakan enforcement kecuali aplikasi didistribusikan lewat **Google Play Store**.

> Cek sendiri statusnya sebelum rilis: **Firebase Console → App Check → APIs**. Kalau ada yang sudah *Enforced*, pastikan distribusinya lewat Play Store.

---

## 5. Aturan keamanan Firestore

Rules yang dipakai proyek ini sudah ada di `firestore.rules`: hanya pemilik `uid` yang bisa membaca dan menulis datanya.

**Jangan sekali-kali** memakai *test mode* Firebase (yang membuka database untuk siapa saja). Kalau database Anda masih test mode, pasang rules ini sekarang:

```bash
firebase login
firebase deploy --only firestore:rules
```

Atau lewat Console: **Firestore Database → Rules →** tempel isi `firestore.rules` **→ Publish**.

Detail tambahan ada di [`docs/FIRESTORE_RULES_SETUP.md`](docs/FIRESTORE_RULES_SETUP.md).

---

## 6. Aturan kerja (wajib dibaca sebelum kirim PR)

1. **Satu fitur per PR.** Jangan campur perbaikan bug dengan fitur baru. PR kecil lebih cepat ditinjau.
2. **Jangan menambah fitur di luar `docs/SPEC.md`.** Kalau punya ide, buka *issue* dulu. Ini bukan untuk membatasi — tapi supaya aplikasi tetap fokus pada satu masalah.
3. **`flutter analyze` harus bersih.** Nol peringatan, bukan "hanya satu-dua".
4. **`flutter test` harus lulus semua** (214 test saat dokumen ini ditulis).
5. **Tulis test** untuk logika baru di `lib/core/`, dan untuk perilaku widget yang penting.
6. **Ubah dulu, jalankan, baru lanjut.** Langkah kecil lebih mudah diperbaiki daripada satu perubahan besar.

Sebelum menyatakan selesai, jalankan:

```bash
flutter analyze
flutter test
```

Tempel hasil aslinya di deskripsi PR. Kalau ada yang gagal, katakan gagal.

### 6b. Branch per anggota dan merge otomatis

Setiap anggota bekerja di branch sendiri. Jangan push langsung ke `main`.

| Anggota | Peran | Branch |
|---|---|---|
| Fajri | UI/UX | `dev/fajri` |
| Pandu | UI/UX | `dev/pandu` |
| Jack | Frontend | `dev/jaki` |
| Pit | Frontend | `dev/pit` |
| Abdul | Backend | `dev/abdul` |
| Akbar | Database | `dev/akbar` |

Membuat branch sendiri (sekali saja):

```bash
git switch main
git pull
git switch -c dev/nama_kamu
git push -u origin dev/nama_kamu
```

Setiap kali kamu push ke branch `dev/...`, workflow [.github/workflows/auto-merge-dev.yml](.github/workflows/auto-merge-dev.yml) akan:

1. Membuat **Pull Request ke `main`** secara otomatis. Notifikasinya muncul di GitHub.
2. Menjalankan `flutter analyze` dan `flutter test`.
3. Jika keduanya lulus, PR **di-merge otomatis** ke `main`. Jika gagal atau bentrok (*conflict*), PR tetap terbuka. Perbaiki di branch-mu, lalu push lagi.

Sebelum mulai kerja setiap hari, ambil perubahan teman dari `main` supaya tidak bentrok:

```bash
git pull origin main
```

Syarat sekali pasang (dilakukan pemilik repo): **Settings → Actions → General → Workflow permissions** pilih *Read and write permissions* dan centang *Allow GitHub Actions to create and approve pull requests*.

---

## 7. Di mana "kebenaran" proyek ini disimpan

Kalau ragu tentang apa yang boleh dikerjakan, baca empat berkas ini. Ini sumber acuan, bukan saran.

| Berkas | Isinya | Kapan dibaca |
|---|---|---|
| [`docs/SPEC.md`](docs/SPEC.md) | Daftar fitur resmi, kriteria selesai | Sebelum mengerjakan fitur apa pun |
| [`docs/DESIGN.md`](docs/DESIGN.md) | Warna, font, ukuran, bentuk | Sebelum membuat atau mengubah tampilan |
| [`docs/design/SCREENS.md`](docs/design/SCREENS.md) | Peta layar desain → fitur | Sebelum membuat sebuah layar |
| [`docs/ERD.md`](docs/ERD.md) | Struktur data Firestore | Sebelum mengubah model atau skema |

Tampilan meniru desain di `docs/design/`, tapi **hanya fiturnya yang ada di SPEC**. Elemen desain yang fiturnya tidak ada di SPEC dihilangkan, bukan dijadikan tombol mati.

Data di desain (`Honda Vario 160`, `14.280 km`, `Rp 145.000`) hanya contoh. **Jangan di-hardcode.**

Kalau sebuah layar tidak ada di `docs/design/`, atau desainnya bertentangan dengan SPEC — berhenti dan tanya. Jangan menebak.

---

## 8. Konvensi kode

**Bahasa**
- Nama variabel, kelas, dan fungsi: bahasa Inggris.
- Teks di layar dan komentar: bahasa Indonesia.

**Struktur**

```
lib/core/                  fungsi murni + perhitungan (wajib punya unit test)
lib/features/<fitur>/models        kelas data (model)
lib/features/<fitur>/services      penyimpanan HP, notifikasi, PDF
lib/features/<fitur>/repositories  baca/tulis Firestore & API
lib/features/<fitur>/viewmodels    state layar (provider Riverpod)
lib/features/<fitur>/views         widget & halaman
lib/shared/                tema dan widget bersama
```

**Aturan yang paling sering dilanggar**

- **Widget tidak boleh memanggil Firestore langsung.** Selalu lewat viewmodel → repository.
- **Rumus perhitungan hanya di `lib/core/`.** Persen, warna status, rata-rata km/hari, tanggal zona merah. Jangan disalin ke widget.
- **Warna dan ukuran hanya di `lib/shared/`.** Jangan tulis `Color(0xFF...)` di dalam widget.
- **Uang disimpan sebagai integer rupiah**, bukan `double`, bukan string.
- **Format rupiah dan tanggal pakai locale `id_ID`.**
- **Hindari `dynamic`.** Pakai tipe yang jelas.
- **Target sentuh minimal 48dp.** Status jangan dibedakan hanya dengan warna — sertakan teks atau ikon.
- **Durasi dan gaya animasi hanya di `lib/shared/theme/app_motion.dart`.** Pakai `AppEntrance` (kartu muncul) dan `AppPressable` (efek tekan) dari `lib/shared/widgets/`. Animasi wajib mati bila `AppMotion.isReduced(context)` bernilai `true` (opsi *Hapus animasi* di HP).
- **Jangan pakai animasi yang berulang tanpa henti** (mis. titik berdenyut). `pumpAndSettle()` di widget test akan menunggu selamanya.
- **Teks dalam `Row` harus dibungkus `Expanded`/`Flexible`** bila panjangnya bisa berubah (tanggal, nama, badge). Uji di lebar 360 dp — garis kuning-hitam di HP berarti ada yang meluber.

Detail lengkap ada di [`AGENTS.md`](AGENTS.md).

---

## 9. Perintah sehari-hari

| Perintah | Gunanya |
|---|---|
| `flutter pub get` | Ambil paket setelah `pubspec.yaml` berubah |
| `flutter analyze` | Cek kode sebelum kirim PR |
| `flutter test` | Jalankan semua test |
| `flutter test test/core/` | Jalankan test satu folder saja |
| `flutter devices` | Lihat HP yang tersambung |
| `flutter run` | Jalankan di HP (`r` = hot reload, `R` = restart, `q` = keluar) |
| `flutter build apk --debug` | Bikin APK uji |
| `adb logcat -s flutter` | Lihat log aplikasi |

> **Catatan:** output `flutter run` sering tertahan di terminal. Kalau butuh log, jalankan `adb logcat` di terminal terpisah.

### Build rilis (hanya kalau perlu)

Butuh `android/key.properties` berisi lokasi keystore. Build debug (`flutter run`, `flutter build apk --debug`) **tidak** butuh berkas ini — pemeriksaannya hanya aktif saat yang diminta build rilis.

```properties
storePassword=...
keyPassword=...
keyAlias=...
storeFile=/jalur/lengkap/ke/keystore.jks
```

Lalu:

```bash
flutter build apk --release --dart-define-from-file=dart_defines.json
```

File `key.properties` dan `*.jks` **tidak boleh** masuk repo. Keduanya sudah di-`.gitignore`.

### Kenapa APK debug besar

APK debug ± 200 MB (terpasang ± 386 MB) karena membawa `kernel_blob.bin` (134 MB) — kode Dart mentah yang hanya dipakai mode debug — plus `libflutter.so` untuk tiga arsitektur prosesor (arm64, x86_64, armeabi-v7a), padahal HP Anda hanya memakai satu.

Hemat ± 70 MB saat testing:

```bash
flutter run --target-platform android-arm64
```

Atau untuk APK bersama:

```bash
flutter build apk --release --split-per-abi
```

Hasilnya 21–25 MB per APK, tergantung arsitektur. Bagikan yang `arm64-v8a`.

Cek arsitektur HP: `adb shell getprop ro.product.cpu.abi`.

Rincian angka dan peringatan Play Integrity ada di [README bagian 9](README.md#9-ukuran-apk).

---

## 9b. Membagikan aplikasi (demo atau rilis)

Bagian ini untuk Anda yang perlu membagikan APK ke orang lain — dosen, penguji, teman, atau publik — tanpa mengorbankan kunci pengembangan sendiri.

### Cara yang dianjurkan: tanpa kunci sama sekali

Build **tanpa** `--dart-define-from-file`. APK-nya tidak berisi kunci apa pun, jadi aman dibagikan ke siapa saja. Pengguna mengisi kunci Groq miliknya sendiri di layar Chat AI (sekali saja, disimpan di HP).

```bash
flutter build apk --release --split-per-abi
```

| Keuntungan | Penjelasan |
|---|---|
| Kunci Anda tidak pernah keluar | Tidak ada yang bisa diambil dari APK |
| Kuota Anda tidak terpakai | Setiap pengguna memakai kuota gratisnya sendiri |
| Tidak perlu build ulang | APK yang sama bisa dipakai selamanya |
| Tidak ada kunci yang perlu dicabut | Tidak ada yang bocor karena tidak ada yang disimpan |

### Cara lama: menempelkan kunci demo di dalam APK

Masih bisa dipakai kalau Anda ingin penguji langsung bisa mencoba Chat AI tanpa mengatur kunci. Risikonya: siapa pun yang memegang APK bisa mengambil kunci itu.

Buat kunci **baru** di [console.groq.com/keys](https://console.groq.com/keys), beri nama `demo`. Jangan pakai kunci harian Anda. Simpan di salah satu nama ini (keduanya sudah di-`.gitignore`):

```bash
dart_defines.json        # paling sederhana
dart_defines.demo.json   # kalau ingin memisahkan dari kunci harian
```

> **Jangan** menyimpan kunci di nama lain seperti `kunci.json` atau `defines.json` — nama itu **tidak** di-`.gitignore`, sehingga `git add .` bisa memasukkannya ke repo. Kalau ragu, cek dengan `git check-ignore -v namafile.json`.

Build-nya:

```bash
flutter build apk --release --split-per-abi \
  --dart-define-from-file=dart_defines.demo.json
```

Hasilnya tiga file di `build/app/outputs/flutter-apk/`:

| File | Ukuran | Untuk |
|---|---|---|
| `app-arm64-v8a-release.apk` | ± 23 MB | HP modern — **ini yang dibagikan** |
| `app-armeabi-v7a-release.apk` | ± 21 MB | HP lama 32-bit |
| `app-x86_64-release.apk` | ± 25 MB | Emulator — jangan dibagikan |

### Memasang ke HP sendiri

APK release ditandatangani kunci berbeda dari APK debug, jadi harus uninstall dulu:

```bash
adb uninstall com.hdp.motocare
adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

> Setelah uninstall, **token App Check hilang** dan dibuat ulang. Kalau nanti kembali memakai `flutter run`, tokennya berbeda dan harus didaftarkan lagi ([bagian 4](#4-app-check-sekali-pasang-tidak-dipikir-lagi)). Data Anda aman — tersimpan di Firestore, bukan di HP.

### Sebelum dan sesudah demo

**Sebelum:**
- Cek status App Check di **Console → App Check → APIs**. Kalau ada yang *Enforced*, APK sideload tidak akan bisa baca data.
- **Jangan** nyalakan enforcement selama masih membagikan APK secara manual.
- Uji chat AI sekali dengan kunci demo, dari HP yang berbeda kalau bisa.

**Sesudah:**
- Cabut kunci demo di [console.groq.com/keys](https://console.groq.com/keys).
- Kalau kuota gratis Groq habis di tengah demo, **semua fitur lain tetap jalan** — hanya tab Chat AI yang menampilkan pesan batas kuota. Karena itu taruh demo Chat AI di **akhir** presentasi.

### Yang tetap berisiko

Kunci di dalam APK bisa diambil orang. Untuk demo kelas risikonya kecil, tapi **jangan** unggah APK berisi kunci ke tempat publik (GitHub Release, Google Drive terbuka, Play Store). Untuk apa pun yang publik, build tanpa kunci:

```bash
flutter build apk --release --split-per-abi
```

Aplikasi tetap jalan penuh; hanya Chat AI yang meminta konfigurasi.

### Merilis lewat GitHub Release

1. Pastikan `flutter analyze` bersih dan `flutter test` lulus semua.
2. Naikkan versi di `pubspec.yaml` (`version: 1.2.0+3` — angka setelah `+` harus selalu bertambah).
3. Build tanpa kunci: `flutter build apk --release --split-per-abi`
4. Buat checksum supaya pengunduh bisa memverifikasi file:
   ```bash
   cd build/app/outputs/flutter-apk && sha256sum app-arm64-v8a-release.apk app-armeabi-v7a-release.apk > SHA256SUMS.txt
   ```
5. Buat tag dan dorong: `git tag v1.2.0 && git push origin v1.2.0`
6. Di GitHub: **Releases → Draft a new release** → pilih tag → unggah kedua APK + `SHA256SUMS.txt`
7. Tulis di catatan rilis: cara memasang, cara mengisi kunci Groq, dan bahwa APK GitHub **tidak diperbarui otomatis**.

> **Jangan** nyalakan enforcement App Check selama rilis masih lewat GitHub. APK sideload memakai Play Integrity dan akan gagal pemeriksaan begitu enforcement aktif — dashboard jadi kosong.

---

## 10. Error yang sering muncul

| Gejala | Penyebab | Solusi |
|---|---|---|
| Dashboard kosong, log ada `403` atau `PERMISSION_DENIED` | Token App Check belum didaftarkan | Ulangi [bagian 4](#4-app-check-sekali-pasang-tidak-dipikir-lagi) |
| `File google-services.json is missing` | `flutterfire configure` belum dijalankan | Bagian 3 |
| `firebase_options.dart` tidak ditemukan | Sama seperti di atas | Bagian 3 |
| Tanggal muncul `November 12, 2026` (bahasa Inggris) | `initializeDateFormatting('id_ID')` tidak dijalankan | Pastikan `main()` masih memanggilnya; jangan dihapus |
| `Helvetica has no Unicode support` saat buat PDF | Ada karakter non-Latin di teks yang dicetak | Pakai `rupiah()` dari `lib/core/`; jangan pakai simbol aneh di nama bengkel |
| Notifikasi pukul 08:00 tidak muncul | Izin "Alarm & pengingat" belum diizinkan | Pengaturan HP → Aplikasi → MotoCare → izin Alarm & pengingat |
| Notifikasi tidak muncul sama sekali | Izin notifikasi ditolak | Pengaturan HP → Aplikasi → MotoCare → Notifikasi |
| "KM baru tidak boleh lebih kecil dari KM terakhir" | Memang validasi, bukan bug | Isi odometer ≥ angka terakhir |
| Chat AI menampilkan "butuh kunci API" | Pengguna belum mengisi kunci di layar Chat AI | Tekan **Atur Kunci API**, tempel kunci dari [console.groq.com/keys](https://console.groq.com/keys). Lihat [3b](#3b-kunci-groq-tidak-tersimpan-di-aplikasi) |
| Chat AI bilang kunci tidak valid | Kunci Groq salah atau sudah dicabut | Buat kunci baru di [console.groq.com/keys](https://console.groq.com/keys) |
| Data tidak muncul di HP baru atau setelah install ulang | Salinan lokal Firestore hanya ada di HP yang pernah membuka aplikasi | Buka sekali dengan internet, setelah itu bisa dipakai offline |
| Catatan bertanda "Menunggu dikirim" lama hilang | Belum terkirim ke server | Tunggu internet tersambung; penanda hilang sendiri |
| "Menunggu dikirim" **tidak pernah** hilang padahal internet lancar | Server menolak atau tujuan salah | Baca log: `adb logcat -d \| grep -E "Firestore\|AppCheck"`, lalu cocokkan dengan dua baris di bawah |
| Log: `The database (default) does not exist for project <nama>` | `firebase_options.dart` menunjuk project lain, atau database Firestore belum dibuat di project itu | Cek `grep projectId lib/firebase_options.dart`. Harus `motocare-d902e`; kalau bukan, ulangi [bagian 3](#3-file-rahasia-paling-sering-bikin-gagal) |
| Log: `Failed to exchange debug token (xxxx...)` | Token App Check belum didaftarkan di project yang dipakai | Daftarkan kode di dalam tanda kurung itu ([bagian 4b](#4b-daftarkan-tokennya)) |
| `android/key.properties tidak ditemukan` saat `flutter run` | Repo versi lama — pemeriksaan keystore ikut jalan di build debug | `git pull`; versi sekarang hanya memeriksa saat build rilis |
| `firebase projects:list` tidak memuat `motocare-d902e` | Undangan belum diterima, atau CLI login dengan email lain | Lihat [2a](#2a-minta-akses-ke-project-firebase) |
| HP tidak muncul di `flutter devices` | USB debugging mati, mode USB masih *Mengisi daya*, atau kabel hanya untuk cas | Lihat [bagian 1](#hp-tidak-muncul-di-flutter-devices) |
| `adb : The term 'adb' is not recognized` (Windows) | `platform-tools` tidak ada di PATH | Pakai jalur lengkap `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe` |
| Garis kuning-hitam bertuliskan `OVERFLOWED BY ... PIXELS` | Isi `Row` lebih lebar dari layar | Bungkus teks dengan `Expanded`/`Flexible`, atau pindahkan elemen ke baris baru |
| Perubahan di `docs/` tidak ikut ter-commit | `.gitignore` memuat `docs/*` | `git add -f docs/nama_file.md` |
| `flutter analyze` bersih tapi `flutter test` gagal | Test lama menyesuaikan perilaku lama | Perbaiki kodenya, bukan testnya — kecuali memang perilakunya sengaja diubah |

---

## 11. Checklist sebelum kirim PR

- [ ] `flutter analyze` — **No issues found!**
- [ ] `flutter test` — **All tests passed!**
- [ ] Sudah dicoba di HP Android asli, bukan hanya di emulator
- [ ] Tidak ada kunci API, password, atau isi `google-services.json` di diff
- [ ] Fitur yang dikerjakan ada di `docs/SPEC.md`
- [ ] Kalau mengubah tampilan: nilai warna/ukuran diambil dari `lib/shared/`, tidak ditulis di widget
- [ ] Kalau mengubah skema data atau rumus: `docs/SPEC.md` ikut diperbarui
- [ ] Tidak ada file sementara, `print()` debug, atau kode mati yang tertinggal
- [ ] Pesan commit jelas: `fix: ...`, `feat: ...`, atau `docs: ...`

Cek cepat kalau curiga ada rahasia yang ikut:

```bash
git diff --cached | grep -iE "AIza|gsk_|password|secret|api[_-]?key"
```

Kalau ada hasil, **jangan commit**. Hapus dulu.

---

## Lampiran A: memakai project Firebase sendiri

Kalau Anda tidak punya akses ke `motocare-d902e` dan tidak bisa diundang ([2a](#2a-minta-akses-ke-project-firebase)):

1. Buat project baru di [Firebase Console](https://console.firebase.google.com/) — pakai paket **Spark** (gratis, tanpa kartu kredit).
2. **Authentication → Sign-in method →** aktifkan **Email/Password**.
3. **Firestore Database → Create database**. Pilih mode produksi (bukan test mode).
4. **Project Settings → General → Your apps → Add app → Android**. Isi package name sesuai `applicationId` di `android/app/build.gradle.kts` (saat ini `com.hdp.motocare`). Kalau Anda menggantinya, ganti juga di file itu.
5. Jalankan `flutterfire configure` dan pilih project baru Anda.
6. Deploy rules: `firebase deploy --only firestore:rules`
7. Daftarkan debug token App Check ([bagian 4](#4-app-check-sekali-pasang-tidak-dipikir-lagi)).

Paket Spark cukup untuk semua fitur di proyek ini. Kalau ada langkah di Console yang meminta upgrade ke Blaze atau kartu kredit, **berhenti** — proyek ini tidak membutuhkannya.

---

## Lampiran B: daftar berkas rahasia

Agar tidak ragu, ini daftar lengkap yang **tidak boleh** masuk repo:

```
android/app/google-services.json
android/key.properties
lib/firebase_options.dart
dart_defines.json
*.jks
*.keystore
.env
```

Semuanya sudah tercantum di `.gitignore`. Kalau Anda membuat berkas rahasia dengan nama lain, tambahkan sendiri ke `.gitignore`.
