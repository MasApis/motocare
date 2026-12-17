# Release Notes MotoCare

## 1.2.0 (build 3)
Tanggal: 17 Desember 2026

| Info | Nilai |
|---|---|
| Package | `com.hdp.motocare` |
| versionName / versionCode | 1.2.0 / 3 (split APK: 2003 arm64-v8a, 1003 armeabi-v7a) |
| Android minimal / target | API 24 (Android 7.0) / API 36 |
| File rilis | `app-arm64-v8a-release.apk` (± 23 MB), `app-armeabi-v7a-release.apk` (± 21 MB), `SHA256SUMS.txt` |
| Tanda tangan | Keystore rilis (APK Signature Scheme v2) |

### Perubahan sejak 1.1.0
- **Beranda:** sapaan "Halo, <nama>" memakai nama tampilan dari Profil & Pengaturan, tampil di daftar kendaraan maupun saat belum ada motor.
- **Beranda:** avatar inisial di header, di sebelah kiri ikon pengaturan (hiasan, tidak bisa diketuk).
- Mengubah nama di Profil & Pengaturan langsung mengubah sapaan dan avatar di Beranda.
- SPEC F2 dan catatan desain Beranda diperbarui.

### Fitur
- **F1 Autentikasi:** daftar, masuk, dan keluar dengan email dan kata sandi (Firebase Auth).
- **F2 Multi-kendaraan:** simpan lebih dari satu motor, geser kartu motor di Beranda.
- **F3 Kesehatan komponen:** status oli mesin, oli gardan, dan V-belt beserta perkiraan jadwal servis.
- **F4 Hybrid odometer:** perbarui KM manual, perkiraan KM harian otomatis.
- **F5 Catat servis dan riwayat:** catat beberapa komponen dan suku cadang sekaligus, lihat riwayat.
- **F6 Pengingat lokal:** notifikasi saat komponen masuk zona merah.
- **F7 MotoAI:** chat diagnosa lewat server perantara Cloudflare Workers. Kunci Groq disimpan sebagai secret server, bukan di aplikasi.
- **F8 Laporan bulanan:** ringkasan pengeluaran dan ekspor PDF.
- **F9 Profil & Pengaturan:** ubah nama tampilan, ganti kata sandi, pengingat servis, keluar, hapus akun.
- **F10 Admin:** kelola pengguna untuk akun admin.
- Data tetap tersimpan saat offline dan dikirim otomatis saat internet kembali.

### Masalah yang diketahui
- Sapaan dan avatar di Beranda tidak tampil selama profil belum termuat (mis. pertama kali buka tanpa internet); Beranda tetap berjalan normal.
- Chat AI membutuhkan koneksi internet dan memakai kuota harian server bersama (300 pesan/hari). Jika habis, muncul pesan ramah untuk mencoba lagi nanti.
- 1,9% frame raster melewati 16,7 ms saat berpindah tab.
- Pada ukuran teks sistem 130%, beberapa judul terpotong (mis. "Tambah Motor" di Beranda, "Komponen Utama" di form servis).
- Tiga kotak centang komponen di form Catat Servis belum punya label untuk TalkBack; tombol ikon Ubah Data Motor berukuran 40 dp (di bawah 48 dp).

### Cara memasang
1. Unduh `app-arm64-v8a-release.apk` (HP modern) atau `app-armeabi-v7a-release.apk` (HP lama 32-bit).
2. Buka file APK, lalu izinkan "Instal aplikasi tidak dikenal" bila diminta.
3. Jika versi debug sudah terpasang, hapus dulu (tanda tangan berbeda). Data aman karena tersimpan di akun Firestore.
4. APK dari GitHub **tidak diperbarui otomatis**. Untuk versi baru, unduh dan pasang lagi secara manual.
5. Opsional: cocokkan checksum file dengan isi `SHA256SUMS.txt`.

---

## 1.1.0 (build 2)
Tanggal: 17 Desember 2026

| Info | Nilai |
|---|---|
| Package | `com.hdp.motocare` |
| versionName / versionCode | 1.1.0 / 2 (split APK: 2002 arm64-v8a, 1002 armeabi-v7a) |
| Android minimal / target | API 24 (Android 7.0) / API 36 |
| File rilis | `app-arm64-v8a-release.apk` (± 23 MB), `app-armeabi-v7a-release.apk` (± 21 MB), `SHA256SUMS.txt` |
| Tanda tangan | Keystore rilis (APK Signature Scheme v2) |

### Fitur
- **F1 Autentikasi:** daftar, masuk, dan keluar dengan email dan kata sandi (Firebase Auth).
- **F2 Multi-kendaraan:** simpan lebih dari satu motor, geser kartu motor di Beranda.
- **F3 Kesehatan komponen:** status oli mesin, oli gardan, dan V-belt beserta perkiraan jadwal servis.
- **F4 Hybrid odometer:** perbarui KM manual, perkiraan KM harian otomatis.
- **F5 Catat servis dan riwayat:** catat beberapa komponen dan suku cadang sekaligus, lihat riwayat.
- **F6 Pengingat lokal:** notifikasi saat komponen masuk zona merah.
- **F7 MotoAI:** chat diagnosa lewat server perantara Cloudflare Workers. Kunci Groq disimpan sebagai secret server, bukan di aplikasi; pengguna tidak perlu mengisi kunci apa pun. Prompt sistem, batas 300 karakter, fallback model, dan batas laju (15 pesan/menit per IP dan 300 pesan/hari) ada di server.
- **F8 Laporan bulanan:** ringkasan pengeluaran dan ekspor PDF.
- Data tetap tersimpan saat offline dan dikirim otomatis saat internet kembali.

### Perubahan sejak 1.0.0 RC1
- Kunci Groq dipindahkan ke server perantara; dialog input kunci API dihapus.
- Chat AI langsung siap dipakai tanpa pengaturan kunci.
- Riwayat chat direset saat ganti akun dan permintaan ganda dicegah.
- Model AI yang pensiun ditangani otomatis di server dengan model cadangan.
- Konteks komponen ditunggu sebelum bertanya; riwayat dibatasi 10 pesan terakhir.

### Masalah yang diketahui
- Chat AI membutuhkan koneksi internet dan memakai kuota harian server bersama (300 pesan/hari). Jika habis, muncul pesan ramah untuk mencoba lagi nanti.
- 1,9% frame raster melewati 16,7 ms saat berpindah tab.
- Pada ukuran teks sistem 130%, beberapa judul terpotong (mis. "Tambah Motor" di Beranda, "Komponen Utama" di form servis).
- Tiga kotak centang komponen di form Catat Servis belum punya label untuk TalkBack; tombol ikon Ubah Data Motor berukuran 40 dp (di bawah 48 dp).

### Cara memasang
1. Unduh `app-arm64-v8a-release.apk` (HP modern) atau `app-armeabi-v7a-release.apk` (HP lama 32-bit).
2. Buka file APK, lalu izinkan "Instal aplikasi tidak dikenal" bila diminta.
3. Jika versi debug sudah terpasang, hapus dulu (tanda tangan berbeda). Data aman karena tersimpan di akun Firestore.
4. APK dari GitHub **tidak diperbarui otomatis**. Untuk versi baru, unduh dan pasang lagi secara manual.
5. Opsional: cocokkan checksum file dengan isi `SHA256SUMS.txt`.

---

## 1.0.0 (build 1): Release Candidate 1 (RC1)
Tanggal: 11 Desember 2026

| Info | Nilai |
|---|---|
| Package | `com.hdp.motocare` |
| versionName / versionCode | 1.0.0 / 1 |
| Android minimal / target | API 24 (Android 7.0) / API 36 |
| File rilis | `app-release.apk` (60,4 MB) dan `app-release.aab` (59,5 MB) |
| Tanda tangan | Keystore rilis (APK Signature Scheme v2), diverifikasi dengan `apksigner verify` |

### Fitur
- **F1 Autentikasi:** daftar, masuk, dan keluar dengan email dan kata sandi (Firebase Auth).
- **F2 Multi-kendaraan:** simpan lebih dari satu motor, geser kartu motor di Beranda.
- **F3 Kesehatan komponen:** status oli mesin, oli gardan, dan V-belt beserta perkiraan jadwal servis.
- **F4 Hybrid odometer:** perbarui KM manual, perkiraan KM harian otomatis.
- **F5 Catat servis dan riwayat:** catat beberapa komponen dan suku cadang sekaligus, lihat riwayat.
- **F6 Pengingat lokal:** notifikasi saat komponen masuk zona merah.
- **F7 MotoAI:** chat diagnosa memakai Groq API; kunci API diisi sendiri oleh pengguna dan disimpan di HP.
- **F8 Laporan bulanan:** ringkasan pengeluaran dan ekspor PDF.
- Data tetap tersimpan saat offline dan dikirim otomatis saat internet kembali.

### Perbaikan sejak versi pengembangan
- RenderFlex overflow 2,7 px di form servis dan layout shift di kartu motor.
- Teks error yang terpotong, tanggal format Indonesia, notifikasi tidak berulang.
- Karakter Unicode pada chat, badge status koneksi chat, riwayat servis bertumpuk.
- Header kolom Nomor di PDF tidak lagi terpotong.
- Keamanan: `android:allowBackup="false"` agar data aplikasi tidak ikut dicadangkan.

### Masalah yang diketahui
- 1,9% frame raster melewati 16,7 ms saat berpindah tab.
- Pada ukuran teks sistem 130%, beberapa judul terpotong (mis. "Tambah Motor" di Beranda, "Komponen Utama" di form servis).
- Tiga kotak centang komponen di form Catat Servis belum punya label untuk TalkBack; tombol ikon Ubah Data Motor berukuran 40 dp (di bawah 48 dp).
- Chat MotoAI butuh kunci API Groq milik pengguna.

### Cara memasang
1. Salin `app-release.apk` ke HP Android, lalu buka file tersebut.
2. Izinkan "Instal aplikasi tidak dikenal" bila diminta.
3. Jika versi debug sudah terpasang, hapus dulu (tanda tangan berbeda).
