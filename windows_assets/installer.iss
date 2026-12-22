; Hanna Garments — Windows installer (Inno Setup 6).
; CI chalata hai:  ISCC.exe /DAppVersion=1.0.0.<run> /DSourceDir=<Release folder> /DOutDir=<output> windows_assets\installer.iss
;
; - Admin ki zaroorat nahi: user ke apne folder (%LOCALAPPDATA%\Programs\Hanna Garments) mein install hota hai.
; - Visual C++ runtime DLLs Release folder mein pehle se hain (build.yml), is liye alag install nahi chahiye.
; - Data (DB, settings) %APPDATA%\Hanna Solutions\Hanna Garments mein hai — uninstall / update par NAHI mitta.

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\build\windows\x64\runner\Release"
#endif
#ifndef OutDir
  #define OutDir "..\installer_out"
#endif

#define AppName "Hanna Garments"
#define AppExe "ah_developer_kiryana_store.exe"

[Setup]
; Garments ka apna AppId (Kiryana wali Hanna POS se alag) — ab kabhi na badlein, isi se update pehchana jata hai.
AppId={{497F9D64-2B8F-4EB3-AB67-3834E8E537F5}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Hanna Solutions
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir={#OutDir}
; Naam fix — app ke andar update (lib/services/app_update.dart) aur publish-update isi naam ko dhoondte hain.
OutputBaseFilename=HannaGarments-Setup
SetupIconFile=app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
; Chalti app band karwa kar update kare (DB file lock na rahe).
CloseApplications=force
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Desktop par shortcut banayein"; GroupDescription: "Shortcuts:"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "vc_redist.x64.exe,PEHLE_PARHEIN.txt"

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\{#AppName} Uninstall"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Hanna Garments abhi kholein"; Flags: nowait postinstall
