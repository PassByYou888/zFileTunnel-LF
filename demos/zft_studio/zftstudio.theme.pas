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

// Light / dark palette for the zFileTunnel LCL studio form. Every visible
// control is declared in zftstudio.main.lfm; this unit only assigns colors
// and fonts. Accent color is teal/emerald to distinguish the demo from zShell.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Graphics, Controls, StdCtrls, ExtCtrls, ComCtrls;

type
  TZFTStudioPalette = record
    Light: Boolean;
    Bg, Surface, SurfaceAlt, Header, Border: TColor;
    Text, Muted, Accent, AccentSoft: TColor;
    Success, Warning, Danger: TColor;
    InputBg, GridLine, StatusBg, StatusText: TColor;
  end;

var
  GZFTPalette: TZFTStudioPalette;

function RGB(r, g, b: Byte): TColor; inline;
procedure SetZFTTheme(ALight: Boolean);

implementation

function RGB(r, g, b: Byte): TColor;
begin
  Result := TColor((Cardinal(r)) or (Cardinal(g) shl 8) or (Cardinal(b) shl 16));
end;

procedure SetZFTTheme(ALight: Boolean);
begin
  GZFTPalette.Light := ALight;
  if ALight then
  begin
    GZFTPalette.Bg := RGB(240, 246, 244);
    GZFTPalette.Surface := RGB(255, 255, 255);
    GZFTPalette.SurfaceAlt := RGB(233, 243, 239);
    GZFTPalette.Header := RGB(255, 255, 255);
    GZFTPalette.Border := RGB(203, 219, 213);
    GZFTPalette.Text := RGB(20, 38, 34);
    GZFTPalette.Muted := RGB(78, 104, 98);
    GZFTPalette.Accent := RGB(13, 148, 136);
    GZFTPalette.AccentSoft := RGB(204, 251, 241);
    GZFTPalette.Success := RGB(21, 128, 61);
    GZFTPalette.Warning := RGB(180, 83, 9);
    GZFTPalette.Danger := RGB(185, 28, 28);
    GZFTPalette.InputBg := RGB(252, 255, 254);
    GZFTPalette.GridLine := RGB(220, 234, 229);
    GZFTPalette.StatusBg := RGB(236, 247, 243);
    GZFTPalette.StatusText := RGB(35, 68, 60);
  end
  else
  begin
    GZFTPalette.Bg := RGB(14, 22, 21);
    GZFTPalette.Surface := RGB(23, 34, 32);
    GZFTPalette.SurfaceAlt := RGB(18, 28, 26);
    GZFTPalette.Header := RGB(18, 29, 27);
    GZFTPalette.Border := RGB(47, 68, 63);
    GZFTPalette.Text := RGB(236, 246, 243);
    GZFTPalette.Muted := RGB(148, 172, 166);
    GZFTPalette.Accent := RGB(45, 212, 191);
    GZFTPalette.AccentSoft := RGB(17, 94, 89);
    GZFTPalette.Success := RGB(74, 222, 128);
    GZFTPalette.Warning := RGB(251, 191, 36);
    GZFTPalette.Danger := RGB(248, 113, 113);
    GZFTPalette.InputBg := RGB(13, 21, 20);
    GZFTPalette.GridLine := RGB(37, 55, 51);
    GZFTPalette.StatusBg := RGB(12, 20, 19);
    GZFTPalette.StatusText := RGB(187, 213, 206);
  end;
end;

initialization
  SetZFTTheme(True);
end.