unit ZFTStudioUiKit;

{ Z-Studio 2.15 dialog UI kit: rounded flat buttons with SDCPP glyph icons,
  card panels and gradient dialog headers shared by all LCL dialogs. All
  visible dialog structure stays in .lfm files; this unit only supplies the
  reusable visual primitives. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls, LMessages, LCLType,
  ZFTStudioSurface, ZFTStudio.Theme;

type
  TZButtonKind = (zbkSecondary, zbkPrimary, zbkGhost, zbkDanger, zbkSubtle);

  TZFlatButton = class(TCustomControl)
  private
    FKind: TZButtonKind;
    FGlyph: string;
    FIconSize: Integer;
    FCornerRadius: Integer;
    FHover: Boolean;
    FDown: Boolean;
    FSurface: TZSurface;
    procedure SetKind(AValue: TZButtonKind);
    procedure SetGlyph(const AValue: string);
    procedure SetIconSize(AValue: Integer);
    procedure SetCornerRadius(AValue: Integer);
    procedure CMMouseEnter(var Msg: TLMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Msg: TLMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
    property TabOrder;
    property Caption;
    property Enabled;
    property Visible;
    property OnClick;
    property Kind: TZButtonKind read FKind write SetKind default zbkSecondary;
    property Glyph: string read FGlyph write SetGlyph;
    property IconSize: Integer read FIconSize write SetIconSize default 18;
    property CornerRadius: Integer read FCornerRadius write SetCornerRadius default 10;
  end;

  TZCardPanel = class(TPanel)
  private
    FRadius: Integer;
    FFillColor: TColor;
    FBorderColor: TColor;
    FShowBorder: Boolean;
    FSurface: TZSurface;
    procedure SetRadius(AValue: Integer);
    procedure SetFillColor(AValue: TColor);
    procedure SetBorderColor(AValue: TColor);
    procedure SetShowBorder(AValue: Boolean);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Radius: Integer read FRadius write SetRadius default 12;
    property FillColor: TColor read FFillColor write SetFillColor default clDefault;
    property BorderColor: TColor read FBorderColor write SetBorderColor default clDefault;
    property ShowBorder: Boolean read FShowBorder write SetShowBorder default True;
  end;


  TZRailButton = class(TCustomControl)
  private
    FActive: Boolean;
    FGlyph: string;
    FHover: Boolean;
    FSurface: TZSurface;
    procedure SetActive(AValue: Boolean);
    procedure SetGlyph(const AValue: string);
    procedure CMMouseEnter(var Msg: TLMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Msg: TLMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
    property TabOrder;
    property Caption;
    property Glyph: string read FGlyph write SetGlyph;
    property Active: Boolean read FActive write SetActive default False;
    property Enabled;
    property Visible;
    property Hint;
    property ShowHint;
    property OnClick;
  end;

  TZDialogHeader = class(TCustomControl)
  private
    FTitle: string;
    FSubtitle: string;
    FGlyph: string;
    FBadge: string;
    FSurface: TZSurface;
    procedure SetTitle(const AValue: string);
    procedure SetSubtitle(const AValue: string);
    procedure SetGlyph(const AValue: string);
    procedure SetBadge(const AValue: string);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
    property TabOrder;
    property Title: string read FTitle write SetTitle;
    property Subtitle: string read FSubtitle write SetSubtitle;
    property Glyph: string read FGlyph write SetGlyph;
    property Badge: string read FBadge write SetBadge;
  end;

function ZUiIconDir: string;
function ZUiIconPath(const Name: string; WhiteVariant: Boolean): string;
function LclColorToZ(C: TColor): TZColor;
procedure ZInvalidateTree(AControl: TControl);

implementation

var
  GZIconDir: string;
  GZIconDirChecked: Boolean = False;

function LclColorToZ(C: TColor): TZColor;
var
  V: LongInt;
begin
  V := ColorToRGB(C);
  Result := ZRGB(V and $FF, (V shr 8) and $FF, (V shr 16) and $FF);
end;

function ZUiIconDir: string;
var
  Dir: string;
  I: Integer;
begin
  if GZIconDirChecked then
    Exit(GZIconDir);
  GZIconDirChecked := True;
  GZIconDir := '';
  Dir := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  for I := 0 to 4 do
  begin
    if DirectoryExists(Dir + PathDelim + 'assets' + PathDelim + 'icons' + PathDelim + 'ui') then
    begin
      GZIconDir := Dir + PathDelim + 'assets' + PathDelim + 'icons' + PathDelim + 'ui';
      Exit;
    end;
    Dir := ExcludeTrailingPathDelimiter(ExtractFileDir(Dir));
    if Dir = '' then
      Break;
  end;
  if DirectoryExists(GetCurrentDir + PathDelim + 'assets' + PathDelim + 'icons' + PathDelim + 'ui') then
    GZIconDir := GetCurrentDir + PathDelim + 'assets' + PathDelim + 'icons' + PathDelim + 'ui';
  Result := GZIconDir;
end;

function ZUiIconPath(const Name: string; WhiteVariant: Boolean): string;
var
  Base, Suffix, LegacySuffix, Legacy: string;
begin
  Result := '';
  if Trim(Name) = '' then
    Exit;
  Base := ZUiIconDir;
  if Base = '' then
    Exit;
  if WhiteVariant then
  begin
    Suffix := '_w.png';
    LegacySuffix := 'white';
  end
  else if GZFTPalette.Light then
  begin
    Suffix := '_d.png';
    // zFileTunnel legacy set: ic_<name>_24_light is the glyph drawn ON light surfaces.
    LegacySuffix := 'light';
  end
  else
  begin
    Suffix := '_l.png';
    LegacySuffix := 'dark';
  end;
  Result := Base + PathDelim + LowerCase(Trim(Name)) + Suffix;
  if FileExists(Result) then
    Exit;
  { Fallback: zFileTunnel's own SDCPP icon set ic_<name>_24_<variant>.png }
  Legacy := IncludeTrailingPathDelimiter(ExtractFileDir(Base)) +
    'ic_' + LowerCase(Trim(Name)) + '_24_' + LegacySuffix + '.png';
  if FileExists(Legacy) then
    Result := Legacy
  else
    Result := '';
end;

procedure ZInvalidateTree(AControl: TControl);
var
  I: Integer;
begin
  if AControl = nil then
    Exit;
  AControl.Invalidate;
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      ZInvalidateTree(TWinControl(AControl).Controls[I]);
end;

{ TZFlatButton }

constructor TZFlatButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FKind := zbkSecondary;
  FGlyph := '';
  FIconSize := 18;
  FCornerRadius := 10;
  FHover := False;
  FDown := False;
  TabStop := True;
  DoubleBuffered := True;
  Cursor := crHandPoint;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TZFlatButton.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZFlatButton.SetKind(AValue: TZButtonKind);
begin
  if FKind = AValue then
    Exit;
  FKind := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetGlyph(const AValue: string);
begin
  if FGlyph = AValue then
    Exit;
  FGlyph := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetIconSize(AValue: Integer);
begin
  if FIconSize = AValue then
    Exit;
  FIconSize := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetCornerRadius(AValue: Integer);
begin
  if FCornerRadius = AValue then
    Exit;
  FCornerRadius := AValue;
  Invalidate;
end;

procedure TZFlatButton.CMMouseEnter(var Msg: TLMessage);
begin
  FHover := True;
  Invalidate;
end;

procedure TZFlatButton.CMMouseLeave(var Msg: TLMessage);
begin
  FHover := False;
  FDown := False;
  Invalidate;
end;

procedure TZFlatButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled then
  begin
    FDown := True;
    Invalidate;
  end;
end;

procedure TZFlatButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  WasDown: Boolean;
begin
  inherited MouseUp(Button, Shift, X, Y);
  WasDown := FDown;
  FDown := False;
  Invalidate;
  if WasDown and Enabled and (Button = mbLeft) and (X >= 0) and (Y >= 0) and (X < ClientWidth) and (Y < ClientHeight) then
    Click;
end;

procedure TZFlatButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Enabled and ((Key = VK_SPACE) or (Key = VK_RETURN)) then
  begin
    Click;
    Key := 0;
  end;
end;

procedure TZFlatButton.Paint;
var
  W, H, R, IW, IH: Integer;
  BgC, FgC, BdC: TZColor;
  TxtW, TotalW, TX, IX, TY: Single;
  CaptionText: string;
  IconFile: string;
  WhiteIcon: Boolean;
  HasBorder: Boolean;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  FSurface.Clear(LclColorToZ(Parent.Color));

  if not Enabled then
  begin
    BgC := LclColorToZ(GZFTPalette.SurfaceAlt);
    FgC := LclColorToZ(GZFTPalette.Muted);
    BdC := LclColorToZ(GZFTPalette.Border);
    HasBorder := True;
  end
  else
  begin
    case FKind of
      zbkPrimary:
        begin
          if FDown then
            BgC := LclColorToZ(GZFTPalette.AccentHover)
          else if FHover then
            BgC := LclColorToZ(GZFTPalette.AccentHover)
          else
            BgC := LclColorToZ(GZFTPalette.Accent);
          if GZFTPalette.Light then
            FgC := ZRGB($FF, $FF, $FF)
          else
            FgC := ZRGB($0B, $11, $20);
          BdC := BgC;
          HasBorder := False;
        end;
      zbkDanger:
        begin
          BgC := LclColorToZ(GZFTPalette.DangerSoft);
          FgC := LclColorToZ(GZFTPalette.Danger);
          BdC := FgC;
          HasBorder := True;
        end;
      zbkGhost:
        begin
          BgC := LclColorToZ(GZFTPalette.Bg);
          FgC := LclColorToZ(GZFTPalette.Text);
          BdC := BgC;
          HasBorder := False;
          if FDown then
            BgC := LclColorToZ(GZFTPalette.AccentSoft)
          else if FHover then
            BgC := LclColorToZ(GZFTPalette.SurfaceAlt);
        end;
      zbkSubtle:
        begin
          BgC := LclColorToZ(GZFTPalette.SurfaceAlt);
          FgC := LclColorToZ(GZFTPalette.Text);
          BdC := LclColorToZ(GZFTPalette.Border);
          HasBorder := True;
          if FHover then
            BgC := LclColorToZ(GZFTPalette.AccentSoft);
        end;
    else
      begin
        BgC := LclColorToZ(GZFTPalette.Surface);
        FgC := LclColorToZ(GZFTPalette.Text);
        BdC := LclColorToZ(GZFTPalette.Border);
        HasBorder := True;
        if FDown then
        begin
          BgC := LclColorToZ(GZFTPalette.AccentSoft);
          BdC := LclColorToZ(GZFTPalette.Accent);
        end
        else if FHover then
        begin
          BgC := LclColorToZ(GZFTPalette.AccentSoft);
          BdC := LclColorToZ(GZFTPalette.Accent);
        end;
      end;
    end;
  end;

  R := FCornerRadius;
  if R > H div 2 then
    R := H div 2;
  FSurface.FillRoundRect(0.5, 0.5, W - 1, H - 1, R, BgC);
  if HasBorder then
    FSurface.StrokeRoundRect(0.5, 0.5, W - 1, H - 1, R, BdC, 1);
  if Focused and Enabled then
    FSurface.StrokeRoundRect(2.5, 2.5, W - 5, H - 5, Max(3, R - 2),
      ZAlpha(LclColorToZ(GZFTPalette.Accent), 130), 1.4);

  CaptionText := Caption;
  WhiteIcon := ((FKind = zbkPrimary) and GZFTPalette.Light) or (FKind = zbkDanger);
  IconFile := '';
  if FGlyph <> '' then
    IconFile := ZUiIconPath(FGlyph, WhiteIcon);
  if (IconFile = '') and (FGlyph <> '') then
    IconFile := ZUiIconPath(FGlyph, False);

  IW := FIconSize;
  IH := FIconSize;
  TxtW := 0;
  if CaptionText <> '' then
    TxtW := FSurface.TextWidth(CaptionText, 13, FKind = zbkPrimary);
  TotalW := TxtW;
  if IconFile <> '' then
  begin
    if CaptionText <> '' then
      TotalW := TotalW + IW + 7
    else
      TotalW := IW;
  end;
  IX := (W - TotalW) / 2;
  TX := IX;
  if IconFile <> '' then
  begin
    FSurface.DrawImage(IconFile, Round(IX), Round((H - IH) / 2), IW, IH, 0);
    TX := IX + IW + 7;
  end;
  if CaptionText <> '' then
  begin
    TY := (H - 13 * 1.32) / 2;
    FSurface.Text(CaptionText, TX, TY, TxtW + 4, 13, FgC, FKind = zbkPrimary, zaLeft, False);
  end;

  FSurface.Flush(Canvas);
end;

{ TZCardPanel }

constructor TZCardPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  BevelOuter := bvNone;
  BevelInner := bvNone;
  FRadius := 12;
  FFillColor := clDefault;
  FBorderColor := clDefault;
  FShowBorder := True;
  DoubleBuffered := True;
end;

destructor TZCardPanel.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZCardPanel.SetRadius(AValue: Integer);
begin
  if FRadius = AValue then Exit;
  FRadius := AValue;
  Invalidate;
end;

procedure TZCardPanel.SetFillColor(AValue: TColor);
begin
  if FFillColor = AValue then Exit;
  FFillColor := AValue;
  Invalidate;
end;

procedure TZCardPanel.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TZCardPanel.SetShowBorder(AValue: Boolean);
begin
  if FShowBorder = AValue then Exit;
  FShowBorder := AValue;
  Invalidate;
end;


{ TZRailButton }

constructor TZRailButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FActive := False;
  FGlyph := '';
  FHover := False;
  TabStop := True;
  DoubleBuffered := True;
  Cursor := crHandPoint;
  ControlStyle := ControlStyle + [csOpaque];
  Width := 64;
  Height := 66;
end;

destructor TZRailButton.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZRailButton.SetActive(AValue: Boolean);
begin
  if FActive = AValue then Exit;
  FActive := AValue;
  Invalidate;
end;

procedure TZRailButton.SetGlyph(const AValue: string);
begin
  if FGlyph = AValue then Exit;
  FGlyph := AValue;
  Invalidate;
end;

procedure TZRailButton.CMMouseEnter(var Msg: TLMessage);
begin
  inherited;
  FHover := True;
  Invalidate;
end;

procedure TZRailButton.CMMouseLeave(var Msg: TLMessage);
begin
  inherited;
  FHover := False;
  Invalidate;
end;

procedure TZRailButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button = mbLeft then SetFocus;
end;

procedure TZRailButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if Enabled and (Button = mbLeft) and (X >= 0) and (Y >= 0) and (X < ClientWidth) and (Y < ClientHeight) then
    Click;
end;

procedure TZRailButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Enabled and ((Key = VK_SPACE) or (Key = VK_RETURN)) then
  begin
    Click;
    Key := 0;
  end;
end;

procedure TZRailButton.Paint;
var
  W, H, TX, TY, IW: Integer;
  TileC, GlyphC, CapC: TZColor;
  IconFile: string;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  FSurface.Clear(LclColorToZ(Parent.Color));

  TX := (W - 44) div 2;
  TY := 4;
  if FActive then
  begin
    if GZFTPalette.Light then
      FSurface.FillRoundRectGradient(TX, TY, 44, 40, 13,
        ZRGB($43, $38, $CA), ZRGB($7C, $3A, $ED), False)
    else
      FSurface.FillRoundRectGradient(TX, TY, 44, 40, 13,
        ZRGB($63, $66, $F1), ZRGB($8B, $5C, $F6), False);
    GlyphC := ZRGB($FF, $FF, $FF);
    CapC := LclColorToZ(GZFTPalette.Accent);
  end
  else
  begin
    if FHover then
      FSurface.FillRoundRect(TX, TY, 44, 40, 13, LclColorToZ(GZFTPalette.AccentSoft));
    GlyphC := LclColorToZ(GZFTPalette.TextSoft);
    CapC := LclColorToZ(GZFTPalette.Muted);
  end;

  IconFile := ZUiIconPath(FGlyph, FActive);
  if (IconFile = '') and (FGlyph <> '') then
    IconFile := ZUiIconPath(FGlyph, False);
  if IconFile <> '' then
  begin
    IW := 22;
    FSurface.DrawImage(IconFile, TX + (44 - IW) div 2, TY + (40 - IW) div 2, IW, IW, 0);
  end
  else
    FSurface.Text(FGlyph, TX, TY + 10, 44, 15, GlyphC, True, zaCenter, False);

  if Caption <> '' then
    FSurface.Text(Caption, 2, TY + 44, W - 4, 10.5, CapC, FActive, zaCenter, False);
  if Focused and Enabled then
    FSurface.StrokeRoundRect(TX + 1, TY + 1, 42, 38, 12,
      ZAlpha(LclColorToZ(GZFTPalette.Accent), 140), 1.2);
  FSurface.Flush(Canvas);
end;

procedure TZCardPanel.Paint;
var
  W, H: Integer;
  FillC, BorderC, CornerC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if FFillColor = clDefault then
    FillC := LclColorToZ(GZFTPalette.Surface)
  else
    FillC := LclColorToZ(FFillColor);
  if FBorderColor = clDefault then
    BorderC := LclColorToZ(GZFTPalette.Border)
  else
    BorderC := LclColorToZ(FBorderColor);
  CornerC := LclColorToZ(Color);
  FSurface.Clear(CornerC);
  FSurface.FillRoundRect(0.5, 0.5, W - 1, H - 1, FRadius, FillC);
  if FShowBorder then
    FSurface.StrokeRoundRect(0.5, 0.5, W - 1, H - 1, FRadius, BorderC, 1);
  FSurface.Flush(Canvas);
end;

{ TZDialogHeader }

constructor TZDialogHeader.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FTitle := '';
  FSubtitle := '';
  FGlyph := 'grid';
  FBadge := 'Z-STUDIO 2.15';
  DoubleBuffered := True;
  Color := clBtnFace;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TZDialogHeader.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZDialogHeader.SetTitle(const AValue: string);
begin
  if FTitle = AValue then Exit;
  FTitle := AValue;
  Invalidate;
end;

procedure TZDialogHeader.SetSubtitle(const AValue: string);
begin
  if FSubtitle = AValue then Exit;
  FSubtitle := AValue;
  Invalidate;
end;

procedure TZDialogHeader.SetGlyph(const AValue: string);
begin
  if FGlyph = AValue then Exit;
  FGlyph := AValue;
  Invalidate;
end;

procedure TZDialogHeader.SetBadge(const AValue: string);
begin
  if FBadge = AValue then Exit;
  FBadge := AValue;
  Invalidate;
end;

procedure TZDialogHeader.Paint;
var
  W, H: Integer;
  C1, C2, DecoC, TitleC, SubC, BadgeBg, BadgeFg: TZColor;
  IconFile: string;
  BadgeW: Integer;
  I: Integer;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if GZFTPalette.Light then
  begin
    C1 := ZRGB($FF, $FF, $FF);
    C2 := ZRGB($EE, $F2, $FF);
    DecoC := ZRGB($C7, $D2, $FE, 70);
    TitleC := LclColorToZ(GZFTPalette.Text);
    SubC := LclColorToZ(GZFTPalette.Muted);
    BadgeBg := LclColorToZ(GZFTPalette.AccentSoft);
    BadgeFg := LclColorToZ(GZFTPalette.Accent);
  end
  else
  begin
    C1 := ZRGB($11, $1C, $32);
    C2 := ZRGB($1B, $2A, $4A);
    DecoC := ZRGB($81, $8C, $F8, 40);
    TitleC := LclColorToZ(GZFTPalette.Text);
    SubC := LclColorToZ(GZFTPalette.Muted);
    BadgeBg := LclColorToZ(GZFTPalette.AccentSoft);
    BadgeFg := LclColorToZ(GZFTPalette.Accent);
  end;
  FSurface.FillRect(0, 0, W, H, C1);
  FSurface.FillRoundRectGradient(0, 0, W, H, 0, C1, C2, False);
  { soft decorative rings on the right, clipped inside header }
  FSurface.PushClipRect(0, 0, W, H);
  for I := 0 to 2 do
    FSurface.StrokeCircle(W - 54, H div 2, 34 + I * 24, DecoC, 1.4);
  FSurface.FillCircle(W - 54, H div 2, 26, ZAlpha(ZRGB($43, $38, $CA), 16));
  FSurface.ResetClip;
  FSurface.Line(0, H - 0.5, W, H - 0.5, LclColorToZ(GZFTPalette.Border), 1);

  { icon tile }
  FSurface.FillRoundRectGradient(22, (H - 44) div 2, 44, 44, 13,
    ZRGB($43, $38, $CA), ZRGB($0D, $94, $88), False);
  IconFile := ZUiIconPath(FGlyph, True);
  if IconFile <> '' then
    FSurface.DrawImage(IconFile, 34, (H - 20) div 2, 20, 20, 0)
  else
    FSurface.Text('Z', 22, (H - 44) div 2 + 14, 44, 16, ZRGB($FF, $FF, $FF), True, zaCenter, False);

  FSurface.Text(FTitle, 80, 15, W - 270, 20, TitleC, True, zaLeft, True);
  FSurface.Text(FSubtitle, 80, 44, W - 190, 12, SubC, False, zaLeft, True);

  if FBadge <> '' then
  begin
    BadgeW := Round(FSurface.TextWidth(FBadge, 9.5, True)) + 20;
    FSurface.FillRoundRect(W - BadgeW - 22, (H - 24) div 2, BadgeW, 24, 12, BadgeBg);
    FSurface.Text(FBadge, W - BadgeW - 22, (H - 24) div 2 + 6, BadgeW, 9.5, BadgeFg, True, zaCenter, False);
  end;
  FSurface.Flush(Canvas);
end;

initialization
  RegisterClasses([TZFlatButton, TZCardPanel, TZDialogHeader, TZRailButton]);
end.