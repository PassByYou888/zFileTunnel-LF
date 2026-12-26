unit ZFTStudio.Login;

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

// Dedicated connection dialog (host / port / user / password + saved sites).

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, IniFiles, Forms, Controls, Graphics, Dialogs, StdCtrls,
  ExtCtrls, Buttons, LCLType, ZFTStudio.Theme;

type
  TLoginAttemptEvent = procedure(Sender: TObject; const AEndpoint, AUser,
    APassword: string; var AError: string) of object;

  TSavedSite = record
    Name: string;
    Host: string;
    User: string;
  end;

  TFormZFLogin = class(TForm)
    PnlBanner: TPanel;
    ImgLogo: TImage;
    LblBannerTitle: TLabel;
    LblBannerSub: TLabel;
    PnlBody: TPanel;
    LblSite: TLabel;
    ComboSites: TComboBox;
    LblHost: TLabel;
    EdtHost: TEdit;
    LblHostHint: TLabel;
    LblUser: TLabel;
    EdtUser: TEdit;
    LblPassword: TLabel;
    EdtPassword: TEdit;
    ChkSaveSite: TCheckBox;
    LblError: TLabel;
    PnlDivider: TPanel;
    BtnDemo: TSpeedButton;
    BtnCancel: TSpeedButton;
    BtnLogin: TSpeedButton;
    LblSecurity: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ComboSitesChange(Sender: TObject);
    procedure EdtHostChange(Sender: TObject);
    procedure BtnDemoClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure BtnLoginClick(Sender: TObject);
  private
    FSettingsFile: string;
    FAttempt: TLoginAttemptEvent;
    FSites: array of TSavedSite;
    FUseDemo: Boolean;
    FBusy: Boolean;
    function SiteIndexByName(const AName: string): Integer;
    procedure LoadSites;
    procedure SaveSitesAndLast;
    procedure SetError(const AMsg: string);
    procedure LoadIntoFields(const AHost, AUser: string);
    procedure AttemptConnect;
  public
    procedure SetLightTheme(ALight: Boolean);
    procedure SetSettingsFile(const AFile: string);
    property Attempt: TLoginAttemptEvent read FAttempt write FAttempt;
    property UseDemo: Boolean read FUseDemo;
    function GetEndpoint: string;
  end;

implementation

{$R *.lfm}

procedure TFormZFLogin.FormCreate(Sender: TObject);
begin
  FSettingsFile := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'settings.ini';
  FAttempt := nil;
  FUseDemo := False;
  FBusy := False;
  SetLength(FSites, 0);
  LoadPngToImage(ImgLogo, 'zft_icon_64.png');
  SetLightTheme(True);
  LoadSites;
end;

procedure TFormZFLogin.SetLightTheme(ALight: Boolean);
var
  I: Integer;
  C: TControl;
begin
  SetZFTTheme(ALight);
  PnlBanner.Color := GZFTPalette.AccentDown;
  LblBannerTitle.Font.Color := clWhite;
  LblBannerSub.Font.Color := RGB(214, 246, 240);
  Self.Color := GZFTPalette.Bg;
  PnlBody.Color := GZFTPalette.Bg;
  PnlDivider.Color := GZFTPalette.Border;
  for I := 0 to PnlBody.ControlCount - 1 do
  begin
    C := PnlBody.Controls[I];
    if C is TLabel then
    begin
      if C = LblError then
        C.Font.Color := GZFTPalette.Danger
      else if (C = LblHostHint) or (C = LblSecurity) then
        C.Font.Color := GZFTPalette.Muted
      else
        C.Font.Color := GZFTPalette.TextSoft;
      TLabel(C).Transparent := True;
    end
    else if C is TEdit then
    begin
      TEdit(C).Color := GZFTPalette.InputBg;
      TEdit(C).Font.Color := GZFTPalette.Text;
    end
    else if C is TComboBox then
    begin
      TComboBox(C).Color := GZFTPalette.InputBg;
      TComboBox(C).Font.Color := GZFTPalette.Text;
      TComboBox(C).Font.Size := 10;
    end
    else if C is TCheckBox then
    begin
      TCheckBox(C).Font.Color := GZFTPalette.TextSoft;
      TCheckBox(C).Color := GZFTPalette.Bg;
    end;
  end;
  BtnLogin.Transparent := False;
  BtnLogin.Flat := True;
  BtnLogin.Color := GZFTPalette.Accent;
  BtnLogin.Font.Color := GZFTPalette.OnAccent;
  BtnLogin.Font.Style := [fsBold];
  BtnCancel.Transparent := False;
  BtnCancel.Flat := True;
  BtnCancel.Color := GZFTPalette.SurfaceAlt;
  BtnCancel.Font.Color := GZFTPalette.ButtonText;
  BtnDemo.Transparent := False;
  BtnDemo.Flat := True;
  BtnDemo.Color := GZFTPalette.AccentSoft;
  BtnDemo.Font.Color := GZFTPalette.Accent;
  if ALight then
    LoadPngGlyph(BtnLogin, 'plug', True, 16, True)
  else
    LoadPngGlyph(BtnLogin, 'plug', False, 16, False);
  BtnLogin.Layout := blGlyphLeft;
  BtnLogin.Spacing := 6;
  BtnLogin.Margin := 10;
end;

procedure TFormZFLogin.SetSettingsFile(const AFile: string);
begin
  if Trim(AFile) = '' then Exit;
  FSettingsFile := ExpandFileName(AFile);
  LoadSites;
end;

function TFormZFLogin.GetEndpoint: string;
begin
  Result := Trim(EdtHost.Text);
end;

function TFormZFLogin.SiteIndexByName(const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FSites) do
    if SameText(FSites[I].Name, AName) then Exit(I);
  Result := -1;
end;

procedure TFormZFLogin.LoadSites;
var
  Ini: TIniFile;
  N, I, Cnt: Integer;
  Name2, Host, User, LastHost, LastUser: string;
  SiteName: string;
begin
  ComboSites.Items.Clear;
  ComboSites.Items.Add('新建连接…');
  SetLength(FSites, 0);
  LastHost := '';
  LastUser := '';
  if (FSettingsFile <> '') and FileExists(FSettingsFile) then
  begin
    Ini := TIniFile.Create(FSettingsFile);
    try
      LastHost := Trim(Ini.ReadString('ui', 'last_host', ''));
      LastUser := Trim(Ini.ReadString('ui', 'last_user', ''));
      Cnt := Ini.ReadInteger('connections', 'count', 0);
      if Cnt > 30 then Cnt := 30;
      for I := 0 to Cnt - 1 do
      begin
        SiteName := Trim(Ini.ReadString('connections', 'site' + IntToStr(I) + '_name', ''));
        Host := Trim(Ini.ReadString('connections', 'site' + IntToStr(I) + '_host', ''));
        User := Trim(Ini.ReadString('connections', 'site' + IntToStr(I) + '_user', 'user'));
        if (Host <> '') and (SiteName <> '') then
        begin
          N := Length(FSites);
          SetLength(FSites, N + 1);
          FSites[N].Name := SiteName;
          FSites[N].Host := Host;
          FSites[N].User := User;
          ComboSites.Items.Add(SiteName + '  ·  ' + Host);
        end;
      end;
    finally
      Ini.Free;
    end;
  end;
  ComboSites.ItemIndex := 0;
  LoadIntoFields(LastHost, LastUser);
end;

procedure TFormZFLogin.LoadIntoFields(const AHost, AUser: string);
begin
  EdtHost.Text := AHost;
  if EdtUser.Text = '' then EdtUser.Text := AUser;
  if Trim(EdtHost.Text) = '' then EdtHost.Text := '127.0.0.1:9897';
  if Trim(EdtUser.Text) = '' then EdtUser.Text := 'user';
end;

procedure TFormZFLogin.SaveSitesAndLast;
var
  Ini: TIniFile;
  N, I, Idx: Integer;
  SiteName: string;
begin
  if FSettingsFile = '' then Exit;
  try
    ForceDirectories(ExtractFileDir(FSettingsFile));
    Ini := TIniFile.Create(FSettingsFile);
    try
      Ini.WriteString('ui', 'last_host', Trim(EdtHost.Text));
      Ini.WriteString('ui', 'last_user', Trim(EdtUser.Text));
      if ChkSaveSite.Checked then
      begin
        SiteName := Trim(EdtHost.Text);
        if Trim(EdtUser.Text) <> '' then
          SiteName := SiteName + ' · ' + Trim(EdtUser.Text);
        Idx := -1;
        for I := 0 to High(FSites) do
          if SameText(FSites[I].Host, Trim(EdtHost.Text)) and
             SameText(FSites[I].User, Trim(EdtUser.Text)) then
          begin
            Idx := I;
            SiteName := FSites[I].Name;
            Break;
          end;
        if Idx < 0 then
        begin
          Idx := Length(FSites);
          SetLength(FSites, Idx + 1);
        end;
        FSites[Idx].Name := SiteName;
        FSites[Idx].Host := Trim(EdtHost.Text);
        FSites[Idx].User := Trim(EdtUser.Text);
        Ini.WriteInteger('connections', 'count', Length(FSites));
        for I := 0 to High(FSites) do
        begin
          Ini.WriteString('connections', 'site' + IntToStr(I) + '_name', FSites[I].Name);
          Ini.WriteString('connections', 'site' + IntToStr(I) + '_host', FSites[I].Host);
          Ini.WriteString('connections', 'site' + IntToStr(I) + '_user', FSites[I].User);
        end;
      end;
    finally
      Ini.Free;
    end;
  except
    // Settings persistence is best-effort; never block a successful connect.
  end;
end;

procedure TFormZFLogin.SetError(const AMsg: string);
begin
  LblError.Caption := AMsg;
  LblError.Font.Color := GZFTPalette.Danger;
end;

procedure TFormZFLogin.AttemptConnect;
var
  Err: string;
begin
  if FBusy then Exit;
  SetError('');
  if Trim(EdtHost.Text) = '' then
  begin
    SetError('请填写服务器地址（例如 127.0.0.1:9897）。');
    if Visible and EdtHost.CanFocus then EdtHost.SetFocus;
    Exit;
  end;
  if Trim(EdtUser.Text) = '' then
  begin
    SetError('请填写用户名。');
    if Visible and EdtUser.CanFocus then EdtUser.SetFocus;
    Exit;
  end;
  if EdtPassword.Text = '' then
  begin
    SetError('请填写连接口令。');
    if Visible and EdtPassword.CanFocus then EdtPassword.SetFocus;
    Exit;
  end;
  FBusy := True;
  try
    Err := '';
    if Assigned(FAttempt) then
      FAttempt(Self, Trim(EdtHost.Text), Trim(EdtUser.Text), EdtPassword.Text, Err);
    if Err = '' then
    begin
      SaveSitesAndLast;
      ModalResult := mrOk;
    end
    else
    begin
      SetError(Err);
      if Visible and EdtPassword.CanFocus then EdtPassword.SetFocus;
      EdtPassword.SelectAll;
    end;
  finally
    FBusy := False;
  end;
end;

procedure TFormZFLogin.FormShow(Sender: TObject);
begin
  if Trim(EdtHost.Text) = '' then EdtHost.Text := '127.0.0.1:9897';
  if Trim(EdtUser.Text) = '' then EdtUser.Text := 'user';
  if EdtPassword.Text <> '' then
    EdtPassword.SetFocus
  else
    if Visible and EdtHost.CanFocus then EdtHost.SetFocus;
  EdtHost.SelectAll;
end;

procedure TFormZFLogin.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    AttemptConnect;
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TFormZFLogin.ComboSitesChange(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := ComboSites.ItemIndex;
  if (Idx > 0) and (Idx <= Length(FSites)) then
  begin
    EdtHost.Text := FSites[Idx - 1].Host;
    EdtUser.Text := FSites[Idx - 1].User;
    FUseDemo := False;
    SetError('');
    if Visible and EdtPassword.CanFocus then EdtPassword.SetFocus;
  end;
end;

procedure TFormZFLogin.EdtHostChange(Sender: TObject);
begin
  FUseDemo := False;
  if LblError.Caption <> '' then SetError('');
end;

procedure TFormZFLogin.BtnDemoClick(Sender: TObject);
begin
  EdtHost.Text := '127.0.0.1:19897';
  EdtUser.Text := 'demo';
  EdtPassword.Text := 'zft-local-demo';
  FUseDemo := True;
  ChkSaveSite.Checked := False;
  AttemptConnect;
end;

procedure TFormZFLogin.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TFormZFLogin.BtnLoginClick(Sender: TObject);
begin
  AttemptConnect;
end;

end.