; Koderra Bilet - Windows kurulum programı (Inno Setup 6)
; Koderra Yazılım ve Bilişim Hizmetleri

#ifndef Surum
  #define Surum "1.0.0"
#endif
#ifndef Kaynak
  #define Kaynak "..\uygulama\build\windows\x64\runner\Release"
#endif

#define UygAdi "Koderra Bilet"
#define Yayinci "Koderra Yazılım ve Bilişim Hizmetleri"
#define Exe "KoderraBilet.exe"

[Setup]
AppId={{6F2B8C41-7D3A-4E95-A1C8-2B9E4F7D0C63}
AppName={#UygAdi}
AppVersion={#Surum}
AppVerName={#UygAdi} {#Surum}
AppPublisher={#Yayinci}
AppPublisherURL=https://instagram.com/koderrayazilim
AppSupportURL=mailto:koderrayazilim@gmail.com
AppCopyright=Copyright (C) 2026 {#Yayinci}
VersionInfoCompany={#Yayinci}
VersionInfoProductName={#UygAdi}
VersionInfoVersion={#Surum}
DefaultDirName={autopf}\Koderra\Bilet
DefaultGroupName=Koderra
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=Koderra-Bilet-Kurulum-{#Surum}
SetupIconFile=..\uygulama\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#Exe}
UninstallDisplayName={#UygAdi}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequiredOverridesAllowed=dialog

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Tasks]
Name: "masaustu"; Description: "Masaüstüne kısayol oluştur"; GroupDescription: "Ek simgeler:"

[Files]
Source: "{#Kaynak}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#UygAdi}"; Filename: "{app}\{#Exe}"
Name: "{group}\{#UygAdi} Kaldır"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#UygAdi}"; Filename: "{app}\{#Exe}"; Tasks: masaustu

[UninstallRun]
Filename: "taskkill"; Parameters: "/F /IM {#Exe}"; Flags: runhidden; RunOnceId: "kapat"

[Run]
Filename: "{app}\{#Exe}"; Description: "{#UygAdi} programını başlat"; Flags: nowait postinstall skipifsilent
