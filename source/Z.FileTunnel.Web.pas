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

// Built-in Web Console for zFileTunnel-LF.
//
// The console is an extra face over the same TFileTunnelService used by the
// LingoFuse transport:
//   * Login is a real LingoFuse challenge/response: the browser derives the
//     auth key with PBKDF2-HMAC-SHA256 and sends only the HMAC proof. The Web
//     server never receives the plaintext password.
//   * Every file operation is dispatched through TFileTunnelService, so the
//     path sandbox and permission rules are identical to the desktop client.
//   * Upload/download chunks are sealed/opened with the session keys derived
//     from the shared password and service session token (AES-256-CBC +
//     HMAC-SHA256), keeping the same AAD binding as the LingoFuse protocol.
//
// The HTTP listener is intentionally plain HTTP (like a local admin tool).
// Deploy behind an HTTPS reverse proxy when exposing it to untrusted networks.

{$mode delphi}{$H+}
{$codepage utf8}

unit Z.FileTunnel.Web;

interface

uses
  SysUtils, Classes, DateUtils, fpjson, jsonparser, fphttpserver, httpdefs,
  httpprotocol, Z.Core,
  Z.FileTunnel.Crypto, Z.FileTunnel.Protocol, Z.FileTunnel.Service,
  Z.FileTunnel.WebAssets;

const
  C_ZFT_WEB_VERSION = '4.0.0';
  C_ZFT_WEB_DEFAULT_PORT = 9898;
  C_ZFT_WEB_SESSION_TTL_MS = 8 * 60 * 60 * 1000;

type
  TFTWebHttpServer = class(TFPHTTPServer)
  private
    function GetBindAddress: string;
    procedure SetBindAddress(const V: string);
  public
    property BindAddress: string read GetBindAddress write SetBindAddress;
  end;

  TFTWebAcceptThread = class(TThread)
  public
    Http: TFTWebHttpServer;
    Started: Boolean;
    ErrorText: string;
    procedure Execute; override;
  end;

  TFTWebSession = class
  public
    Id: string;
    ServiceToken: string;
    User: string;
    EncKey: TFTBytes;
    MacKey: TFTBytes;
    ExpireTick: Int64;
  end;

  TFTWebSessionInfo = record
    Id: string;
    ServiceToken: string;
    User: string;
    EncKey: TFTBytes;
    MacKey: TFTBytes;
    ExpireTick: Int64;
  end;

  TFTWebServer = class
  private
    FService: TFileTunnelService;
    FHttp: TFTWebHttpServer;
    FWorker: TFTWebAcceptThread;
    FSessionLock: TCritical;
    FSessions: TStringList;
    FAuthKey: TFTBytes;
    FClientDir: string;
    FBindAddress: string;
    FPort: Word;
    FRunning: Boolean;
    FLastError: string;
    function NowTick: Int64;
    procedure CleanupSessions;
    function FindSession(ARequest: TFPHTTPConnectionRequest;
      out Info: TFTWebSessionInfo): Boolean;
    function CreateSession(const AServiceToken, AUser: string): TFTWebSession;
    procedure DropSessionById(const AId: string; ALogoutService: Boolean);
    function AuthenticatePasswordProof(const AUser, ANonce, AProof: string;
      out AResp: TFTResponse): Boolean;
    procedure DoRequest(Sender: TObject; var ARequest: TFPHTTPConnectionRequest;
      var AResponse: TFPHTTPConnectionResponse);
    procedure HandleApi(ARequest: TFPHTTPConnectionRequest;
      AResponse: TFPHTTPConnectionResponse; const AMethod, APath: string);
    procedure HandlePublicMeta(AResponse: TFPHTTPConnectionResponse);
    procedure HandleChallenge(AResponse: TFPHTTPConnectionResponse);
    procedure HandleLogin(ARequest: TFPHTTPConnectionRequest;
      AResponse: TFPHTTPConnectionResponse);
    procedure HandleSessionInfo(const Info: TFTWebSessionInfo;
      AResponse: TFPHTTPConnectionResponse);
    procedure HandleLogout(const Info: TFTWebSessionInfo;
      AResponse: TFPHTTPConnectionResponse);
    procedure HandleState(const Info: TFTWebSessionInfo;
      AResponse: TFPHTTPConnectionResponse);
    procedure HandleList(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
    procedure HandleSimpleFileOp(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse;
      const AOp, ALabel: string);
    procedure HandleHash(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
    procedure HandleUploadBegin(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
    procedure HandleUploadChunk(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
    procedure HandleUploadCommit(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse;
      AAbort: Boolean);
    procedure HandleDownloadBegin(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
    procedure HandleDownloadChunk(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
    procedure HandleDownloadEnd(ARequest: TFPHTTPConnectionRequest;
      const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
    procedure HandleClientsList(AResponse: TFPHTTPConnectionResponse);
    procedure ServeClientFile(const ARawName: string; ARequest: TFPHTTPConnectionRequest;
      AResponse: TFPHTTPConnectionResponse);
    procedure ServeAsset(AResponse: TFPHTTPConnectionResponse; const APath: string);
  public
    constructor Create(AService: TFileTunnelService; const ABindAddress: string;
      APort: Word; const AClientDir: string);
    destructor Destroy; override;
    function Start(out AErr: string): Boolean;
    procedure Stop;
    property BindAddress: string read FBindAddress;
    property Port: Word read FPort;
    property ClientDir: string read FClientDir;
    property Running: Boolean read FRunning;
    property LastError: string read FLastError;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  {$IFNDEF MSWINDOWS}BaseUnix,{$ENDIF}
  Z.PascalStrings;

const
  C_ZFT_WEB_COOKIE = 'zft_web_session';

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------
function JsonGetStr(Obj: TJSONObject; const Key: string; const Def: string = ''): string;
var
  D: TJSONData;
begin
  Result := Def;
  if Obj = nil then Exit;
  D := Obj.Find(Key);
  if (D <> nil) and (D.JSONType = jtString) then
    Result := D.AsString;
end;

function JsonGetInt(Obj: TJSONObject; const Key: string; Def: Int64): Int64;
var
  D: TJSONData;
begin
  Result := Def;
  if Obj = nil then Exit;
  D := Obj.Find(Key);
  if (D <> nil) and (D.JSONType = jtNumber) then
    Result := D.AsInt64;
end;

function JsonGetBool(Obj: TJSONObject; const Key: string; Def: Boolean): Boolean;
var
  D: TJSONData;
begin
  Result := Def;
  if Obj = nil then Exit;
  D := Obj.Find(Key);
  if (D <> nil) and (D.JSONType = jtBoolean) then
    Result := D.AsBoolean;
end;

// Reinterpret the bytes produced by the HTTP layer (which are already UTF-8
// on the wire) as our UTF-8 string without an ANSI code page round-trip.
function BytesAsUtf8(const A: RawByteString): string;
var
  N: Integer;
begin
  N := Length(A);
  SetLength(Result, N);
  if N > 0 then Move(A[1], Result[1], N);
end;

function UrlDecodeBytes(const Raw: RawByteString): string;
var
  I, J, N: Integer;
  OutB: RawByteString;
  C: Byte;
  Hi, Lo: Integer;

  function HexDigit(Ch: AnsiChar): Integer;
  begin
    case Ch of
      '0'..'9': Result := Ord(Ch) - Ord('0');
      'a'..'f': Result := Ord(Ch) - Ord('a') + 10;
      'A'..'F': Result := Ord(Ch) - Ord('A') + 10;
    else
      Result := -1;
    end;
  end;

begin
  OutB := '';
  N := Length(Raw);
  I := 1;
  while I <= N do
  begin
    if Raw[I] = '%' then
    begin
      if I + 2 <= N then
      begin
        Hi := HexDigit(Raw[I + 1]);
        Lo := HexDigit(Raw[I + 2]);
        if (Hi >= 0) and (Lo >= 0) then
        begin
          C := Byte((Hi shl 4) or Lo);
          J := Length(OutB) + 1;
          SetLength(OutB, J);
          OutB[J] := AnsiChar(C);
          Inc(I, 3);
          Continue;
        end;
      end;
      J := Length(OutB) + 1;
      SetLength(OutB, J);
      OutB[J] := '%';
      Inc(I);
      Continue;
    end;
    if Raw[I] = '+' then
      C := 32
    else
      C := Ord(Raw[I]);
    J := Length(OutB) + 1;
    SetLength(OutB, J);
    OutB[J] := AnsiChar(C);
    Inc(I);
  end;
  Result := BytesAsUtf8(OutB);
end;

function QueryValue(ARequest: TFPHTTPConnectionRequest; const AName: string): string;
var
  Q, Pair, K, V: RawByteString;
  I, P, Eq: Integer;
begin
  Result := '';
  Q := ARequest.QueryString;
  I := 1;
  while I <= Length(Q) do
  begin
    P := I;
    while (P <= Length(Q)) and (Q[P] <> '&') do Inc(P);
    Pair := Copy(Q, I, P - I);
    Eq := Pos('=', Pair);
    if Eq > 0 then
    begin
      K := Copy(Pair, 1, Eq - 1);
      V := Copy(Pair, Eq + 1, MaxInt);
    end
    else
    begin
      K := Pair;
      V := '';
    end;
    if K = RawByteString(AName) then
    begin
      Result := FTUtf8ToNative(UrlDecodeBytes(V));
      Exit;
    end;
    I := P + 1;
  end;
end;

function ParseJsonObject(ARequest: TFPHTTPConnectionRequest): TJSONObject;
var
  S: TJSONStringType;
  D: TJSONData;
begin
  Result := nil;
  S := Trim(BytesAsUtf8(ARequest.Content));
  if S = '' then Exit;
  try
    D := GetJSON(S);
  except
    Exit(nil);
  end;
  if D is TJSONObject then
    Result := TJSONObject(D)
  else
    D.Free;
end;

function HttpStatusForServiceCode(const Code: string): Integer;
begin
  if (Code = C_FT_E_UNAUTHENTICATED) or (Code = C_FT_E_AUTH_FAILED) then
    Result := 401
  else if (Code = C_FT_E_FORBIDDEN) or (Code = C_FT_E_READONLY) then
    Result := 403
  else if Code = C_FT_E_NOT_FOUND then
    Result := 404
  else if (Code = C_FT_E_ALREADY_EXISTS) or (Code = C_FT_E_NOT_EMPTY) or
    (Code = C_FT_E_BAD_STATE) then
    Result := 409
  else if Code = C_FT_E_TOO_LARGE then
    Result := 413
  else if (Code = C_FT_E_INTERNAL) or (Code = C_FT_E_IO) then
    Result := 500
  else if Code = C_FT_E_TRANSPORT then
    Result := 502
  else
    Result := 400;
end;

procedure SetCommonSecurityHeaders(AResponse: TFPHTTPConnectionResponse);
begin
  AResponse.SetCustomHeader('X-Content-Type-Options', 'nosniff');
  AResponse.SetCustomHeader('X-Frame-Options', 'DENY');
  AResponse.SetCustomHeader('Referrer-Policy', 'no-referrer');
  AResponse.SetCustomHeader('Content-Security-Policy',
    'default-src ''self''; script-src ''self''; style-src ''self'' ''unsafe-inline''; ' +
    'img-src ''self'' data:; connect-src ''self''; font-src ''self''; base-uri ''self''; frame-ancestors ''none''');
end;

procedure SendJsonObj(AResponse: TFPHTTPConnectionResponse; ACode: Integer;
  AObj: TJSONObject);
var
  S: TJSONStringType;
begin
  S := AObj.AsJSON;
  AObj.Free;
  AResponse.Code := ACode;
  AResponse.ContentType := 'application/json; charset=utf-8';
  AResponse.Content := S;
end;

procedure SendJsonError(AResponse: TFPHTTPConnectionResponse; ACode: Integer;
  const ErrCode, ErrMsg: string);
var
  Obj: TJSONObject;
begin
  Obj := TJSONObject.Create;
  Obj.Add('ok', False);
  Obj.Add('code', ErrCode);
  Obj.Add('error', ErrMsg);
  SendJsonObj(AResponse, ACode, Obj);
end;

procedure SendServiceError(AResponse: TFPHTTPConnectionResponse;
  const Resp: TFTResponse);
begin
  if Resp.Code = C_FT_E_UNAUTHENTICATED then
  begin
    AResponse.SetCustomHeader('Set-Cookie',
      C_ZFT_WEB_COOKIE + '=; Path=/; Max-Age=0; HttpOnly; SameSite=Strict');
    SendJsonError(AResponse, 401, Resp.Code, Resp.Error);
  end
  else
    SendJsonError(AResponse, HttpStatusForServiceCode(Resp.Code), Resp.Code, Resp.Error);
end;

function MakeOkJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('ok', True);
end;

function MakeServiceRequest(const AOp, ASession: string): TFTRequest;
begin
  Result := NewFTRequest(AOp);
  Result.Session := ASession;
end;

function ReadCoinInt64(const S: string; out V: Int64): Boolean;
var
  Code: Integer;
begin
  V := 0;
  if Trim(S) = '' then Exit(False);
  Val(Trim(S), V, Code);
  Result := Code = 0;
end;

function GetCookieValue(ARequest: THTTPHeader; const AName: string): string;
var
  I: Integer;
  S, Part, K, V: string;
  P: Integer;
begin
  Result := '';
  // Prefer the parser's CookieFields when available.
  if (ARequest.CookieFields <> nil) then
  begin
    for I := 0 to ARequest.CookieFields.Count - 1 do
    begin
      S := ARequest.CookieFields[I];
      P := Pos('=', S);
      if P > 0 then
      begin
        K := Trim(Copy(S, 1, P - 1));
        V := Trim(Copy(S, P + 1, MaxInt));
        if SameText(K, AName) then Exit(V);
      end;
    end;
  end;
  // Fallback: parse the raw Cookie header.
  S := ARequest.Cookie;
  while S <> '' do
  begin
    P := Pos(';', S);
    if P > 0 then
    begin
      Part := Trim(Copy(S, 1, P - 1));
      Delete(S, 1, P);
    end
    else
    begin
      Part := Trim(S);
      S := '';
    end;
    P := Pos('=', Part);
    if P > 0 then
    begin
      K := Trim(Copy(Part, 1, P - 1));
      V := Trim(Copy(Part, P + 1, MaxInt));
      if SameText(K, AName) then Exit(V);
    end;
  end;
end;

// Portable symlink detection without inline vars.
function IsLinkFile(const Full: string): Boolean;
{$IFNDEF MSWINDOWS}
var
  St: Stat;
{$ENDIF}
begin
  Result := False;
  {$IFDEF MSWINDOWS}
  if (FileGetAttr(Full) and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
    Result := True;
  {$ELSE}
  if fpLStat(PChar(Full), St) = 0 then
    Result := (St.st_mode and S_IFMT) = S_IFLNK;
  {$ENDIF}
end;

function SafeClientName(const Raw: string; out AName: string): Boolean;
begin
  AName := FTUtf8ToNative(UrlDecodeBytes(RawByteString(Raw)));
  Result := False;
  if AName = '' then Exit;
  if (Pos('/', AName) > 0) or (Pos('\', AName) > 0) or
    (Pos('..', AName) > 0) or (Pos(':', AName) > 0) or
    (Pos(#0, AName) > 0) then
    Exit;
  if ExtractFileName(AName) <> AName then Exit;
  Result := True;
end;

// ---------------------------------------------------------------------------
// TFTWebHttpServer
// ---------------------------------------------------------------------------
function TFTWebHttpServer.GetBindAddress: string;
begin
  Result := Address;
end;

procedure TFTWebHttpServer.SetBindAddress(const V: string);
begin
  Address := V;
end;

procedure TFTWebAcceptThread.Execute;
begin
  Started := True;
  try
    Http.Active := True;
  except
    on E: Exception do ErrorText := E.Message;
  end;
end;


// ---------------------------------------------------------------------------
// TFTWebServer
// ---------------------------------------------------------------------------
constructor TFTWebServer.Create(AService: TFileTunnelService;
  const ABindAddress: string; APort: Word; const AClientDir: string);
begin
  inherited Create;
  FService := AService;
  FBindAddress := Trim(ABindAddress);
  if FBindAddress = '' then FBindAddress := '0.0.0.0';
  FPort := APort;
  if Trim(AClientDir) = '' then
    FClientDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'clients'
  else
    FClientDir := ExpandFileName(AClientDir);
  FSessionLock := TCritical.Create;
  FSessions := TStringList.Create;
  FHttp := nil;
  FWorker := nil;
  FAuthKey := DeriveAuthKey(FService.Config.Password, C_FT_APP_DEFAULT);
  FRunning := False;
  FLastError := '';
end;

destructor TFTWebServer.Destroy;
begin
  Stop;
  if FSessions <> nil then
  begin
    while FSessions.Count > 0 do
    begin
      FSessions.Objects[0].Free;
      FSessions.Delete(0);
    end;
    FreeAndNil(FSessions);
  end;
  if FSessionLock <> nil then FreeAndNil(FSessionLock);
  inherited Destroy;
end;

function TFTWebServer.NowTick: Int64;
begin
  Result := GetTimeTick();
end;

procedure TFTWebServer.CleanupSessions;
var
  I: Integer;
  S: TFTWebSession;
  NowT: Int64;
begin
  NowT := NowTick;
  I := FSessions.Count - 1;
  while I >= 0 do
  begin
    S := TFTWebSession(FSessions.Objects[I]);
    if (S = nil) or (S.ExpireTick <= NowT) then
    begin
      S.Free;
      FSessions.Delete(I);
    end;
    Dec(I);
  end;
end;

function TFTWebServer.FindSession(ARequest: TFPHTTPConnectionRequest;
  out Info: TFTWebSessionInfo): Boolean;
var
  Sid: string;
  I: Integer;
  S: TFTWebSession;
begin
  Result := False;
  FillChar(Info, SizeOf(Info), 0);
  Sid := GetCookieValue(ARequest, C_ZFT_WEB_COOKIE);
  if Sid = '' then Exit;
  FSessionLock.Enter;
  try
    CleanupSessions;
    I := FSessions.IndexOf(Sid);
    if I >= 0 then
    begin
      S := TFTWebSession(FSessions.Objects[I]);
      if (S <> nil) and (S.ExpireTick > NowTick) then
      begin
        Info.Id := S.Id;
        Info.ServiceToken := S.ServiceToken;
        Info.User := S.User;
        Info.EncKey := S.EncKey;
        Info.MacKey := S.MacKey;
        Info.ExpireTick := S.ExpireTick;
        Result := True;
      end;
    end;
  finally
    FSessionLock.Leave;
  end;
end;

function TFTWebServer.CreateSession(const AServiceToken, AUser: string): TFTWebSession;
begin
  Result := TFTWebSession.Create;
  Result.Id := RandomHex(32);
  Result.ServiceToken := AServiceToken;
  Result.User := AUser;
  Result.EncKey := DeriveEncKey(FAuthKey, AServiceToken);
  Result.MacKey := DeriveMacKey(FAuthKey, AServiceToken);
  Result.ExpireTick := NowTick + C_ZFT_WEB_SESSION_TTL_MS;
  FSessionLock.Enter;
  try
    CleanupSessions;
    FSessions.AddObject(Result.Id, Result);
  finally
    FSessionLock.Leave;
  end;
end;

procedure TFTWebServer.DropSessionById(const AId: string; ALogoutService: Boolean);
var
  I: Integer;
  S: TFTWebSession;
  SvcToken: string;
  Req: TFTRequest;
begin
  SvcToken := '';
  FSessionLock.Enter;
  try
    I := FSessions.IndexOf(AId);
    if I >= 0 then
    begin
      S := TFTWebSession(FSessions.Objects[I]);
      if S <> nil then
      begin
        SvcToken := S.ServiceToken;
        S.Free;
      end;
      FSessions.Delete(I);
    end;
  finally
    FSessionLock.Leave;
  end;
  if ALogoutService and (SvcToken <> '') then
  begin
    Req := MakeServiceRequest(C_FT_OP_LOGOUT, SvcToken);
    FService.HandleRequest(Req);
  end;
end;

function TFTWebServer.AuthenticatePasswordProof(const AUser, ANonce, AProof: string;
  out AResp: TFTResponse): Boolean;
var
  Req: TFTRequest;
begin
  Req := NewFTRequest(C_FT_OP_AUTH);
  Req.User := AUser;
  Req.Name := ANonce;
  Req.Proof := AProof;
  AResp := FService.HandleRequest(Req);
  Result := AResp.Ok;
end;

function TFTWebServer.Start(out AErr: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  AErr := '';
  if FRunning then Exit(True);
  FLastError := '';
  FHttp := nil;
  FWorker := nil;
  try
    FHttp := TFTWebHttpServer.Create(nil);
    FHttp.Threaded := True;
    FHttp.QueueSize := 64;
    FHttp.AcceptIdleTimeout := 200;
    FHttp.BindAddress := FBindAddress;
    FHttp.Port := FPort;
    FHttp.OnRequest := DoRequest;
    // FPC 3.2.2's TFPHTTPServer.Active := True blocks in accept(), so the
    // listener runs in its own thread.  AcceptIdleTimeout lets Stop wake up
    // within 200 ms instead of waiting for a new connection.
    FWorker := TFTWebAcceptThread.Create(True);
    FWorker.FreeOnTerminate := False;
    FWorker.Http := FHttp;
    FWorker.Started := False;
    FWorker.ErrorText := '';
    FWorker.Start;
    I := 0;
    while (not FWorker.Started) and (I < 100) do
    begin
      Sleep(10);
      Inc(I);
    end;
    // Binding errors are raised almost immediately by the worker thread.
    Sleep(250);
    if FWorker.Terminated then
    begin
      if FWorker.ErrorText <> '' then AErr := FWorker.ErrorText
      else AErr := 'Web 服务未能启动';
      FLastError := AErr;
      FreeAndNil(FWorker);
      FreeAndNil(FHttp);
      FRunning := False;
      Exit(False);
    end;
    FRunning := True;
  except
    on E: Exception do
    begin
      FLastError := E.Message;
      AErr := E.Message;
      if FWorker <> nil then
      begin
        if FHttp <> nil then
        begin
          try 
            if FHttp.Active then FHttp.Active := False;
          except
          end;
        end;
        FWorker.WaitFor;
        FreeAndNil(FWorker);
      end;
      FreeAndNil(FHttp);
      FRunning := False;
      Exit(False);
    end;
  end;
  Result := True;
end;

procedure TFTWebServer.Stop;
begin
  if FWorker <> nil then
  begin
    if FHttp <> nil then
    begin
      try
        if FHttp.Active then FHttp.Active := False;
      except
        // ignore shutdown errors
      end;
    end;
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  if FHttp <> nil then FreeAndNil(FHttp);
  FRunning := False;
end;

// ---------------------------------------------------------------------------
// Request dispatch
// ---------------------------------------------------------------------------
procedure TFTWebServer.DoRequest(Sender: TObject;
  var ARequest: TFPHTTPConnectionRequest; var AResponse: TFPHTTPConnectionResponse);
var
  Method, PathName: string;
  P: Integer;
begin
  try
    SetCommonSecurityHeaders(AResponse);
    AResponse.SetCustomHeader('Cache-Control', 'no-store');
    Method := UpperCase(Trim(ARequest.Method));
    PathName := ARequest.URL;
    P := Pos('?', PathName);
    if P > 0 then PathName := Copy(PathName, 1, P - 1);
    if (PathName = '') or (PathName = '/') or (PathName = '/index.html') or
      (PathName = '/favicon.ico') then
      ServeAsset(AResponse, '/')
    else if (PathName = '/assets/app.css') or (PathName = '/assets/app.js') or
      (PathName = '/assets/logo.svg') then
      ServeAsset(AResponse, PathName)
    else if Copy(PathName, 1, 5) = '/api/' then
      HandleApi(ARequest, AResponse, Method, PathName)
    else if Copy(PathName, 1, 18) = '/downloads/client/' then
      ServeClientFile(Copy(PathName, 19, MaxInt), ARequest, AResponse)
    else
    begin
      AResponse.Code := 404;
      AResponse.ContentType := 'text/plain; charset=utf-8';
      AResponse.Content := 'Not found';
    end;
  except
    on E: Exception do
    begin
      try
        SendJsonError(AResponse, 500, C_FT_E_INTERNAL,
          FTSanitizeMessage('服务端异常: ' + E.Message, FService.Config.RootDir));
      except
        // ignore secondary failure
      end;
    end;
  end;
end;

procedure TFTWebServer.ServeAsset(AResponse: TFPHTTPConnectionResponse;
  const APath: string);
begin
  AResponse.Code := 200;
  if (APath = '/') or (APath = '/favicon.ico') then
  begin
    AResponse.ContentType := 'text/html; charset=utf-8';
    AResponse.Content := C_ZFT_WEB_INDEX_HTML;
    AResponse.SetCustomHeader('Cache-Control', 'no-cache');
  end
  else if APath = '/assets/app.css' then
  begin
    AResponse.ContentType := 'text/css; charset=utf-8';
    AResponse.Content := C_ZFT_WEB_APP_CSS;
    AResponse.SetCustomHeader('Cache-Control', 'public, max-age=300');
  end
  else if APath = '/assets/app.js' then
  begin
    AResponse.ContentType := 'application/javascript; charset=utf-8';
    AResponse.Content := C_ZFT_WEB_APP_JS;
    AResponse.SetCustomHeader('Cache-Control', 'public, max-age=300');
  end
  else if APath = '/assets/logo.svg' then
  begin
    AResponse.ContentType := 'image/svg+xml; charset=utf-8';
    AResponse.Content := C_ZFT_WEB_LOGO_SVG;
    AResponse.SetCustomHeader('Cache-Control', 'public, max-age=300');
  end;
end;

procedure TFTWebServer.HandleApi(ARequest: TFPHTTPConnectionRequest;
  AResponse: TFPHTTPConnectionResponse; const AMethod, APath: string);
var
  Info: TFTWebSessionInfo;
  IsPublic: Boolean;
begin
  IsPublic := False;
  if (APath = '/api/meta') and (AMethod = 'GET') then
  begin
    HandlePublicMeta(AResponse);
    Exit;
  end;
  if (APath = '/api/auth/challenge') and (AMethod = 'GET') then
  begin
    HandleChallenge(AResponse);
    Exit;
  end;
  if (APath = '/api/auth/login') and (AMethod = 'POST') then
  begin
    HandleLogin(ARequest, AResponse);
    Exit;
  end;
  if (APath = '/api/clients') and (AMethod = 'GET') then
  begin
    HandleClientsList(AResponse);
    Exit;
  end;
  IsPublic := (APath = '/api/auth/session'); // still needs session, just not header check
  if (AMethod = 'POST') and (not IsPublic) and
    (Trim(ARequest.GetCustomHeader('X-ZFT-Web')) <> '1') then
  begin
    SendJsonError(AResponse, 403, C_FT_E_FORBIDDEN, '缺少 X-ZFT-Web 请求头');
    Exit;
  end;
  if not FindSession(ARequest, Info) then
  begin
    AResponse.SetCustomHeader('Set-Cookie',
      C_ZFT_WEB_COOKIE + '=; Path=/; Max-Age=0; HttpOnly; SameSite=Strict');
    SendJsonError(AResponse, 401, C_FT_E_UNAUTHENTICATED, '未登录或会话已过期，请重新登录');
    Exit;
  end;
  try
    if (APath = '/api/auth/session') and (AMethod = 'GET') then
      HandleSessionInfo(Info, AResponse)
    else if (APath = '/api/auth/logout') and (AMethod = 'POST') then
      HandleLogout(Info, AResponse)
    else if (APath = '/api/state') and (AMethod = 'GET') then
      HandleState(Info, AResponse)
    else if (APath = '/api/list') and (AMethod = 'GET') then
      HandleList(ARequest, Info, AResponse)
    else if (APath = '/api/mkdir') and (AMethod = 'POST') then
      HandleSimpleFileOp(ARequest, Info, AResponse, C_FT_OP_MKDIR, '创建目录')
    else if (APath = '/api/remove') and (AMethod = 'POST') then
      HandleSimpleFileOp(ARequest, Info, AResponse, C_FT_OP_REMOVE, '删除')
    else if (APath = '/api/rename') and (AMethod = 'POST') then
      HandleSimpleFileOp(ARequest, Info, AResponse, C_FT_OP_RENAME, '重命名')
    else if (APath = '/api/stat') and (AMethod = 'POST') then
      HandleSimpleFileOp(ARequest, Info, AResponse, C_FT_OP_STAT, '查询')
    else if (APath = '/api/hash') and (AMethod = 'POST') then
      HandleHash(ARequest, Info, AResponse)
    else if (APath = '/api/upload/begin') and (AMethod = 'POST') then
      HandleUploadBegin(ARequest, Info, AResponse)
    else if (APath = '/api/upload/chunk') and (AMethod = 'POST') then
      HandleUploadChunk(ARequest, Info, AResponse)
    else if (APath = '/api/upload/commit') and (AMethod = 'POST') then
      HandleUploadCommit(ARequest, Info, AResponse, False)
    else if (APath = '/api/upload/abort') and (AMethod = 'POST') then
      HandleUploadCommit(ARequest, Info, AResponse, True)
    else if (APath = '/api/download/begin') and (AMethod = 'POST') then
      HandleDownloadBegin(ARequest, Info, AResponse)
    else if (APath = '/api/download/chunk') and (AMethod = 'GET') then
      HandleDownloadChunk(ARequest, Info, AResponse)
    else if (APath = '/api/download/end') and (AMethod = 'POST') then
      HandleDownloadEnd(ARequest, Info, AResponse)
    else
      SendJsonError(AResponse, 404, C_FT_E_NOT_FOUND, '未知接口: ' + APath);
  except
    on E: Exception do
      SendJsonError(AResponse, 500, C_FT_E_INTERNAL,
        FTSanitizeMessage('服务端异常: ' + E.Message, FService.Config.RootDir));
  end;
end;

// ---------------------------------------------------------------------------
// Public meta / auth
// ---------------------------------------------------------------------------
procedure TFTWebServer.HandlePublicMeta(AResponse: TFPHTTPConnectionResponse);
var
  Obj: TJSONObject;
begin
  Obj := MakeOkJson;
  Obj.Add('label', FService.Config.LabelName);
  Obj.Add('app', C_FT_APP_DEFAULT);
  Obj.Add('version', C_ZFT_WEB_VERSION);
  Obj.Add('protocol', C_FT_PROTOCOL_VERSION);
  Obj.Add('readonly', FService.Config.ReadOnly);
  Obj.Add('chunkSize', FService.Config.ChunkSize);
  SendJsonObj(AResponse, 200, Obj);
end;

procedure TFTWebServer.HandleChallenge(AResponse: TFPHTTPConnectionResponse);
var
  Req: TFTRequest;
  Resp: TFTResponse;
  Obj: TJSONObject;
begin
  Req := NewFTRequest(C_FT_OP_CHALLENGE);
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  Obj := MakeOkJson;
  Obj.Add('nonce', Resp.Nonce);
  Obj.Add('app', C_FT_APP_DEFAULT);
  Obj.Add('iterations', C_FT_AUTH_ITERS);
  Obj.Add('salt', C_FT_AUTH_SALT);
  Obj.Add('label', FService.Config.LabelName);
  Obj.Add('readonly', FService.Config.ReadOnly);
  Obj.Add('version', C_ZFT_WEB_VERSION);
  SendJsonObj(AResponse, 200, Obj);
end;

procedure TFTWebServer.HandleLogin(ARequest: TFPHTTPConnectionRequest;
  AResponse: TFPHTTPConnectionResponse);
var
  Obj: TJSONObject;
  User, Nonce, Proof, Token: string;
  Resp: TFTResponse;
  Session: TFTWebSession;
  OutObj: TJSONObject;
  Cookie: string;
begin
  Obj := ParseJsonObject(ARequest);
  if Obj = nil then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '请求体必须是 JSON 对象');
    Exit;
  end;
  try
    User := Trim(JsonGetStr(Obj, 'user', 'user'));
    if User = '' then User := 'user';
    Nonce := JsonGetStr(Obj, 'nonce');
    Proof := JsonGetStr(Obj, 'proof');
  finally
    Obj.Free;
  end;
  if (Nonce = '') or (Proof = '') then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '缺少挑战 Nonce 或证明');
    Exit;
  end;
  if not AuthenticatePasswordProof(User, Nonce, Proof, Resp) then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  Token := Resp.Session;
  Session := CreateSession(Token, User);
  Cookie := Format('%s=%s; Path=/; Max-Age=%d; HttpOnly; SameSite=Strict',
    [C_ZFT_WEB_COOKIE, Session.Id, C_ZFT_WEB_SESSION_TTL_MS div 1000]);
  AResponse.SetCustomHeader('Set-Cookie', Cookie);
  OutObj := MakeOkJson;
  OutObj.Add('user', User);
  if Trim(Resp.Text) <> '' then
    OutObj.Add('label', Resp.Text)
  else
    OutObj.Add('label', FService.Config.LabelName);
  OutObj.Add('app', C_FT_APP_DEFAULT);
  OutObj.Add('version', C_ZFT_WEB_VERSION);
  OutObj.Add('readonly', FService.Config.ReadOnly);
  OutObj.Add('chunkSize', FService.Config.ChunkSize);
  OutObj.Add('expiresIn', C_ZFT_WEB_SESSION_TTL_MS div 1000);
  SendJsonObj(AResponse, 200, OutObj);
end;

procedure TFTWebServer.HandleSessionInfo(const Info: TFTWebSessionInfo;
  AResponse: TFPHTTPConnectionResponse);
var
  Obj: TJSONObject;
  ExpiresIn: Int64;
begin
  Obj := MakeOkJson;
  Obj.Add('user', Info.User);
  Obj.Add('label', FService.Config.LabelName);
  Obj.Add('app', C_FT_APP_DEFAULT);
  Obj.Add('version', C_ZFT_WEB_VERSION);
  Obj.Add('readonly', FService.Config.ReadOnly);
  Obj.Add('chunkSize', FService.Config.ChunkSize);
  ExpiresIn := (Info.ExpireTick - NowTick) div 1000;
  if ExpiresIn < 0 then ExpiresIn := 0;
  Obj.Add('expiresIn', ExpiresIn);
  SendJsonObj(AResponse, 200, Obj);
end;

procedure TFTWebServer.HandleLogout(const Info: TFTWebSessionInfo;
  AResponse: TFPHTTPConnectionResponse);
var
  Obj: TJSONObject;
begin
  DropSessionById(Info.Id, True);
  AResponse.SetCustomHeader('Set-Cookie',
    C_ZFT_WEB_COOKIE + '=; Path=/; Max-Age=0; HttpOnly; SameSite=Strict');
  Obj := MakeOkJson;
  SendJsonObj(AResponse, 200, Obj);
end;

procedure TFTWebServer.HandleState(const Info: TFTWebSessionInfo;
  AResponse: TFPHTTPConnectionResponse);
var
  Obj, Stats: TJSONObject;
begin
  Obj := MakeOkJson;
  Obj.Add('label', FService.Config.LabelName);
  Obj.Add('app', C_FT_APP_DEFAULT);
  Obj.Add('version', C_ZFT_WEB_VERSION);
  Obj.Add('readonly', FService.Config.ReadOnly);
  Obj.Add('chunkSize', FService.Config.ChunkSize);
  Stats := TJSONObject.Create;
  Stats.Add('calls', FService.CallCount);
  Stats.Add('auths', FService.AuthCount);
  Stats.Add('bytesUp', FService.BytesUp);
  Stats.Add('bytesDown', FService.BytesDown);
  Obj.Add('stats', Stats);
  SendJsonObj(AResponse, 200, Obj);
end;

// ---------------------------------------------------------------------------
// File operations
// ---------------------------------------------------------------------------
procedure TFTWebServer.HandleList(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
var
  Req: TFTRequest;
  Resp: TFTResponse;
  Obj, EntryObj: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
begin
  Req := MakeServiceRequest(C_FT_OP_LIST, Info.ServiceToken);
  Req.Path := QueryValue(ARequest, 'path');
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  Obj := MakeOkJson;
  Obj.Add('path', Resp.Path);
  Arr := TJSONArray.Create;
  for I := 0 to High(Resp.Entries) do
  begin
    EntryObj := TJSONObject.Create;
    EntryObj.Add('name', Resp.Entries[I].Name);
    EntryObj.Add('isDir', Resp.Entries[I].IsDir);
    EntryObj.Add('size', Resp.Entries[I].Size);
    EntryObj.Add('mtime', Resp.Entries[I].MTimeUnix);
    Arr.Add(EntryObj);
  end;
  Obj.Add('entries', Arr);
  SendJsonObj(AResponse, 200, Obj);
end;

procedure TFTWebServer.HandleSimpleFileOp(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse;
  const AOp, ALabel: string);
var
  Obj: TJSONObject;
  Req: TFTRequest;
  Resp: TFTResponse;
  Path1, Path2: string;
  Recursive: Boolean;
  OutObj: TJSONObject;
begin
  Obj := ParseJsonObject(ARequest);
  if Obj = nil then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '请求体必须是 JSON 对象');
    Exit;
  end;
  try
    Path1 := JsonGetStr(Obj, 'path');
    Path2 := JsonGetStr(Obj, 'path2');
    Recursive := JsonGetBool(Obj, 'recursive', False);
  finally
    Obj.Free;
  end;
  Req := MakeServiceRequest(AOp, Info.ServiceToken);
  Req.Path := Path1;
  Req.Path2 := Path2;
  if Recursive then
    Req.Flags := C_FT_FLAG_RECURSIVE;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  OutObj := MakeOkJson;
  OutObj.Add('path', Resp.Path);
  OutObj.Add('text', Resp.Text);
  if Resp.Size > 0 then OutObj.Add('size', Resp.Size);
  SendJsonObj(AResponse, 200, OutObj);
end;

procedure TFTWebServer.HandleHash(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
var
  Obj, OutObj: TJSONObject;
  Req: TFTRequest;
  Resp: TFTResponse;
  Path1: string;
begin
  Obj := ParseJsonObject(ARequest);
  if Obj = nil then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '请求体必须是 JSON 对象');
    Exit;
  end;
  try
    Path1 := JsonGetStr(Obj, 'path');
  finally
    Obj.Free;
  end;
  Req := MakeServiceRequest(C_FT_OP_HASH, Info.ServiceToken);
  Req.Path := Path1;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  OutObj := MakeOkJson;
  OutObj.Add('path', Resp.Path);
  OutObj.Add('sha256', Resp.SHA256);
  OutObj.Add('size', Resp.Size);
  SendJsonObj(AResponse, 200, OutObj);
end;

procedure TFTWebServer.HandleUploadBegin(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
var
  Obj, OutObj: TJSONObject;
  Req: TFTRequest;
  Resp: TFTResponse;
  TargetPath, Sha: string;
  FileSize: Int64;
  Overwrite, Resume: Boolean;
  Flags: Int64;
begin
  Obj := ParseJsonObject(ARequest);
  if Obj = nil then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '请求体必须是 JSON 对象');
    Exit;
  end;
  try
    TargetPath := JsonGetStr(Obj, 'path');
    FileSize := JsonGetInt(Obj, 'size', -1);
    Sha := LowerCase(Trim(JsonGetStr(Obj, 'sha256')));
    Overwrite := JsonGetBool(Obj, 'overwrite', False);
    Resume := JsonGetBool(Obj, 'resume', True);
  finally
    Obj.Free;
  end;
  Flags := 0;
  if Overwrite then Flags := Flags or C_FT_FLAG_OVERWRITE;
  if Resume then Flags := Flags or C_FT_FLAG_RESUME;
  Req := MakeServiceRequest(C_FT_OP_UPLOAD_BEGIN, Info.ServiceToken);
  Req.Path := TargetPath;
  Req.Size := FileSize;
  Req.SHA256 := Sha;
  Req.Flags := Flags;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  OutObj := MakeOkJson;
  OutObj.Add('uploadId', Resp.Text);
  OutObj.Add('path', Resp.Path);
  OutObj.Add('offset', Resp.Offset);
  OutObj.Add('size', Resp.Size);
  OutObj.Add('chunkSize', Resp.ChunkSize);
  OutObj.Add('sha256', Resp.SHA256);
  SendJsonObj(AResponse, 200, OutObj);
end;

procedure TFTWebServer.HandleUploadChunk(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
var
  UploadId, RemotePath, AAD: string;
  Index, Offset, N: Int64;
  Plain, Envelope: TFTBytes;
  Req: TFTRequest;
  Resp: TFTResponse;
  OutObj: TJSONObject;
  RawBody: RawByteString;
begin
  UploadId := Trim(QueryValue(ARequest, 'uploadId'));
  RemotePath := QueryValue(ARequest, 'path');
  if (UploadId = '') or (RemotePath = '') or
    (not ReadCoinInt64(QueryValue(ARequest, 'index'), Index)) or
    (not ReadCoinInt64(QueryValue(ARequest, 'offset'), Offset)) then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, 'uploadId、path、index、offset 参数不完整');
    Exit;
  end;
  RawBody := ARequest.Content;
  N := Length(RawBody);
  if N <= 0 then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '不允许发送空分块');
    Exit;
  end;
  if N > FService.Config.ChunkSize then
  begin
    SendJsonError(AResponse, 413, C_FT_E_TOO_LARGE, '分块超过服务端允许的大小');
    Exit;
  end;
  SetLength(Plain, N);
  Move(RawBody[1], Plain[0], N);
  AAD := FTUploadAAD(UploadId, Index, Offset, N, RemotePath);
  Envelope := SealPayload(Plain, Info.EncKey, Info.MacKey, AAD);
  Req := MakeServiceRequest(C_FT_OP_UPLOAD_CHUNK, Info.ServiceToken);
  Req.Name := UploadId;
  Req.Index := Index;
  Req.Offset := Offset;
  Req.Size := N;
  Req.Payload := Envelope;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  OutObj := MakeOkJson;
  OutObj.Add('offset', Resp.Offset);
  OutObj.Add('size', Resp.Size);
  OutObj.Add('index', Resp.Value);
  SendJsonObj(AResponse, 200, OutObj);
end;

procedure TFTWebServer.HandleUploadCommit(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse;
  AAbort: Boolean);
var
  Obj, OutObj: TJSONObject;
  UploadId: string;
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  Obj := ParseJsonObject(ARequest);
  if Obj = nil then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '请求体必须是 JSON 对象');
    Exit;
  end;
  try
    UploadId := Trim(JsonGetStr(Obj, 'uploadId'));
  finally
    Obj.Free;
  end;
  if UploadId = '' then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '缺少 uploadId');
    Exit;
  end;
  if AAbort then
    Req := MakeServiceRequest(C_FT_OP_UPLOAD_ABORT, Info.ServiceToken)
  else
    Req := MakeServiceRequest(C_FT_OP_UPLOAD_COMMIT, Info.ServiceToken);
  Req.Name := UploadId;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  OutObj := MakeOkJson;
  OutObj.Add('path', Resp.Path);
  OutObj.Add('sha256', Resp.SHA256);
  OutObj.Add('size', Resp.Size);
  SendJsonObj(AResponse, 200, OutObj);
end;

procedure TFTWebServer.HandleDownloadBegin(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
var
  Obj, OutObj: TJSONObject;
  Req: TFTRequest;
  Resp: TFTResponse;
  TargetPath: string;
begin
  Obj := ParseJsonObject(ARequest);
  if Obj = nil then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '请求体必须是 JSON 对象');
    Exit;
  end;
  try
    TargetPath := JsonGetStr(Obj, 'path');
  finally
    Obj.Free;
  end;
  Req := MakeServiceRequest(C_FT_OP_DOWNLOAD_BEGIN, Info.ServiceToken);
  Req.Path := TargetPath;
  Req.Offset := 0;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  OutObj := MakeOkJson;
  OutObj.Add('downloadId', Resp.Text);
  OutObj.Add('path', Resp.Path);
  OutObj.Add('size', Resp.Size);
  OutObj.Add('chunkSize', Resp.ChunkSize);
  OutObj.Add('sha256', Resp.SHA256);
  SendJsonObj(AResponse, 200, OutObj);
end;

procedure TFTWebServer.HandleDownloadChunk(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
var
  DownloadId, AAD: string;
  Index: Int64;
  Req: TFTRequest;
  Resp: TFTResponse;
  Plain: TFTBytes;
  MS: TMemoryStream;
begin
  DownloadId := Trim(QueryValue(ARequest, 'downloadId'));
  if (DownloadId = '') or
    (not ReadCoinInt64(QueryValue(ARequest, 'index'), Index)) then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, 'downloadId、index 参数不完整');
    Exit;
  end;
  Req := MakeServiceRequest(C_FT_OP_DOWNLOAD_CHUNK, Info.ServiceToken);
  Req.Name := DownloadId;
  Req.Index := Index;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  AAD := FTDownloadAAD(DownloadId, Index, Resp.Offset, Resp.Size);
  if not OpenPayload(Resp.Payload, Info.EncKey, Info.MacKey, AAD, Plain) then
  begin
    SendJsonError(AResponse, 500, C_FT_E_BAD_TAG, '解密下载分块失败');
    Exit;
  end;
  MS := TMemoryStream.Create;
  if Length(Plain) > 0 then
    MS.WriteBuffer(Plain[0], Length(Plain));
  MS.Position := 0;
  AResponse.Code := 200;
  AResponse.ContentType := 'application/octet-stream';
  AResponse.ContentLength := MS.Size;
  AResponse.SetCustomHeader('X-ZFT-Offset', IntToStr(Resp.Offset));
  AResponse.SetCustomHeader('X-ZFT-Size', IntToStr(Resp.Size));
  AResponse.ContentStream := MS;
  AResponse.FreeContentStream := True;
end;

procedure TFTWebServer.HandleDownloadEnd(ARequest: TFPHTTPConnectionRequest;
  const Info: TFTWebSessionInfo; AResponse: TFPHTTPConnectionResponse);
var
  Obj, OutObj: TJSONObject;
  DownloadId: string;
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  Obj := ParseJsonObject(ARequest);
  if Obj = nil then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '请求体必须是 JSON 对象');
    Exit;
  end;
  try
    DownloadId := Trim(JsonGetStr(Obj, 'downloadId'));
  finally
    Obj.Free;
  end;
  if DownloadId = '' then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_REQUEST, '缺少 downloadId');
    Exit;
  end;
  Req := MakeServiceRequest(C_FT_OP_DOWNLOAD_END, Info.ServiceToken);
  Req.Name := DownloadId;
  Resp := FService.HandleRequest(Req);
  if not Resp.Ok then
  begin
    SendServiceError(AResponse, Resp);
    Exit;
  end;
  OutObj := MakeOkJson;
  SendJsonObj(AResponse, 200, OutObj);
end;

// ---------------------------------------------------------------------------
// Client downloads
// ---------------------------------------------------------------------------
procedure TFTWebServer.HandleClientsList(AResponse: TFPHTTPConnectionResponse);
var
  Obj, Item: TJSONObject;
  Arr: TJSONArray;
  SR: TSearchRec;
  Full: string;
  Size: Int64;
  MTime: Int64;
begin
  Obj := MakeOkJson;
  Arr := TJSONArray.Create;
  if DirectoryExists(FClientDir) then
  begin
    if FindFirst(IncludeTrailingPathDelimiter(FClientDir) + '*', faAnyFile, SR) = 0 then
    try
      repeat
        if (SR.Name = '.') or (SR.Name = '..') then Continue;
        Full := IncludeTrailingPathDelimiter(FClientDir) + SR.Name;
        if DirectoryExists(Full) then Continue;
        if IsLinkFile(Full) then Continue;
        if not FileExists(Full) then Continue;
        Size := SR.Size;
        MTime := DateTimeToUnix(FileDateToDateTime(SR.Time));
        Item := TJSONObject.Create;
        Item.Add('name', SR.Name);
        Item.Add('size', Size);
        Item.Add('mtime', MTime);
        Arr.Add(Item);
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
  end;
  Obj.Add('clients', Arr);
  SendJsonObj(AResponse, 200, Obj);
end;

procedure TFTWebServer.ServeClientFile(const ARawName: string;
  ARequest: TFPHTTPConnectionRequest; AResponse: TFPHTTPConnectionResponse);
var
  Name, Full, RootPrefix: string;
  FS: TFileStream;
begin
  if not SafeClientName(ARawName, Name) then
  begin
    SendJsonError(AResponse, 400, C_FT_E_BAD_PATH, '非法客户端文件名');
    Exit;
  end;
  Full := ExpandFileName(IncludeTrailingPathDelimiter(FClientDir) + Name);
  RootPrefix := IncludeTrailingPathDelimiter(ExpandFileName(FClientDir));
  if Pos(RootPrefix, Full) <> 1 then
  begin
    SendJsonError(AResponse, 403, C_FT_E_FORBIDDEN, '路径越界');
    Exit;
  end;
  if IsLinkFile(Full) or (not FileExists(Full)) then
  begin
    SendJsonError(AResponse, 404, C_FT_E_NOT_FOUND, '客户端文件不存在');
    Exit;
  end;
  try
    FS := TFileStream.Create(Full, fmOpenRead or fmShareDenyNone);
  except
    on E: Exception do
    begin
      SendJsonError(AResponse, 500, C_FT_E_IO, '无法打开客户端文件');
      Exit;
    end;
  end;
  AResponse.Code := 200;
  AResponse.ContentType := 'application/octet-stream';
  if FS.Size <= High(Integer) then
    AResponse.ContentLength := FS.Size;
  AResponse.SetCustomHeader('Content-Disposition',
    'attachment; filename="' + StringReplace(Name, '"', '', [rfReplaceAll]) + '"');
  AResponse.SetCustomHeader('Cache-Control', 'no-cache');
  AResponse.ContentStream := FS;
  AResponse.FreeContentStream := True;
end;

end.