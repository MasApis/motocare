@echo off
title Fajri - UI/UX: Uji tampilan di HP
cd /d "%~dp0.."
echo === Membuka file halaman aplikasi di VS Code ===
call code -r -g lib/main.dart:88
call code -r -g lib/shared/widgets/app_bottom_nav_bar.dart:37
call code -r -g lib/features/dashboard/views/dashboard_screen.dart:36
call code -r -g lib/features/odometer/views/update_odometer_dialog.dart:18
call "%~dp0_hp.bat" || exit /b 1
echo.
echo === Menjalankan MotoCare di HP ===
echo Buka halaman satu per satu: Beranda, Perbarui KM, Catat, Laporan, Chat AI, Riwayat.
echo Tekan  q  untuk berhenti.
flutter run -d %DEV%
pause
