@echo off
title Akbar - Database: Security rules dan load testing
cd /d "%~dp0.."
echo === Membuka aturan dan kode database di VS Code ===
call code -r -g firestore.rules:6
call code -r -g lib/features/vehicles/repositories/vehicle_repository.dart:41
call code -r -g pengujian/k6/security.js:8
call code -r -g pengujian/k6/load.js:10
echo.
echo === Menyalakan Firebase Emulator di jendela baru ===
start "Firebase Emulator" cmd /k "%~dp0k6\start_emulator.bat"
echo Menunggu emulator siap...
:tunggu
timeout /t 2 /nobreak >nul
curl -s -o nul http://127.0.0.1:8080 || goto tunggu
curl -s -o nul http://127.0.0.1:9099 || goto tunggu
echo Emulator siap.
cd /d "%~dp0k6"
echo.
echo === 1. Uji keamanan: akses lintas akun (11 skenario) ===
k6 run security.js
pause
echo.
set "VUS=10"
set /p "VUS=Jumlah pengguna virtual untuk load test (1/5/10/50/100) [10]: "
echo === 2. Load test %VUS% VU selama 30 detik ===
k6 run -e VUS=%VUS% load.js
echo.
echo Selesai. Tutup jendela "Firebase Emulator" untuk mematikan emulator.
pause
