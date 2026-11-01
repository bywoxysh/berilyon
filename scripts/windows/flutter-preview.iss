; Private Flutter preview. No Electron feed or production deployment.
#ifndef BundleDir
  #error BundleDir is required
#endif
#ifndef OutputDir
  #error OutputDir is required
#endif
#ifndef AppVersion
  #error AppVersion is required
#endif
#ifndef PackageName
  #error PackageName is required
#endif
#ifndef ChannelTitle
  #error ChannelTitle is required
#endif
#ifndef InstallFolder
  #error InstallFolder is required
#endif
#ifndef ApplicationId
  #error ApplicationId is required
#endif

[Setup]
AppId={#ApplicationId}
AppName=QubeCord Flutter {#ChannelTitle}
AppVersion={#AppVersion}
AppPublisher=QubeZone
DefaultDirName={localappdata}\Programs\{#InstallFolder}
DefaultGroupName=QubeCord Flutter {#ChannelTitle}
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0
OutputDir={#OutputDir}
OutputBaseFilename={#PackageName}-Setup
SetupIconFile=..\..\apps\flutter\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\qubecord_flutter.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
RestartApplications=no
SetupMutex={#InstallFolder}Setup

[Tasks]
Name: "desktopicon"; Description: "Masaüstü kısayolu oluştur"; Flags: unchecked

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\QubeCord Flutter {#ChannelTitle}"; Filename: "{app}\qubecord_flutter.exe"
Name: "{userdesktop}\QubeCord Flutter {#ChannelTitle}"; Filename: "{app}\qubecord_flutter.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\qubecord_flutter.exe"; Description: "QubeCord Flutter Preview uygulamasını aç"; Flags: nowait postinstall skipifsilent
Filename: "{app}\qubecord_flutter.exe"; Flags: nowait; Check: ShouldLaunchSilent

[Code]
function ShouldLaunchSilent(): Boolean;
begin
  Result := WizardSilent;
end;
function InitializeSetup(): Boolean;
var
  ResultCode: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM qubecord_flutter.exe /T', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM qubecord_flutter.exe /T', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := '';
end;

function InitializeUninstall(): Boolean;
var
  ResultCode: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM qubecord_flutter.exe /T', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := True;
end;
