unit ZFTStudio.Controls;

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

// Small LCL custom controls for the zFileTunnel studio:
//   TZCard        rounded surface card with an optional 1px border
//   TZFlatButton  rounded flat button with hover / pressed / disabled states
//   TZProgressBar rounded progress track
// All controls are placed in zftstudio.main.lfm; this unit only paints them.

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, StdCtrls, LCLType;

type
  TZCard = class(TPanel)
  private
    FRadius: Integer;
    FBorderColor: TColor;
    procedure SetRadius(AValue: Integer);
    procedure SetBorderColor(AValue: TColor);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Radius: Integer read FRadius write SetRadius default 0;
    property BorderColor: TColor read FBorderColor write SetBorderColor default clNone;
  end;

  TZFlatButton = class(TPanel)
  private
    FFillColor, FHoverColor, FDownColor, FBorderColor: TColor;
    FTextColor, FDisabledFill, FDisabledText: TColor;
    FCornerRadius: Integer;
    FHover, FDown: Boolean;
    procedure SetFillColor(AValue: TColor);
    procedure SetHoverColor(AValue: TColor);
    procedure SetDownColor(AValue: TColor);
    procedure SetBorderColor(AValue: TColor);
    procedure SetTextColor(AValue: TColor);
    procedure SetDisabledFill(AValue: TColor);
    procedure SetDisabledText(AValue: TColor);
    procedure SetCornerRadius(AValue: Integer);
  protected
    procedure Paint; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property FillColor: TColor read FFillColor write SetFillColor default clBtnFace;
    property HoverColor: TColor read FHoverColor write SetHoverColor default clBtnFace;
    property DownColor: TColor read FDownColor write SetDownColor default clBtnFace;
    property BorderColor: TColor read FBorderColor write SetBorderColor default clNone;
    property TextColor: TColor read FTextColor write SetTextColor default clWindowText;
    property DisabledFill: TColor read FDisabledFill write SetDisabledFill default clBtnFace;
    property DisabledText: TColor read FDisabledText write SetDisabledText default clGrayText;
    property CornerRadius: Integer read FCornerRadius write SetCornerRadius default 10;
  end;

  TZProgressBar = class(TPanel)
  private
    FPosition, FMax, FCornerRadius: Integer;
    FFillColor, FBorderColor: TColor;
    procedure SetPosition(AValue: Integer);
    procedure SetMax(AValue: Integer);
    procedure SetCornerRadius(AValue: Integer);
    procedure SetFillColor(AValue: TColor);
    procedure SetBorderColor(AValue: TColor);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Position: Integer read FPosition write SetPosition default 0;
    property Max: Integer read FMax write SetMax default 100;
    property CornerRadius: Integer read FCornerRadius write SetCornerRadius default 8;
    property FillColor: TColor read FFillColor write SetFillColor default clHighlight;
    property BorderColor: TColor read FBorderColor write SetBorderColor default clNone;
  end;

implementation

{ helpers }

procedure FillParentBackground(AControl: TControl; ACanvas: TCanvas);
begin
  if AControl.Parent <> nil then
    ACanvas.Brush.Color := AControl.Parent.Color
  else
    ACanvas.Brush.Color := AControl.Color;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Pen.Style := psClear;
  ACanvas.FillRect(Rect(0, 0, AControl.Width, AControl.Height));
end;

{ TZCard }

constructor TZCard.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ParentBackground := False;
  FRadius := 0;
  FBorderColor := clNone;
end;

procedure TZCard.SetRadius(AValue: Integer);
begin
  if FRadius = AValue then Exit;
  FRadius := AValue;
  Invalidate;
end;

procedure TZCard.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TZCard.Paint;
var
  R: TRect;
begin
  FillParentBackground(Self, Canvas);
  R := Rect(0, 0, Width, Height);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.Pen.Style := psClear;
  if FRadius > 0 then
    Canvas.RoundRect(R, FRadius * 2, FRadius * 2)
  else
    Canvas.FillRect(R);
  if FBorderColor <> clNone then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := FBorderColor;
    Canvas.Pen.Width := 1;
    if FRadius > 0 then
      Canvas.RoundRect(0, 0, Width - 1, Height - 1, FRadius * 2, FRadius * 2)
    else
      Canvas.Rectangle(0, 0, Width, Height);
  end;
end;

{ TZFlatButton }

constructor TZFlatButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ParentBackground := False;
  Cursor := crHandPoint;
  FFillColor := clBtnFace;
  FHoverColor := clBtnFace;
  FDownColor := clBtnFace;
  FBorderColor := clNone;
  FTextColor := clWindowText;
  FDisabledFill := clBtnFace;
  FDisabledText := clGrayText;
  FCornerRadius := 10;
  FHover := False;
  FDown := False;
end;

procedure TZFlatButton.SetFillColor(AValue: TColor);
begin
  if FFillColor = AValue then Exit;
  FFillColor := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetHoverColor(AValue: TColor);
begin
  if FHoverColor = AValue then Exit;
  FHoverColor := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetDownColor(AValue: TColor);
begin
  if FDownColor = AValue then Exit;
  FDownColor := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetTextColor(AValue: TColor);
begin
  if FTextColor = AValue then Exit;
  FTextColor := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetDisabledFill(AValue: TColor);
begin
  if FDisabledFill = AValue then Exit;
  FDisabledFill := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetDisabledText(AValue: TColor);
begin
  if FDisabledText = AValue then Exit;
  FDisabledText := AValue;
  Invalidate;
end;

procedure TZFlatButton.SetCornerRadius(AValue: Integer);
begin
  if FCornerRadius = AValue then Exit;
  FCornerRadius := AValue;
  Invalidate;
end;

procedure TZFlatButton.Paint;
var
  R: TRect;
  Fill, Txt: TColor;
  TX, TY: Integer;
begin
  FillParentBackground(Self, Canvas);
  R := Rect(0, 0, Width, Height);
  if not Enabled then
  begin
    Fill := FDisabledFill;
    Txt := FDisabledText;
  end
  else if FDown then
  begin
    Fill := FDownColor;
    Txt := FTextColor;
  end
  else if FHover then
  begin
    Fill := FHoverColor;
    Txt := FTextColor;
  end
  else
  begin
    Fill := FFillColor;
    Txt := FTextColor;
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Fill;
  Canvas.Pen.Style := psClear;
  if FCornerRadius > 0 then
    Canvas.RoundRect(R, FCornerRadius * 2, FCornerRadius * 2)
  else
    Canvas.FillRect(R);
  if FBorderColor <> clNone then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := FBorderColor;
    Canvas.Pen.Width := 1;
    Canvas.RoundRect(0, 0, Width - 1, Height - 1, FCornerRadius * 2, FCornerRadius * 2);
  end;
  if Caption <> '' then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Assign(Font);
    Canvas.Font.Color := Txt;
    TX := (Width - Canvas.TextWidth(Caption)) div 2;
    TY := (Height - Canvas.TextHeight(Caption)) div 2;
    Canvas.TextRect(Rect(0, 0, Width, Height), TX, TY, Caption);
  end;
end;

procedure TZFlatButton.MouseEnter;
begin
  inherited MouseEnter;
  FHover := True;
  Invalidate;
end;

procedure TZFlatButton.MouseLeave;
begin
  inherited MouseLeave;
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
  if FDown then
  begin
    FDown := False;
    Invalidate;
  end;
end;

{ TZProgressBar }

constructor TZProgressBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ParentBackground := False;
  FPosition := 0;
  FMax := 100;
  FCornerRadius := 8;
  FFillColor := clHighlight;
  FBorderColor := clNone;
end;

procedure TZProgressBar.SetPosition(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  if AValue > FMax then AValue := FMax;
  if FPosition = AValue then Exit;
  FPosition := AValue;
  Invalidate;
end;

procedure TZProgressBar.SetMax(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  if FMax = AValue then Exit;
  FMax := AValue;
  if FPosition > FMax then FPosition := FMax;
  Invalidate;
end;

procedure TZProgressBar.SetCornerRadius(AValue: Integer);
begin
  if FCornerRadius = AValue then Exit;
  FCornerRadius := AValue;
  Invalidate;
end;

procedure TZProgressBar.SetFillColor(AValue: TColor);
begin
  if FFillColor = AValue then Exit;
  FFillColor := AValue;
  Invalidate;
end;

procedure TZProgressBar.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TZProgressBar.Paint;
var
  R, FR: TRect;
  FillW, R2: Integer;
begin
  FillParentBackground(Self, Canvas);
  R := Rect(0, 0, Width, Height);
  R2 := FCornerRadius * 2;
  if R2 > Height then R2 := Height;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.Pen.Style := psClear;
  Canvas.RoundRect(R, R2, R2);
  if FBorderColor <> clNone then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := FBorderColor;
    Canvas.Pen.Width := 1;
    Canvas.RoundRect(0, 0, Width - 1, Height - 1, R2, R2);
  end;
  if (FMax > 0) and (FPosition > 0) then
  begin
    FillW := (Width * FPosition) div FMax;
    if FillW < 2 then FillW := 2;
    if FillW > Width then FillW := Width;
    FR := Rect(0, 0, FillW, Height);
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := FFillColor;
    Canvas.Pen.Style := psClear;
    Canvas.RoundRect(FR, R2, R2);
  end;
end;

initialization
  RegisterClass(TZCard);
  RegisterClass(TZFlatButton);
  RegisterClass(TZProgressBar);
end.