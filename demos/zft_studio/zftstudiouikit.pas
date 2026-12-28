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
    FGradient: Boolean;
    FSurface: TZSurface;
    procedure SetRadius(AValue: Integer);
    procedure SetFillColor(AValue: TColor);
    procedure SetBorderColor(AValue: TColor);
    procedure SetShowBorder(AValue: Boolean);
    procedure SetGradient(AValue: Boolean);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Radius: Integer read FRadius write SetRadius default 16;
    property FillColor: TColor read FFillColor write SetFillColor default clDefault;
    property BorderColor: TColor read FBorderColor write SetBorderColor default clDefault;
    property ShowBorder: Boolean read FShowBorder write SetShowBorder default True;
    property Gradient: Boolean read FGradient write SetGradient default False;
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

  TZToggleSwitch = class(TCustomControl)
  private
    FChecked: Boolean;
    FOnChange: TNotifyEvent;
    FSurface: TZSurface;
    FHover: Boolean;
    procedure SetChecked(AValue: Boolean);
    procedure CMMouseEnter(var Msg: TLMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Msg: TLMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Toggle;
  published
    property Align;
    property Anchors;
    property TabOrder;
    property TabStop;
    property Enabled;
    property Visible;
    property Hint;
    property ShowHint;
    property Caption;
    property Color;
    property Checked: Boolean read FChecked write SetChecked default False;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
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
begin
  inherited MouseUp(Button, Shift, X, Y);
  // TControl.WMLButtonUp already invokes Click when the left button is
  // released inside the control. Do not call Click again here or every
  // single click fires OnClick twice (duplicate uploads, double theme toggle).
  FDown := False;
  Invalidate;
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
  if (Enabled and (FKind = zbkPrimary)) then
  begin
    if FHover or FDown then
      FSurface.FillRoundRectGradient(0.5, 0.5, W - 1, H - 1, R,
        ZRGB($43, $38, $CA), ZRGB($6D, $28, $D9), False)
    else
      FSurface.FillRoundRectGradient(0.5, 0.5, W - 1, H - 1, R,
        ZRGB($4F, $46, $E5), ZRGB($7C, $3A, $ED), False);
  end
  else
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
    TxtW := FSurface.TextWidth(CaptionText, 13.8, Enabled);
  TotalW := TxtW;
  if IconFile <> '' then
  begin
    if CaptionText <> '' then
      TotalW := TotalW + IW + 8
    else
      TotalW := IW;
  end;
  IX := (W - TotalW) / 2;
  TX := IX;
  if IconFile <> '' then
  begin
    FSurface.DrawImage(IconFile, Round(IX), Round((H - IH) / 2), IW, IH, 0);
    TX := IX + IW + 8;
  end;
  if CaptionText <> '' then
  begin
    TY := (H - 13.8 * 1.34) / 2 - 0.2;
    FSurface.Text(CaptionText, TX, TY, TxtW + 6, 13.8, FgC, Enabled, zaLeft, False);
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
  FRadius := 16;
  FFillColor := clDefault;
  FBorderColor := clDefault;
  FShowBorder := True;
  FGradient := False;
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

procedure TZCardPanel.SetGradient(AValue: Boolean);
begin
  if FGradient = AValue then Exit;
  FGradient := AValue;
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
  // Click is emitted by TControl.WMLButtonUp; keep this override only for
  // any control-specific release bookkeeping.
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

  TX := (W - 46) div 2;
  TY := 3;
  if FActive then
  begin
    if GZFTPalette.Light then
      FSurface.FillRoundRectGradient(TX, TY, 46, 42, 14,
        ZRGB($4F, $46, $E5), ZRGB($7C, $3A, $ED), False)
    else
      FSurface.FillRoundRectGradient(TX, TY, 46, 42, 14,
        ZRGB($63, $66, $F1), ZRGB($8B, $5C, $F6), False);
    FSurface.FillCircle(TX + 23, TY + 21, 25, ZRGB($4F, $46, $E5, 16));
    GlyphC := ZRGB($FF, $FF, $FF);
    CapC := LclColorToZ(GZFTPalette.Accent);
  end
  else
  begin
    if FHover then
      FSurface.FillRoundRect(TX, TY, 46, 42, 14, LclColorToZ(GZFTPalette.AccentSoft));
    GlyphC := LclColorToZ(GZFTPalette.TextSoft);
    CapC := LclColorToZ(GZFTPalette.Muted);
  end;

  IconFile := ZUiIconPath(FGlyph, FActive);
  if (IconFile = '') and (FGlyph <> '') then
    IconFile := ZUiIconPath(FGlyph, False);
  if IconFile <> '' then
  begin
    IW := 24;
    FSurface.DrawImage(IconFile, TX + (46 - IW) div 2, TY + (42 - IW) div 2, IW, IW, 0);
  end
  else
    FSurface.Text(FGlyph, TX, TY + 10, 46, 16, GlyphC, True, zaCenter, False);

  if Caption <> '' then
    FSurface.Text(Caption, 1, TY + 46, W - 2, 12, CapC, FActive, zaCenter, False);
  if Focused and Enabled then
    FSurface.StrokeRoundRect(TX + 1, TY + 1, 44, 40, 13,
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
  if FGradient then
    FSurface.FillRoundRectGradient(0.5, 0.5, W - 1, H - 1, FRadius,
      ZRGB($4F, $46, $E5), ZRGB($7C, $3A, $ED), False)
  else
    FSurface.FillRoundRect(0.5, 0.5, W - 1, H - 1, FRadius, FillC);
  if FShowBorder then
    FSurface.StrokeRoundRect(0.5, 0.5, W - 1, H - 1, FRadius, BorderC, 1);
  FSurface.Flush(Canvas);
end;

{ TZToggleSwitch }

constructor TZToggleSwitch.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FChecked := False;
  FHover := False;
  TabStop := True;
  DoubleBuffered := True;
  Cursor := crHandPoint;
  ControlStyle := ControlStyle + [csOpaque];
  Width := 180;
  Height := 26;
end;

destructor TZToggleSwitch.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZToggleSwitch.SetChecked(AValue: Boolean);
begin
  if FChecked = AValue then Exit;
  FChecked := AValue;
  Invalidate;
end;

procedure TZToggleSwitch.Toggle;
begin
  if not Enabled then Exit;
  FChecked := not FChecked;
  Invalidate;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TZToggleSwitch.CMMouseEnter(var Msg: TLMessage);
begin
  FHover := True;
  Invalidate;
end;

procedure TZToggleSwitch.CMMouseLeave(var Msg: TLMessage);
begin
  FHover := False;
  Invalidate;
end;

procedure TZToggleSwitch.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled and (X >= 0) and (Y >= 0) and (X < ClientWidth) and (Y < ClientHeight) then
  begin
    if CanFocus then SetFocus;
    Toggle;
  end;
end;

procedure TZToggleSwitch.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Enabled and ((Key = VK_SPACE) or (Key = VK_RETURN)) then
  begin
    Key := 0;
    Toggle;
  end;
end;

procedure TZToggleSwitch.Paint;
var
  W, H, TrackW, TrackH, TX, TY, KnobX: Integer;
  Track1, Track2, CapC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then Exit;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  FSurface.Clear(LclColorToZ(Color));
  TrackW := 38;
  TrackH := 20;
  TX := 1;
  TY := (H - TrackH) div 2;
  if FChecked and Enabled then
  begin
    Track1 := LclColorToZ(GZFTPalette.Accent);
    Track2 := ZRGB($7C, $3A, $ED);
    FSurface.FillRoundRectGradient(TX, TY, TrackW, TrackH, 10, Track1, Track2, False);
  end
  else if not Enabled then
    FSurface.FillRoundRect(TX, TY, TrackW, TrackH, 10, LclColorToZ(GZFTPalette.Border))
  else if FHover then
    FSurface.FillRoundRect(TX, TY, TrackW, TrackH, 10, LclColorToZ(GZFTPalette.BorderStrong))
  else
    FSurface.FillRoundRect(TX, TY, TrackW, TrackH, 10, ZRGB($C3, $CC, $DA));
  if FChecked then KnobX := TX + TrackW - 17 else KnobX := TX + 3;
  FSurface.FillCircle(KnobX + 8.5, TY + TrackH / 2 + 0.8, 8.2, ZRGB($0F, $17, $2A, 26));
  FSurface.FillCircle(KnobX + 8, TY + TrackH / 2, 7.5, ZRGB($FF, $FF, $FF));
  if Caption <> '' then
  begin
    if Enabled then CapC := LclColorToZ(GZFTPalette.TextSoft)
    else CapC := LclColorToZ(GZFTPalette.Muted);
    FSurface.Text(Caption, 48, (H - 14.5) / 2 - 0.5, W - 50, 14, CapC, False, zaLeft, True);
  end;
  if Focused and Enabled then
    FSurface.StrokeRoundRect(TX - 1, TY - 1, TrackW + 2, TrackH + 2, 11,
      ZAlpha(LclColorToZ(GZFTPalette.Accent), 130), 1.2);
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
  FSurface.FillRoundRectGradient(20, (H - 48) div 2, 48, 48, 14,
    ZRGB($4F, $46, $E5), ZRGB($7C, $3A, $ED), False);
  IconFile := ZUiIconPath(FGlyph, True);
  if IconFile <> '' then
    FSurface.DrawImage(IconFile, 34, (H - 20) div 2, 20, 20, 0)
  else
    FSurface.Text('Z', 20, (H - 48) div 2 + 15, 48, 17, ZRGB($FF, $FF, $FF), True, zaCenter, False);

  FSurface.Text(FTitle, 82, (H - 66) div 2, W - 270, 21.5, TitleC, True, zaLeft, True);
  FSurface.Text(FSubtitle, 82, (H - 66) div 2 + 32, W - 190, 13, SubC, False, zaLeft, True);

  if FBadge <> '' then
  begin
    BadgeW := Round(FSurface.TextWidth(FBadge, 10.5, True)) + 24;
    FSurface.FillRoundRect(W - BadgeW - 22, (H - 26) div 2, BadgeW, 26, 13, BadgeBg);
    FSurface.Text(FBadge, W - BadgeW - 22, (H - 26) div 2 + 6.5, BadgeW, 10.5, BadgeFg, True, zaCenter, False);
  end;
  FSurface.Flush(Canvas);
end;

initialization
  RegisterClasses([TZFlatButton, TZCardPanel, TZDialogHeader, TZRailButton, TZToggleSwitch]);
end.