#!/usr/bin/env python3
"""Koderra Bilet - `flutter create` ile üretilen platform klasörlerini
markaya, izinlere ve imzaya göre düzenler. derle.ps1 ve GitHub Actions çağırır.

Kullanım:  python ci_hazirla.py android
           python ci_hazirla.py windows
(Çalışma dizini: uygulama)
"""
import os
import re
import sys

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

GELISTIRICI = "Koderra Yazılım ve Bilişim Hizmetleri"
AD = "Koderra Bilet"
IKILI = "KoderraBilet"

IZINLER = [
    "android.permission.INTERNET",
    "android.permission.ACCESS_NETWORK_STATE",
    "android.permission.CAMERA",
    "android.permission.VIBRATE",
]


def oku(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def yaz(p, s):
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        f.write(s)


def android():
    m = "android/app/src/main/AndroidManifest.xml"
    s = oku(m)
    satirlar = "".join(
        f'    <uses-permission android:name="{i}"/>\n' for i in IZINLER if i not in s
    )
    if "android.hardware.camera" not in s:
        satirlar += '    <uses-feature android:name="android.hardware.camera" android:required="false"/>\n'
    s = s.replace("<application", satirlar + "    <application", 1)
    s = re.sub(r'android:label="[^"]*"', f'android:label="{AD}"', s, count=1)
    yaz(m, s)

    kts = "android/app/build.gradle.kts"
    if not os.path.exists(kts):
        print("UYARI: build.gradle.kts yok; imza yapılandırması atlandı (debug imza).")
        return
    g = oku(kts)
    g = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", g)
    if "keystorePropertiesFile" not in g:
        g = "import java.util.Properties\nimport java.io.FileInputStream\n\n" + g
        g = g.replace(
            "android {",
            '''val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {''',
            1,
        )
        g = g.replace(
            "    buildTypes {",
            '''    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {''',
            1,
        )
        g = g.replace(
            'signingConfig = signingConfigs.getByName("debug")',
            'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") '
            'else signingConfigs.getByName("debug")',
        )
    yaz(kts, g)
    print("Android hazırlandı")


def windows():
    cm = "windows/CMakeLists.txt"
    s = oku(cm)
    s = re.sub(r'set\(BINARY_NAME "[^"]*"\)', f'set(BINARY_NAME "{IKILI}")', s)
    yaz(cm, s)

    mc = "windows/runner/main.cpp"
    s = oku(mc)
    s = re.sub(r'window\.Create\(L"[^"]*"', f'window.Create(L"{AD}"', s)
    s = s.replace("Win32Window::Size size(1280, 720);", "Win32Window::Size size(1366, 820);")
    yaz(mc, s)

    rc = "windows/runner/Runner.rc"
    s = oku(rc)
    if "code_page(65001)" not in s:
        s = "#pragma code_page(65001)\n" + s
    degerler = {
        "CompanyName": GELISTIRICI,
        "FileDescription": AD,
        "ProductName": AD,
        "InternalName": IKILI,
        "OriginalFilename": IKILI + ".exe",
        "LegalCopyright": f"Copyright (C) 2026 {GELISTIRICI}",
    }
    for k, v in degerler.items():
        s = re.sub(rf'VALUE "{k}", "[^"]*"', f'VALUE "{k}", "{v}"', s)
    yaz(rc, s)
    print("Windows hazırlandı")


if __name__ == "__main__":
    {"android": android, "windows": windows}[sys.argv[1]]()
