@echo off
title Abdul - Backend: Network, Groq, dan release build
cd /d "%~dp0.."
echo === Membuka kode backend di VS Code ===
call code -r -g lib/features/chatbot/repositories/chat_repository.dart:46
call code -r -g lib/features/chatbot/repositories/chat_repository.dart:109
call code -r -g lib/features/chatbot/services/api_key_store.dart:24
call code -r -g lib/core/connection_checker.dart:26
call code -r -g android/app/build.gradle.kts:63
echo.
call code -r -g android/app/src/main/AndroidManifest.xml:11
call code -r -g docs/RELEASE_NOTES.md
if not exist android\key.properties (
  echo === Uji release build TANPA keystore: diharapkan GAGAL ===
  call flutter build apk --release
  echo.
  echo Pesan "key.properties tidak ditemukan" memang disengaja ^(build.gradle.kts baris 63-76^).
  echo Minta keystore dan key.properties ke Akbar lewat folder Drive tim untuk build rilis.
  goto groq
)
echo === Build rilis bertanda tangan: APK dan AAB ===
call flutter build apk --release
call flutter build appbundle --release
echo.
echo === Verifikasi tanda tangan APK ===
set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
for /d %%D in ("%LOCALAPPDATA%\Android\Sdk\build-tools\*") do set "BT=%%D"
call "%BT%\apksigner.bat" verify --verbose --print-certs build\app\outputs\flutter-apk\app-release.apk | findstr /b /c:"Verifies" /c:"Verified using v2" /c:"Signer #1 certificate DN"
echo.
:groq
if "%GROQ_API_KEY%"=="" (
  echo Uji Groq dilewati. Untuk menjalankannya:  set GROQ_API_KEY=kunci_anda  lalu jalankan file ini lagi.
) else (
  echo === Uji waktu respons Groq API, 30 detik ===
  k6 run pengujian\k6\groq.js
)
pause
