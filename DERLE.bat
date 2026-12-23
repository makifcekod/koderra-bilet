@echo off
REM ==============================================================
REM  KODERRA BILET - Tek seferde derleme (Android APK + Windows EXE)
REM  Tek uygulama, tum roller. Koderra Yazilim ve Bilisim Hizmetleri
REM  Cift tiklayin. Gerekirse yonetici izni ister.
REM    DERLE.bat            -> Android + Windows
REM    DERLE.bat android    -> yalnizca APK
REM    DERLE.bat windows    -> yalnizca Windows EXE
REM ==============================================================
setlocal
cd /d "%~dp0"

if not exist "%~dp0araclar\derle.ps1" (
  echo.
  echo  ZIP dosyasi henuz cikarilmamis.
  echo  ZIP'e sag tiklayip "Tumunu ayikla" deyin, sonra cikan klasordeki DERLE.bat dosyasina cift tiklayin.
  echo.
  pause
  exit /b 1
)

set "KDR_BAT=%~f0"
set "KDR_ARG=%~1"
net session >nul 2>&1
if %errorlevel% neq 0 (
  echo Yonetici izni isteniyor, acilan pencerede EVET deyin...
  if "%~1"=="" (
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:KDR_BAT -Verb RunAs"
  ) else (
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:KDR_BAT -ArgumentList $env:KDR_ARG -Verb RunAs"
  )
  if errorlevel 1 (
    echo.
    echo  Yonetici izni alinamadi.
    echo  Dosyaya SAG tiklayip "Yonetici olarak calistir" secin.
    echo.
    pause
  )
  exit /b
)

chcp 65001 >nul
title Koderra Bilet - Derleme
set "SECIM="
if /i "%~1"=="android" set "SECIM=-SadeceAndroid"
if /i "%~1"=="windows" set "SECIM=-SadeceWindows"

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0araclar\derle.ps1" %SECIM%
if errorlevel 1 (
  echo.
  echo  HATA olustu. Ayrintilar: dist\derleme-kaydi.txt
)
echo.
pause
