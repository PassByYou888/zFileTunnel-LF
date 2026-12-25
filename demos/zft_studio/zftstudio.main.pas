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

// zFileTunnel-LF LCL GUI demo.
// The form is declared in zftstudio.main.lfm; this unit only wires events,
// state, local/remote file lists and the LingoFuse file service.
//
// CLI switches for smoke / screenshots:
//   --smoke              run the built-in end-to-end demo, write --log, exit
//   --auto               run the built-in end-to-end demo and stay open
//   --theme=light|dark   initial theme override
//   --shot=<path.png>    save a client-area PNG after the demo
//   --log=<path>         smoke log path (default: next to the exe)

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  ComCtrls, DateUtils,
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  Z.Core, Z.FileTunnel.Crypto, Z.FileTunnel.Protocol,
  Z.FileTunnel.LingoFuse, Z.FileTunnel.Client,
  ZFTStudio.Theme;

type
  TFormZFTStudio = class;

  TGuiProgressSink = class(TFTProgressSink)
  public
    Form: TFormZFTStudio;
    procedure Report(Done, Total: Int64; const Stage: string); override;
  end;

  TFormZFTStudio = class(TForm)
    PnlHeader: TPanel;
    LblBrand: TLabel;
    LblSubtitle: TLabel;
    LblFlow: TLabel;
    BtnTheme: TButton;
    PnlConnect: TPanel;
    LblConnectTitle: TLabel;
    LblConnState: TLabel;
    LblEndpointCaption: TLabel;
    EdtEndpoint: TEdit;
    LblAppCaption: TLabel;
    EdtApp: TEdit;
    LblUserCaption: TLabel;
    EdtUser: TEdit;
    LblPwdCaption: TLabel;
    EdtPassword: TEdit;
    BtnConnect: TButton;
    BtnDisconnect: TButton;
    BtnDemoServer: TButton;
    LblConnHint: TLabel;
    PnlLists: TPanel;
    PnlLocal: TPanel;
    LblLocalTitle: TLabel;
    EdtLocalPath: TEdit;
    BtnLocalUp: TButton;
    BtnLocalRefresh: TButton;
    LblLocalCols: TLabel;
    LstLocal: TListBox;
    BtnUpload: TButton;
    LblLocalHint: TLabel;
    PnlGap: TPanel;
    PnlRemote: TPanel;
    LblRemoteTitle: TLabel;
    EdtRemotePath: TEdit;
    BtnRemoteUp: TButton;
    BtnRemoteRefresh: TButton;
    LblRemoteCols: TLabel;
    LstRemote: TListBox;
    BtnDownload: TButton;
    LblRemoteHint: TLabel;
    PnlStatus: TPanel;
    LblStatus: TLabel;
    LblStatusRight: TLabel;
    PnlTransfer: TPanel;
    LblTransferTitle: TLabel;
    LblProgress: TLabel;
    PrgTransfer: TProgressBar;
    MemoLog: TMemo;
    TimerAuto: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure BtnThemeClick(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnDisconnectClick(Sender: TObject);
    procedure BtnDemoServerClick(Sender: TObject);
    procedure BtnLocalUpClick(Sender: TObject);
    procedure BtnLocalRefreshClick(Sender: TObject);
    procedure LstLocalDblClick(Sender: TObject);
    procedure BtnUploadClick(Sender: TObject);
    procedure BtnRemoteUpClick(Sender: TObject);
    procedure BtnRemoteRefreshClick(Sender: TObject);
    procedure LstRemoteDblClick(Sender: TObject);
    procedure BtnDownloadClick(Sender: TObject);
    procedure TimerAutoTimer(Sender: TObject);
  private
    FLFServer: TFTLFServer;
    FClient: TFTClient;
    FLight: Boolean;
    FLocalDir, FRemoteDir: string;
    FLocalNames: TStringList;
    FRemoteEntries: TFTEntries;
    FProgressSink: TGuiProgressSink;
    FTransferBusy: Boolean;
    FSmokeMode, FAutoMode, FLogPathSet: Boolean;
    FShotPath, FLogPath, FBaseDir: string;
    FAutoStep: Integer;
    FSmokePass, FSmokeFail: Integer;
    FSmokeLines: TStringList;
    function CombineRemote(const AName: string): string;
    function JoinLocal(const AName: string): string;
    function CurrentDemoBase: string;
    function EnsureDemoServer: Boolean;
    procedure ApplyTheme;
    procedure Tone(ALabel: TLabel; AColor: TColor);
    procedure StyleInput(AEdit: TEdit);
    procedure Log(const Line: string);
    procedure SetStatus(const AText: string; AColor: TColor);
    procedure UpdateClientUI;
    function DoConnect: Boolean;
    procedure DoDisconnect;
    procedure RefreshLocal;
    procedure RefreshRemote;
    procedure DoUpload(const LocalPath, RemotePath: string);
    procedure DoDownload(const RemotePath, LocalPath: string);
    procedure SeedDemoFiles;
    procedure PrepareAutoDemo;
    procedure RunAutoTransfer;
    procedure FinalizeAuto;
    procedure SmokeRec(const AName: string; Cond: Boolean; const Detail: string);
    procedure CaptureClient(const APath: string);
  public
    procedure UpdateTransferProgress(Done, Total: Int64; const Stage: string);
  end;

var
  FormZFTStudio: TFormZFTStudio;

implementation

{$R *.lfm}

function LocalFileSize(const Path: string): Int64;
var
  FS: TFileStream;
begin
  Result := 0;
  if not FileExists(Path) then Exit;
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    Result := FS.Size;
  finally
    FS.Free;
  end;
end;

function FormatSize(AValue: Int64): string;
begin
  if AValue >= 1024 * 1024 then
    Result := Format('%.2f MiB', [AValue / (1024.0 * 1024.0)])
  else if AValue >= 1024 then
    Result := Format('%.1f KiB', [AValue / 1024.0])
  else
    Result := IntToStr(AValue) + ' B';
end;

procedure WriteTextFile(const Path, Text: string);
var
  SL: TStringList;
begin
  ForceDirectories(ExtractFileDir(Path));
  SL := TStringList.Create;
  try
    SL.WriteBOM := False;
    SL.Text := Text;
    SL.SaveToFile(Path);
  finally
    SL.Free;
  end;
end;

procedure WriteDemoBinary(const Path: string; Size, Seed: Integer);
var
  I: Integer;
  B: TBytes;
  FS: TFileStream;
begin
  ForceDirectories(ExtractFileDir(Path));
  SetLength(B, Size);
  for I := 0 to Size - 1 do
    B[I] := Byte((I * 31 + Seed * 17 + (I shr 8)) and $FF);
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Size > 0 then
      FS.WriteBuffer(B[0], Size);
  finally
    FS.Free;
  end;
end;

{ TGuiProgressSink }

procedure TGuiProgressSink.Report(Done, Total: Int64; const Stage: string);
begin
  if Form <> nil then
    Form.UpdateTransferProgress(Done, Total, Stage);
end;

{ TFormZFTStudio }

procedure TFormZFTStudio.FormCreate(Sender: TObject);
var
  I: Integer;
  Arg: string;
begin
  FLFServer := nil;
  FClient := nil;
  FLight := True;
  FTransferBusy := False;
  FSmokeMode := False;
  FAutoMode := False;
  FLogPathSet := False;
  FShotPath := '';
  FBaseDir := '';
  FLogPath := IncludeTrailingPathDelimiter(ExtractFileDir(ParamStr(0))) + 'zft_studio_smoke.log';
  FAutoStep := 0;
  FSmokePass := 0;
  FSmokeFail := 0;
  FSmokeLines := TStringList.Create;
  FLocalNames := TStringList.Create;
  SetLength(FRemoteEntries, 0);
  FProgressSink := TGuiProgressSink.Create;
  FProgressSink.Form := Self;

  for I := 1 to ParamCount do
  begin
    Arg := ParamStr(I);
    if Arg = '--smoke' then
      FSmokeMode := True
    else if Arg = '--auto' then
      FAutoMode := True
    else if Copy(Arg, 1, 8) = '--theme=' then
    begin
      if LowerCase(Copy(Arg, 9, MaxInt)) = 'dark' then
        FLight := False
      else
        FLight := True;
    end
    else if Copy(Arg, 1, 7) = '--shot=' then
    begin
      FShotPath := Copy(Arg, 8, MaxInt);
      FAutoMode := True;
    end
    else if Copy(Arg, 1, 6) = '--log=' then
    begin
      FLogPath := Copy(Arg, 7, MaxInt);
      FLogPathSet := True;
    end;
  end;

  FLocalDir := GetCurrentDir;
  FRemoteDir := '';
  EdtRemotePath.Text := '.';
  ApplyTheme;
  RefreshLocal;
  UpdateClientUI;
  Log('zFileTunnel-LF 工作室已就绪：可连接远端服务，或点击“启动本地演示”。');
end;

procedure TFormZFTStudio.FormDestroy(Sender: TObject);
begin
  if FClient <> nil then
  begin
    try FClient.Disconnect; except end;
    FreeAndNil(FClient);
  end;
  if FLFServer <> nil then
  begin
    try FLFServer.Stop; except end;
    FreeAndNil(FLFServer);
  end;
  FreeAndNil(FProgressSink);
  FreeAndNil(FLocalNames);
  FreeAndNil(FSmokeLines);
end;

procedure TFormZFTStudio.FormShow(Sender: TObject);
begin
  if FSmokeMode or FAutoMode or (FShotPath <> '') then
  begin
    FAutoStep := 0;
    TimerAuto.Enabled := True;
  end;
end;

procedure TFormZFTStudio.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := True;
end;

procedure TFormZFTStudio.Tone(ALabel: TLabel; AColor: TColor);
begin
  if ALabel <> nil then
    ALabel.Font.Color := AColor;
end;

procedure TFormZFTStudio.StyleInput(AEdit: TEdit);
begin
  if AEdit = nil then Exit;
  AEdit.Color := GZFTPalette.InputBg;
  AEdit.Font.Color := GZFTPalette.Text;
end;

procedure TFormZFTStudio.ApplyTheme;
begin
  SetZFTTheme(FLight);
  Color := GZFTPalette.Bg;
  PnlHeader.Color := GZFTPalette.Header;
  PnlConnect.Color := GZFTPalette.Surface;
  PnlLists.Color := GZFTPalette.Bg;
  PnlLocal.Color := GZFTPalette.Surface;
  PnlGap.Color := GZFTPalette.Bg;
  PnlRemote.Color := GZFTPalette.Surface;
  PnlTransfer.Color := GZFTPalette.Surface;
  PnlStatus.Color := GZFTPalette.StatusBg;

  Tone(LblBrand, GZFTPalette.Accent);
  Tone(LblSubtitle, GZFTPalette.Muted);
  Tone(LblFlow, GZFTPalette.Accent);
  Tone(LblConnectTitle, GZFTPalette.Text);
  Tone(LblEndpointCaption, GZFTPalette.Muted);
  Tone(LblAppCaption, GZFTPalette.Muted);
  Tone(LblUserCaption, GZFTPalette.Muted);
  Tone(LblPwdCaption, GZFTPalette.Muted);
  Tone(LblConnHint, GZFTPalette.Muted);
  Tone(LblLocalTitle, GZFTPalette.Text);
  Tone(LblLocalCols, GZFTPalette.Muted);
  Tone(LblLocalHint, GZFTPalette.Muted);
  Tone(LblRemoteTitle, GZFTPalette.Text);
  Tone(LblRemoteCols, GZFTPalette.Muted);
  Tone(LblRemoteHint, GZFTPalette.Muted);
  Tone(LblTransferTitle, GZFTPalette.Text);
  Tone(LblProgress, GZFTPalette.Accent);
  Tone(LblStatus, GZFTPalette.StatusText);
  Tone(LblStatusRight, GZFTPalette.Muted);

  StyleInput(EdtEndpoint);
  StyleInput(EdtApp);
  StyleInput(EdtUser);
  StyleInput(EdtPassword);
  StyleInput(EdtLocalPath);
  StyleInput(EdtRemotePath);
  MemoLog.Color := GZFTPalette.InputBg;
  MemoLog.Font.Color := GZFTPalette.Text;
  LstLocal.Color := GZFTPalette.InputBg;
  LstLocal.Font.Color := GZFTPalette.Text;
  LstRemote.Color := GZFTPalette.InputBg;
  LstRemote.Font.Color := GZFTPalette.Text;

  if (FClient <> nil) and FClient.Authenticated then
    Tone(LblConnState, GZFTPalette.Success)
  else if (FLFServer <> nil) and FLFServer.Started then
    Tone(LblConnState, GZFTPalette.Warning)
  else
    Tone(LblConnState, GZFTPalette.Muted);

  if (FClient <> nil) and FClient.Authenticated then
    Tone(LblStatus, GZFTPalette.Success)
  else
    Tone(LblStatus, GZFTPalette.StatusText);

  if FLight then
    BtnTheme.Caption := '深色主题'
  else
    BtnTheme.Caption := '浅色主题';
end;

procedure TFormZFTStudio.Log(const Line: string);
begin
  if MemoLog = nil then Exit;
  MemoLog.Lines.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + Line);
  if MemoLog.Lines.Count > 400 then
    MemoLog.Lines.Delete(0);
end;

procedure TFormZFTStudio.SetStatus(const AText: string; AColor: TColor);
begin
  LblStatus.Caption := AText;
  if AColor = clNone then
    Tone(LblStatus, GZFTPalette.StatusText)
  else
    Tone(LblStatus, AColor);
end;

procedure TFormZFTStudio.UpdateClientUI;
var
  Connected, RO: Boolean;
  StateText: string;
begin
  Connected := (FClient <> nil) and FClient.Authenticated;
  RO := Connected and FClient.ServerReadOnly;
  BtnConnect.Enabled := (not Connected) and (not FTransferBusy);
  BtnDisconnect.Enabled := Connected and (not FTransferBusy);
  BtnUpload.Enabled := Connected and (not RO) and (not FTransferBusy);
  BtnDownload.Enabled := Connected and (not FTransferBusy);
  BtnDemoServer.Enabled := not FTransferBusy;
  if Connected then
  begin
    if RO then
      StateText := '已连接 ' + FClient.ServerLabel + ' · 只读 · 分块 ' + FormatSize(FClient.ServerChunkSize)
    else
      StateText := '已连接 ' + FClient.ServerLabel + ' · 读写 · 分块 ' + FormatSize(FClient.ServerChunkSize);
    LblConnState.Caption := StateText;
    Tone(LblConnState, GZFTPalette.Success);
  end
  else
  begin
    if (FLFServer <> nil) and FLFServer.Started then
      LblConnState.Caption := '本地演示服务运行中（未连接）'
    else
      LblConnState.Caption := '未连接';
    Tone(LblConnState, GZFTPalette.Muted);
  end;
end;

function TFormZFTStudio.CurrentDemoBase: string;
begin
  if FBaseDir <> '' then
    Result := FBaseDir
  else
    Result := 'zft_studio_demo';
end;

function TFormZFTStudio.EnsureDemoServer: Boolean;
var
  RootDir: string;
begin
  Result := False;
  if FLFServer = nil then
  begin
    RootDir := IncludeTrailingPathDelimiter(CurrentDemoBase) + 'server_root';
    ForceDirectories(RootDir);
    try
      FLFServer := TFTLFServer.Create(RootDir, 'zft-local-demo', False,
        'zft_studio-demo', Trim(EdtApp.Text), 64 * 1024);
    except
      on E: Exception do
      begin
        Log('本地演示服务初始化失败: ' + E.Message);
        SetStatus('本地演示服务初始化失败', GZFTPalette.Danger);
        Exit;
      end;
    end;
  end;
  if not FLFServer.Started then
  begin
    if not FLFServer.Start('127.0.0.1:19897', '', 'zft-local-demo') then
    begin
      Log('本地演示服务启动失败: ' + FLFServer.LastError);
      SetStatus('本地演示服务启动失败', GZFTPalette.Danger);
      Exit;
    end;
    Log('本地演示服务已启动: 127.0.0.1:19897 · 根目录 ' + IncludeTrailingPathDelimiter(CurrentDemoBase) + 'server_root');
  end;
  EdtEndpoint.Text := '127.0.0.1:19897';
  if Trim(EdtApp.Text) = '' then EdtApp.Text := C_FT_APP_DEFAULT;
  EdtUser.Text := 'demo';
  EdtPassword.Text := 'zft-local-demo';
  UpdateClientUI;
  Result := True;
end;

function TFormZFTStudio.DoConnect: Boolean;
var
  Endpoint, App, User, Pwd: string;
begin
  Result := False;
  if FTransferBusy then Exit;
  Endpoint := Trim(EdtEndpoint.Text);
  App := Trim(EdtApp.Text);
  User := Trim(EdtUser.Text);
  Pwd := EdtPassword.Text;
  if Endpoint = '' then
  begin
    Log('连接失败：服务地址为空');
    SetStatus('请填写服务地址', GZFTPalette.Danger);
    Exit;
  end;
  if App = '' then App := C_FT_APP_DEFAULT;
  if User = '' then User := 'ops';
  if Pwd = '' then
  begin
    Log('连接失败：口令为空');
    SetStatus('请填写口令', GZFTPalette.Danger);
    Exit;
  end;
  DoDisconnect;
  FClient := TFTClient.Create(App);
  SetStatus('正在连接 ' + Endpoint + ' ...', GZFTPalette.Accent);
  Application.ProcessMessages;
  if not FClient.Connect(Endpoint, Pwd, User, 15000) then
  begin
    Log('连接或认证失败 [' + FClient.LastCode + ']: ' + FClient.LastError);
    SetStatus('连接失败：' + FClient.LastError, GZFTPalette.Danger);
    FreeAndNil(FClient);
    UpdateClientUI;
    Exit;
  end;
  Log(Format('已连接 %s（%s，分块 %s，用户 %s）',
    [FClient.ServerLabel, BoolToStr(FClient.ServerReadOnly, '只读', '读写'),
     FormatSize(FClient.ServerChunkSize), User]));
  SetStatus('已连接 ' + FClient.ServerLabel, GZFTPalette.Success);
  UpdateClientUI;
  ApplyTheme;
  UpdateClientUI;
  RefreshRemote;
  Result := True;
end;

procedure TFormZFTStudio.DoDisconnect;
begin
  if FClient <> nil then
  begin
    try
      FClient.Disconnect;
    except
    end;
    FreeAndNil(FClient);
    Log('已断开连接');
  end;
  SetLength(FRemoteEntries, 0);
  if LstRemote <> nil then
    LstRemote.Items.Clear;
  FRemoteDir := '';
  if EdtRemotePath <> nil then
    EdtRemotePath.Text := '.';
  UpdateClientUI;
  ApplyTheme;
  UpdateClientUI;
end;

function TFormZFTStudio.JoinLocal(const AName: string): string;
begin
  if AName = '' then
    Result := FLocalDir
  else if FLocalDir = '' then
    Result := AName
  else
    Result := IncludeTrailingPathDelimiter(FLocalDir) + AName;
end;

function TFormZFTStudio.CombineRemote(const AName: string): string;
begin
  if FRemoteDir = '' then
    Result := AName
  else if AName = '' then
    Result := FRemoteDir
  else
    Result := FRemoteDir + '/' + AName;
end;

procedure TFormZFTStudio.RefreshLocal;
var
  SR: TSearchRec;
  Base, Full, Display, TimeText: string;
  Dirs, Files: TStringList;
  I: Integer;

  function StampOf(const APath: string): string;
  var
    Age: LongInt;
  begin
    Age := SysUtils.FileAge(APath);
    if Age < 0 then
      Result := '-'
    else
      Result := FormatDateTime('yyyy-mm-dd hh:nn', SysUtils.FileDateToDateTime(Age));
  end;

  procedure AddEntry(const Item: string; IsDir: Boolean);
  begin
    if IsDir then
      Display := Item + '/  ·  DIR  ·  ' + TimeText
    else
      Display := Item + '  ·  ' + FormatSize(LocalFileSize(Full)) + '  ·  ' + TimeText;
    FLocalNames.Add(Item);
    LstLocal.Items.Add(Display);
  end;

begin
  if (LstLocal = nil) or (FLocalNames = nil) then Exit;
  if FLocalDir = '' then FLocalDir := '.';
  EdtLocalPath.Text := FLocalDir;
  FLocalNames.Clear;
  LstLocal.Items.BeginUpdate;
  try
    LstLocal.Items.Clear;
    Dirs := TStringList.Create;
    Files := TStringList.Create;
    try
      Dirs.Sorted := True;
      Files.Sorted := True;
      if SysUtils.FindFirst(IncludeTrailingPathDelimiter(FLocalDir) + '*', faAnyFile, SR) = 0 then
      begin
        repeat
          if (SR.Name <> '.') and (SR.Name <> '..') then
          begin
            if (SR.Attr and faDirectory) <> 0 then
              Dirs.Add(SR.Name)
            else
              Files.Add(SR.Name);
          end;
        until SysUtils.FindNext(SR) <> 0;
        SysUtils.FindClose(SR);
      end;
      for I := 0 to Dirs.Count - 1 do
      begin
        Base := Dirs[I];
        Full := JoinLocal(Base);
        if DirectoryExists(Full) then
        begin
          TimeText := StampOf(Full);
          AddEntry(Base, True);
        end;
      end;
      for I := 0 to Files.Count - 1 do
      begin
        Base := Files[I];
        Full := JoinLocal(Base);
        if FileExists(Full) then
        begin
          TimeText := StampOf(Full);
          AddEntry(Base, False);
        end;
      end;
    finally
      Dirs.Free;
      Files.Free;
    end;
  finally
    LstLocal.Items.EndUpdate;
  end;
end;

procedure TFormZFTStudio.RefreshRemote;
var
  Err: string;
  I: Integer;
  E: TFTEntry;
  TimeText: string;
begin
  if LstRemote = nil then Exit;
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    SetLength(FRemoteEntries, 0);
    LstRemote.Items.Clear;
    EdtRemotePath.Text := '.';
    Exit;
  end;
  if FRemoteDir = '' then
    EdtRemotePath.Text := '.'
  else
    EdtRemotePath.Text := FRemoteDir;
  if not FClient.List(FRemoteDir, FRemoteEntries, Err) then
  begin
    Log('列出远端目录失败 [' + FClient.LastCode + ']: ' + Err);
    SetStatus('列出远端目录失败：' + Err, GZFTPalette.Danger);
    SetLength(FRemoteEntries, 0);
    LstRemote.Items.Clear;
    Exit;
  end;
  LstRemote.Items.BeginUpdate;
  try
    LstRemote.Items.Clear;
    for I := 0 to High(FRemoteEntries) do
    begin
      E := FRemoteEntries[I];
      if E.MTimeUnix > 0 then
        TimeText := FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(E.MTimeUnix))
      else
        TimeText := '-';
      if E.IsDir then
        LstRemote.Items.Add('DIR   ' + E.Name + '/  ·  ' + TimeText)
      else
        LstRemote.Items.Add('FILE  ' + E.Name + '  ·  ' + FormatSize(E.Size) + '  ·  ' + TimeText);
    end;
  finally
    LstRemote.Items.EndUpdate;
  end;
  SetStatus(Format('远端目录 %s：%d 项', [EdtRemotePath.Text, Length(FRemoteEntries)]), clNone);
end;

procedure TFormZFTStudio.UpdateTransferProgress(Done, Total: Int64; const Stage: string);
var
  Pct: Integer;
begin
  if Total <= 0 then Pct := 100 else Pct := Integer((Done * 100) div Total);
  if Pct < 0 then Pct := 0;
  if Pct > 100 then Pct := 100;
  if PrgTransfer <> nil then
  begin
    PrgTransfer.Position := Pct;
    LblProgress.Caption := Format('%s · %d%%（%s / %s）',
      [Stage, Pct, FormatSize(Done), FormatSize(Total)]);
    if Stage = '完成' then
      Tone(LblProgress, GZFTPalette.Success)
    else
      Tone(LblProgress, GZFTPalette.Accent);
    Application.ProcessMessages;
  end;
end;

procedure TFormZFTStudio.DoUpload(const LocalPath, RemotePath: string);
var
  Err: string;
begin
  if FTransferBusy then Exit;
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    Log('上传失败：尚未连接');
    SetStatus('请先连接服务端', GZFTPalette.Danger);
    Exit;
  end;
  if not FileExists(LocalPath) then
  begin
    Log('上传失败：找不到本地文件 ' + LocalPath);
    SetStatus('找不到本地文件', GZFTPalette.Danger);
    Exit;
  end;
  FTransferBusy := True;
  UpdateClientUI;
  try
    LblProgress.Caption := '准备上传';
    PrgTransfer.Position := 0;
    Log('开始上传: ' + LocalPath + ' -> ' + RemotePath);
    SetStatus('正在上传 ' + ExtractFileName(LocalPath), GZFTPalette.Accent);
    Application.ProcessMessages;
    if FClient.UploadFile(LocalPath, RemotePath, True, True, FProgressSink, Err) then
    begin
      Log(Format('上传成功: %s -> %s（%s）', [LocalPath, RemotePath, FormatSize(LocalFileSize(LocalPath))]));
      UpdateTransferProgress(1, 1, '完成');
      SetStatus('上传完成：' + RemotePath, GZFTPalette.Success);
      RefreshRemote;
    end
    else
    begin
      Log('上传失败 [' + FClient.LastCode + ']: ' + Err);
      SetStatus('上传失败：' + Err, GZFTPalette.Danger);
      Tone(LblProgress, GZFTPalette.Danger);
    end;
  finally
    FTransferBusy := False;
    UpdateClientUI;
  end;
end;

procedure TFormZFTStudio.DoDownload(const RemotePath, LocalPath: string);
var
  Err: string;
  I: Integer;
  BaseName: string;
begin
  if FTransferBusy then Exit;
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    Log('下载失败：尚未连接');
    SetStatus('请先连接服务端', GZFTPalette.Danger);
    Exit;
  end;
  FTransferBusy := True;
  UpdateClientUI;
  try
    LblProgress.Caption := '准备下载';
    PrgTransfer.Position := 0;
    Log('开始下载: ' + RemotePath + ' -> ' + LocalPath);
    SetStatus('正在下载 ' + RemotePath, GZFTPalette.Accent);
    Application.ProcessMessages;
    if FClient.DownloadFile(RemotePath, LocalPath, True, True, FProgressSink, Err) then
    begin
      Log(Format('下载成功: %s -> %s（%s）', [RemotePath, LocalPath, FormatSize(LocalFileSize(LocalPath))]));
      UpdateTransferProgress(1, 1, '完成');
      SetStatus('下载完成：' + ExtractFileName(LocalPath), GZFTPalette.Success);
      RefreshLocal;
      BaseName := ExtractFileName(LocalPath);
      for I := 0 to FLocalNames.Count - 1 do
        if FLocalNames[I] = BaseName then
        begin
          LstLocal.ItemIndex := I;
          Break;
        end;
    end
    else
    begin
      Log('下载失败 [' + FClient.LastCode + ']: ' + Err);
      SetStatus('下载失败：' + Err, GZFTPalette.Danger);
      Tone(LblProgress, GZFTPalette.Danger);
    end;
  finally
    FTransferBusy := False;
    UpdateClientUI;
  end;
end;

procedure TFormZFTStudio.BtnThemeClick(Sender: TObject);
begin
  FLight := not FLight;
  ApplyTheme;
  UpdateClientUI;
end;

procedure TFormZFTStudio.BtnConnectClick(Sender: TObject);
begin
  DoConnect;
end;

procedure TFormZFTStudio.BtnDisconnectClick(Sender: TObject);
begin
  DoDisconnect;
  SetStatus('已断开连接', clNone);
end;

procedure TFormZFTStudio.BtnDemoServerClick(Sender: TObject);
begin
  if EnsureDemoServer then
  begin
    Log('尝试连接本地演示服务...');
    DoConnect;
  end;
end;

procedure TFormZFTStudio.BtnLocalRefreshClick(Sender: TObject);
begin
  RefreshLocal;
  SetStatus('本地目录已刷新：' + FLocalDir, clNone);
end;

procedure TFormZFTStudio.BtnLocalUpClick(Sender: TObject);
var
  ParentDir: string;
begin
  if (FLocalDir = '') or (FLocalDir = '.') then Exit;
  ParentDir := ExtractFileDir(ExcludeTrailingPathDelimiter(FLocalDir));
  if ParentDir = '' then
    ParentDir := '.';
  if ParentDir = FLocalDir then Exit;
  FLocalDir := ParentDir;
  RefreshLocal;
end;

procedure TFormZFTStudio.BtnRemoteRefreshClick(Sender: TObject);
begin
  RefreshRemote;
end;

procedure TFormZFTStudio.BtnRemoteUpClick(Sender: TObject);
var
  P: Integer;
begin
  if FRemoteDir = '' then Exit;
  P := LastDelimiter('/', ExcludeTrailingPathDelimiter(FRemoteDir));
  if P <= 0 then
    FRemoteDir := ''
  else
    FRemoteDir := Copy(FRemoteDir, 1, P - 1);
  RefreshRemote;
end;

procedure TFormZFTStudio.BtnUploadClick(Sender: TObject);
var
  LName, Full: string;
begin
  if (LstLocal.ItemIndex < 0) or (LstLocal.ItemIndex >= FLocalNames.Count) then
  begin
    Log('请先在本地列表中选择一个文件');
    SetStatus('请先选择本地文件', GZFTPalette.Warning);
    Exit;
  end;
  LName := FLocalNames[LstLocal.ItemIndex];
  Full := JoinLocal(LName);
  if DirectoryExists(Full) then
  begin
    Log('选中的是目录：请双击进入后再选择文件');
    SetStatus('请选择文件（不是目录）', GZFTPalette.Warning);
    Exit;
  end;
  DoUpload(Full, CombineRemote(LName));
end;

procedure TFormZFTStudio.LstLocalDblClick(Sender: TObject);
var
  LName, Full: string;
begin
  if (LstLocal.ItemIndex < 0) or (LstLocal.ItemIndex >= FLocalNames.Count) then Exit;
  LName := FLocalNames[LstLocal.ItemIndex];
  Full := JoinLocal(LName);
  if DirectoryExists(Full) then
  begin
    FLocalDir := Full;
    RefreshLocal;
  end
  else if FileExists(Full) then
    DoUpload(Full, CombineRemote(LName));
end;

procedure TFormZFTStudio.BtnDownloadClick(Sender: TObject);
var
  Idx: Integer;
  E: TFTEntry;
begin
  Idx := LstRemote.ItemIndex;
  if (Idx < 0) or (Idx >= Length(FRemoteEntries)) then
  begin
    Log('请先在服务器列表中选择一个文件');
    SetStatus('请先选择服务器文件', GZFTPalette.Warning);
    Exit;
  end;
  E := FRemoteEntries[Idx];
  if E.IsDir then
  begin
    Log('选中的是目录：请双击进入后再选择文件');
    SetStatus('请选择文件（不是目录）', GZFTPalette.Warning);
    Exit;
  end;
  DoDownload(CombineRemote(E.Name), JoinLocal(E.Name));
end;

procedure TFormZFTStudio.LstRemoteDblClick(Sender: TObject);
var
  Idx: Integer;
  E: TFTEntry;
begin
  Idx := LstRemote.ItemIndex;
  if (Idx < 0) or (Idx >= Length(FRemoteEntries)) then Exit;
  E := FRemoteEntries[Idx];
  if E.IsDir then
  begin
    FRemoteDir := CombineRemote(E.Name);
    RefreshRemote;
  end
  else
    DoDownload(CombineRemote(E.Name), JoinLocal(E.Name));
end;

{ ---- Auto demo / smoke ---- }

procedure TFormZFTStudio.SmokeRec(const AName: string; Cond: Boolean; const Detail: string);
begin
  if Cond then
  begin
    Inc(FSmokePass);
    FSmokeLines.Add('PASS  ' + AName);
  end
  else
  begin
    Inc(FSmokeFail);
    if Detail <> '' then
      FSmokeLines.Add('FAIL  ' + AName + '  [' + Detail + ']')
    else
      FSmokeLines.Add('FAIL  ' + AName);
    Log('自检失败: ' + AName + ' ' + Detail);
  end;
end;

procedure TFormZFTStudio.SeedDemoFiles;
var
  Base, Svr, Loc: string;
begin
  Base := CurrentDemoBase;
  Svr := IncludeTrailingPathDelimiter(Base) + 'server_root';
  Loc := IncludeTrailingPathDelimiter(Base) + 'local';
  ForceDirectories(IncludeTrailingPathDelimiter(Svr) + 'docs');
  ForceDirectories(Loc);
  WriteTextFile(IncludeTrailingPathDelimiter(Svr) + 'docs\readme.txt',
    'zFileTunnel-LF demo readme' + sLineBreak +
    'LingoFuse encrypted file tunnel' + sLineBreak +
    'AES-256-CBC + HMAC-SHA256 chunks, SHA-256 verification.' + sLineBreak);
  WriteTextFile(IncludeTrailingPathDelimiter(Svr) + 'docs\notes.md',
    '# 部署笔记' + sLineBreak + sLineBreak +
    '- 服务端根目录即沙箱边界' + sLineBreak +
    '- 上传分块带 AAD，篡改即拒绝' + sLineBreak +
    '- 断点续传基于 .zft.part 临时文件' + sLineBreak);
  WriteTextFile(IncludeTrailingPathDelimiter(Loc) + 'upload_demo.txt',
    '来自本地工作区的上传演示文件' + sLineBreak +
    'upload via zft_studio at 2026' + sLineBreak);
  WriteTextFile(IncludeTrailingPathDelimiter(Loc) + 'local_note.txt',
    '本地笔记：演示上传、下载、刷新与主题切换。' + sLineBreak);
  WriteDemoBinary(IncludeTrailingPathDelimiter(Svr) + 'demo.bin', 256 * 1024, 3);
  WriteDemoBinary(IncludeTrailingPathDelimiter(Loc) + 'report.bin', 128 * 1024, 7);
  if FileExists(IncludeTrailingPathDelimiter(Loc) + 'downloaded_readme.txt') then
    SysUtils.DeleteFile(IncludeTrailingPathDelimiter(Loc) + 'downloaded_readme.txt');
  if FileExists(IncludeTrailingPathDelimiter(Svr) + 'docs\upload_demo.txt') then
    SysUtils.DeleteFile(IncludeTrailingPathDelimiter(Svr) + 'docs\upload_demo.txt');
  if FileExists(IncludeTrailingPathDelimiter(Svr) + 'docs\upload_demo.txt' + C_FT_SUFFIX_PART) then
    SysUtils.DeleteFile(IncludeTrailingPathDelimiter(Svr) + 'docs\upload_demo.txt' + C_FT_SUFFIX_PART);
end;

procedure TFormZFTStudio.PrepareAutoDemo;
begin
  FBaseDir := 'zft_studio_demo';
  SeedDemoFiles;
  if not EnsureDemoServer then
  begin
    SmokeRec('server start', False, 'local demo server failed');
    Exit;
  end;
  SmokeRec('server start', True, '');
  if not DoConnect then
  begin
    SmokeRec('client connect and auth', False, 'connect failed');
    Exit;
  end;
  SmokeRec('client connect and auth', True, '');
  FLocalDir := IncludeTrailingPathDelimiter(FBaseDir) + 'local';
  RefreshLocal;
  FRemoteDir := 'docs';
  RefreshRemote;
  SmokeRec('list local and remote', (FLocalNames.Count >= 2) and (Length(FRemoteEntries) >= 2),
    Format('local=%d remote=%d', [FLocalNames.Count, Length(FRemoteEntries)]));
end;

procedure TFormZFTStudio.RunAutoTransfer;
var
  LocalUp, LocalDown, RemoteUp, RemoteDown, RemoteHash, LocalHash, Err: string;
  Size: Int64;
  OkUp, OkDown: Boolean;
  I: Integer;
begin
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    SmokeRec('auto transfer', False, 'not connected');
    Exit;
  end;
  LocalUp := IncludeTrailingPathDelimiter(FBaseDir) + 'local\upload_demo.txt';
  RemoteUp := 'docs/upload_demo.txt';
  RemoteDown := 'docs/readme.txt';
  LocalDown := IncludeTrailingPathDelimiter(FBaseDir) + 'local\downloaded_readme.txt';

  for I := 0 to FLocalNames.Count - 1 do
    if FLocalNames[I] = 'upload_demo.txt' then
    begin
      LstLocal.ItemIndex := I;
      Break;
    end;
  DoUpload(LocalUp, RemoteUp);
  OkUp := False;
  if FClient.HashFile(RemoteUp, RemoteHash, Size, Err) and SHA256FileHex(LocalUp, LocalHash, Err) then
    OkUp := (RemoteHash = LocalHash) and (Size = LocalFileSize(LocalUp));
  SmokeRec('upload + remote sha256', OkUp, Err);
  if OkUp then
    SetStatus('自动演示：上传并校验通过', GZFTPalette.Success);

  DoDownload(RemoteDown, LocalDown);
  OkDown := False;
  if FileExists(LocalDown) and FClient.HashFile(RemoteDown, RemoteHash, Size, Err) and
     SHA256FileHex(LocalDown, LocalHash, Err) then
    OkDown := (RemoteHash = LocalHash) and FileExists(LocalDown);
  SmokeRec('download + local sha256', OkDown, Err);
  if OkDown then
    SetStatus('自动演示完成：上传与下载均已通过 SHA-256 校验', GZFTPalette.Success);

  FRemoteDir := 'docs';
  RefreshRemote;
  for I := 0 to High(FRemoteEntries) do
    if (not FRemoteEntries[I].IsDir) and (FRemoteEntries[I].Name = 'upload_demo.txt') then
    begin
      LstRemote.ItemIndex := I;
      Break;
    end;
  RefreshLocal;
  for I := 0 to FLocalNames.Count - 1 do
    if FLocalNames[I] = 'downloaded_readme.txt' then
    begin
      LstLocal.ItemIndex := I;
      Break;
    end;
  PrgTransfer.Position := 100;
  LblProgress.Caption := '完成 · upload_demo.txt  /  readme.txt';
  Tone(LblProgress, GZFTPalette.Success);
  UpdateClientUI;
end;

procedure TFormZFTStudio.FinalizeAuto;
var
  SL: TStringList;
  I: Integer;
begin
  if FShotPath <> '' then
  begin
    try
      ForceDirectories(ExtractFileDir(ExpandFileName(FShotPath)));
      CaptureClient(FShotPath);
      SmokeRec('screenshot saved', FileExists(FShotPath), FShotPath);
    except
      on E: Exception do
        SmokeRec('screenshot saved', False, E.Message);
    end;
  end;
  if FSmokeMode or FLogPathSet then
  begin
    SL := TStringList.Create;
    try
      SL.WriteBOM := False;
      SL.Add('zFileTunnel-LF zft_studio smoke, platform=' + {$IFDEF MSWINDOWS}'windows'{$ELSE}'unix'{$ENDIF});
      SL.Add(Format('theme=%s', [BoolToStr(FLight, 'light', 'dark')]));
      for I := 0 to FSmokeLines.Count - 1 do
        SL.Add(FSmokeLines[I]);
      if FSmokeFail = 0 then
        SL.Add(Format('SMOKE_OK pass=%d fail=%d', [FSmokePass, FSmokeFail]))
      else
        SL.Add(Format('SMOKE_FAIL pass=%d fail=%d', [FSmokePass, FSmokeFail]));
      ForceDirectories(ExtractFileDir(ExpandFileName(FLogPath)));
      SL.SaveToFile(FLogPath);
    finally
      SL.Free;
    end;
  end;
  Close;
end;

procedure TFormZFTStudio.TimerAutoTimer(Sender: TObject);
begin
  TimerAuto.Enabled := False;
  Inc(FAutoStep);
  if FAutoStep = 1 then
  begin
    PrepareAutoDemo;
    TimerAuto.Enabled := True;
  end
  else if FAutoStep = 2 then
  begin
    RunAutoTransfer;
    TimerAuto.Enabled := True;
  end
  else if FAutoStep >= 3 then
  begin
    FinalizeAuto;
  end;
end;

procedure TFormZFTStudio.CaptureClient(const APath: string);
var
  {$IFDEF MSWINDOWS}
  R: Windows.TRect;
  P: Windows.TPoint;
  W, H: Integer;
  Bmp: Graphics.TBitmap;
  DC: HDC;
  {$ENDIF}
  Png: TPortableNetworkGraphic;
begin
  {$IFDEF MSWINDOWS}
  Windows.SetWindowPos(Handle, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  Windows.SetForegroundWindow(Handle);
  Sleep(250);
  Application.ProcessMessages;
  if not Windows.GetClientRect(Handle, R) then Exit;
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then Exit;
  P.X := 0;
  P.Y := 0;
  if not Windows.ClientToScreen(Handle, P) then Exit;
  Bmp := Graphics.TBitmap.Create;
  try
    Bmp.SetSize(W, H);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, W, H);
    DC := GetDC(0);
    try
      BitBlt(Bmp.Canvas.Handle, 0, 0, W, H, DC, P.X, P.Y, SRCCOPY);
    finally
      ReleaseDC(0, DC);
    end;
    Png := TPortableNetworkGraphic.Create;
    try
      Png.Assign(Bmp);
      Png.SaveToFile(APath);
    finally
      Png.Free;
    end;
  finally
    Bmp.Free;
    Windows.SetWindowPos(Handle, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  end;
  {$ELSE}
  Png := TPortableNetworkGraphic.Create;
  try
    Png.SetSize(ClientWidth, ClientHeight);
    Png.Canvas.CopyRect(Rect(0, 0, ClientWidth, ClientHeight), Canvas,
      Rect(0, 0, ClientWidth, ClientHeight));
    Png.SaveToFile(APath);
  finally
    Png.Free;
  end;
  {$ENDIF}
end;

end.