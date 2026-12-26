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
  ComCtrls, DateUtils, Types, LCLType,
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  Z.Core, Z.FileTunnel.Crypto, Z.FileTunnel.Protocol,
  Z.FileTunnel.LingoFuse, Z.FileTunnel.Client,
  ZFTStudio.Theme, ZFTStudio.Controls;

type
  TFormZFTStudio = class;

  TGuiProgressSink = class(TFTProgressSink)
  public
    Form: TFormZFTStudio;
    procedure Report(Done, Total: Int64; const Stage: string); override;
  end;

  TFormZFTStudio = class(TForm)
    PnlHeader: TZCard;
    PnlLogo: TZCard;
    LblLogo: TLabel;
    LblBrand: TLabel;
    LblSubtitle: TLabel;
    LblFlow: TLabel;
    BtnTheme: TZFlatButton;
    PnlHeaderLine: TPanel;
    PnlConnect: TZCard;
    PnlConnectAccent: TZCard;
    LblConnectTitle: TLabel;
    PnlConnBadge: TZCard;
    LblConnState: TLabel;
    LblEndpointCaption: TLabel;
    EdtEndpoint: TEdit;
    LblAppCaption: TLabel;
    EdtApp: TEdit;
    LblUserCaption: TLabel;
    EdtUser: TEdit;
    LblPwdCaption: TLabel;
    EdtPassword: TEdit;
    BtnConnect: TZFlatButton;
    BtnDisconnect: TZFlatButton;
    BtnDemoServer: TZFlatButton;
    LblConnHint: TLabel;
    PnlMain: TPanel;
    PnlLists: TPanel;
    PnlLocal: TZCard;
    LblLocalTitle: TLabel;
    PnlLocalPathWrap: TZCard;
    EdtLocalPath: TEdit;
    BtnLocalUp: TZFlatButton;
    BtnLocalRefresh: TZFlatButton;
    LblLocalCols: TLabel;
    LblLocalColsMeta: TLabel;
    PnlLocalListWrap: TZCard;
    LstLocal: TListBox;
    BtnUpload: TZFlatButton;
    LblLocalHint: TLabel;
    PnlGap: TPanel;
    PnlRemote: TZCard;
    LblRemoteTitle: TLabel;
    PnlRemotePathWrap: TZCard;
    EdtRemotePath: TEdit;
    BtnRemoteUp: TZFlatButton;
    BtnRemoteRefresh: TZFlatButton;
    LblRemoteCols: TLabel;
    LblRemoteColsMeta: TLabel;
    PnlRemoteListWrap: TZCard;
    LstRemote: TListBox;
    BtnDownload: TZFlatButton;
    LblRemoteHint: TLabel;
    PnlStatus: TPanel;
    PnlStatusDot: TZCard;
    LblStatus: TLabel;
    LblStatusRight: TLabel;
    PnlTransfer: TZCard;
    LblTransferTitle: TLabel;
    LblProgress: TLabel;
    PrgTransfer: TZProgressBar;
    LblTransferHint: TLabel;
    PnlLogWrap: TZCard;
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
    procedure LstLocalDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure BtnUploadClick(Sender: TObject);
    procedure BtnRemoteUpClick(Sender: TObject);
    procedure BtnRemoteRefreshClick(Sender: TObject);
    procedure LstRemoteDblClick(Sender: TObject);
    procedure LstRemoteDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure BtnDownloadClick(Sender: TObject);
    procedure TimerAutoTimer(Sender: TObject);
  private
    FLFServer: TFTLFServer;
    FClient: TFTClient;
    FLight: Boolean;
    FLocalDir, FRemoteDir: string;
    FLocalNames: TStringList;
    FLocalMeta: TStringList;
    FRemoteEntries: TFTEntries;
    FUiFont, FMonoFont: string;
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
    procedure ApplyThemeTo(AControl: TControl);
    procedure ApplyButtonTheme(B: TZFlatButton);
    procedure ApplyFonts(AControl: TControl; const AUi, AMono: string);
    procedure Tone(ALabel: TLabel; AColor: TColor);
    procedure StyleInput(AEdit: TEdit);
    procedure DrawListRow(AList: TListBox; AIndex: Integer; const ARect: TRect;
      AState: TOwnerDrawState; const AName, AMeta: string; AIsDir: Boolean);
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

{$IFDEF MSWINDOWS}
const
  ZFT_PW_CLIENTONLY = 1;
  ZFT_PW_RENDERFULLCONTENT = 2;
function ZFTPrintWindow(hWnd: HWND; hdcBlt: HDC; nFlags: UINT): BOOL; stdcall;
  external 'user32.dll' name 'PrintWindow';
{$ENDIF}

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

function JoinPath(const A, B: string): string;
begin
  if A = '' then
    Result := B
  else if B = '' then
    Result := A
  else
    Result := IncludeTrailingPathDelimiter(A) + B;
end;

function PickUIFont: string;
begin
  {$IFDEF MSWINDOWS}
  Result := 'Microsoft YaHei UI';
  if Screen.Fonts.IndexOf(Result) < 0 then
    Result := 'Segoe UI';
  {$ELSE}
    {$IFDEF DARWIN}
    Result := 'PingFang SC';
    if Screen.Fonts.IndexOf(Result) < 0 then
      Result := 'Helvetica Neue';
    {$ELSE}
    Result := 'Noto Sans CJK SC';
    if Screen.Fonts.IndexOf(Result) < 0 then
    begin
      Result := 'WenQuanYi Micro Hei';
      if Screen.Fonts.IndexOf(Result) < 0 then
      begin
        Result := 'DejaVu Sans';
        if Screen.Fonts.IndexOf(Result) < 0 then
          Result := 'Sans';
      end;
    end;
    {$ENDIF}
  {$ENDIF}
end;

function PickMonoFont: string;
begin
  {$IFDEF MSWINDOWS}
  Result := 'Consolas';
  if Screen.Fonts.IndexOf(Result) < 0 then
    Result := 'Courier New';
  {$ELSE}
    {$IFDEF DARWIN}
    Result := 'Menlo';
    if Screen.Fonts.IndexOf(Result) < 0 then
      Result := 'Monaco';
    {$ELSE}
    Result := 'DejaVu Sans Mono';
    if Screen.Fonts.IndexOf(Result) < 0 then
    begin
      Result := 'Liberation Mono';
      if Screen.Fonts.IndexOf(Result) < 0 then
        Result := 'monospace';
    end;
    {$ENDIF}
  {$ENDIF}
end;

{ TGuiProgressSink }

procedure TGuiProgressSink.Report(Done, Total: Int64; const Stage: string);
begin
  if Form <> nil then
    Form.UpdateTransferProgress(Done, Total, Stage);
end;

{ TFormZFTStudio }

// CompareText is the pure-Pascal case-insensitive ASCII comparison. Avoid
// AnsiCompareText here: on Windows its first call inside the LCL app raises
// EOSError(6) before the RTL locale cache is warm, which aborted RefreshLocal.
function CompareDirNames(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := CompareText(List[Index1], List[Index2]);
end;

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
  FLocalMeta := TStringList.Create;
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
  FUiFont := PickUIFont;
  FMonoFont := PickMonoFont;
  ApplyFonts(Self, FUiFont, FMonoFont);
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
  FreeAndNil(FLocalMeta);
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
  AEdit.BorderStyle := bsNone;
  AEdit.AutoSize := False;
  AEdit.Color := GZFTPalette.InputBg;
  AEdit.Font.Color := GZFTPalette.Text;
end;

procedure TFormZFTStudio.ApplyButtonTheme(B: TZFlatButton);
begin
  if B = nil then Exit;
  case B.Tag of
    120: begin
      B.FillColor := GZFTPalette.Accent;
      B.HoverColor := GZFTPalette.AccentHover;
      B.DownColor := GZFTPalette.AccentDown;
      B.BorderColor := clNone;
      B.TextColor := GZFTPalette.OnAccent;
    end;
    121: begin
      B.FillColor := GZFTPalette.SurfaceAlt;
      B.HoverColor := GZFTPalette.AccentSoft;
      B.DownColor := GZFTPalette.AccentSoftHover;
      B.BorderColor := GZFTPalette.Border;
      B.TextColor := GZFTPalette.Text;
    end;
    123: begin
      B.FillColor := GZFTPalette.AccentSoft;
      B.HoverColor := GZFTPalette.AccentSoftHover;
      B.DownColor := GZFTPalette.AccentSoftHover;
      B.BorderColor := clNone;
      B.TextColor := GZFTPalette.Accent;
    end;
    124: begin
      B.FillColor := GZFTPalette.Danger;
      B.HoverColor := GZFTPalette.Danger;
      B.DownColor := GZFTPalette.Danger;
      B.BorderColor := clNone;
      B.TextColor := clWhite;
    end;
  else
    B.FillColor := GZFTPalette.Surface;
    B.HoverColor := GZFTPalette.SurfaceAlt;
    B.DownColor := GZFTPalette.AccentSoft;
    B.BorderColor := clNone;
    B.TextColor := GZFTPalette.Muted;
  end;
  B.DisabledFill := GZFTPalette.SurfaceAlt;
  B.DisabledText := GZFTPalette.Muted;
  B.CornerRadius := 10;
  B.Invalidate;
end;

procedure TFormZFTStudio.ApplyThemeTo(AControl: TControl);
var
  I: Integer;
  C: TZCard;
  PB: TZProgressBar;
  L: TLabel;
  LB: TListBox;
  M: TMemo;
  P: TPanel;
begin
  if AControl is TZFlatButton then
    ApplyButtonTheme(TZFlatButton(AControl))
  else if AControl is TZProgressBar then
  begin
    PB := TZProgressBar(AControl);
    PB.Color := GZFTPalette.SurfaceAlt;
    PB.FillColor := GZFTPalette.Accent;
    PB.BorderColor := GZFTPalette.Border;
    PB.CornerRadius := 8;
    PB.Invalidate;
  end
  else if AControl is TZCard then
  begin
    C := TZCard(AControl);
    case C.Tag of
      102: begin C.Color := GZFTPalette.Header; C.BorderColor := clNone; C.Radius := 0; end;
      104: begin
        C.Color := GZFTPalette.Accent;
        C.BorderColor := clNone;
        if C.Name = 'PnlLogo' then C.Radius := 12
        else if C.Name = 'PnlStatusDot' then C.Radius := 4
        else C.Radius := 2;
      end;
      105: begin C.Color := GZFTPalette.InputBg; C.BorderColor := GZFTPalette.Border; C.Radius := 10; end;
      140: begin C.Color := GZFTPalette.AccentSoft; C.BorderColor := clNone; C.Radius := 15; end;
      141: begin C.Color := GZFTPalette.InputBg; C.BorderColor := GZFTPalette.Border; C.Radius := 12; end;
    else
      C.Color := GZFTPalette.Surface;
      C.BorderColor := GZFTPalette.Border;
      C.Radius := 16;
    end;
    C.Invalidate;
  end
  else if AControl is TLabel then
  begin
    L := TLabel(AControl);
    L.Transparent := True;
    case L.Tag of
      110: L.Font.Color := GZFTPalette.Text;
      111: L.Font.Color := GZFTPalette.Muted;
      112: L.Font.Color := GZFTPalette.Accent;
      113: L.Font.Color := GZFTPalette.Success;
      114: L.Font.Color := GZFTPalette.Warning;
      115: L.Font.Color := GZFTPalette.Danger;
      116: L.Font.Color := clWhite;
      117: L.Font.Color := GZFTPalette.Accent;
    else
      L.Font.Color := GZFTPalette.Text;
    end;
    if L = LblProgress then L.Font.Color := GZFTPalette.Accent;
    if L = LblStatus then L.Font.Color := GZFTPalette.StatusText;
  end
  else if AControl is TEdit then
    StyleInput(TEdit(AControl))
  else if AControl is TListBox then
  begin
    LB := TListBox(AControl);
    LB.Color := GZFTPalette.InputBg;
    LB.Font.Color := GZFTPalette.Text;
    LB.BorderStyle := bsNone;
    LB.Invalidate;
  end
  else if AControl is TMemo then
  begin
    M := TMemo(AControl);
    M.Color := GZFTPalette.InputBg;
    M.Font.Color := GZFTPalette.Text;
    M.BorderStyle := bsNone;
  end
  else if AControl is TPanel then
  begin
    P := TPanel(AControl);
    case P.Tag of
      106: P.Color := GZFTPalette.Bg;
      103: P.Color := GZFTPalette.StatusBg;
      107: P.Color := GZFTPalette.Border;
    else
      P.Color := GZFTPalette.Surface;
    end;
    P.ParentBackground := False;
    P.BevelOuter := bvNone;
    P.BevelInner := bvNone;
    P.Invalidate;
  end;

  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      ApplyThemeTo(TWinControl(AControl).Controls[I]);
end;

procedure TFormZFTStudio.ApplyFonts(AControl: TControl; const AUi, AMono: string);
var
  I: Integer;
begin
  if AControl = nil then Exit;
  if AControl is TMemo then
    AControl.Font.Name := AMono
  else if (AControl is TForm) or (AControl is TLabel) or (AControl is TZFlatButton) or
    (AControl is TEdit) or (AControl is TListBox) then
    AControl.Font.Name := AUi;
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      ApplyFonts(TWinControl(AControl).Controls[I], AUi, AMono);
end;

procedure TFormZFTStudio.ApplyTheme;
begin
  SetZFTTheme(FLight);
  Color := GZFTPalette.Bg;
  ApplyThemeTo(Self);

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

  if Pos('完成', LblProgress.Caption) > 0 then
    Tone(LblProgress, GZFTPalette.Success)
  else
    Tone(LblProgress, GZFTPalette.Accent);

  if FLight then
    BtnTheme.Caption := '深色主题'
  else
    BtnTheme.Caption := '浅色主题';
end;

procedure TFormZFTStudio.DrawListRow(AList: TListBox; AIndex: Integer;
  const ARect: TRect; AState: TOwnerDrawState; const AName, AMeta: string;
  AIsDir: Boolean);
var
  C: TCanvas;
  Bg, NameColor, MetaColor, BadgeBg, BadgeFg: TColor;
  BadgeR, NameR, MetaR: TRect;
  Txt: string;
  TW, TX, TY: Integer;
begin
  if (AList = nil) or (AIndex < 0) then Exit;
  C := AList.Canvas;
  if odSelected in AState then
  begin
    Bg := GZFTPalette.AccentSoft;
    NameColor := GZFTPalette.Text;
    MetaColor := GZFTPalette.Accent;
  end
  else
  begin
    Bg := GZFTPalette.InputBg;
    NameColor := GZFTPalette.Text;
    MetaColor := GZFTPalette.Muted;
  end;
  C.Brush.Style := bsSolid;
  C.Brush.Color := Bg;
  C.Pen.Style := psClear;
  C.FillRect(ARect);
  if odSelected in AState then
  begin
    C.Brush.Color := GZFTPalette.Accent;
    C.FillRect(Types.Rect(ARect.Left, ARect.Top, ARect.Left + 4, ARect.Bottom));
  end;

  BadgeR := Types.Rect(ARect.Left + 12, ARect.Top + 8, ARect.Left + 36, ARect.Top + 30);
  if AIsDir then
  begin
    if odSelected in AState then BadgeBg := GZFTPalette.Surface
    else BadgeBg := GZFTPalette.AccentSoft;
    BadgeFg := GZFTPalette.Accent;
    Txt := 'D';
  end
  else
  begin
    BadgeBg := GZFTPalette.SurfaceAlt;
    if odSelected in AState then BadgeBg := GZFTPalette.Surface;
    BadgeFg := GZFTPalette.Muted;
    Txt := 'F';
  end;
  C.Brush.Style := bsSolid;
  C.Brush.Color := BadgeBg;
  C.Pen.Style := psClear;
  C.RoundRect(BadgeR, 10, 10);
  C.Brush.Style := bsClear;
  C.Font.Assign(AList.Font);
  C.Font.Style := [fsBold];
  C.Font.Color := BadgeFg;
  TX := BadgeR.Left + (BadgeR.Right - BadgeR.Left - C.TextWidth(Txt)) div 2;
  TY := BadgeR.Top + (BadgeR.Bottom - BadgeR.Top - C.TextHeight(Txt)) div 2;
  C.TextRect(BadgeR, TX, TY, Txt);

  C.Font.Assign(AList.Font);
  C.Font.Color := NameColor;
  TY := ARect.Top + (ARect.Bottom - ARect.Top - C.TextHeight(AName)) div 2;
  C.Font.Color := MetaColor;
  TW := C.TextWidth(AMeta);
  TX := ARect.Right - 14 - TW;
  if TX < ARect.Left + 130 then TX := ARect.Left + 130;
  NameR := Types.Rect(ARect.Left + 46, ARect.Top, TX - 12, ARect.Bottom);
  if NameR.Right < NameR.Left + 24 then NameR.Right := NameR.Left + 24;
  C.Font.Color := NameColor;
  C.TextRect(NameR, NameR.Left, TY, AName);
  C.Font.Color := MetaColor;
  MetaR := Types.Rect(TX, ARect.Top, ARect.Right - 4, ARect.Bottom);
  C.TextRect(MetaR, TX, TY, AMeta);

  C.Brush.Style := bsSolid;
  C.Brush.Color := GZFTPalette.GridLine;
  C.Pen.Style := psClear;
  C.FillRect(Types.Rect(ARect.Left + 12, ARect.Bottom - 1, ARect.Right - 12, ARect.Bottom));
  C.Brush.Style := bsClear;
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
  Base, Full, Meta, TimeText: string;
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
      Meta := '文件夹 · ' + TimeText
    else
      Meta := FormatSize(LocalFileSize(Full)) + ' · ' + TimeText;
    FLocalNames.Add(Item);
    FLocalMeta.Add(Meta);
    LstLocal.Items.Add(Item);
  end;

begin
  if (LstLocal = nil) or (FLocalNames = nil) then Exit;
  if FLocalDir = '' then FLocalDir := '.';
  EdtLocalPath.Text := FLocalDir;
  FLocalNames.Clear;
  FLocalMeta.Clear;
  LstLocal.Items.BeginUpdate;
  try
    LstLocal.Items.Clear;
    Dirs := TStringList.Create;
    Files := TStringList.Create;
    try
      Dirs.Sorted := False;
      Files.Sorted := False;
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
      Dirs.CustomSort(@CompareDirNames);
      Files.CustomSort(@CompareDirNames);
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
  LstLocal.Invalidate;
end;

procedure TFormZFTStudio.RefreshRemote;
var
  Err: string;
  I: Integer;
  E: TFTEntry;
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
      LstRemote.Items.Add(E.Name);
    end;
  finally
    LstRemote.Items.EndUpdate;
  end;
  LstRemote.Invalidate;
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

procedure TFormZFTStudio.LstLocalDrawItem(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
var
  ItemName, Meta: string;
  IsDir: Boolean;
begin
  if (Index < 0) or (Index >= LstLocal.Items.Count) then Exit;
  ItemName := LstLocal.Items[Index];
  if Index < FLocalMeta.Count then
    Meta := FLocalMeta[Index]
  else
    Meta := '';
  IsDir := (Index < FLocalNames.Count) and DirectoryExists(JoinLocal(FLocalNames[Index]));
  DrawListRow(LstLocal, Index, ARect, State, ItemName, Meta, IsDir);
end;

procedure TFormZFTStudio.LstRemoteDrawItem(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
var
  E: TFTEntry;
  Meta: string;
begin
  if (Index < 0) or (Index >= Length(FRemoteEntries)) then Exit;
  E := FRemoteEntries[Index];
  if E.MTimeUnix > 0 then
    Meta := FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(E.MTimeUnix))
  else
    Meta := '-';
  if E.IsDir then
    Meta := '文件夹 · ' + Meta
  else
    Meta := FormatSize(E.Size) + ' · ' + Meta;
  DrawListRow(LstRemote, Index, ARect, State, E.Name, Meta, E.IsDir);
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
  Base, Svr, Loc, Docs: string;
begin
  Base := CurrentDemoBase;
  Svr := JoinPath(Base, 'server_root');
  Loc := JoinPath(Base, 'local');
  Docs := JoinPath(Svr, 'docs');
  ForceDirectories(Docs);
  ForceDirectories(Loc);
  WriteTextFile(JoinPath(Docs, 'readme.txt'),
    'zFileTunnel-LF demo readme' + sLineBreak +
    'LingoFuse encrypted file tunnel' + sLineBreak +
    'AES-256-CBC + HMAC-SHA256 chunks, SHA-256 verification.' + sLineBreak);
  WriteTextFile(JoinPath(Docs, 'notes.md'),
    '# 部署笔记' + sLineBreak + sLineBreak +
    '- 服务端根目录即沙箱边界' + sLineBreak +
    '- 上传分块带 AAD，篡改即拒绝' + sLineBreak +
    '- 断点续传基于 .zft.part 临时文件' + sLineBreak);
  WriteTextFile(JoinPath(Loc, 'upload_demo.txt'),
    '来自本地工作区的上传演示文件' + sLineBreak +
    'upload via zft_studio at 2026' + sLineBreak);
  WriteTextFile(JoinPath(Loc, 'local_note.txt'),
    '本地笔记：演示上传、下载、刷新与主题切换。' + sLineBreak);
  WriteDemoBinary(JoinPath(Svr, 'demo.bin'), 256 * 1024, 3);
  WriteDemoBinary(JoinPath(Loc, 'report.bin'), 128 * 1024, 7);
  if FileExists(JoinPath(Loc, 'downloaded_readme.txt')) then
    SysUtils.DeleteFile(JoinPath(Loc, 'downloaded_readme.txt'));
  if FileExists(JoinPath(Docs, 'upload_demo.txt')) then
    SysUtils.DeleteFile(JoinPath(Docs, 'upload_demo.txt'));
  if FileExists(JoinPath(Docs, 'upload_demo.txt') + C_FT_SUFFIX_PART) then
    SysUtils.DeleteFile(JoinPath(Docs, 'upload_demo.txt') + C_FT_SUFFIX_PART);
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
  FLocalDir := JoinPath(FBaseDir, 'local');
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
  LocalUp := JoinPath(JoinPath(FBaseDir, 'local'), 'upload_demo.txt');
  RemoteUp := 'docs/upload_demo.txt';
  RemoteDown := 'docs/readme.txt';
  LocalDown := JoinPath(JoinPath(FBaseDir, 'local'), 'downloaded_readme.txt');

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
  R, WR: Windows.TRect;
  P: Windows.TPoint;
  W, H, WW, WH, OffX, OffY: Integer;
  FullBmp, Bmp: Graphics.TBitmap;
  {$ENDIF}
  Png: TPortableNetworkGraphic;
begin
  {$IFDEF MSWINDOWS}
  Windows.SetWindowPos(Handle, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  Windows.SetForegroundWindow(Handle);
  Sleep(250);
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
    FullBmp.Canvas.Brush.Color := GZFTPalette.Bg;
    FullBmp.Canvas.FillRect(Types.Rect(0, 0, WW, WH));
    // WM_PRINT renders the form and every child control, including parts
    // covered by other windows; crop to the client area afterwards.
    PaintTo(FullBmp.Canvas, 0, 0);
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
    Windows.SetWindowPos(Handle, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  end;
  {$ELSE}
  Png := TPortableNetworkGraphic.Create;
  try
    Png.SetSize(ClientWidth, ClientHeight);
    Png.Canvas.Brush.Color := GZFTPalette.Bg;
    Png.Canvas.FillRect(Types.Rect(0, 0, ClientWidth, ClientHeight));
    PaintTo(Png.Canvas, 0, 0);
    Png.SaveToFile(APath);
  finally
    Png.Free;
  end;
  {$ENDIF}
end;

end.