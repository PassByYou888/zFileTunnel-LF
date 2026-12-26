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

// Light / dark palette for zFileTunnel-LF Studio. All visible controls are
// declared in zftstudio.main.lfm; this unit only holds colours and fonts.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Graphics, Controls, StdCtrls, ExtCtrls, ComCtrls, Grids, Forms;

type
  TZFTStudioPalette = record
    Light: Boolean;
    Bg, Surface, SurfaceAlt, Header, Border: TColor;
    Text, Muted, Accent, AccentSoft: TColor;
    AccentHover, AccentDown, AccentSoftHover, OnAccent: TColor;
    Success, Warning, Danger: TColor;
    InputBg, GridLine, StatusBg, StatusText: TColor;
    SelectionBg, RowAlt, ButtonBg, ButtonText: TColor;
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
    GZFTPalette.Bg := RGB(244, 248, 247);
    GZFTPalette.Surface := RGB(255, 255, 255);
    GZFTPalette.SurfaceAlt := RGB(238, 245, 243);
    GZFTPalette.Header := RGB(255, 255, 255);
    GZFTPalette.Border := RGB(214, 226, 222);
    GZFTPalette.Text := RGB(17, 40, 36);
    GZFTPalette.Muted := RGB(92, 116, 110);
    GZFTPalette.Accent := RGB(13, 148, 136);
    GZFTPalette.AccentHover := RGB(15, 118, 110);
    GZFTPalette.AccentDown := RGB(17, 94, 89);
    GZFTPalette.AccentSoft := RGB(221, 247, 242);
    GZFTPalette.AccentSoftHover := RGB(199, 236, 228);
    GZFTPalette.OnAccent := RGB(255, 255, 255);
    GZFTPalette.Success := RGB(21, 128, 61);
    GZFTPalette.Warning := RGB(180, 83, 9);
    GZFTPalette.Danger := RGB(185, 28, 28);
    GZFTPalette.InputBg := RGB(248, 252, 251);
    GZFTPalette.GridLine := RGB(226, 236, 233);
    GZFTPalette.StatusBg := RGB(238, 246, 243);
    GZFTPalette.StatusText := RGB(47, 74, 67);
    GZFTPalette.SelectionBg := RGB(209, 240, 233);
    GZFTPalette.RowAlt := RGB(248, 251, 250);
    GZFTPalette.ButtonBg := RGB(237, 246, 243);
    GZFTPalette.ButtonText := RGB(22, 52, 46);
  end
  else
  begin
    GZFTPalette.Bg := RGB(9, 17, 16);
    GZFTPalette.Surface := RGB(16, 27, 25);
    GZFTPalette.SurfaceAlt := RGB(21, 35, 32);
    GZFTPalette.Header := RGB(13, 23, 21);
    GZFTPalette.Border := RGB(35, 57, 52);
    GZFTPalette.Text := RGB(232, 244, 240);
    GZFTPalette.Muted := RGB(141, 169, 162);
    GZFTPalette.Accent := RGB(45, 212, 191);
    GZFTPalette.AccentHover := RGB(94, 234, 212);
    GZFTPalette.AccentDown := RGB(20, 184, 166);
    GZFTPalette.AccentSoft := RGB(17, 63, 58);
    GZFTPalette.AccentSoftHover := RGB(23, 82, 75);
    GZFTPalette.OnAccent := RGB(4, 33, 29);
    GZFTPalette.Success := RGB(74, 222, 128);
    GZFTPalette.Warning := RGB(251, 191, 36);
    GZFTPalette.Danger := RGB(248, 113, 113);
    GZFTPalette.InputBg := RGB(11, 21, 19);
    GZFTPalette.GridLine := RGB(33, 52, 48);
    GZFTPalette.StatusBg := RGB(10, 20, 18);
    GZFTPalette.StatusText := RGB(191, 216, 210);
    GZFTPalette.SelectionBg := RGB(22, 79, 72);
    GZFTPalette.RowAlt := RGB(13, 24, 22);
    GZFTPalette.ButtonBg := RGB(21, 37, 34);
    GZFTPalette.ButtonText := RGB(224, 240, 235);
  end;
end;

initialization
  SetZFTTheme(True);
end.