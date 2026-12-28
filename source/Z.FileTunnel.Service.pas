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
unit Z.FileTunnel.Service;

// zFileTunnel-LF server-side service. Transport-independent: requests arrive
// as decoded TFTRequest records (from LingoFuse or an in-process test) and
// are answered with TFTResponse records.
//
// Security model:
//   * every path is converted to a relative POSIX-style path, rejecting
//     absolute paths, drive letters, "..", Windows device names and
//     reparse points / symbolic links;
//   * all filesystem work happens under one sandbox root;
//   * auth is a one-time challenge + HMAC-SHA256 proof derived from the
//     shared password (the password itself never crosses the wire);
//   * upload/download chunk payloads are sealed with AES-256-CBC +
//     HMAC-SHA256 using a key derived from the password and session token.

{$DEFINE FPC_DELPHI_MODE}
{$I Z.Define.inc}

interface

uses
  SysUtils, Classes, Z.Core,
  Z.FileTunnel.Crypto, Z.FileTunnel.Protocol;

const
  C_FT_SESSION_TTL_MS = 8 * 60 * 60 * 1000;
  C_FT_CHALLENGE_TTL_MS = 60 * 1000;
  C_FT_TRANSFER_IDLE_MS = 30 * 60 * 1000;
  C_FT_MAX_PENDING_CHALLENGES = 256;

type
  TFTServiceConfig = record
    RootDir: string;
    LabelName: string;
    ReadOnly: Boolean;
    ChunkSize: Int64;
    Password: string;
  end;

  TFTConnectInfo = class
  public
    Token: string;
    User: string;
    AuthKey: TFTBytes;
    EncKey: TFTBytes;
    MacKey: TFTBytes;
    LastSeenTick: Int64;
    constructor Create(const AToken, AUser: string; const AAuthKey: TFTBytes);
    destructor Destroy; override;
  end;

  TFTChallengeRec = class
  public
    ExpireTick: Int64;
  end;

  TFTUploadSession = class
  public
    Id: string;
    OwnerToken: string;
    User: string;
    RemotePath: string;
    FullTarget: string;
    TempPath: string;
    ExpectedSHA256: string;
    Size: Int64;
    ChunkSize: Int64;
    NextOffset: Int64;
    Overwrite: Boolean;
    LastTick: Int64;
    destructor Destroy; override;
  end;

  TFTDownloadSession = class
  public
    Id: string;
    OwnerToken: string;
    User: string;
    RemotePath: string;
    FullPath: string;
    SHA256: string;
    FileSize: Int64;
    ChunkSize: Int64;
    LastTick: Int64;
    destructor Destroy; override;
  end;

  TFileTunnelService = class
  private
    FConfig: TFTServiceConfig;
    FLock: TCritical;
    FAuthKey: TFTBytes;
    FConnects: TStringList;
    FChallenges: TStringList;
    FUploads: TStringList;
    FDownloads: TStringList;
    FStartedTick: Int64;
    FCallCount: Int64;
    FAuthCount: Int64;
    FBytesUp: Int64;
    FBytesDown: Int64;
    function NextTick: Int64;
    procedure CleanupExpired;
    function NormalizeRel(const Raw: string; out Rel: string): Boolean;
    function PathIsInsideRoot(const Full: string): Boolean;
    function ResolveSafePath(const Raw: string; out FullPath, Rel: string;
      out ErrCode, ErrMsg: string): Boolean;
    function CheckNoReparseComponents(const Rel: string): Boolean;
    function HandlePing(const Req: TFTRequest): TFTResponse;
    function HandleChallenge(const Req: TFTRequest): TFTResponse;
    function HandleAuth(const Req: TFTRequest): TFTResponse;
    function HandleLogout(const Req: TFTRequest): TFTResponse;
    function RequireSession(const Token: string; out Info: TFTConnectInfo): TFTResponse;
    function HandleList(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleStat(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleMkdir(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleRemove(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleRename(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleHash(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleUploadBegin(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleUploadChunk(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleUploadCommit(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleUploadAbort(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleDownloadBegin(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleDownloadChunk(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function HandleDownloadEnd(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
    function FindConnect(const Token: string): TFTConnectInfo;
    function FindUpload(const Id: string): TFTUploadSession;
    function FindDownload(const Id: string): TFTDownloadSession;
    procedure RemoveUploadAt(Index: Integer; FreeObj: Boolean);
    procedure RemoveDownloadAt(Index: Integer; FreeObj: Boolean);
  public
    constructor Create(const ARootDir, APassword: string;
      AReadOnly: Boolean = False; const ALabel: string = '';
      AChunkSize: Int64 = C_FT_CHUNK_SIZE_DEFAULT);
    destructor Destroy; override;

    // Thread-safe: serializes every operation under one service lock.
    function HandleRequest(const Req: TFTRequest): TFTResponse;
    procedure ResetRuntimeState;

    property Config: TFTServiceConfig read FConfig write FConfig;
    property CallCount: Int64 read FCallCount;
    property AuthCount: Int64 read FAuthCount;
    property BytesUp: Int64 read FBytesUp;
    property BytesDown: Int64 read FBytesDown;
  end;

function FTSanitizeMessage(const Msg, RootDir: string): string;

implementation

uses
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  {$IFNDEF MSWINDOWS}BaseUnix,{$ENDIF}
  DateUtils, Math;

constructor TFTConnectInfo.Create(const AToken, AUser: string; const AAuthKey: TFTBytes);
begin
  inherited Create;
  Token := AToken;
  User := AUser;
  AuthKey := AAuthKey;
  EncKey := DeriveEncKey(AAuthKey, AToken);
  MacKey := DeriveMacKey(AAuthKey, AToken);
  LastSeenTick := GetTimeTick();
end;

destructor TFTConnectInfo.Destroy;
begin
  Token := '';
  User := '';
  AuthKey := nil; EncKey := nil; MacKey := nil;
  inherited Destroy;
end;

destructor TFTUploadSession.Destroy;
begin
  Id := ''; OwnerToken := ''; User := ''; RemotePath := '';
  FullTarget := ''; TempPath := ''; ExpectedSHA256 := '';
  inherited Destroy;
end;

destructor TFTDownloadSession.Destroy;
begin
  Id := ''; OwnerToken := ''; User := ''; RemotePath := '';
  FullPath := ''; SHA256 := '';
  inherited Destroy;
end;

function FTSanitizeMessage(const Msg, RootDir: string): string;
begin
  Result := Msg;
  if (RootDir <> '') and (Pos(LowerCase(RootDir), LowerCase(Result)) > 0) then
    Result := StringReplace(Result, RootDir, '<root>', [rfReplaceAll, rfIgnoreCase]);
end;

function TFTIsReparsePoint(const Full: string): Boolean;
{$IFDEF MSWINDOWS}
var
  Attr: LongWord;
  W: UnicodeString;
begin
  W := Full;
  Attr := GetFileAttributesW(PWideChar(W));
  if Attr = LongWord($FFFFFFFF) then Exit(False);
  Result := (Attr and $400) <> 0; // FILE_ATTRIBUTE_REPARSE_POINT
end;
{$ELSE}
var
  St: Stat;
begin
  if fpLStat(PChar(Full), St) <> 0 then Exit(False);
  Result := (St.st_mode and S_IFMT) = S_IFLNK;
end;
{$ENDIF}

function FTIsReservedDeviceName(const Part: string): Boolean;
var
  Base: string;
  P: Integer;
begin
  Base := UpperCase(Part);
  P := Pos('.', Base);
  if P > 0 then Base := Copy(Base, 1, P - 1);
  Result := (Base = 'CON') or (Base = 'PRN') or (Base = 'AUX') or (Base = 'NUL');
  if Result then Exit;
  if (Length(Base) = 4) and ((Copy(Base, 1, 3) = 'COM') or (Copy(Base, 1, 3) = 'LPT')) and
    (Base[4] >= '1') and (Base[4] <= '9') then
    Result := True;
end;

function TFTGetPathInfo(const Full: string; out IsDir: Boolean; out Size: Int64;
  out MTimeUnix: Int64): Boolean;
var
  SR: TSearchRec;
begin
  Result := False;
  IsDir := False;
  Size := 0;
  MTimeUnix := 0;
  if FindFirst(Full, faAnyFile, SR) <> 0 then Exit;
  try
    IsDir := (SR.Attr and faDirectory) <> 0;
    if not IsDir then Size := SR.Size else Size := 0;
    MTimeUnix := DateTimeToUnix(FileDateToDateTime(SR.Time));
    Result := True;
  finally
    SysUtils.FindClose(SR);
  end;
end;

function CompareEntries(const A, B: TFTEntry): Integer;
var
  LA, LB: string;
begin
  if A.IsDir <> B.IsDir then
  begin
    if A.IsDir then Exit(-1);
    Exit(1);
  end;
  LA := LowerCase(A.Name);
  LB := LowerCase(B.Name);
  Result := CompareStr(LA, LB);
  if Result = 0 then
    Result := CompareStr(A.Name, B.Name);
end;

procedure SortEntries(var Entries: TFTEntries; L, R: Integer);
var
  I, J: Integer;
  Pivot, Temp: TFTEntry;
begin
  if L >= R then Exit;
  I := L;
  J := R;
  Pivot := Entries[(L + R) div 2];
  repeat
    while CompareEntries(Entries[I], Pivot) < 0 do Inc(I);
    while CompareEntries(Entries[J], Pivot) > 0 do Dec(J);
    if I <= J then
    begin
      if I < J then
      begin
        Temp := Entries[I];
        Entries[I] := Entries[J];
        Entries[J] := Temp;
      end;
      Inc(I);
      Dec(J);
    end;
  until I > J;
  if L < J then SortEntries(Entries, L, J);
  if I < R then SortEntries(Entries, I, R);
end;

function TFileTunnelService.NextTick: Int64;
begin
  Result := GetTimeTick();
end;

constructor TFileTunnelService.Create(const ARootDir, APassword: string;
  AReadOnly: Boolean; const ALabel: string; AChunkSize: Int64);
var
  Root: string;
begin
  inherited Create;
  if Trim(APassword) = '' then
    raise Exception.Create('server password must not be empty');
  Root := Trim(ARootDir);
  if Root = '' then
    Root := GetCurrentDir;
  Root := ExpandFileName(Root);
  Root := ExcludeTrailingPathDelimiter(Root);
  if Root = '' then Root := PathDelim;
  if not ForceDirectories(Root) then
    raise Exception.Create('cannot create or access the service root directory');
  FConfig.RootDir := Root;
  FConfig.Password := APassword;
  FConfig.ReadOnly := AReadOnly;
  if Trim(ALabel) = '' then
  begin
    FConfig.LabelName := ExtractFileName(Root);
    if FConfig.LabelName = '' then FConfig.LabelName := 'root';
  end
  else
    FConfig.LabelName := Trim(ALabel);
  if AChunkSize < 64 * 1024 then AChunkSize := 64 * 1024;
  if AChunkSize > C_FT_CHUNK_SIZE_MAX then AChunkSize := C_FT_CHUNK_SIZE_MAX;
  FConfig.ChunkSize := AChunkSize;
  FLock := TCritical.Create;
  FAuthKey := DeriveAuthKey(APassword, C_FT_APP_DEFAULT);
  FConnects := TStringList.Create;
  FChallenges := TStringList.Create;
  FUploads := TStringList.Create;
  FDownloads := TStringList.Create;
  FStartedTick := NextTick;
  FCallCount := 0;
  FAuthCount := 0;
  FBytesUp := 0;
  FBytesDown := 0;
end;

destructor TFileTunnelService.Destroy;
var
  I: Integer;
begin
  if FLock <> nil then FLock.Enter;
  try
    if FDownloads <> nil then
    begin
      for I := 0 to FDownloads.Count - 1 do FDownloads.Objects[I].Free;
      FDownloads.Clear;
      FreeAndNil(FDownloads);
    end;
    if FUploads <> nil then
    begin
      for I := 0 to FUploads.Count - 1 do FUploads.Objects[I].Free;
      FUploads.Clear;
      FreeAndNil(FUploads);
    end;
    if FConnects <> nil then
    begin
      for I := 0 to FConnects.Count - 1 do FConnects.Objects[I].Free;
      FConnects.Clear;
      FreeAndNil(FConnects);
    end;
    if FChallenges <> nil then
    begin
      for I := 0 to FChallenges.Count - 1 do FChallenges.Objects[I].Free;
      FChallenges.Clear;
      FreeAndNil(FChallenges);
    end;
  finally
    if FLock <> nil then FLock.Leave;
    if FLock <> nil then DisposeObject(FLock);
    FLock := nil;
  end;
  FAuthKey := nil;
  inherited Destroy;
end;

procedure TFileTunnelService.ResetRuntimeState;
var
  I: Integer;
begin
  FLock.Enter;
  try
    for I := 0 to FDownloads.Count - 1 do FDownloads.Objects[I].Free;
    FDownloads.Clear;
    for I := 0 to FUploads.Count - 1 do FUploads.Objects[I].Free;
    FUploads.Clear;
    for I := 0 to FConnects.Count - 1 do FConnects.Objects[I].Free;
    FConnects.Clear;
    for I := 0 to FChallenges.Count - 1 do FChallenges.Objects[I].Free;
    FChallenges.Clear;
  finally
    FLock.Leave;
  end;
end;

procedure TFileTunnelService.CleanupExpired;
var
  NowTick: Int64;
  I: Integer;
  Obj: TObject;
begin
  NowTick := NextTick;
  for I := FChallenges.Count - 1 downto 0 do
  begin
    Obj := FChallenges.Objects[I];
    if (Obj = nil) or (TFTChallengeRec(Obj).ExpireTick <= NowTick) then
    begin
      Obj.Free;
      FChallenges.Delete(I);
    end;
  end;
  for I := FConnects.Count - 1 downto 0 do
  begin
    if TFTConnectInfo(FConnects.Objects[I]).LastSeenTick + C_FT_SESSION_TTL_MS <= NowTick then
    begin
      FConnects.Objects[I].Free;
      FConnects.Delete(I);
    end;
  end;
  for I := FUploads.Count - 1 downto 0 do
  begin
    if TFTUploadSession(FUploads.Objects[I]).LastTick + C_FT_TRANSFER_IDLE_MS <= NowTick then
    begin
      FUploads.Objects[I].Free;
      FUploads.Delete(I);
    end;
  end;
  for I := FDownloads.Count - 1 downto 0 do
  begin
    if TFTDownloadSession(FDownloads.Objects[I]).LastTick + C_FT_TRANSFER_IDLE_MS <= NowTick then
    begin
      FDownloads.Objects[I].Free;
      FDownloads.Delete(I);
    end;
  end;
end;

function TFileTunnelService.FindConnect(const Token: string): TFTConnectInfo;
var
  I: Integer;
begin
  Result := nil;
  if Token = '' then Exit;
  for I := 0 to FConnects.Count - 1 do
    if FConnects.Strings[I] = Token then
      Exit(TFTConnectInfo(FConnects.Objects[I]));
end;

function TFileTunnelService.FindUpload(const Id: string): TFTUploadSession;
var
  I: Integer;
begin
  Result := nil;
  if Id = '' then Exit;
  for I := 0 to FUploads.Count - 1 do
    if TFTUploadSession(FUploads.Objects[I]).Id = Id then
      Exit(TFTUploadSession(FUploads.Objects[I]));
end;

function TFileTunnelService.FindDownload(const Id: string): TFTDownloadSession;
var
  I: Integer;
begin
  Result := nil;
  if Id = '' then Exit;
  for I := 0 to FDownloads.Count - 1 do
    if TFTDownloadSession(FDownloads.Objects[I]).Id = Id then
      Exit(TFTDownloadSession(FDownloads.Objects[I]));
end;

procedure TFileTunnelService.RemoveUploadAt(Index: Integer; FreeObj: Boolean);
begin
  if (Index < 0) or (Index >= FUploads.Count) then Exit;
  if FreeObj then FUploads.Objects[Index].Free;
  FUploads.Delete(Index);
end;

procedure TFileTunnelService.RemoveDownloadAt(Index: Integer; FreeObj: Boolean);
begin
  if (Index < 0) or (Index >= FDownloads.Count) then Exit;
  if FreeObj then FDownloads.Objects[Index].Free;
  FDownloads.Delete(Index);
end;

function TFileTunnelService.NormalizeRel(const Raw: string; out Rel: string): Boolean;
var
  S, Part: string;
  I, P: Integer;
begin
  Result := False;
  Rel := '';
  if Length(Raw) > 4096 then Exit;
  if Pos(#0, Raw) > 0 then Exit;
  S := Trim(Raw);
  if S = '' then Exit(True);
  // Reject absolute paths (POSIX '/x' or '\x') before normalizing separators.
  if (S[1] = '/') or (S[1] = '\') then Exit;
  S := StringReplace(S, '\', '/', [rfReplaceAll]);
  I := 1;
  while I <= Length(S) + 1 do
  begin
    P := I;
    while (P <= Length(S)) and (S[P] <> '/') do Inc(P);
    Part := Copy(S, I, P - I);
    if (Part <> '') and (Part <> '.') then
    begin
      if Part = '..' then Exit;
      if Pos(':', Part) > 0 then Exit;
      if Length(Part) > 240 then Exit;
      {$IFDEF MSWINDOWS}
      if (Part[Length(Part)] = '.') or (Part[Length(Part)] = ' ') then Exit;
      if FTIsReservedDeviceName(Part) then Exit;
      {$ENDIF}
      if Rel <> '' then Rel := Rel + '/' + Part else Rel := Part;
    end;
    if P > Length(S) then Break;
    I := P + 1;
  end;
  Result := True;
end;

function TFileTunnelService.PathIsInsideRoot(const Full: string): Boolean;
var
  RootPrefix: string;
begin
  if Full = FConfig.RootDir then Exit(True);
  RootPrefix := IncludeTrailingPathDelimiter(FConfig.RootDir);
  {$IFDEF MSWINDOWS}
  Result := LowerCase(Copy(Full, 1, Length(RootPrefix))) = LowerCase(RootPrefix);
  {$ELSE}
  Result := Copy(Full, 1, Length(RootPrefix)) = RootPrefix;
  {$ENDIF}
end;

function TFileTunnelService.CheckNoReparseComponents(const Rel: string): Boolean;
var
  Cur, Part: string;
  I, P: Integer;
begin
  Result := False;
  Cur := FConfig.RootDir;
  if TFTIsReparsePoint(Cur) then Exit;
  if Rel = '' then Exit(True);
  I := 1;
  while I <= Length(Rel) + 1 do
  begin
    P := I;
    while (P <= Length(Rel)) and (Rel[P] <> '/') do Inc(P);
    Part := Copy(Rel, I, P - I);
    if Part <> '' then
    begin
      Cur := IncludeTrailingPathDelimiter(Cur) + Part;
      if TFTIsReparsePoint(Cur) then Exit;
    end;
    if P > Length(Rel) then Break;
    I := P + 1;
  end;
  Result := True;
end;

function TFileTunnelService.ResolveSafePath(const Raw: string; out FullPath, Rel: string;
  out ErrCode, ErrMsg: string): Boolean;
var
  Combined: string;
begin
  Result := False;
  FullPath := '';
  Rel := '';
  ErrCode := C_FT_E_BAD_PATH;
  ErrMsg := '';
  if not NormalizeRel(Raw, Rel) then
  begin
    ErrMsg := '路径非法：只允许服务根目录内的相对路径';
    Exit;
  end;
  if not CheckNoReparseComponents(Rel) then
  begin
    ErrMsg := '路径包含符号链接或重解析点，已拒绝';
    Exit;
  end;
  Combined := FConfig.RootDir;
  if Rel <> '' then
    Combined := IncludeTrailingPathDelimiter(FConfig.RootDir) +
      StringReplace(Rel, '/', PathDelim, [rfReplaceAll]);
  FullPath := ExpandFileName(Combined);
  if not PathIsInsideRoot(FullPath) then
  begin
    ErrMsg := '路径越出服务根目录，已拒绝';
    Exit;
  end;
  Result := True;
  ErrCode := C_FT_E_OK;
  ErrMsg := '';
end;

function TFileTunnelService.HandleRequest(const Req: TFTRequest): TFTResponse;
var
  Op: string;
  Info: TFTConnectInfo;
begin
  FLock.Enter;
  try
    try
      Inc(FCallCount);
      CleanupExpired;
      Op := LowerCase(Trim(Req.Op));
      if Op = C_FT_OP_PING then Exit(HandlePing(Req));
      if Op = C_FT_OP_CHALLENGE then Exit(HandleChallenge(Req));
      if Op = C_FT_OP_AUTH then Exit(HandleAuth(Req));
      if Op = C_FT_OP_LOGOUT then Exit(HandleLogout(Req));
      if Op = C_FT_OP_LIST then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleList(Req, Info));
      end;
      if Op = C_FT_OP_STAT then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleStat(Req, Info));
      end;
      if Op = C_FT_OP_MKDIR then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleMkdir(Req, Info));
      end;
      if Op = C_FT_OP_REMOVE then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleRemove(Req, Info));
      end;
      if Op = C_FT_OP_RENAME then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleRename(Req, Info));
      end;
      if Op = C_FT_OP_HASH then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleHash(Req, Info));
      end;
      if Op = C_FT_OP_UPLOAD_BEGIN then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleUploadBegin(Req, Info));
      end;
      if Op = C_FT_OP_UPLOAD_CHUNK then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleUploadChunk(Req, Info));
      end;
      if Op = C_FT_OP_UPLOAD_COMMIT then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleUploadCommit(Req, Info));
      end;
      if Op = C_FT_OP_UPLOAD_ABORT then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleUploadAbort(Req, Info));
      end;
      if Op = C_FT_OP_DOWNLOAD_BEGIN then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleDownloadBegin(Req, Info));
      end;
      if Op = C_FT_OP_DOWNLOAD_CHUNK then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleDownloadChunk(Req, Info));
      end;
      if Op = C_FT_OP_DOWNLOAD_END then
      begin
        Result := RequireSession(Req.Session, Info);
        if Info = nil then Exit;
        Exit(HandleDownloadEnd(Req, Info));
      end;
      Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '未知操作: ' + Req.Op);
    except
      on E: Exception do
        Result := FTErrorResponse(C_FT_E_INTERNAL,
          FTSanitizeMessage('服务端异常: ' + E.Message, FConfig.RootDir));
    end;
  finally
    FLock.Leave;
  end;
end;

function TFileTunnelService.HandlePing(const Req: TFTRequest): TFTResponse;
begin
  Result := NewFTResponse;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := 'zFileTunnel-LF/1.0';
  Result.Value := FConfig.ChunkSize;
  Result.Size := 0;
end;

function TFileTunnelService.HandleChallenge(const Req: TFTRequest): TFTResponse;
var
  Nonce: string;
  Rec: TFTChallengeRec;
begin
  if FChallenges.Count >= C_FT_MAX_PENDING_CHALLENGES then
  begin
    // Evict the oldest pending challenge to keep the table bounded.
    if FChallenges.Count > 0 then
    begin
      FChallenges.Objects[0].Free;
      FChallenges.Delete(0);
    end;
  end;
  Nonce := RandomHex(C_FT_NONCE_LEN);
  Rec := TFTChallengeRec.Create;
  Rec.ExpireTick := NextTick() + C_FT_CHALLENGE_TTL_MS;
  FChallenges.AddObject(Nonce, Rec);
  Result := NewFTResponse;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Nonce := Nonce;
  Result.Text := FConfig.LabelName;
  Result.ChunkSize := FConfig.ChunkSize;
  if FConfig.ReadOnly then Result.Value := 1 else Result.Value := 0;
end;

function TFileTunnelService.HandleAuth(const Req: TFTRequest): TFTResponse;
var
  Idx, I: Integer;
  User, Nonce, Expected: string;
  Rec: TFTChallengeRec;
  Token: string;
  Info: TFTConnectInfo;
begin
  Result := NewFTResponse;
  User := Trim(Req.User);
  if User = '' then User := 'user';
  Nonce := LowerCase(Trim(Req.Name));
  if Nonce = '' then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '缺少认证挑战 Nonce');
    Exit;
  end;
  Idx := -1;
  for I := 0 to FChallenges.Count - 1 do
    if FChallenges.Strings[I] = Nonce then
    begin
      Idx := I;
      Break;
    end;
  if Idx < 0 then
  begin
    Result := FTErrorResponse(C_FT_E_AUTH_FAILED, '认证挑战不存在或已使用');
    Exit;
  end;
  Rec := TFTChallengeRec(FChallenges.Objects[Idx]);
  FChallenges.Objects[Idx] := nil;
  FChallenges.Delete(Idx);
  try
    if (Rec = nil) or (Rec.ExpireTick < NextTick()) then
    begin
      Result := FTErrorResponse(C_FT_E_AUTH_FAILED, '认证挑战已过期');
      Exit;
    end;
  finally
    Rec.Free;
  end;
  Expected := ComputeAuthProof(FAuthKey, User, Nonce);
  if not ConstantTimeEqualStrings(LowerCase(Trim(Req.Proof)), Expected) then
  begin
    Result := FTErrorResponse(C_FT_E_AUTH_FAILED, '口令证明不匹配');
    Exit;
  end;
  Token := RandomHex(C_FT_TOKEN_LEN);
  Info := TFTConnectInfo.Create(Token, User, FAuthKey);
  Info.LastSeenTick := NextTick();
  FConnects.AddObject(Token, Info);
  Inc(FAuthCount);
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Session := Token;
  Result.Text := FConfig.LabelName;
  Result.ChunkSize := FConfig.ChunkSize;
  if FConfig.ReadOnly then Result.Value := 1 else Result.Value := 0;
end;

function TFileTunnelService.RequireSession(const Token: string; out Info: TFTConnectInfo): TFTResponse;
begin
  Info := FindConnect(Token);
  if Info = nil then
  begin
    Result := FTErrorResponse(C_FT_E_UNAUTHENTICATED, '会话无效或已过期，请重新认证');
    Exit;
  end;
  Info.LastSeenTick := NextTick();
  Result := NewFTResponse;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
end;

function TFileTunnelService.HandleLogout(const Req: TFTRequest): TFTResponse;
var
  Idx, I: Integer;
begin
  Result := NewFTResponse;
  Idx := -1;
  for I := 0 to FConnects.Count - 1 do
    if FConnects.Strings[I] = Req.Session then
    begin
      Idx := I;
      Break;
    end;
  if Idx >= 0 then
  begin
    FConnects.Objects[Idx].Free;
    FConnects.Delete(Idx);
  end;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
end;

function TFileTunnelService.HandleList(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
var
  Full, Rel, ErrCode, ErrMsg: string;
  SR: TSearchRec;
  IsDir: Boolean;
  Size, MTime: Int64;
  Entry: TFTEntry;
begin
  Result := NewFTResponse;
  if not ResolveSafePath(Req.Path, Full, Rel, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if not TFTGetPathInfo(Full, IsDir, Size, MTime) then
  begin
    Result := FTErrorResponse(C_FT_E_NOT_FOUND, '目录不存在');
    Exit;
  end;
  if not IsDir then
  begin
    Result := FTErrorResponse(C_FT_E_NOT_DIR, '目标不是目录');
    Exit;
  end;
  if FindFirst(IncludeTrailingPathDelimiter(Full) + '*', faAnyFile, SR) = 0 then
  begin
    try
      repeat
        if (SR.Name = '.') or (SR.Name = '..') then Continue;
        Entry.Name := SR.Name;
        Entry.IsDir := (SR.Attr and faDirectory) <> 0;
        if Entry.IsDir then Entry.Size := 0 else Entry.Size := SR.Size;
        Entry.MTimeUnix := DateTimeToUnix(FileDateToDateTime(SR.Time));
        if TFTIsReparsePoint(IncludeTrailingPathDelimiter(Full) + SR.Name) then
          Continue; // never advertise links or junctions
        SetLength(Result.Entries, Length(Result.Entries) + 1);
        Result.Entries[High(Result.Entries)] := Entry;
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
  end;
  if Length(Result.Entries) > 1 then
    SortEntries(Result.Entries, 0, High(Result.Entries));
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := Rel;
  Result.Path := Rel;
  Result.Value := Length(Result.Entries);
end;

function TFileTunnelService.HandleStat(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
var
  Full, Rel, ErrCode, ErrMsg: string;
  IsDir: Boolean;
  Size, MTime: Int64;
begin
  Result := NewFTResponse;
  if not ResolveSafePath(Req.Path, Full, Rel, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if not TFTGetPathInfo(Full, IsDir, Size, MTime) then
  begin
    Result := FTErrorResponse(C_FT_E_NOT_FOUND, '路径不存在');
    Exit;
  end;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := Rel;
  Result.Path := Rel;
  Result.Size := Size;
  Result.Value := MTime;
  if IsDir then Result.Offset := 1 else Result.Offset := 0;
end;

function TFileTunnelService.HandleMkdir(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
var
  Full, Rel, ErrCode, ErrMsg: string;
  IsDir: Boolean;
  Size, MTime: Int64;
begin
  Result := NewFTResponse;
  if FConfig.ReadOnly then
  begin
    Result := FTErrorResponse(C_FT_E_READONLY, '服务处于只读模式，禁止创建目录');
    Exit;
  end;
  if not ResolveSafePath(Req.Path, Full, Rel, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if Rel = '' then
  begin
    Result := FTErrorResponse(C_FT_E_ALREADY_EXISTS, '根目录已存在');
    Exit;
  end;
  if TFTGetPathInfo(Full, IsDir, Size, MTime) then
  begin
    if IsDir then
      Result := FTErrorResponse(C_FT_E_ALREADY_EXISTS, '目录已存在')
    else
      Result := FTErrorResponse(C_FT_E_ALREADY_EXISTS, '同名文件已存在');
    Exit;
  end;
  if not ForceDirectories(Full) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '创建目录失败');
    Exit;
  end;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := Rel;
  Result.Path := Rel;
end;

function DeleteTreeSafe(const Full, RootDir: string; out ErrMsg: string): Boolean;
var
  SR: TSearchRec;
  Child: string;
  IsDir: Boolean;
  Size, MTime: Int64;
begin
  Result := False;
  ErrMsg := '';
  if TFTIsReparsePoint(Full) then
  begin
    ErrMsg := '目录树中含符号链接或重解析点，已拒绝递归删除';
    Exit;
  end;
  if FindFirst(IncludeTrailingPathDelimiter(Full) + '*', faAnyFile, SR) = 0 then
  begin
    try
      repeat
        if (SR.Name = '.') or (SR.Name = '..') then Continue;
        Child := IncludeTrailingPathDelimiter(Full) + SR.Name;
        if TFTIsReparsePoint(Child) then
        begin
          ErrMsg := '目录树中含符号链接或重解析点，已拒绝递归删除';
          Exit;
        end;
        if (SR.Attr and faDirectory) <> 0 then
        begin
          if not DeleteTreeSafe(Child, RootDir, ErrMsg) then Exit;
        end
        else
        begin
          if not SysUtils.DeleteFile(Child) then
          begin
            ErrMsg := '删除文件失败: ' + SR.Name;
            Exit;
          end;
        end;
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
  end;
  if not RemoveDir(Full) then
  begin
    ErrMsg := '删除目录失败';
    Exit;
  end;
  Result := True;
end;

function TFileTunnelService.HandleRemove(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
var
  Full, Rel, ErrCode, ErrMsg: string;
  IsDir: Boolean;
  Size, MTime: Int64;
  Recursive: Boolean;
begin
  Result := NewFTResponse;
  if FConfig.ReadOnly then
  begin
    Result := FTErrorResponse(C_FT_E_READONLY, '服务处于只读模式，禁止删除');
    Exit;
  end;
  if not ResolveSafePath(Req.Path, Full, Rel, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if Rel = '' then
  begin
    Result := FTErrorResponse(C_FT_E_FORBIDDEN, '禁止删除服务根目录');
    Exit;
  end;
  if not TFTGetPathInfo(Full, IsDir, Size, MTime) then
  begin
    Result := FTErrorResponse(C_FT_E_NOT_FOUND, '路径不存在');
    Exit;
  end;
  Recursive := FTFlagsHas(Req.Flags, C_FT_FLAG_RECURSIVE);
  if IsDir then
  begin
    if Recursive then
    begin
      if not DeleteTreeSafe(Full, FConfig.RootDir, ErrMsg) then
      begin
        Result := FTErrorResponse(C_FT_E_IO, ErrMsg);
        Exit;
      end;
    end
    else
    begin
      if not RemoveDir(Full) then
      begin
        Result := FTErrorResponse(C_FT_E_NOT_EMPTY, '目录非空；递归删除需显式 --recursive');
        Exit;
      end;
    end;
  end
  else
  begin
    if not SysUtils.DeleteFile(Full) then
    begin
      Result := FTErrorResponse(C_FT_E_IO, '删除文件失败');
      Exit;
    end;
  end;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := Rel;
  Result.Path := Rel;
end;

function TFileTunnelService.HandleRename(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
var
  FullOld, RelOld, FullNew, RelNew, ErrCode, ErrMsg: string;
  IsDir: Boolean;
  Size, MTime: Int64;
begin
  Result := NewFTResponse;
  if FConfig.ReadOnly then
  begin
    Result := FTErrorResponse(C_FT_E_READONLY, '服务处于只读模式，禁止重命名');
    Exit;
  end;
  if not ResolveSafePath(Req.Path, FullOld, RelOld, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if not ResolveSafePath(Req.Path2, FullNew, RelNew, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if (RelOld = '') or (RelNew = '') then
  begin
    Result := FTErrorResponse(C_FT_E_FORBIDDEN, '禁止重命名服务根目录');
    Exit;
  end;
  if RelOld = RelNew then
  begin
    Result.Ok := True;
    Result.Code := C_FT_E_OK;
    Result.Text := RelNew;
    Result.Path := RelNew;
    Exit;
  end;
  if not TFTGetPathInfo(FullOld, IsDir, Size, MTime) then
  begin
    Result := FTErrorResponse(C_FT_E_NOT_FOUND, '源路径不存在');
    Exit;
  end;
  if TFTGetPathInfo(FullNew, IsDir, Size, MTime) then
  begin
    Result := FTErrorResponse(C_FT_E_ALREADY_EXISTS, '目标路径已存在');
    Exit;
  end;
  // Ensure the destination parent exists and is not a reparse point.
  if not ForceDirectories(ExtractFileDir(FullNew)) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '无法创建目标父目录');
    Exit;
  end;
  if not RenameFile(FullOld, FullNew) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '重命名失败');
    Exit;
  end;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := RelNew;
  Result.Path := RelNew;
end;

function TFileTunnelService.HandleHash(const Req: TFTRequest; Info: TFTConnectInfo): TFTResponse;
var
  Full, Rel, ErrCode, ErrMsg, HashHex: string;
  IsDir: Boolean;
  Size, MTime: Int64;
begin
  Result := NewFTResponse;
  if not ResolveSafePath(Req.Path, Full, Rel, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if not TFTGetPathInfo(Full, IsDir, Size, MTime) then
  begin
    Result := FTErrorResponse(C_FT_E_NOT_FOUND, '文件不存在');
    Exit;
  end;
  if IsDir then
  begin
    Result := FTErrorResponse(C_FT_E_IS_DIR, '目标是目录，不能计算文件哈希');
    Exit;
  end;
  if not SHA256FileHex(Full, HashHex, ErrMsg) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '计算文件哈希失败');
    Exit;
  end;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := Rel;
  Result.Path := Rel;
  Result.SHA256 := HashHex;
  Result.Size := Size;
end;

function TFileTunnelService.HandleUploadBegin(const Req: TFTRequest;
  Info: TFTConnectInfo): TFTResponse;
var
  Full, Rel, ErrCode, ErrMsg, TempPath, ExpectedHash: string;
  IsDir: Boolean;
  Size, MTime: Int64;
  Off, I: Integer;
  S: TFTUploadSession;
  FS: TFileStream;
  ContinuePart: Boolean;
  TmpHashBytes: TFTBytes;
begin
  Result := NewFTResponse;
  if FConfig.ReadOnly then
  begin
    Result := FTErrorResponse(C_FT_E_READONLY, '服务处于只读模式，禁止上传');
    Exit;
  end;
  if not ResolveSafePath(Req.Path, Full, Rel, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if Rel = '' then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_PATH, '上传目标必须是文件路径');
    Exit;
  end;
  if Req.Size < 0 then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '文件大小无效');
    Exit;
  end;
  ExpectedHash := LowerCase(Trim(Req.SHA256));
  if (Length(ExpectedHash) <> 64) or (not HexToBytes(ExpectedHash, TmpHashBytes)) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '必须提供 64 位十六进制 SHA-256');
    Exit;
  end;
  if TFTGetPathInfo(Full, IsDir, Size, MTime) then
  begin
    if IsDir then
    begin
      Result := FTErrorResponse(C_FT_E_IS_DIR, '目标路径是目录');
      Exit;
    end;
    if not FTFlagsHas(Req.Flags, C_FT_FLAG_OVERWRITE) then
    begin
      Result := FTErrorResponse(C_FT_E_ALREADY_EXISTS, '目标文件已存在；覆盖需显式 --overwrite');
      Exit;
    end;
  end;
  if not ForceDirectories(ExtractFileDir(Full)) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '无法创建目标父目录');
    Exit;
  end;
  TempPath := Full + C_FT_SUFFIX_PART;
  if TFTIsReparsePoint(TempPath) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_PATH, '临时文件路径是链接/重解析点');
    Exit;
  end;
  Off := 0;
  ContinuePart := FTFlagsHas(Req.Flags, C_FT_FLAG_RESUME);
  if TFTGetPathInfo(TempPath, IsDir, Size, MTime) then
  begin
    if IsDir then
    begin
      Result := FTErrorResponse(C_FT_E_BAD_STATE, '同名临时目录存在，无法续传');
      Exit;
    end;
    if ContinuePart and (Size <= Req.Size) then
      Off := Size
    else
    begin
      if not SysUtils.DeleteFile(TempPath) then
      begin
        Result := FTErrorResponse(C_FT_E_IO, '无法清理旧临时文件');
        Exit;
      end;
      Off := 0;
    end;
  end;
  try
    if Off = 0 then
    begin
      FS := TFileStream.Create(TempPath, fmCreate);
      FS.Free;
    end;
  except
    on E: Exception do
    begin
      Result := FTErrorResponse(C_FT_E_IO, '无法创建上传临时文件');
      Exit;
    end;
  end;
  S := TFTUploadSession.Create;
  S.Id := RandomHex(16);
  S.OwnerToken := Req.Session;
  S.User := Info.User;
  S.RemotePath := Rel;
  S.FullTarget := Full;
  S.TempPath := TempPath;
  S.ExpectedSHA256 := ExpectedHash;
  S.Size := Req.Size;
  S.ChunkSize := FConfig.ChunkSize;
  S.NextOffset := Off;
  S.Overwrite := FTFlagsHas(Req.Flags, C_FT_FLAG_OVERWRITE);
  S.LastTick := NextTick();
  FUploads.AddObject(S.Id, S);
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := S.Id;
  Result.Path := Rel;
  Result.Offset := Off;
  Result.Size := Req.Size;
  Result.ChunkSize := S.ChunkSize;
  Result.SHA256 := ExpectedHash;
end;

function TFileTunnelService.HandleUploadChunk(const Req: TFTRequest;
  Info: TFTConnectInfo): TFTResponse;
var
  S: TFTUploadSession;
  ExpectedOffset: Int64;
  Plain: TFTBytes;
  FS: TFileStream;
  AAD: string;
  AADLegacy: RawByteString;
  ActualSize: Int64;
begin
  Result := NewFTResponse;
  S := FindUpload(Req.Name);
  if (S = nil) or (S.OwnerToken <> Req.Session) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_STATE, '上传会话不存在或不属于当前会话');
    Exit;
  end;
  if (Req.Index < 0) or (Req.Offset < 0) or (Req.Size < 0) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '分块参数非法');
    Exit;
  end;
  ExpectedOffset := Req.Index * S.ChunkSize;
  if (Req.Offset <> ExpectedOffset) or (Req.Offset <> S.NextOffset) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_OFFSET, '分块偏移不连续或与序号不匹配');
    Exit;
  end;
  if Req.Size > S.ChunkSize then
  begin
    Result := FTErrorResponse(C_FT_E_TOO_LARGE, '分块超过服务端允许的大小');
    Exit;
  end;
  if Req.Offset + Req.Size > S.Size then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '分块超出声明文件大小');
    Exit;
  end;
  if Req.Size = 0 then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '不允许发送空分块');
    Exit;
  end;
  AAD := FTUploadAAD(S.Id, Req.Index, Req.Offset, Req.Size, S.RemotePath);
  if not OpenPayload(Req.Payload, Info.EncKey, Info.MacKey, AAD, Plain) then
  begin
    // Backward compatibility for v5.2.2 native-code-page clients (e.g. the
    // console CLI on a CP936 Windows host) that signed raw native path bytes.
    AADLegacy := FTUploadAADLegacyNative(S.Id, Req.Index, Req.Offset, Req.Size, S.RemotePath);
    if not OpenPayload(Req.Payload, Info.EncKey, Info.MacKey, AADLegacy, Plain) then
    begin
      Result := FTErrorResponse(C_FT_E_BAD_TAG, '分块解密或完整性校验失败');
      Exit;
    end;
  end;
  if Length(Plain) <> Req.Size then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_TAG, '分块解密后长度不匹配');
    Exit;
  end;
  try
    FS := TFileStream.Create(S.TempPath, fmOpenReadWrite or fmShareDenyNone);
    try
      ActualSize := FS.Size;
      if ActualSize <> Req.Offset then
      begin
        Result := FTErrorResponse(C_FT_E_BAD_OFFSET, '临时文件偏移与请求不一致');
        Exit;
      end;
      FS.Position := Req.Offset;
      FS.WriteBuffer(Plain[0], Length(Plain));
      S.NextOffset := Req.Offset + Req.Size;
      S.LastTick := NextTick();
      Inc(FBytesUp, Req.Size);
    finally
      FS.Free;
    end;
  except
    on E: Exception do
    begin
      Result := FTErrorResponse(C_FT_E_IO, '写入临时文件失败');
      Exit;
    end;
  end;
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Offset := S.NextOffset;
  Result.Value := Req.Index;
  Result.Size := Req.Size;
end;

function TFileTunnelService.HandleUploadCommit(const Req: TFTRequest;
  Info: TFTConnectInfo): TFTResponse;
var
  S: TFTUploadSession;
  Idx: Integer;
  IsDir: Boolean;
  Size, MTime: Int64;
  HashHex, ErrMsg, Rel: string;
  PartSize: Int64;
begin
  Result := NewFTResponse;
  S := FindUpload(Req.Name);
  if (S = nil) or (S.OwnerToken <> Req.Session) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_STATE, '上传会话不存在或不属于当前会话');
    Exit;
  end;
  S.LastTick := NextTick();
  if not TFTGetPathInfo(S.TempPath, IsDir, PartSize, MTime) or IsDir then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_STATE, '上传临时文件丢失');
    Exit;
  end;
  if PartSize <> S.Size then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_OFFSET, '上传尚未完成，临时文件大小不符');
    Exit;
  end;
  if not SHA256FileHex(S.TempPath, HashHex, ErrMsg) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '服务端计算文件哈希失败');
    Exit;
  end;
  if not ConstantTimeEqualStrings(LowerCase(HashHex), S.ExpectedSHA256) then
  begin
    // A corrupt upload is discarded so a retry starts clean; the client can
    // re-send the file after reading the hash_mismatch error code.
    SysUtils.DeleteFile(S.TempPath);
    Idx := FUploads.IndexOfObject(S);
    if Idx >= 0 then RemoveUploadAt(Idx, True);
    Result := FTErrorResponse(C_FT_E_HASH_MISMATCH, '文件 SHA-256 校验失败，已丢弃临时文件');
    Exit;
  end;
  if TFTGetPathInfo(S.FullTarget, IsDir, Size, MTime) then
  begin
    if IsDir then
    begin
      Result := FTErrorResponse(C_FT_E_IS_DIR, '目标路径是目录');
      Exit;
    end;
    if not S.Overwrite then
    begin
      Result := FTErrorResponse(C_FT_E_ALREADY_EXISTS, '目标文件在提交前已出现');
      Exit;
    end;
    if TFTIsReparsePoint(S.FullTarget) then
    begin
      Result := FTErrorResponse(C_FT_E_BAD_PATH, '目标文件是链接/重解析点');
      Exit;
    end;
    if not SysUtils.DeleteFile(S.FullTarget) then
    begin
      Result := FTErrorResponse(C_FT_E_IO, '覆盖前无法删除旧文件');
      Exit;
    end;
  end;
  if not RenameFile(S.TempPath, S.FullTarget) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '提交时无法将临时文件移动到目标位置');
    Exit;
  end;
  Rel := S.RemotePath;
  PartSize := S.Size;
  Idx := FUploads.IndexOfObject(S);
  if Idx >= 0 then RemoveUploadAt(Idx, True);
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := Rel;
  Result.Path := Rel;
  Result.SHA256 := LowerCase(HashHex);
  Result.Size := PartSize;
end;

function TFileTunnelService.HandleUploadAbort(const Req: TFTRequest;
  Info: TFTConnectInfo): TFTResponse;
var
  S: TFTUploadSession;
  Idx: Integer;
begin
  Result := NewFTResponse;
  S := FindUpload(Req.Name);
  if S = nil then
  begin
    Result.Ok := True;
    Result.Code := C_FT_E_OK;
    Exit;
  end;
  if S.OwnerToken <> Req.Session then
  begin
    Result := FTErrorResponse(C_FT_E_FORBIDDEN, '上传会话不属于当前会话');
    Exit;
  end;
  SysUtils.DeleteFile(S.TempPath);
  Idx := FUploads.IndexOfObject(S);
  if Idx >= 0 then RemoveUploadAt(Idx, True);
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
end;

function TFileTunnelService.HandleDownloadBegin(const Req: TFTRequest;
  Info: TFTConnectInfo): TFTResponse;
var
  Full, Rel, ErrCode, ErrMsg, HashHex: string;
  IsDir: Boolean;
  Size, MTime: Int64;
  S: TFTDownloadSession;
  Off: Int64;
begin
  Result := NewFTResponse;
  if not ResolveSafePath(Req.Path, Full, Rel, ErrCode, ErrMsg) then
  begin
    Result := FTErrorResponse(ErrCode, ErrMsg);
    Exit;
  end;
  if not TFTGetPathInfo(Full, IsDir, Size, MTime) then
  begin
    Result := FTErrorResponse(C_FT_E_NOT_FOUND, '文件不存在');
    Exit;
  end;
  if IsDir then
  begin
    Result := FTErrorResponse(C_FT_E_IS_DIR, '目标是目录，不能下载');
    Exit;
  end;
  Off := Req.Offset;
  if Off < 0 then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_OFFSET, '续传偏移非法');
    Exit;
  end;
  if Off > Size then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_OFFSET, '续传偏移超过文件大小');
    Exit;
  end;
  if (Off > 0) and ((Off mod FConfig.ChunkSize) <> 0) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_OFFSET, '续传偏移必须与分块大小对齐');
    Exit;
  end;
  if not SHA256FileHex(Full, HashHex, ErrMsg) then
  begin
    Result := FTErrorResponse(C_FT_E_IO, '服务端计算文件哈希失败');
    Exit;
  end;
  S := TFTDownloadSession.Create;
  S.Id := RandomHex(16);
  S.OwnerToken := Req.Session;
  S.User := Info.User;
  S.RemotePath := Rel;
  S.FullPath := Full;
  S.SHA256 := LowerCase(HashHex);
  S.FileSize := Size;
  S.ChunkSize := FConfig.ChunkSize;
  S.LastTick := NextTick();
  FDownloads.AddObject(S.Id, S);
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Text := S.Id;
  Result.Path := Rel;
  Result.Offset := Off;
  Result.Size := Size;
  Result.ChunkSize := S.ChunkSize;
  Result.SHA256 := S.SHA256;
end;

function TFileTunnelService.HandleDownloadChunk(const Req: TFTRequest;
  Info: TFTConnectInfo): TFTResponse;
var
  S: TFTDownloadSession;
  Offset, Want, PlainLen: Int64;
  Plain, Envelope: TFTBytes;
  FS: TFileStream;
  AAD: string;
  ReadN: LongInt;
begin
  Result := NewFTResponse;
  S := FindDownload(Req.Name);
  if (S = nil) or (S.OwnerToken <> Req.Session) then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_STATE, '下载会话不存在或不属于当前会话');
    Exit;
  end;
  if Req.Index < 0 then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_REQUEST, '分块序号非法');
    Exit;
  end;
  Offset := Req.Index * S.ChunkSize;
  if Offset >= S.FileSize then
  begin
    Result := FTErrorResponse(C_FT_E_BAD_OFFSET, '分块序号超出文件范围');
    Exit;
  end;
  Want := S.ChunkSize;
  if Offset + Want > S.FileSize then Want := S.FileSize - Offset;
  try
    FS := TFileStream.Create(S.FullPath, fmOpenRead or fmShareDenyNone);
    try
      if FS.Size <> S.FileSize then
      begin
        Result := FTErrorResponse(C_FT_E_BAD_STATE, '源文件大小在下载期间发生变化，请重新开始');
        Exit;
      end;
      FS.Position := Offset;
      SetLength(Plain, Want);
      ReadN := FS.Read(Plain[0], LongInt(Want));
      PlainLen := ReadN;
      if PlainLen <> Want then
      begin
        Result := FTErrorResponse(C_FT_E_IO, '读取源文件分块失败');
        Exit;
      end;
      S.LastTick := NextTick();
      Inc(FBytesDown, PlainLen);
    finally
      FS.Free;
    end;
  except
    on E: Exception do
    begin
      Result := FTErrorResponse(C_FT_E_IO, '读取源文件失败');
      Exit;
    end;
  end;
  AAD := FTDownloadAAD(S.Id, Req.Index, Offset, PlainLen);
  Envelope := SealPayload(Plain, Info.EncKey, Info.MacKey, AAD);
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
  Result.Offset := Offset;
  Result.Size := PlainLen;
  Result.Payload := Envelope;
end;

function TFileTunnelService.HandleDownloadEnd(const Req: TFTRequest;
  Info: TFTConnectInfo): TFTResponse;
var
  S: TFTDownloadSession;
  Idx, I: Integer;
begin
  Result := NewFTResponse;
  S := FindDownload(Req.Name);
  if S = nil then
  begin
    Result.Ok := True;
    Result.Code := C_FT_E_OK;
    Exit;
  end;
  if S.OwnerToken <> Req.Session then
  begin
    Result := FTErrorResponse(C_FT_E_FORBIDDEN, '下载会话不属于当前会话');
    Exit;
  end;
  Idx := -1;
  for I := 0 to FDownloads.Count - 1 do
    if FDownloads.Objects[I] = S then
    begin
      Idx := I;
      Break;
    end;
  if Idx >= 0 then RemoveDownloadAt(Idx, True);
  Result.Ok := True;
  Result.Code := C_FT_E_OK;
end;

end.