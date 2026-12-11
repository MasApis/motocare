# Release Notes MotoCare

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
