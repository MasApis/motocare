# Naskah Presentasi Pengujian Phase 4: MotoCare

Urutan: **Fajri → Pandu → Jack → Pit → Abdul → Akbar**.

Setiap orang punya file `.bat` di folder `pengujian/`. Klik dua kali file milikmu dan alat ujinya langsung berjalan. File kode yang perlu ditunjuk juga terbuka sendiri di VS Code pada baris yang tepat.

Tanda **[TUNJUK]** artinya arahkan kursor atau sorot baris itu di VS Code sambil bicara.

## Persiapan sebelum presentasi (10 menit sebelumnya)

1. Colok HP ke laptop lewat kabel USB, lalu nyalakan **USB debugging**.
2. Buka folder proyek di VS Code.
3. Coba klik `6_akbar_database.bat` sekali. Run pertama bisa lama karena Firebase mengunduh emulator. Setelah itu tutup jendelanya.
4. Abdul: kalau kunci Groq sudah ada, buka Command Prompt lalu jalankan `set GROQ_API_KEY=kunci_kalian` sebelum menjalankan `5_abdul_backend.bat` dari jendela yang sama.

| Orang | Klik file ini | Yang otomatis jalan |
|---|---|---|
| Fajri | `1_fajri_uiux.bat` | Membuka file halaman, lalu menjalankan MotoCare di HP |
| Pandu | `2_pandu_uiux.bat` | Membuka file tombol dan status, test widget, lalu demo teks besar di HP |
| Jack | `3_jack_frontend.bat` | Membuka validasi KM dan test-nya, lalu `flutter analyze` dan `flutter test` |
| Pit | `4_pit_frontend.bat` | Menjalankan MotoCare mode profile di HP, lalu tekan `v` untuk membuka DevTools |
| Abdul | `5_abdul_backend.bat` | Membuka kode Groq, Gradle, dan Manifest, lalu build rilis bertanda tangan dan uji Groq |
| Akbar | `6_akbar_database.bat` | Membuka rules, lalu menyalakan emulator, uji keamanan, dan load test |

---

## 1. Fajri (UI/UX): Pembuka dan Uji Tampilan di HP

**Demo:** klik `1_fajri_uiux.bat`. Aplikasi akan terbuka di HP. Laporan: hal. 4–6, Lampiran Gambar 2–10.

> Assalamualaikum. Kami kelompok MotoCare akan memaparkan hasil Phase 4, Quality Engineering dan Release Candidate. MotoCare adalah aplikasi Android untuk pemilik motor matic: memantau kondisi komponen, mencatat KM dan servis, memberi pengingat, membuat laporan PDF, dan chat dengan MotoAI.
>
> Pengujian kami lakukan di HP asli, Samsung Galaxy S25 dengan Android 17, bukan emulator.
>
> Bagian saya adalah uji tampilan. Pertama, kami memeriksa daftar halaman aplikasi.
> **[TUNJUK]** [lib/main.dart baris 88](../lib/main.dart#L88): di sini semua rute halaman didaftarkan memakai go_router, yaitu `/`, `/login`, `/vehicles/edit/:id`, `/service/add`, `/service/history`, `/reports`, dan `/chat`.
> Di [baris 75](../lib/main.dart#L75) ada fungsi `redirect`. Pengguna yang belum login otomatis diarahkan ke halaman login.
>
> Perpindahan halaman memakai menu bawah.
> **[TUNJUK]** [lib/shared/widgets/app_bottom_nav_bar.dart baris 37](../lib/shared/widgets/app_bottom_nav_bar.dart#L37): menu Beranda, Catat, Laporan, Chat AI, dan Riwayat. Menu ini dipasang di Beranda pada [dashboard_screen.dart baris 368](../lib/features/dashboard/views/dashboard_screen.dart#L368).
>
> Lalu kami buka setiap halaman di HP. **[Tunjukkan HP: buka Beranda → Perbarui KM → Catat → Laporan → Chat AI → Riwayat.]**
> Halaman Beranda dibangun oleh kelas `DashboardScreen` di [dashboard_screen.dart baris 36](../lib/features/dashboard/views/dashboard_screen.dart#L36). Dialog Perbarui KM ada di kelas `UpdateOdometerDialog` di [update_odometer_dialog.dart baris 18](../lib/features/odometer/views/update_odometer_dialog.dart#L18).
>
> Hasilnya, ketujuh halaman tampil dengan benar memakai data asli. Contohnya, KM 180.000 dan perkiraan 30 km per hari di Beranda sesuai data. Screenshot-nya ada di Lampiran Gambar 2 sampai 10.

**Jika ditanya "kenapa tidak daftar akun baru di HP?"**
→ "Supaya data akun pengujian tidak berubah, Pak/Bu. Alur daftar sampai setup motor sudah diuji otomatis di [test/features/vehicles/vehicle_usage_form_test.dart baris 153](../test/features/vehicles/vehicle_usage_form_test.dart#L153), dan hasilnya lulus."

---

## 2. Pandu (UI/UX): Aksesibilitas

**Demo:** klik `2_pandu_uiux.bat`. Test widget berjalan, lalu teks di HP membesar dan kembali normal. Laporan: hal. 12–14, Lampiran Gambar 20–21.

> Saya membahas aksesibilitas, yaitu apakah aplikasi nyaman dipakai semua orang. Ada tiga hal yang kami periksa.
>
> **Pertama, ukuran tombol.**
> **[TUNJUK]** [lib/shared/widgets/app_button.dart baris 24](../lib/shared/widgets/app_button.dart#L24): tinggi tombol bawaan `height = 52.0`. Di [baris 101](../lib/shared/widgets/app_button.dart#L101), `minimumSize` memakai tinggi itu. Batas aman untuk sentuhan jari adalah 48 dp, jadi tombol kami lolos. Semua tombol di aplikasi memakai widget yang sama ini, jadi aturannya cukup ditulis di satu tempat.
>
> **Kedua, status tidak hanya ditunjukkan dengan warna.** Orang yang buta warna tetap bisa membaca status komponen.
> **[TUNJUK]** [lib/core/component_health.dart baris 29](../lib/core/component_health.dart#L29): fungsi `label` memberi teks untuk setiap status, seperti "Belum perlu diganti". Jadi status selalu tampil sebagai teks, bukan hanya warna hijau, kuning, atau merah.
>
> **Ketiga, ukuran teks.** **[Tekan tombol di jendela .bat: teks HP jadi 130%. Tunjukkan HP ke dosen, lalu kembalikan ke 100%.]**
>
> Saat teks 130%, aplikasi tetap jalan, tapi ada judul yang terpotong, misalnya "Tambah Motor" di Beranda. Ini kami catat sebagai temuan.
>
> **Keempat, kontras warna.** Kami hitung dari warna di [lib/shared/theme/app_colors.dart](../lib/shared/theme/app_colors.dart) dengan rumus WCAG. Semua pasangan teks dan latar di atas batas 4,5:1; teks utama bahkan 16,29:1.
>
> **Kelima, TalkBack untuk tunanetra.** TalkBack kami nyalakan di HP, lalu kami baca label setiap layar, yaitu teks yang diucapkan TalkBack. Beranda, Laporan, Chat AI, dan Riwayat semua elemennya berlabel. Temuannya ada dua. Pertama, 3 kotak centang komponen di form Catat Servis hanya dibaca "kotak centang" tanpa nama komponennya. Kedua, tombol pensil Ubah Data Motor hanya 40 dp, di bawah batas 48 dp. Keduanya masuk tindak lanjut nomor 3.

---

## 3. Jack (Frontend): Automated Testing dan Kualitas Kode

**Demo:** klik `3_jack_frontend.bat`. `flutter analyze` lalu `flutter test` berjalan di depan dosen, sekitar 1 menit. Laporan: hal. 3–7, Lampiran Gambar 1 dan 11.

> Saya membahas pengujian otomatis. Contohnya pada fitur update KM: KM baru tidak boleh lebih kecil dari KM terakhir.
>
> **[TUNJUK]** [lib/core/validators.dart baris 66](../lib/core/validators.dart#L66): fungsi `validateOdometerInput`. Fungsi ini menolak input kosong, bukan angka, angka negatif, dan KM yang turun. Fungsinya kami taruh di folder `lib/core` supaya tidak tercampur dengan tampilan dan mudah diuji.
>
> Fungsi itu diuji di [test/core/validators_test.dart baris 126](../test/core/validators_test.dart#L126): test "KM tidak boleh turun".
> Lalu di tingkat layar, [test/features/odometer/update_odometer_dialog_test.dart baris 107](../test/features/odometer/update_odometer_dialog_test.dart#L107) menjalankan dialog secara otomatis, mengetik KM yang lebih kecil, lalu memastikan pesan error muncul.
>
> **[Tunjuk terminal]** Ini hasil `flutter analyze`: **No issues found**, 0 error, 0 warning, 0 info.
> Ini hasil `flutter test`: **214 test, All tests passed**. Isinya 134 test logika di `test/core`, 66 test fitur di `test/features`, 13 test widget bersama di `test/shared`, dan 1 test layar awal.
>
> Kami juga mencatat 8 defect yang sudah diperbaiki, misalnya form servis yang meluber 2,7 piksel dan header tabel PDF yang terpotong. Setelah perbaikan, test dijalankan ulang dan semuanya lulus.

**Jika ditanya "widget test itu apa?"**
→ "Test yang menjalankan layar aplikasi secara otomatis dengan data palsu, lalu mengecek tampilan dan reaksinya. Jadi tidak perlu klik manual satu per satu."

---

## 4. Pit (Frontend): Performa Tampilan

**Demo:** klik `4_pit_frontend.bat`. Setelah aplikasi terbuka, tekan `v` lalu pilih tab **Performance** di DevTools. Gulir Beranda dan pindah-pindah tab di HP, maka grafik frame bergerak. Laporan: hal. 8–9, Lampiran Gambar 12–14.

> Saya membahas performa rendering, yaitu seberapa cepat layar digambar.
>
> Aplikasi kami jalankan dalam **Profile Mode**, mode khusus untuk mengukur kecepatan, lalu kami buka Flutter DevTools. **[Tunjuk DevTools tab Performance sambil menggulir HP.]** Setiap batang di grafik adalah satu frame.
>
> Skenario yang kami rekam: gulir Beranda, lalu pindah ke 5 tab, diulang 3 kali. Hasilnya 1.668 frame. Layar HP 120 Hz, jadi satu frame idealnya di bawah 8,3 ms.
>
> Fase UI, yaitu build, layout, dan paint, sangat cepat: rata-rata 0,84 ms. Fase raster, yaitu menggambar ke layar, rata-rata 2,21 ms.
>
> Temuannya: **32 frame (1,9%) raster-nya lewat 16,7 ms**, paling lama 37,7 ms. Gambar 12 menunjukkan semuanya muncul **saat pindah tab**. Saat menggulir tetap lancar.
> Perpindahan tab diatur di **[TUNJUK]** [dashboard_screen.dart baris 368](../lib/features/dashboard/views/dashboard_screen.dart#L368), `bottomNavigationBar`. Jadi bagian inilah yang akan kami optimasi, sesuai tindak lanjut nomor 3.
>
> Kami juga mengukur waktu buka aplikasi dengan `flutter run --profile --trace-startup`: frame pertama siap dalam **380 ms**.

**Jika ditanya "jank itu apa?"**
→ "Frame yang terlambat digambar, sehingga gerakan di layar terasa patah sesaat."

---

## 5. Abdul (Backend): Network, Groq, dan Release Build

**Demo:** klik `5_abdul_backend.bat`. Kalau `android/key.properties` ada, APK dan AAB rilis dibangun lalu tanda tangannya dicek (sekitar 1–7 menit). Kalau tidak ada, build sengaja gagal. Laporan: hal. 11 dan 16–18, Lampiran Gambar 23–24.

> Saya membahas jaringan, chat MotoAI, dan build rilis.
>
> MotoAI memanggil Groq API.
> **[TUNJUK]** [lib/features/chatbot/repositories/chat_repository.dart baris 46](../lib/features/chatbot/repositories/chat_repository.dart#L46): alamatnya `https://api.groq.com/...`, jadi semua komunikasi memakai **HTTPS**. Kami tidak menemukan alamat http biasa di kode.
> Di [baris 50](../lib/features/chatbot/repositories/chat_repository.dart#L50) ada batas tunggu 20 detik. Di [baris 109 sampai 164](../lib/features/chatbot/repositories/chat_repository.dart#L109) setiap kode error ditangani: 401 berarti kunci salah, 429 berarti batas pemakaian habis, dan 500 ke atas berarti server Groq bermasalah. Pengguna mendapat pesan yang jelas, bukan aplikasi crash.
>
> Kunci API tidak ditaruh di kode.
> **[TUNJUK]** [lib/features/chatbot/services/api_key_store.dart baris 24](../lib/features/chatbot/services/api_key_store.dart#L24): kunci disimpan pengguna di `FlutterSecureStorage`, penyimpanan terenkripsi milik Android.
>
> Status koneksi di layar Chat AI berasal dari [lib/core/connection_checker.dart baris 26](../lib/core/connection_checker.dart#L26), fungsi `isOnline`, yang hanya memakai DNS lookup.
>
> Saat jaringan direkam dengan DevTools, permintaan dari sisi Dart tercatat 0. Ini bukan error: Firebase berjalan lewat SDK native Android, jadi tidak muncul di tab Network.
>
> **[TUNJUK]** [android/app/build.gradle.kts baris 63](../android/app/build.gradle.kts#L63): kalau keystore tidak ada, build rilis dihentikan supaya APK tidak ditandatangani dengan kunci debug. Percobaan pertama kami memang gagal karena ini.
> Lalu kami membuat keystore rilis dengan `keytool`. Kata sandinya ada di `android/key.properties`, dan file itu diabaikan git, jadi tidak masuk GitHub.
> **[Tunjuk terminal]** Hasilnya `app-release.apk` 60,4 MB dan `app-release.aab` 59,5 MB. `apksigner verify` menyatakan **Verifies** dengan skema tanda tangan v2. Versinya 1.0.0 build 1, target Android API 36.
> **[TUNJUK]** [android/app/src/main/AndroidManifest.xml baris 11](../android/app/src/main/AndroidManifest.xml#L11): `allowBackup="false"`. Ini perbaikan temuan keamanan, supaya data aplikasi tidak ikut dicadangkan.
> APK rilis sudah kami pasang di HP dan berjalan; di HP flag-nya tidak lagi DEBUGGABLE maupun ALLOW_BACKUP. Catatan rilisnya ada di [docs/RELEASE_NOTES.md](RELEASE_NOTES.md).

**Kalau uji Groq sudah jalan:** "Ini hasil k6 ke Groq: status 200 dan model `openai/gpt-oss-120b` tersedia."

**Kalau belum:** "Chat MotoAI belum kami uji karena kunci API belum diisi, dan ini ada di tindak lanjut nomor 1."

**Jika ditanya "kenapa tidak load test Groq?"**
→ "Groq milik pihak lain dan punya batas pemakaian per kunci. Uji beban ke sana tidak menggambarkan server kami dan bisa menghabiskan kuota."

---

## 6. Akbar (Database): Security Rules, Load Testing, dan Penutup

**Demo:** klik `6_akbar_database.bat`. Jendela "Firebase Emulator" terbuka sendiri (jangan ditutup), lalu uji keamanan berjalan. Tekan tombol apa saja, lalu ketik `10` untuk load test 10 pengguna virtual. Laporan: hal. 9–11 dan 14–16, Lampiran Gambar 15–19 dan 22.

> Saya membahas database. Data kami ada di Cloud Firestore, dan aturan aksesnya ditulis di file `firestore.rules`.
>
> **[TUNJUK]** [firestore.rules baris 6](../firestore.rules#L6): `match /{document=**}` dengan `allow read, write: if false`. Artinya, secara bawaan **semua akses ditolak**.
> Di [baris 11–12](../firestore.rules#L11), data di `/users/{uid}` hanya boleh dibuka jika `request.auth.uid == uid`, yaitu hanya pemilik akunnya. Aturan yang sama berlaku untuk motor, komponen, odometer, dan riwayat servis di baris 16 sampai 28.
>
> Struktur ini cocok dengan cara aplikasi menyimpan data.
> **[TUNJUK]** [lib/features/vehicles/repositories/vehicle_repository.dart baris 41](../lib/features/vehicles/repositories/vehicle_repository.dart#L41): data motor selalu disimpan di `users/{uid}/vehicles`, di bawah uid pemiliknya.
>
> Aturan ini tidak hanya kami baca, tapi kami **uji**. Kami memakai Firebase Emulator, yaitu tiruan Firebase di laptop dengan rules yang sama persis.
> **[TUNJUK]** [pengujian/k6/security.js baris 8](../pengujian/k6/security.js#L8): ada 11 skenario. Kami membuat dua akun, A dan B. Akun B mencoba membaca, mengubah, menghapus, dan melihat daftar motor milik A.
> **[Tunjuk terminal]** Hasilnya **11 dari 11 lulus**. Kode 403 artinya ditolak, dan memang itu yang kami harapkan.
>
> Lalu load testing dengan k6.
> **[TUNJUK]** [pengujian/k6/load.js baris 10](../pengujian/k6/load.js#L10): setiap pengguna virtual membaca data motornya seperti saat membuka Beranda, lalu jeda 1 detik, selama 30 detik.
> Di laporan kami menguji 1, 5, 10, 50, dan 100 pengguna. Semua mendapat status 200 dengan **checks lulus 100%**. Rata-rata respons 7 sampai 11 ms, dan P95 pada 100 pengguna adalah 15,78 ms.
> Kami memakai emulator karena Firebase paket gratis punya kuota harian, jadi angka ini belum termasuk waktu internet.
>
> Temuan `allowBackup` sudah kami perbaiki sebelum build rilis.
>
> **Kesimpulan:** MotoCare lulus 214 test otomatis, kodenya bersih dari analyzer, data aman antar akun, dan semua halaman tampil di HP. RC1 sudah ditandatangani dan terpasang di HP. Yang masih perlu dikerjakan: optimasi frame saat pindah tab, label TalkBack di form servis, ukuran tombol pensil, dan uji chat MotoAI. Sekian dari kami, terima kasih.

**Jika ditanya "kenapa tidak tes ke Firebase asli?"**
→ "Paket Spark gratis punya kuota harian. Load test 100 pengguna bisa menghabiskannya dan mengganggu data asli. Emulator memakai file rules yang sama persis."

---

## Kalau ada yang macet saat demo

| Masalah | Solusi |
|---|---|
| "HP belum terdeteksi" | Cabut dan colok lagi kabelnya, lalu di HP pilih "Izinkan USB debugging" |
| Emulator tidak siap-siap | Lihat jendela "Firebase Emulator". Kalau muncul *port taken*, tutup semua jendela emulator lalu klik `.bat` lagi |
| `flutter run` lama | Build pertama memang beberapa menit. Jalankan sekali sebelum presentasi |
| Uji Groq dilewati | Kunci belum di-set. Pakai jawaban "belum diuji" di atas |
