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

// zFileTunnel-LF Studio 3.0 (LCL / FPC).
// The complete UI is declared in zftstudio.main.lfm (standard LCL controls:
// TPanel, TLabel, TSpeedButton, TEdit, TStringGrid, TSplitter,
// TMemo, TPopupMenu). This unit only owns state, theming,
// event handling, file operations and the built-in smoke workflow.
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
  ComCtrls, Grids, DateUtils, Types, Menus, Buttons, LCLType, Clipbrd,
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  Z.Core, Z.FileTunnel.Crypto, Z.FileTunnel.Protocol,
  Z.FileTunnel.LingoFuse, Z.FileTunnel.Client, ZFTStudio.Theme;

const
  C_ZFT_STUDIO_VERSION = '3.0.0';

type
  TFormZFTStudio = class;

  TGuiProgressSink = class(TFTProgressSink)
  public
    Form: TFormZFTStudio;
    procedure Report(Done, Total: Int64; const Stage: string); override;
  end;

  TLocalItem = record
    Name: string;
    IsDir: Boolean;
    Size: Int64;
    MTime: Int64;
  end;

  TQueueItem = record
    TimeText: string;
    Name: string;
    Direction: string;
    SizeText: string;
    Status: string;
    Failed: Boolean;
  end;

  TFormZFTStudio = class(TForm)
    PnlHeader: TPanel;
    PnlMark: TPanel;
    LblMark: TLabel;
    LblBrand: TLabel;
    LblBrandSub: TLabel;
    LblTopState: TLabel;
    BtnTheme: TSpeedButton;
    PnlHeaderLine: TPanel;
    PnlBody: TPanel;
    PnlSidebar: TPanel;
    LblNavTitle: TLabel;
    BtnNavFiles: TSpeedButton;
    BtnNavQueue: TSpeedButton;
    BtnNavMcp: TSpeedButton;
    BtnNavHelp: TSpeedButton;
    PnlSideCard: TPanel;
    LblSideCardTitle: TLabel;
    LblSideCardText: TLabel;
    PnlMain: TPanel;
    PnlConnect: TPanel;
    LblServer: TLabel;
    EdtEndpoint: TEdit;
    LblUser: TLabel;
    EdtUser: TEdit;
    LblPassword: TLabel;
    EdtPassword: TEdit;
    BtnConnect: TSpeedButton;
    BtnDisconnect: TSpeedButton;
    BtnDemo: TSpeedButton;
    BtnRefreshAll: TSpeedButton;
    PnlConnectLine: TPanel;
    PnlToolbar: TPanel;
    BtnUpload: TSpeedButton;
    BtnDownload: TSpeedButton;
    BtnMkdir: TSpeedButton;
    BtnRename: TSpeedButton;
    BtnDelete: TSpeedButton;
    BtnHash: TSpeedButton;
    LblToolHint: TLabel;
    PnlToolbarLine: TPanel;
    PnlStatus: TPanel;
    LblStatus: TLabel;
    LblStatusRight: TLabel;
    PnlPages: TPanel;
    PnlPageFiles: TPanel;
    PnlQueueCard: TPanel;
    LblQueueTitle: TLabel;
    LblQueueHint: TLabel;
    GridQueue: TStringGrid;
    PnlProgTrack: TPanel;
    PnlProgFill: TPanel;
    LblProgress: TLabel;
    PnlLocal: TPanel;
    LblLocalTitle: TLabel;
    LblLocalCount: TLabel;
    EdtLocalPath: TEdit;
    BtnLocalGo: TSpeedButton;
    BtnLocalUp: TSpeedButton;
    BtnLocalRefresh: TSpeedButton;
    GridLocal: TStringGrid;
    SplitterLocal: TSplitter;
    PnlRemote: TPanel;
    LblRemoteTitle: TLabel;
    LblRemoteCount: TLabel;
    EdtRemotePath: TEdit;
    BtnRemoteGo: TSpeedButton;
    BtnRemoteUp: TSpeedButton;
    BtnRemoteRefresh: TSpeedButton;
    GridRemote: TStringGrid;
    PnlPageQueue: TPanel;
    LblQueuePageTitle: TLabel;
    LblQueuePageSub: TLabel;
    BtnClearQueue: TSpeedButton;
    GridQueueFull: TStringGrid;
    PnlLog: TPanel;
    LblLogTitle: TLabel;
    MemoLog: TMemo;
    PnlPageMcp: TPanel;
    LblMcpTitle: TLabel;
    LblMcpSub: TLabel;
    PnlMcpSide: TPanel;
    LblMcpStateTitle: TLabel;
    LblMcpState: TLabel;
    BtnCopyMcp: TSpeedButton;
    BtnRefreshMcp: TSpeedButton;
    LblMcpToolsTitle: TLabel;
    MemoMcpTools: TMemo;
    MemoMcp: TMemo;
    PnlPageHelp: TPanel;
    LblHelpTitle: TLabel;
    LblHelpSub: TLabel;
    MemoHelp: TMemo;
    MenuLocal: TPopupMenu;
    MiLocalUpload: TMenuItem;
    MiLocalRefresh: TMenuItem;
    MenuRemote: TPopupMenu;
    MiRemoteDownload: TMenuItem;
    MiRemoteMkdir: TMenuItem;
    MiRemoteRename: TMenuItem;
    MiRemoteHash: TMenuItem;
    MiRemoteDelete: TMenuItem;
    MiRemoteRefresh: TMenuItem;
    TimerAuto: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure BtnThemeClick(Sender: TObject);
    procedure BtnNavClick(Sender: TObject);
    procedure BtnConnectClick(Sender: TObject);
    procedure BtnDisconnectClick(Sender: TObject);
    procedure BtnDemoClick(Sender: TObject);
    procedure BtnRefreshAllClick(Sender: TObject);
    procedure BtnUploadClick(Sender: TObject);
    procedure BtnDownloadClick(Sender: TObject);
    procedure BtnMkdirClick(Sender: TObject);
    procedure BtnRenameClick(Sender: TObject);
    procedure BtnDeleteClick(Sender: TObject);
    procedure BtnHashClick(Sender: TObject);
    procedure BtnLocalGoClick(Sender: TObject);
    procedure BtnLocalUpClick(Sender: TObject);
    procedure BtnLocalRefreshClick(Sender: TObject);
    procedure EdtLocalPathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridLocalClick(Sender: TObject);
    procedure GridLocalDblClick(Sender: TObject);
    procedure GridLocalDrawCell(Sender: TObject; ACol, ARow: Integer;
      ARect: TRect; State: TGridDrawState);
    procedure BtnRemoteGoClick(Sender: TObject);
    procedure BtnRemoteUpClick(Sender: TObject);
    procedure BtnRemoteRefreshClick(Sender: TObject);
    procedure EdtRemotePathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridRemoteClick(Sender: TObject);
    procedure GridRemoteDblClick(Sender: TObject);
    procedure GridRemoteDrawCell(Sender: TObject; ACol, ARow: Integer;
      ARect: TRect; State: TGridDrawState);
    procedure GridQueueDrawCell(Sender: TObject; ACol, ARow: Integer;
      ARect: TRect; State: TGridDrawState);
    procedure BtnClearQueueClick(Sender: TObject);
    procedure BtnCopyMcpClick(Sender: TObject);
    procedure BtnRefreshMcpClick(Sender: TObject);
    procedure TimerAutoTimer(Sender: TObject);
  private
    FLFServer: TFTLFServer;
    FClient: TFTClient;
    FLight: Boolean;
    FLocalDir, FRemoteDir: string;
    FLocalItems: array of TLocalItem;
    FRemoteEntries: TFTEntries;
    FQueue: array of TQueueItem;
    FQueueActive: Integer;
    FActivePage: Integer;
    FUiFont, FMonoFont: string;
    FProgressSink: TGuiProgressSink;
    FTransferBusy: Boolean;
    FSmokeMode, FAutoMode, FLogPathSet: Boolean;
    FShotPath, FLogPath, FBaseDir: string;
    FAutoStep: Integer;
    FSmokePass, FSmokeFail: Integer;
    FSmokeLines: TStringList;
    function JoinLocal(const AName: string): string;
    function CombineRemote(const AName: string): string;
    function CurrentDemoBase: string;
    function EnsureDemoServer: Boolean;
    procedure ApplyTheme;
    procedure ApplyThemeTo(AControl: TControl);
    procedure ApplyButtonTheme(B: TSpeedButton);
    procedure ApplyFonts(AControl: TControl; const AUi, AMono: string);
    procedure Tone(ALabel: TLabel; AColor: TColor);
    procedure InitStaticText;
    procedure LayoutGrids;
    procedure SetupGrid(G: TStringGrid);
    procedure Log(const Line: string);
    procedure SetStatus(const AText: string; AColor: TColor);
    procedure UpdateNavState;
    procedure ShowPage(AIndex: Integer);
    procedure UpdateClientUI;
    function DoConnect: Boolean;
    procedure DoDisconnect;
    procedure RefreshLocal;
    procedure RefreshRemote;
    function SelectedLocal(out Item: TLocalItem): Boolean;
    function SelectedRemote(out Entry: TFTEntry): Boolean;
    procedure SelectLocalByName(const AName: string);
    procedure SelectRemoteByName(const AName: string);
    procedure DoUpload(const LocalPath, RemotePath: string);
    procedure DoDownload(const RemotePath, LocalPath: string);
    function DoMkdir(const RemotePath: string): Boolean;
    function DoRename(const OldPath, NewPath: string): Boolean;
    function DoRemove(const RemotePath: string; Recursive: Boolean): Boolean;
    function DoHash(const RemotePath: string; ShowDialog: Boolean): Boolean;
    procedure QueueBegin(const AName, ADirection, ASizeText: string);
    procedure QueueUpdateStatus(const AStatus: string; Failed: Boolean);
    procedure QueueFinish(const AStatus: string; Failed: Boolean);
    procedure RefreshQueueViews;
    procedure RefreshMcpText;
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

function JsonEscape(const S: string): string;
begin
  Result := StringReplace(S, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '\"', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '\r', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '\n', [rfReplaceAll]);
end;

function CompareDirNames(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := CompareText(List[Index1], List[Index2]);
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
  FQueueActive := -1;
  FActivePage := 0;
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
  SetLength(FLocalItems, 0);
  SetLength(FRemoteEntries, 0);
  SetLength(FQueue, 0);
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
  EdtLocalPath.Text := FLocalDir;
  EdtRemotePath.Text := '.';

  // Semantic tags used by the theme engine.
  LblMark.Tag := 106;
  LblBrand.Tag := 100;
  LblBrandSub.Tag := 101;
  LblTopState.Tag := 101;
  LblNavTitle.Tag := 101;
  LblSideCardTitle.Tag := 100;
  LblSideCardText.Tag := 101;
  LblLocalTitle.Tag := 100;
  LblLocalCount.Tag := 101;
  LblRemoteTitle.Tag := 100;
  LblRemoteCount.Tag := 101;
  LblQueueTitle.Tag := 100;
  LblQueueHint.Tag := 101;
  LblProgress.Tag := 102;
  LblStatus.Tag := 101;
  LblStatusRight.Tag := 101;
  LblQueuePageTitle.Tag := 100;
  LblQueuePageSub.Tag := 101;
  LblLogTitle.Tag := 100;
  LblMcpTitle.Tag := 100;
  LblMcpSub.Tag := 101;
  LblMcpStateTitle.Tag := 100;
  LblMcpState.Tag := 101;
  LblMcpToolsTitle.Tag := 100;
  LblHelpTitle.Tag := 100;
  LblHelpSub.Tag := 101;

  PnlMark.Tag := 104;
  PnlHeader.Tag := 102;
  PnlHeaderLine.Tag := 107;
  PnlSidebar.Tag := 108;
  PnlSideCard.Tag := 140;
  PnlMain.Tag := 106;
  PnlConnect.Tag := 102;
  PnlConnectLine.Tag := 107;
  PnlToolbar.Tag := 102;
  PnlToolbarLine.Tag := 107;
  PnlStatus.Tag := 103;
  PnlPages.Tag := 106;
  PnlPageFiles.Tag := 106;
  PnlQueueCard.Tag := 141;
  PnlLocal.Tag := 109;
  PnlRemote.Tag := 109;
  PnlPageQueue.Tag := 106;
  PnlLog.Tag := 109;
  PnlPageMcp.Tag := 106;
  PnlMcpSide.Tag := 109;
  PnlPageHelp.Tag := 106;

  BtnConnect.Tag := 120;
  BtnCopyMcp.Tag := 120;
  BtnUpload.Tag := 123;
  BtnDownload.Tag := 123;
  BtnDemo.Tag := 123;
  BtnDelete.Tag := 124;
  BtnTheme.Tag := 121;
  BtnNavFiles.Tag := 122;
  BtnNavQueue.Tag := 122;
  BtnNavMcp.Tag := 122;
  BtnNavHelp.Tag := 122;

  FUiFont := PickUIFont;
  FMonoFont := PickMonoFont;
  ApplyFonts(Self, FUiFont, FMonoFont);
  GridLocal.DefaultDrawing := False;
  GridRemote.DefaultDrawing := False;
  GridQueue.DefaultDrawing := False;
  GridQueueFull.DefaultDrawing := False;
  SetupGrid(GridLocal);
  SetupGrid(GridRemote);
  SetupGrid(GridQueue);
  SetupGrid(GridQueueFull);

  InitStaticText;
  ApplyTheme;
  LayoutGrids;
  ShowPage(0);
  RefreshLocal;
  UpdateClientUI;
  Log('zFileTunnel-LF Studio ' + C_ZFT_STUDIO_VERSION + ' 已就绪。');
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
  FreeAndNil(FSmokeLines);
end;

procedure TFormZFTStudio.FormResize(Sender: TObject);
begin
  LayoutGrids;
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
  CanClose := not FTransferBusy;
end;

procedure TFormZFTStudio.InitStaticText;
begin
  MemoMcpTools.Text :=
    'zft_ping        连通性、版本与服务端能力' + sLineBreak +
    'zft_list        列出远端目录条目' + sLineBreak +
    'zft_stat        查询远端文件/目录元数据' + sLineBreak +
    'zft_hash        计算远端文件 SHA-256' + sLineBreak +
    'zft_mkdir       新建远端文件夹' + sLineBreak +
    'zft_rename      重命名或移动远端条目' + sLineBreak +
    'zft_remove      删除远端文件或文件夹' + sLineBreak +
    'zft_upload      上传本地文件到远端' + sLineBreak +
    'zft_download    下载远端文件到本地';
  MemoHelp.Text :=
    '一、连接服务器' + sLineBreak +
    '1. 填写服务地址（例如 127.0.0.1:19897）、用户与口令，点击「连接」。' + sLineBreak +
    '2. 没有服务端时，点击「启动本地演示」会启动内置演示服务并自动连接。' + sLineBreak +
    sLineBreak +
    '二、文件传输与管理' + sLineBreak +
    '1. 左侧是本地工作区，右侧是远端服务器；双击文件夹进入，上方路径栏可输入路径后点击「打开」。' + sLineBreak +
    '2. 选中本地文件后点击「上传到远端」，选中远端文件后点击「下载到本地」；也可以双击文件快速传输。' + sLineBreak +
    '3. 「新建文件夹」「重命名」「删除」「校验 SHA-256」位于工具栏与右键菜单。' + sLineBreak +
    '4. 底部「最近传输」与左侧「传输队列与日志」显示每次操作的状态与完整日志。' + sLineBreak +
    sLineBreak +
    '三、Web 控制台' + sLineBreak +
    '1. 服务端启动时指定 --web=<端口>（默认 19898）；在浏览器打开对应地址即可登录 Web 控制台。' + sLineBreak +
    '2. Web 端支持与桌面端一致的目录浏览、分块上传下载、重命名、删除、SHA-256 校验与客户端下载。' + sLineBreak +
    sLineBreak +
    '四、MCP 自动化' + sLineBreak +
    '1. 安装包内附带 zft_mcp，可通过 stdio 或 HTTP 接入支持 MCP 的客户端（如 Z-AgentHub、Claude Desktop）。' + sLineBreak +
    '2. 在「MCP 与自动化」页复制接入配置；建议使用 --password-file 与 --local-root 限制本地文件范围。' + sLineBreak +
    '3. 只读场景可加 --readonly，禁止上传、下载写入、新建、重命名与删除。' + sLineBreak +
    sLineBreak +
    '五、界面与快捷键' + sLineBreak +
    '1. 右上角「深色主题 / 浅色主题」一键切换；工作区导航可切换文件、队列、MCP 与说明页。' + sLineBreak +
    '2. 路径输入框按 Enter 打开；表格支持列宽拖动；右键可执行常用文件操作。';
end;

procedure TFormZFTStudio.SetupGrid(G: TStringGrid);
begin
  if G = nil then Exit;
  G.FixedRows := 1;
  G.FixedCols := 0;
  G.RowCount := 2;
  G.DefaultDrawing := False;
end;

procedure TFormZFTStudio.LayoutGrids;
var
  W, C0, C1, C2, C3, C4: Integer;
begin
  if GridLocal = nil then Exit;
  // Local / remote file grids: 4 columns.
  W := GridLocal.ClientWidth;
  if W > 180 then
  begin
    C3 := 132; C2 := 68; C1 := 88;
    C0 := W - C1 - C2 - C3 - 6;
    if C0 < 96 then C0 := 96;
    GridLocal.ColWidths[0] := C0;
    GridLocal.ColWidths[1] := C1;
    GridLocal.ColWidths[2] := C2;
    GridLocal.ColWidths[3] := C3;
  end;
  W := GridRemote.ClientWidth;
  if W > 180 then
  begin
    C3 := 132; C2 := 68; C1 := 88;
    C0 := W - C1 - C2 - C3 - 6;
    if C0 < 96 then C0 := 96;
    GridRemote.ColWidths[0] := C0;
    GridRemote.ColWidths[1] := C1;
    GridRemote.ColWidths[2] := C2;
    GridRemote.ColWidths[3] := C3;
  end;
  // Queue grids: Time / Name / Direction / Size / Status.
  W := GridQueue.ClientWidth;
  if W > 240 then
  begin
    C0 := 78; C2 := 68; C3 := 86; C4 := 100;
    C1 := W - C0 - C2 - C3 - C4 - 8;
    if C1 < 120 then C1 := 120;
    GridQueue.ColWidths[0] := C0;
    GridQueue.ColWidths[1] := C1;
    GridQueue.ColWidths[2] := C2;
    GridQueue.ColWidths[3] := C3;
    GridQueue.ColWidths[4] := C4;
  end;
  W := GridQueueFull.ClientWidth;
  if W > 240 then
  begin
    C0 := 78; C2 := 68; C3 := 86; C4 := 100;
    C1 := W - C0 - C2 - C3 - C4 - 8;
    if C1 < 120 then C1 := 120;
    GridQueueFull.ColWidths[0] := C0;
    GridQueueFull.ColWidths[1] := C1;
    GridQueueFull.ColWidths[2] := C2;
    GridQueueFull.ColWidths[3] := C3;
    GridQueueFull.ColWidths[4] := C4;
  end;
end;

procedure TFormZFTStudio.ApplyFonts(AControl: TControl; const AUi, AMono: string);
var
  I: Integer;
begin
  if AControl = nil then Exit;
  if AControl is TForm then
    AControl.Font.Name := AUi
  else if AControl is TMemo then
  begin
    if AControl.Name = 'MemoHelp' then
      AControl.Font.Name := AUi
    else
      AControl.Font.Name := AMono;
  end
  else if (AControl is TLabel) or (AControl is TSpeedButton) or (AControl is TEdit) then
    AControl.Font.Name := AUi;
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      ApplyFonts(TWinControl(AControl).Controls[I], AUi, AMono);
end;

procedure TFormZFTStudio.Tone(ALabel: TLabel; AColor: TColor);
begin
  if ALabel <> nil then
    ALabel.Font.Color := AColor;
end;

procedure TFormZFTStudio.ApplyButtonTheme(B: TSpeedButton);
begin
  if B = nil then Exit;
  B.Transparent := False;
  B.Flat := True;
  case B.Tag of
    120:
      begin
        B.Color := GZFTPalette.Accent;
        B.Font.Color := GZFTPalette.OnAccent;
        B.Font.Style := [fsBold];
      end;
    123:
      begin
        B.Color := GZFTPalette.AccentSoft;
        B.Font.Color := GZFTPalette.Accent;
        B.Font.Style := [fsBold];
      end;
    124:
      begin
        B.Color := GZFTPalette.Danger;
        B.Font.Color := clWhite;
        B.Font.Style := [fsBold];
      end;
    130:
      begin
        B.Color := GZFTPalette.AccentSoft;
        B.Font.Color := GZFTPalette.Accent;
        B.Font.Style := [fsBold];
      end;
  else
    begin
      B.Color := GZFTPalette.ButtonBg;
      B.Font.Color := GZFTPalette.ButtonText;
      B.Font.Style := [];
    end;
  end;
  B.Invalidate;
end;

procedure TFormZFTStudio.ApplyThemeTo(AControl: TControl);
var
  I: Integer;
  L: TLabel;
  P: TPanel;
  E: TEdit;
  M: TMemo;
  G: TStringGrid;
  B: TSpeedButton;
begin
  if AControl = nil then Exit;
  if AControl is TSpeedButton then
  begin
    B := TSpeedButton(AControl);
    if (B = BtnNavFiles) or (B = BtnNavQueue) or (B = BtnNavMcp) or (B = BtnNavHelp) then
      B.Tag := 122
    else
      ApplyButtonTheme(B);
  end
  else if AControl is TLabel then
  begin
    L := TLabel(AControl);
    L.Transparent := True;
    case L.Tag of
      100: L.Font.Color := GZFTPalette.Text;
      101: L.Font.Color := GZFTPalette.Muted;
      102: L.Font.Color := GZFTPalette.Accent;
      103: L.Font.Color := GZFTPalette.Success;
      104: L.Font.Color := GZFTPalette.Warning;
      105: L.Font.Color := GZFTPalette.Danger;
      106: L.Font.Color := clWhite;
    else
      L.Font.Color := GZFTPalette.Text;
    end;
  end
  else if AControl is TEdit then
  begin
    E := TEdit(AControl);
    E.Color := GZFTPalette.InputBg;
    E.Font.Color := GZFTPalette.Text;
  end
  else if AControl is TStringGrid then
  begin
    G := TStringGrid(AControl);
    G.Color := GZFTPalette.Surface;
    G.FixedColor := GZFTPalette.SurfaceAlt;
    G.Font.Color := GZFTPalette.Text;
    G.Font.Size := 10;
    G.Invalidate;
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
      102: P.Color := GZFTPalette.Header;
      103: P.Color := GZFTPalette.StatusBg;
      104: P.Color := GZFTPalette.Accent;
      106: P.Color := GZFTPalette.Bg;
      107: P.Color := GZFTPalette.Border;
      108: P.Color := GZFTPalette.SurfaceAlt;
      109: P.Color := GZFTPalette.Surface;
      140: P.Color := GZFTPalette.AccentSoft;
      141: P.Color := GZFTPalette.SurfaceAlt;
      150: P.Color := GZFTPalette.Border;
      151: P.Color := GZFTPalette.Accent;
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

procedure TFormZFTStudio.ApplyTheme;
begin
  SetZFTTheme(FLight);
  Color := GZFTPalette.Bg;
  ApplyThemeTo(Self);
  UpdateNavState;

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
  UpdateNavState;
end;

procedure TFormZFTStudio.UpdateNavState;

  procedure StyleNav(B: TSpeedButton; Index: Integer);
  begin
    if B = nil then Exit;
    B.Transparent := False;
    B.Flat := True;
    if Index = FActivePage then
    begin
      B.Color := GZFTPalette.AccentSoft;
      B.Font.Color := GZFTPalette.Accent;
      B.Font.Style := [fsBold];
    end
    else
    begin
      B.Color := GZFTPalette.SurfaceAlt;
      B.Font.Color := GZFTPalette.ButtonText;
      B.Font.Style := [];
    end;
    B.Invalidate;
  end;

begin
  StyleNav(BtnNavFiles, 0);
  StyleNav(BtnNavQueue, 1);
  StyleNav(BtnNavMcp, 2);
  StyleNav(BtnNavHelp, 3);
end;

procedure TFormZFTStudio.ShowPage(AIndex: Integer);
begin
  if AIndex < 0 then AIndex := 0;
  if AIndex > 3 then AIndex := 3;
  FActivePage := AIndex;
  if PnlPageFiles <> nil then PnlPageFiles.Visible := AIndex = 0;
  if PnlPageQueue <> nil then PnlPageQueue.Visible := AIndex = 1;
  if PnlPageMcp <> nil then PnlPageMcp.Visible := AIndex = 2;
  if PnlPageHelp <> nil then PnlPageHelp.Visible := AIndex = 3;
  if AIndex = 1 then RefreshQueueViews;
  if AIndex = 2 then RefreshMcpText;
  UpdateNavState;
end;

procedure TFormZFTStudio.Log(const Line: string);
begin
  if MemoLog <> nil then
  begin
    MemoLog.Lines.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + Line);
    if MemoLog.Lines.Count > 500 then
      MemoLog.Lines.Delete(0);
    MemoLog.SelStart := Length(MemoLog.Text);
  end;
end;

procedure TFormZFTStudio.SetStatus(const AText: string; AColor: TColor);
begin
  if LblStatus = nil then Exit;
  LblStatus.Caption := AText;
  if AColor = clNone then
    Tone(LblStatus, GZFTPalette.StatusText)
  else
    Tone(LblStatus, AColor);
end;

procedure TFormZFTStudio.UpdateClientUI;
var
  Connected, RO: Boolean;
begin
  Connected := (FClient <> nil) and FClient.Authenticated;
  RO := Connected and FClient.ServerReadOnly;

  BtnConnect.Enabled := (not Connected) and (not FTransferBusy);
  BtnDisconnect.Enabled := Connected and (not FTransferBusy);
  BtnDemo.Enabled := not FTransferBusy;
  BtnRefreshAll.Enabled := not FTransferBusy;
  BtnUpload.Enabled := Connected and (not RO) and (not FTransferBusy);
  BtnDownload.Enabled := Connected and (not FTransferBusy);
  BtnMkdir.Enabled := Connected and (not RO) and (not FTransferBusy);
  BtnRename.Enabled := Connected and (not RO) and (not FTransferBusy);
  BtnDelete.Enabled := Connected and (not RO) and (not FTransferBusy);
  BtnHash.Enabled := Connected and (not FTransferBusy);
  BtnLocalGo.Enabled := not FTransferBusy;
  BtnLocalUp.Enabled := not FTransferBusy;
  BtnLocalRefresh.Enabled := not FTransferBusy;
  BtnRemoteGo.Enabled := Connected and (not FTransferBusy);
  BtnRemoteUp.Enabled := Connected and (not FTransferBusy);
  BtnRemoteRefresh.Enabled := Connected and (not FTransferBusy);
  EdtLocalPath.Enabled := not FTransferBusy;
  EdtRemotePath.Enabled := Connected and (not FTransferBusy);

  if Connected then
  begin
    LblTopState.Caption := '● 已连接 ' + FClient.ServerLabel;
    Tone(LblTopState, GZFTPalette.Success);
    if RO then
      LblSideCardText.Caption := Format('已连接 %s' + sLineBreak + '权限：只读' +
        sLineBreak + '分块：%s' + sLineBreak + '用户：%s',
        [FClient.ServerLabel, FormatSize(FClient.ServerChunkSize), FClient.User])
    else
      LblSideCardText.Caption := Format('已连接 %s' + sLineBreak + '权限：读写' +
        sLineBreak + '分块：%s' + sLineBreak + '用户：%s',
        [FClient.ServerLabel, FormatSize(FClient.ServerChunkSize), FClient.User]);
  end
  else
  begin
    if (FLFServer <> nil) and FLFServer.Started then
    begin
      LblTopState.Caption := '● 本地演示服务运行中';
      Tone(LblTopState, GZFTPalette.Warning);
    end
    else
    begin
      LblTopState.Caption := '● 未连接';
      Tone(LblTopState, GZFTPalette.Muted);
    end;
    LblSideCardText.Caption := '尚未连接服务器。可填写地址后连接，或点击「启动本地演示」快速体验。';
  end;
  if MemoMcp <> nil then RefreshMcpText;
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
        'zft_studio-demo', C_FT_APP_DEFAULT, 64 * 1024);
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
  App := C_FT_APP_DEFAULT;
  User := Trim(EdtUser.Text);
  Pwd := EdtPassword.Text;
  if Endpoint = '' then
  begin
    Log('连接失败：服务地址为空');
    SetStatus('请填写服务地址', GZFTPalette.Danger);
    Exit;
  end;
  if User = '' then User := 'user';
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
  FRemoteDir := '';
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
  if GridRemote <> nil then
  begin
    GridRemote.RowCount := 2;
    GridRemote.Cells[0, 0] := '名称';
    GridRemote.Cells[1, 0] := '大小';
    GridRemote.Cells[2, 0] := '类型';
    GridRemote.Cells[3, 0] := '修改时间';
    GridRemote.Cells[0, 1] := '';
    GridRemote.Cells[1, 1] := '';
    GridRemote.Cells[2, 1] := '';
    GridRemote.Cells[3, 1] := '';
    GridRemote.Invalidate;
  end;
  FRemoteDir := '';
  if EdtRemotePath <> nil then EdtRemotePath.Text := '.';
  if LblRemoteCount <> nil then LblRemoteCount.Caption := '未连接';
  UpdateClientUI;
  ApplyTheme;
end;

procedure TFormZFTStudio.RefreshLocal;
var
  SR: TSearchRec;
  Full, TimeText: string;
  Dirs, Files: TStringList;
  I, Row: Integer;
  Age: LongInt;
  Item: TLocalItem;

  procedure AddLocalItem(const AName: string; AIsDir: Boolean);
  var
    It: TLocalItem;
    FullPath: string;
    AgeV: LongInt;
  begin
    FullPath := JoinLocal(AName);
    It.Name := AName;
    It.IsDir := AIsDir;
    It.Size := 0;
    It.MTime := 0;
    AgeV := SysUtils.FileAge(FullPath);
    if AgeV > 0 then
      It.MTime := DateTimeToUnix(FileDateToDateTime(AgeV));
    if (not AIsDir) and FileExists(FullPath) then
      It.Size := LocalFileSize(FullPath);
    SetLength(FLocalItems, Length(FLocalItems) + 1);
    FLocalItems[High(FLocalItems)] := It;
  end;

begin
  if (GridLocal = nil) or (EdtLocalPath = nil) then Exit;
  if FLocalDir = '' then FLocalDir := '.';
  EdtLocalPath.Text := FLocalDir;
  SetLength(FLocalItems, 0);
  GridLocal.RowCount := 2;
  GridLocal.Cells[0, 0] := '名称';
  GridLocal.Cells[1, 0] := '大小';
  GridLocal.Cells[2, 0] := '类型';
  GridLocal.Cells[3, 0] := '修改时间';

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
      Full := JoinLocal(Dirs[I]);
      if DirectoryExists(Full) then
        AddLocalItem(Dirs[I], True);
    end;
    for I := 0 to Files.Count - 1 do
    begin
      Full := JoinLocal(Files[I]);
      if FileExists(Full) then
        AddLocalItem(Files[I], False);
    end;
  finally
    Dirs.Free;
    Files.Free;
  end;

  if Length(FLocalItems) = 0 then
  begin
    GridLocal.RowCount := 2;
    GridLocal.Cells[0, 1] := '（此目录为空）';
    GridLocal.Cells[1, 1] := '';
    GridLocal.Cells[2, 1] := '';
    GridLocal.Cells[3, 1] := '';
  end
  else
  begin
    GridLocal.RowCount := Length(FLocalItems) + 1;
    for I := 0 to High(FLocalItems) do
    begin
      Item := FLocalItems[I];
      Row := I + 1;
      GridLocal.Cells[0, Row] := Item.Name;
      if Item.IsDir then
        GridLocal.Cells[1, Row] := '-'
      else
        GridLocal.Cells[1, Row] := FormatSize(Item.Size);
      if Item.IsDir then
        GridLocal.Cells[2, Row] := '文件夹'
      else
        GridLocal.Cells[2, Row] := '文件';
      if Item.MTime > 0 then
        TimeText := FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(Item.MTime))
      else
        TimeText := '-';
      GridLocal.Cells[3, Row] := TimeText;
    end;
  end;
  LblLocalCount.Caption := Format('%d 项', [Length(FLocalItems)]);
  GridLocal.Row := 1;
  GridLocal.Invalidate;
end;

procedure TFormZFTStudio.RefreshRemote;
var
  Err: string;
  I, Row: Integer;
  E: TFTEntry;
  TimeText: string;
begin
  if (GridRemote = nil) or (EdtRemotePath = nil) then Exit;
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    SetLength(FRemoteEntries, 0);
    GridRemote.RowCount := 2;
    GridRemote.Cells[0, 0] := '名称';
    GridRemote.Cells[1, 0] := '大小';
    GridRemote.Cells[2, 0] := '类型';
    GridRemote.Cells[3, 0] := '修改时间';
    GridRemote.Cells[0, 1] := '';
    GridRemote.Cells[1, 1] := '';
    GridRemote.Cells[2, 1] := '';
    GridRemote.Cells[3, 1] := '';
    EdtRemotePath.Text := '.';
    LblRemoteCount.Caption := '未连接';
    GridRemote.Invalidate;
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
    GridRemote.RowCount := 2;
    GridRemote.Cells[0, 1] := '（读取失败）';
    GridRemote.Cells[1, 1] := '';
    GridRemote.Cells[2, 1] := '';
    GridRemote.Cells[3, 1] := '';
    LblRemoteCount.Caption := '0 项';
    GridRemote.Invalidate;
    Exit;
  end;
  GridRemote.RowCount := Length(FRemoteEntries) + 2;
  if Length(FRemoteEntries) = 0 then
  begin
    GridRemote.RowCount := 2;
    GridRemote.Cells[0, 1] := '（此目录为空）';
    GridRemote.Cells[1, 1] := '';
    GridRemote.Cells[2, 1] := '';
    GridRemote.Cells[3, 1] := '';
  end
  else
  begin
    GridRemote.RowCount := Length(FRemoteEntries) + 1;
    for I := 0 to High(FRemoteEntries) do
    begin
      E := FRemoteEntries[I];
      Row := I + 1;
      GridRemote.Cells[0, Row] := E.Name;
      if E.IsDir then
        GridRemote.Cells[1, Row] := '-'
      else
        GridRemote.Cells[1, Row] := FormatSize(E.Size);
      if E.IsDir then
        GridRemote.Cells[2, Row] := '文件夹'
      else
        GridRemote.Cells[2, Row] := '文件';
      if E.MTimeUnix > 0 then
        TimeText := FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(E.MTimeUnix))
      else
        TimeText := '-';
      GridRemote.Cells[3, Row] := TimeText;
    end;
  end;
  LblRemoteCount.Caption := Format('%d 项', [Length(FRemoteEntries)]);
  GridRemote.Row := 1;
  GridRemote.Invalidate;
  SetStatus(Format('远端目录 %s：%d 项', [EdtRemotePath.Text, Length(FRemoteEntries)]), clNone);
end;

function TFormZFTStudio.SelectedLocal(out Item: TLocalItem): Boolean;
var
  Idx: Integer;
begin
  Result := False;
  FillChar(Item, SizeOf(Item), 0);
  if (GridLocal = nil) or (Length(FLocalItems) = 0) then Exit;
  Idx := GridLocal.Row - 1;
  if (Idx < 0) or (Idx >= Length(FLocalItems)) then Exit;
  Item := FLocalItems[Idx];
  Result := True;
end;

function TFormZFTStudio.SelectedRemote(out Entry: TFTEntry): Boolean;
var
  Idx: Integer;
begin
  Result := False;
  FillChar(Entry, SizeOf(Entry), 0);
  if (GridRemote = nil) or (Length(FRemoteEntries) = 0) then Exit;
  Idx := GridRemote.Row - 1;
  if (Idx < 0) or (Idx >= Length(FRemoteEntries)) then Exit;
  Entry := FRemoteEntries[Idx];
  Result := True;
end;

procedure TFormZFTStudio.SelectLocalByName(const AName: string);
var
  I: Integer;
begin
  if GridLocal = nil then Exit;
  for I := 0 to High(FLocalItems) do
    if CompareText(FLocalItems[I].Name, AName) = 0 then
    begin
      GridLocal.Row := I + 1;
      GridLocal.Invalidate;
      Exit;
    end;
end;

procedure TFormZFTStudio.SelectRemoteByName(const AName: string);
var
  I: Integer;
begin
  if GridRemote = nil then Exit;
  for I := 0 to High(FRemoteEntries) do
    if CompareText(FRemoteEntries[I].Name, AName) = 0 then
    begin
      GridRemote.Row := I + 1;
      GridRemote.Invalidate;
      Exit;
    end;
end;

procedure TFormZFTStudio.QueueBegin(const AName, ADirection, ASizeText: string);
var
  Q: TQueueItem;
begin
  Q.TimeText := FormatDateTime('hh:nn:ss', Now);
  Q.Name := AName;
  Q.Direction := ADirection;
  Q.SizeText := ASizeText;
  Q.Status := '进行中 0%';
  Q.Failed := False;
  SetLength(FQueue, Length(FQueue) + 1);
  FQueue[High(FQueue)] := Q;
  FQueueActive := High(FQueue);
  RefreshQueueViews;
end;

procedure TFormZFTStudio.QueueUpdateStatus(const AStatus: string; Failed: Boolean);
var
  Row: Integer;
begin
  if (FQueueActive < 0) or (FQueueActive >= Length(FQueue)) then Exit;
  FQueue[FQueueActive].Status := AStatus;
  FQueue[FQueueActive].Failed := Failed;
  Row := FQueueActive + 1;
  if (GridQueue <> nil) and (Row < GridQueue.RowCount) and (Row > 0) then
    GridQueue.Cells[4, Row] := AStatus;
  if (GridQueueFull <> nil) and (Row < GridQueueFull.RowCount) and (Row > 0) then
    GridQueueFull.Cells[4, Row] := AStatus;
  if GridQueue <> nil then GridQueue.Invalidate;
  if GridQueueFull <> nil then GridQueueFull.Invalidate;
end;

procedure TFormZFTStudio.QueueFinish(const AStatus: string; Failed: Boolean);
begin
  QueueUpdateStatus(AStatus, Failed);
  FQueueActive := -1;
end;

procedure TFormZFTStudio.RefreshQueueViews;

  procedure FillQueue(G: TStringGrid; MaxRows: Integer);
  var
    I, StartIdx, Row: Integer;
  begin
    if G = nil then Exit;
    G.RowCount := 2;
    G.Cells[0, 0] := '时间';
    G.Cells[1, 0] := '文件';
    G.Cells[2, 0] := '方向';
    G.Cells[3, 0] := '大小';
    G.Cells[4, 0] := '状态';
    if Length(FQueue) = 0 then
    begin
      G.Cells[0, 1] := '（暂无传输任务）';
      G.Cells[1, 1] := '';
      G.Cells[2, 1] := '';
      G.Cells[3, 1] := '';
      G.Cells[4, 1] := '';
      G.Invalidate;
      Exit;
    end;
    StartIdx := 0;
    if (MaxRows > 0) and (Length(FQueue) > MaxRows) then
      StartIdx := Length(FQueue) - MaxRows;
    G.RowCount := Length(FQueue) - StartIdx + 1;
    for I := StartIdx to High(FQueue) do
    begin
      Row := I - StartIdx + 1;
      G.Cells[0, Row] := FQueue[I].TimeText;
      G.Cells[1, Row] := FQueue[I].Name;
      G.Cells[2, Row] := FQueue[I].Direction;
      G.Cells[3, Row] := FQueue[I].SizeText;
      G.Cells[4, Row] := FQueue[I].Status;
    end;
    G.Invalidate;
  end;

begin
  FillQueue(GridQueue, 2);
  FillQueue(GridQueueFull, 0);
end;

procedure TFormZFTStudio.UpdateTransferProgress(Done, Total: Int64; const Stage: string);
var
  Pct: Integer;
  St: string;
begin
  if Total <= 0 then Pct := 100 else Pct := Integer((Done * 100) div Total);
  if Pct < 0 then Pct := 0;
  if Pct > 100 then Pct := 100;
  if (PnlProgTrack <> nil) and (PnlProgFill <> nil) then
  begin
    if PnlProgTrack.ClientWidth > 0 then
      PnlProgFill.Width := (PnlProgTrack.ClientWidth * Pct) div 100
    else
      PnlProgFill.Width := 0;
    if Stage = '失败' then
      PnlProgFill.Color := GZFTPalette.Danger
    else
      PnlProgFill.Color := GZFTPalette.Accent;
  end;
  if LblProgress <> nil then
  begin
    LblProgress.Caption := Format('%s · %d%%（%s / %s）',
      [Stage, Pct, FormatSize(Done), FormatSize(Total)]);
    if Stage = '完成' then
      Tone(LblProgress, GZFTPalette.Success)
    else
      Tone(LblProgress, GZFTPalette.Accent);
  end;
  if (FQueueActive >= 0) and (Stage <> '完成') then
  begin
    St := Format('%s %d%%', [Stage, Pct]);
    QueueUpdateStatus(St, False);
  end;
  Application.ProcessMessages;
end;

procedure TFormZFTStudio.DoUpload(const LocalPath, RemotePath: string);
var
  Err, QName: string;
  Size: Int64;
  Idx: Integer;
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
  Size := LocalFileSize(LocalPath);
  QName := ExtractFileName(LocalPath);
  FTransferBusy := True;
  UpdateClientUI;
  try
    LblProgress.Caption := '准备上传';
    PnlProgFill.Width := 0;
    PnlProgFill.Color := GZFTPalette.Accent;
    QueueBegin(QName, '上传', FormatSize(Size));
    Log('开始上传: ' + LocalPath + ' -> ' + RemotePath);
    SetStatus('正在上传 ' + QName, GZFTPalette.Accent);
    Application.ProcessMessages;
    if FClient.UploadFile(LocalPath, RemotePath, True, True, FProgressSink, Err) then
    begin
      Log(Format('上传成功: %s -> %s（%s）', [LocalPath, RemotePath, FormatSize(Size)]));
      UpdateTransferProgress(1, 1, '完成');
      QueueFinish('完成', False);
      SetStatus('上传完成：' + RemotePath, GZFTPalette.Success);
      RefreshRemote;
      SelectRemoteByName(ExtractFileName(RemotePath));
    end
    else
    begin
      Log('上传失败 [' + FClient.LastCode + ']: ' + Err);
      QueueFinish('失败：' + Err, True);
      SetStatus('上传失败：' + Err, GZFTPalette.Danger);
      Tone(LblProgress, GZFTPalette.Danger);
    end;
  finally
    FTransferBusy := False;
    UpdateClientUI;
  end;
  Idx := 0;
  if Idx = 0 then ;
end;

procedure TFormZFTStudio.DoDownload(const RemotePath, LocalPath: string);
var
  Err, QName: string;
begin
  if FTransferBusy then Exit;
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    Log('下载失败：尚未连接');
    SetStatus('请先连接服务端', GZFTPalette.Danger);
    Exit;
  end;
  QName := ExtractFileName(LocalPath);
  FTransferBusy := True;
  UpdateClientUI;
  try
    LblProgress.Caption := '准备下载';
    PnlProgFill.Width := 0;
    PnlProgFill.Color := GZFTPalette.Accent;
    QueueBegin(QName, '下载', '—');
    Log('开始下载: ' + RemotePath + ' -> ' + LocalPath);
    SetStatus('正在下载 ' + RemotePath, GZFTPalette.Accent);
    Application.ProcessMessages;
    if FClient.DownloadFile(RemotePath, LocalPath, True, True, FProgressSink, Err) then
    begin
      Log(Format('下载成功: %s -> %s（%s）', [RemotePath, LocalPath, FormatSize(LocalFileSize(LocalPath))]));
      UpdateTransferProgress(1, 1, '完成');
      QueueFinish('完成', False);
      SetStatus('下载完成：' + QName, GZFTPalette.Success);
      RefreshLocal;
      SelectLocalByName(QName);
    end
    else
    begin
      Log('下载失败 [' + FClient.LastCode + ']: ' + Err);
      QueueFinish('失败：' + Err, True);
      SetStatus('下载失败：' + Err, GZFTPalette.Danger);
      Tone(LblProgress, GZFTPalette.Danger);
    end;
  finally
    FTransferBusy := False;
    UpdateClientUI;
  end;
end;

function TFormZFTStudio.DoMkdir(const RemotePath: string): Boolean;
var
  Err: string;
begin
  Result := False;
  if (FClient = nil) or (not FClient.Authenticated) then Exit;
  if FClient.Mkdir(RemotePath, Err) then
  begin
    Log('新建远端文件夹: ' + RemotePath);
    SetStatus('已新建文件夹：' + RemotePath, GZFTPalette.Success);
    RefreshRemote;
    SelectRemoteByName(ExtractFileName(RemotePath));
    Result := True;
  end
  else
  begin
    Log('新建文件夹失败 [' + FClient.LastCode + ']: ' + Err);
    SetStatus('新建文件夹失败：' + Err, GZFTPalette.Danger);
  end;
end;

function TFormZFTStudio.DoRename(const OldPath, NewPath: string): Boolean;
var
  Err: string;
begin
  Result := False;
  if (FClient = nil) or (not FClient.Authenticated) then Exit;
  if FClient.Rename(OldPath, NewPath, Err) then
  begin
    Log('重命名: ' + OldPath + ' -> ' + NewPath);
    SetStatus('已重命名：' + ExtractFileName(NewPath), GZFTPalette.Success);
    RefreshRemote;
    SelectRemoteByName(ExtractFileName(NewPath));
    Result := True;
  end
  else
  begin
    Log('重命名失败 [' + FClient.LastCode + ']: ' + Err);
    SetStatus('重命名失败：' + Err, GZFTPalette.Danger);
  end;
end;

function TFormZFTStudio.DoRemove(const RemotePath: string; Recursive: Boolean): Boolean;
var
  Err: string;
begin
  Result := False;
  if (FClient = nil) or (not FClient.Authenticated) then Exit;
  if FClient.Remove(RemotePath, Recursive, Err) then
  begin
    Log('删除远端: ' + RemotePath + BoolToStr(Recursive, '（递归）', ''));
    SetStatus('已删除：' + RemotePath, GZFTPalette.Success);
    RefreshRemote;
    Result := True;
  end
  else
  begin
    Log('删除失败 [' + FClient.LastCode + ']: ' + Err);
    SetStatus('删除失败：' + Err, GZFTPalette.Danger);
  end;
end;

function TFormZFTStudio.DoHash(const RemotePath: string; ShowDialog: Boolean): Boolean;
var
  HashHex, Err: string;
  Size: Int64;
begin
  Result := False;
  if (FClient = nil) or (not FClient.Authenticated) then Exit;
  if not FClient.HashFile(RemotePath, HashHex, Size, Err) then
  begin
    Log('SHA-256 失败 [' + FClient.LastCode + ']: ' + Err);
    SetStatus('SHA-256 计算失败：' + Err, GZFTPalette.Danger);
    Exit;
  end;
  Log(Format('SHA-256 %s = %s（%d 字节）', [RemotePath, HashHex, Size]));
  SetStatus('SHA-256 已计算：' + ExtractFileName(RemotePath), GZFTPalette.Success);
  if ShowDialog then
    MessageDlg('SHA-256 校验结果' + sLineBreak + sLineBreak +
      '文件：' + RemotePath + sLineBreak +
      '大小：' + FormatSize(Size) + '（' + IntToStr(Size) + ' 字节）' + sLineBreak +
      'SHA-256：' + sLineBreak + HashHex,
      mtInformation, [mbOK], 0);
  Result := True;
end;

procedure TFormZFTStudio.BtnThemeClick(Sender: TObject);
begin
  FLight := not FLight;
  ApplyTheme;
  UpdateClientUI;
  Log('主题已切换为：' + BoolToStr(FLight, '浅色', '深色'));
end;

procedure TFormZFTStudio.BtnNavClick(Sender: TObject);
begin
  if Sender = BtnNavFiles then
    ShowPage(0)
  else if Sender = BtnNavQueue then
    ShowPage(1)
  else if Sender = BtnNavMcp then
    ShowPage(2)
  else if Sender = BtnNavHelp then
    ShowPage(3);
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

procedure TFormZFTStudio.BtnDemoClick(Sender: TObject);
begin
  if EnsureDemoServer then
  begin
    Log('尝试连接本地演示服务...');
    DoConnect;
  end;
end;

procedure TFormZFTStudio.BtnRefreshAllClick(Sender: TObject);
begin
  RefreshLocal;
  if (FClient <> nil) and FClient.Authenticated then
    RefreshRemote;
  SetStatus('本地与远端目录已刷新', GZFTPalette.Success);
end;

procedure TFormZFTStudio.BtnUploadClick(Sender: TObject);
var
  Item: TLocalItem;
  Full: string;
begin
  if not SelectedLocal(Item) then
  begin
    Log('请先在本地表格中选择一个文件');
    SetStatus('请先选择本地文件', GZFTPalette.Warning);
    Exit;
  end;
  if Item.IsDir then
  begin
    Log('选中的是目录：请双击进入后再选择文件');
    SetStatus('请选择文件（不是目录）', GZFTPalette.Warning);
    Exit;
  end;
  Full := JoinLocal(Item.Name);
  DoUpload(Full, CombineRemote(Item.Name));
end;

procedure TFormZFTStudio.BtnDownloadClick(Sender: TObject);
var
  E: TFTEntry;
begin
  if not SelectedRemote(E) then
  begin
    Log('请先在服务器表格中选择一个文件');
    SetStatus('请先选择服务器文件', GZFTPalette.Warning);
    Exit;
  end;
  if E.IsDir then
  begin
    Log('选中的是目录：请双击进入后再选择文件');
    SetStatus('请选择文件（不是目录）', GZFTPalette.Warning);
    Exit;
  end;
  DoDownload(CombineRemote(E.Name), JoinLocal(E.Name));
end;

procedure TFormZFTStudio.BtnMkdirClick(Sender: TObject);
var
  FolderName: string;
begin
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    Log('新建文件夹失败：尚未连接');
    SetStatus('请先连接服务端', GZFTPalette.Danger);
    Exit;
  end;
  if FClient.ServerReadOnly then
  begin
    SetStatus('当前连接为只读，不能新建文件夹', GZFTPalette.Warning);
    Exit;
  end;
  FolderName := '';
  if not InputQuery('新建文件夹', '请输入远端文件夹名称：', FolderName) then Exit;
  FolderName := Trim(FolderName);
  if (FolderName = '') or (Pos('/', FolderName) > 0) or (Pos('\', FolderName) > 0) or (FolderName = '.') or (FolderName = '..') then
  begin
    SetStatus('文件夹名称无效', GZFTPalette.Warning);
    Exit;
  end;
  DoMkdir(CombineRemote(FolderName));
end;

procedure TFormZFTStudio.BtnRenameClick(Sender: TObject);
var
  E: TFTEntry;
  NewName: string;
begin
  if not SelectedRemote(E) then
  begin
    SetStatus('请先选择远端条目', GZFTPalette.Warning);
    Exit;
  end;
  if (FClient = nil) or (not FClient.Authenticated) or FClient.ServerReadOnly then
  begin
    SetStatus('当前连接不能重命名', GZFTPalette.Warning);
    Exit;
  end;
  NewName := E.Name;
  if not InputQuery('重命名', '请输入新名称：', NewName) then Exit;
  NewName := Trim(NewName);
  if (NewName = '') or (Pos('/', NewName) > 0) or (Pos('\', NewName) > 0) or
    (NewName = '.') or (NewName = '..') then
  begin
    SetStatus('名称无效', GZFTPalette.Warning);
    Exit;
  end;
  if NewName = E.Name then Exit;
  DoRename(CombineRemote(E.Name), CombineRemote(NewName));
end;

procedure TFormZFTStudio.BtnDeleteClick(Sender: TObject);
var
  E: TFTEntry;
  Target: string;
begin
  if not SelectedRemote(E) then
  begin
    SetStatus('请先选择远端条目', GZFTPalette.Warning);
    Exit;
  end;
  if (FClient = nil) or (not FClient.Authenticated) or FClient.ServerReadOnly then
  begin
    SetStatus('当前连接不能删除', GZFTPalette.Warning);
    Exit;
  end;
  Target := CombineRemote(E.Name);
  if MessageDlg('确定删除 ' + Target + ' 吗？' +
    BoolToStr(E.IsDir, sLineBreak + '该文件夹及其内容将被递归删除。', ''),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  DoRemove(Target, E.IsDir);
end;

procedure TFormZFTStudio.BtnHashClick(Sender: TObject);
var
  E: TFTEntry;
begin
  if not SelectedRemote(E) then
  begin
    SetStatus('请先选择远端文件', GZFTPalette.Warning);
    Exit;
  end;
  if E.IsDir then
  begin
    SetStatus('请选择文件（不是目录）', GZFTPalette.Warning);
    Exit;
  end;
  DoHash(CombineRemote(E.Name), True);
end;

procedure TFormZFTStudio.BtnLocalGoClick(Sender: TObject);
var
  P: string;
begin
  P := Trim(EdtLocalPath.Text);
  if P = '' then P := '.';
  P := ExpandFileName(P);
  if not DirectoryExists(P) then
  begin
    SetStatus('本地目录不存在：' + P, GZFTPalette.Danger);
    EdtLocalPath.Text := FLocalDir;
    Exit;
  end;
  FLocalDir := P;
  RefreshLocal;
  SetStatus('本地目录：' + FLocalDir, clNone);
end;

procedure TFormZFTStudio.BtnLocalUpClick(Sender: TObject);
var
  ParentDir: string;
begin
  if (FLocalDir = '') or (FLocalDir = '.') then Exit;
  ParentDir := ExtractFileDir(ExcludeTrailingPathDelimiter(ExpandFileName(FLocalDir)));
  if ParentDir = '' then ParentDir := '.';
  if ParentDir = FLocalDir then Exit;
  FLocalDir := ParentDir;
  RefreshLocal;
end;

procedure TFormZFTStudio.BtnLocalRefreshClick(Sender: TObject);
begin
  RefreshLocal;
  SetStatus('本地目录已刷新：' + FLocalDir, clNone);
end;

procedure TFormZFTStudio.EdtLocalPathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    BtnLocalGoClick(nil);
  end;
end;

procedure TFormZFTStudio.GridLocalClick(Sender: TObject);
var
  Item: TLocalItem;
begin
  if SelectedLocal(Item) then
  begin
    if Item.IsDir then
      SetStatus('本地文件夹：' + Item.Name, clNone)
    else
      SetStatus(Format('本地文件：%s · %s', [Item.Name, FormatSize(Item.Size)]), clNone);
  end;
end;

procedure TFormZFTStudio.GridLocalDblClick(Sender: TObject);
var
  Item: TLocalItem;
  Full: string;
begin
  if not SelectedLocal(Item) then Exit;
  Full := JoinLocal(Item.Name);
  if Item.IsDir then
  begin
    FLocalDir := Full;
    RefreshLocal;
  end
  else if FileExists(Full) then
    DoUpload(Full, CombineRemote(Item.Name));
end;

procedure TFormZFTStudio.GridLocalDrawCell(Sender: TObject; ACol, ARow: Integer;
  ARect: TRect; State: TGridDrawState);
var
  G: TStringGrid;
  C: TCanvas;
  S: string;
  Bg, Fg: TColor;
  R2, Badge: TRect;
  Item: TLocalItem;
  IsSel: Boolean;
begin
  G := TStringGrid(Sender);
  C := G.Canvas;
  if ARow = 0 then
  begin
    C.Brush.Color := GZFTPalette.SurfaceAlt;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Color := GZFTPalette.Text;
    C.Font.Style := [fsBold];
    case ACol of
      0: S := '名称'; 1: S := '大小'; 2: S := '类型'; else S := '修改时间';
    end;
    R2 := ARect; InflateRect(R2, -10, 0);
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(S)) div 2, S);
    C.Brush.Color := GZFTPalette.Border;
    C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
    Exit;
  end;
  if (ARow - 1 < 0) or (ARow - 1 >= Length(FLocalItems)) then
  begin
    C.Brush.Color := GZFTPalette.Surface;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Style := [];
    C.Font.Color := GZFTPalette.Muted;
    if ACol = 0 then
    begin
      R2 := ARect; InflateRect(R2, -10, 0);
      C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(G.Cells[0, ARow])) div 2, G.Cells[0, ARow]);
    end;
    Exit;
  end;
  Item := FLocalItems[ARow - 1];
  IsSel := ARow = G.Row;
  if IsSel then Bg := GZFTPalette.SelectionBg
  else if Odd(ARow - 1) then Bg := GZFTPalette.RowAlt
  else Bg := GZFTPalette.Surface;
  C.Brush.Color := Bg;
  C.FillRect(ARect);
  C.Font.Assign(G.Font);
  C.Font.Style := [];
  if ACol = 0 then
  begin
    if Item.IsDir then
    begin
      Badge := Types.Rect(ARect.Left + 10, ARect.Top + 5, ARect.Left + 30, ARect.Bottom - 5);
      C.Brush.Color := GZFTPalette.AccentSoft;
      C.Pen.Style := psClear;
      C.RoundRect(Badge, 7, 7);
      C.Brush.Style := bsClear;
      C.Font.Style := [fsBold];
      C.Font.Color := GZFTPalette.Accent;
      C.TextRect(Badge, Badge.Left + (Badge.Right - Badge.Left - C.TextWidth('D')) div 2,
        Badge.Top + (Badge.Bottom - Badge.Top - C.TextHeight('D')) div 2, 'D');
    end
    else
    begin
      Badge := Types.Rect(ARect.Left + 10, ARect.Top + 5, ARect.Left + 30, ARect.Bottom - 5);
      C.Brush.Color := GZFTPalette.SurfaceAlt;
      C.Pen.Style := psClear;
      C.RoundRect(Badge, 7, 7);
      C.Brush.Style := bsClear;
      C.Font.Style := [fsBold];
      C.Font.Color := GZFTPalette.Muted;
      C.TextRect(Badge, Badge.Left + (Badge.Right - Badge.Left - C.TextWidth('F')) div 2,
        Badge.Top + (Badge.Bottom - Badge.Top - C.TextHeight('F')) div 2, 'F');
    end;
    C.Font.Style := [];
    if IsSel or Item.IsDir then Fg := GZFTPalette.Text else Fg := GZFTPalette.Text;
    C.Font.Color := Fg;
    R2 := Types.Rect(ARect.Left + 38, ARect.Top, ARect.Right - 8, ARect.Bottom);
    R2.Bottom := ARect.Bottom;
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(Item.Name)) div 2, Item.Name);
  end
  else
  begin
    C.Font.Color := GZFTPalette.Muted;
    R2 := ARect; InflateRect(R2, -10, 0);
    S := G.Cells[ACol, ARow];
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(S)) div 2, S);
  end;
  C.Brush.Color := GZFTPalette.GridLine;
  C.Pen.Style := psClear;
  C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
end;

procedure TFormZFTStudio.BtnRemoteGoClick(Sender: TObject);
var
  P: string;
begin
  if (FClient = nil) or (not FClient.Authenticated) then Exit;
  P := Trim(EdtRemotePath.Text);
  P := StringReplace(P, '\', '/', [rfReplaceAll]);
  while Copy(P, 1, 2) = './' do Delete(P, 1, 2);
  if P = '.' then P := '';
  if (P <> '') and (P[1] = '/') then Delete(P, 1, 1);
  FRemoteDir := P;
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

procedure TFormZFTStudio.BtnRemoteRefreshClick(Sender: TObject);
begin
  RefreshRemote;
end;

procedure TFormZFTStudio.EdtRemotePathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    BtnRemoteGoClick(nil);
  end;
end;

procedure TFormZFTStudio.GridRemoteClick(Sender: TObject);
var
  E: TFTEntry;
begin
  if SelectedRemote(E) then
  begin
    if E.IsDir then
      SetStatus('远端文件夹：' + E.Name, clNone)
    else
      SetStatus(Format('远端文件：%s · %s', [E.Name, FormatSize(E.Size)]), clNone);
  end;
end;

procedure TFormZFTStudio.GridRemoteDblClick(Sender: TObject);
var
  E: TFTEntry;
begin
  if not SelectedRemote(E) then Exit;
  if E.IsDir then
  begin
    FRemoteDir := CombineRemote(E.Name);
    RefreshRemote;
  end
  else if (FClient <> nil) and FClient.Authenticated then
    DoDownload(CombineRemote(E.Name), JoinLocal(E.Name));
end;

procedure TFormZFTStudio.GridRemoteDrawCell(Sender: TObject; ACol, ARow: Integer;
  ARect: TRect; State: TGridDrawState);
var
  G: TStringGrid;
  C: TCanvas;
  S: string;
  Bg: TColor;
  R2, Badge: TRect;
  E: TFTEntry;
  IsSel: Boolean;
begin
  G := TStringGrid(Sender);
  C := G.Canvas;
  if ARow = 0 then
  begin
    C.Brush.Color := GZFTPalette.SurfaceAlt;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Color := GZFTPalette.Text;
    C.Font.Style := [fsBold];
    case ACol of
      0: S := '名称'; 1: S := '大小'; 2: S := '类型'; else S := '修改时间';
    end;
    R2 := ARect; InflateRect(R2, -10, 0);
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(S)) div 2, S);
    C.Brush.Color := GZFTPalette.Border;
    C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
    Exit;
  end;
  if (ARow - 1 < 0) or (ARow - 1 >= Length(FRemoteEntries)) then
  begin
    C.Brush.Color := GZFTPalette.Surface;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Style := [];
    C.Font.Color := GZFTPalette.Muted;
    if ACol = 0 then
    begin
      R2 := ARect; InflateRect(R2, -10, 0);
      C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(G.Cells[0, ARow])) div 2, G.Cells[0, ARow]);
    end;
    Exit;
  end;
  E := FRemoteEntries[ARow - 1];
  IsSel := ARow = G.Row;
  if IsSel then Bg := GZFTPalette.SelectionBg
  else if Odd(ARow - 1) then Bg := GZFTPalette.RowAlt
  else Bg := GZFTPalette.Surface;
  C.Brush.Color := Bg;
  C.FillRect(ARect);
  C.Font.Assign(G.Font);
  C.Font.Style := [];
  if ACol = 0 then
  begin
    Badge := Types.Rect(ARect.Left + 10, ARect.Top + 5, ARect.Left + 30, ARect.Bottom - 5);
    if E.IsDir then
    begin
      C.Brush.Color := GZFTPalette.AccentSoft;
      C.Pen.Style := psClear;
      C.RoundRect(Badge, 7, 7);
      C.Brush.Style := bsClear;
      C.Font.Style := [fsBold];
      C.Font.Color := GZFTPalette.Accent;
      C.TextRect(Badge, Badge.Left + (Badge.Right - Badge.Left - C.TextWidth('D')) div 2,
        Badge.Top + (Badge.Bottom - Badge.Top - C.TextHeight('D')) div 2, 'D');
    end
    else
    begin
      C.Brush.Color := GZFTPalette.SurfaceAlt;
      C.Pen.Style := psClear;
      C.RoundRect(Badge, 7, 7);
      C.Brush.Style := bsClear;
      C.Font.Style := [fsBold];
      C.Font.Color := GZFTPalette.Muted;
      C.TextRect(Badge, Badge.Left + (Badge.Right - Badge.Left - C.TextWidth('F')) div 2,
        Badge.Top + (Badge.Bottom - Badge.Top - C.TextHeight('F')) div 2, 'F');
    end;
    C.Font.Style := [];
    C.Font.Color := GZFTPalette.Text;
    R2 := Types.Rect(ARect.Left + 38, ARect.Top, ARect.Right - 8, ARect.Bottom);
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(E.Name)) div 2, E.Name);
  end
  else
  begin
    C.Font.Color := GZFTPalette.Muted;
    R2 := ARect; InflateRect(R2, -10, 0);
    S := G.Cells[ACol, ARow];
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(S)) div 2, S);
  end;
  C.Brush.Color := GZFTPalette.GridLine;
  C.Pen.Style := psClear;
  C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
end;

procedure TFormZFTStudio.GridQueueDrawCell(Sender: TObject; ACol, ARow: Integer;
  ARect: TRect; State: TGridDrawState);
var
  G: TStringGrid;
  C: TCanvas;
  S: string;
  Bg, Fg: TColor;
  R2: TRect;
  IsSel: Boolean;
begin
  G := TStringGrid(Sender);
  C := G.Canvas;
  if ARow = 0 then
  begin
    C.Brush.Color := GZFTPalette.SurfaceAlt;
    C.FillRect(ARect);
    C.Font.Assign(G.Font);
    C.Font.Color := GZFTPalette.Text;
    C.Font.Style := [fsBold];
    case ACol of
      0: S := '时间'; 1: S := '文件'; 2: S := '方向'; 3: S := '大小'; else S := '状态';
    end;
    R2 := ARect; InflateRect(R2, -8, 0);
    C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(S)) div 2, S);
    C.Brush.Color := GZFTPalette.Border;
    C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
    Exit;
  end;
  IsSel := ARow = G.Row;
  if IsSel then Bg := GZFTPalette.SelectionBg
  else if Odd(ARow - 1) then Bg := GZFTPalette.RowAlt
  else Bg := GZFTPalette.Surface;
  C.Brush.Color := Bg;
  C.FillRect(ARect);
  C.Font.Assign(G.Font);
  C.Font.Style := [];
  S := G.Cells[ACol, ARow];
  if (ACol = 4) and (ARow - 1 < Length(FQueue)) then
  begin
    if Pos('失败', S) > 0 then
      C.Font.Color := GZFTPalette.Danger
    else if Pos('完成', S) > 0 then
      C.Font.Color := GZFTPalette.Success
    else
      C.Font.Color := GZFTPalette.Accent;
    C.Font.Style := [fsBold];
  end
  else if ACol = 0 then
    C.Font.Color := GZFTPalette.Muted
  else
    C.Font.Color := GZFTPalette.Text;
  R2 := ARect; InflateRect(R2, -8, 0);
  C.TextRect(R2, R2.Left, R2.Top + (R2.Bottom - R2.Top - C.TextHeight(S)) div 2, S);
  C.Brush.Color := GZFTPalette.GridLine;
  C.Pen.Style := psClear;
  C.FillRect(Types.Rect(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom));
end;

procedure TFormZFTStudio.BtnClearQueueClick(Sender: TObject);
begin
  SetLength(FQueue, 0);
  FQueueActive := -1;
  RefreshQueueViews;
  SetStatus('传输队列已清空（操作日志保留）', clNone);
end;

procedure TFormZFTStudio.RefreshMcpText;
var
  Endpoint, User, NL: string;
begin
  if MemoMcp = nil then Exit;
  Endpoint := Trim(EdtEndpoint.Text);
  if Endpoint = '' then Endpoint := '127.0.0.1:19897';
  User := Trim(EdtUser.Text);
  if User = '' then User := 'user';
  NL := sLineBreak;
  MemoMcp.Text :=
    '// MCP stdio 配置（放入支持 MCP 的客户端配置中）' + NL +
    '{' + NL +
    '  "mcpServers": {' + NL +
    '    "zfiletunnel": {' + NL +
    '      "command": "zft_mcp",' + NL +
    '      "args": [' + NL +
    '        "--endpoint=' + JsonEscape(Endpoint) + '",' + NL +
    '        "--user=' + JsonEscape(User) + '",' + NL +
    '        "--password-file=zft_password.txt",' + NL +
    '        "--local-root=.",' + NL +
    '        "--transport=stdio"' + NL +
    '      ]' + NL +
    '    }' + NL +
    '  }' + NL +
    '}' + NL +
    NL +
    '// 说明：如 zft_mcp 未加入 PATH，请把 command 改为安装目录下的 zft_mcp(.exe)。' + NL +
    '// password-file 为只含口令的单行文本，建议限制文件权限；也可直接使用 --password。' + NL +
    NL +
    '// HTTP 模式示例（供 Z-AgentHub 等远程 MCP 客户端使用）' + NL +
    'zft_mcp --endpoint=' + Endpoint + ' --user=' + User + NL +
    '        --password-file=zft_password.txt --transport=http' + NL +
    '        --http=127.0.0.1:19899 --http-path=/mcp --token=<your-token>' + NL +
    NL +
    '// 安全选项：' + NL +
    '//   --local-root=<dir>  限制上传/下载可访问的本地目录' + NL +
    '//   --readonly          只读模式，禁用 mkdir/rename/remove/upload/download';
  if (FClient <> nil) and FClient.Authenticated then
    LblMcpState.Caption := '当前已连接 ' + FClient.ServerLabel + '。' + NL +
      'zft_mcp 会复用这里的地址与账户；建议启动时通过 --password-file 传入口令。'
  else
    LblMcpState.Caption := '当前未连接；zft_mcp 会按配置独立连接服务器。' + NL +
      '安装包已附带 zft_mcp、桌面端、服务端、CLI 与 Web 资源，无需额外安装 Python / Node。';
end;

procedure TFormZFTStudio.BtnCopyMcpClick(Sender: TObject);
begin
  try
    Clipboard.AsText := MemoMcp.Text;
    SetStatus('MCP 接入配置已复制到剪贴板', GZFTPalette.Success);
    Log('已复制 MCP 接入配置到剪贴板');
  except
    on E: Exception do
      SetStatus('复制失败：' + E.Message, GZFTPalette.Danger);
  end;
end;

procedure TFormZFTStudio.BtnRefreshMcpClick(Sender: TObject);
begin
  RefreshMcpText;
  SetStatus('MCP 接入说明已刷新', GZFTPalette.Success);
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
    '本地笔记：演示上传、下载、管理远端文件、MCP 入口与主题切换。' + sLineBreak);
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
  SmokeRec('list local and remote', (Length(FLocalItems) >= 2) and (Length(FRemoteEntries) >= 2),
    Format('local=%d remote=%d', [Length(FLocalItems), Length(FRemoteEntries)]));
end;

procedure TFormZFTStudio.RunAutoTransfer;
var
  LocalUp, LocalDown, RemoteUp, RemoteDown, RemoteHash, LocalHash, Err, Moved: string;
  Size: Int64;
  OkUp, OkDown, OkManage: Boolean;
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

  // Remote management: mkdir, upload into it, rename, hash, recursive remove.
  OkManage := False;
  if DoMkdir('smoke_dir') then
  begin
    DoUpload(JoinPath(JoinPath(FBaseDir, 'local'), 'local_note.txt'), 'smoke_dir/note.txt');
    Moved := 'smoke_dir/note_renamed.txt';
    if DoRename('smoke_dir/note.txt', Moved) and DoHash(Moved, False) then
    begin
      if DoRemove('smoke_dir', True) then
        OkManage := True;
    end;
  end;
  SmokeRec('remote mkdir / rename / hash / remove', OkManage, '');
  if OkManage then
    SetStatus('远端管理操作：新建、重命名、校验与删除均通过', GZFTPalette.Success);

  // Page navigation + theme switch smoke coverage.
  ShowPage(2);
  SmokeRec('MCP page visible', PnlPageMcp.Visible and (Pos('zft_mcp', MemoMcp.Text) > 0), '');
  ShowPage(1);
  SmokeRec('queue page visible', PnlPageQueue.Visible and (Length(FQueue) >= 3), '');
  ShowPage(0);
  FLight := not FLight;
  ApplyTheme;
  FLight := not FLight;
  ApplyTheme;
  SmokeRec('theme switch', (GridLocal.Color = GZFTPalette.Surface) and
    (PnlHeader.Color = GZFTPalette.Header), '');

  FRemoteDir := 'docs';
  RefreshRemote;
  SelectRemoteByName('upload_demo.txt');
  RefreshLocal;
  SelectLocalByName('downloaded_readme.txt');
  PnlProgFill.Width := PnlProgTrack.ClientWidth;
  PnlProgFill.Color := GZFTPalette.Accent;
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