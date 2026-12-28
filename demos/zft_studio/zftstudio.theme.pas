unit ZFTStudio.Theme;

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

// Semantic theme tokens, asset lookup and common UI helpers for the
// zFileTunnel-LF LCL studio. Colours are semantic token values, not inversions.

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Controls, StdCtrls, ExtCtrls, ComCtrls, Grids,
  Forms, Buttons, LCLType;

type
  TZFTStudioPalette = record
    Light: Boolean;
    Bg, Surface, SurfaceAlt, Header, Border, BorderStrong: TColor;
    Text, TextSoft, Muted, Accent, AccentHover, AccentDown: TColor;
    AccentSoft, AccentSoftHover, OnAccent: TColor;
    Success, Warning, Danger, SuccessSoft, DangerSoft: TColor;
    InputBg, GridLine, StatusBg, StatusText: TColor;
    SelectionBg, RowAlt, ButtonBg, ButtonHover, ButtonText: TColor;
    ToolbarBg, QueueBg, DropBg: TColor;
  end;

var
  GZFTPalette: TZFTStudioPalette;

function RGB(r, g, b: Byte): TColor; inline;
function FormatSize(AValue: Int64): string;
function PickUIFont: string;
function PickMonoFont: string;
function FindAssetDir: string;
function FindAssetFile(const AName: string): string;
procedure SetZFTTheme(ALight: Boolean);
function LoadGlyphGlyphSize(const AName: string; Light, White: Boolean; ASize: Integer): string;
procedure LoadPngGlyph(Btn: TSpeedButton; const AName: string; Light: Boolean;
  ASize: Integer = 16; White: Boolean = False);
procedure LoadPngToImage(Img: TImage; const AFileName: string);
function TryLoadAppIcon: Boolean;

implementation

function RGB(r, g, b: Byte): TColor;
begin
  Result := TColor((Cardinal(r)) or (Cardinal(g) shl 8) or (Cardinal(b) shl 16));
end;

function FormatSize(AValue: Int64): string;
begin
  if AValue >= 1024 * 1024 * 1024 then
    Result := Format('%.2f GiB', [AValue / (1024.0 * 1024.0 * 1024.0)])
  else if AValue >= 1024 * 1024 then
    Result := Format('%.2f MiB', [AValue / (1024.0 * 1024.0)])
  else if AValue >= 1024 then
    Result := Format('%.1f KiB', [AValue / 1024.0])
  else
    Result := IntToStr(AValue) + ' B';
end;

procedure SetZFTTheme(ALight: Boolean);
begin
  GZFTPalette.Light := ALight;
  if ALight then
  begin
    { Flux Workbench light tokens (shared with Z-Studio 2.15 / Z-AgentChat / ZSearch Studio). }
    GZFTPalette.Bg := RGB(242, 245, 251);
    GZFTPalette.Surface := RGB(255, 255, 255);
    GZFTPalette.SurfaceAlt := RGB(245, 247, 252);
    GZFTPalette.Header := RGB(255, 255, 255);
    GZFTPalette.ToolbarBg := RGB(255, 255, 255);
    GZFTPalette.QueueBg := RGB(245, 247, 252);
    GZFTPalette.Border := RGB(223, 229, 240);
    GZFTPalette.BorderStrong := RGB(188, 198, 214);
    GZFTPalette.Text := RGB(15, 23, 42);
    GZFTPalette.TextSoft := RGB(55, 65, 81);
    GZFTPalette.Muted := RGB(100, 116, 139);
    GZFTPalette.Accent := RGB(79, 70, 229);
    GZFTPalette.AccentHover := RGB(67, 56, 202);
    GZFTPalette.AccentDown := RGB(55, 48, 163);
    GZFTPalette.AccentSoft := RGB(238, 242, 255);
    GZFTPalette.AccentSoftHover := RGB(224, 231, 255);
    GZFTPalette.OnAccent := RGB(255, 255, 255);
    GZFTPalette.Success := RGB(22, 163, 74);
    GZFTPalette.SuccessSoft := RGB(220, 252, 231);
    GZFTPalette.Warning := RGB(180, 83, 9);
    GZFTPalette.Danger := RGB(190, 18, 60);
    GZFTPalette.DangerSoft := RGB(255, 228, 233);
    GZFTPalette.InputBg := RGB(255, 255, 255);
    GZFTPalette.GridLine := RGB(232, 237, 245);
    GZFTPalette.StatusBg := RGB(255, 255, 255);
    GZFTPalette.StatusText := RGB(55, 65, 81);
    GZFTPalette.SelectionBg := RGB(232, 237, 255);
    GZFTPalette.RowAlt := RGB(248, 250, 253);
    GZFTPalette.ButtonBg := RGB(255, 255, 255);
    GZFTPalette.ButtonHover := RGB(245, 247, 252);
    GZFTPalette.ButtonText := RGB(15, 23, 42);
    GZFTPalette.DropBg := RGB(224, 231, 255);
  end
  else
  begin
    { Flux Workbench dark tokens: midnight blue surfaces + indigo accent. }
    GZFTPalette.Bg := RGB(11, 17, 32);
    GZFTPalette.Surface := RGB(17, 26, 46);
    GZFTPalette.SurfaceAlt := RGB(23, 35, 60);
    GZFTPalette.Header := RGB(14, 23, 42);
    GZFTPalette.ToolbarBg := RGB(14, 23, 42);
    GZFTPalette.QueueBg := RGB(14, 23, 42);
    GZFTPalette.Border := RGB(42, 58, 85);
    GZFTPalette.BorderStrong := RGB(71, 85, 105);
    GZFTPalette.Text := RGB(230, 238, 249);
    GZFTPalette.TextSoft := RGB(203, 213, 225);
    GZFTPalette.Muted := RGB(148, 163, 184);
    GZFTPalette.Accent := RGB(129, 140, 248);
    GZFTPalette.AccentHover := RGB(165, 180, 252);
    GZFTPalette.AccentDown := RGB(99, 102, 241);
    GZFTPalette.AccentSoft := RGB(30, 42, 79);
    GZFTPalette.AccentSoftHover := RGB(37, 52, 96);
    GZFTPalette.OnAccent := RGB(11, 17, 32);
    GZFTPalette.Success := RGB(52, 211, 153);
    GZFTPalette.SuccessSoft := RGB(18, 58, 51);
    GZFTPalette.Warning := RGB(251, 191, 36);
    GZFTPalette.Danger := RGB(251, 113, 133);
    GZFTPalette.DangerSoft := RGB(62, 26, 39);
    GZFTPalette.InputBg := RGB(14, 23, 42);
    GZFTPalette.GridLine := RGB(31, 44, 69);
    GZFTPalette.StatusBg := RGB(14, 23, 42);
    GZFTPalette.StatusText := RGB(203, 213, 225);
    GZFTPalette.SelectionBg := RGB(30, 44, 86);
    GZFTPalette.RowAlt := RGB(21, 30, 51);
    GZFTPalette.ButtonBg := RGB(17, 26, 46);
    GZFTPalette.ButtonHover := RGB(23, 35, 60);
    GZFTPalette.ButtonText := RGB(230, 238, 249);
    GZFTPalette.DropBg := RGB(30, 42, 79);
  end;
end;

function PickUIFont: string;
var
  I: Integer;
  Candidates: array[0..6] of string;
  Found: Boolean;
begin
  {$IFDEF MSWINDOWS}
  Candidates[0] := 'Microsoft YaHei UI';
  Candidates[1] := 'Segoe UI';
  Candidates[2] := 'Microsoft YaHei';
  {$ELSE}
  Candidates[0] := 'Noto Sans CJK SC';
  Candidates[1] := 'Source Han Sans SC';
  Candidates[2] := 'WenQuanYi Micro Hei';
  {$ENDIF}
  Candidates[3] := 'DejaVu Sans';
  Candidates[4] := 'Cantarell';
  Candidates[5] := 'Arial';
  Candidates[6] := 'sans-serif';
  for I := 0 to High(Candidates) do
  begin
    Found := False;
    try
      Found := Screen.Fonts.IndexOf(Candidates[I]) >= 0;
    except
      Found := False;
    end;
    if Found then Exit(Candidates[I]);
  end;
  Result := Candidates[0];
end;

function PickMonoFont: string;
var
  I: Integer;
  Candidates: array[0..6] of string;
begin
  {$IFDEF MSWINDOWS}
  Candidates[0] := 'Cascadia Mono';
  Candidates[1] := 'Consolas';
  {$ELSE}
  Candidates[0] := 'JetBrains Mono';
  Candidates[1] := 'DejaVu Sans Mono';
  {$ENDIF}
  Candidates[2] := 'Liberation Mono';
  Candidates[3] := 'Noto Sans Mono';
  Candidates[4] := 'Courier New';
  Candidates[5] := 'monospace';
  Candidates[6] := 'Courier';
  for I := 0 to High(Candidates) do
    if Screen.Fonts.IndexOf(Candidates[I]) >= 0 then Exit(Candidates[I]);
  Result := Candidates[0];
end;

function FindAssetDir: string;
var
  Base: string;
  Candidates: array[0..4] of string;
  I: Integer;
begin
  Base := ExtractFileDir(ExpandFileName(ParamStr(0)));
  Candidates[0] := IncludeTrailingPathDelimiter(Base) + 'assets';
  Candidates[1] := IncludeTrailingPathDelimiter(ExtractFileDir(Base)) + 'assets';
  Candidates[2] := IncludeTrailingPathDelimiter(ExtractFileDir(ExtractFileDir(Base))) + 'assets';
  Candidates[3] := IncludeTrailingPathDelimiter(GetCurrentDir) + 'assets';
  Candidates[4] := IncludeTrailingPathDelimiter(ExtractFileDir(GetCurrentDir)) + 'assets';
  for I := 0 to High(Candidates) do
    if FileExists(IncludeTrailingPathDelimiter(Candidates[I]) + 'zft.ico') then
      Exit(ExcludeTrailingPathDelimiter(Candidates[I]));
  Result := Candidates[0];
end;

function FindAssetFile(const AName: string): string;
begin
  Result := IncludeTrailingPathDelimiter(FindAssetDir) + AName;
  if FileExists(Result) then Exit;
  Result := '';
end;

function LoadGlyphGlyphSize(const AName: string; Light, White: Boolean; ASize: Integer): string;
var
  Variant: string;
begin
  if White then Variant := 'white'
  else if Light then Variant := 'light'
  else Variant := 'dark';
  Result := IncludeTrailingPathDelimiter(FindAssetDir) + 'icons' + PathDelim +
    'ic_' + AName + '_' + IntToStr(ASize) + '_' + Variant + '.png';
end;

procedure LoadPngGlyph(Btn: TSpeedButton; const AName: string; Light: Boolean;
  ASize: Integer; White: Boolean);
var
  Path: string;
  Png: TPortableNetworkGraphic;
begin
  if (Btn = nil) or (AName = '') then Exit;
  Path := LoadGlyphGlyphSize(AName, Light, White, ASize);
  if not FileExists(Path) then Exit;
  Png := TPortableNetworkGraphic.Create;
  try
    try
      Png.LoadFromFile(Path);
      Btn.Glyph.Assign(Png);
      Btn.NumGlyphs := 1;
      Btn.ShowHint := True;
    except
      // Missing glyph must never take the application down.
    end;
  finally
    Png.Free;
  end;
end;

procedure LoadPngToImage(Img: TImage; const AFileName: string);
var
  Path: string;
begin
  if Img = nil then Exit;
  Path := FindAssetFile(AFileName);
  if Path = '' then Exit;
  try
    Img.Picture.LoadFromFile(Path);
    Img.Stretch := True;
    Img.Proportional := True;
    Img.Center := True;
    Img.Transparent := True;
  except
    // keep placeholder empty
  end;
end;

function TryLoadAppIcon: Boolean;
var
  Path: string;
  Png: TPortableNetworkGraphic;
begin
  Result := False;
  Path := FindAssetFile('zft_icon_64.png');
  try
    if Path <> '' then
    begin
      Png := TPortableNetworkGraphic.Create;
      try
        Png.LoadFromFile(Path);
        Application.Icon.Assign(Png);
        Result := True;
      finally
        Png.Free;
      end;
    end;
  except
    Result := False;
  end;
end;

initialization
  SetZFTTheme(True);
end.