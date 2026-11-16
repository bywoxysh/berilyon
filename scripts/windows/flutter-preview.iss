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

#include "legacy-install.iss"

[Setup]
AppId={#ApplicationId}
AppName=Berilyon {#ChannelTitle}
AppVersion={#AppVersion}
AppPublisher=QubeZone
DefaultDirName={localappdata}\Programs\{#InstallFolder}
DefaultGroupName=Berilyon {#ChannelTitle}
DisableProgramGroupPage=yes
DisableDirPage=yes
UsePreviousAppDir=no
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
; Windows 11 (21H2/build 22000) or a newer Windows release.
MinVersion=10.0.22000
OutputDir={#OutputDir}
OutputBaseFilename={#PackageName}-Setup
SetupIconFile=..\..\apps\flutter\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\berilyon_flutter.exe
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
Name: "{group}\Berilyon {#ChannelTitle}"; Filename: "{app}\berilyon_flutter.exe"
Name: "{userdesktop}\Berilyon {#ChannelTitle}"; Filename: "{app}\berilyon_flutter.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\berilyon_flutter.exe"; Description: "Berilyon Flutter Preview uygulamasını aç"; Flags: nowait postinstall skipifsilent
Filename: "{app}\berilyon_flutter.exe"; Flags: nowait; Check: ShouldLaunchSilent

[Code]
function ShouldLaunchSilent(): Boolean;
begin
  Result := WizardSilent;
end;
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  StopLegacyClient();
  { Never kill the process tree: Setup may be a child of the running client. }
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM berilyon_flutter.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := '';
end;

function InitializeUninstall(): Boolean;
var
  ResultCode: Integer;
begin
  StopLegacyClient();
  { Never kill the process tree: Setup may be a child of the running client. }
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM berilyon_flutter.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := True;
end;
