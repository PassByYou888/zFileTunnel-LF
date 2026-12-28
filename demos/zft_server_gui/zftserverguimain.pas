unit ZftServerGuiMain;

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

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, IniFiles, DateUtils, Forms, Controls, Graphics, Dialogs, StdCtrls,
  ExtCtrls, Clipbrd, LCLType, Types, Process, ZFTStudio.Theme, ZFTStudioUiKit
  {$IFDEF MSWINDOWS}, Windows, ShellApi{$ENDIF};

const
  C_ZFT_SERVER_GUI_VERSION = '5.2.3';

type
  TFormZFTServer = class(TForm)
    PnlRail: TZCardPanel;
    BrandTile: TZCardPanel;
    LblBrandMark: TLabel;
    LblRailGroup: TLabel;
    BtnRailService: TZRailButton;
    BtnRailWeb: TZRailButton;
    BtnRailFolder: TZRailButton;
    BtnTheme: TZRailButton;
    LblRailVer: TLabel;
    PnlStatus: TPanel;
    LblStatus: TLabel;
    LblStatusRight: TLabel;
    PnlBody: TPanel;
    TopBar: TZCardPanel;
    LblTitle: TLabel;
    LblSub: TLabel;
    BadgePill: TZCardPanel;
    LblBadge: TLabel;
    PnlContent: TPanel;
    CardStart: TZCardPanel;
    LblStartTitle: TLabel;
    LblRoot: TLabel;
    HostRoot: TZCardPanel;
    EdtRoot: TEdit;
    BtnBrowse: TZFlatButton;
    LblPwd: TLabel;
    HostPwd: TZCardPanel;
    EdtPassword: TEdit;
    BtnGen: TZFlatButton;
    LblPort: TLabel;
    HostPort: TZCardPanel;
    EdtPort: TEdit;
    LblWebPort: TLabel;
    HostWebPort: TZCardPanel;
    EdtWebPort: TEdit;
    ChkReadOnly: TZToggleSwitch;
    ChkOpenBrowser: TZToggleSwitch;
    CardStatus: TZCardPanel;
    LblStateTitle: TLabel;
    LblStateBig: TLabel;
    LblDetails: TLabel;
    BtnCopy: TZFlatButton;
    BtnOpenWeb: TZFlatButton;
    BtnStop: TZFlatButton;
    BtnStart: TZFlatButton;
    CardLog: TZCardPanel;
    LblLogTitle: TLabel;
    MemoLog: TMemo;
    TimerPoll: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure BtnThemeClick(Sender: TObject);
    procedure BtnBrowseClick(Sender: TObject);
    procedure BtnGenClick(Sender: TObject);
    procedure BtnStartClick(Sender: TObject);
    procedure BtnStopClick(Sender: TObject);
    procedure BtnOpenWebClick(Sender: TObject);
    procedure BtnCopyClick(Sender: TObject);
    procedure BtnRailWebClick(Sender: TObject);
    procedure BtnRailFolderClick(Sender: TObject);
    procedure BtnRailServiceClick(Sender: TObject);
    procedure TimerPollTimer(Sender: TObject);
  private
    FProc: TProcess;
    FLight: Boolean;
    FServerRunning: Boolean;
    FStarting: Boolean;
    FStartTick: QWord;
    FOutBuf: string;
    FConfigFile: string;
    FServerExe: string;
    FAutoMode: Boolean;
    FAutoStep: Integer;
    FAutoTick: QWord;
    FShotPath: string;
    FActualRoot: string;
    function EffectiveRoot: string;
    function DisplayRoot: string;
    function SanitizeLogText(const S: string): string;
    procedure ApplyTheme;
    procedure UpdateUIState;
    procedure AppendLog(const AText: string);
    procedure PollOutput;
    procedure LoadPrefs;
    procedure SavePrefs;
    procedure EnsureWelcome;
    function WebURL: string;
    function ListenPort: Integer;
    function WebPort: Integer;
    function ConnectionSummary: string;
    function FindServerExe: string;
    procedure StopServer;
    procedure OpenURL(const AURL: string);
    procedure OpenFolder(const APath: string);
    procedure CaptureClient(const APath: string);
    procedure SetStateText(const AText: string; AKind: Integer);
  public
  end;

var
  FormZFTServer: TFormZFTServer;

implementation

{$R *.lfm}

function MakePassword: string;
const
  Alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
var
  I: Integer;
begin
  Result := 'ZFT-';
  for I := 1 to 8 do
    Result := Result + Alphabet[Random(Length(Alphabet)) + 1];
end;

function TFormZFTServer.EffectiveRoot: string;
begin
  if FActualRoot <> '' then Result := FActualRoot
  else Result := Trim(EdtRoot.Text);
end;

function TFormZFTServer.DisplayRoot: string;
begin
  if FActualRoot <> '' then Result := '~\zFileTunnelShare'
  else Result := Trim(EdtRoot.Text);
end;

function TFormZFTServer.SanitizeLogText(const S: string): string;
var
  Profile, InstallDir, RootA, RootB: string;
begin
  Result := S;
  if FActualRoot <> '' then
  begin
    RootA := IncludeTrailingPathDelimiter(FActualRoot);
    RootB := ExcludeTrailingPathDelimiter(FActualRoot);
    Result := StringReplace(Result, RootA, '~\zFileTunnelShare\', [rfReplaceAll, rfIgnoreCase]);
    Result := StringReplace(Result, RootB, '~\zFileTunnelShare', [rfReplaceAll, rfIgnoreCase]);
  end;
  Profile := Trim(SysUtils.GetEnvironmentVariable('USERPROFILE'));
  if Profile = '' then Profile := Trim(SysUtils.GetEnvironmentVariable('HOME'));
  if Profile <> '' then
    Result := StringReplace(Result, Profile, '~', [rfReplaceAll, rfIgnoreCase]);
  if FServerExe <> '' then
  begin
    InstallDir := ExcludeTrailingPathDelimiter(ExtractFileDir(FServerExe));
    if InstallDir <> '' then
      Result := StringReplace(Result, InstallDir, '<安装目录>', [rfReplaceAll, rfIgnoreCase]);
  end;
end;

procedure TFormZFTServer.FormCreate(Sender: TObject);
var
  Base: string;
  I: Integer;
begin
  Randomize;
  FProc := nil;
  FServerRunning := False;
  FStarting := False;
  FOutBuf := '';
  FLight := True;
  FAutoMode := False;
  FAutoStep := 0;
  FAutoTick := 0;
  FShotPath := '';
  FActualRoot := '';
  FConfigFile := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'server_gui.ini';
  Base := Trim(SysUtils.GetEnvironmentVariable('USERPROFILE'));
  if Base = '' then Base := Trim(SysUtils.GetEnvironmentVariable('HOME'));
  if Base = '' then Base := GetCurrentDir;
  EdtRoot.Text := IncludeTrailingPathDelimiter(Base) + 'zFileTunnelShare';
  EdtPassword.Text := MakePassword;
  EdtPort.Text := '9897';
  EdtWebPort.Text := '9898';
  ChkReadOnly.Checked := False;
  ChkOpenBrowser.Checked := True;
  LoadPrefs;
  FLight := True;
  begin
    for I := 1 to ParamCount do
    begin
      if ParamStr(I) = '--auto' then FAutoMode := True
      else if Copy(ParamStr(I), 1, 7) = '--shot=' then
      begin
        FShotPath := Copy(ParamStr(I), 8, MaxInt);
        FAutoMode := True;
      end;
    end;
  end;
  if FAutoMode then
  begin
    FLight := True;
    ChkOpenBrowser.Checked := False;
    EdtPort.Text := '19997';
    EdtWebPort.Text := '19998';
    // Screenshot/smoke demo: keep the real working root in Temp, show a
    // privacy-safe friendly path in the UI and sanitized logs.
    FActualRoot := IncludeTrailingPathDelimiter(SysUtils.GetEnvironmentVariable('TEMP')) + 'zft_server_gui_smoke_share';
    if FActualRoot = '' then FActualRoot := IncludeTrailingPathDelimiter(GetCurrentDir) + 'zft_server_gui_smoke_share';
    EdtRoot.Text := '~\zFileTunnelShare';
  end;
  if Trim(EdtPassword.Text) = '' then EdtPassword.Text := MakePassword;
  FServerExe := FindServerExe;
  Caption := 'zFileTunnel 服务端控制台 ' + C_ZFT_SERVER_GUI_VERSION;
  LblBadge.Caption := 'ZFT ' + C_ZFT_SERVER_GUI_VERSION;
  LblRailVer.Caption := 'v' + C_ZFT_SERVER_GUI_VERSION;
  MemoLog.Font.Name := PickUIFont;
  TimerPoll.Enabled := False;
  TimerPoll.Interval := 250;
  if FAutoMode then
  begin
    FAutoStep := 0;
    FAutoTick := GetTickCount64;
    TimerPoll.Enabled := True;
  end;
  ApplyTheme;
  UpdateUIState;
  AppendLog('zFileTunnel 服务端控制台 ' + C_ZFT_SERVER_GUI_VERSION + ' 已就绪。' + LineEnding);
  AppendLog('步骤：1) 选择共享文件夹  2) 确认口令  3) 点击「启动服务」。' + LineEnding);
  AppendLog('启动后把 Web 控制台地址和口令发给对方，对方用浏览器或 zft_studio 客户端连接即可。' + LineEnding);
  if not FileExists(FServerExe) then
    AppendLog('警告：未找到同目录的 zft_server.exe，请使用完整安装包安装。' + LineEnding);
end;

procedure TFormZFTServer.FormShow(Sender: TObject);
begin
  if FAutoMode then
  begin
    FAutoStep := 0;
    FAutoTick := GetTickCount64;
    TimerPoll.Enabled := True;
  end;
end;

procedure TFormZFTServer.CaptureClient(const APath: string);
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
  if (APath = '') or (not HandleAllocated) then Exit;
  OutDir := ExtractFileDir(ExpandFileName(APath));
  if (OutDir <> '') and not DirectoryExists(OutDir) then ForceDirectories(OutDir);
  {$IFDEF MSWINDOWS}
  Windows.SetWindowPos(Handle, HWND_TOPMOST, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  Windows.SetForegroundWindow(Handle);
  Sleep(120);
  Application.ProcessMessages;
  if not Windows.GetClientRect(Handle, R) then Exit;
  if not Windows.GetWindowRect(Handle, WR) then Exit;
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  WW := WR.Right - WR.Left;
  WH := WR.Bottom - WR.Top;
  if (W <= 0) or (H <= 0) or (WW <= 0) or (WH <= 0) then Exit;
  P.X := 0;
  P.Y := 0;
  Windows.ClientToScreen(Handle, P);
  OffX := P.X - WR.Left;
  OffY := P.Y - WR.Top;
  FullBmp := Graphics.TBitmap.Create;
  try
    FullBmp.SetSize(WW, WH);
    FullBmp.Canvas.Brush.Color := Self.Color;
    FullBmp.Canvas.FillRect(Types.Rect(0, 0, WW, WH));
    Self.PaintTo(FullBmp.Canvas, 0, 0);
    Bmp := Graphics.TBitmap.Create;
    try
      Bmp.SetSize(W, H);
      Bmp.Canvas.CopyRect(Types.Rect(0, 0, W, H), FullBmp.Canvas,
        Types.Rect(OffX, OffY, OffX + W, OffY + H));
      Png := TPortableNetworkGraphic.Create;
      try
        Png.Assign(Bmp);
        Png.SaveToFile(APath);
      finally
        Png.Free;
      end;
    finally
      Bmp.Free;
    end;
  finally
    FullBmp.Free;
  end;
  {$ENDIF}
end;

procedure TFormZFTServer.FormDestroy(Sender: TObject);
begin
  StopServer;
end;

procedure TFormZFTServer.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := True;
  StopServer;
  SavePrefs;
end;

function TFormZFTServer.FindServerExe: string;
var
  Dir: string;
  I: Integer;
begin
  Result := '';
  Dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  for I := 0 to 3 do
  begin
    if FileExists(Dir + 'zft_server.exe') then
      Exit(Dir + 'zft_server.exe');
    Dir := ExcludeTrailingPathDelimiter(ExtractFileDir(ExcludeTrailingPathDelimiter(Dir)));
    if Dir = '' then Break;
    Dir := IncludeTrailingPathDelimiter(Dir);
  end;
end;

procedure TFormZFTServer.LoadPrefs;
var
  Ini: TIniFile;
begin
  if not FileExists(FConfigFile) then Exit;
  try
    Ini := TIniFile.Create(FConfigFile);
    try
      EdtRoot.Text := Ini.ReadString('server', 'root', EdtRoot.Text);
      EdtPort.Text := IntToStr(Ini.ReadInteger('server', 'port', 9897));
      EdtWebPort.Text := IntToStr(Ini.ReadInteger('server', 'web_port', 9898));
      ChkReadOnly.Checked := Ini.ReadBool('server', 'readonly', False);
      ChkOpenBrowser.Checked := Ini.ReadBool('server', 'open_browser', True);
      FLight := Ini.ReadBool('ui', 'light', True);
    finally
      Ini.Free;
    end;
  except
    // prefs are best effort
  end;
end;

procedure TFormZFTServer.SavePrefs;
var
  Ini: TIniFile;
begin
  try
    ForceDirectories(ExtractFileDir(FConfigFile));
    Ini := TIniFile.Create(FConfigFile);
    try
      Ini.WriteString('server', 'root', EdtRoot.Text);
      Ini.WriteInteger('server', 'port', StrToIntDef(Trim(EdtPort.Text), 9897));
      Ini.WriteInteger('server', 'web_port', StrToIntDef(Trim(EdtWebPort.Text), 9898));
      Ini.WriteBool('server', 'readonly', ChkReadOnly.Checked);
      Ini.WriteBool('server', 'open_browser', ChkOpenBrowser.Checked);
      Ini.WriteBool('ui', 'light', FLight);
    finally
      Ini.Free;
    end;
  except
    // prefs are best effort
  end;
end;

function TFormZFTServer.ListenPort: Integer;
begin
  Result := StrToIntDef(Trim(EdtPort.Text), 9897);
end;

function TFormZFTServer.WebPort: Integer;
begin
  Result := StrToIntDef(Trim(EdtWebPort.Text), 9898);
end;

function TFormZFTServer.WebURL: string;
begin
  Result := 'http://127.0.0.1:' + IntToStr(WebPort) + '/';
end;

function TFormZFTServer.ConnectionSummary: string;
begin
  Result :=
    '服务地址：127.0.0.1:' + IntToStr(ListenPort) + '  ·  用户名任意  ·  口令：' + Trim(EdtPassword.Text) + LineEnding +
    'Web 控制台：' + WebURL + LineEnding +
    '共享文件夹：' + DisplayRoot() + LineEnding +
    '局域网设备访问时，请把 127.0.0.1 换成这台电脑的局域网 IP。';
end;

procedure TFormZFTServer.SetStateText(const AText: string; AKind: Integer);
begin
  LblStateBig.Tag := AKind;
  LblStateBig.Caption := AText;
  case AKind of
    106: LblStateBig.Font.Color := GZFTPalette.Success;
    105: LblStateBig.Font.Color := GZFTPalette.Danger;
    102: LblStateBig.Font.Color := GZFTPalette.Accent;
  else
    LblStateBig.Font.Color := GZFTPalette.Muted;
  end;
end;

procedure TFormZFTServer.UpdateUIState;
var
  Running, Editing: Boolean;
begin
  Running := FServerRunning or FStarting;
  Editing := not Running;
  EdtRoot.Enabled := Editing;
  BtnBrowse.Enabled := Editing;
  EdtPassword.Enabled := Editing;
  BtnGen.Enabled := Editing;
  EdtPort.Enabled := Editing;
  EdtWebPort.Enabled := Editing;
  ChkReadOnly.Enabled := Editing;
  ChkOpenBrowser.Enabled := Editing;
  BtnStart.Enabled := Editing;
  BtnStop.Enabled := Running;
  BtnOpenWeb.Enabled := FServerRunning;
  BtnCopy.Enabled := Running;
  if FStarting then
    SetStateText('● 正在启动服务...', 102)
  else if FServerRunning then
    SetStateText('● 服务运行中', 106)
  else
    SetStateText('● 未启动', 101);
  LblDetails.Caption := ConnectionSummary;
  LblStatus.Caption := LblStateBig.Caption + ' · Web 控制台：' + WebURL + ' · 共享文件夹：' + DisplayRoot();
  if FServerRunning then
    LblStatusRight.Caption := '服务运行中 · 127.0.0.1:' + IntToStr(ListenPort)
  else
    LblStatusRight.Caption := '未启动 · Z-Studio 2.15 Flux Workbench';
end;

procedure TFormZFTServer.ApplyTheme;
var
  I: Integer;
  C: TControl;
begin
  SetZFTTheme(FLight);
  Self.Color := GZFTPalette.Bg;
  for I := 0 to ComponentCount - 1 do
  begin
    if not (Components[I] is TControl) then Continue;
    C := TControl(Components[I]);
    if C is TLabel then
    begin
      TLabel(C).Transparent := True;
      case TLabel(C).Tag of
        100: TLabel(C).Font.Color := GZFTPalette.Text;
        101: TLabel(C).Font.Color := GZFTPalette.Muted;
        102: TLabel(C).Font.Color := GZFTPalette.Accent;
        103: TLabel(C).Font.Color := GZFTPalette.TextSoft;
        104: TLabel(C).Font.Color := GZFTPalette.StatusText;
        105: TLabel(C).Font.Color := GZFTPalette.Danger;
        106: TLabel(C).Font.Color := GZFTPalette.Success;
      else
        TLabel(C).Font.Color := GZFTPalette.TextSoft;
      end;
    end
    else if (C is TEdit) then
    begin
      TEdit(C).Color := GZFTPalette.SurfaceAlt;
      TEdit(C).Font.Color := GZFTPalette.Text;
    end
    else if (C is TMemo) then
    begin
      TMemo(C).Color := GZFTPalette.Surface;
      TMemo(C).Font.Color := GZFTPalette.TextSoft;
      { Native EDIT scrollbars stay light in dark mode and cut a bright
        stripe through the dark card; wheel/keyboard scrolling still works
        without the bar. }
      if FLight then TMemo(C).ScrollBars := ssVertical
      else TMemo(C).ScrollBars := ssNone;
    end
    else if (C is TPanel) and (not (C is TZCardPanel)) then
    begin
      TPanel(C).BevelOuter := bvNone;
      if TPanel(C).Tag = 107 then TPanel(C).Color := GZFTPalette.Border
      else TPanel(C).Color := GZFTPalette.Bg;
    end;
  end;

  PnlBody.Color := GZFTPalette.Bg;
  PnlContent.Color := GZFTPalette.Bg;
  PnlStatus.Color := GZFTPalette.Surface;
  PnlRail.FillColor := GZFTPalette.Surface;
  PnlRail.Color := GZFTPalette.Surface;
  TopBar.FillColor := GZFTPalette.Surface;
  TopBar.Color := GZFTPalette.Surface;
  BrandTile.Gradient := True;
  BrandTile.FillColor := GZFTPalette.Accent;
  BrandTile.Color := GZFTPalette.Surface;
  LblBrandMark.Font.Color := GZFTPalette.OnAccent;
  BadgePill.FillColor := GZFTPalette.AccentSoft;
  BadgePill.Color := GZFTPalette.Surface;
  BadgePill.ShowBorder := False;
  BadgePill.Radius := 16;
  CardStart.Radius := 16;
  CardStatus.Radius := 16;
  CardLog.Radius := 16;
  CardStart.Color := GZFTPalette.Bg;
  CardStatus.Color := GZFTPalette.Bg;
  CardLog.Color := GZFTPalette.Bg;
  ChkReadOnly.Color := GZFTPalette.Surface;
  ChkOpenBrowser.Color := GZFTPalette.Surface;
  HostRoot.ShowBorder := True;
  HostPwd.ShowBorder := True;
  HostPort.ShowBorder := True;
  HostWebPort.ShowBorder := True;
  HostRoot.FillColor := GZFTPalette.SurfaceAlt;
  HostPwd.FillColor := GZFTPalette.SurfaceAlt;
  HostPort.FillColor := GZFTPalette.SurfaceAlt;
  HostWebPort.FillColor := GZFTPalette.SurfaceAlt;
  HostRoot.Color := GZFTPalette.Surface;
  HostPwd.Color := GZFTPalette.Surface;
  HostPort.Color := GZFTPalette.Surface;
  HostWebPort.Color := GZFTPalette.Surface;
  HostRoot.Invalidate;
  HostPwd.Invalidate;
  HostPort.Invalidate;
  HostWebPort.Invalidate;
  LblStateBig.Font.Color := GZFTPalette.Muted;
  BtnRailService.Active := True;
  BrandTile.Invalidate;
  BadgePill.Invalidate;
  PnlRail.Invalidate;
  TopBar.Invalidate;
  UpdateUIState;
  ZInvalidateTree(Self);
  Invalidate;
end;

procedure TFormZFTServer.BtnThemeClick(Sender: TObject);
begin
  FLight := not FLight;
  ApplyTheme;
end;

procedure TFormZFTServer.BtnBrowseClick(Sender: TObject);
var
  Dlg: TSelectDirectoryDialog;
begin
  Dlg := TSelectDirectoryDialog.Create(Self);
  try
    Dlg.Title := '选择要共享给客户端的文件夹';
    if (FActualRoot = '') and DirectoryExists(Trim(EdtRoot.Text)) then
      Dlg.InitialDir := Trim(EdtRoot.Text);
    if Dlg.Execute then
    begin
      EdtRoot.Text := Dlg.FileName;
      UpdateUIState;
      SavePrefs;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TFormZFTServer.BtnGenClick(Sender: TObject);
begin
  EdtPassword.Text := MakePassword;
  UpdateUIState;
  AppendLog('已生成新的随机口令：' + EdtPassword.Text);
end;

procedure TFormZFTServer.EnsureWelcome;
var
  FS: TFileStream;
  Txt: UTF8String;
  Dir, P: string;
begin
  Dir := IncludeTrailingPathDelimiter(EffectiveRoot);
  ForceDirectories(ExcludeTrailingPathDelimiter(Dir));
  P := Dir + '欢迎使用.txt';
  if not FileExists(P) then
  try
    Txt := '欢迎使用 zFileTunnel 加密文件隧道！' + #13#10 +
      '这是服务端共享文件夹，把需要传输的文件放到这里，客户端即可看到并下载。' + #13#10;
    FS := TFileStream.Create(P, fmCreate);
    try
      if Length(Txt) > 0 then FS.WriteBuffer(Txt[1], Length(Txt));
    finally
      FS.Free;
    end;
  except
    // best effort
  end;
end;

procedure TFormZFTServer.BtnStartClick(Sender: TObject);
var
  Root: string;
  LP, WP: Integer;
begin
  if FServerRunning or FStarting then Exit;
  Root := Trim(EffectiveRoot);
  if Root = '' then
  begin
    MessageDlg('请先选择要共享的文件夹。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if Length(Trim(EdtPassword.Text)) < 4 then
  begin
    MessageDlg('访问口令至少需要 4 个字符。', mtWarning, [mbOK], 0);
    Exit;
  end;
  LP := ListenPort;
  WP := WebPort;
  if (LP < 1024) or (LP > 65535) then
  begin
    MessageDlg('服务端口必须是 1024～65535 之间的数字（默认 9897）。', mtWarning, [mbOK], 0);
    EdtPort.SetFocus;
    Exit;
  end;
  if (WP < 1024) or (WP > 65535) or (WP = LP) then
  begin
    MessageDlg('Web 控制台端口必须是 1024～65535 且不能与服务端口相同（默认 9898）。', mtWarning, [mbOK], 0);
    EdtWebPort.SetFocus;
    Exit;
  end;
  if not FileExists(FServerExe) then
    FServerExe := FindServerExe;
  if not FileExists(FServerExe) then
  begin
    MessageDlg('未找到 zft_server.exe，请使用完整安装包重新安装（安装目录应同时包含 zft_server_gui.exe 与 zft_server.exe）。', mtError, [mbOK], 0);
    Exit;
  end;
  try
    EnsureWelcome;
    FOutBuf := '';
    FProc := TProcess.Create(nil);
    FProc.Executable := FServerExe;
    FProc.Parameters.Add('--root=' + ExcludeTrailingPathDelimiter(Root));
    FProc.Parameters.Add('--password=' + Trim(EdtPassword.Text));
    FProc.Parameters.Add('--listen=0.0.0.0:' + IntToStr(LP));
    FProc.Parameters.Add('--web=0.0.0.0:' + IntToStr(WP));
    FProc.Parameters.Add('--label=zFileTunnel');
    FProc.Parameters.Add('--no-browser');
    FProc.Parameters.Add('--no-pause');
    if ChkReadOnly.Checked then FProc.Parameters.Add('--readonly');
    FProc.Options := [poUsePipes, poStderrToOutPut];
    {$IFDEF MSWINDOWS}
    FProc.Options := FProc.Options + [poNoConsole];
    {$ENDIF}
    FProc.Execute;
    FStarting := True;
    FServerRunning := False;
    FStartTick := GetTickCount64;
    TimerPoll.Enabled := True;
    AppendLog('正在启动服务：' + ExtractFileName(FServerExe) + ' --listen=0.0.0.0:' + IntToStr(LP) + ' --web=0.0.0.0:' + IntToStr(WP) + LineEnding);
    UpdateUIState;
  except
    on E: Exception do
    begin
      FreeAndNil(FProc);
      FStarting := False;
      FServerRunning := False;
      AppendLog('启动失败：' + E.Message);
      SetStateText('● 启动失败', 105);
      UpdateUIState;
      MessageDlg('启动服务失败：' + E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TFormZFTServer.AppendLog(const AText: string);
var
  S: string;
  P: Integer;
begin
  S := AText;
  // normalize line endings; add to memo in one update
  S := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  FOutBuf := FOutBuf + S;
  while True do
  begin
    P := Pos(#10, FOutBuf);
    if P <= 0 then Break;
    S := Copy(FOutBuf, 1, P - 1);
    Delete(FOutBuf, 1, P);
    if (S <> '') and (S[Length(S)] = #13) then SetLength(S, Length(S) - 1);
    S := SanitizeLogText(S);
    MemoLog.Lines.Add(S);
  end;
  if Pos('已启动', AText) > 0 then FOutBuf := '';
  if MemoLog.Lines.Count > 1000 then
  begin
    while MemoLog.Lines.Count > 850 do MemoLog.Lines.Delete(0);
  end;
  MemoLog.SelStart := Length(MemoLog.Text);
  MemoLog.SelLength := 0;
end;

procedure TFormZFTServer.PollOutput;
var
  Buf: array[0..2047] of Byte;
  N: LongInt;
  S: string;
begin
  if FProc = nil then Exit;
  try
    while (FProc.Output <> nil) and (FProc.Output.NumBytesAvailable > 0) do
    begin
      N := FProc.Output.Read(Buf, SizeOf(Buf));
      if N <= 0 then Break;
      SetLength(S, N);
      Move(Buf[0], S[1], N);
      AppendLog(S);
    end;
  except
    // pipe may close while the process stop is in progress
  end;
end;

procedure TFormZFTServer.StopServer;
var
  I: Integer;
begin
  TimerPoll.Enabled := False;
  if FProc <> nil then
  begin
    try
      PollOutput;
      if FProc.Running then
      begin
        FProc.Terminate(0);
        for I := 1 to 40 do
        begin
          if not FProc.Running then Break;
          Sleep(50);
          Application.ProcessMessages;
        end;
      end;
    except
      // best effort
    end;
    FreeAndNil(FProc);
  end;
  if FServerRunning or FStarting then
    AppendLog('服务已停止。' + LineEnding);
  FServerRunning := False;
  FStarting := False;
  if LblStateBig <> nil then UpdateUIState;
end;

procedure TFormZFTServer.BtnStopClick(Sender: TObject);
begin
  StopServer;
  SavePrefs;
end;

procedure TFormZFTServer.OpenURL(const AURL: string);
begin
  {$IFDEF MSWINDOWS}
  ShellExecuteW(Self.Handle, 'open', PWideChar(UTF8Decode(AURL)), nil, nil, SW_SHOWNORMAL);
  {$ENDIF}
end;

procedure TFormZFTServer.OpenFolder(const APath: string);
begin
  {$IFDEF MSWINDOWS}
  ShellExecuteW(Self.Handle, 'open', PWideChar(UTF8Decode(APath)), nil, nil, SW_SHOWNORMAL);
  {$ENDIF}
end;

procedure TFormZFTServer.BtnOpenWebClick(Sender: TObject);
begin
  if not FServerRunning then
  begin
    MessageDlg('服务尚未启动，请先点击「启动服务」。', mtInformation, [mbOK], 0);
    Exit;
  end;
  OpenURL(WebURL);
end;

procedure TFormZFTServer.BtnCopyClick(Sender: TObject);
begin
  if not FServerRunning then
  begin
    MessageDlg('服务尚未启动，没有可复制的连接信息。', mtInformation, [mbOK], 0);
    Exit;
  end;
  Clipboard.AsText := ConnectionSummary;
  LblStatus.Caption := '已复制连接信息到剪贴板。';
end;

procedure TFormZFTServer.BtnRailWebClick(Sender: TObject);
begin
  BtnOpenWebClick(Sender);
end;

procedure TFormZFTServer.BtnRailFolderClick(Sender: TObject);
begin
  if EffectiveRoot = '' then Exit;
  try
    ForceDirectories(ExcludeTrailingPathDelimiter(EffectiveRoot));
  except
  end;
  OpenFolder(EffectiveRoot);
end;

procedure TFormZFTServer.BtnRailServiceClick(Sender: TObject);
begin
  BtnRailService.Active := True;
end;

procedure TFormZFTServer.TimerPollTimer(Sender: TObject);
begin
  try
    if FAutoMode then
    begin
      if (FAutoStep = 0) and (GetTickCount64 - FAutoTick >= 500) then
      begin
        ChkOpenBrowser.Checked := False;
        BtnStartClick(nil);
        FAutoStep := 1;
        FAutoTick := GetTickCount64;
        Exit;
      end;
      if FAutoStep = 0 then Exit;
      if (FAutoStep = 1) and FServerRunning and (GetTickCount64 - FAutoTick >= 2500) then
      begin
        FAutoStep := 2;
        TimerPoll.Enabled := False;
        MemoLog.Lines.Add('SMOKE_OK pass=1 fail=0');
        MemoLog.SelStart := Length(MemoLog.Text);
        Application.ProcessMessages;
        CaptureClient(FShotPath);
        StopServer;
        Close;
        Exit;
      end;
      if (FAutoStep = 1) and (GetTickCount64 - FAutoTick > 9000) then
      begin
        FAutoStep := 2;
        TimerPoll.Enabled := False;
        MemoLog.Lines.Add('SMOKE_FAIL timeout waiting for server');
        Application.ProcessMessages;
        CaptureClient(FShotPath);
        StopServer;
        Close;
        Exit;
      end;
    end;
    PollOutput;
    if FProc = nil then
    begin
      TimerPoll.Enabled := False;
      Exit;
    end;
    if FStarting and (not FProc.Running) then
    begin
      // process exited early - collect the remaining output and report failure
      PollOutput;
      FStarting := False;
      FServerRunning := False;
      FreeAndNil(FProc);
      TimerPoll.Enabled := False;
      SetStateText('● 启动失败', 105);
      AppendLog('服务进程意外退出，请检查端口 ' + IntToStr(ListenPort) + ' / ' + IntToStr(WebPort) + ' 是否被占用。' + LineEnding);
      UpdateUIState;
      MessageDlg('服务未能启动，可能是端口被占用或共享文件夹不可写。' + LineEnding +
        '请查看下方日志，修改端口或文件夹后重试。', mtError, [mbOK], 0);
      Exit;
    end;
    if FStarting and FProc.Running and (GetTickCount64 - FStartTick >= 900) then
    begin
      FStarting := False;
      FServerRunning := True;
      SetStateText('● 服务运行中', 106);
      AppendLog('服务已就绪：Web 控制台 ' + WebURL + LineEnding);
      UpdateUIState;
      SavePrefs;
      if ChkOpenBrowser.Checked then OpenURL(WebURL);
    end
    else if FServerRunning and (not FProc.Running) then
    begin
      PollOutput;
      FServerRunning := False;
      FreeAndNil(FProc);
      TimerPoll.Enabled := False;
      SetStateText('● 服务已停止', 101);
      AppendLog('服务进程已退出。' + LineEnding);
      UpdateUIState;
    end;
  except
    on E: Exception do
      AppendLog('轮询异常：' + E.Message + LineEnding);
  end;
end;

end.
