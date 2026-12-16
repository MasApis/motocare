@echo off
title Firebase Emulator (Firestore + Auth) - JANGAN DITUTUP saat demo
set "PATH=C:\Program Files\Android\Android Studio\jbr\bin;%PATH%"
cd /d "%~dp0"
rem Salin aturan Firestore terbaru dari proyek supaya yang diuji sama dengan produksi
copy /y "..\..\firestore.rules" "firestore.rules" >nul
firebase emulators:start --only firestore,auth --project demo-motocare
