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
// Both themes are strict: all surfaces, inputs, lists and buttons flip together.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Graphics, Controls, StdCtrls, ExtCtrls, ComCtrls;

type
  TZFTStudioPalette = record
    Light: Boolean;
    Bg, Surface, SurfaceAlt, Header, Border: TColor;
    Text, Muted, Accent, AccentSoft: TColor;
    AccentHover, AccentDown, AccentSoftHover, OnAccent: TColor;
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
    GZFTPalette.Bg := RGB(241, 246, 244);
    GZFTPalette.Surface := RGB(255, 255, 255);
    GZFTPalette.SurfaceAlt := RGB(232, 241, 238);
    GZFTPalette.Header := RGB(255, 255, 255);
    GZFTPalette.Border := RGB(211, 224, 220);
    GZFTPalette.Text := RGB(15, 38, 34);
    GZFTPalette.Muted := RGB(90, 116, 109);
    GZFTPalette.Accent := RGB(14, 159, 138);
    GZFTPalette.AccentHover := RGB(11, 132, 115);
    GZFTPalette.AccentDown := RGB(9, 107, 94);
    GZFTPalette.AccentSoft := RGB(217, 245, 239);
    GZFTPalette.AccentSoftHover := RGB(199, 238, 230);
    GZFTPalette.OnAccent := RGB(255, 255, 255);
    GZFTPalette.Success := RGB(21, 128, 61);
    GZFTPalette.Warning := RGB(180, 83, 9);
    GZFTPalette.Danger := RGB(185, 28, 28);
    GZFTPalette.InputBg := RGB(248, 251, 250);
    GZFTPalette.GridLine := RGB(227, 238, 235);
    GZFTPalette.StatusBg := RGB(233, 244, 240);
    GZFTPalette.StatusText := RGB(36, 68, 61);
  end
  else
  begin
    GZFTPalette.Bg := RGB(11, 19, 18);
    GZFTPalette.Surface := RGB(18, 29, 27);
    GZFTPalette.SurfaceAlt := RGB(14, 24, 22);
    GZFTPalette.Header := RGB(14, 24, 22);
    GZFTPalette.Border := RGB(34, 55, 51);
    GZFTPalette.Text := RGB(230, 244, 240);
    GZFTPalette.Muted := RGB(138, 168, 161);
    GZFTPalette.Accent := RGB(45, 212, 191);
    GZFTPalette.AccentHover := RGB(94, 234, 212);
    GZFTPalette.AccentDown := RGB(20, 184, 166);
    GZFTPalette.AccentSoft := RGB(17, 63, 58);
    GZFTPalette.AccentSoftHover := RGB(22, 78, 71);
    GZFTPalette.OnAccent := RGB(4, 33, 29);
    GZFTPalette.Success := RGB(74, 222, 128);
    GZFTPalette.Warning := RGB(251, 191, 36);
    GZFTPalette.Danger := RGB(248, 113, 113);
    GZFTPalette.InputBg := RGB(13, 23, 21);
    GZFTPalette.GridLine := RGB(29, 48, 44);
    GZFTPalette.StatusBg := RGB(12, 22, 20);
    GZFTPalette.StatusText := RGB(191, 216, 210);
  end;
end;

initialization
  SetZFTTheme(True);
end.
