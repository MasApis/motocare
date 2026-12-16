@echo off
title Pit - Frontend: Performa tampilan (DevTools)
cd /d "%~dp0.."
echo === Membuka file tampilan di VS Code ===
call code -r -g lib/features/dashboard/views/dashboard_screen.dart:368
call code -r -g lib/shared/widgets/app_bottom_nav_bar.dart:37
call "%~dp0_hp.bat" || exit /b 1
echo.
echo === Menjalankan MotoCare mode PROFILE di HP ===
echo Setelah aplikasi terbuka, tekan  v  untuk membuka Flutter DevTools di browser.
echo Di DevTools pilih tab Performance, lalu gulir Beranda dan pindah-pindah tab di HP.
echo Tekan  q  untuk berhenti.
flutter run --profile -d %DEV%
pause
