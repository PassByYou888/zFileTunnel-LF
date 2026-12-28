unit ZFTStudioWidgets;

(*
MIT License

Copyright (c) 2026 老张 (PassByYou888)
See LICENSE for full text.
*)

// Flux Workbench (Z-Studio 2.15) painted list widgets for the zFileTunnel
// Studio shell: dual-pane file lists, transfer queue and card boards.
// All visible structure stays in zftstudio.main.lfm; these controls only
// paint row/card content with the shared vector surface.

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, LCLType, LMessages, Forms,
  Math, ZFTStudio.Theme, ZFTStudioSurface, ZFTStudioUiKit;

type
  TFTListRow = record
    Name: string;
    SizeText: string;
    TypeText: string;
    TimeText: string;
    IsDir: Boolean;
  end;
  TFTFileRows = array of TFTListRow;

  TFTFileList = class(TCustomControl)
  private
    FRows: TFTFileRows;
    FSel: array of Boolean;
    FAnchor: Integer;
    FHot: Integer;
    FScrollY: Integer;
    FEmptyHint: string;
    FSurface: TZSurface;
    FOnSelChanged: TNotifyEvent;
    FOnItemActivate: TNotifyEvent;
    FDragging: Boolean;
    FDownX, FDownY: Integer;
    function RowHeight: Integer;
    function HeaderH: Integer;
    function MaxScroll: Integer;
    procedure SetScrollY(AValue: Integer);
    procedure EnsureRowVisible(ARow: Integer);
    procedure ApplySelection(ARow: Integer; AShift, ACtrl: Boolean);
    procedure NotifySel;
    function GetSelectedCount: Integer;
    function GetCursorRow: Integer;
    function RowAt(AY: Integer): Integer;
    procedure DrawFolderGlyph(ARect: TRect; AIsDir: Boolean);
  protected
    procedure Paint; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetRows(const ARows: TFTFileRows; ASelectFirst: Boolean = True);
    procedure SetEmptyHint(const AValue: string);
    function RowCount: Integer;
    function SelectedRange(out AFirst, ALast: Integer): Boolean;
    procedure SelectOnly(AOneBased: Integer);
    procedure SelectAll;
    procedure ClearSelection;
    property SelectedCount: Integer read GetSelectedCount;
    property CursorRowOneBased: Integer read GetCursorRow;
  published
    property Align;
    property Anchors;
    property TabOrder;
    property TabStop;
    property PopupMenu;
    property OnDragOver;
    property OnDragDrop;
    property OnEndDrag;
    property OnSelectionChanged: TNotifyEvent read FOnSelChanged write FOnSelChanged;
    property OnItemActivate: TNotifyEvent read FOnItemActivate write FOnItemActivate;
  end;

  TFTQueueRow = record
    FileName: string;
    Direction: string;
    SizeText: string;
    Progress: Integer;
    Status: string;
    Failed: Boolean;
    Active: Boolean;
  end;
  TFTQueueRows = array of TFTQueueRow;

  TFTQueueList = class(TCustomControl)
  private
    FRows: TFTQueueRows;
    FScrollY: Integer;
    FEmptyHint: string;
    FSurface: TZSurface;
    function RowHeight: Integer;
    function HeaderH: Integer;
    function MaxScroll: Integer;
    procedure SetScrollY(AValue: Integer);
  protected
    procedure Paint; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetRows(const ARows: TFTQueueRows);
    procedure SetEmptyHint(const AValue: string);
  published
    property Align;
    property Anchors;
    property TabOrder;
    property TabStop;
  end;

  TFTInfoCard = record
    Title: string;
    Subtitle: string;
    Body: string;
    Glyph: string;
  end;
  TFTInfoCards = array of TFTInfoCard;

  TFTCardBoard = class(TCustomControl)
  private
    FCards: TFTInfoCards;
    FLayout: array of TRect;
    FTotalH: Integer;
    FScrollY: Integer;
    FEmptyHint: string;
    FSurface: TZSurface;
    function MaxScroll: Integer;
    procedure SetScrollY(AValue: Integer);
    procedure Relayout;
  protected
    procedure Paint; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetCards(const ACards: TFTInfoCards);
    procedure SetEmptyHint(const AValue: string);
  published
    property Align;
    property Anchors;
    property TabOrder;
    property TabStop;
  end;

implementation

function ZC(C: TColor): TZColor;
begin
  Result := LclColorToZ(C);
end;

procedure DrawGlyph(Surf: TZSurface; const AName: string; X, Y, ASize: Integer;
  WhiteVariant: Boolean = False);
var
  P: string;
begin
  P := ZUiIconPath(AName, WhiteVariant);
  if P <> '' then
    Surf.DrawImage(P, X, Y, ASize, ASize, 0);
end;

{ ============================ TFTFileList ============================ }

constructor TFTFileList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FEmptyHint := '此目录为空';
  FAnchor := -1;
  FHot := -1;
  FScrollY := 0;
  TabStop := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  DragMode := dmManual;
end;

destructor TFTFileList.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

function TFTFileList.RowHeight: Integer;
begin
  Result := 56;
end;

function TFTFileList.HeaderH: Integer;
begin
  Result := 34;
end;

function TFTFileList.MaxScroll: Integer;
begin
  Result := Max(0, Length(FRows) * RowHeight - (Height - HeaderH));
end;

procedure TFTFileList.SetScrollY(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 0, MaxScroll);
  if FScrollY <> AValue then
  begin
    FScrollY := AValue;
    Invalidate;
  end;
end;

procedure TFTFileList.EnsureRowVisible(ARow: Integer);
var
  TopY, BotY: Integer;
begin
  TopY := ARow * RowHeight;
  BotY := TopY + RowHeight;
  if TopY < FScrollY then
    SetScrollY(TopY)
  else if BotY > FScrollY + (Height - HeaderH) then
    SetScrollY(BotY - (Height - HeaderH));
end;

function TFTFileList.GetSelectedCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FSel) do
    if FSel[I] then Inc(Result);
end;

function TFTFileList.GetCursorRow: Integer;
var
  I: Integer;
begin
  for I := 0 to High(FSel) do
    if FSel[I] and (I = FAnchor) then Exit(I + 1);
  for I := 0 to High(FSel) do
    if FSel[I] then Exit(I + 1);
  Result := 0;
end;

procedure TFTFileList.NotifySel;
begin
  if Assigned(FOnSelChanged) then FOnSelChanged(Self);
end;

procedure TFTFileList.SetRows(const ARows: TFTFileRows; ASelectFirst: Boolean);
var
  I: Integer;
begin
  FRows := ARows;
  SetLength(FSel, Length(FRows));
  for I := 0 to High(FSel) do FSel[I] := False;
  FAnchor := -1;
  FHot := -1;
  FScrollY := 0;
  if ASelectFirst and (Length(FRows) > 0) then
  begin
    FSel[0] := True;
    FAnchor := 0;
  end;
  Invalidate;
end;

procedure TFTFileList.SetEmptyHint(const AValue: string);
begin
  FEmptyHint := AValue;
  Invalidate;
end;

function TFTFileList.RowCount: Integer;
begin
  Result := Length(FRows);
end;

procedure TFTFileList.SelectOnly(AOneBased: Integer);
var
  I: Integer;
begin
  for I := 0 to High(FSel) do FSel[I] := False;
  if (AOneBased >= 1) and (AOneBased <= Length(FRows)) then
  begin
    FSel[AOneBased - 1] := True;
    FAnchor := AOneBased - 1;
    EnsureRowVisible(FAnchor);
  end
  else
    FAnchor := -1;
  Invalidate;
  NotifySel;
end;

procedure TFTFileList.ClearSelection;
var
  I: Integer;
begin
  for I := 0 to High(FSel) do FSel[I] := False;
  FAnchor := -1;
  Invalidate;
  NotifySel;
end;

procedure TFTFileList.SelectAll;
var
  I: Integer;
begin
  for I := 0 to High(FSel) do FSel[I] := True;
  if Length(FRows) > 0 then FAnchor := 0;
  Invalidate;
  NotifySel;
end;

function TFTFileList.SelectedRange(out AFirst, ALast: Integer): Boolean;
var
  I: Integer;
begin
  AFirst := -1;
  ALast := -1;
  for I := 0 to High(FSel) do
    if FSel[I] then
    begin
      if AFirst < 0 then AFirst := I + 1;
      ALast := I + 1;
    end;
  if (AFirst < 0) and (FAnchor >= 0) and (FAnchor < Length(FRows)) then
  begin
    AFirst := FAnchor + 1;
    ALast := FAnchor + 1;
  end;
  Result := (AFirst >= 1) and (ALast >= AFirst);
end;

procedure TFTFileList.ApplySelection(ARow: Integer; AShift, ACtrl: Boolean);
var
  I, Lo, Hi: Integer;
begin
  if (ARow < 0) or (ARow >= Length(FRows)) then Exit;
  if AShift and (FAnchor >= 0) then
  begin
    for I := 0 to High(FSel) do FSel[I] := False;
    Lo := Min(FAnchor, ARow);
    Hi := Max(FAnchor, ARow);
    for I := Lo to Hi do FSel[I] := True;
  end
  else if ACtrl then
  begin
    FSel[ARow] := not FSel[ARow];
    FAnchor := ARow;
  end
  else
  begin
    for I := 0 to High(FSel) do FSel[I] := False;
    FSel[ARow] := True;
    FAnchor := ARow;
  end;
  Invalidate;
  NotifySel;
end;

function TFTFileList.RowAt(AY: Integer): Integer;
begin
  Result := -1;
  if AY < HeaderH then Exit;
  Result := (AY - HeaderH + FScrollY) div RowHeight;
  if (Result < 0) or (Result >= Length(FRows)) then Result := -1;
end;

procedure TFTFileList.DrawFolderGlyph(ARect: TRect; AIsDir: Boolean);
var
  CX, CY: Integer;
begin
  CX := ARect.Left;
  CY := ARect.Top;
  if AIsDir then
  begin
    // folder: tab + body in accent
    FSurface.FillRoundRect(CX + 2, CY + 4, 10, 6, 2, ZC(GZFTPalette.Accent));
    FSurface.FillRoundRect(CX + 1, CY + 7, 22, 15, 4, ZC(GZFTPalette.Accent));
  end
  else
  begin
    // document: sheet + folded corner + text lines
    FSurface.FillRoundRect(CX + 4, CY + 2, 16, 22, 3, ZC(GZFTPalette.SurfaceAlt));
    FSurface.StrokeRoundRect(CX + 4.5, CY + 2.5, 15, 21, 3, ZC(GZFTPalette.BorderStrong), 1);
    FSurface.FillRect(CX + 8, CY + 10, 8, 1.5, ZC(GZFTPalette.Muted));
    FSurface.FillRect(CX + 8, CY + 14, 8, 1.5, ZC(GZFTPalette.Muted));
    FSurface.FillRect(CX + 8, CY + 18, 5, 1.5, ZC(GZFTPalette.Muted));
  end;
end;

procedure TFTFileList.Paint;
var
  W, H, RH, HH, I, Y, RowTop, ScrollW: Integer;
  Bg, SelBg, HotBg, NameC, DimC, MutedC, AccC: TZColor;
  SizeW, TypeW, TimeW, NameW, ColSizeX, ColTypeX, ColTimeX: Integer;
  R: TFTListRow;
  TileC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;

  Bg := ZC(GZFTPalette.Surface);
  SelBg := ZC(GZFTPalette.SelectionBg);
  HotBg := ZC(GZFTPalette.SurfaceAlt);
  NameC := ZC(GZFTPalette.Text);
  DimC := ZC(GZFTPalette.TextSoft);
  MutedC := ZC(GZFTPalette.Muted);
  AccC := ZC(GZFTPalette.Accent);
  FSurface.Clear(Bg);

  RH := RowHeight;
  HH := HeaderH;
  ScrollW := 0;
  if MaxScroll > 0 then ScrollW := 8;

  if W < 430 then
  begin
    SizeW := 54;
    TypeW := 0;
    TimeW := 92;
  end
  else
  begin
    SizeW := 78;
    TypeW := 56;
    TimeW := 136;
  end;
  NameW := Max(96, W - SizeW - TypeW - TimeW - 24 - ScrollW);
  ColSizeX := 12 + NameW;
  ColTypeX := ColSizeX + SizeW;
  ColTimeX := ColTypeX + TypeW;

  // rows first (header painted afterwards so scrolled rows never overlap it)
  FSurface.PushClipRect(0, HH, W, H - HH);
  if Length(FRows) = 0 then
  begin
    FSurface.Text(FEmptyHint, 16, HH + 34, W - 32, 13, MutedC, False, zaCenter, True);
    FSurface.Text('拖放文件到窗口 · Ctrl+V 粘贴 · 右键更多操作', 16, HH + 58, W - 32, 11.5, ZAlpha(MutedC, 190), False, zaCenter, True);
  end
  else
  begin
    for I := 0 to High(FRows) do
    begin
      RowTop := HH + I * RH - FScrollY;
      Y := RowTop;
      if (Y + RH <= HH) or (Y >= H) then Continue;
      R := FRows[I];
      if FSel[I] then
      begin
        FSurface.FillRoundRect(4, Y + 3, W - 8 - ScrollW, RH - 6, 14, SelBg);
        FSurface.FillRoundRect(4, Y + 12, 4, RH - 24, 2, AccC);
      end
      else if I = FHot then
        FSurface.FillRoundRect(4, Y + 3, W - 8 - ScrollW, RH - 6, 14, HotBg)
      else
        FSurface.FillRect(14, Y + RH - 1, W - 28 - ScrollW, 1, ZC(GZFTPalette.GridLine));

      if R.IsDir then TileC := ZC(GZFTPalette.AccentSoft)
      else TileC := ZC(GZFTPalette.SurfaceAlt);
      FSurface.FillRoundRect(10, Y + (RH - 36) div 2, 36, 36, 11, TileC);
      DrawFolderGlyph(Types.Rect(17, Y + (RH - 36) div 2 + 5, 0, 0), R.IsDir);

      FSurface.Text(R.Name, 56, Y + (RH - 14 * 1.42) / 2, NameW - 48, 14, NameC, R.IsDir, zaLeft, True);
      FSurface.Text(R.SizeText, ColSizeX, Y + (RH - 12.5 * 1.42) / 2, SizeW - 6, 12.5, DimC, False, zaLeft, True);
      if TypeW >= 48 then
        FSurface.Text(R.TypeText, ColTypeX, Y + (RH - 12.5 * 1.42) / 2, TypeW - 4, 12.5, DimC, False, zaLeft, True);
      FSurface.Text(R.TimeText, ColTimeX, Y + (RH - 12.5 * 1.42) / 2, TimeW - 4, 12.5, MutedC, False, zaLeft, True);
    end;
  end;
  FSurface.ResetClip;

  // header
  FSurface.FillRect(0, 0, W, HH, Bg);
  FSurface.Text('名称', 56, 9, Max(40, NameW - 48), 11.5, MutedC, True, zaLeft, False);
  FSurface.Text('大小', ColSizeX, 9, SizeW - 6, 11.5, MutedC, True, zaLeft, False);
  if TypeW >= 48 then
    FSurface.Text('类型', ColTypeX, 9, TypeW - 4, 11.5, MutedC, True, zaLeft, False);
  FSurface.Text('修改时间', ColTimeX, 9, TimeW - 4, 11.5, MutedC, True, zaLeft, False);
  FSurface.FillRect(0, HH - 1, W, 1, ZC(GZFTPalette.Border));

  // slim custom scrollbar
  if MaxScroll > 0 then
  begin
    FSurface.FillRoundRect(W - 6, HH + 4, 3, H - HH - 8, 1.5, ZAlpha(ZC(GZFTPalette.Border), 150));
    Y := Max(24, (H - HH - 8) * (H - HH) div (Length(FRows) * RH));
    I := HH + 4 + (H - HH - 8 - Y) * FScrollY div Max(1, MaxScroll);
    FSurface.FillRoundRect(W - 6, I, 3, Y, 1.5, ZC(GZFTPalette.BorderStrong));
  end;

  FSurface.Flush(Canvas);
end;

function TFTFileList.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  SetScrollY(FScrollY - (WheelDelta div 120) * RowHeight * 2);
  Result := True;
end;

procedure TFTFileList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Row: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if CanFocus then SetFocus;
  FDownX := X;
  FDownY := Y;
  FDragging := False;
  Row := RowAt(Y);
  if Row >= 0 then
  begin
    if Button = mbLeft then
      ApplySelection(Row, ssShift in Shift, ssCtrl in Shift)
    else if Button = mbRight then
    begin
      if (not FSel[Row]) then ApplySelection(Row, False, False);
    end;
  end;
end;

procedure TFTFileList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Row, OldHot: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  Row := RowAt(Y);
  OldHot := FHot;
  FHot := Row;
  if (not (ssLeft in Shift)) and (OldHot <> FHot) then Invalidate;
  if (ssLeft in Shift) and (not FDragging) and (RowCount > 0) and
     ((Abs(X - FDownX) > 8) or (Abs(Y - FDownY) > 8)) then
  begin
    FDragging := True;
    BeginDrag(False, 4);
  end;
end;

procedure TFTFileList.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Row: Integer;
begin
  inherited MouseUp(Button, Shift, X, Y);
  FDragging := False;
  if Button = mbRight then
  begin
    Row := RowAt(Y);
    if Row >= 0 then ApplySelection(Row, False, False);
    if Assigned(PopupMenu) then
      PopupMenu.PopUp(Mouse.CursorPos.X, Mouse.CursorPos.Y);
  end;
end;

procedure TFTFileList.DblClick;
begin
  inherited DblClick;
  if (FAnchor >= 0) and (FAnchor < Length(FRows)) and Assigned(FOnItemActivate) then
    FOnItemActivate(Self);
end;

procedure TFTFileList.KeyDown(var Key: Word; Shift: TShiftState);
var
  Cur, Next: Integer;
begin
  inherited KeyDown(Key, Shift);
  if Length(FRows) = 0 then Exit;
  Cur := FAnchor;
  if Key = VK_DOWN then
  begin
    if Cur < 0 then Next := 0 else Next := Min(High(FRows), Cur + 1);
    ApplySelection(Next, ssShift in Shift, False);
    EnsureRowVisible(Next);
    Key := 0;
  end
  else if Key = VK_UP then
  begin
    if Cur < 0 then Next := 0 else Next := Max(0, Cur - 1);
    ApplySelection(Next, ssShift in Shift, False);
    EnsureRowVisible(Next);
    Key := 0;
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    if Assigned(FOnItemActivate) then FOnItemActivate(Self);
  end;
end;

{ ============================ TFTQueueList ============================ }

constructor TFTQueueList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FEmptyHint := '暂无传输任务';
  FScrollY := 0;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TFTQueueList.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

function TFTQueueList.RowHeight: Integer;
begin
  Result := 44;
end;

function TFTQueueList.HeaderH: Integer;
begin
  Result := 30;
end;

function TFTQueueList.MaxScroll: Integer;
begin
  Result := Max(0, Length(FRows) * RowHeight - (Height - HeaderH));
end;

procedure TFTQueueList.SetScrollY(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 0, MaxScroll);
  if FScrollY <> AValue then
  begin
    FScrollY := AValue;
    Invalidate;
  end;
end;

procedure TFTQueueList.SetRows(const ARows: TFTQueueRows);
begin
  FRows := ARows;
  FScrollY := EnsureRange(FScrollY, 0, MaxScroll);
  Invalidate;
end;

procedure TFTQueueList.SetEmptyHint(const AValue: string);
begin
  FEmptyHint := AValue;
  Invalidate;
end;

procedure TFTQueueList.Paint;
var
  W, H, RH, HH, I, Y, RowTop: Integer;
  Bg, NameC, DimC, MutedC, AccC, OkC, FailC: TZColor;
  DirW, SizeW, ProgW, StatW, NameW, XDir, XSize, XProg, XStat: Integer;
  R: TFTQueueRow;
  Pct, BarL, BarR, FillW: Integer;
  BarY: Integer;
  FgC, FillC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  Bg := ZC(GZFTPalette.Surface);
  NameC := ZC(GZFTPalette.Text);
  DimC := ZC(GZFTPalette.TextSoft);
  MutedC := ZC(GZFTPalette.Muted);
  AccC := ZC(GZFTPalette.Accent);
  OkC := ZC(GZFTPalette.Success);
  FailC := ZC(GZFTPalette.Danger);
  FSurface.Clear(Bg);
  RH := RowHeight;
  HH := HeaderH;
  if W < 700 then
  begin
    DirW := 56; SizeW := 72; ProgW := 96; StatW := 104;
  end
  else
  begin
    DirW := 64; SizeW := 84; ProgW := 128; StatW := 150;
  end;
  NameW := Max(120, W - DirW - SizeW - ProgW - StatW - 24);
  XDir := 12 + NameW;
  XSize := XDir + DirW;
  XProg := XSize + SizeW;
  XStat := XProg + ProgW;

  FSurface.PushClipRect(0, HH, W, H - HH);
  if Length(FRows) = 0 then
  begin
    FSurface.Text(FEmptyHint, 16, HH + 22, W - 32, 12.5, MutedC, False, zaCenter, True);
    FSurface.Text('拖放文件、双击文件或 Ctrl+V 粘贴即可开始', 16, HH + 42, W - 32, 11, ZAlpha(MutedC, 190), False, zaCenter, True);
  end
  else
    for I := 0 to High(FRows) do
    begin
      RowTop := HH + I * RH - FScrollY;
      Y := RowTop;
      if (Y + RH <= HH) or (Y >= H) then Continue;
      R := FRows[I];
      if Odd(I) then FSurface.FillRect(0, Y, W, RH, ZC(GZFTPalette.SurfaceAlt));
      FSurface.FillRect(12, Y + RH - 1, W - 24, 1, ZC(GZFTPalette.GridLine));
      FSurface.Text(R.FileName, 12, Y + (RH - 13 * 1.42) / 2, NameW - 8, 13, NameC, False, zaLeft, True);

      if R.Direction = '上传' then
      begin
        if R.Progress >= 100 then FgC := OkC else FgC := AccC;
      end
      else FgC := DimC;
      FSurface.Text(R.Direction, XDir, Y + (RH - 13 * 1.42) / 2, DirW - 4, 13, FgC, False, zaLeft, False);
      FSurface.Text(R.SizeText, XSize, Y + (RH - 13 * 1.42) / 2, SizeW - 6, 12.5, DimC, False, zaLeft, True);

      Pct := EnsureRange(R.Progress, 0, 100);
      BarL := XProg + 4;
      BarR := XProg + ProgW - 42;
      BarY := Y + (RH - 6) div 2;
      FSurface.FillRoundRect(BarL, BarY, Max(8, BarR - BarL), 6, 3, ZC(GZFTPalette.Border));
      if Pct > 0 then
      begin
        if R.Failed then FillC := FailC
        else if Pct >= 100 then FillC := OkC
        else FillC := AccC;
        FillW := Max(4, (BarR - BarL) * Pct div 100);
        FSurface.FillRoundRect(BarL, BarY, FillW, 6, 3, FillC);
      end;
      FSurface.Text(IntToStr(Pct) + '%', BarR + 4, Y + (RH - 11.5 * 1.4) / 2, 38, 11.5, DimC, False, zaLeft, False);

      if R.Failed then FgC := FailC
      else if R.Progress >= 100 then FgC := OkC
      else if R.Active then FgC := AccC
      else FgC := MutedC;
      FSurface.Text(R.Status, XStat, Y + (RH - 13 * 1.42) / 2, StatW - 4, 13, FgC, False, zaLeft, True);
    end;
  FSurface.ResetClip;

  // header
  FSurface.FillRect(0, 0, W, HH, Bg);
  FSurface.Text('文件', 12, 8, Max(60, NameW - 8), 11.5, MutedC, True, zaLeft, False);
  FSurface.Text('方向', XDir, 8, DirW - 4, 11.5, MutedC, True, zaLeft, False);
  FSurface.Text('大小', XSize, 8, SizeW - 6, 11.5, MutedC, True, zaLeft, False);
  FSurface.Text('进度', XProg + 2, 8, ProgW - 4, 11.5, MutedC, True, zaLeft, False);
  FSurface.Text('状态', XStat, 8, StatW - 4, 11.5, MutedC, True, zaLeft, False);
  FSurface.FillRect(0, HH - 1, W, 1, ZC(GZFTPalette.Border));
  FSurface.Flush(Canvas);
end;

function TFTQueueList.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  SetScrollY(FScrollY - (WheelDelta div 120) * RowHeight * 2);
  Result := True;
end;

{ ============================ TFTCardBoard ============================ }

constructor TFTCardBoard.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FEmptyHint := '';
  FScrollY := 0;
  FTotalH := 0;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TFTCardBoard.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TFTCardBoard.SetCards(const ACards: TFTInfoCards);
begin
  FCards := ACards;
  FScrollY := 0;
  Relayout;
  Invalidate;
end;

procedure TFTCardBoard.SetEmptyHint(const AValue: string);
begin
  FEmptyHint := AValue;
  Invalidate;
end;

function TFTCardBoard.MaxScroll: Integer;
begin
  Result := Max(0, FTotalH - Height);
end;

procedure TFTCardBoard.SetScrollY(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 0, MaxScroll);
  if FScrollY <> AValue then
  begin
    FScrollY := AValue;
    Invalidate;
  end;
end;

procedure TFTCardBoard.Relayout;
var
  Cols, I, Row, Col, Pad, Gap, ColW, CardH, RowH, X, Y, N: Integer;
  BodyH, HeadH: Single;
begin
  SetLength(FLayout, Length(FCards));
  FTotalH := 0;
  if Length(FCards) = 0 then Exit;
  Pad := 12;
  Gap := 12;
  if Width >= 620 then Cols := 2 else Cols := 1;
  ColW := (Width - Pad * 2 - Gap * (Cols - 1)) div Cols;
  if ColW < 120 then ColW := 120;
  Y := Pad;
  I := 0;
  while I <= High(FCards) do
  begin
    RowH := 0;
    for Col := 0 to Cols - 1 do
    begin
      if I + Col > High(FCards) then Break;
      BodyH := FSurface.MeasureWrapped(FCards[I + Col].Body, ColW - 30, 12.5, False, 1.55);
      HeadH := 26;
      if FCards[I + Col].Subtitle <> '' then HeadH := HeadH + 16;
      CardH := Round(14 + HeadH + BodyH + 12);
      RowH := Max(RowH, CardH);
    end;
    for Col := 0 to Cols - 1 do
    begin
      if I + Col > High(FCards) then Break;
      N := I + Col;
      BodyH := FSurface.MeasureWrapped(FCards[N].Body, ColW - 30, 12.5, False, 1.55);
      HeadH := 26;
      if FCards[N].Subtitle <> '' then HeadH := HeadH + 16;
      CardH := Round(14 + HeadH + BodyH + 12);
      X := Pad + Col * (ColW + Gap);
      FLayout[N] := Rect(X, Y, X + ColW, Y + Max(CardH, RowH));
    end;
    Y := Y + RowH + Gap;
    Inc(I, Cols);
  end;
  FTotalH := Y - Gap + Pad;
end;

procedure TFTCardBoard.Resize;
begin
  inherited Resize;
  Relayout;
end;

procedure TFTCardBoard.Paint;
var
  W, H, I, TX, TY, CardH: Integer;
  TitleC, BodyC, SubC, CardBg, TileBg, AccC: TZColor;
  R: TRect;
  Thumb: Integer;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  FSurface.Clear(ZC(GZFTPalette.Surface));
  TitleC := ZC(GZFTPalette.Text);
  BodyC := ZC(GZFTPalette.TextSoft);
  SubC := ZC(GZFTPalette.Muted);
  CardBg := ZC(GZFTPalette.SurfaceAlt);
  TileBg := ZC(GZFTPalette.AccentSoft);
  AccC := ZC(GZFTPalette.Accent);

  if Length(FCards) = 0 then
  begin
    if FEmptyHint <> '' then
      FSurface.Text(FEmptyHint, 16, 24, W - 32, 12.5, SubC, False, zaCenter, True);
    FSurface.Flush(Canvas);
    Exit;
  end;
  if Length(FLayout) <> Length(FCards) then Relayout;

  FSurface.PushClipRect(0, 0, W, H);
  for I := 0 to High(FCards) do
  begin
    R := FLayout[I];
    OffsetRect(R, 0, -FScrollY);
    if (R.Bottom < 0) or (R.Top > H) then Continue;
    CardH := R.Bottom - R.Top;
    FSurface.FillRoundRect(R.Left + 0.5, R.Top + 0.5, R.Right - R.Left - 1, CardH - 1, 12, CardBg);
    Thumb := 26;
    FSurface.FillRoundRect(R.Left + 12, R.Top + 12, Thumb, Thumb, 8, TileBg);
    if FCards[I].Glyph <> '' then
      DrawGlyph(FSurface, FCards[I].Glyph, R.Left + 12 + (Thumb - 16) div 2, R.Top + 12 + (Thumb - 16) div 2, 16);
    TX := R.Left + 46;
    TY := R.Top + 12;
    FSurface.Text(FCards[I].Title, TX, TY, R.Right - TX - 12, 14, TitleC, True, zaLeft, True);
    TY := TY + 21;
    if FCards[I].Subtitle <> '' then
    begin
      FSurface.Text(FCards[I].Subtitle, TX, TY, R.Right - TX - 12, 11.5, AccC, False, zaLeft, True);
      TY := TY + 16;
    end;
    FSurface.Paragraph(FCards[I].Body, R.Left + 14, TY + 2, R.Right - R.Left - 28, 12.5, BodyC, False, 1.55, zaLeft);
  end;
  FSurface.ResetClip;

  if MaxScroll > 0 then
  begin
    FSurface.FillRoundRect(W - 7, 4, 3, H - 8, 1.5, ZAlpha(ZC(GZFTPalette.Border), 150));
    TY := Max(24, (H - 8) * H div Max(H, FTotalH));
    TX := 4 + (H - 8 - TY) * FScrollY div Max(1, MaxScroll);
    FSurface.FillRoundRect(W - 7, TX, 3, TY, 1.5, ZC(GZFTPalette.BorderStrong));
  end;
  FSurface.Flush(Canvas);
end;

function TFTCardBoard.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  SetScrollY(FScrollY - (WheelDelta div 120) * 96);
  Result := True;
end;

initialization
  RegisterClasses([TFTFileList, TFTQueueList, TFTCardBoard]);
end.