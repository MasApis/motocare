@echo off
rem Cari HP Android yang tersambung lewat USB. Hasilnya di variabel DEV.
set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
set "DEV="
for /f "usebackq skip=1 tokens=1" %%d in (`"%ADB%" devices`) do if not defined DEV set "DEV=%%d"
if not defined DEV (
  echo [!] HP belum terdeteksi. Colok kabel USB dan nyalakan USB debugging, lalu jalankan lagi.
  pause
  exit /b 1
)
echo HP terdeteksi: %DEV%
exit /b 0
