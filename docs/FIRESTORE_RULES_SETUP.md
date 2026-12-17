# Cara Memasang Firestore Security Rules

## Opsi 1: Lewat Firebase Console (Manual)
1. Buka [Firebase Console](https://console.firebase.google.com)
2. Pilih proyek **motocare-d902e**
3. Buka menu **Firestore Database** → tab **Rules**
4. Salin isi file `firestore.rules` dari proyek ini
5. Tempel di editor rules, lalu klik **Publish**

## Opsi 2: Lewat Firebase CLI (Otomatis)
1. Pastikan Firebase CLI terpasang: `npm install -g firebase-tools`
2. Login: `firebase login`
3. Dari direktori proyek, jalankan: `firebase deploy --only firestore:rules`

> **Catatan:** File `firebase.json` harus sudah ada dan mengarah ke `firestore.rules`. Jika belum, jalankan `firebase init firestore` terlebih dahulu.

## Membuat Akun Admin (F10)

Aplikasi tidak punya tombol "jadi admin". Admin ditandai manual:

1. Login sekali di aplikasi (versi baru) dengan akun yang akan dijadikan admin.
2. Firebase Console → **Authentication** → tab **Users** → salin **User UID** akun itu.
3. Firebase Console → **Firestore Database** → **Start collection** → Collection ID: `admins`.
4. Document ID: tempel UID tadi. Tambah satu field, mis. `role` (string) = `admin`. Klik **Save**.
5. Tutup lalu buka lagi aplikasi → menu ⚙️ → **Profil & Pengaturan**. Harus muncul lencana **Admin** dan bagian **Panel Admin**.

Mencabut admin: hapus dokumen `admins/{UID}` itu di Console.

> Rules versi baru wajib di-*publish* dulu (langkah di atas), kalau tidak daftar pengguna akan menampilkan "Akses ditolak".
