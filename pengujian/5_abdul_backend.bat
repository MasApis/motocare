@echo off
title Abdul - Backend: Network, Groq, dan release build
cd /d "%~dp0.."
echo === Membuka kode backend di VS Code ===
call code -r -g lib/features/chatbot/data/chat_repository.dart:46
call code -r -g lib/features/chatbot/data/chat_repository.dart:109
call code -r -g lib/features/chatbot/data/api_key_store.dart:24
call code -r -g lib/core/connection_checker.dart:26
call code -r -g android/app/build.gradle.kts:63
echo.
echo === Uji release build (diharapkan GAGAL karena keystore belum ada) ===
call flutter build apk --release
echo.
echo Pesan "key.properties tidak ditemukan" di atas memang disengaja (lihat build.gradle.kts baris 63-76).
echo.
if "%GROQ_API_KEY%"=="" (
  echo Uji Groq dilewati. Untuk menjalankannya:  set GROQ_API_KEY=kunci_anda  lalu jalankan file ini lagi.
) else (
  echo === Uji waktu respons Groq API, 30 detik ===
  k6 run pengujian\k6\groq.js
)
pause
