; zFileTunnel-LF Windows 安装器（Inno Setup 6，与 Z-Studio 套件安装器同构）
; 用法：ISCC.exe /DStageDir=<stage> /DOutputDir=<out> /DVersion=5.1.0 installers\windows\zFileTunnel-LF.iss
; 与旧 IExpress SFX 相比：标准向导/进度/取消/静默安装，完整携带 zft_server_gui 图形服务端、z_ipc_64.dll 与 assets\icons\ui。

#ifndef StageDir
  #define StageDir "..\..\Temp\zft_stage"
#endif
#ifndef OutputDir
  #define OutputDir "..\dist"
#endif
#ifndef Version
  #define Version "5.1.0"
#endif

#define MyAppName "zFileTunnel-LF"
#define MyAppDisplayName "zFileTunnel-LF 加密文件隧道"
#define MyAppPublisher "PassByYou888"
#define MyAppURL "https://zpascal.net/project.html?id=zfiletunnel-lf"
#define MyAppExeName "zft_studio.exe"

[Setup]
AppId={{C3E7A5D2-9F14-4B7A-8E61-5D2A0F8B7C13}
AppName={#MyAppName}
AppVersion={#Version}
AppVerName={#MyAppDisplayName} {#Version}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL=https://github.com/PassByYou888/zFileTunnel-LF/issues
AppUpdatesURL=https://github.com/PassByYou888/zFileTunnel-LF/releases
VersionInfoVersion={#Version}.0
VersionInfoDescription={#MyAppName} {#Version} Setup
VersionInfoProductName={#MyAppDisplayName}
VersionInfoCompany={#MyAppPublisher}
DefaultDirName={autopf}\zFileTunnel-LF
DefaultGroupName=zFileTunnel-LF
DisableProgramGroupPage=yes
DisableDirPage=no
PrivilegesRequired=lowest
OutputDir={#OutputDir}
OutputBaseFilename=zFileTunnel-LF_v{#Version}_windows-x64-setup
SetupIconFile=..\..\assets\zft.ico
UninstallDisplayName={#MyAppDisplayName} {#Version}
UninstallDisplayIcon={app}\bin\{#MyAppExeName}
UninstallDisplaySize=52000
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
CloseApplications=yes
SetupLogging=yes
UsePreviousAppDir=no
UsePreviousGroup=no
ChangesAssociations=no

[Languages]
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: checkedonce

[Files]
Source: "{#StageDir}\bin\*"; DestDir: "{app}\bin"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#StageDir}\web\*"; DestDir: "{app}\web"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#StageDir}\docs\*"; DestDir: "{app}\docs"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#StageDir}\assets\*"; DestDir: "{app}\assets"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#StageDir}\agent-kb\*"; DestDir: "{app}\agent-kb"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#StageDir}\licenses\*"; DestDir: "{app}\licenses"; Flags: ignoreversion recursesubdirs createallsubdirs skipifsourcedoesntexist
Source: "{#StageDir}\README.md"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\README_en.md"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\LICENSE"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\NOTICE"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\THIRD_PARTY_NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\PLATFORM_COMPATIBILITY.md"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\llms.txt"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\deps-manifest.json"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\mcp-config.example.json"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#StageDir}\build-info.json"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist

[Icons]
Name: "{group}\zFileTunnel Studio"; Filename: "{app}\bin\{#MyAppExeName}"; WorkingDir: "{app}\bin"; IconFilename: "{app}\bin\{#MyAppExeName}"
Name: "{group}\zFileTunnel 服务端控制台"; Filename: "{app}\bin\zft_server_gui.exe"; WorkingDir: "{app}\bin"; IconFilename: "{app}\bin\zft_server_gui.exe"; Comment: "一键启动加密文件服务与 Web 控制台"
Name: "{group}\README"; Filename: "{app}\README.md"; Flags: createonlyiffileexists
Name: "{group}\Agent KB (Z-AgentHub)"; Filename: "{app}\agent-kb\README.md"; Flags: createonlyiffileexists
Name: "{group}\Uninstall zFileTunnel-LF"; Filename: "{uninstallexe}"
Name: "{autodesktop}\zFileTunnel Studio"; Filename: "{app}\bin\{#MyAppExeName}"; WorkingDir: "{app}\bin"; IconFilename: "{app}\bin\{#MyAppExeName}"; Tasks: desktopicon
Name: "{autodesktop}\zFileTunnel 服务端控制台"; Filename: "{app}\bin\zft_server_gui.exe"; WorkingDir: "{app}\bin"; IconFilename: "{app}\bin\zft_server_gui.exe"; Tasks: desktopicon

[Registry]
; 清理旧 PowerShell 安装器（v3/v4）留下的用户级卸载项，避免“应用和功能”出现两条记录
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Uninstall\zFileTunnel-LF"; Flags: deletekey

[Run]
Filename: "{app}\bin\{#MyAppExeName}"; WorkingDir: "{app}\bin"; Description: "{cm:LaunchProgram,#MyAppDisplayName}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\bin\zft_server_gui.exe"; WorkingDir: "{app}\bin"; Description: "打开 zFileTunnel 服务端控制台（推荐）"; Flags: nowait postinstall skipifsilent unchecked

[UninstallDelete]
Type: files; Name: "{app}\build-info.json"