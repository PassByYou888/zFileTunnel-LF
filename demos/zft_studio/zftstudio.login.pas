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
// Flux Workbench (Z-Studio 2.15) layout: TZDialogHeader + TZCardPanel + flat pills.

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, IniFiles, Forms, Controls, Graphics, Dialogs, StdCtrls,
  ExtCtrls, Menus, LCLType, ZFTStudio.Theme, ZFTStudioUiKit;

type
  TLoginAttemptEvent = procedure(Sender: TObject; const AEndpoint, AUser,
    APassword: string; var AError: string) of object;

  TSavedSite = record
    Name: string;
    Host: string;
    User: string;
  end;

  TFormZFLogin = class(TForm)
    Header: TZDialogHeader;
    CardBody: TZCardPanel;
    LblSite: TLabel;
    BtnSites: TZFlatButton;
    LblHost: TLabel;
    PnlHost: TZCardPanel;
    EdtHost: TEdit;
    LblHostHint: TLabel;
    LblUser: TLabel;
    PnlUser: TZCardPanel;
    EdtUser: TEdit;
    LblPassword: TLabel;
    PnlPassword: TZCardPanel;
    EdtPassword: TEdit;
    ChkSaveSite: TZToggleSwitch;
    LblError: TLabel;
    PnlDivider: TPanel;
    BtnDemo: TZFlatButton;
    BtnCancel: TZFlatButton;
    BtnLogin: TZFlatButton;
    LblSecurity: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure BtnSitesClick(Sender: TObject);
    procedure SiteMenuItemClick(Sender: TObject);
    procedure EdtHostChange(Sender: TObject);
    procedure EdtPasswordChange(Sender: TObject);
    procedure BtnDemoClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure BtnLoginClick(Sender: TObject);
  private
    FSettingsFile: string;
    FAttempt: TLoginAttemptEvent;
    FSites: array of TSavedSite;
    FUseDemo: Boolean;
    FBusy: Boolean;
    FApplyingSummary: Boolean;
    FSiteMenu: TPopupMenu;
    function SiteIndexByName(const AName: string): Integer;
    procedure RebuildSiteMenu;
    procedure LoadSites;
    procedure SaveSitesAndLast;
    procedure SetError(const AMsg: string);
    procedure LoadIntoFields(const AHost, AUser: string);
    function ResolveEndpoint(out AEndpoint, AError: string): Boolean;
    function TryApplyConnectionSummary(const Raw: string): Boolean;
    procedure AttemptConnect;
  public
    procedure SetLightTheme(ALight: Boolean);
    procedure SetSettingsFile(const AFile: string);
    procedure TryLogin;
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
  FApplyingSummary := False;
  SetLength(FSites, 0);
  SetLightTheme(True);
  LoadSites;
end;

procedure TFormZFLogin.SetLightTheme(ALight: Boolean);
var
  I: Integer;
  C: TControl;
  InputBgC: TColor;
begin
  SetZFTTheme(ALight);
  Self.Color := GZFTPalette.Bg;
  CardBody.Color := GZFTPalette.Bg;
  ChkSaveSite.Color := GZFTPalette.Surface;
  PnlDivider.Color := GZFTPalette.Border;
  InputBgC := GZFTPalette.SurfaceAlt;

  PnlHost.FillColor := InputBgC;
  PnlUser.FillColor := InputBgC;
  PnlPassword.FillColor := InputBgC;
  PnlHost.Color := GZFTPalette.Surface;
  PnlUser.Color := GZFTPalette.Surface;
  PnlPassword.Color := GZFTPalette.Surface;
  PnlHost.ShowBorder := True;
  PnlUser.ShowBorder := True;
  PnlPassword.ShowBorder := True;
  PnlHost.Invalidate;
  PnlUser.Invalidate;
  PnlPassword.Invalidate;

  for I := 0 to CardBody.ControlCount - 1 do
  begin
    C := CardBody.Controls[I];
    if C is TLabel then
    begin
      TLabel(C).Transparent := True;
      if TLabel(C).Tag = 105 then
        TLabel(C).Font.Color := GZFTPalette.Danger
      else if TLabel(C).Tag = 101 then
        TLabel(C).Font.Color := GZFTPalette.Muted
      else
        TLabel(C).Font.Color := GZFTPalette.TextSoft;
    end
  end;
  EdtHost.Color := InputBgC;
  EdtUser.Color := InputBgC;
  EdtPassword.Color := InputBgC;
  EdtHost.Font.Color := GZFTPalette.Text;
  EdtUser.Font.Color := GZFTPalette.Text;
  EdtPassword.Font.Color := GZFTPalette.Text;
  Invalidate;
  if HandleAllocated then
    ZInvalidateTree(Self)
  else
    Invalidate;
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
  Host, User, LastHost, LastUser, SiteName: string;
begin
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
        end;
      end;
    finally
      Ini.Free;
    end;
  end;
  if BtnSites <> nil then
    BtnSites.Caption := '新建连接…';
  RebuildSiteMenu;
  LoadIntoFields(LastHost, LastUser);
end;

procedure TFormZFLogin.RebuildSiteMenu;
var
  I: Integer;
  It: TMenuItem;
begin
  if FSiteMenu = nil then
  begin
    FSiteMenu := TPopupMenu.Create(Self);
  end;
  FSiteMenu.Items.Clear;
  It := TMenuItem.Create(FSiteMenu);
  It.Caption := '新建连接…';
  It.Tag := 0;
  It.OnClick := @SiteMenuItemClick;
  FSiteMenu.Items.Add(It);
  if Length(FSites) > 0 then
  begin
    It := TMenuItem.Create(FSiteMenu);
    It.Caption := '-';
    FSiteMenu.Items.Add(It);
  end;
  for I := 0 to High(FSites) do
  begin
    It := TMenuItem.Create(FSiteMenu);
    It.Caption := FSites[I].Name + '  ·  ' + FSites[I].Host;
    It.Tag := I + 1;
    It.OnClick := @SiteMenuItemClick;
    FSiteMenu.Items.Add(It);
  end;
end;

procedure TFormZFLogin.BtnSitesClick(Sender: TObject);
var
  P: TPoint;
begin
  RebuildSiteMenu;
  P.X := 0;
  P.Y := BtnSites.Height;
  P := BtnSites.ClientToScreen(P);
  FSiteMenu.PopUp(P.X, P.Y);
end;

procedure TFormZFLogin.SiteMenuItemClick(Sender: TObject);
var
  Idx: Integer;
begin
  if not (Sender is TMenuItem) then Exit;
  Idx := TMenuItem(Sender).Tag;
  if (Idx > 0) and (Idx <= Length(FSites)) then
  begin
    EdtHost.Text := FSites[Idx - 1].Host;
    EdtUser.Text := FSites[Idx - 1].User;
    BtnSites.Caption := FSites[Idx - 1].Name + '  ·  ' + FSites[Idx - 1].Host;
    FUseDemo := False;
    SetError('');
    if Visible and EdtPassword.CanFocus then EdtPassword.SetFocus;
  end
  else
  begin
    EdtHost.Text := '127.0.0.1:9897';
    EdtUser.Text := 'user';
    EdtPassword.Text := '';
    BtnSites.Caption := '新建连接…';
    FUseDemo := False;
    SetError('');
    if Visible and EdtHost.CanFocus then EdtHost.SetFocus;
  end;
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

function ValidHostText(const S: string): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := S <> '';
  if not Result then Exit;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if not (C in ['A'..'Z', 'a'..'z', '0'..'9', '.', '-', '_']) then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

function ExtractLabelValue(const Raw, LabelText: string): string;
const
  Delims: array[0..9] of string = (
    ' ', #9, #10, #13, '，', ',', '；', ';', '·', '|');
var
  P, I, Cut: Integer;
begin
  Result := '';
  P := Pos(LabelText, Raw);
  if P <= 0 then Exit;
  Result := Trim(Copy(Raw, P + Length(LabelText), MaxInt));
  Cut := 0;
  for I := Low(Delims) to High(Delims) do
  begin
    P := Pos(Delims[I], Result);
    if (P > 0) and ((Cut = 0) or (P < Cut)) then
      Cut := P;
  end;
  if Cut > 0 then
    Result := Trim(Copy(Result, 1, Cut - 1));
end;

function TFormZFLogin.TryApplyConnectionSummary(const Raw: string): Boolean;
var
  Endpoint, Pwd: string;
begin
  Result := False;
  if (Pos('服务地址', Raw) <= 0) or (Pos('口令', Raw) <= 0) then Exit;
  Endpoint := ExtractLabelValue(Raw, '服务地址：');
  if Endpoint = '' then Endpoint := ExtractLabelValue(Raw, '服务地址:');
  Pwd := ExtractLabelValue(Raw, '口令：');
  if Pwd = '' then Pwd := ExtractLabelValue(Raw, '口令:');
  if (Endpoint = '') or (Pwd = '') then Exit;
  FApplyingSummary := True;
  try
    EdtHost.Text := Endpoint;
    EdtPassword.Text := Pwd;
    if Trim(EdtUser.Text) = '' then EdtUser.Text := 'user';
  finally
    FApplyingSummary := False;
  end;
  FUseDemo := False;
  SetError('');
  Result := True;
end;

function TFormZFLogin.ResolveEndpoint(out AEndpoint, AError: string): Boolean;
var
  Raw, LowerRaw, HostPart, PortPart: string;
  P, Port: Integer;
begin
  AEndpoint := '';
  AError := '';
  Raw := Trim(EdtHost.Text);
  if Raw = '' then
  begin
    AError := '请填写服务器地址（例如 127.0.0.1:9897）。';
    Exit(False);
  end;
  if (Pos(#10, Raw) > 0) or (Pos(#13, Raw) > 0) or (Pos('服务地址', Raw) > 0) or
     (Pos('Web 控制台', Raw) > 0) or (Pos('口令：', Raw) > 0) then
  begin
    AError := '请只填写服务地址（主机:端口），例如 127.0.0.1:9897。';
    Exit(False);
  end;
  LowerRaw := LowerCase(Raw);
  if (Copy(LowerRaw, 1, 7) = 'http://') or (Copy(LowerRaw, 1, 8) = 'https://') then
  begin
    if Pos(':9898', Raw) > 0 then
      AError := '这是 Web 控制台地址（端口 9898）；客户端请填服务地址 127.0.0.1:9897。'
    else
      AError := '请填写服务地址（主机:端口），例如 127.0.0.1:9897，不要填 http:// 地址。';
    Exit(False);
  end;
  // The generated server password starts with ZFT-; catching it here prevents
  // pasting a password into the address box and waiting for a 15 s timeout.
  if (Pos(' ', Raw) > 0) or (Copy(UpperCase(Raw), 1, 4) = 'ZFT-') then
  begin
    AError := '地址框里看起来是口令；请把口令填到「口令」框，地址填 127.0.0.1:9897。';
    Exit(False);
  end;
  P := Pos(':', Raw);
  if P = 0 then
  begin
    if not ValidHostText(Raw) then
    begin
      AError := '服务器地址格式应为 主机:端口，例如 127.0.0.1:9897。';
      Exit(False);
    end;
    AEndpoint := Raw + ':9897';
    Exit(True);
  end;
  HostPart := Trim(Copy(Raw, 1, P - 1));
  PortPart := Trim(Copy(Raw, P + 1, MaxInt));
  if not ValidHostText(HostPart) then
  begin
    AError := '服务器地址格式应为 主机:端口，例如 127.0.0.1:9897。';
    Exit(False);
  end;
  if (PortPart = '') or (not TryStrToInt(PortPart, Port)) or (Port < 1) or (Port > 65535) then
  begin
    AError := '端口必须是 1～65535 之间的数字，例如 127.0.0.1:9897。';
    Exit(False);
  end;
  AEndpoint := HostPart + ':' + IntToStr(Port);
  Result := True;
end;

procedure TFormZFLogin.AttemptConnect;
var
  Err, Endpoint, ErrMsg: string;
begin
  if FBusy then Exit;
  SetError('');
  if not ResolveEndpoint(Endpoint, ErrMsg) then
  begin
    SetError(ErrMsg);
    if Visible and EdtHost.CanFocus then
    begin
      EdtHost.SetFocus;
      EdtHost.SelectAll;
    end;
    Exit;
  end;
  if EdtHost.Text <> Endpoint then
    EdtHost.Text := Endpoint;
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
    BtnLogin.Enabled := False;
    BtnDemo.Enabled := False;
    BtnCancel.Enabled := False;
    LblError.Font.Color := GZFTPalette.Muted;
    LblError.Caption := '正在连接 ' + Endpoint + ' …';
    Application.ProcessMessages;
    Err := '';
    if Assigned(FAttempt) then
      FAttempt(Self, Endpoint, Trim(EdtUser.Text), EdtPassword.Text, Err);
    if Err = '' then
    begin
      LblError.Caption := '';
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
    BtnLogin.Enabled := True;
    BtnDemo.Enabled := True;
    BtnCancel.Enabled := True;
    FBusy := False;
  end;
end;

procedure TFormZFLogin.FormShow(Sender: TObject);
begin
  if Trim(EdtHost.Text) = '' then EdtHost.Text := '127.0.0.1:9897';
  if Trim(EdtUser.Text) = '' then EdtUser.Text := 'user';
  // Host and user usually come prefilled from the settings; start in the
  // password field so pasting the generated server password cannot overwrite
  // the server address.
  if Visible and EdtPassword.CanFocus then
  begin
    EdtPassword.SetFocus;
    EdtPassword.SelStart := Length(EdtPassword.Text);
    EdtPassword.SelLength := 0;
  end
  else if Visible and EdtHost.CanFocus then
    EdtHost.SetFocus;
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

procedure TFormZFLogin.EdtHostChange(Sender: TObject);
begin
  if FApplyingSummary then Exit;
  if TryApplyConnectionSummary(EdtHost.Text) then Exit;
  FUseDemo := False;
  if LblError.Caption <> '' then SetError('');
end;

procedure TFormZFLogin.EdtPasswordChange(Sender: TObject);
begin
  if FApplyingSummary then Exit;
  TryApplyConnectionSummary(EdtPassword.Text);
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

procedure TFormZFLogin.TryLogin;
begin
  AttemptConnect;
end;

end.