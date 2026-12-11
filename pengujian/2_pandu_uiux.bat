@echo off
title Pandu - UI/UX: Uji aksesibilitas
cd /d "%~dp0.."
echo === Membuka file aksesibilitas di VS Code ===
call code -r -g lib/shared/widgets/app_button.dart:24
call code -r -g lib/shared/widgets/app_button.dart:101
call code -r -g lib/core/component_health.dart:29
echo.
echo === Test widget bersama (tombol, kartu) ===
call flutter test test/shared/widgets_test.dart
call "%~dp0_hp.bat" || exit /b 1
echo.
echo === Demo pembesaran teks di HP ===
echo Pastikan MotoCare sedang terbuka di HP.
pause
"%ADB%" -s %DEV% shell settings put system font_scale 1.3
echo Ukuran teks HP diubah ke 130%%. Tunjukkan layar HP ke dosen.
pause
"%ADB%" -s %DEV% shell settings put system font_scale 1.0
echo Ukuran teks HP dikembalikan ke 100%%.
pause
