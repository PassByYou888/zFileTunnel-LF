unit ZFTStudio.Modal;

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

// Flux Workbench modal dialogs for zft_studio: prompt, confirm and message.
// Replaces native InputBox / MessageDlg dialogs with the same Z-Studio 2.15
// visual language as login and main windows (dialog header + card + pill buttons).

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  LCLType, ZFTStudio.Theme, ZFTStudioUiKit;

type
  TZFModalMode = (zmmMessage, zmmConfirm, zmmPrompt);

  TFormZFModal = class(TForm)
    Header: TZDialogHeader;
    CardBody: TZCardPanel;
    LblMessage: TLabel;
    PnlInput: TZCardPanel;
    EdtInput: TEdit;
    LblError: TLabel;
    PnlDivider: TPanel;
    BtnCancel: TZFlatButton;
    BtnOk: TZFlatButton;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure EdtInputChange(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure BtnOkClick(Sender: TObject);
  private
    FMode: TZFModalMode;
    FLight: Boolean;
    FValue: string;
    FOkCaption: string;
    FOkKind: TZButtonKind;
    FPromptDefault: string;
    procedure SetLightTheme(ALight: Boolean);
    procedure LayoutDialog;
    function MeasureTextHeight(const AText: string; AWidth: Integer): Integer;
    procedure SetError(const AMsg: string);
  public
    procedure ConfigureMessage(const ATitle, AMessage: string; ALight: Boolean);
    procedure ConfigureConfirm(const ATitle, AMessage, AOkCaption: string;
      ALight, ADanger: Boolean);
    procedure ConfigurePrompt(const ATitle, APrompt, ADefault, AOkCaption: string;
      ALight: Boolean);
    property Value: string read FValue;
  end;

function ShowZFMessage(const ATitle, AMessage: string; ALight: Boolean): Boolean;
function ShowZFConfirm(const ATitle, AMessage, AOkCaption: string;
  ALight, ADanger: Boolean): Boolean;
function ShowZFPrompt(const ATitle, APrompt, ADefault, AOkCaption: string;
  ALight: Boolean; out AValue: string): Boolean;

implementation

{$R *.lfm}

function ShowZFMessage(const ATitle, AMessage: string; ALight: Boolean): Boolean;
var
  F: TFormZFModal;
begin
  F := TFormZFModal.Create(nil);
  try
    F.ConfigureMessage(ATitle, AMessage, ALight);
    Result := F.ShowModal = mrOK;
  finally
    F.Free;
  end;
end;

function ShowZFConfirm(const ATitle, AMessage, AOkCaption: string;
  ALight, ADanger: Boolean): Boolean;
var
  F: TFormZFModal;
begin
  F := TFormZFModal.Create(nil);
  try
    F.ConfigureConfirm(ATitle, AMessage, AOkCaption, ALight, ADanger);
    Result := F.ShowModal = mrOK;
  finally
    F.Free;
  end;
end;

function ShowZFPrompt(const ATitle, APrompt, ADefault, AOkCaption: string;
  ALight: Boolean; out AValue: string): Boolean;
var
  F: TFormZFModal;
begin
  AValue := '';
  F := TFormZFModal.Create(nil);
  try
    F.ConfigurePrompt(ATitle, APrompt, ADefault, AOkCaption, ALight);
    Result := F.ShowModal = mrOK;
    if Result then
      AValue := F.Value;
  finally
    F.Free;
  end;
end;

procedure TFormZFModal.FormCreate(Sender: TObject);
begin
  FMode := zmmMessage;
  FLight := True;
  FValue := '';
  FOkCaption := '确定';
  FOkKind := zbkPrimary;
  FPromptDefault := '';
end;

procedure TFormZFModal.SetLightTheme(ALight: Boolean);
var
  InputBgC: TColor;
begin
  FLight := ALight;
  SetZFTTheme(ALight);
  Self.Color := GZFTPalette.Bg;
  CardBody.Color := GZFTPalette.Bg;
  PnlDivider.Color := GZFTPalette.Border;
  InputBgC := GZFTPalette.SurfaceAlt;
  PnlInput.FillColor := InputBgC;
  PnlInput.Color := GZFTPalette.Surface;
  PnlInput.ShowBorder := True;
  EdtInput.Color := InputBgC;
  EdtInput.Font.Color := GZFTPalette.Text;
  LblMessage.Transparent := True;
  LblMessage.Font.Color := GZFTPalette.Text;
  LblError.Transparent := True;
  LblError.Font.Color := GZFTPalette.Danger;
  PnlInput.Invalidate;
  if HandleAllocated then
    ZInvalidateTree(Self)
  else
    Invalidate;
end;

procedure TFormZFModal.ConfigureMessage(const ATitle, AMessage: string;
  ALight: Boolean);
begin
  FMode := zmmMessage;
  FOkCaption := '知道了';
  FOkKind := zbkSubtle;
  Caption := ATitle;
  Header.Title := ATitle;
  Header.Subtitle := 'zFileTunnel-LF · 加密文件隧道';
  Header.Glyph := 'check';
  LblMessage.Caption := AMessage;
  PnlInput.Visible := False;
  LblError.Visible := False;
  BtnCancel.Visible := False;
  BtnOk.Caption := FOkCaption;
  BtnOk.Kind := FOkKind;
  BtnOk.Glyph := '';
  SetLightTheme(ALight);
end;

procedure TFormZFModal.ConfigureConfirm(const ATitle, AMessage, AOkCaption: string;
  ALight, ADanger: Boolean);
begin
  FMode := zmmConfirm;
  FOkCaption := AOkCaption;
  if Trim(FOkCaption) = '' then
    FOkCaption := '确定';
  if ADanger then FOkKind := zbkDanger else FOkKind := zbkPrimary;
  Caption := ATitle;
  Header.Title := ATitle;
  Header.Subtitle := 'zFileTunnel-LF · 请确认操作';
  Header.Glyph := 'check';
  LblMessage.Caption := AMessage;
  PnlInput.Visible := False;
  LblError.Visible := False;
  BtnCancel.Visible := True;
  BtnOk.Caption := FOkCaption;
  BtnOk.Kind := FOkKind;
  BtnOk.Glyph := '';
  SetLightTheme(ALight);
end;

procedure TFormZFModal.ConfigurePrompt(const ATitle, APrompt, ADefault,
  AOkCaption: string; ALight: Boolean);
begin
  FMode := zmmPrompt;
  FOkCaption := AOkCaption;
  if Trim(FOkCaption) = '' then
    FOkCaption := '确定';
  FOkKind := zbkPrimary;
  FPromptDefault := ADefault;
  Caption := ATitle;
  Header.Title := ATitle;
  Header.Subtitle := 'zFileTunnel-LF · 请输入后继续';
  Header.Glyph := 'folder';
  LblMessage.Caption := APrompt;
  PnlInput.Visible := True;
  EdtInput.Text := ADefault;
  LblError.Visible := False;
  LblError.Caption := '';
  BtnCancel.Visible := True;
  BtnOk.Caption := FOkCaption;
  BtnOk.Kind := FOkKind;
  BtnOk.Glyph := '';
  SetLightTheme(ALight);
end;

function TFormZFModal.MeasureTextHeight(const AText: string;
  AWidth: Integer): Integer;
var
  W: WideString;
  Para, Cur, Ch, Test: string;
  I, Lines, LineH: Integer;
  P: Integer;
  S: string;
begin
  LineH := Abs(LblMessage.Font.Height) + 7;
  if LineH < 20 then LineH := 20;
  Lines := 0;
  S := AText;
  S := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  S := StringReplace(S, #13, #10, [rfReplaceAll]);
  repeat
    P := Pos(#10, S);
    if P > 0 then
    begin
      Para := Copy(S, 1, P - 1);
      Delete(S, 1, P);
    end
    else
    begin
      Para := S;
      S := '';
    end;
    if Para = '' then
      Inc(Lines)
    else
    begin
      W := UTF8Decode(Para);
      Cur := '';
      for I := 1 to Length(W) do
      begin
        Ch := UTF8Encode(Copy(W, I, 1));
        Test := Cur + Ch;
        if (Cur <> '') and (LblMessage.Canvas.TextWidth(Test) > AWidth) then
        begin
          Inc(Lines);
          Cur := Ch;
        end
        else
          Cur := Test;
      end;
      if Cur <> '' then
        Inc(Lines);
    end;
  until S = '';
  Result := Lines * LineH + 4;
end;

procedure TFormZFModal.LayoutDialog;
var
  MsgTop, MsgW, ErrH, Y, BodyH: Integer;
  MsgH: Integer;
begin
  MsgTop := 18;
  MsgW := CardBody.Width - 40;
  LblMessage.Left := 20;
  LblMessage.Top := MsgTop;
  LblMessage.Width := MsgW;
  MsgH := MeasureTextHeight(LblMessage.Caption, MsgW);
  if MsgH < 24 then MsgH := 24;
  LblMessage.Height := MsgH;
  Y := MsgTop + MsgH;

  if PnlInput.Visible then
  begin
    Inc(Y, 10);
    PnlInput.Left := 20;
    PnlInput.Top := Y;
    PnlInput.Width := MsgW;
    Inc(Y, PnlInput.Height);
  end;

  ErrH := 0;
  if LblError.Visible then
  begin
    Inc(Y, 8);
    LblError.Left := 20;
    LblError.Top := Y;
    LblError.Width := MsgW;
    ErrH := MeasureTextHeight(LblError.Caption, MsgW);
    if ErrH < 18 then ErrH := 18;
    LblError.Height := ErrH;
    Inc(Y, ErrH);
  end;

  Inc(Y, 14);
  PnlDivider.Left := 20;
  PnlDivider.Top := Y;
  PnlDivider.Width := MsgW;
  PnlDivider.Height := 1;
  Inc(Y, 14);

  BtnOk.Height := 40;
  BtnCancel.Height := 40;
  BtnOk.Top := Y;
  BtnCancel.Top := Y;
  BtnOk.Left := CardBody.Width - 20 - BtnOk.Width;
  if BtnCancel.Visible then
    BtnCancel.Left := BtnOk.Left - 12 - BtnCancel.Width
  else
    BtnCancel.Left := BtnOk.Left;
  Inc(Y, BtnOk.Height);
  Inc(Y, 16);

  BodyH := Y;
  CardBody.Left := 16;
  CardBody.Top := Header.Top + Header.Height + 12;
  CardBody.Width := ClientWidth - 32;
  CardBody.Height := BodyH;
  ClientHeight := CardBody.Top + BodyH + 16;
  CardBody.Invalidate;
end;

procedure TFormZFModal.FormShow(Sender: TObject);
begin
  LayoutDialog;
  if FMode = zmmPrompt then
  begin
    EdtInput.SetFocus;
    EdtInput.SelectAll;
  end
  else
    BtnOk.SetFocus;
end;

procedure TFormZFModal.SetError(const AMsg: string);
begin
  LblError.Caption := AMsg;
  LblError.Visible := Trim(AMsg) <> '';
  LayoutDialog;
  if LblError.Visible and EdtInput.CanFocus then
    EdtInput.SetFocus;
end;

procedure TFormZFModal.EdtInputChange(Sender: TObject);
begin
  if LblError.Visible then
  begin
    LblError.Visible := False;
    LblError.Caption := '';
    LayoutDialog;
  end;
end;

procedure TFormZFModal.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TFormZFModal.BtnOkClick(Sender: TObject);
var
  S: string;
begin
  if FMode = zmmPrompt then
  begin
    S := Trim(EdtInput.Text);
    if S = '' then
    begin
      SetError('名称不能为空，请输入有效名称。');
      Exit;
    end;
    if Pos('/', S) > 0 then
    begin
      SetError('名称不能包含 /，请修改后重试。');
      Exit;
    end;
    FValue := S;
  end;
  ModalResult := mrOK;
end;

procedure TFormZFModal.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    ModalResult := mrCancel;
    Key := 0;
  end
  else if (Key = VK_RETURN) and (FMode = zmmPrompt) and
    (ActiveControl = EdtInput) then
  begin
    BtnOkClick(nil);
    Key := 0;
  end;
end;

end.