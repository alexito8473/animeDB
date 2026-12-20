#define MyAppName "AnimeDB"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "AnimeDB"
#define MyAppExeName "AnimeDB.exe"
#define BuildDir "..\build\windows\x64\runner\Release"
#define MyAppIcon "..\assets\favicon.ico"

[Setup]
AppId={{D7A91F24-6B83-4E5C-9A12-ANIMEDB00001}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}

DefaultDirName={autopf}\AnimeDB
DefaultGroupName=AnimeDB
DisableProgramGroupPage=yes

ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

OutputDir=.
OutputBaseFilename=AnimeDB-Setup-{#MyAppVersion}

SetupIconFile={#MyAppIcon}
UninstallDisplayIcon={app}\{#MyAppExeName}

PrivilegesRequired=admin
Compression=lzma
SolidCompression=yes
WizardStyle=modern
SetupLogging=yes

CloseApplications=yes
RestartApplications=no

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "Crear acceso directo en el escritorio"; GroupDescription: "Accesos directos:"; Flags: unchecked

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\assets\image.png"; DestDir: "{app}\assets"; Flags: ignoreversion
Source: "..\assets\favicon.ico"; DestDir: "{app}\assets"; Flags: ignoreversion

[Icons]
Name: "{group}\AnimeDB"; Filename: "{app}\AnimeDB.exe"; WorkingDir: "{app}"; IconFilename: "{app}\assets\favicon.ico"; IconIndex: 0

Name: "{autodesktop}\AnimeDB"; Filename: "{app}\AnimeDB.exe"; WorkingDir: "{app}"; IconFilename: "{app}\assets\favicon.ico"; IconIndex: 0; Tasks: desktopicon
[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Iniciar AnimeDB"; WorkingDir: "{app}"; Flags: postinstall nowait skipifsilent