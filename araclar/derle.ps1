# Koderra Bilet - tek seferde yerel derleme (Windows)
# Koderra Yazılım ve Bilişim Hizmetleri
#
# DERLE.bat tarafından yönetici olarak çalıştırılır. Eksik araçları kendisi kurar ve
# TEK uygulamanın (tüm roller: süper yönetici, firma yöneticisi, bilet operatörü,
# kapı görevlisi) Android APK'sını ve Windows kurulum EXE'sini dist klasörüne üretir.

param([switch]$SadeceAndroid, [switch]$SadeceWindows)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Proje = Split-Path -Parent $PSScriptRoot
$Dist = Join-Path $Proje 'dist'
$Araclar = Join-Path $env:LOCALAPPDATA 'KoderraDerleme'
$FlutterDir = Join-Path $Araclar 'flutter'
$AndroidSdk = Join-Path $Araclar 'android-sdk'
$FlutterSurum = '3.50.1'
New-Item -ItemType Directory -Force -Path $Dist, $Araclar | Out-Null
$Log = Join-Path $Dist 'derleme-kaydi.txt'
try { Start-Transcript -Path $Log -Force | Out-Null } catch {}
trap {
    Write-Host ''
    Write-Host "  HATA: $_" -ForegroundColor Red
    try { Stop-Transcript | Out-Null } catch {}
    exit 1
}

function Baslik($m) { Write-Host ''; Write-Host "=== $m ===" -ForegroundColor Cyan }
function Bilgi($m) { Write-Host "  $m" -ForegroundColor Gray }
function Tamam($m) { Write-Host "  [OK] $m" -ForegroundColor Green }

$script:EkYol = @()
function YolYenile {
    $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $u = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (($script:EkYol + @($m, $u)) -join ';')
}
function YolEkle($p) { if (Test-Path $p) { $script:EkYol = @($p) + $script:EkYol; YolYenile } }
function Var($ad) { [bool](Get-Command $ad -CommandType Application -ErrorAction SilentlyContinue) }

function Calistir {
    param([Parameter(Mandatory)][string]$Exe, [string[]]$Arg = @())
    Bilgi "> $Exe $($Arg -join ' ')"
    & $Exe @Arg
    if ($LASTEXITCODE -ne 0) { throw "Komut başarısız ($LASTEXITCODE): $Exe $($Arg -join ' ')" }
}

function WingetKur($id, [string[]]$ek = @()) {
    if (-not (Get-Command 'winget.exe' -CommandType Application -ErrorAction SilentlyContinue)) {
        throw "winget bulunamadı. Microsoft Store'dan 'Uygulama Yükleyicisi' (App Installer) güncelleyin ve tekrar deneyin."
    }
    Bilgi "winget ile kuruluyor: $id"
    & winget.exe install --id $id -e --silent --accept-package-agreements --accept-source-agreements @ek
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) { Bilgi "winget çıkış kodu: $LASTEXITCODE" }
    YolYenile
}

Write-Host ''
Write-Host '  KODERRA BİLET - Tek seferde derleme (Android + Windows)' -ForegroundColor White
Write-Host '  Koderra Yazılım ve Bilişim Hizmetleri' -ForegroundColor DarkCyan
Write-Host "  Proje: $Proje"
Write-Host '  İlk çalıştırmada araç kurulumu nedeniyle 30-60 dk sürebilir.' -ForegroundColor Yellow

YolYenile

$bos = [math]::Round((Get-PSDrive C).Free / 1GB, 1)
Write-Host "  C: sürücüsünde boş alan: $bos GB" -ForegroundColor White
if ($bos -lt 8) {
    throw "C: sürücüsünde yalnızca $bos GB boş alan var. Derleme için en az 12 GB (Windows EXE için 20 GB) gerekir."
}
$vsw = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
function VsVarMi {
    if (-not (Test-Path $vsw)) { return $false }
    return [bool](& $vsw -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath)
}
if ($bos -lt 20 -and -not (VsVarMi) -and -not $SadeceWindows) {
    Write-Host "  Boş alan 20 GB'ın altında: Windows EXE için gereken Visual Studio bu sefer KURULMAYACAK, yalnızca APK üretilecek." -ForegroundColor Yellow
    $SadeceAndroid = $true
}

# --------------------------------------------------------------------- 1. Geliştirici modu
Baslik '1/8 Windows geliştirici modu (Flutter eklentileri için gerekli)'
try {
    & reg add 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' /t REG_DWORD /f /v AllowDevelopmentWithoutDevLicense /d 1 | Out-Null
    & reg add 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' /t REG_DWORD /f /v LongPathsEnabled /d 1 | Out-Null
    Tamam 'Açık (uzun dosya yolları da açıldı)'
} catch { Bilgi 'Ayarlanamadı; Ayarlar > Gizlilik ve güvenlik > Geliştiriciler için > Geliştirici Modu açın.' }

# --------------------------------------------------------------------- 2. Git + Python
Baslik '2/8 Git ve Python'
if (-not (Var 'git')) { WingetKur 'Git.Git'; YolEkle "$env:ProgramFiles\Git\cmd" }
if (-not (Var 'git')) { throw 'Git kurulamadı.' }
Tamam (& git --version)

$Python = $null
foreach ($aday in @('py', 'python')) {
    if (Var $aday) {
        try { $o = & $aday -c "print('ok')" 2>$null; if ($o -eq 'ok') { $Python = $aday; break } } catch {}
    }
}
if (-not $Python) {
    WingetKur 'Python.Python.3.12'
    YolEkle "$env:LOCALAPPDATA\Programs\Python\Launcher"
    YolEkle "$env:LOCALAPPDATA\Programs\Python\Python312"
    foreach ($aday in @('py', 'python')) {
        if (Var $aday) { try { if ((& $aday -c "print('ok')" 2>$null) -eq 'ok') { $Python = $aday; break } } catch {} }
    }
}
if (-not $Python) { throw 'Python kurulamadı.' }
Tamam "Python: $Python"

# --------------------------------------------------------------------- 3. Java 17
Baslik '3/8 Java 17 (Android derlemesi için)'
function JdkBul {
    foreach ($k in @("$env:ProgramFiles\Eclipse Adoptium", "$env:ProgramFiles\Microsoft", "$env:ProgramFiles\Java")) {
        if (Test-Path $k) {
            $d = Get-ChildItem $k -Directory -Filter 'jdk-17*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
            if ($d) { return $d.FullName }
        }
    }
    return $null
}
$Jdk = JdkBul
if (-not $Jdk) { WingetKur 'EclipseAdoptium.Temurin.17.JDK'; $Jdk = JdkBul }
if (-not $Jdk) { throw 'Java 17 kurulamadı.' }
$env:JAVA_HOME = $Jdk
YolEkle "$Jdk\bin"
Tamam $Jdk

# --------------------------------------------------------------------- 4. Visual Studio C++
if (-not $SadeceAndroid) {
    Baslik '4/8 Visual Studio C++ derleme araçları (Windows EXE için)'
    if (-not (VsVarMi)) {
        Bilgi 'Yaklaşık 5 GB indirilecek, lütfen bekleyin...'
        WingetKur 'Microsoft.VisualStudio.2022.BuildTools' @('--override', '--wait --quiet --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended')
    }
    if (-not (VsVarMi)) {
        Write-Host '  UYARI: Visual Studio C++ araçları kurulamadı; Windows EXE atlanıyor, APK üretilmeye devam ediyor.' -ForegroundColor Yellow
        $SadeceAndroid = $true
    } else { Tamam 'Hazır' }
} else { Baslik '4/8 Visual Studio (atlandı)' }

# --------------------------------------------------------------------- 5. Flutter
Baslik '5/8 Flutter SDK'
$sistemFlutter = Get-Command 'flutter.bat' -ErrorAction SilentlyContinue
if ($sistemFlutter -and ((& flutter --version 2>$null) -join ' ') -match "Flutter $([regex]::Escape($FlutterSurum))") {
    Tamam "Kurulu Flutter $FlutterSurum kullanılacak: $($sistemFlutter.Source)"
} else {
    if (-not (Test-Path "$FlutterDir\bin\flutter.bat")) {
        if (Test-Path $FlutterDir) { Remove-Item $FlutterDir -Recurse -Force }
        Bilgi "Flutter $FlutterSurum indiriliyor..."
        & git clone https://github.com/flutter/flutter.git -b $FlutterSurum --depth 1 $FlutterDir
        if ($LASTEXITCODE -ne 0) {
            Bilgi 'Belirtilen sürüm bulunamadı, kararlı (stable) sürüm indiriliyor...'
            if (Test-Path $FlutterDir) { Remove-Item $FlutterDir -Recurse -Force }
            Calistir git @('clone', 'https://github.com/flutter/flutter.git', '-b', 'stable', '--depth', '1', $FlutterDir)
        }
    }
    YolEkle "$FlutterDir\bin"
}
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'
& flutter config --no-analytics | Out-Null
Calistir flutter @('--version')

# --------------------------------------------------------------------- 6. Android SDK
if (-not $SadeceWindows) {
    Baslik '6/8 Android SDK'
    foreach ($aday in @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk")) {
        if ($aday -and (Test-Path "$aday\platform-tools")) { $AndroidSdk = $aday; Tamam "Mevcut Android SDK kullanılacak: $aday"; break }
    }
    $sdkm = "$AndroidSdk\cmdline-tools\latest\bin\sdkmanager.bat"
    if (-not (Test-Path $sdkm)) {
        $zip = Join-Path $Araclar 'cmdline-tools.zip'
        Bilgi 'Android komut satırı araçları indiriliyor...'
        Invoke-WebRequest 'https://dl.google.com/android/repository/commandlinetools-win-11076708_latest.zip' -OutFile $zip -UseBasicParsing
        $gecici = Join-Path $Araclar 'cmdline-tmp'
        if (Test-Path $gecici) { Remove-Item $gecici -Recurse -Force }
        Expand-Archive $zip -DestinationPath $gecici -Force
        New-Item -ItemType Directory -Force -Path "$AndroidSdk\cmdline-tools" | Out-Null
        if (Test-Path "$AndroidSdk\cmdline-tools\latest") { Remove-Item "$AndroidSdk\cmdline-tools\latest" -Recurse -Force }
        Move-Item "$gecici\cmdline-tools" "$AndroidSdk\cmdline-tools\latest"
        Remove-Item $gecici, $zip -Recurse -Force
    }
    $env:ANDROID_HOME = $AndroidSdk
    $env:ANDROID_SDK_ROOT = $AndroidSdk
    Bilgi 'Lisanslar kabul ediliyor ve paketler kuruluyor...'
    $evet = ("y`r`n" * 40)
    $evet | & $sdkm --sdk_root=$AndroidSdk --licenses | Out-Null
    Calistir $sdkm @("--sdk_root=$AndroidSdk", 'platform-tools', 'platforms;android-36', 'build-tools;35.0.0')
    & flutter config --android-sdk $AndroidSdk | Out-Null
    & flutter config --jdk-dir $Jdk | Out-Null
    $evet | & flutter doctor --android-licenses | Out-Null
    Tamam $AndroidSdk
} else { Baslik '6/8 Android SDK (atlandı)' }

# --------------------------------------------------------------------- 7. Derleme
Baslik '7/8 Derleme'

# Uzun / Türkçe karakterli yollar Gradle, CMake ve Dart derleme kancalarını bozar:
# her zaman kısa bir klasörde derlenir.
$Calisma = 'C:\KoderraBilet-Derleme'
Bilgi "Derleme klasörü: $Calisma"
& robocopy $Proje $Calisma /MIR /NFL /NDL /NJH /NJS /NP /XD dist .git build .dart_tool android windows | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'Proje kopyalanamadı.' }
$Uyg = Join-Path $Calisma 'uygulama'

$Surum = '1.0.0'
$ps = Get-Content (Join-Path $Uyg 'pubspec.yaml') | Where-Object { $_ -match '^version:\s*([0-9.]+)' } | Select-Object -First 1
if ($ps -match '^version:\s*([0-9.]+)') { $Surum = $Matches[1] }
Bilgi "Sürüm: $Surum"

$Jks = Join-Path $Proje 'gizli\koderra-pdks-upload.jks'
$JksSifre = Join-Path $Proje 'gizli\ANDROID_KEYSTORE_PASSWORD.txt'
$Imzali = (Test-Path $Jks) -and (Test-Path $JksSifre)
if (-not $Imzali) {
    Write-Host '  UYARI: gizli\koderra-pdks-upload.jks bulunamadı; APK test (debug) imzasıyla üretilecek.' -ForegroundColor Yellow
    Write-Host '         Koderra imza anahtarını (diğer Koderra programlarıyla aynı) proje içindeki "gizli" klasörüne koyun.' -ForegroundColor Yellow
}

$pl = @()
if (-not $SadeceWindows) { $pl += 'android' }
if (-not $SadeceAndroid) { $pl += 'windows' }

Push-Location $Uyg
try {
    Calistir flutter @('create', "--platforms=$($pl -join ',')", '--org', 'com.koderra', '--project-name', 'koderra_bilet', '.')
    if (Test-Path 'test\widget_test.dart') { Remove-Item 'test\widget_test.dart' -Force }
    foreach ($p in $pl) { Calistir $Python @('..\araclar\ci_hazirla.py', $p) }
    Calistir flutter @('pub', 'get')

    if ($pl -contains 'android') {
        Calistir dart @('run', 'flutter_launcher_icons', '-f', 'ikon_android.yaml')
        $kp = 'android\key.properties'
        if ($Imzali) {
            $sifre = (Get-Content $JksSifre -Raw).Trim()
            "storeFile=$($Jks.Replace('\', '/'))`nstorePassword=$sifre`nkeyAlias=koderra`nkeyPassword=$sifre`n" | Set-Content -Path $kp -Encoding ASCII
        } elseif (Test-Path $kp) { Remove-Item $kp -Force }
        Calistir flutter @('build', 'apk', '--release')
        Copy-Item 'build\app\outputs\flutter-apk\app-release.apk' (Join-Path $Dist "Koderra-Bilet-$Surum.apk") -Force
        Tamam "Koderra-Bilet-$Surum.apk"
    }
    if ($pl -contains 'windows') {
        Calistir dart @('run', 'flutter_launcher_icons', '-f', 'ikon_windows.yaml')
        Calistir flutter @('build', 'windows', '--release')
        $zip = Join-Path $Dist "Koderra-Bilet-Tasinabilir-$Surum.zip"
        if (Test-Path $zip) { Remove-Item $zip -Force }
        Compress-Archive -Path 'build\windows\x64\runner\Release\*' -DestinationPath $zip
        Tamam 'Windows derlemesi'
    }
} finally { Pop-Location }

# --------------------------------------------------------------------- 8. Kurulum programı
if ($pl -contains 'windows') {
    Baslik '8/8 Windows kurulum programı (Inno Setup)'
    function IsccBul {
        foreach ($p in @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe", "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe")) {
            if (Test-Path $p) { return $p }
        }
        return $null
    }
    $iscc = IsccBul
    if (-not $iscc) { WingetKur 'JRSoftware.InnoSetup'; $iscc = IsccBul }
    if (-not $iscc) { throw 'Inno Setup kurulamadı.' }
    Push-Location (Join-Path $Calisma 'kurulum')
    try { Calistir $iscc @("/DSurum=$Surum", "/O$Dist", 'koderra_bilet.iss') } finally { Pop-Location }
    Tamam 'Kurulum programı hazır'
} else { Baslik '8/8 Kurulum programı (atlandı)' }

Baslik 'TAMAMLANDI'
Get-ChildItem $Dist -File | Where-Object { $_.Extension -in '.apk', '.exe', '.zip' } | ForEach-Object {
    Write-Host ("  {0,-48} {1,8:N1} MB" -f $_.Name, ($_.Length / 1MB)) -ForegroundColor Green
}
Write-Host ''
Write-Host '  Tek uygulama, tüm roller: hesabınızla girdiğinizde rolünüz ve firmanız tanınır.' -ForegroundColor White
Write-Host "  Dosyalar: $Dist" -ForegroundColor White
try { Stop-Transcript | Out-Null } catch {}
Start-Process explorer.exe $Dist
