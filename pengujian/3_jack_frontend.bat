@echo off
title Jack - Frontend: Automated testing dan kualitas kode
cd /d "%~dp0.."
echo === Membuka kode dan test di VS Code ===
call code -r -g lib/core/validators.dart:66
call code -r -g test/core/validators_test.dart:126
call code -r -g test/features/odometer/update_odometer_dialog_test.dart:107
echo.
echo === 1. flutter analyze (kualitas kode) ===
call flutter analyze
echo.
echo === 2. flutter test (214 test) ===
call flutter test
pause
