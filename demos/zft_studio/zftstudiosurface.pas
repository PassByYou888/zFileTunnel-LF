unit ZFTStudioSurface;

(*
MIT License

Copyright (c) 2026 老张 (PassByYou888)
See LICENSE for full text.
*)

// Cross-platform vector surface used by the zFileTunnel Studio Flux Workbench
// shell. Windows delegates to the GDI+ double-buffered renderer
// (ZFTStudioRender); other platforms use an LCL TCanvas fallback so the
// Studio keeps compiling and passing --smoke on Linux/macOS.

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Types, Math, LCLType
  {$IFDEF MSWINDOWS}, ZFTStudioRender{$ENDIF};

type
  TZColor = DWORD;
  TZTextAlign = (zaLeft, zaCenter, zaRight);

  TZSurface = class
  private
    FWidth, FHeight: Integer;
    FLastError: string;
    {$IFDEF MSWINDOWS}
    FWin: ZFTStudioRender.TZSurface;
    {$ELSE}
    FBitmap: TBitmap;
    FImages: array of record
      Path: string;
      Pic: TPortableNetworkGraphic;
      W, H: Integer;
    end;
    procedure SetCanvasFont(SizePx: Single; Bold: Boolean);
    function WrapText(const S: string; MaxWidth, SizePx: Single; Bold: Boolean;
      out ALines: TStringList): Single;
    {$ENDIF}
  public
    constructor Create;
    destructor Destroy; override;
    procedure Resize(AWidth, AHeight: Integer);
    procedure BeginFrame;
    procedure EndFrame(TargetDC: HDC; DestX, DestY: Integer);
    procedure Flush(ACanvas: TCanvas);
    procedure Clear(Color: TZColor);
    procedure FillRect(X, Y, W, H: Single; Color: TZColor);
    procedure FillGradientRect(X, Y, W, H: Single; Color1, Color2: TZColor; Vertical: Boolean = True);
    procedure FillRoundRect(X, Y, W, H, R: Single; Color: TZColor);
    procedure FillRoundRectGradient(X, Y, W, H, R: Single; Color1, Color2: TZColor; Vertical: Boolean = True);
    procedure StrokeRoundRect(X, Y, W, H, R: Single; Color: TZColor; LineWidth: Single = 1);
    procedure StrokeRoundRectGradient(X, Y, W, H, R: Single; Color1, Color2: TZColor; Vertical: Boolean = True; LineWidth: Single = 1);
    procedure FillCircle(CX, CY, R: Single; Color: TZColor);
    procedure StrokeCircle(CX, CY, R: Single; Color: TZColor; LineWidth: Single = 1);
    procedure Line(X1, Y1, X2, Y2: Single; Color: TZColor; LineWidth: Single = 1);
    procedure Arc(CX, CY, R, StartAngle, SweepAngle: Single; Color: TZColor; LineWidth: Single = 1.5);
    procedure StrokeLine(X1, Y1, X2, Y2: Single; Color: TZColor; LineWidth: Single = 1);
    procedure PushClipRect(X, Y, W, H: Single);
    procedure PushClipRound(X, Y, W, H, R: Single);
    procedure ResetClip;
    function TextWidth(const S: string; SizePx: Single; Bold: Boolean = False): Single;
    function LineHeight(SizePx: Single): Single;
    function MeasureWrapped(const S: string; MaxWidth, SizePx: Single; Bold: Boolean = False; LineSpacing: Single = 1.55): Single;
    procedure Text(const S: string; X, Y, MaxWidth, SizePx: Single; Color: TZColor;
      Bold: Boolean = False; Align: TZTextAlign = zaLeft; Ellipsis: Boolean = False);
    function Paragraph(const S: string; X, Y, MaxWidth, SizePx: Single; Color: TZColor;
      Bold: Boolean = False; LineSpacing: Single = 1.55; Align: TZTextAlign = zaLeft): Single;
    function DrawImage(const FileName: string; X, Y, W, H, R: Single): Boolean;
    procedure ClearImageCache;
    property Width: Integer read FWidth;
    property Height: Integer read FHeight;
    property LastError: string read FLastError;
  end;

function ZRGB(R, G, B: Byte; A: Byte = 255): TZColor; inline;
function ZAlpha(Color: TZColor; A: Byte): TZColor; inline;
function ZMix(C1, C2: TZColor; Amount: Single): TZColor;

implementation

uses
  ZFTStudio.Theme;

function ZRGB(R, G, B: Byte; A: Byte): TZColor;
begin
  Result := (TZColor(A) shl 24) or (TZColor(R) shl 16) or (TZColor(G) shl 8) or TZColor(B);
end;

function ZAlpha(Color: TZColor; A: Byte): TZColor;
begin
  Result := (Color and $00FFFFFF) or (TZColor(A) shl 24);
end;

function ZMix(C1, C2: TZColor; Amount: Single): TZColor;
var
  R1, G1, B1, A1, R2, G2, B2, A2: Integer;
begin
  if Amount <= 0 then Exit(C1);
  if Amount >= 1 then Exit(C2);
  A1 := (C1 shr 24) and $FF;
  R1 := (C1 shr 16) and $FF;
  G1 := (C1 shr 8) and $FF;
  B1 := C1 and $FF;
  A2 := (C2 shr 24) and $FF;
  R2 := (C2 shr 16) and $FF;
  G2 := (C2 shr 8) and $FF;
  B2 := C2 and $FF;
  Result := ZRGB(Round(R1 + (R2 - R1) * Amount), Round(G1 + (G2 - G1) * Amount),
    Round(B1 + (B2 - B1) * Amount), Round(A1 + (A2 - A1) * Amount));
end;

{$IFDEF MSWINDOWS}

constructor TZSurface.Create;
begin
  inherited Create;
  FWin := ZFTStudioRender.TZSurface.Create;
  FWidth := 0;
  FHeight := 0;
  FLastError := '';
end;

destructor TZSurface.Destroy;
begin
  FWin.Free;
  inherited Destroy;
end;

procedure TZSurface.Resize(AWidth, AHeight: Integer);
begin
  FWidth := AWidth;
  FHeight := AHeight;
  FWin.Resize(AWidth, AHeight);
end;

procedure TZSurface.BeginFrame;
begin
  FWin.BeginFrame;
end;

procedure TZSurface.EndFrame(TargetDC: HDC; DestX, DestY: Integer);
begin
  FWin.EndFrame(TargetDC, DestX, DestY);
end;

procedure TZSurface.Flush(ACanvas: TCanvas);
begin
  FWin.EndFrame(ACanvas.Handle, 0, 0);
  FLastError := FWin.LastError;
end;

procedure TZSurface.Clear(Color: TZColor);
begin
  FWin.Clear(Color);
end;

procedure TZSurface.FillRect(X, Y, W, H: Single; Color: TZColor);
begin
  FWin.FillRect(X, Y, W, H, Color);
end;

procedure TZSurface.FillGradientRect(X, Y, W, H: Single; Color1, Color2: TZColor; Vertical: Boolean);
begin
  FWin.FillGradientRect(X, Y, W, H, Color1, Color2, Vertical);
end;

procedure TZSurface.FillRoundRect(X, Y, W, H, R: Single; Color: TZColor);
begin
  FWin.FillRoundRect(X, Y, W, H, R, Color);
end;

procedure TZSurface.FillRoundRectGradient(X, Y, W, H, R: Single; Color1, Color2: TZColor; Vertical: Boolean);
begin
  FWin.FillRoundRectGradient(X, Y, W, H, R, Color1, Color2, Vertical);
end;

procedure TZSurface.StrokeRoundRect(X, Y, W, H, R: Single; Color: TZColor; LineWidth: Single);
begin
  FWin.StrokeRoundRect(X, Y, W, H, R, Color, LineWidth);
end;

procedure TZSurface.StrokeRoundRectGradient(X, Y, W, H, R: Single; Color1, Color2: TZColor; Vertical: Boolean; LineWidth: Single);
begin
  FWin.StrokeRoundRectGradient(X, Y, W, H, R, Color1, Color2, Vertical, LineWidth);
end;

procedure TZSurface.FillCircle(CX, CY, R: Single; Color: TZColor);
begin
  FWin.FillCircle(CX, CY, R, Color);
end;

procedure TZSurface.StrokeCircle(CX, CY, R: Single; Color: TZColor; LineWidth: Single);
begin
  FWin.StrokeCircle(CX, CY, R, Color, LineWidth);
end;

procedure TZSurface.Line(X1, Y1, X2, Y2: Single; Color: TZColor; LineWidth: Single);
begin
  FWin.Line(X1, Y1, X2, Y2, Color, LineWidth);
end;

procedure TZSurface.Arc(CX, CY, R, StartAngle, SweepAngle: Single; Color: TZColor; LineWidth: Single);
begin
  FWin.Arc(CX, CY, R, StartAngle, SweepAngle, Color, LineWidth);
end;

procedure TZSurface.StrokeLine(X1, Y1, X2, Y2: Single; Color: TZColor; LineWidth: Single);
begin
  FWin.StrokeLine(X1, Y1, X2, Y2, Color, LineWidth);
end;

procedure TZSurface.PushClipRect(X, Y, W, H: Single);
begin
  FWin.PushClipRect(X, Y, W, H);
end;

procedure TZSurface.PushClipRound(X, Y, W, H, R: Single);
begin
  FWin.PushClipRound(X, Y, W, H, R);
end;

procedure TZSurface.ResetClip;
begin
  FWin.ResetClip;
end;

function TZSurface.TextWidth(const S: string; SizePx: Single; Bold: Boolean): Single;
begin
  Result := FWin.TextWidth(S, SizePx, Bold);
end;

function TZSurface.LineHeight(SizePx: Single): Single;
begin
  Result := FWin.LineHeight(SizePx);
end;

function TZSurface.MeasureWrapped(const S: string; MaxWidth, SizePx: Single; Bold: Boolean; LineSpacing: Single): Single;
begin
  Result := FWin.MeasureWrapped(S, MaxWidth, SizePx, Bold, LineSpacing);
end;

procedure TZSurface.Text(const S: string; X, Y, MaxWidth, SizePx: Single; Color: TZColor; Bold: Boolean; Align: TZTextAlign; Ellipsis: Boolean);
begin
  FWin.Text(S, X, Y, MaxWidth, SizePx, Color, Bold, ZFTStudioRender.TZTextAlign(Ord(Align)), Ellipsis);
end;

function TZSurface.Paragraph(const S: string; X, Y, MaxWidth, SizePx: Single; Color: TZColor; Bold: Boolean; LineSpacing: Single; Align: TZTextAlign): Single;
begin
  Result := FWin.Paragraph(S, X, Y, MaxWidth, SizePx, Color, Bold, LineSpacing, ZFTStudioRender.TZTextAlign(Ord(Align)));
end;

function TZSurface.DrawImage(const FileName: string; X, Y, W, H, R: Single): Boolean;
begin
  Result := FWin.DrawImage(FileName, X, Y, W, H, R);
end;

procedure TZSurface.ClearImageCache;
begin
  FWin.ClearImageCache;
end;

{$ELSE}

function ZColorToLCL(Color: TZColor): TColor; inline;
begin
  // TZColor is ARGB (R in bits 16..23, B in bits 0..7); LCL TColor is $00BBGGRR.
  Result := TColor(((Color shr 16) and $FF) or
    (Color and $FF00) or
    ((Color and $FF) shl 16));
end;

constructor TZSurface.Create;
begin
  inherited Create;
  FBitmap := TBitmap.Create;
  FWidth := 0;
  FHeight := 0;
  FLastError := '';
end;

destructor TZSurface.Destroy;
var
  I: Integer;
begin
  ClearImageCache;
  FBitmap.Free;
  inherited Destroy;
end;

procedure TZSurface.Resize(AWidth, AHeight: Integer);
begin
  if AWidth < 1 then AWidth := 1;
  if AHeight < 1 then AHeight := 1;
  if (FBitmap.Width <> AWidth) or (FBitmap.Height <> AHeight) then
    FBitmap.SetSize(AWidth, AHeight);
  FWidth := AWidth;
  FHeight := AHeight;
end;

procedure TZSurface.BeginFrame;
begin
  FBitmap.Canvas.Brush.Style := bsSolid;
  FBitmap.Canvas.Pen.Style := psSolid;
end;

procedure TZSurface.EndFrame(TargetDC: HDC; DestX, DestY: Integer);
begin
  // Fallback surface is flushed with Flush(ACanvas).
end;

procedure TZSurface.Flush(ACanvas: TCanvas);
begin
  if (ACanvas = nil) or (FBitmap = nil) then Exit;
  ACanvas.Draw(0, 0, FBitmap);
end;

procedure TZSurface.Clear(Color: TZColor);
begin
  FBitmap.Canvas.Brush.Style := bsSolid;
  FBitmap.Canvas.Brush.Color := ZColorToLCL(Color);
  FBitmap.Canvas.FillRect(0, 0, FWidth, FHeight);
end;

procedure TZSurface.FillRect(X, Y, W, H: Single; Color: TZColor);
begin
  FBitmap.Canvas.Brush.Style := bsSolid;
  FBitmap.Canvas.Brush.Color := ZColorToLCL(Color);
  FBitmap.Canvas.Pen.Style := psClear;
  FBitmap.Canvas.FillRect(Rect(Round(X), Round(Y), Round(X + W), Round(Y + H)));
end;

procedure TZSurface.FillGradientRect(X, Y, W, H: Single; Color1, Color2: TZColor; Vertical: Boolean);
var
  I, N: Integer;
  C: TZColor;
begin
  N := 16;
  for I := 0 to N - 1 do
  begin
    C := ZMix(Color1, Color2, I / (N - 1));
    if Vertical then
      FillRect(X, Y + H * I / N, W, H / N + 1, C)
    else
      FillRect(X + W * I / N, Y, W / N + 1, H, C);
  end;
end;

procedure TZSurface.FillRoundRect(X, Y, W, H, R: Single; Color: TZColor);
var
  RR: Integer;
begin
  if (W <= 0) or (H <= 0) then Exit;
  RR := Round(Min(Min(R, W / 2), H / 2));
  FBitmap.Canvas.Brush.Style := bsSolid;
  FBitmap.Canvas.Brush.Color := ZColorToLCL(Color);
  FBitmap.Canvas.Pen.Style := psClear;
  FBitmap.Canvas.RoundRect(Round(X), Round(Y), Round(X + W), Round(Y + H), RR, RR);
end;

procedure TZSurface.FillRoundRectGradient(X, Y, W, H, R: Single; Color1, Color2: TZColor; Vertical: Boolean);
begin
  FillRoundRect(X, Y, W, H, R, ZMix(Color1, Color2, 0.5));
end;

procedure TZSurface.StrokeRoundRect(X, Y, W, H, R: Single; Color: TZColor; LineWidth: Single);
var
  RR: Integer;
begin
  if (W <= 0) or (H <= 0) then Exit;
  RR := Round(Min(Min(R, W / 2), H / 2));
  FBitmap.Canvas.Brush.Style := bsClear;
  FBitmap.Canvas.Pen.Style := psSolid;
  FBitmap.Canvas.Pen.Color := ZColorToLCL(Color);
  FBitmap.Canvas.Pen.Width := Max(1, Round(LineWidth));
  FBitmap.Canvas.RoundRect(Round(X), Round(Y), Round(X + W), Round(Y + H), RR, RR);
end;

procedure TZSurface.StrokeRoundRectGradient(X, Y, W, H, R: Single; Color1, Color2: TZColor; Vertical: Boolean; LineWidth: Single);
begin
  StrokeRoundRect(X, Y, W, H, R, ZMix(Color1, Color2, 0.5), LineWidth);
end;

procedure TZSurface.FillCircle(CX, CY, R: Single; Color: TZColor);
begin
  FBitmap.Canvas.Brush.Style := bsSolid;
  FBitmap.Canvas.Brush.Color := ZColorToLCL(Color);
  FBitmap.Canvas.Pen.Style := psClear;
  FBitmap.Canvas.Ellipse(Round(CX - R), Round(CY - R), Round(CX + R), Round(CY + R));
end;

procedure TZSurface.StrokeCircle(CX, CY, R: Single; Color: TZColor; LineWidth: Single);
begin
  FBitmap.Canvas.Brush.Style := bsClear;
  FBitmap.Canvas.Pen.Style := psSolid;
  FBitmap.Canvas.Pen.Color := ZColorToLCL(Color);
  FBitmap.Canvas.Pen.Width := Max(1, Round(LineWidth));
  FBitmap.Canvas.Ellipse(Round(CX - R), Round(CY - R), Round(CX + R), Round(CY + R));
end;

procedure TZSurface.Line(X1, Y1, X2, Y2: Single; Color: TZColor; LineWidth: Single);
begin
  FBitmap.Canvas.Pen.Style := psSolid;
  FBitmap.Canvas.Pen.Color := ZColorToLCL(Color);
  FBitmap.Canvas.Pen.Width := Max(1, Round(LineWidth));
  FBitmap.Canvas.MoveTo(Round(X1), Round(Y1));
  FBitmap.Canvas.LineTo(Round(X2), Round(Y2));
end;

procedure TZSurface.Arc(CX, CY, R, StartAngle, SweepAngle: Single; Color: TZColor; LineWidth: Single);
begin
  // Decorative arcs are skipped on the fallback surface.
end;

procedure TZSurface.StrokeLine(X1, Y1, X2, Y2: Single; Color: TZColor; LineWidth: Single);
begin
  Line(X1, Y1, X2, Y2, Color, LineWidth);
end;

procedure TZSurface.PushClipRect(X, Y, W, H: Single);
begin
  // no-op: fallback widgets paint within their own client clipping.
end;

procedure TZSurface.PushClipRound(X, Y, W, H, R: Single);
begin
  // no-op
end;

procedure TZSurface.ResetClip;
begin
  // no-op
end;

procedure TZSurface.SetCanvasFont(SizePx: Single; Bold: Boolean);
begin
  FBitmap.Canvas.Font.Name := PickUIFont;
  FBitmap.Canvas.Font.Size := Max(7, Round(SizePx * 0.75));
  if Bold then
    FBitmap.Canvas.Font.Style := [fsBold]
  else
    FBitmap.Canvas.Font.Style := [];
end;

function TZSurface.TextWidth(const S: string; SizePx: Single; Bold: Boolean): Single;
begin
  SetCanvasFont(SizePx, Bold);
  Result := FBitmap.Canvas.TextWidth(S);
end;

function TZSurface.LineHeight(SizePx: Single): Single;
begin
  Result := SizePx * 1.45;
end;

function TZSurface.WrapText(const S: string; MaxWidth, SizePx: Single; Bold: Boolean;
  out ALines: TStringList): Single;
var
  I, Start, LastBreak: Integer;
  Cur, Cand: string;
  Ch: Char;
  NeedBreak: Boolean;
begin
  ALines := TStringList.Create;
  SetCanvasFont(SizePx, Bold);
  if S = '' then
  begin
    ALines.Add('');
    Result := LineHeight(SizePx);
    Exit;
  end;
  Cur := '';
  for I := 1 to Length(S) do
  begin
    Ch := S[I];
    if Ch = #10 then Continue;
    if Ch = #13 then
    begin
      ALines.Add(Cur);
      Cur := '';
      Continue;
    end;
    Cand := Cur + Ch;
    NeedBreak := FBitmap.Canvas.TextWidth(Cand) > MaxWidth;
    if NeedBreak and (Ch <> ' ') and (Length(Cur) > 0) then
    begin
      // try to break at the last space for Latin words
      LastBreak := 0;
      for Start := Length(Cur) downto Max(1, Length(Cur) - 24) do
        if Cur[Start] = ' ' then
        begin
          LastBreak := Start;
          Break;
        end;
      if (LastBreak > 0) and (Ord(Ch) < 128) then
      begin
        ALines.Add(Copy(Cur, 1, LastBreak - 1));
        Cur := Copy(Cur, LastBreak + 1, MaxInt) + Ch;
      end
      else
      begin
        ALines.Add(Cur);
        Cur := Ch;
      end;
    end
    else
      Cur := Cand;
  end;
  ALines.Add(Cur);
  Result := ALines.Count * SizePx * 1.55;
end;

function TZSurface.MeasureWrapped(const S: string; MaxWidth, SizePx: Single; Bold: Boolean; LineSpacing: Single): Single;
var
  Lines: TStringList;
begin
  WrapText(S, MaxWidth, SizePx, Bold, Lines);
  try
    Result := Lines.Count * SizePx * LineSpacing;
  finally
    Lines.Free;
  end;
end;

procedure TZSurface.Text(const S: string; X, Y, MaxWidth, SizePx: Single; Color: TZColor;
  Bold: Boolean; Align: TZTextAlign; Ellipsis: Boolean);
var
  T: string;
  TW: Single;
  DrawX: Single;
begin
  if S = '' then Exit;
  SetCanvasFont(SizePx, Bold);
  FBitmap.Canvas.Brush.Style := bsClear;
  FBitmap.Canvas.Font.Color := ZColorToLCL(Color);
  T := S;
  TW := FBitmap.Canvas.TextWidth(T);
  if Ellipsis and (TW > MaxWidth) and (MaxWidth > 10) then
  begin
    while (Length(T) > 1) and (TW > MaxWidth) do
    begin
      Delete(T, Length(T), 1);
      TW := FBitmap.Canvas.TextWidth(T + '…');
      if TW <= MaxWidth then
      begin
        T := T + '…';
        Break;
      end;
    end;
  end;
  case Align of
    zaCenter: DrawX := X + (MaxWidth - TW) / 2;
    zaRight: DrawX := X + MaxWidth - TW;
  else
    DrawX := X;
  end;
  FBitmap.Canvas.TextOut(Round(DrawX), Round(Y), T);
end;

function TZSurface.Paragraph(const S: string; X, Y, MaxWidth, SizePx: Single; Color: TZColor;
  Bold: Boolean; LineSpacing: Single; Align: TZTextAlign): Single;
var
  Lines: TStringList;
  I: Integer;
  LY: Single;
begin
  WrapText(S, MaxWidth, SizePx, Bold, Lines);
  try
    SetCanvasFont(SizePx, Bold);
    FBitmap.Canvas.Brush.Style := bsClear;
    FBitmap.Canvas.Font.Color := ZColorToLCL(Color);
    LY := Y;
    for I := 0 to Lines.Count - 1 do
    begin
      Text(Lines[I], X, LY, MaxWidth, SizePx, Color, Bold, Align, False);
      LY := LY + SizePx * LineSpacing;
    end;
    Result := Lines.Count * SizePx * LineSpacing;
  finally
    Lines.Free;
  end;
end;

function TZSurface.DrawImage(const FileName: string; X, Y, W, H, R: Single): Boolean;
var
  I: Integer;
  Pic: TPortableNetworkGraphic;
begin
  Result := False;
  if (FileName = '') or not FileExists(FileName) then Exit;
  I := -1;
  for I := 0 to High(FImages) do
    if FImages[I].Path = FileName then Break;
  if (I < 0) or (I > High(FImages)) or (FImages[I].Path <> FileName) then
  begin
    Pic := TPortableNetworkGraphic.Create;
    try
      Pic.LoadFromFile(FileName);
    except
      Pic.Free;
      Exit;
    end;
    I := Length(FImages);
    SetLength(FImages, I + 1);
    FImages[I].Path := FileName;
    FImages[I].Pic := Pic;
    FImages[I].W := Pic.Width;
    FImages[I].H := Pic.Height;
  end;
  FBitmap.Canvas.StretchDraw(Rect(Round(X), Round(Y), Round(X + W), Round(Y + H)), FImages[I].Pic);
  Result := True;
end;

procedure TZSurface.ClearImageCache;
var
  I: Integer;
begin
  for I := 0 to High(FImages) do
    FImages[I].Pic.Free;
  SetLength(FImages, 0);
end;

{$ENDIF}

end.