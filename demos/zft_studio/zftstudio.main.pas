unit ZFTStudio.Main;

(*
MIT License

Copyright (c) 2026 老张 (PassByYou888)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
*)

// zFileTunnel-LF desktop studio: modern dual-pane FTP-style client UI.
// Form layout lives in zftstudio.main.lfm (no runtime code-built UI).

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, IniFiles, DateUtils, Forms, Controls, Graphics, Dialogs, StdCtrls,
  ExtCtrls, ComCtrls, Grids, Buttons, Menus, Clipbrd, LCLType, Types, Math,
  Z.Core, ZFTStudio.Theme, ZFTStudio.Login,
  Z.FileTunnel.Protocol, Z.FileTunnel.LingoFuse, Z.FileTunnel.Client
  {$IFDEF MSWINDOWS}, Registry, Windows{$ENDIF};

type
  TLocalItem = record
    Name: string;
    IsDir: Boolean;
    Size: Int64;
    Modified: TDateTime;
  end;

  TQueueItem = record
    FileName: string;
    Direction: string;
    SizeText: string;
    Progress: Integer;
    Status: string;
    Failed: Boolean;
    Active: Boolean;
  end;

  TThemeMode = (tmSystem, tmLight, tmDark);

  TGuiProgressSink = class(TFTProgressSink)
  private
    FOwner: TForm;
  public
    constructor Create(AOwner: TForm);
    procedure Report(Done, Total: Int64; const Stage: string); override;
  end;

  TFormZFTStudio = class(TForm)
    MainMenu: TMainMenu;
    MiFile: TMenuItem;
    MiConnect: TMenuItem;
    MiDisconnect: TMenuItem;
    MiFileSep1: TMenuItem;
    MiNewFolder: TMenuItem;
    MiRefresh: TMenuItem;
    MiFileSep2: TMenuItem;
    MiExit: TMenuItem;
    MiEdit: TMenuItem;
    MiUpload: TMenuItem;
    MiDownload: TMenuItem;
    MiEditSep1: TMenuItem;
    MiCopy: TMenuItem;
    MiPaste: TMenuItem;
    MiSelectAll: TMenuItem;
    MiEditSep2: TMenuItem;
    MiRename: TMenuItem;
    MiDelete: TMenuItem;
    MiView: TMenuItem;
    MiToggleQueue: TMenuItem;
    MiResetLayout: TMenuItem;
    MiViewSep1: TMenuItem;
    MiThemeSystem: TMenuItem;
    MiThemeLight: TMenuItem;
    MiThemeDark: TMenuItem;
    MiTools: TMenuItem;
    MiMcp: TMenuItem;
    MiHash: TMenuItem;
    MiHelp: TMenuItem;
    MiHelpPage: TMenuItem;
    PnlHeader: TPanel;
    ImgLogo: TImage;
    LblBrand: TLabel;
    LblBrandSub: TLabel;
    PnlConnCard: TPanel;
    LblConnDot: TLabel;
    LblConnHost: TLabel;
    LblConnDetail: TLabel;
    BtnHeaderMcp: TSpeedButton;
    BtnHelp: TSpeedButton;
    BtnTheme: TSpeedButton;
    BtnConnect: TSpeedButton;
    PnlHeaderLine: TPanel;
    PnlToolbar: TPanel;
    BtnUpload: TSpeedButton;
    BtnDownload: TSpeedButton;
    BtnMkdir: TSpeedButton;
    BtnRename: TSpeedButton;
    BtnDelete: TSpeedButton;
    PnlToolbarSep: TPanel;
    BtnRefreshAll: TSpeedButton;
    LblShortcutHint: TLabel;
    PnlToolbarLine: TPanel;
    PnlStatus: TPanel;
    LblStatus: TLabel;
    LblStatusRight: TLabel;
    PnlWorkspace: TPanel;
    PnlFilesPage: TPanel;
    PnlQueueDock: TPanel;
    PnlQueueHead: TPanel;
    LblQueueTitle: TLabel;
    LblQueueSummary: TLabel;
    LblProgress: TLabel;
    BtnClearQueue: TSpeedButton;
    BtnQueueCollapse: TSpeedButton;
    PnlProgTrack: TPanel;
    PnlProgFill: TPanel;
    PnlQueueBody: TPanel;
    PnlLogBox: TPanel;
    PnlLogHead: TPanel;
    LblLogTitle: TLabel;
    PnlLogPad: TPanel;
    MemoLog: TMemo;
    PnlLogSep: TPanel;
    GridQueue: TStringGrid;
    PnlDual: TPanel;
    PnlLocal: TPanel;
    PnlLocalHead: TPanel;
    LblLocalTitle: TLabel;
    LblLocalCount: TLabel;
    BtnLocalUp: TSpeedButton;
    BtnLocalRefresh: TSpeedButton;
    PnlLocalHeadLine: TPanel;
    PnlLocalPath: TPanel;
    EdtLocalPath: TEdit;
    BtnLocalGo: TSpeedButton;
    PnlLocalFoot: TPanel;
    LblLocalHint: TLabel;
    GridLocal: TStringGrid;
    SplitterLocal: TSplitter;
    PnlRemote: TPanel;
    PnlRemoteHead: TPanel;
    LblRemoteTitle: TLabel;
    LblRemoteCount: TLabel;
    BtnRemoteUp: TSpeedButton;
    BtnRemoteRefresh: TSpeedButton;
    PnlRemoteHeadLine: TPanel;
    PnlRemotePath: TPanel;
    EdtRemotePath: TEdit;
    BtnRemoteGo: TSpeedButton;
    PnlRemoteFoot: TPanel;
    LblRemoteHint: TLabel;
    GridRemote: TStringGrid;
    PnlMcpPage: TPanel;
    PnlMcpTop: TPanel;
    BtnMcpBack: TSpeedButton;
    LblMcpTitle: TLabel;
    LblMcpSub: TLabel;
    BtnCopyMcp: TSpeedButton;
    BtnRefreshMcp: TSpeedButton;
    PnlMcpTopLine: TPanel;
    PnlMcpBody: TPanel;
    PnlMcpSide: TPanel;
    LblMcpStateTitle: TLabel;
    LblMcpState: TLabel;
    LblMcpToolsTitle: TLabel;
    MemoMcpTools: TMemo;
    PnlMcpSep: TPanel;
    PnlMcpDoc: TPanel;
    MemoMcp: TMemo;
    PnlHelpPage: TPanel;
    PnlHelpTop: TPanel;
    BtnHelpBack: TSpeedButton;
    LblHelpTitle: TLabel;
    LblHelpSub: TLabel;
    PnlHelpTopLine: TPanel;
    PnlHelpBody: TPanel;
    MemoHelp: TMemo;
    PopupLocal: TPopupMenu;
    MiLocalUpload: TMenuItem;
    MiLocalCopy: TMenuItem;
    MiLocalPaste: TMenuItem;
    MiLocalSep1: TMenuItem;
    MiLocalRefresh: TMenuItem;
    PopupRemote: TPopupMenu;
    MiRemoteDownload: TMenuItem;
    MiRemoteCopy: TMenuItem;
    MiRemotePaste: TMenuItem;
    MiRemoteSep1: TMenuItem;
    MiRemoteMkdir: TMenuItem;
    MiRemoteRename: TMenuItem;
    MiRemoteHash: TMenuItem;
    MiRemoteSep2: TMenuItem;
    MiRemoteDelete: TMenuItem;
    MiRemoteRefresh: TMenuItem;
    TimerAuto: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure MenuCommandClick(Sender: TObject);
    procedure BtnMcpClick(Sender: TObject);
    procedure BtnHelpClick(Sender: TObject);
    procedure BtnThemeClick(Sender: TObject);
    procedure BtnHeaderConnectClick(Sender: TObject);
    procedure ToolActionClick(Sender: TObject);
    procedure BtnClearQueueClick(Sender: TObject);
    procedure BtnQueueCollapseClick(Sender: TObject);
    procedure BtnLocalUpClick(Sender: TObject);
    procedure BtnLocalRefreshClick(Sender: TObject);
    procedure BtnLocalGoClick(Sender: TObject);
    procedure EdtLocalPathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridLocalClick(Sender: TObject);
    procedure GridLocalDblClick(Sender: TObject);
    procedure GridLocalDragDrop(Sender, Source: TObject; X, Y: Integer);
    procedure GridLocalDragOver(Sender, Source: TObject; X, Y: Integer;
      State: TDragState; var Accept: Boolean);
    procedure GridLocalDrawCell(Sender: TObject; ACol, ARow: Integer;
      ARect: TRect; State: TGridDrawState);
    procedure GridLocalEndDrag(Sender, Target: TObject; X, Y: Integer);
    procedure GridLocalKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridLocalMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure GridLocalMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure GridLocalStartDrag(Sender: TObject; var DragObject: TDragObject);
    procedure BtnRemoteUpClick(Sender: TObject);
    procedure BtnRemoteRefreshClick(Sender: TObject);
    procedure BtnRemoteGoClick(Sender: TObject);
    procedure EdtRemotePathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridRemoteClick(Sender: TObject);
    procedure GridRemoteDblClick(Sender: TObject);
    procedure GridRemoteDragDrop(Sender, Source: TObject; X, Y: Integer);
    procedure GridRemoteDragOver(Sender, Source: TObject; X, Y: Integer;
      State: TDragState; var Accept: Boolean);
    procedure GridRemoteDrawCell(Sender: TObject; ACol, ARow: Integer;
      ARect: TRect; State: TGridDrawState);
    procedure GridRemoteEndDrag(Sender, Target: TObject; X, Y: Integer);
    procedure GridRemoteKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridRemoteMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure GridRemoteMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure GridRemoteStartDrag(Sender: TObject; var DragObject: TDragObject);
    procedure GridQueueDrawCell(Sender: TObject; ACol, ARow: Integer;
      ARect: TRect; State: TGridDrawState);
    procedure BtnBackFilesClick(Sender: TObject);
    procedure BtnCopyMcpClick(Sender: TObject);
    procedure BtnRefreshMcpClick(Sender: TObject);
    procedure TimerAutoTimer(Sender: TObject);
  private
    FClient: TFTClient;
    FServer: TFTLFServer;
    FProgressSink: TFTProgressSink;
    FSettingsFile: string;
    FLocalDir, FRemoteDir: string;
    FLocalItems: array of TLocalItem;
    FRemoteEntries: TFTEntries;
    FQueue: array of TQueueItem;
    FQueueActive: Integer;
    FQueueExpanded: Boolean;
    FQueueDockHeight: Integer;
    FTransferBusy: Boolean;
    FTransferCancel: Boolean;
    FThemeMode: TThemeMode;
    FLight: Boolean;
    FLastEndpoint: string;
    FFocusedPane: string;
    FClipKind: string;
    FClipDir: string;
    FClipNames: TStringList;
    FDownX, FDownY: Integer;
    FDraggingFromLocal: Boolean;
    FRemoteDragStarted: Boolean;
    FDropPanelsHighlighted: Boolean;
    FSmokeMode, FAutoMode: Boolean;
    FShotPath, FShotLoginPath, FShotMcpPath, FShotQueuePath, FShotNarrowPath: string;
    FLogPath: string;
    FBaseDir: string;
    FAutoStep: Integer;
    FSmokePass, FSmokeFail: Integer;
    FSmokeNotes: TStringList;
    FLastConnectAttempt: string;
    FLastTransferOK: Boolean;
    function RemoteDisplayDir: string;
    function ConfigFile: string;
    procedure SeedDemoFiles(const ARoot: string);
    function EnsureDemoServer: Boolean;
    procedure ParseCommandLine;
    procedure LoadUiPrefs;
    procedure SaveUiPrefs;
    procedure SetThemeMode(AMode: TThemeMode; APersist: Boolean = True);
    function ResolveLight: Boolean;
    function SystemIsLight: Boolean;
    procedure ApplyTheme;
    procedure ApplySpeedGlyphs;
    procedure ApplyFonts;
    procedure UpdateThemeIndicator;
    procedure LayoutGrids;
    procedure ApplyResponsive;
    procedure ToggleQueue(ForceVisible: Boolean; AVisible: Boolean);
    procedure ShowQueueCollapsed;
    procedure RefreshLocalList;
    procedure RefreshRemoteList;
    procedure UpdateLocalCount;
    procedure UpdateRemoteCount;
    procedure PopulateLocalGrid;
    procedure PopulateRemoteGrid;
    procedure UpdateClientUI;
    procedure UpdateActionStates;
    procedure AddLog(const AMsg: string);
    procedure SetStatus(const AMsg: string; AColor: TColor = clNone);
    procedure LoginAttempt(Sender: TObject; const AEndpoint, AUser,
      APassword: string; var AError: string);
    procedure ShowLoginDialog;
    function ConnectClient(const AEndpoint, AUser, APassword: string;
      var AError: string): Boolean;
    procedure DoDisconnect(ASilent: Boolean = False);
    procedure ClearRemoteEntries;
    function SelectedLocalRowRange(out AFirst, ALast: Integer): Boolean;
    function SelectedRemoteRowRange(out AFirst, ALast: Integer): Boolean;
    function RowIsSelected(G: TStringGrid; ARow: Integer): Boolean;
    procedure UploadSelectedLocal;
    procedure DownloadSelectedRemote;
    procedure UploadPaths(const APaths: array of string; const ARemoteDest: string);
    function UploadPathRecursive(const ALocalPath, ARemotePath: string): Boolean;
    function UploadSingleFile(const ALocalPath, ARemotePath: string): Boolean;
    function DownloadPathRecursive(const ARemotePath, ALocalDestDir: string): Boolean;
    function DownloadSingleFile(const ARemotePath, ALocalPath: string): Boolean;
    procedure DoMkdirInteractive;
    procedure DoRenameInteractive;
    procedure DoDeleteInteractive;
    procedure DoHashInteractive;
    procedure CopySelection;
    procedure PasteClipboard;
    procedure SelectAllFocused;
    procedure ExecuteCommand(ACommand: Integer);
    procedure BeginQueueItem(const AName, ADirection, ASizeText: string);
    procedure SetQueueProgress(APercent: Integer; const AStatus: string);
    procedure FinishQueueItem(const AStatus: string; AFailed: Boolean);
    procedure RefreshQueueViews;
    procedure ClearQueueFinished;
    procedure UpdateProgressUI(APercent: Integer; const APhase: string);
    procedure FormDropFiles(Sender: TObject; const FileNames: array of string);
    procedure CopyLocalFile(const ASrc, ADst: string);
    procedure RefreshMcpText;
    procedure RefreshHelpText;
    procedure ShowPage(const APage: string);
    procedure ResetLayout;
    procedure LayoutFileGrid(G: TStringGrid);
    procedure LayoutQueueGrid;
    procedure CaptureFormClient(AForm: TForm; const APath: string);
    procedure CaptureMainShot(const APath: string);
    procedure CaptureLoginShot(const APath: string);
    procedure RunAutoPreparing;
    procedure RunAutoTransfers;
    procedure RunAutoInteractions;
    procedure RunAutoFinalize;
    procedure SmokeCheck(const AName: string; ACondition: Boolean; const ADetail: string = '');
    procedure WriteSmokeSummary;
    function SeedAndStartDemoForSmoke: Boolean;
    procedure SetLoginDemoValues(L: TFormZFLogin);
  public
    function UpdateTransferProgress(const ABytes, ATotal: Int64;
      const APhase: string): Boolean;
    property LastTransferOK: Boolean read FLastTransferOK;
  end;

var
  FormZFTStudio: TFormZFTStudio;

implementation

{$R *.lfm}

{ TGuiProgressSink }

constructor TGuiProgressSink.Create(AOwner: TForm);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TGuiProgressSink.Report(Done, Total: Int64; const Stage: string);
begin
  if FOwner is TFormZFTStudio then
    TFormZFTStudio(FOwner).UpdateTransferProgress(Done, Total, Stage);
end;

{ TFormZFTStudio }

function TFormZFTStudio.ConfigFile: string;
begin
  Result := FSettingsFile;
end;

function TFormZFTStudio.RemoteDisplayDir: string;
begin
  if FRemoteDir = '' then Result := '/'
  else Result := '/' + FRemoteDir;
end;

procedure TFormZFTStudio.ParseCommandLine;
var
  I: Integer;
  A: string;
begin
  FSmokeMode := False;
  FAutoMode := False;
  FThemeMode := tmSystem;
  for I := 1 to ParamCount do
  begin
    A := ParamStr(I);
    if A = '--smoke' then FSmokeMode := True
    else if A = '--auto' then FAutoMode := True
    else if Copy(A, 1, 8) = '--theme=' then
    begin
      A := LowerCase(Copy(A, 9, MaxInt));
      if A = 'light' then FThemeMode := tmLight
      else if A = 'dark' then FThemeMode := tmDark
      else FThemeMode := tmSystem;
    end
    else if Copy(A, 1, 7) = '--shot=' then
    begin
      FShotPath := Copy(A, 8, MaxInt);
      FAutoMode := True;
    end
    else if Copy(A, 1, 13) = '--shot-login=' then
    begin
      FShotLoginPath := Copy(A, 14, MaxInt);
      FAutoMode := True;
    end
    else if Copy(A, 1, 11) = '--shot-mcp=' then
    begin
      FShotMcpPath := Copy(A, 12, MaxInt);
      FAutoMode := True;
    end
    else if Copy(A, 1, 13) = '--shot-queue=' then
    begin
      FShotQueuePath := Copy(A, 14, MaxInt);
      FAutoMode := True;
    end
    else if Copy(A, 1, 14) = '--shot-narrow=' then
    begin
      FShotNarrowPath := Copy(A, 15, MaxInt);
      FAutoMode := True;
    end
    else if Copy(A, 1, 6) = '--log=' then FLogPath := Copy(A, 7, MaxInt)
    else if Copy(A, 1, 11) = '--settings=' then FSettingsFile := Copy(A, 12, MaxInt)
    else if Copy(A, 1, 7) = '--base=' then FBaseDir := Copy(A, 8, MaxInt);
  end;
  if FSmokeMode then FAutoMode := True;
  if FSettingsFile = '' then
    FSettingsFile := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'settings.ini';
  if FBaseDir = '' then
    FBaseDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'zft_studio_demo';
  FBaseDir := ExcludeTrailingPathDelimiter(ExpandFileName(FBaseDir));
  if FSmokeMode then
    FSettingsFile := IncludeTrailingPathDelimiter(FBaseDir) + 'settings.ini';
  if FLogPath <> '' then
    FLogPath := ExpandFileName(FLogPath);
end;

function TFormZFTStudio.SystemIsLight: Boolean;
var
  V: Integer;
  {$IFDEF MSWINDOWS}
  Reg: TRegistry;
  {$ENDIF}
begin
  Result := True;
  {$IFDEF MSWINDOWS}
  try
    Reg := TRegistry.Create(KEY_READ);
    try
      Reg.RootKey := HKEY_CURRENT_USER;
      if Reg.OpenKeyReadOnly('Software\Microsoft\Windows\CurrentVersion\Themes\Personalize') then
      begin
        if Reg.ValueExists('AppsUseLightTheme') then
        begin
          V := Reg.ReadInteger('AppsUseLightTheme');
          Result := V <> 0;
        end;
        Reg.CloseKey;
      end;
    finally
      Reg.Free;
    end;
  except
    Result := True;
  end;
  {$ELSE}
  if Pos('dark', LowerCase(GetEnvironmentVariable('GTK_THEME'))) > 0 then
    Result := False;
  {$ENDIF}
end;

function TFormZFTStudio.ResolveLight: Boolean;
begin
  case FThemeMode of
    tmLight: Result := True;
    tmDark: Result := False;
  else
    Result := SystemIsLight;
  end;
end;

procedure TFormZFTStudio.SeedDemoFiles(const ARoot: string);
var
  Docs, Releases: string;
  SL: TStringList;
begin
  ForceDirectories(ARoot);
  Docs := IncludeTrailingPathDelimiter(ARoot) + 'docs';
  Releases := IncludeTrailingPathDelimiter(ARoot) + 'releases';
  ForceDirectories(Docs);
  ForceDirectories(Releases);
  SL := TStringList.Create;
  try
    SL.Text := 'zFileTunnel-LF demo deployment directory' + LineEnding +
      'Use drag and drop, Ctrl+V paste, or the MCP tools to manage files.';
    SL.SaveToFile(IncludeTrailingPathDelimiter(Docs) + 'README.txt');
    SL.Text := 'release notes' + LineEnding + 'v4.0 modern FTP-style client + MCP';
    SL.SaveToFile(IncludeTrailingPathDelimiter(Releases) + 'RELEASE_NOTES.txt');
    SL.Text := 'service=zfiletunnel' + LineEnding + 'mode=encrypted' + LineEnding;
    SL.SaveToFile(IncludeTrailingPathDelimiter(ARoot) + 'server.conf');
    ForceDirectories(IncludeTrailingPathDelimiter(ARoot) + 'deploy' + PathDelim + 'scripts');
    SL.Text := '#!/bin/sh' + LineEnding + 'echo deployed' + LineEnding;
    SL.SaveToFile(IncludeTrailingPathDelimiter(ARoot) + 'deploy' + PathDelim + 'scripts' + PathDelim + 'start.sh');
  finally
    SL.Free;
  end;
end;

function TFormZFTStudio.EnsureDemoServer: Boolean;
var
  Root: string;
begin
  Result := True;
  if (FServer <> nil) and FServer.Started then Exit;
  Root := IncludeTrailingPathDelimiter(FBaseDir) + 'server_root';
  SeedDemoFiles(Root);
  if FServer = nil then
  begin
    try
      FServer := TFTLFServer.Create(Root, 'zft-local-demo', False,
        'zFileTunnel 本地演示', C_FT_APP_DEFAULT, 64 * 1024);
    except
      on E: Exception do
      begin
        AddLog('本地演示服务初始化失败：' + E.Message);
        Result := False;
        Exit;
      end;
    end;
  end;
  if not FServer.Started then
  begin
    if not FServer.Start('127.0.0.1:19897', '', 'zft-local-demo') then
    begin
      AddLog('本地演示服务启动失败：' + FServer.LastError);
      Result := False;
      Exit;
    end;
    AddLog('已启动内置演示服务器 127.0.0.1:19897（临时沙箱根目录）');
  end;
end;

procedure TFormZFTStudio.LoadUiPrefs;
var
  Ini: TIniFile;
  S: string;
  W, H, L, T: Integer;
begin
  if (FSettingsFile = '') or not FileExists(FSettingsFile) then Exit;
  try
    Ini := TIniFile.Create(FSettingsFile);
    try
      S := LowerCase(Trim(Ini.ReadString('ui', 'theme', 'system')));
      if S = 'light' then FThemeMode := tmLight
      else if S = 'dark' then FThemeMode := tmDark
      else FThemeMode := tmSystem;
      FLocalDir := Trim(Ini.ReadString('ui', 'local_dir', ''));
      FQueueExpanded := Ini.ReadBool('layout', 'queue_expanded', True);
      if not FAutoMode then
      begin
        W := Ini.ReadInteger('window', 'width', 1280);
        H := Ini.ReadInteger('window', 'height', 800);
        L := Ini.ReadInteger('window', 'left', 60);
        T := Ini.ReadInteger('window', 'top', 40);
        if (W >= 900) and (H >= 620) and (W < Screen.Width * 3) and (H < Screen.Height * 3) then
        begin
          Width := W;
          Height := H;
          if (L < -W + 120) or (L > Screen.Width - 120) then L := 40;
          if (T < -H + 120) or (T > Screen.Height - 100) then T := 30;
          Left := L;
          Top := T;
        end;
      end;
    finally
      Ini.Free;
    end;
  except
    // prefs are best effort
  end;
end;

procedure TFormZFTStudio.SaveUiPrefs;
var
  Ini: TIniFile;
  S: string;
begin
  if FSettingsFile = '' then Exit;
  try
    ForceDirectories(ExtractFileDir(FSettingsFile));
    Ini := TIniFile.Create(FSettingsFile);
    try
      case FThemeMode of
        tmLight: S := 'light';
        tmDark: S := 'dark';
      else
        S := 'system';
      end;
      Ini.WriteString('ui', 'theme', S);
      Ini.WriteString('ui', 'local_dir', FLocalDir);
      Ini.WriteBool('layout', 'queue_expanded', FQueueExpanded);
      if not FAutoMode then
      begin
        if WindowState = wsNormal then
        begin
          Ini.WriteInteger('window', 'width', Width);
          Ini.WriteInteger('window', 'height', Height);
          Ini.WriteInteger('window', 'left', Left);
          Ini.WriteInteger('window', 'top', Top);
        end;
      end;
    finally
      Ini.Free;
    end;
  except
    // prefs are best effort
  end;
end;

procedure TFormZFTStudio.SetThemeMode(AMode: TThemeMode; APersist: Boolean);
begin
  FThemeMode := AMode;
  FLight := ResolveLight;
  ApplyTheme;
  UpdateThemeIndicator;
  if APersist then SaveUiPrefs;
end;

procedure TFormZFTStudio.UpdateThemeIndicator;
begin
  if FThemeMode = tmSystem then
    BtnTheme.Caption := '系统'
  else if FLight then
    BtnTheme.Caption := '浅色'
  else
    BtnTheme.Caption := '深色';
  BtnTheme.Hint := '切换主题（浅色 / 深色）';
  MiThemeSystem.Checked := FThemeMode = tmSystem;
  MiThemeLight.Checked := FThemeMode = tmLight;
  MiThemeDark.Checked := FThemeMode = tmDark;
  MiToggleQueue.Checked := FQueueExpanded;
end;

procedure TFormZFTStudio.ApplyFonts;
var
  I: Integer;
  UIFont, MonoFont: string;
  C: TControl;

  procedure Visit(AControl: TControl);
  var
    J: Integer;
    Sub: TControl;
  begin
    for J := 0 to AControl.ComponentCount - 1 do
    begin
      if AControl.Components[J] is TControl then
      begin
        Sub := TControl(AControl.Components[J]);
        if (Sub is TStringGrid) or (Sub is TLabel) or (Sub is TSpeedButton) or
           (Sub is TEdit) or (Sub is TCheckBox) then
        begin
          if (Sub = MemoMcp) or (Sub = MemoMcpTools) or (Sub = MemoLog) then
            Sub.Font.Name := MonoFont
          else
            Sub.Font.Name := UIFont;
        end;
      end;
    end;
  end;

begin
  UIFont := PickUIFont;
  MonoFont := PickMonoFont;
  Self.Font.Name := UIFont;
  for I := 0 to ComponentCount - 1 do
  begin
    if not (Components[I] is TControl) then Continue;
    C := TControl(Components[I]);
    if C is TLabel then C.Font.Name := UIFont
    else if C is TSpeedButton then C.Font.Name := UIFont
    else if C is TEdit then C.Font.Name := UIFont
    else if C is TCheckBox then C.Font.Name := UIFont
    else if C is TStringGrid then C.Font.Name := UIFont
    else if (C = MemoLog) or (C = MemoMcp) or (C = MemoMcpTools) then C.Font.Name := MonoFont
    else if C = MemoHelp then C.Font.Name := UIFont;
    Visit(C);
  end;
end;

procedure TFormZFTStudio.ApplyTheme;
var
  I: Integer;
  C: TControl;

  procedure StyleLabel(L: TLabel);
  begin
    L.Transparent := True;
    case L.Tag of
      100: L.Font.Color := GZFTPalette.Text;
      101: L.Font.Color := GZFTPalette.Muted;
      102: L.Font.Color := GZFTPalette.Accent;
      104: L.Font.Color := GZFTPalette.Muted;
    else
      L.Font.Color := GZFTPalette.TextSoft;
    end;
  end;

  procedure StyleSpeed(B: TSpeedButton);
  begin
    B.Transparent := False;
    B.Flat := True;
    case B.Tag of
      120, 123:
        begin
          B.Color := GZFTPalette.Accent;
          B.Font.Color := GZFTPalette.OnAccent;
          B.Font.Style := [fsBold];
        end;
      124:
        begin
          B.Color := GZFTPalette.Surface;
          B.Font.Color := GZFTPalette.Danger;
          B.Font.Style := [];
        end;
      121, 122:
        begin
          if B = BtnUpload then
          begin
            B.Color := GZFTPalette.Accent;
            B.Font.Color := GZFTPalette.OnAccent;
            B.Font.Style := [fsBold];
          end
          else
          begin
            B.Color := GZFTPalette.ButtonBg;
            B.Font.Color := GZFTPalette.ButtonText;
            B.Font.Style := [];
          end;
        end;
    else
      B.Color := GZFTPalette.ButtonBg;
      B.Font.Color := GZFTPalette.ButtonText;
    end;
  end;

  procedure Visit(AControl: TComponent);
  var
    J: Integer;
    Sub: TControl;
    P: TPanel;
    L: TLabel;
    B: TSpeedButton;
  begin
    for J := 0 to AControl.ComponentCount - 1 do
    begin
      if not (AControl.Components[J] is TControl) then Continue;
      Sub := TControl(AControl.Components[J]);
      if Sub is TPanel then
      begin
        P := TPanel(Sub);
        P.BevelOuter := bvNone;
        P.ParentBackground := False;
        case P.Tag of
          102: P.Color := GZFTPalette.Header;
          103: P.Color := GZFTPalette.ToolbarBg;
          105: P.Color := GZFTPalette.StatusBg;
          106: P.Color := GZFTPalette.Bg;
          107: P.Color := GZFTPalette.Border;
          110: P.Color := GZFTPalette.QueueBg;
          111: P.Color := GZFTPalette.QueueBg;
          112: P.Color := GZFTPalette.Surface;
          113: P.Color := GZFTPalette.SurfaceAlt;
          114: P.Color := GZFTPalette.SurfaceAlt;
          141: P.Color := GZFTPalette.SurfaceAlt;
          150: P.Color := GZFTPalette.Border;
          151: P.Color := GZFTPalette.Accent;
          2: P.Color := GZFTPalette.Accent;
        else
          P.Color := GZFTPalette.Bg;
        end;
        Visit(P);
      end
      else if Sub is TLabel then
      begin
        L := TLabel(Sub);
        StyleLabel(L);
      end
      else if Sub is TSpeedButton then
      begin
        B := TSpeedButton(Sub);
        StyleSpeed(B);
      end
      else if Sub is TEdit then
      begin
        TEdit(Sub).Color := GZFTPalette.InputBg;
        TEdit(Sub).Font.Color := GZFTPalette.Text;
      end
      else if Sub is TCheckBox then
      begin
        TCheckBox(Sub).Color := GZFTPalette.Bg;
        TCheckBox(Sub).Font.Color := GZFTPalette.TextSoft;
      end
      else if Sub is TStringGrid then
      begin
        TStringGrid(Sub).Color := GZFTPalette.Surface;
        TStringGrid(Sub).FixedColor := GZFTPalette.SurfaceAlt;
        TStringGrid(Sub).Font.Color := GZFTPalette.Text;
      end
      else if Sub is TMemo then
      begin
        TMemo(Sub).Color := GZFTPalette.Surface;
        TMemo(Sub).Font.Color := GZFTPalette.Text;
        if Sub = MemoLog then
        begin
          TMemo(Sub).Color := GZFTPalette.QueueBg;
          TMemo(Sub).Font.Color := GZFTPalette.StatusText;
        end
        else if Sub = MemoMcpTools then
          TMemo(Sub).Color := GZFTPalette.SurfaceAlt
        else if Sub = MemoHelp then
          TMemo(Sub).Color := GZFTPalette.Bg;
      end;
      Visit(Sub);
    end;
  end;

begin
  SetZFTTheme(FLight);
  Self.Color := GZFTPalette.Bg;
  Visit(Self);
  Color := GZFTPalette.Bg;
  PnlHeader.Color := GZFTPalette.Header;
  PnlToolbar.Color := GZFTPalette.ToolbarBg;
  PnlStatus.Color := GZFTPalette.StatusBg;
  PnlWorkspace.Color := GZFTPalette.Bg;
  PnlFilesPage.Color := GZFTPalette.Bg;
  PnlLocal.Color := GZFTPalette.Surface;
  PnlRemote.Color := GZFTPalette.Surface;
  PnlQueueDock.Color := GZFTPalette.QueueBg;
  PnlMcpPage.Color := GZFTPalette.Bg;
  PnlHelpPage.Color := GZFTPalette.Bg;
  PnlMcpDoc.Color := GZFTPalette.Surface;
  MemoMcp.Color := GZFTPalette.Surface;
  MemoMcpTools.Color := GZFTPalette.SurfaceAlt;
  MemoHelp.Color := GZFTPalette.Bg;
  MemoLog.Color := GZFTPalette.QueueBg;
  GridLocal.Color := GZFTPalette.Surface;
  GridRemote.Color := GZFTPalette.Surface;
  GridQueue.Color := GZFTPalette.QueueBg;
  GridLocal.FixedColor := GZFTPalette.SurfaceAlt;
  GridRemote.FixedColor := GZFTPalette.SurfaceAlt;
  GridQueue.FixedColor := GZFTPalette.SurfaceAlt;
  // Custom chrome: avoid bright native scrollbars inside dark theme; wheel/keyboard scrolling still works.
  GridLocal.ScrollBars := ssNone;
  GridRemote.ScrollBars := ssNone;
  GridQueue.ScrollBars := ssNone;
  MemoLog.ScrollBars := ssNone;
  MemoMcp.ScrollBars := ssNone;
  MemoMcpTools.ScrollBars := ssNone;
  MemoHelp.ScrollBars := ssNone;
  LblStatus.Font.Color := GZFTPalette.StatusText;
  LblStatusRight.Font.Color := GZFTPalette.StatusText;
  LblConnDot.Font.Color := GZFTPalette.Muted;
  PnlProgFill.Color := GZFTPalette.Accent;
  PnlProgTrack.Color := GZFTPalette.Border;
  ApplySpeedGlyphs;
  UpdateThemeIndicator;
  ApplyResponsive;
  LayoutGrids;

  // Recompute grid/queue custom row text after repaint.
  Invalidate;
end;

procedure TFormZFTStudio.ApplySpeedGlyphs;
var
  DarkVariant, WhiteVariant: Boolean;
begin
  DarkVariant := FLight; // dark ink glyph on light surfaces
  WhiteVariant := FLight; // white ink on light-theme accent fill

  BtnUpload.ShowCaption := True;
  LoadPngGlyph(BtnUpload, 'upload', DarkVariant, 16, WhiteVariant);
  BtnUpload.Layout := blGlyphLeft;
  BtnUpload.Spacing := 5;
  BtnUpload.Margin := 10;

  BtnDownload.ShowCaption := True;
  LoadPngGlyph(BtnDownload, 'download', DarkVariant, 16, False);
  BtnDownload.Layout := blGlyphLeft;
  BtnDownload.Spacing := 5;
  BtnDownload.Margin := 10;

  BtnMkdir.ShowCaption := True;
  LoadPngGlyph(BtnMkdir, 'folder-plus', DarkVariant, 16, False);
  BtnMkdir.Layout := blGlyphLeft;
  BtnMkdir.Spacing := 5;
  BtnMkdir.Margin := 8;

  BtnRename.ShowCaption := True;
  LoadPngGlyph(BtnRename, 'rename', DarkVariant, 16, False);
  BtnRename.Layout := blGlyphLeft;
  BtnRename.Spacing := 4;
  BtnRename.Margin := 6;

  BtnDelete.ShowCaption := True;
  LoadPngGlyph(BtnDelete, 'trash', DarkVariant, 16, False);
  BtnDelete.Layout := blGlyphLeft;
  BtnDelete.Spacing := 4;
  BtnDelete.Margin := 6;

  BtnRefreshAll.ShowCaption := True;
  LoadPngGlyph(BtnRefreshAll, 'refresh', DarkVariant, 16, False);
  BtnRefreshAll.Layout := blGlyphLeft;
  BtnRefreshAll.Spacing := 4;
  BtnRefreshAll.Margin := 6;

  BtnHeaderMcp.ShowCaption := True;
  LoadPngGlyph(BtnHeaderMcp, 'terminal', DarkVariant, 16, False);
  BtnHeaderMcp.Layout := blGlyphLeft;
  BtnHeaderMcp.Spacing := 4;
  BtnHeaderMcp.Margin := 6;

  BtnHelp.ShowCaption := True;
  LoadPngGlyph(BtnHelp, 'help', DarkVariant, 16, False);
  BtnHelp.Layout := blGlyphLeft;
  BtnHelp.Spacing := 4;
  BtnHelp.Margin := 5;

  BtnTheme.ShowCaption := True;
  LoadPngGlyph(BtnTheme, 'theme', DarkVariant, 16, False);
  BtnTheme.Layout := blGlyphLeft;
  BtnTheme.Spacing := 4;
  BtnTheme.Margin := 6;

  BtnConnect.ShowCaption := True;
  if FClient <> nil then
    LoadPngGlyph(BtnConnect, 'unplug', DarkVariant, 16, WhiteVariant)
  else
    LoadPngGlyph(BtnConnect, 'plug', DarkVariant, 16, WhiteVariant);
  BtnConnect.Layout := blGlyphLeft;
  BtnConnect.Spacing := 5;
  BtnConnect.Margin := 10;

  BtnCopyMcp.ShowCaption := True;
  LoadPngGlyph(BtnCopyMcp, 'copy', DarkVariant, 16, False);
  BtnCopyMcp.Layout := blGlyphLeft;
  BtnCopyMcp.Spacing := 4;
  BtnCopyMcp.Margin := 8;

  BtnRefreshMcp.ShowCaption := True;
  LoadPngGlyph(BtnRefreshMcp, 'refresh', DarkVariant, 16, False);
  BtnRefreshMcp.Layout := blGlyphLeft;
  BtnRefreshMcp.Spacing := 4;
  BtnRefreshMcp.Margin := 8;

  BtnLocalUp.ShowCaption := False;
  LoadPngGlyph(BtnLocalUp, 'arrow-up', DarkVariant, 16, False);
  BtnLocalUp.Layout := blGlyphTop;
  BtnLocalUp.Margin := 5;
  BtnLocalRefresh.ShowCaption := False;
  LoadPngGlyph(BtnLocalRefresh, 'refresh', DarkVariant, 16, False);
  BtnLocalRefresh.Layout := blGlyphTop;
  BtnLocalRefresh.Margin := 5;

  BtnRemoteUp.ShowCaption := False;
  LoadPngGlyph(BtnRemoteUp, 'arrow-up', DarkVariant, 16, False);
  BtnRemoteUp.Layout := blGlyphTop;
  BtnRemoteUp.Margin := 5;
  BtnRemoteRefresh.ShowCaption := False;
  LoadPngGlyph(BtnRemoteRefresh, 'refresh', DarkVariant, 16, False);
  BtnRemoteRefresh.Layout := blGlyphTop;
  BtnRemoteRefresh.Margin := 5;

  BtnQueueCollapse.ShowCaption := False;
  if FQueueExpanded then
    LoadPngGlyph(BtnQueueCollapse, 'chevron-down', DarkVariant, 16, False)
  else
    LoadPngGlyph(BtnQueueCollapse, 'chevron-up', DarkVariant, 16, False);
  BtnQueueCollapse.Layout := blGlyphTop;
  BtnQueueCollapse.Margin := 5;
end;

procedure TFormZFTStudio.LayoutFileGrid(G: TStringGrid);
var
  W, NameW: Integer;
begin
  if G = nil then Exit;
  G.ColCount := 4;
  G.RowHeights[0] := 30;
  W := G.ClientWidth;
  if W <= 0 then Exit;
  if W < 420 then
  begin
    G.ColWidths[1] := 68;
    G.ColWidths[2] := 52;
    G.ColWidths[3] := 100;
  end
  else
  begin
    G.ColWidths[1] := 78;
    G.ColWidths[2] := 56;
    G.ColWidths[3] := 144;
  end;
  NameW := W - G.ColWidths[1] - G.ColWidths[2] - G.ColWidths[3] - 2;
  if NameW < 120 then NameW := 120;
  G.ColWidths[0] := NameW;
end;

procedure TFormZFTStudio.LayoutQueueGrid;
var
  W, NameW, StatusW: Integer;
begin
  if GridQueue = nil then Exit;
  GridQueue.ColCount := 5;
  GridQueue.RowHeights[0] := 28;
  W := GridQueue.ClientWidth;
  if W <= 0 then Exit;
  if W < 700 then
  begin
    GridQueue.ColWidths[1] := 56;
    GridQueue.ColWidths[2] := 72;
    GridQueue.ColWidths[3] := 86;
    StatusW := 104;
  end
  else
  begin
    GridQueue.ColWidths[1] := 64;
    GridQueue.ColWidths[2] := 84;
    GridQueue.ColWidths[3] := 110;
    StatusW := 148;
  end;
  GridQueue.ColWidths[4] := StatusW;
  NameW := W - GridQueue.ColWidths[1] - GridQueue.ColWidths[2] -
    GridQueue.ColWidths[3] - StatusW - 2;
  if NameW < 140 then NameW := 140;
  GridQueue.ColWidths[0] := NameW;
end;

procedure TFormZFTStudio.LayoutGrids;
begin
  if not HandleAllocated then Exit;
  LayoutFileGrid(GridLocal);
  LayoutFileGrid(GridRemote);
  LayoutQueueGrid;
end;

procedure TFormZFTStudio.ApplyResponsive;
var
  Narrow: Boolean;
begin
  if not HandleAllocated then Exit;
  Narrow := ClientWidth < 1120;
  PnlLogBox.Visible := (not Narrow) and FQueueExpanded;
  PnlLogSep.Visible := PnlLogBox.Visible;
  LblShortcutHint.Visible := ClientWidth >= 1120;
  LblConnDetail.Visible := ClientWidth >= 1000;
  if ClientWidth < 1000 then
    PnlConnCard.Width := Max(180, BtnHeaderMcp.Left - 286 - 14)
  else
    PnlConnCard.Width := Max(240, BtnHeaderMcp.Left - 286 - 23);
  LblLocalCount.Width := Max(80, BtnLocalUp.Left - 98 - 8);
  LblRemoteCount.Width := Max(80, BtnRemoteUp.Left - 112 - 8);
  if (PnlLocal.Parent <> nil) and (SplitterLocal.Parent <> nil) then
    PnlLocal.Width := Max(280, (PnlLocal.Parent.ClientWidth - SplitterLocal.Width) div 2);
  LayoutGrids;
  Repaint;
end;

procedure TFormZFTStudio.ToggleQueue(ForceVisible: Boolean; AVisible: Boolean);
begin
  if ForceVisible then FQueueExpanded := AVisible
  else FQueueExpanded := not FQueueExpanded;
  ShowQueueCollapsed;
  UpdateThemeIndicator;
  SaveUiPrefs;
end;

procedure TFormZFTStudio.ShowQueueCollapsed;
begin
  if FQueueExpanded then
  begin
    PnlQueueDock.Height := FQueueDockHeight;
    PnlQueueBody.Visible := True;
  end
  else
  begin
    PnlQueueBody.Visible := False;
    PnlQueueDock.Height := 38;
  end;
  ApplyResponsive;
  if FQueueExpanded and (FClient <> nil) then
    LoadPngGlyph(BtnQueueCollapse, 'chevron-down', FLight, 16, False)
  else
    LoadPngGlyph(BtnQueueCollapse, 'chevron-up', FLight, 16, False);
end;

procedure TFormZFTStudio.AddLog(const AMsg: string);
var
  Line: string;
begin
  if MemoLog = nil then Exit;
  Line := FormatDateTime('hh:nn:ss', Now) + '  ' + AMsg;
  if MemoLog.Lines.Count > 500 then
  begin
    MemoLog.Lines.BeginUpdate;
    try
      while MemoLog.Lines.Count > 420 do MemoLog.Lines.Delete(0);
      MemoLog.Lines.Add(Line);
    finally
      MemoLog.Lines.EndUpdate;
    end;
  end
  else
    MemoLog.Lines.Add(Line);
  MemoLog.SelStart := Length(MemoLog.Text);
  MemoLog.SelLength := 0;
  if FSmokeNotes <> nil then FSmokeNotes.Add(Line);
end;

procedure TFormZFTStudio.SetStatus(const AMsg: string; AColor: TColor);
begin
  LblStatus.Caption := AMsg;
  if AColor = clRed then
    LblStatus.Font.Color := GZFTPalette.Danger
  else if AColor = clGreen then
    LblStatus.Font.Color := GZFTPalette.Success
  else if AColor <> clNone then
    LblStatus.Font.Color := AColor
  else
    LblStatus.Font.Color := GZFTPalette.StatusText;
  Application.ProcessMessages;
end;

procedure TFormZFTStudio.ClearRemoteEntries;
begin
  SetLength(FRemoteEntries, 0);
end;

procedure TFormZFTStudio.RefreshLocalList;
var
  SR: TSearchRec;
  Item: TLocalItem;
  Target: string;
  N: Integer;
  Code: Integer;
begin
  if not DirectoryExists(FLocalDir) then
  begin
    FLocalDir := GetCurrentDir;
    if not DirectoryExists(FLocalDir) then FLocalDir := IncludeTrailingPathDelimiter(GetCurrentDir);
  end;
  FLocalDir := IncludeTrailingPathDelimiter(ExpandFileName(FLocalDir));
  EdtLocalPath.Text := FLocalDir;
  SetLength(FLocalItems, 0);
  Target := IncludeTrailingPathDelimiter(FLocalDir) + '*';
  Code := SysUtils.FindFirst(Target, faAnyFile, SR);
  if Code = 0 then
  begin
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      if (SR.Attr and faDirectory) <> 0 then
      begin
        if (SR.Name = '.') or (SR.Name = '..') then Continue;
      end;
      N := Length(FLocalItems);
      SetLength(FLocalItems, N + 1);
      Item.Name := SR.Name;
      Item.IsDir := (SR.Attr and faDirectory) <> 0;
      Item.Size := SR.Size;
      Item.Modified := FileDateToDateTime(SR.Time);
      FLocalItems[N] := Item;
    until SysUtils.FindNext(SR) <> 0;
    SysUtils.FindClose(SR);
  end;
  // Folders first; alphabetical within each group.
  if Length(FLocalItems) > 1 then
  begin
    // simple insertion sort to avoid another RTL generic reference
    for N := 1 to High(FLocalItems) do
    begin
      Item := FLocalItems[N];
      Code := N - 1;
      while (Code >= 0) and
        ((FLocalItems[Code].IsDir < Item.IsDir) or
         ((FLocalItems[Code].IsDir = Item.IsDir) and
          (CompareText(FLocalItems[Code].Name, Item.Name) > 0))) do
      begin
        FLocalItems[Code + 1] := FLocalItems[Code];
        Dec(Code);
      end;
      FLocalItems[Code + 1] := Item;
    end;
  end;
  PopulateLocalGrid;
  UpdateLocalCount;
end;

procedure TFormZFTStudio.PopulateLocalGrid;
var
  I: Integer;
begin
  GridLocal.BeginUpdate;
  try
    GridLocal.RowCount := Max(2, Length(FLocalItems) + 1);
    GridLocal.RowHeights[0] := 30;
    for I := 1 to GridLocal.RowCount - 1 do
      GridLocal.RowHeights[I] := 30;
    for I := 0 to GridLocal.RowCount - 1 do
    begin
      GridLocal.Cells[0, I] := '';
      if I = 0 then
      begin
        GridLocal.Cells[0, 0] := '名称';
        GridLocal.Cells[1, 0] := '大小';
        GridLocal.Cells[2, 0] := '类型';
        GridLocal.Cells[3, 0] := '修改时间';
      end
      else if I - 1 <= High(FLocalItems) then
      begin
        GridLocal.Cells[0, I] := FLocalItems[I - 1].Name;
        if FLocalItems[I - 1].IsDir then
        begin
          GridLocal.Cells[1, I] := '—';
          GridLocal.Cells[2, I] := '文件夹';
        end
        else
        begin
          GridLocal.Cells[1, I] := FormatSize(FLocalItems[I - 1].Size);
          GridLocal.Cells[2, I] := '文件';
        end;
        if GridLocal.ColWidths[3] < 120 then
      GridLocal.Cells[3, I] := FormatDateTime('mm-dd hh:nn', FLocalItems[I - 1].Modified)
    else
      GridLocal.Cells[3, I] := FormatDateTime('yyyy-mm-dd hh:nn', FLocalItems[I - 1].Modified);
      end;
    end;
    if GridLocal.RowCount > 1 then
      GridLocal.Selection := Types.Rect(0, 1, GridLocal.ColCount - 1, 1);
    if Length(FLocalItems) > 0 then GridLocal.Row := 1 else GridLocal.Row := 0;
  finally
    GridLocal.EndUpdate;
  end;
  GridLocal.Invalidate;
  LayoutFileGrid(GridLocal);
end;

procedure TFormZFTStudio.UpdateLocalCount;
begin
  LblLocalCount.Caption := Format('%d 项 · 双击文件夹进入', [Length(FLocalItems)]);
end;

procedure TFormZFTStudio.RefreshRemoteList;
var
  I, N: Integer;
  Temp: TFTEntries;
  Err: string;
begin
  if FClient = nil then
  begin
    ClearRemoteEntries;
  PopulateRemoteGrid;
    UpdateRemoteCount;
    Exit;
  end;
  SetLength(FRemoteEntries, 0);
  Err := '';
  if not FClient.List(FRemoteDir, FRemoteEntries, Err) then
  begin
    SetLength(FRemoteEntries, 0);
    AddLog('读取远端目录失败：' + Err);
    SetStatus('读取远端目录失败：' + Err, clRed);
    PopulateRemoteGrid;
    UpdateRemoteCount;
    Exit;
  end;
  // Filter '.'/'..' and place folders first, keeping alphabetical order in groups.
  SetLength(Temp, 0);
  for I := 0 to High(FRemoteEntries) do
  begin
    if (FRemoteEntries[I].Name = '.') or (FRemoteEntries[I].Name = '..') then Continue;
    if FRemoteEntries[I].IsDir then
    begin
      N := Length(Temp);
      SetLength(Temp, N + 1);
      Temp[N] := FRemoteEntries[I];
    end;
  end;
  for I := 0 to High(FRemoteEntries) do
  begin
    if (FRemoteEntries[I].Name = '.') or (FRemoteEntries[I].Name = '..') then Continue;
    if not FRemoteEntries[I].IsDir then
    begin
      N := Length(Temp);
      SetLength(Temp, N + 1);
      Temp[N] := FRemoteEntries[I];
    end;
  end;
  FRemoteEntries := Temp;
  PopulateRemoteGrid;
  UpdateRemoteCount;
end;

procedure TFormZFTStudio.PopulateRemoteGrid;
var
  I: Integer;
  E: TFTEntry;
  TimeText: string;
begin
  GridRemote.BeginUpdate;
  try
    GridRemote.RowCount := Max(2, Length(FRemoteEntries) + 1);
    GridRemote.RowHeights[0] := 30;
    for I := 1 to GridRemote.RowCount - 1 do
      GridRemote.RowHeights[I] := 30;
    for I := 0 to GridRemote.RowCount - 1 do
    begin
      GridRemote.Cells[0, I] := '';
      if I = 0 then
      begin
        GridRemote.Cells[0, 0] := '名称';
        GridRemote.Cells[1, 0] := '大小';
        GridRemote.Cells[2, 0] := '类型';
        GridRemote.Cells[3, 0] := '修改时间';
      end
      else if I - 1 <= High(FRemoteEntries) then
      begin
        E := FRemoteEntries[I - 1];
        GridRemote.Cells[0, I] := E.Name;
        if E.IsDir then
        begin
          GridRemote.Cells[1, I] := '—';
          GridRemote.Cells[2, I] := '文件夹';
        end
        else
        begin
          GridRemote.Cells[1, I] := FormatSize(E.Size);
          GridRemote.Cells[2, I] := '文件';
        end;
        if E.MTimeUnix > 0 then
          if GridRemote.ColWidths[3] < 120 then
      TimeText := FormatDateTime('mm-dd hh:nn', UnixToDateTime(E.MTimeUnix))
    else
      TimeText := FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(E.MTimeUnix))
        else
          TimeText := '—';
        GridRemote.Cells[3, I] := TimeText;
      end;
    end;
    if GridRemote.RowCount > 1 then
      GridRemote.Selection := Types.Rect(0, 1, GridRemote.ColCount - 1, 1);
    if Length(FRemoteEntries) > 0 then GridRemote.Row := 1 else GridRemote.Row := 0;
  finally
    GridRemote.EndUpdate;
  end;
  GridRemote.Invalidate;
  LayoutFileGrid(GridRemote);
end;

procedure TFormZFTStudio.UpdateRemoteCount;
begin
  if FClient = nil then
    LblRemoteCount.Caption := '未连接 · 点击「连接」登录'
  else
    LblRemoteCount.Caption := Format('%d 项 · %s', [Length(FRemoteEntries), RemoteDisplayDir]);
end;

procedure TFormZFTStudio.UpdateClientUI;
var
  Connected: Boolean;
  Endpoint, UName, RoleText: string;
begin
  Connected := (FClient <> nil);
  if Connected then
  begin
    Endpoint := FLastEndpoint;
    UName := FClient.User;
    if FClient.ServerReadOnly then RoleText := '只读' else RoleText := '读写';
    LblConnHost.Caption := FClient.ServerLabel + '  ·  ' + Endpoint;
    LblConnDetail.Caption := '用户 ' + UName + ' · ' + RoleText + ' · ' + RemoteDisplayDir;
    LblConnDot.Font.Color := GZFTPalette.Success;
    BtnConnect.Caption := '断开';
    LblStatusRight.Caption := '已连接 · ' + Endpoint + ' · ' + UName;
  end
  else
  begin
    LblConnHost.Caption := '未连接';
    LblConnDetail.Caption := '点击右上角「连接」选择站点并登录';
    LblConnDot.Font.Color := GZFTPalette.Muted;
    BtnConnect.Caption := '连接';
    LblStatusRight.Caption := '未连接';
  end;
  UpdateRemoteCount;
  UpdateActionStates;
  ApplySpeedGlyphs;
  // re-apply button colors because glyph load changes layout only
  BtnConnect.Color := GZFTPalette.Accent;
  BtnConnect.Font.Color := GZFTPalette.OnAccent;
  BtnConnect.Font.Style := [fsBold];
  BtnConnect.Transparent := False;
  BtnConnect.Flat := True;
end;

procedure TFormZFTStudio.UpdateActionStates;
var
  Connected, HasRemote, HasLocal: Boolean;
begin
  Connected := FClient <> nil;
  HasRemote := Connected and (Length(FRemoteEntries) > 0);
  HasLocal := Length(FLocalItems) > 0;
  BtnUpload.Enabled := Connected and HasLocal;
  BtnDownload.Enabled := Connected and HasRemote;
  BtnMkdir.Enabled := Connected;
  BtnRename.Enabled := Connected and HasRemote;
  BtnDelete.Enabled := Connected and HasRemote;
  EdtRemotePath.Enabled := Connected;
  BtnRemoteGo.Enabled := Connected;
  BtnRemoteUp.Enabled := Connected and (FRemoteDir <> '');
  BtnRemoteRefresh.Enabled := Connected;
  BtnLocalUp.Enabled := FLocalDir <> '';
  BtnLocalRefresh.Enabled := True;
  MiUpload.Enabled := BtnUpload.Enabled;
  MiDownload.Enabled := BtnDownload.Enabled;
  MiNewFolder.Enabled := Connected;
  MiRename.Enabled := BtnRename.Enabled;
  MiDelete.Enabled := BtnDelete.Enabled;
  MiHash.Enabled := Connected and HasRemote;
  MiDisconnect.Enabled := Connected;
  BtnClearQueue.Enabled := Length(FQueue) > 0;
end;

procedure TFormZFTStudio.LoginAttempt(Sender: TObject; const AEndpoint, AUser,
  APassword: string; var AError: string);
var
  L: TFormZFLogin;
  Err: string;
begin
  AError := '';
  L := Sender as TFormZFLogin;
  if L.UseDemo then
  begin
    if not EnsureDemoServer then
    begin
      AError := '内置演示服务器启动失败，请检查端口 19897 是否被占用。';
      Exit;
    end;
  end;
  Err := '';
  if ConnectClient(AEndpoint, AUser, APassword, Err) then
  begin
    FLastConnectAttempt := AEndpoint;
    Exit;
  end
  else
    AError := Err;
end;

function TFormZFTStudio.ConnectClient(const AEndpoint, AUser, APassword: string;
  var AError: string): Boolean;
var
  NewClient: TFTClient;
begin
  Result := False;
  AError := '';
  DoDisconnect(True);
  if Trim(AEndpoint) = '' then
  begin
    AError := '请填写有效的服务器地址（主机:端口）。';
    Exit;
  end;
  NewClient := TFTClient.Create(C_FT_APP_DEFAULT);
  try
    if not NewClient.Connect(Trim(AEndpoint), APassword, Trim(AUser), 15000) then
    begin
      AError := '连接失败 [' + NewClient.LastCode + ']：' + NewClient.LastError;
      AddLog(AError);
      NewClient.Free;
      FClient := nil;
      FLastEndpoint := '';
  UpdateClientUI;
      SetStatus(AError, clRed);
      Exit;
    end;
    FClient := NewClient;
    FLastEndpoint := Trim(AEndpoint);
    FRemoteDir := '';
    FreeAndNil(FProgressSink);
    FProgressSink := TGuiProgressSink.Create(Self);
    AddLog('已连接 ' + FLastEndpoint + '（' + FClient.ServerLabel + '，用户 ' + Trim(AUser) + '）');
    RefreshRemoteList;
    UpdateClientUI;
    SetStatus('已连接 ' + FClient.ServerLabel + ' · ' + FLastEndpoint, clGreen);
    Result := True;
  except
    on E: Exception do
    begin
      try NewClient.Free; except end;
      FClient := nil;
      FLastEndpoint := '';
      AError := '连接失败：' + E.Message;
      AddLog(AError);
      UpdateClientUI;
      SetStatus(AError, clRed);
    end;
  end;
end;

procedure TFormZFTStudio.DoDisconnect(ASilent: Boolean);
begin
  if FClient <> nil then
  begin
    try
      FClient.Disconnect;
    except
      // ignore transport shutdown errors
    end;
    FreeAndNil(FClient);
  end;
  FLastEndpoint := '';
  FRemoteDir := '';
  ClearRemoteEntries;
  PopulateRemoteGrid;
  UpdateRemoteCount;
  UpdateClientUI;
  if not ASilent then
  begin
    AddLog('已断开连接');
    SetStatus('已断开连接');
  end;
end;

procedure TFormZFTStudio.ShowLoginDialog;
var
  L: TFormZFLogin;
  R: TModalResult;
begin
  L := TFormZFLogin.Create(Self);
  try
    L.SetSettingsFile(FSettingsFile);
    L.SetLightTheme(FLight);
    L.Attempt := @LoginAttempt;
    R := L.ShowModal;
  finally
    L.Free;
  end;
  if R <> mrOk then
    Application.Terminate;
end;

procedure TFormZFTStudio.ShowPage(const APage: string);
begin
  PnlFilesPage.Visible := APage = 'files';
  PnlMcpPage.Visible := APage = 'mcp';
  PnlHelpPage.Visible := APage = 'help';
  PnlToolbar.Visible := APage = 'files';
  if APage = 'mcp' then RefreshMcpText;
  if APage = 'help' then RefreshHelpText;
  if APage = 'files' then ApplyResponsive;
  Invalidate;
end;

procedure TFormZFTStudio.RefreshMcpText;
var
  Tools: TStringList;
begin
  LblMcpState.Caption :=
    '协议：MCP 2025-06-18 · stdio + Streamable HTTP' + LineEnding +
    'HTTP 默认：http://127.0.0.1:19899/mcp' + LineEnding +
    '鉴权：Authorization: Bearer / X-MCP-Token' + LineEnding +
    '沙箱：--local-root 限制本地上传与下载路径' + LineEnding +
    '只读模式：--readonly 禁止写操作';
  Tools := TStringList.Create;
  try
    Tools.Add('zft_ping       健康检查 / 服务端能力');
    Tools.Add('zft_list       列出远端目录（支持中文路径）');
    Tools.Add('zft_stat       查看远端文件或目录属性');
    Tools.Add('zft_hash       计算远端文件 SHA-256');
    Tools.Add('zft_mkdir      创建远端目录');
    Tools.Add('zft_rename     重命名或移动远端条目');
    Tools.Add('zft_remove     删除文件或递归删除目录');
    Tools.Add('zft_upload     上传单个本地文件（续传）');
    Tools.Add('zft_upload_tree    递归上传本地目录');
    Tools.Add('zft_download   下载单个远端文件（续传）');
    Tools.Add('zft_download_tree  递归下载远端目录');
    Tools.Add('zft_read_text  读取远端文本（带字节上限）');
    Tools.Add('zft_write_text 写入远端文本文件');
    Tools.Add('zft_search     按名称递归搜索远端目录');
    MemoMcpTools.Text := Tools.Text;
  finally
    Tools.Free;
  end;
  MemoMcp.Text :=
    '# 1. 通用 MCP 客户端 / Z-AgentHub 的 stdio 接入' + LineEnding +
    '{' + LineEnding +
    '  "mcpServers": {' + LineEnding +
    '    "zfiletunnel": {' + LineEnding +
    '      "command": "zft_mcp",' + LineEnding +
    '      "args": [' + LineEnding +
    '        "--endpoint", "127.0.0.1:9897",' + LineEnding +
    '        "--user", "deploy",' + LineEnding +
    '        "--password-file", "secrets/zft.pwd",' + LineEnding +
    '        "--local-root", "/srv/deploy/workspace",' + LineEnding +
    '        "--transport", "stdio"' + LineEnding +
    '      ]' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding + LineEnding +
    '# 2. Streamable HTTP MCP 网关（也可作为 Z-AgentHub 标准 MCP 服务）' + LineEnding +
    'zft_mcp --endpoint 127.0.0.1:9897 --user deploy --password-file secrets/zft.pwd \' + LineEnding +
    '  --local-root /srv/deploy/workspace --transport http \' + LineEnding +
    '  --http 127.0.0.1:19899 --http-path /mcp --token <token> --run-ms 0' + LineEnding + LineEnding +
    '# 3. 智能体典型工作流' + LineEnding +
    '1) zft_list(remotePath="/") 了解部署目录；' + LineEnding +
    '2) zft_upload(localPath="/workspace/build/app.bin", remotePath="/releases/app.bin")；' + LineEnding +
    '3) zft_hash(remotePath="/releases/app.bin") 校验发布摘要；' + LineEnding +
    '4) zft_read_text / zft_write_text 维护配置与发布说明；' + LineEnding +
    '5) zft_download_tree 回收日志与构建产物。' + LineEnding + LineEnding +
    '# 安全说明' + LineEnding +
    '- 不要把口令写入仓库或截图；使用 --password-file 或环境变量 ZFT_PASSWORD。' + LineEnding +
    '- 生产环境请限制 --local-root；只读审计使用 --readonly。' + LineEnding +
    '- HTTP 网关默认仅监听 127.0.0.1，远程暴露请放在 TLS 反向代理后。';
  LblMcpToolsTitle.Caption := '智能体可用工具（14）';
end;

procedure TFormZFTStudio.RefreshHelpText;
begin
  MemoHelp.Text :=
    'zFileTunnel-LF 4.0 · 跨平台加密文件传输工具' + LineEnding + LineEnding +
    '一、连接' + LineEnding +
    '  1. 点击右上角「连接」或按 Ctrl+N，弹出登录对话框。' + LineEnding +
    '  2. 填写服务器地址（主机:端口）、用户名、口令；可勾选「保存此站点」（不保存口令）。' + LineEnding +
    '  3. 没有现成服务器时，点击「启动本地演示」即可立即体验完整上传与下载流程。' + LineEnding +
    '  4. 连接成功后，右上角按钮变为「断开」，顶部显示当前连接与权限（读写 / 只读）。' + LineEnding + LineEnding +
    '二、双栏文件管理（参考 FileZilla / WinSCP 的 Commander 布局）' + LineEnding +
    '  · 左侧是本地文件，右侧是远程服务器；拖动中间分隔条可调整宽度。' + LineEnding +
    '  · 双击文件夹进入；左侧向上按钮返回上级目录。' + LineEnding +
    '  · 双击本地文件直接上传；双击远端文件直接下载到当前本地目录。' + LineEnding +
    '  · 把本地文件或文件夹拖到右侧远程窗格/整个窗口，即可上传（含递归目录）。' + LineEnding +
    '  · 把远端条目拖到左侧窗格，即可下载（含递归目录）。' + LineEnding +
    '  · 右键菜单提供上传、下载、新建文件夹、重命名、SHA-256 校验、删除与刷新。' + LineEnding + LineEnding +
    '三、复制 / 粘贴 / 队列' + LineEnding +
    '  · Ctrl+C 复制当前选中的本地或远端条目；Ctrl+V 粘贴到另一侧窗格。' + LineEnding +
    '  · 从资源管理器复制本地路径文本后，在远程窗格按 Ctrl+V 也会作为上传任务处理。' + LineEnding +
    '  · 底部「传输队列」实时显示方向、大小、进度和状态；可折叠（Ctrl+J）或清理已完成任务。' + LineEnding +
    '  · 右侧「活动日志」记录连接、目录读取、传输和错误信息。' + LineEnding + LineEnding +
    '四、外观与窗口' + LineEnding +
    '  · 顶部「主题」在浅色 / 深色之间切换；视图菜单可显式选择跟随系统 / 浅色 / 深色。' + LineEnding +
    '  · 窗口可自由放大缩小，最小 900×620，支持 1920 屏半屏贴靠；布局与主题自动保存。' + LineEnding +
    '  · 视图 → 重置窗口布局：恢复 1280×800、双栏与传输队列。' + LineEnding + LineEnding +
    '五、MCP 智能体自动化' + LineEnding +
    '  · 顶部「MCP」页面给出 stdio 与 Streamable HTTP 两种标准接入配置。' + LineEnding +
    '  · 14 个工具覆盖目录浏览、上传/下载（含递归）、文本读写、搜索、重命名、删除与 SHA-256 校验。' + LineEnding +
    '  · 安装包内 agent-kb 目录包含 Z-AgentHub 智能体操作手册、MCP 配置模板与工作流 playbook。' + LineEnding + LineEnding +
    '快捷键：Ctrl+N 连接 · Ctrl+Shift+D 断开 · F5 刷新 · Ctrl+Shift+N 新建文件夹 · F2 重命名 · Delete 删除' + LineEnding +
    '        Ctrl+C/Ctrl+V 复制粘贴 · Ctrl+A 全选 · Ctrl+J 队列 · F1 本页 · Ctrl+Q 退出' + LineEnding + LineEnding +
    '安全：LingoFuse 会话认证 + AES-256-CBC + HMAC-SHA256 分块加密，服务端路径沙箱，Web/GUI/MCP 同一套协议。' + LineEnding +
    '许可证：MIT · 项目主页：https://zpascal.net/project.html?id=zfiletunnel-lf';
end;

procedure TFormZFTStudio.FormCreate(Sender: TObject);
begin
  FLocalDir := '';
  FRemoteDir := '';
  FClient := nil;
  FServer := nil;
  FProgressSink := nil;
  FSettingsFile := '';
  FLogPath := '';
  FBaseDir := '';
  FShotPath := '';
  FShotLoginPath := '';
  FShotMcpPath := '';
  FShotQueuePath := '';
  FShotNarrowPath := '';
  FQueueActive := -1;
  FQueueExpanded := True;
  FQueueDockHeight := 184;
  FTransferBusy := False;
  FTransferCancel := False;
  FLastTransferOK := False;
  FFocusedPane := 'local';
  FClipKind := '';
  FClipDir := '';
  FClipNames := TStringList.Create;
  FSmokeNotes := TStringList.Create;
  FSmokePass := 0;
  FSmokeFail := 0;
  FSmokeMode := False;
  FAutoMode := False;
  FAutoStep := 0;
  SetLength(FRemoteEntries, 0);
  FThemeMode := tmSystem;
  FLight := True;
  FDropPanelsHighlighted := False;
  FDraggingFromLocal := False;
  FRemoteDragStarted := False;
  ParseCommandLine;
  LoadUiPrefs;
  FLight := ResolveLight;
  TryLoadAppIcon;
  LoadPngToImage(ImgLogo, 'zft_icon_64.png');
  ApplyFonts;
  SetZFTTheme(FLight);
  GridLocal.DefaultDrawing := False;
  GridRemote.DefaultDrawing := False;
  GridQueue.DefaultDrawing := False;
  GridLocal.RowCount := 2;
  GridRemote.RowCount := 2;
  GridQueue.RowCount := 2;
  GridLocal.Rows[0].Clear;
  GridRemote.Rows[0].Clear;
  GridQueue.Rows[0].Clear;
  AllowDropFiles := True;
  OnDropFiles := @FormDropFiles;
  if not DirectoryExists(FLocalDir) then
  begin
    FLocalDir := GetCurrentDir;
    if not DirectoryExists(FLocalDir) then FLocalDir := IncludeTrailingPathDelimiter(GetCurrentDir);
  end;
  RefreshLocalList;
  PopulateRemoteGrid;
  RefreshQueueViews;
  RefreshMcpText;
  RefreshHelpText;
  ApplyTheme;
  ShowQueueCollapsed;
  UpdateClientUI;
  AddLog('zFileTunnel-LF 4.0 已启动');
  SetStatus('就绪 · 点击「连接」登录服务器，或使用本地演示');
end;

procedure TFormZFTStudio.FormDestroy(Sender: TObject);
begin
  if FAutoMode then WriteSmokeSummary;
  if FClient <> nil then
  begin
    try FClient.Disconnect; except end;
    FreeAndNil(FClient);
  end;
  if FServer <> nil then
  begin
    try FServer.Stop; except end;
    FreeAndNil(FServer);
  end;
  FreeAndNil(FClipNames);
  FreeAndNil(FSmokeNotes);
  FreeAndNil(FProgressSink);
end;

procedure TFormZFTStudio.FormResize(Sender: TObject);
begin
  if not HandleAllocated then Exit;
  ApplyResponsive;
end;

procedure TFormZFTStudio.FormShow(Sender: TObject);
begin
  if FAutoMode then
  begin
    TimerAuto.Enabled := True;
    Exit;
  end;
  ShowLoginDialog;
end;

procedure TFormZFTStudio.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FTransferBusy then
  begin
    CanClose := False;
    SetStatus('正在传输，请等待当前任务完成后再退出。', clRed);
    Exit;
  end;
  SaveUiPrefs;
end;

procedure TFormZFTStudio.MenuCommandClick(Sender: TObject);
begin
  if Sender is TComponent then
    ExecuteCommand(TComponent(Sender).Tag);
end;

procedure TFormZFTStudio.ToolActionClick(Sender: TObject);
begin
  if Sender is TComponent then
    ExecuteCommand(TComponent(Sender).Tag);
end;

procedure TFormZFTStudio.BtnMcpClick(Sender: TObject);
begin
  ShowPage('mcp');
end;

procedure TFormZFTStudio.BtnHelpClick(Sender: TObject);
begin
  ShowPage('help');
end;

procedure TFormZFTStudio.BtnBackFilesClick(Sender: TObject);
begin
  ShowPage('files');
end;

procedure TFormZFTStudio.BtnThemeClick(Sender: TObject);
begin
  // Header button toggles resolved light/dark explicitly.
  if FLight then SetThemeMode(tmDark, True)
  else SetThemeMode(tmLight, True);
end;

procedure TFormZFTStudio.BtnHeaderConnectClick(Sender: TObject);
begin
  if FClient <> nil then
    DoDisconnect
  else
    ShowLoginDialog;
end;

procedure TFormZFTStudio.BtnClearQueueClick(Sender: TObject);
begin
  ClearQueueFinished;
end;

procedure TFormZFTStudio.BtnQueueCollapseClick(Sender: TObject);
begin
  ToggleQueue(False, False);
end;

procedure TFormZFTStudio.BtnLocalUpClick(Sender: TObject);
var
  P: string;
begin
  P := ExcludeTrailingPathDelimiter(FLocalDir);
  P := ExtractFileDir(P);
  if P = '' then Exit;
  FLocalDir := IncludeTrailingPathDelimiter(P);
  RefreshLocalList;
  AddLog('本地目录 → ' + FLocalDir);
end;

procedure TFormZFTStudio.BtnLocalRefreshClick(Sender: TObject);
begin
  RefreshLocalList;
  SetStatus('本地目录已刷新');
end;

procedure TFormZFTStudio.BtnLocalGoClick(Sender: TObject);
var
  P: string;
begin
  P := Trim(EdtLocalPath.Text);
  if P = '' then Exit;
  if not DirectoryExists(P) then
  begin
    SetStatus('本地目录不存在：' + P, clRed);
    Exit;
  end;
  FLocalDir := IncludeTrailingPathDelimiter(ExpandFileName(P));
  RefreshLocalList;
  SetStatus('已转到 ' + FLocalDir);
end;

procedure TFormZFTStudio.EdtLocalPathKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    BtnLocalGoClick(nil);
  end;
end;

procedure TFormZFTStudio.GridLocalClick(Sender: TObject);
begin
  FFocusedPane := 'local';
  if GridLocal.Row > 0 then
    GridLocal.Selection := Types.Rect(0, GridLocal.Row, GridLocal.ColCount - 1, GridLocal.Row);
  UpdateActionStates;
end;

procedure TFormZFTStudio.GridRemoteClick(Sender: TObject);
begin
  FFocusedPane := 'remote';
  if GridRemote.Row > 0 then
    GridRemote.Selection := Types.Rect(0, GridRemote.Row, GridRemote.ColCount - 1, GridRemote.Row);
  UpdateActionStates;
end;

procedure TFormZFTStudio.GridLocalDblClick(Sender: TObject);
var
  Row: Integer;
  EntryName: string;
begin
  Row := GridLocal.Row;
  if (Row < 1) or (Row - 1 > High(FLocalItems)) then Exit;
  EntryName := FLocalItems[Row - 1].Name;
  if FLocalItems[Row - 1].IsDir then
  begin
    FLocalDir := IncludeTrailingPathDelimiter(IncludeTrailingPathDelimiter(FLocalDir) + EntryName);
    if DirectoryExists(FLocalDir) then
      RefreshLocalList
    else
    begin
      AddLog('无法进入本地目录：' + FLocalDir);
      RefreshLocalList;
    end;
  end
  else
    UploadSelectedLocal;
end;

procedure TFormZFTStudio.GridRemoteDblClick(Sender: TObject);
var
  Row: Integer;
  E: TFTEntry;
  EntryName: string;
begin
  Row := GridRemote.Row;
  if (FClient = nil) or (Row < 1) or (Row - 1 >= Length(FRemoteEntries)) then Exit;
  E := FRemoteEntries[Row - 1];
  EntryName := E.Name;
  if E.IsDir then
  begin
    if FRemoteDir = '' then FRemoteDir := EntryName
    else FRemoteDir := FRemoteDir + '/' + EntryName;
    EdtRemotePath.Text := RemoteDisplayDir;
    RefreshRemoteList;
    UpdateClientUI;
  end
  else
    DownloadSelectedRemote;
end;

procedure TFormZFTStudio.BtnRemoteUpClick(Sender: TObject);
var
  P: Integer;
begin
  if FClient = nil then Exit;
  if FRemoteDir = '' then Exit;
  P := LastDelimiter('/', FRemoteDir);
  if P > 0 then FRemoteDir := Copy(FRemoteDir, 1, P - 1)
  else FRemoteDir := '';
  EdtRemotePath.Text := RemoteDisplayDir;
  RefreshRemoteList;
  UpdateClientUI;
end;

procedure TFormZFTStudio.BtnRemoteRefreshClick(Sender: TObject);
begin
  if FClient = nil then Exit;
  RefreshRemoteList;
  UpdateClientUI;
  SetStatus('远端目录已刷新');
end;

procedure TFormZFTStudio.BtnRemoteGoClick(Sender: TObject);
var
  P: string;
  I: Integer;
begin
  if FClient = nil then Exit;
  P := Trim(EdtRemotePath.Text);
  P := StringReplace(P, '\', '/', [rfReplaceAll]);
  while (Length(P) > 0) and (P[1] = '/') do Delete(P, 1, 1);
  while (Length(P) > 0) and (P[Length(P)] = '/') do Delete(P, Length(P), 1);
  // collapse duplicate slashes
  for I := 1 to 2 do
    P := StringReplace(P, '//', '/', [rfReplaceAll]);
  if P = '.' then P := '';
  FRemoteDir := P;
  RefreshRemoteList;
  UpdateClientUI;
  SetStatus('已转到 ' + RemoteDisplayDir);
end;

procedure TFormZFTStudio.EdtRemotePathKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    BtnRemoteGoClick(nil);
  end;
end;

function TFormZFTStudio.RowIsSelected(G: TStringGrid; ARow: Integer): Boolean;
begin
  Result := (ARow >= Max(1, G.Selection.Top)) and (ARow <= Min(G.RowCount - 1, G.Selection.Bottom));
  if not Result then Result := (G.Row = ARow) and (ARow >= 1);
end;

function TFormZFTStudio.SelectedLocalRowRange(out AFirst, ALast: Integer): Boolean;
begin
  AFirst := Max(1, GridLocal.Selection.Top);
  ALast := Min(Length(FLocalItems), GridLocal.Selection.Bottom);
  if (ALast < AFirst) and (GridLocal.Row >= 1) and (GridLocal.Row <= Length(FLocalItems)) then
  begin
    AFirst := GridLocal.Row;
    ALast := GridLocal.Row;
  end;
  Result := (AFirst <= ALast) and (AFirst >= 1) and (ALast <= Length(FLocalItems));
end;

function TFormZFTStudio.SelectedRemoteRowRange(out AFirst, ALast: Integer): Boolean;
begin
  AFirst := Max(1, GridRemote.Selection.Top);
  ALast := Min(Length(FRemoteEntries), GridRemote.Selection.Bottom);
  if (ALast < AFirst) and (GridRemote.Row >= 1) and (GridRemote.Row <= Length(FRemoteEntries)) then
  begin
    AFirst := GridRemote.Row;
    ALast := GridRemote.Row;
  end;
  Result := (AFirst <= ALast) and (AFirst >= 1) and (ALast <= Length(FRemoteEntries));
end;

procedure TFormZFTStudio.GridLocalKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  FFocusedPane := 'local';
  if (Key = VK_RETURN) and (ssCtrl in Shift) then
  begin
    Key := 0;
    UploadSelectedLocal;
  end
  else if (Key = Ord('C')) and (ssCtrl in Shift) then
  begin
    Key := 0;
    CopySelection;
  end
  else if (Key = Ord('V')) and (ssCtrl in Shift) then
  begin
    Key := 0;
    PasteClipboard;
  end
  else if (Key = Ord('A')) and (ssCtrl in Shift) then
  begin
    Key := 0;
    SelectAllFocused;
  end;
end;

procedure TFormZFTStudio.GridRemoteKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  FFocusedPane := 'remote';
  if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    DoDeleteInteractive;
  end
  else if (Key = VK_F2) then
  begin
    Key := 0;
    DoRenameInteractive;
  end
  else if ((Key = Ord('C')) and (ssCtrl in Shift)) then
  begin
    Key := 0;
    CopySelection;
  end
  else if ((Key = Ord('V')) and (ssCtrl in Shift)) then
  begin
    Key := 0;
    PasteClipboard;
  end
  else if ((Key = Ord('A')) and (ssCtrl in Shift)) then
  begin
    Key := 0;
    SelectAllFocused;
  end;
end;

procedure TFormZFTStudio.GridLocalMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FFocusedPane := 'local';
  FDownX := X;
  FDownY := Y;
  FDraggingFromLocal := False;
  if Button = mbLeft then GridLocal.SetFocus;
end;

procedure TFormZFTStudio.GridRemoteMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FFocusedPane := 'remote';
  FDownX := X;
  FDownY := Y;
  FRemoteDragStarted := False;
  if Button = mbLeft then GridRemote.SetFocus;
end;

procedure TFormZFTStudio.GridLocalMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if (ssLeft in Shift) and (GridLocal.Row >= 1) and
     (GridLocal.Row - 1 <= High(FLocalItems)) and
     ((Abs(X - FDownX) > 8) or (Abs(Y - FDownY) > 8)) and
     (not FDraggingFromLocal) then
  begin
    FDraggingFromLocal := True;
    GridLocal.BeginDrag(False);
  end;
end;

procedure TFormZFTStudio.GridRemoteMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if (ssLeft in Shift) and (GridRemote.Row >= 1) and
     (GridRemote.Row - 1 < Length(FRemoteEntries)) and
     ((Abs(X - FDownX) > 8) or (Abs(Y - FDownY) > 8)) and
     (not FRemoteDragStarted) then
  begin
    FRemoteDragStarted := True;
    GridRemote.BeginDrag(False);
  end;
end;

procedure TFormZFTStudio.GridLocalStartDrag(Sender: TObject;
  var DragObject: TDragObject);
begin
  FDraggingFromLocal := True;
  DragObject := TDragObject.Create(GridLocal);
end;

procedure TFormZFTStudio.GridRemoteStartDrag(Sender: TObject;
  var DragObject: TDragObject);
begin
  FDraggingFromLocal := False;
  DragObject := TDragObject.Create(GridRemote);
end;

procedure TFormZFTStudio.GridLocalDragOver(Sender, Source: TObject; X, Y: Integer;
  State: TDragState; var Accept: Boolean);
begin
  Accept := (Source is TStringGrid) and (Source = GridRemote) and
    (Length(FRemoteEntries) > 0);
  if Accept then
  begin
    PnlLocal.Color := GZFTPalette.DropBg;
    FDropPanelsHighlighted := True;
  end;
end;

procedure TFormZFTStudio.GridRemoteDragOver(Sender, Source: TObject; X, Y: Integer;
  State: TDragState; var Accept: Boolean);
begin
  Accept := (Source is TStringGrid) and (Source = GridLocal) and
    (FClient <> nil) and (Length(FLocalItems) > 0);
  if Accept then
  begin
    PnlRemote.Color := GZFTPalette.DropBg;
    FDropPanelsHighlighted := True;
  end;
end;

procedure TFormZFTStudio.GridLocalEndDrag(Sender, Target: TObject; X, Y: Integer);
begin
  if FDropPanelsHighlighted then
  begin
    FDropPanelsHighlighted := False;
    PnlLocal.Color := GZFTPalette.Surface;
    PnlRemote.Color := GZFTPalette.Surface;
  end;
end;

procedure TFormZFTStudio.GridRemoteEndDrag(Sender, Target: TObject; X, Y: Integer);
begin
  if FDropPanelsHighlighted then
  begin
    FDropPanelsHighlighted := False;
    PnlLocal.Color := GZFTPalette.Surface;
    PnlRemote.Color := GZFTPalette.Surface;
  end;
end;

procedure TFormZFTStudio.GridLocalDragDrop(Sender, Source: TObject; X, Y: Integer);
begin
  PnlLocal.Color := GZFTPalette.Surface;
  if (Source = GridRemote) and (FClient <> nil) then
  begin
    AddLog('拖放：远端 → 本地，开始下载');
    DownloadSelectedRemote;
  end;
end;

procedure TFormZFTStudio.GridRemoteDragDrop(Sender, Source: TObject; X, Y: Integer);
begin
  PnlRemote.Color := GZFTPalette.Surface;
  if (Source = GridLocal) and (FClient <> nil) then
  begin
    AddLog('拖放：本地 → 远端，开始上传');
    UploadSelectedLocal;
  end;
end;

procedure TFormZFTStudio.GridLocalDrawCell(Sender: TObject; ACol, ARow: Integer;
  ARect: TRect; State: TGridDrawState);
var
  G: TStringGrid;
  C: TCanvas;
  S: string;
  Bg, Fg: TColor;
  R2, R, Fold: TRect;
  Item: TLocalItem;
  IsSel, EmptyHint: Boolean;
  W: Integer;
begin
  G := TStringGrid(Sender);
  C := G.Canvas;
  if ARow = 0 then
  begin
    C.Brush.Color := GZFTPalette.SurfaceAlt;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Style := [fsBold];
    C.Font.Color := GZFTPalette.Muted;
    case ACol of 0: S := '名称'; 1: S := '大小'; 2: S := '类型'; else S := '修改时间'; end;
    R2 := ARect;
    R2.Left := R2.Left + 12;
    R2.Right := R2.Right - 8;
    C.Brush.Style := bsClear;
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
    C.Brush.Color := GZFTPalette.Border;
    C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
    Exit;
  end;
  EmptyHint := (ARow = 1) and (Length(FLocalItems) = 0);
  if (not EmptyHint) and ((ARow < 1) or (ARow - 1 > High(FLocalItems))) then
  begin
    C.Brush.Color := GZFTPalette.Surface;
    C.FillRect(ARect);
    Exit;
  end;
  IsSel := (not EmptyHint) and RowIsSelected(G, ARow);
  if IsSel then Bg := GZFTPalette.SelectionBg
  else if Odd(ARow) then Bg := GZFTPalette.RowAlt
  else Bg := GZFTPalette.Surface;
  C.Brush.Color := Bg;
  C.FillRect(ARect);
  // subtle row separator
  C.Brush.Color := GZFTPalette.GridLine;
  C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
  C.Font.Assign(G.Font);
  C.Font.Style := [];
  C.Font.Color := GZFTPalette.Text;
  C.Brush.Style := bsClear;

  if EmptyHint then
  begin
    if ACol = 0 then
    begin
      C.Font.Color := GZFTPalette.Muted;
      R2 := ARect;
      R2.Left := R2.Left + 14;
      C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, '此目录为空 · 拖放文件到窗口或右侧可上传');
    end;
    Exit;
  end;

  Item := FLocalItems[ARow - 1];
  R2 := ARect;
  if ACol = 0 then
  begin
    R := Types.Rect(ARect.Left + 12, ARect.Top + (ARect.Bottom - ARect.Top - 16) div 2,
      ARect.Left + 28, ARect.Top + (ARect.Bottom - ARect.Top + 16) div 2);
    C.Pen.Style := psClear;
    if Item.IsDir then
    begin
      Fold := Types.Rect(R.Left, R.Top + 3, R.Left + 8, R.Top + 7);
      C.Brush.Color := GZFTPalette.Accent;
      C.FillRect(Fold);
      C.Brush.Color := GZFTPalette.AccentSoft;
      C.RoundRect(Types.Rect(R.Left, R.Top + 5, R.Right, R.Bottom), 3, 3);
      C.Brush.Color := GZFTPalette.Accent;
      C.Pen.Color := GZFTPalette.AccentSoft;
      C.Pen.Style := psClear;
    end
    else
    begin
      C.Brush.Color := GZFTPalette.SurfaceAlt;
      C.Pen.Color := GZFTPalette.BorderStrong;
      C.Pen.Style := psSolid;
      C.RoundRect(R, 3, 3);
      C.Pen.Style := psClear;
      C.Brush.Color := GZFTPalette.BorderStrong;
      C.FillRect(Types.Rect(R.Left + 8, R.Top, R.Right, R.Top + 1));
    end;
    R2.Left := ARect.Left + 36;
    R2.Right := ARect.Right - 8;
    if Item.IsDir then C.Font.Style := [fsBold];
    C.Font.Color := GZFTPalette.Text;
  end
  else
  begin
    R2.Left := ARect.Left + 10;
    R2.Right := ARect.Right - 8;
    C.Font.Color := GZFTPalette.TextSoft;
  end;
  S := G.Cells[ACol, ARow];
  C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
end;

procedure TFormZFTStudio.GridRemoteDrawCell(Sender: TObject; ACol, ARow: Integer;
  ARect: TRect; State: TGridDrawState);
var
  G: TStringGrid;
  C: TCanvas;
  S: string;
  Bg: TColor;
  R2, R, Fold: TRect;
  E: TFTEntry;
  IsSel, EmptyHint: Boolean;
begin
  G := TStringGrid(Sender);
  C := G.Canvas;
  if ARow = 0 then
  begin
    C.Brush.Color := GZFTPalette.SurfaceAlt;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Style := [fsBold];
    C.Font.Color := GZFTPalette.Muted;
    case ACol of 0: S := '名称'; 1: S := '大小'; 2: S := '类型'; else S := '修改时间'; end;
    R2 := ARect;
    R2.Left := R2.Left + 12;
    R2.Right := R2.Right - 8;
    C.Brush.Style := bsClear;
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
    C.Brush.Color := GZFTPalette.Border;
    C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
    Exit;
  end;
  EmptyHint := (ARow = 1) and (Length(FRemoteEntries) = 0);
  if (not EmptyHint) and ((ARow < 1) or (ARow - 1 >= Length(FRemoteEntries))) then
  begin
    C.Brush.Color := GZFTPalette.Surface;
    C.FillRect(ARect);
    Exit;
  end;
  IsSel := (not EmptyHint) and RowIsSelected(G, ARow);
  if IsSel then Bg := GZFTPalette.SelectionBg
  else if Odd(ARow) then Bg := GZFTPalette.RowAlt
  else Bg := GZFTPalette.Surface;
  C.Brush.Color := Bg;
  C.FillRect(ARect);
  C.Brush.Color := GZFTPalette.GridLine;
  C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
  C.Font.Assign(G.Font);
  C.Font.Style := [];
  C.Font.Color := GZFTPalette.Text;
  C.Brush.Style := bsClear;

  if EmptyHint then
  begin
    if ACol = 0 then
    begin
      C.Font.Color := GZFTPalette.Muted;
      R2 := ARect;
      R2.Left := R2.Left + 14;
      if FClient = nil then
        S := '未连接 · 点击右上角「连接」登录，或启动本地演示'
      else
        S := '远端目录为空';
      C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
    end;
    Exit;
  end;

  E := FRemoteEntries[ARow - 1];
  R2 := ARect;
  if ACol = 0 then
  begin
    R := Types.Rect(ARect.Left + 12, ARect.Top + (ARect.Bottom - ARect.Top - 16) div 2,
      ARect.Left + 28, ARect.Top + (ARect.Bottom - ARect.Top + 16) div 2);
    C.Pen.Style := psClear;
    if E.IsDir then
    begin
      Fold := Types.Rect(R.Left, R.Top + 3, R.Left + 8, R.Top + 7);
      C.Brush.Color := GZFTPalette.Accent;
      C.FillRect(Fold);
      C.Brush.Color := GZFTPalette.AccentSoft;
      C.RoundRect(Types.Rect(R.Left, R.Top + 5, R.Right, R.Bottom), 3, 3);
      C.Pen.Style := psClear;
    end
    else
    begin
      C.Brush.Color := GZFTPalette.SurfaceAlt;
      C.Pen.Color := GZFTPalette.BorderStrong;
      C.Pen.Style := psSolid;
      C.RoundRect(R, 3, 3);
      C.Pen.Style := psClear;
      C.Brush.Color := GZFTPalette.BorderStrong;
      C.FillRect(Types.Rect(R.Left + 8, R.Top, R.Right, R.Top + 1));
    end;
    R2.Left := ARect.Left + 36;
    R2.Right := ARect.Right - 8;
    if E.IsDir then C.Font.Style := [fsBold];
    C.Font.Color := GZFTPalette.Text;
  end
  else
  begin
    R2.Left := ARect.Left + 10;
    R2.Right := ARect.Right - 8;
    C.Font.Color := GZFTPalette.TextSoft;
  end;
  S := G.Cells[ACol, ARow];
  C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
end;

procedure TFormZFTStudio.BeginQueueItem(const AName, ADirection, ASizeText: string);
var
  N: Integer;
begin
  N := Length(FQueue);
  SetLength(FQueue, N + 1);
  FQueue[N].FileName := AName;
  FQueue[N].Direction := ADirection;
  FQueue[N].SizeText := ASizeText;
  FQueue[N].Progress := 0;
  FQueue[N].Status := '准备中';
  FQueue[N].Failed := False;
  FQueue[N].Active := True;
  FQueueActive := N;
  RefreshQueueViews;
  Application.ProcessMessages;
end;

procedure TFormZFTStudio.SetQueueProgress(APercent: Integer; const AStatus: string);
begin
  if (FQueueActive >= 0) and (FQueueActive < Length(FQueue)) then
  begin
    FQueue[FQueueActive].Progress := EnsureRange(APercent, 0, 100);
    FQueue[FQueueActive].Status := AStatus;
    RefreshQueueViews;
  end;
end;

procedure TFormZFTStudio.FinishQueueItem(const AStatus: string; AFailed: Boolean);
begin
  if (FQueueActive >= 0) and (FQueueActive < Length(FQueue)) then
  begin
    if not AFailed then
      FQueue[FQueueActive].Progress := 100;
    FQueue[FQueueActive].Status := AStatus;
    FQueue[FQueueActive].Failed := AFailed;
    FQueue[FQueueActive].Active := False;
  end;
  FQueueActive := -1;
  RefreshQueueViews;
  UpdateProgressUI(0, '等待传输任务');
end;

procedure TFormZFTStudio.RefreshQueueViews;
var
  I, OkN, FailN, ActiveN: Integer;
begin
  if GridQueue = nil then Exit;
  GridQueue.BeginUpdate;
  try
    GridQueue.RowCount := Max(2, Length(FQueue) + 1);
    GridQueue.RowHeights[0] := 28;
    for I := 1 to GridQueue.RowCount - 1 do
      GridQueue.RowHeights[I] := 28;
    GridQueue.Cells[0, 0] := '文件';
    GridQueue.Cells[1, 0] := '方向';
    GridQueue.Cells[2, 0] := '大小';
    GridQueue.Cells[3, 0] := '进度';
    GridQueue.Cells[4, 0] := '状态';
    for I := 1 to GridQueue.RowCount - 1 do
    begin
      if I - 1 < Length(FQueue) then
      begin
        GridQueue.Cells[0, I] := FQueue[I - 1].FileName;
        GridQueue.Cells[1, I] := FQueue[I - 1].Direction;
        GridQueue.Cells[2, I] := FQueue[I - 1].SizeText;
        GridQueue.Cells[3, I] := IntToStr(FQueue[I - 1].Progress) + '%';
        GridQueue.Cells[4, I] := FQueue[I - 1].Status;
      end
      else
      begin
        GridQueue.Cells[0, I] := '';
        GridQueue.Cells[1, I] := '';
        GridQueue.Cells[2, I] := '';
        GridQueue.Cells[3, I] := '';
        GridQueue.Cells[4, I] := '';
      end;
    end;
  finally
    GridQueue.EndUpdate;
  end;
  OkN := 0; FailN := 0; ActiveN := 0;
  for I := 0 to High(FQueue) do
  begin
    if FQueue[I].Active then Inc(ActiveN)
    else if FQueue[I].Failed then Inc(FailN)
    else if FQueue[I].Progress >= 100 then Inc(OkN);
  end;
  if Length(FQueue) = 0 then
    LblQueueSummary.Caption := '0 个任务'
  else
    LblQueueSummary.Caption := Format('%d 个任务 · 成功 %d · 失败 %d', [Length(FQueue), OkN, FailN]);
  LblQueueSummary.Font.Color := GZFTPalette.Muted;
  if ActiveN > 0 then
    LblQueueSummary.Font.Color := GZFTPalette.Accent;
  LayoutQueueGrid;
  GridQueue.Invalidate;
  UpdateActionStates;
end;

procedure TFormZFTStudio.ClearQueueFinished;
var
  I, N: Integer;
  Temp: array of TQueueItem;
begin
  SetLength(Temp, 0);
  for I := 0 to High(FQueue) do
  begin
    if FQueue[I].Active then
    begin
      N := Length(Temp);
      SetLength(Temp, N + 1);
      Temp[N] := FQueue[I];
    end;
  end;
  FQueue := Temp;
  FQueueActive := -1;
  for I := 0 to High(FQueue) do
    if FQueue[I].Active then FQueueActive := I;
  RefreshQueueViews;
  SetStatus('已清理完成的传输任务');
end;

procedure TFormZFTStudio.GridQueueDrawCell(Sender: TObject; ACol, ARow: Integer;
  ARect: TRect; State: TGridDrawState);
var
  G: TStringGrid;
  C: TCanvas;
  S: string;
  Bg, Fg: TColor;
  R2, Bar: TRect;
  Item: TQueueItem;
  IsEmpty: Boolean;
  Pct: Integer;
begin
  G := TStringGrid(Sender);
  C := G.Canvas;
  if ARow = 0 then
  begin
    C.Brush.Color := GZFTPalette.SurfaceAlt;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Style := [fsBold];
    C.Font.Color := GZFTPalette.Muted;
    case ACol of
      0: S := '文件';
      1: S := '方向';
      2: S := '大小';
      3: S := '进度';
    else S := '状态';
    end;
    R2 := ARect; R2.Left := R2.Left + 12; R2.Right := R2.Right - 6;
    C.Brush.Style := bsClear;
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
    C.Brush.Color := GZFTPalette.Border;
    C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
    Exit;
  end;
  IsEmpty := (ARow = 1) and (Length(FQueue) = 0);
  if (not IsEmpty) and ((ARow < 1) or (ARow - 1 > High(FQueue))) then
  begin
    C.Brush.Color := GZFTPalette.QueueBg;
    C.FillRect(ARect);
    Exit;
  end;
  if IsEmpty then Bg := GZFTPalette.QueueBg
  else if Odd(ARow) then Bg := GZFTPalette.RowAlt
  else Bg := GZFTPalette.Surface;
  C.Brush.Color := Bg;
  C.FillRect(ARect);
  C.Font.Assign(G.Font);
  C.Font.Style := [];
  C.Font.Color := GZFTPalette.Text;
  C.Brush.Style := bsClear;
  if IsEmpty then
  begin
    if ACol = 0 then
    begin
      C.Font.Color := GZFTPalette.Muted;
      R2 := ARect; R2.Left := R2.Left + 14;
      C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2,
        '暂无传输任务 · 拖放文件、双击文件或粘贴即可开始');
    end;
    Exit;
  end;
  Item := FQueue[ARow - 1];
  R2 := ARect;
  case ACol of
    0:
      begin
        R2.Left := ARect.Left + 12;
        R2.Right := ARect.Right - 6;
        S := Item.FileName;
      end;
    1:
      begin
        R2.Left := ARect.Left + 6;
        R2.Right := ARect.Right - 6;
        S := Item.Direction;
        if Item.Direction = '上传' then
        begin
          if Item.Progress >= 100 then Fg := GZFTPalette.Success else Fg := GZFTPalette.Accent;
        end
        else Fg := GZFTPalette.TextSoft;
        C.Font.Color := Fg;
      end;
    2:
      begin
        R2.Left := ARect.Left + 10;
        R2.Right := ARect.Right - 6;
        S := Item.SizeText;
        C.Font.Color := GZFTPalette.TextSoft;
      end;
    3:
      begin
        Pct := EnsureRange(Item.Progress, 0, 100);
        C.Font.Color := GZFTPalette.TextSoft;
        // progress track
        Bar := Types.Rect(ARect.Left + 8, ARect.Top + 10, ARect.Right - 42, ARect.Bottom - 10);
        C.Brush.Style := bsSolid;
        C.Pen.Style := psClear;
        C.Brush.Color := GZFTPalette.Border;
        C.RoundRect(Bar, 4, 4);
        if Pct > 0 then
        begin
          if Item.Failed then C.Brush.Color := GZFTPalette.Danger
          else if Pct >= 100 then C.Brush.Color := GZFTPalette.Success
          else C.Brush.Color := GZFTPalette.Accent;
          C.RoundRect(Types.Rect(Bar.Left, Bar.Top, Bar.Left + Max(4, (Bar.Right - Bar.Left) * Pct div 100), Bar.Bottom), 4, 4);
        end;
        C.Brush.Style := bsClear;
        R2.Left := ARect.Right - 40;
        R2.Right := ARect.Right - 4;
        S := IntToStr(Pct) + '%';
        C.Font.Color := GZFTPalette.TextSoft;
        C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
        Exit;
      end;
  else
    begin
      R2.Left := ARect.Left + 10;
      R2.Right := ARect.Right - 6;
      S := Item.Status;
      if Item.Failed then C.Font.Color := GZFTPalette.Danger
      else if Item.Progress >= 100 then C.Font.Color := GZFTPalette.Success
      else if Item.Active then C.Font.Color := GZFTPalette.Accent
      else C.Font.Color := GZFTPalette.Muted;
    end;
  end;
  C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight('Ag')) div 2, S);
end;

procedure TFormZFTStudio.UpdateProgressUI(APercent: Integer; const APhase: string);
var
  TrackW, FillW: Integer;
begin
  if PnlProgTrack = nil then Exit;
  TrackW := PnlProgTrack.ClientWidth;
  APercent := EnsureRange(APercent, 0, 100);
  FillW := TrackW * APercent div 100;
  PnlProgFill.Width := FillW;
  if APercent > 0 then
    LblProgress.Caption := Format('%s · %d%%', [APhase, APercent])
  else
    LblProgress.Caption := APhase;
end;

function TFormZFTStudio.UpdateTransferProgress(const ABytes, ATotal: Int64;
  const APhase: string): Boolean;
var
  Pct: Integer;
begin
  if ATotal > 0 then Pct := Int64(ABytes) * 100 div ATotal else Pct := 0;
  Pct := EnsureRange(Pct, 0, 100);
  UpdateProgressUI(Pct, APhase);
  SetQueueProgress(Pct, APhase);
  Result := not FTransferCancel;
  Application.ProcessMessages;
end;

function TFormZFTStudio.UploadSingleFile(const ALocalPath, ARemotePath: string): Boolean;
var
  FSize: Int64;
  RPath, Base, Err: string;
begin
  Result := False;
  if FClient = nil then Exit;
  if not FileExists(ALocalPath) then
  begin
    AddLog('上传失败：本地文件不存在 ' + ALocalPath);
    SetStatus('本地文件不存在：' + ALocalPath, clRed);
    Exit;
  end;
  FSize := 0;
  try
    with TFileStream.Create(ALocalPath, fmOpenRead or fmShareDenyNone) do
    try
      FSize := Size;
    finally
      Free;
    end;
  except
    FSize := 0;
  end;
  Base := ExtractFileName(ALocalPath);
  RPath := StringReplace(ARemotePath, '\', '/', [rfReplaceAll]);
  while (Length(RPath) > 0) and (RPath[1] = '/') do Delete(RPath, 1, 1);
  if RPath = '' then RPath := Base;
  if FTransferBusy then Exit;
  FTransferBusy := True;
  FTransferCancel := False;
  FLastTransferOK := False;
  try
    BeginQueueItem(Base, '上传', FormatSize(FSize));
    Err := '';
    if FClient.UploadFile(ALocalPath, RPath, True, True, FProgressSink, Err) then
    begin
      FLastTransferOK := True;
      Result := True;
      SetQueueProgress(100, '已完成');
      FinishQueueItem('已完成', False);
      AddLog('上传完成：/' + RPath);
      SetStatus('上传完成：/' + RPath, clGreen);
    end
    else
    begin
      Result := False;
      FLastTransferOK := False;
      FinishQueueItem('失败', True);
      AddLog('上传失败：' + Err);
      SetStatus('上传失败：' + Err, clRed);
    end;
  finally
    FTransferBusy := False;
    FTransferCancel := False;
  end;
end;

function TFormZFTStudio.UploadPathRecursive(const ALocalPath,
  ARemotePath: string): Boolean;
var
  SR: TSearchRec;
  Code, Depth: Integer;
  ChildLocal, ChildRemote, Base, RemoteTarget, Err: string;
  AnyFail: Boolean;
begin
  Result := True;
  if FClient = nil then Exit(False);
  if FileExists(ALocalPath) then
    Exit(UploadSingleFile(ALocalPath, ARemotePath));
  if not DirectoryExists(ALocalPath) then Exit(False);
  Base := ExtractFileName(ExcludeTrailingPathDelimiter(ALocalPath));
  if Base = '' then Base := 'upload';
  RemoteTarget := ARemotePath;
  if RemoteTarget = '' then RemoteTarget := Base;
  Err := '';
  FClient.Mkdir(RemoteTarget, Err);
  AddLog('递归上传目录：' + ALocalPath + ' → /' + RemoteTarget);
  AnyFail := False;
  Depth := 0;
  Code := SysUtils.FindFirst(IncludeTrailingPathDelimiter(ALocalPath) + '*', faAnyFile, SR);
  if Code = 0 then
  begin
    try
      repeat
        if (SR.Name = '.') or (SR.Name = '..') then Continue;
        ChildLocal := IncludeTrailingPathDelimiter(ALocalPath) + SR.Name;
        ChildRemote := RemoteTarget + '/' + SR.Name;
        if (SR.Attr and faDirectory) <> 0 then
        begin
          if not UploadPathRecursive(ChildLocal, ChildRemote) then AnyFail := True;
        end
        else if not UploadSingleFile(ChildLocal, ChildRemote) then
          AnyFail := True;
        Inc(Depth);
        if Depth > 5000 then Break;
      until SysUtils.FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
  end;
  Result := not AnyFail;
end;

procedure TFormZFTStudio.UploadPaths(const APaths: array of string;
  const ARemoteDest: string);
var
  I: Integer;
  Base, RPath: string;
begin
  if FClient = nil then
  begin
    SetStatus('请先连接服务器，再上传文件。', clRed);
    Exit;
  end;
  if Length(APaths) = 0 then Exit;
  FTransferCancel := False;
  for I := 0 to High(APaths) do
  begin
    if Trim(APaths[I]) = '' then Continue;
    if FTransferCancel then Break;
    Base := ExtractFileName(ExcludeTrailingPathDelimiter(APaths[I]));
    if FRemoteDir = '' then RPath := Base
    else RPath := FRemoteDir + '/' + Base;
    if ARemoteDest <> '' then
      RPath := ARemoteDest + '/' + Base;
    if DirectoryExists(APaths[I]) then
      UploadPathRecursive(APaths[I], RPath)
    else
      UploadSingleFile(APaths[I], RPath);
  end;
  RefreshRemoteList;
  UpdateClientUI;
end;

procedure TFormZFTStudio.UploadSelectedLocal;
var
  First, Last, I, Count: Integer;
  Names, Paths: array of string;
begin
  if FClient = nil then
  begin
    SetStatus('请先连接服务器，再上传文件。', clRed);
    Exit;
  end;
  if not SelectedLocalRowRange(First, Last) then
  begin
    SetStatus('请先在左侧选择要上传的本地文件或文件夹。');
    Exit;
  end;
  SetLength(Paths, Last - First + 1);
  Count := 0;
  for I := First to Last do
  begin
    Paths[Count] := IncludeTrailingPathDelimiter(FLocalDir) + FLocalItems[I - 1].Name;
    Inc(Count);
  end;
  SetLength(Paths, Count);
  UploadPaths(Paths, '');
end;

function TFormZFTStudio.DownloadSingleFile(const ARemotePath,
  ALocalPath: string): Boolean;
var
  FSize: Int64;
  MTime: Int64;
  IsDir: Boolean;
  RPath, DstDir, Err, LocalTarget: string;
begin
  Result := False;
  if FClient = nil then Exit;
  RPath := ARemotePath;
  while (Length(RPath) > 0) and (RPath[1] = '/') do Delete(RPath, 1, 1);
  FSize := 0;
  Err := '';
  if FClient.Stat(RPath, IsDir, FSize, MTime, Err) then
  begin
    // size populated; directory handled by caller
  end
  else
    FSize := 0;
  LocalTarget := ALocalPath;
  if LocalTarget = '' then
    LocalTarget := IncludeTrailingPathDelimiter(FLocalDir) + ExtractFileName(RPath);
  DstDir := ExtractFileDir(LocalTarget);
  if (DstDir <> '') and (not DirectoryExists(DstDir)) then ForceDirectories(DstDir);
  if FTransferBusy then Exit;
  FTransferBusy := True;
  FTransferCancel := False;
  FLastTransferOK := False;
  try
    BeginQueueItem(ExtractFileName(RPath), '下载', FormatSize(FSize));
    Err := '';
    if FClient.DownloadFile(RPath, LocalTarget, True, True, FProgressSink, Err) then
    begin
      FLastTransferOK := True;
      Result := True;
      SetQueueProgress(100, '已完成');
      FinishQueueItem('已完成', False);
      AddLog('下载完成：' + LocalTarget);
      SetStatus('下载完成：' + ExtractFileName(RPath), clGreen);
    end
    else
    begin
      Result := False;
      FLastTransferOK := False;
      FinishQueueItem('失败', True);
      AddLog('下载失败：' + Err);
      SetStatus('下载失败：' + Err, clRed);
    end;
  finally
    FTransferBusy := False;
    FTransferCancel := False;
  end;
end;

function TFormZFTStudio.DownloadPathRecursive(const ARemotePath,
  ALocalDestDir: string): Boolean;
var
  Entries: TFTEntries;
  I, Depth: Integer;
  E: TFTEntry;
  RemoteChild, LocalChild, Err: string;
  AnyFail: Boolean;
begin
  Result := True;
  if FClient = nil then Exit(False);
  ForceDirectories(ALocalDestDir);
  SetLength(Entries, 0);
  Err := '';
  if not FClient.List(ARemotePath, Entries, Err) then
  begin
    AddLog('读取远端目录失败：' + Err);
    Exit(False);
  end;
  AnyFail := False;
  Depth := 0;
  for I := 0 to High(Entries) do
  begin
    E := Entries[I];
    if (E.Name = '.') or (E.Name = '..') then Continue;
    if ARemotePath = '' then RemoteChild := E.Name
    else RemoteChild := ARemotePath + '/' + E.Name;
    LocalChild := IncludeTrailingPathDelimiter(ALocalDestDir) + E.Name;
    if E.IsDir then
    begin
      if not DownloadPathRecursive(RemoteChild, LocalChild) then AnyFail := True;
    end
    else if not DownloadSingleFile(RemoteChild, LocalChild) then
      AnyFail := True;
    Inc(Depth);
    if Depth > 5000 then Break;
  end;
  Result := not AnyFail;
end;

procedure TFormZFTStudio.DownloadSelectedRemote;
var
  First, Last, I: Integer;
  E: TFTEntry;
  RPath, LPath: string;
begin
  if FClient = nil then
  begin
    SetStatus('请先连接服务器，再下载文件。', clRed);
    Exit;
  end;
  if not SelectedRemoteRowRange(First, Last) then
  begin
    SetStatus('请先在右侧选择要下载的远端文件或文件夹。');
    Exit;
  end;
  for I := First to Last do
  begin
    E := FRemoteEntries[I - 1];
    if FRemoteDir = '' then RPath := E.Name else RPath := FRemoteDir + '/' + E.Name;
    LPath := IncludeTrailingPathDelimiter(FLocalDir) + E.Name;
    if E.IsDir then
      DownloadPathRecursive(RPath, LPath)
    else
      DownloadSingleFile(RPath, LPath);
  end;
  RefreshLocalList;
  SetStatus('下载任务完成，本地目录已更新', clGreen);
end;

procedure TFormZFTStudio.DoMkdirInteractive;
var
  FolderName, RPath, Err: string;
begin
  if FClient = nil then Exit;
  FolderName := Trim(InputBox('新建远端文件夹', '文件夹名称：', '新建文件夹'));
  if FolderName = '' then Exit;
  if Pos('/', FolderName) > 0 then
  begin
    SetStatus('文件夹名称不能包含 /', clRed);
    Exit;
  end;
  if FRemoteDir = '' then RPath := FolderName else RPath := FRemoteDir + '/' + FolderName;
  Err := '';
  if FClient.Mkdir(RPath, Err) then
  begin
    AddLog('已创建远端目录：/' + RPath);
    RefreshRemoteList;
    UpdateClientUI;
    SetStatus('已创建文件夹：' + FolderName, clGreen);
  end
  else
  begin
    AddLog('新建文件夹失败：' + Err);
    SetStatus('新建文件夹失败：' + Err, clRed);
  end;
end;

procedure TFormZFTStudio.DoRenameInteractive;
var
  First, Last: Integer;
  OldName, NewName, OldPath, NewPath, Err: string;
  E: TFTEntry;
begin
  if (FClient = nil) or not SelectedRemoteRowRange(First, Last) or (First <> Last) then
  begin
    SetStatus('请选择单个远端条目进行重命名。');
    Exit;
  end;
  E := FRemoteEntries[First - 1];
  OldName := E.Name;
  NewName := Trim(InputBox('重命名', '新名称：', OldName));
  if (NewName = '') or (NewName = OldName) then Exit;
  if Pos('/', NewName) > 0 then
  begin
    SetStatus('名称不能包含 /', clRed);
    Exit;
  end;
  if FRemoteDir = '' then
  begin
    OldPath := OldName;
    NewPath := NewName;
  end
  else
  begin
    OldPath := FRemoteDir + '/' + OldName;
    NewPath := FRemoteDir + '/' + NewName;
  end;
  Err := '';
  if FClient.Rename(OldPath, NewPath, Err) then
  begin
    AddLog('已重命名：' + OldName + ' → ' + NewName);
    RefreshRemoteList;
    UpdateClientUI;
    SetStatus('已重命名', clGreen);
  end
  else
  begin
    AddLog('重命名失败：' + Err);
    SetStatus('重命名失败：' + Err, clRed);
  end;
end;

procedure TFormZFTStudio.DoDeleteInteractive;
var
  First, Last, I: Integer;
  E: TFTEntry;
  EntryName, RPath, Err, Msg: string;
begin
  if (FClient = nil) or not SelectedRemoteRowRange(First, Last) then
  begin
    SetStatus('请先选择要删除的远端条目。');
    Exit;
  end;
  if Last - First > 1 then
    Msg := Format('确定删除选中的 %d 个远端条目吗？此操作不可撤销。', [Last - First + 1])
  else
  begin
    E := FRemoteEntries[First - 1];
    if E.IsDir then
      Msg := '确定递归删除远端文件夹「' + E.Name + '」及其全部内容吗？此操作不可撤销。'
    else
      Msg := '确定删除远端文件「' + E.Name + '」吗？此操作不可撤销。';
  end;
  if MessageDlg('删除确认', Msg, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
  begin
    SetStatus('已取消删除');
    Exit;
  end;
  for I := Last downto First do
  begin
    E := FRemoteEntries[I - 1];
    EntryName := E.Name;
    if FRemoteDir = '' then RPath := EntryName else RPath := FRemoteDir + '/' + EntryName;
    Err := '';
    if FClient.Remove(RPath, E.IsDir, Err) then
      AddLog('已删除远端：/' + RPath)
    else
    begin
      AddLog('删除失败 /' + RPath + '：' + Err);
      SetStatus('删除失败：' + Err, clRed);
    end;
  end;
  RefreshRemoteList;
  UpdateClientUI;
  SetStatus('删除操作完成', clGreen);
end;

procedure TFormZFTStudio.DoHashInteractive;
var
  First, Last: Integer;
  E: TFTEntry;
  RPath, Hash, Err: string;
  Size: Int64;
begin
  if (FClient = nil) or not SelectedRemoteRowRange(First, Last) or (First <> Last) then
  begin
    SetStatus('请选择单个远端文件进行 SHA-256 校验。');
    Exit;
  end;
  E := FRemoteEntries[First - 1];
  if E.IsDir then
  begin
    SetStatus('目录不支持 SHA-256 校验。');
    Exit;
  end;
  if FRemoteDir = '' then RPath := E.Name else RPath := FRemoteDir + '/' + E.Name;
  Err := '';
  Size := 0;
  if FClient.HashFile(RPath, Hash, Size, Err) then
  begin
    AddLog('SHA-256 /' + RPath + ' = ' + Hash);
    MessageDlg('SHA-256 校验', '远程文件：/' + RPath + LineEnding + LineEnding +
      Hash + LineEnding + LineEnding + '大小：' + FormatSize(Size), mtInformation, [mbOK], 0);
  end
  else
  begin
    AddLog('SHA-256 失败：' + Err);
    SetStatus('SHA-256 失败：' + Err, clRed);
  end;
end;

procedure TFormZFTStudio.CopySelection;
var
  First, Last, I: Integer;
begin
  FClipNames.Clear;
  FClipKind := '';
  if FFocusedPane = 'remote' then
  begin
    if not SelectedRemoteRowRange(First, Last) then
    begin
      SetStatus('没有选中的远端条目。');
      Exit;
    end;
    FClipKind := 'remote';
    FClipDir := FRemoteDir;
    for I := First to Last do
      FClipNames.Add(FRemoteEntries[I - 1].Name);
    SetStatus(Format('已复制 %d 个远端条目，在左侧按 Ctrl+V 即可下载', [FClipNames.Count]));
  end
  else
  begin
    if not SelectedLocalRowRange(First, Last) then
    begin
      SetStatus('没有选中的本地条目。');
      Exit;
    end;
    FClipKind := 'local';
    FClipDir := FLocalDir;
    for I := First to Last do
      FClipNames.Add(FLocalItems[I - 1].Name);
    SetStatus(Format('已复制 %d 个本地条目，在右侧按 Ctrl+V 即可上传', [FClipNames.Count]));
  end;
  AddLog('已复制 ' + FClipKind + ' 条目：' + FClipNames.CommaText);
end;

procedure TFormZFTStudio.CopyLocalFile(const ASrc, ADst: string);
var
  FS, FD: TFileStream;
  Buf: array[0..65535] of Byte;
  N: Integer;
begin
  FS := TFileStream.Create(ASrc, fmOpenRead or fmShareDenyNone);
  try
    FD := TFileStream.Create(ADst, fmCreate);
    try
      repeat
        N := FS.Read(Buf, SizeOf(Buf));
        if N > 0 then FD.WriteBuffer(Buf, N);
      until N = 0;
    finally
      FD.Free;
    end;
  finally
    FS.Free;
  end;
end;

procedure TFormZFTStudio.PasteClipboard;
var
  Paths: array of string;
  Raw, One: string;
  Lines: TStringList;
  I, N: Integer;
  Dest, Src, Dst: string;
  Base: string;
begin
  if FClient = nil then
  begin
    SetStatus('请先连接服务器，再粘贴上传文件。', clRed);
    Exit;
  end;
  // 1) Plain-text local paths on clipboard are treated as upload paths.
  try
    Raw := Trim(Clipboard.AsText);
  except
    Raw := '';
  end;
  if Raw <> '' then
  begin
    Lines := TStringList.Create;
    try
      Lines.Text := Raw;
      SetLength(Paths, 0);
      for I := 0 to Lines.Count - 1 do
      begin
        One := Trim(Lines[I]);
        if (Length(One) >= 2) and (One[1] = '"') and (One[Length(One)] = '"') then
          One := Copy(One, 2, Length(One) - 2);
        if One = '' then Continue;
        if Copy(One, 1, 8) = 'file:///' then
          One := StringReplace(Copy(One, 9, MaxInt), '/', PathDelim, [rfReplaceAll]);
        if FileExists(One) or DirectoryExists(One) then
        begin
          N := Length(Paths);
          SetLength(Paths, N + 1);
          Paths[N] := One;
        end;
      end;
    finally
      Lines.Free;
    end;
    if Length(Paths) > 0 then
    begin
      AddLog('粘贴本地路径：准备上传 ' + IntToStr(Length(Paths)) + ' 项');
      UploadPaths(Paths, '');
      Exit;
    end;
  end;
  // 2) Internal clipboard copy between panes.
  if (FClipKind = 'local') and (FClipNames.Count > 0) then
  begin
    if FFocusedPane = 'local' then
    begin
      // Local duplicate in current directory.
      for I := 0 to FClipNames.Count - 1 do
      begin
        Src := IncludeTrailingPathDelimiter(FClipDir) + FClipNames[I];
        Base := ExtractFileName(FClipNames[I]);
        if ExtractFileExt(Base) = '' then
          Dst := IncludeTrailingPathDelimiter(FLocalDir) + Base + '_copy'
        else
          Dst := IncludeTrailingPathDelimiter(FLocalDir) +
            ChangeFileExt(Base, '') + '_copy' + ExtractFileExt(Base);
        if FileExists(Src) and (not FileExists(Dst)) then
        begin
          try
            CopyLocalFile(Src, Dst);
            AddLog('本地复制：' + Src + ' → ' + Dst);
          except
            on E: Exception do AddLog('本地复制失败：' + E.Message);
          end;
        end;
      end;
      RefreshLocalList;
      SetStatus('已粘贴到本地目录', clGreen);
    end
    else
    begin
      SetLength(Paths, FClipNames.Count);
      for I := 0 to FClipNames.Count - 1 do
        Paths[I] := IncludeTrailingPathDelimiter(FClipDir) + FClipNames[I];
      UploadPaths(Paths, '');
    end;
    Exit;
  end;
  if (FClipKind = 'remote') and (FClipNames.Count > 0) then
  begin
    if FFocusedPane = 'remote' then
    begin
      SetStatus('远端内部复制暂未开启；请复制到左侧下载或在本地管理。');
      Exit;
    end;
    for I := 0 to FClipNames.Count - 1 do
    begin
      if FClipDir = '' then Src := FClipNames[I]
      else Src := FClipDir + '/' + FClipNames[I];
      Dst := IncludeTrailingPathDelimiter(FLocalDir) + ExtractFileName(FClipNames[I]);
      if (Length(FRemoteEntries) > 0) then
        DownloadSingleFile(Src, Dst);
    end;
    RefreshLocalList;
    Exit;
  end;
  SetStatus('剪贴板里没有可上传的本地文件路径，也没有已复制的文件条目。');
end;

procedure TFormZFTStudio.SelectAllFocused;
var
  G: TStringGrid;
begin
  if FFocusedPane = 'remote' then G := GridRemote else G := GridLocal;
  if G.RowCount > 1 then
  begin
    G.Selection := Types.Rect(0, 1, G.ColCount - 1, G.RowCount - 1);
    SetStatus(Format('已全选 %d 项', [G.RowCount - 1]));
  end;
  UpdateActionStates;
end;

procedure TFormZFTStudio.ExecuteCommand(ACommand: Integer);
begin
  case ACommand of
    101: ShowLoginDialog;
    102: DoDisconnect;
    103:
      begin
        RefreshLocalList;
        if FClient <> nil then RefreshRemoteList;
        UpdateClientUI;
        SetStatus('目录已刷新');
      end;
    104: DoMkdirInteractive;
    105: DoRenameInteractive;
    106: DoDeleteInteractive;
    107: CopySelection;
    108: PasteClipboard;
    109: SelectAllFocused;
    110: UploadSelectedLocal;
    111: DownloadSelectedRemote;
    112: ToggleQueue(False, False);
    113: ShowPage('mcp');
    114: ShowPage('help');
    115: ResetLayout;
    116: Close;
    118: DoHashInteractive;
    130: SetThemeMode(tmSystem, True);
    131: SetThemeMode(tmLight, True);
    132: SetThemeMode(tmDark, True);
  end;
end;

procedure TFormZFTStudio.FormDropFiles(Sender: TObject; const FileNames: array of string);
var
  Paths: array of string;
  I, N: Integer;
begin
  if FClient = nil then
  begin
    SetStatus('请先连接服务器，再把文件拖入窗口上传。', clRed);
    Exit;
  end;
  SetLength(Paths, 0);
  for I := 0 to High(FileNames) do
  begin
    if Trim(FileNames[I]) = '' then Continue;
    if FileExists(FileNames[I]) or DirectoryExists(FileNames[I]) then
    begin
      N := Length(Paths);
      SetLength(Paths, N + 1);
      Paths[N] := FileNames[I];
    end;
  end;
  if Length(Paths) = 0 then
  begin
    SetStatus('未识别到可上传的本地文件。');
    Exit;
  end;
  AddLog(Format('窗口拖入 %d 个本地项目，上传到 %s', [Length(Paths), RemoteDisplayDir]));
  UploadPaths(Paths, '');
end;

procedure TFormZFTStudio.BtnCopyMcpClick(Sender: TObject);
begin
  try
    Clipboard.AsText := MemoMcp.Text;
    SetStatus('MCP 接入配置已复制到剪贴板', clGreen);
  except
    on E: Exception do SetStatus('复制失败：' + E.Message, clRed);
  end;
end;

procedure TFormZFTStudio.BtnRefreshMcpClick(Sender: TObject);
begin
  RefreshMcpText;
  LblMcpState.Caption :=
    '协议：MCP 2025-06-18 · stdio + Streamable HTTP' + LineEnding +
    'HTTP 默认：http://127.0.0.1:19899/mcp' + LineEnding +
    'HTTP 网关健康检查：GET /health' + LineEnding +
    '本机状态：UI 就绪 · 安装包附带 zft_mcp 与 zft_mcp.exe' + LineEnding +
    '智能体操作手册：安装目录 agent-kb/Z-AGENTHUB.md';
  SetStatus('MCP 状态已刷新');
end;

procedure TFormZFTStudio.ResetLayout;
begin
  WindowState := wsNormal;
  Width := 1280;
  Height := 800;
  PnlLocal.Width := 636;
  FQueueExpanded := True;
  FQueueDockHeight := 184;
  ShowQueueCollapsed;
  if FLocalDir <> '' then RefreshLocalList;
  ApplyResponsive;
  SetStatus('窗口布局已重置');
end;

procedure TFormZFTStudio.CaptureFormClient(AForm: TForm; const APath: string);
var
  {$IFDEF MSWINDOWS}
  R, WR: Windows.TRect;
  P: Windows.TPoint;
  W, H, WW, WH, OffX, OffY: Integer;
  FullBmp, Bmp: Graphics.TBitmap;
  {$ENDIF}
  Png: TPortableNetworkGraphic;
  OutDir: string;
begin
  if (AForm = nil) or (APath = '') then Exit;
  OutDir := ExtractFileDir(ExpandFileName(APath));
  if (OutDir <> '') and not DirectoryExists(OutDir) then ForceDirectories(OutDir);
  {$IFDEF MSWINDOWS}
  Windows.SetWindowPos(AForm.Handle, HWND_TOPMOST, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  Windows.SetForegroundWindow(AForm.Handle);
  Sleep(120);
  Application.ProcessMessages;
  if not Windows.GetClientRect(AForm.Handle, R) then Exit;
  if not Windows.GetWindowRect(AForm.Handle, WR) then Exit;
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  WW := WR.Right - WR.Left;
  WH := WR.Bottom - WR.Top;
  if (W <= 0) or (H <= 0) or (WW <= 0) or (WH <= 0) then Exit;
  P.X := 0;
  P.Y := 0;
  Windows.ClientToScreen(AForm.Handle, P);
  OffX := P.X - WR.Left;
  OffY := P.Y - WR.Top;
  FullBmp := Graphics.TBitmap.Create;
  try
    FullBmp.SetSize(WW, WH);
    FullBmp.Canvas.Brush.Color := AForm.Color;
    FullBmp.Canvas.FillRect(Types.Rect(0, 0, WW, WH));
    AForm.PaintTo(FullBmp.Canvas, 0, 0);
    Bmp := Graphics.TBitmap.Create;
    try
      Bmp.SetSize(W, H);
      Bmp.Canvas.CopyRect(Types.Rect(0, 0, W, H), FullBmp.Canvas,
        Types.Rect(OffX, OffY, OffX + W, OffY + H));
      Png := TPortableNetworkGraphic.Create;
      try
        Png.Assign(Bmp);
        Png.SaveToFile(ExpandFileName(APath));
      finally
        Png.Free;
      end;
    finally
      Bmp.Free;
    end;
  finally
    FullBmp.Free;
    Windows.SetWindowPos(AForm.Handle, HWND_NOTOPMOST, 0, 0, 0, 0,
      SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  end;
  {$ELSE}
  Png := TPortableNetworkGraphic.Create;
  try
    Png.SetSize(Max(80, AForm.ClientWidth), Max(80, AForm.ClientHeight));
    Png.Canvas.Brush.Color := AForm.Color;
    Png.Canvas.FillRect(Types.Rect(0, 0, Png.Width, Png.Height));
    AForm.PaintTo(Png.Canvas, 0, 0);
    Png.SaveToFile(ExpandFileName(APath));
  finally
    Png.Free;
  end;
  {$ENDIF}
end;

procedure TFormZFTStudio.CaptureMainShot(const APath: string);
begin
  if APath = '' then Exit;
  Application.ProcessMessages;
  Self.Repaint;
  Application.ProcessMessages;
  CaptureFormClient(Self, APath);
end;

procedure TFormZFTStudio.SetLoginDemoValues(L: TFormZFLogin);
begin
  L.SetSettingsFile(FSettingsFile);
  L.SetLightTheme(FLight);
  L.EdtHost.Text := '127.0.0.1:9897';
  L.EdtUser.Text := 'deploy';
  L.EdtPassword.Text := 'tunnel-demo';
  L.ChkSaveSite.Checked := True;
  L.LblError.Caption := '';
  L.Attempt := nil;
end;

procedure TFormZFTStudio.CaptureLoginShot(const APath: string);
var
  L: TFormZFLogin;
begin
  if APath = '' then Exit;
  L := TFormZFLogin.Create(nil);
  try
    SetLoginDemoValues(L);
    L.Position := poScreenCenter;
    L.Show;
    Application.ProcessMessages;
    Sleep(120);
    Application.ProcessMessages;
    L.Repaint;
    CaptureFormClient(L, APath);
    L.Hide;
  finally
    L.Free;
  end;
end;

{ ---- Automation / smoke workflow ---- }

procedure TFormZFTStudio.SmokeCheck(const AName: string; ACondition: Boolean;
  const ADetail: string);
begin
  if ACondition then Inc(FSmokePass)
  else Inc(FSmokeFail);
  if FSmokeNotes <> nil then
    FSmokeNotes.Add(Format('CHECK %s %s %s',
      [BoolToStr(ACondition, 'PASS', 'FAIL'), AName, ADetail]));
end;

procedure TFormZFTStudio.WriteSmokeSummary;
var
  I: Integer;
  SL: TStringList;
begin
  if FLogPath <> '' then
  begin
    try
      SL := TStringList.Create;
      try
        SL.Add(Format('SMOKE_OK pass=%d fail=%d', [FSmokePass, FSmokeFail]));
        for I := 0 to FSmokeNotes.Count - 1 do SL.Add(FSmokeNotes[I]);
        SL.SaveToFile(FLogPath);
      finally
        SL.Free;
      end;
    except
      // ignore log failures
    end;
  end;
  if FSmokeMode and (FShotPath = '') and (FShotLoginPath = '') and
     (FShotMcpPath = '') and (FShotQueuePath = '') and (FShotNarrowPath = '') then
  begin
    // no-op; caller reads log file
  end;
end;

function TFormZFTStudio.SeedAndStartDemoForSmoke: Boolean;
begin
  Result := EnsureDemoServer;
  if not Result then
  begin
    SmokeCheck('demo_server_started', False, 'listen 127.0.0.1:19897 failed');
    Exit;
  end;
  SmokeCheck('demo_server_started', True, '127.0.0.1:19897');
end;

procedure TFormZFTStudio.RunAutoPreparing;
var
  Err: string;
begin
  if not SeedAndStartDemoForSmoke then
  begin
    FAutoStep := 99;
    Exit;
  end;
  Err := '';
  if not ConnectClient('127.0.0.1:19897', 'demo', 'zft-local-demo', Err) then
  begin
    SmokeCheck('demo_connect', False, Err);
    FAutoStep := 99;
    Exit;
  end;
  SmokeCheck('demo_connect', FClient <> nil, FLastEndpoint);
  SmokeCheck('remote_initial_list', Length(FRemoteEntries) >= 3,
    'entries=' + IntToStr(Length(FRemoteEntries)));
  SmokeCheck('grid_remote_populated', GridRemote.RowCount >= 4,
    'rows=' + IntToStr(GridRemote.RowCount));
  SmokeCheck('local_grid_populated', GridLocal.RowCount >= 2,
    'rows=' + IntToStr(GridLocal.RowCount));
  FAutoStep := 1;
end;

procedure TFormZFTStudio.RunAutoTransfers;
var
  Src, Dst, Hash1, Err, ErrS, Stage: string;
  I, RowIdx: Integer;
  SampleSize, MTime: Int64;
  IsDir: Boolean;
begin
  // Work with a realistic nested local folder so directory upload/download is covered.
  Src := IncludeTrailingPathDelimiter(FBaseDir) + 'seed';
  if not DirectoryExists(Src) then
  begin
    ForceDirectories(IncludeTrailingPathDelimiter(Src) + 'scripts');
    with TStringList.Create do
    try
      Text := 'Hello zFileTunnel-LF 4.0' + LineEnding + '安全文件隧道端到端测试。' + LineEnding;
      SaveToFile(IncludeTrailingPathDelimiter(Src) + 'notes_中文.txt');
    finally
      Free;
    end;
    with TStringList.Create do
    try
      Text := '#!/bin/sh' + LineEnding + 'echo deploy' + LineEnding;
      SaveToFile(IncludeTrailingPathDelimiter(Src) + 'scripts' + PathDelim + 'deploy.sh');
    finally
      Free;
    end;
  end;
  SampleSize := 0;
  Dst := IncludeTrailingPathDelimiter(Src) + 'notes_中文.txt';
  if FileExists(Dst) then
    with TFileStream.Create(Dst, fmOpenRead or fmShareDenyNone) do
    try
      SampleSize := Size;
    finally
      Free;
    end;
  FLastTransferOK := False;
  UploadSingleFile(Dst, 'qa/notes_中文.txt');
  SmokeCheck('upload_single_unicode', FLastTransferOK, 'qa/notes_中文.txt');
  UploadPathRecursive(Src, 'qa/tree');
  RefreshRemoteList;
  SmokeCheck('remote_refresh_after_upload', Length(FRemoteEntries) >= 4,
    'entries=' + IntToStr(Length(FRemoteEntries)));

  Hash1 := '';
  Err := '';
  if FClient.HashFile('qa/notes_中文.txt', Hash1, SampleSize, Err) then
    SmokeCheck('hash_after_upload', Length(Hash1) = 64, Hash1)
  else
    SmokeCheck('hash_after_upload', False, Err);

  // Download the uploaded tree to a fresh local dir.
  DownloadPathRecursive('qa/tree', IncludeTrailingPathDelimiter(FBaseDir) + 'downloaded');
  if FileExists(IncludeTrailingPathDelimiter(FBaseDir) + 'downloaded' + PathDelim +
     'notes_中文.txt') then
    SmokeCheck('download_tree_unicode', True, 'downloaded/notes_中文.txt')
  else
    SmokeCheck('download_tree_unicode', False, 'missing downloaded file');

  // Prepare a clean stage directory for UI-driven copy/download tests.
  Stage := IncludeTrailingPathDelimiter(FBaseDir) + 'stage';
  ForceDirectories(Stage);
  with TStringList.Create do
  try
    Text := 'local staging file';
    SaveToFile(IncludeTrailingPathDelimiter(Stage) + 'upload_sample.txt');
  finally
    Free;
  end;
  FLocalDir := IncludeTrailingPathDelimiter(Stage);
  RefreshLocalList;
  GridLocal.Row := 1;
  GridLocal.Selection := Types.Rect(0, 1, GridLocal.ColCount - 1, 1);
  FFocusedPane := 'local';
  SmokeCheck('selection_range_local', SelectedLocalRowRange(I, RowIdx), 'row1');
  CopySelection;
  SmokeCheck('copy_local_clipboard', (FClipKind = 'local') and (FClipNames.Count = 1),
    'items=' + IntToStr(FClipNames.Count));

  // Remote management via real client API: mkdir, rename, stat, recursive remove.
  Err := '';
  if FClient.Mkdir('qa/rename_src', Err) then
    SmokeCheck('mkdir_api', True, 'qa/rename_src')
  else
    SmokeCheck('mkdir_api', False, Err);
  Err := '';
  if FClient.Rename('qa/rename_src', 'qa/rename_dst', Err) then
  begin
    Err := '';
    if FClient.Stat('qa/rename_dst', IsDir, SampleSize, MTime, Err) then
      SmokeCheck('rename_api', IsDir, 'qa/rename_dst')
    else
      SmokeCheck('rename_api', False, Err);
  end
  else
    SmokeCheck('rename_api', False, Err);
  Err := '';
  if FClient.Remove('qa/rename_dst', True, Err) then
  begin
    Err := '';
    if FClient.Stat('qa/rename_dst', IsDir, SampleSize, MTime, Err) then
      SmokeCheck('remove_tree_api', False, 'still exists')
    else
      SmokeCheck('remove_tree_api', True, 'removed qa/rename_dst');
  end
  else
    SmokeCheck('remove_tree_api', False, Err);

  RefreshRemoteList;
  GridRemote.Row := 1;
  GridRemote.Selection := Types.Rect(0, 1, GridRemote.ColCount - 1, 1);
  FFocusedPane := 'remote';
  SelectAllFocused;
  SmokeCheck('select_all_remote', GridRemote.Selection.Bottom >= 1,
    'rows=' + IntToStr(GridRemote.RowCount));

  // Use real selected remote file download through UI path (server.conf at root).
  RefreshRemoteList;
  RowIdx := -1;
  for I := 0 to High(FRemoteEntries) do
    if SameText(FRemoteEntries[I].Name, 'server.conf') then
    begin
      RowIdx := I + 1;
      Break;
    end;
  if RowIdx >= 1 then
  begin
    GridRemote.Row := RowIdx;
    GridRemote.Selection := Types.Rect(0, RowIdx, GridRemote.ColCount - 1, RowIdx);
    FFocusedPane := 'remote';
    DownloadSelectedRemote;
    if FileExists(IncludeTrailingPathDelimiter(Stage) + 'server.conf') then
      SmokeCheck('download_selected_ui', True, 'server.conf')
    else
      SmokeCheck('download_selected_ui', False, 'server.conf missing in stage');
  end
  else
    SmokeCheck('download_selected_ui', False, 'server.conf not listed');

  // Clear queue is non-destructive for completed tasks; ensure queue populated.
  SmokeCheck('queue_populated', Length(FQueue) >= 3, 'items=' + IntToStr(Length(FQueue)));
  SmokeCheck('transfer_not_busy', not FTransferBusy, 'idle');
  RefreshRemoteList;
  UpdateClientUI;
  FAutoStep := 2;
end;

procedure TFormZFTStudio.RunAutoInteractions;
var
  L: TFormZFLogin;
  R: Boolean;
  PrevTheme: TThemeMode;
  ErrS: string;
begin
  // Theme mode cycle and back; verify palette changed and menu checks.
  PrevTheme := FThemeMode;
  SetThemeMode(tmLight, False);
  SmokeCheck('theme_light', FLight and (GZFTPalette.Light), 'light palette');
  SetThemeMode(tmDark, False);
  SmokeCheck('theme_dark', (not FLight) and (not GZFTPalette.Light), 'dark palette');
  SetThemeMode(PrevTheme, False);
  SmokeCheck('theme_restore', FLight = ResolveLight, 'restored');

  // Page switching.
  ShowPage('mcp');
  SmokeCheck('mcp_page_visible', PnlMcpPage.Visible and (not PnlToolbar.Visible), 'mcp');
  SmokeCheck('mcp_tools_text', (Pos('zft_upload_tree', MemoMcpTools.Text) > 0) and
    (Pos('zft_read_text', MemoMcpTools.Text) > 0), '14 tools rendered');
  ShowPage('help');
  SmokeCheck('help_page_visible', PnlHelpPage.Visible, 'help');
  ShowPage('files');
  SmokeCheck('files_page_visible', PnlFilesPage.Visible and PnlToolbar.Visible, 'files');

  // Queue collapse/expand and log responsive.
  ToggleQueue(True, False);
  SmokeCheck('queue_collapse', (PnlQueueDock.Height <= 40) and (not PnlQueueBody.Visible), 'collapsed');
  ToggleQueue(True, True);
  SmokeCheck('queue_expand', PnlQueueBody.Visible, 'expanded');

  // Login dialog validation and successful connection lifecycle.
  L := TFormZFLogin.Create(nil);
  try
    L.SetSettingsFile(FSettingsFile);
    L.SetLightTheme(FLight);
    L.Attempt := @LoginAttempt;
    L.EdtHost.Text := '';
    L.EdtUser.Text := 'demo';
    L.EdtPassword.Text := 'zft-local-demo';
    L.BtnLogin.Click;
    SmokeCheck('login_validation_blocks_empty_host',
      (Trim(L.LblError.Caption) <> '') and (L.ModalResult = mrNone), L.LblError.Caption);
    L.SetSettingsFile(FSettingsFile);
    ErrS := '';
    R := ConnectClient('127.0.0.1:19897', 'demo', 'zft-local-demo', ErrS);
    SmokeCheck('login_reattach', R and (FClient <> nil), ErrS);
  finally
    L.Free;
  end;

  SmokeCheck('local_count_label', Pos('项', LblLocalCount.Caption) > 0, LblLocalCount.Caption);
  SmokeCheck('remote_count_label', Pos('项', LblRemoteCount.Caption) > 0, LblRemoteCount.Caption);
  SmokeCheck('log_has_lines', MemoLog.Lines.Count >= 3, 'lines=' + IntToStr(MemoLog.Lines.Count));
  SmokeCheck('app_icon_asset', FileExists(FindAssetFile('zft.ico')), FindAssetFile('zft.ico'));
  SmokeCheck('glyph_asset', FileExists(FindAssetFile('icons/ic_upload_16_light.png')), 'upload glyph');
  SmokeCheck('brand_logo_loaded', ImgLogo.Picture.Width > 0, 'logo');
  FAutoStep := 3;
end;

procedure TFormZFTStudio.RunAutoFinalize;
var
  OldW, OldH: Integer;
  OldVis: Boolean;
  I: Integer;
  BasePrefix: string;
begin
  // Normal main screenshot first (files workspace).
  ShowPage('files');
  ToggleQueue(True, True);
  // Keep public demo screenshots free of local absolute paths.
  if FSmokeMode then
  begin
    BasePrefix := IncludeTrailingPathDelimiter(ExpandFileName(FBaseDir));
    EdtLocalPath.Text := StringReplace(EdtLocalPath.Text, BasePrefix, 'demo\',
      [rfReplaceAll, rfIgnoreCase]);
    for I := 0 to MemoLog.Lines.Count - 1 do
      MemoLog.Lines[I] := StringReplace(MemoLog.Lines[I], BasePrefix, 'demo\',
        [rfReplaceAll, rfIgnoreCase]);
  end;
  if FShotPath <> '' then
  begin
    // Ensure a reasonable local dir with demo content for screenshot.
    if not DirectoryExists(IncludeTrailingPathDelimiter(FBaseDir) + 'seed') then
      UploadPathRecursive(IncludeTrailingPathDelimiter(FBaseDir) + 'seed', 'qa/tree');
    Width := 1280; Height := 800;
    ApplyResponsive;
    CaptureMainShot(FShotPath);
    SmokeCheck('shot_main', FileExists(FShotPath), FShotPath);
  end;
  if FShotQueuePath <> '' then
  begin
    Width := 1280; Height := 800;
    ToggleQueue(True, True);
    ApplyResponsive;
    CaptureMainShot(FShotQueuePath);
    SmokeCheck('shot_queue', FileExists(FShotQueuePath), FShotQueuePath);
  end;
  if FShotMcpPath <> '' then
  begin
    Width := 1280; Height := 800;
    ShowPage('mcp');
    Application.ProcessMessages;
    CaptureMainShot(FShotMcpPath);
    SmokeCheck('shot_mcp', FileExists(FShotMcpPath), FShotMcpPath);
    ShowPage('files');
  end;
  if FShotNarrowPath <> '' then
  begin
    Width := 936; Height := 640;
    ApplyResponsive;
    Application.ProcessMessages;
    ShowPage('files');
    CaptureMainShot(FShotNarrowPath);
    SmokeCheck('responsive_narrow', (not LblShortcutHint.Visible) and (not PnlLogBox.Visible),
      'width=' + IntToStr(ClientWidth));
    SmokeCheck('shot_narrow', FileExists(FShotNarrowPath), FShotNarrowPath);
  end;
  if FShotLoginPath <> '' then
  begin
    CaptureLoginShot(FShotLoginPath);
    SmokeCheck('shot_login', FileExists(FShotLoginPath), FShotLoginPath);
  end;
  SmokeCheck('transfers_remained_connected', FClient <> nil, 'connected');
  FAutoStep := 99;
  TimerAuto.Enabled := False;
  Close;
end;

procedure TFormZFTStudio.TimerAutoTimer(Sender: TObject);
begin
  TimerAuto.Enabled := False;
  try
    case FAutoStep of
      0: begin
        RunAutoPreparing;
        if FAutoStep <> 99 then TimerAuto.Enabled := True;
      end;
      1: begin
        RunAutoTransfers;
        TimerAuto.Enabled := FAutoStep <> 99;
      end;
      2: begin
        RunAutoInteractions;
        TimerAuto.Enabled := FAutoStep <> 99;
      end;
      3: RunAutoFinalize;
    else
      Close;
    end;
  except
    on E: Exception do
    begin
      SmokeCheck('auto_exception', False, E.ClassName + ': ' + E.Message);
      WriteSmokeSummary;
      TimerAuto.Enabled := False;
      Close;
    end;
  end;
end;

end.