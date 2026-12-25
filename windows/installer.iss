[Setup]
AppId=acarva203.Peek.Desktop
AppName=Peek
AppVersion=1.0.0-beta.2
VersionInfoVersion=1.0.0.2
AppPublisher=acarva203
AppPublisherURL=https://github.com/acarva203/peek
AppSupportURL=https://github.com/acarva203/peek/issues
DefaultDirName={localappdata}\Programs\Peek
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.22000
AppMutex=Local\Peek.Desktop.Instance
SetupIconFile=Peek.ico
UninstallDisplayIcon={app}\Peek.exe
OutputDir=..\dist
OutputBaseFilename=Peek-Windows-x64-Setup
WizardStyle=modern
Compression=lzma2/fast
SolidCompression=yes
CloseApplications=no

[Files]
Source: "..\build\windows-publish\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userprograms}\Peek"; Filename: "{app}\Peek.exe"; WorkingDir: "{app}"

[Run]
Filename: "{app}\Peek.exe"; Description: "Open Peek"; Flags: nowait postinstall skipifsilent

[Registry]
; The app sets this only if the user enables Open at Login. Remove it on uninstall.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "PeekDesktop"; Flags: uninsdeletevalue
