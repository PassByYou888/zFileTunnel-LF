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
unit Z.FileTunnel.LingoFuse;

// zFileTunnel-LF over the LingoFuse mesh.
//
// LingoFuse carries one API per file-tunnel operation. The TDFE frame from
// Z.FileTunnel.Protocol travels inside the LingoFuse call payload: LingoFuse
// handles peer discovery, TCP/IPC transport, reconnect and call dispatch,
// while Z.FileTunnel.Service owns authentication, the sandbox and all file
// operations.

{$DEFINE FPC_DELPHI_MODE}
{$I Z.Define.inc}

interface

uses
  SysUtils, Classes, Z.Core, Z.PascalStrings, Z.Status, Z.DFE,
  Z.FileTunnel.Protocol, Z.FileTunnel.Service,
  Z.LingoFuse_Export;

const
  C_FT_LF_CONNECT_TIMEOUT = 15000;

var
  // LingoFuse keeps one prepared mesh per process. A GUI demo can start the
  // server and then attach a client in the same process; external CLI clients
  // each prepare their own mesh.
  FTLFMeshPrepared: Boolean = False;

type
  TFTLFServer = class;

  TFTLFCallback = procedure(Trigger: Pointer; Input, Output: TDataHnd___); cdecl;

  TFTLFServer = class
  private
    FService: TFileTunnelService;
    FOwnsService: Boolean;
    FApp: TAppHnd___;
    FAppName: string;
    FListenAddr: string;
    FAdvertAddr: string;
    FPassword: string;
    FStarted: Boolean;
    FLastError: string;
    FCallCount: Int64;
    procedure HandleOp(Input, Output: TDataHnd___; const Op: string);
  public
    constructor Create(const ARootDir, APassword: string;
      AReadOnly: Boolean = False; const ALabel: string = '';
      const AAppName: string = C_FT_APP_DEFAULT;
      AChunkSize: Int64 = C_FT_CHUNK_SIZE_DEFAULT);
    destructor Destroy; override;

    // AListenAddr: '0.0.0.0:9897', '127.0.0.1:9897' or 'ipc:name' when the
    // LingoFuse build supports a local IPC endpoint.
    function Start(const AListenAddr: string = C_FT_LISTEN_DEFAULT;
      const AAdvertAddr: string = ''; const APassword: string = ''): Boolean;
    procedure Stop;

    property Service: TFileTunnelService read FService;
    property AppName: string read FAppName;
    property ListenAddr: string read FListenAddr;
    property AdvertAddr: string read FAdvertAddr;
    property Password: string read FPassword;
    property Started: Boolean read FStarted;
    property LastError: string read FLastError;
    property CallCount: Int64 read FCallCount;
  end;

  TFTLFClient = class
  private
    FLock: TCritical;
    FAppName: string;
    FEndpoint: string;
    FPassword: string;
    FActive: Boolean;
    FAttached: Boolean;
    FLastError: string;
    FCallCount: Int64;
  public
    constructor Create(const AAppName: string = C_FT_APP_DEFAULT;
      const AEndpoint: string = C_FT_ADDR_DEFAULT);
    destructor Destroy; override;

    // Join the LingoFuse mesh and wait until FAppName is visible.
    // When this process already runs a TFTLFServer the prepared mesh is
    // reused and the call goes through the loopback mesh.
    function Connect(const AEndpoint: string = '';
      const APassword: string = ''; TimeoutMS: Integer = C_FT_LF_CONNECT_TIMEOUT): Boolean;
    procedure Disconnect;
    function Connected: Boolean;
    function Call(const Req: TFTRequest;
      TimeoutMS: Int64 = C_FT_CALL_TIMEOUT_DEFAULT): TFTResponse;
    function Ping(out ServerInfo: string;
      TimeoutMS: Int64 = C_FT_CALL_TIMEOUT_DEFAULT): Boolean;

    property AppName: string read FAppName;
    property Endpoint: string read FEndpoint;
    property Password: string read FPassword;
    property LastError: string read FLastError;
    property CallCount: Int64 read FCallCount;
  end;

function FTLFDeriveAdvertAddr(const ListenAddr: string): string;

implementation

function FTLFDeriveAdvertAddr(const ListenAddr: string): string;
var
  S: string;
  P: Integer;
begin
  S := Trim(ListenAddr);
  if S = '' then Exit(C_FT_ADDR_DEFAULT);
  if (Length(S) >= 4) and (LowerCase(Copy(S, 1, 4)) = 'ipc:') then Exit(S);
  if Copy(S, 1, 7) = '0.0.0.0' then
    Result := '127.0.0.1' + Copy(S, 8, MaxInt)
  else if S[1] = ':' then
    Result := '127.0.0.1' + S
  else
    Result := S;
  P := Pos('/', Result);
  if P > 0 then Result := Copy(Result, 1, P - 1);
end;

function HandleToBytes(Hnd: TDataHnd___): TFTBytes;
var
  Sz: Int64;
  Buf: Pointer;
begin
  Result := nil;
  if Hnd = nil then Exit;
  Sz := LF_GetSize(Hnd);
  if Sz <= 0 then Exit;
  Buf := LF_GetBuffer(Hnd);
  if Buf = nil then Exit;
  SetLength(Result, Sz);
  Move(Buf^, Result[0], Sz);
end;

procedure BytesToHandle(Hnd: TDataHnd___; const B: TFTBytes);
begin
  if Hnd = nil then Exit;
  LF_SetPos(Hnd, 0);
  if Length(B) > 0 then
    LF_WriteBuffer(Hnd, @B[0], Length(B));
end;

procedure RegCb(Trigger: Pointer; Input, Output: TDataHnd___; const Op: string);
begin
  if Trigger <> nil then
    TFTLFServer(Trigger).HandleOp(Input, Output, Op);
end;

procedure CbPing(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_PING); end;
procedure CbChallenge(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_CHALLENGE); end;
procedure CbAuth(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_AUTH); end;
procedure CbLogout(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_LOGOUT); end;
procedure CbList(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_LIST); end;
procedure CbStat(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_STAT); end;
procedure CbMkdir(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_MKDIR); end;
procedure CbRemove(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_REMOVE); end;
procedure CbRename(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_RENAME); end;
procedure CbHash(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_HASH); end;
procedure CbUploadBegin(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_UPLOAD_BEGIN); end;
procedure CbUploadChunk(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_UPLOAD_CHUNK); end;
procedure CbUploadCommit(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_UPLOAD_COMMIT); end;
procedure CbUploadAbort(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_UPLOAD_ABORT); end;
procedure CbDownloadBegin(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_DOWNLOAD_BEGIN); end;
procedure CbDownloadChunk(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_DOWNLOAD_CHUNK); end;
procedure CbDownloadEnd(Trigger: Pointer; Input, Output: TDataHnd___); cdecl; begin RegCb(Trigger, Input, Output, C_FT_OP_DOWNLOAD_END); end;

procedure RegisterFTAPI(App: TAppHnd___; Srv: TFTLFServer;
  const Op, Desc: string; Cb: TFTLFCallback);
var
  OpA, DescA: AnsiString;
begin
  OpA := Op;
  DescA := Desc;
  LF_RegisterCall(App, PAnsiChar(OpA), PAnsiChar(DescA), Srv, Cb);
end;

constructor TFTLFServer.Create(const ARootDir, APassword: string;
  AReadOnly: Boolean; const ALabel: string; const AAppName: string;
  AChunkSize: Int64);
begin
  inherited Create;
  FService := TFileTunnelService.Create(ARootDir, APassword, AReadOnly, ALabel, AChunkSize);
  FOwnsService := True;
  FAppName := Trim(AAppName);
  if FAppName = '' then FAppName := C_FT_APP_DEFAULT;
  FListenAddr := '';
  FAdvertAddr := '';
  FPassword := '';
  FApp := nil;
  FStarted := False;
  FLastError := '';
  FCallCount := 0;
end;

destructor TFTLFServer.Destroy;
begin
  Stop;
  if FOwnsService and (FService <> nil) then
    FService.Free;
  inherited Destroy;
end;

function TFTLFServer.Start(const AListenAddr, AAdvertAddr, APassword: string): Boolean;
var
  ListenA, AdvertA, AppA, DescA, PwdA: AnsiString;
  Rc: Integer;
begin
  Result := False;
  FLastError := '';
  if FStarted then Exit(True);
  if Trim(AListenAddr) <> '' then FListenAddr := Trim(AListenAddr);
  if FListenAddr = '' then FListenAddr := C_FT_LISTEN_DEFAULT;
  if Trim(AAdvertAddr) <> '' then FAdvertAddr := Trim(AAdvertAddr)
  else if FAdvertAddr = '' then FAdvertAddr := FTLFDeriveAdvertAddr(FListenAddr);
  if APassword <> '' then FPassword := APassword;
  if FPassword = '' then FPassword := FService.Config.Password;

  LF_SetOption('ConsoleOutput', 'False');
  LF_SetOption('Quiet', 'True');
  if FPassword <> '' then
  begin
    PwdA := FPassword;
    LF_SetOption('password', PAnsiChar(PwdA));
  end;

  AppA := FAppName;
  DescA := 'zFileTunnel-LF secure file service';
  FApp := LF_CreateApp(PAnsiChar(AppA), PAnsiChar(DescA));
  if FApp = nil then
  begin
    FLastError := 'LF_CreateApp failed';
    Exit;
  end;
  LF_BindApp(FApp);

  RegisterFTAPI(FApp, Self, C_FT_OP_PING, 'zft ping', @CbPing);
  RegisterFTAPI(FApp, Self, C_FT_OP_CHALLENGE, 'zft challenge', @CbChallenge);
  RegisterFTAPI(FApp, Self, C_FT_OP_AUTH, 'zft auth', @CbAuth);
  RegisterFTAPI(FApp, Self, C_FT_OP_LOGOUT, 'zft logout', @CbLogout);
  RegisterFTAPI(FApp, Self, C_FT_OP_LIST, 'zft list', @CbList);
  RegisterFTAPI(FApp, Self, C_FT_OP_STAT, 'zft stat', @CbStat);
  RegisterFTAPI(FApp, Self, C_FT_OP_MKDIR, 'zft mkdir', @CbMkdir);
  RegisterFTAPI(FApp, Self, C_FT_OP_REMOVE, 'zft remove', @CbRemove);
  RegisterFTAPI(FApp, Self, C_FT_OP_RENAME, 'zft rename', @CbRename);
  RegisterFTAPI(FApp, Self, C_FT_OP_HASH, 'zft hash', @CbHash);
  RegisterFTAPI(FApp, Self, C_FT_OP_UPLOAD_BEGIN, 'zft upload begin', @CbUploadBegin);
  RegisterFTAPI(FApp, Self, C_FT_OP_UPLOAD_CHUNK, 'zft upload chunk', @CbUploadChunk);
  RegisterFTAPI(FApp, Self, C_FT_OP_UPLOAD_COMMIT, 'zft upload commit', @CbUploadCommit);
  RegisterFTAPI(FApp, Self, C_FT_OP_UPLOAD_ABORT, 'zft upload abort', @CbUploadAbort);
  RegisterFTAPI(FApp, Self, C_FT_OP_DOWNLOAD_BEGIN, 'zft download begin', @CbDownloadBegin);
  RegisterFTAPI(FApp, Self, C_FT_OP_DOWNLOAD_CHUNK, 'zft download chunk', @CbDownloadChunk);
  RegisterFTAPI(FApp, Self, C_FT_OP_DOWNLOAD_END, 'zft download end', @CbDownloadEnd);

  LF_ResetPrepare;
  ListenA := FListenAddr;
  AdvertA := FAdvertAddr;
  Rc := LF_PrepareService(PAnsiChar(ListenA), PAnsiChar(AdvertA));
  if Rc < 0 then
  begin
    FLastError := 'LF_PrepareService rejected listen address: ' + FListenAddr;
    LF_FreeApp(FApp);
    FApp := nil;
    Exit;
  end;
  Rc := LF_PrepareClient(PAnsiChar(AdvertA), FApp);
  if Rc < 0 then
  begin
    FLastError := 'LF_PrepareClient rejected advert address: ' + FAdvertAddr;
    LF_FreeApp(FApp);
    FApp := nil;
    Exit;
  end;
  Rc := LF_PrepareDone;
  if Rc <> 1 then
  begin
    FLastError := 'LF_PrepareDone failed';
    try LF_ExitMainThread; except end;
    LF_FreeApp(FApp);
    FApp := nil;
    try LF_Shutdown; except end;
    Exit;
  end;
  FTLFMeshPrepared := True;
  FStarted := True;
  Result := True;
end;

procedure TFTLFServer.Stop;
begin
  if not FStarted then Exit;
  FStarted := False;
  try
    LF_ExitMainThread;
  except
  end;
  if FApp <> nil then
  begin
    try
      LF_FreeApp(FApp);
    except
    end;
    FApp := nil;
  end;
  try
    LF_Shutdown;
  except
  end;
  FTLFMeshPrepared := False;
end;

procedure TFTLFServer.HandleOp(Input, Output: TDataHnd___; const Op: string);
var
  InB, OutB: TFTBytes;
  InD, OutD: TDFE;
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  if FService = nil then Exit;
  Resp := NewFTResponse;
  try
    try
      InB := HandleToBytes(Input);
      InD := UnpackDFEFromBytes(InB);
      if InD = nil then
        Resp := FTErrorResponse(C_FT_E_BAD_REQUEST, 'lf: malformed request frame')
      else
        try
          Req := DecodeRequest(InD);
          Req.Op := Op; // the dispatched API name always wins
          Resp := FService.HandleRequest(Req);
        finally
          DisposeObject(InD);
        end;
    except
      on E: Exception do
        Resp := FTErrorResponse(C_FT_E_INTERNAL, 'lf handler exception: ' + E.Message);
    end;
    OutD := EncodeResponse(Resp);
    try
      OutB := PackDFEToBytes(OutD);
    finally
      DisposeObject(OutD);
    end;
    BytesToHandle(Output, OutB);
    Inc(FCallCount);
  except
    // Never let an exception unwind through the C callback boundary.
  end;
end;

{ TFTLFClient }

constructor TFTLFClient.Create(const AAppName: string; const AEndpoint: string);
begin
  inherited Create;
  FLock := TCritical.Create;
  FAppName := Trim(AAppName);
  if FAppName = '' then FAppName := C_FT_APP_DEFAULT;
  FEndpoint := Trim(AEndpoint);
  if FEndpoint = '' then FEndpoint := C_FT_ADDR_DEFAULT;
  FPassword := '';
  FActive := False;
  FAttached := False;
  FLastError := '';
  FCallCount := 0;
end;

destructor TFTLFClient.Destroy;
begin
  Disconnect;
  if FLock <> nil then DisposeObject(FLock);
  FLock := nil;
  inherited Destroy;
end;

function TFTLFClient.Connect(const AEndpoint, APassword: string; TimeoutMS: Integer): Boolean;
var
  EndA, AppA, PwdA: AnsiString;
  Rc: Integer;
  T0: Int64;
begin
  Result := False;
  FLastError := '';
  FLock.Enter;
  try
    if FActive then Exit(True);
    if Trim(AEndpoint) <> '' then FEndpoint := Trim(AEndpoint);
    FPassword := APassword;
    FAttached := FTLFMeshPrepared;
    if not FAttached then
    begin
      LF_SetOption('ConsoleOutput', 'False');
      LF_SetOption('Quiet', 'True');
      if FPassword <> '' then
      begin
        PwdA := FPassword;
        LF_SetOption('password', PAnsiChar(PwdA));
      end;
      LF_ResetPrepare;
      EndA := FEndpoint;
      Rc := LF_PrepareClient(PAnsiChar(EndA), nil);
      if Rc < 0 then
      begin
        FLastError := 'LF_PrepareClient rejected endpoint: ' + FEndpoint;
        Exit;
      end;
      Rc := LF_PrepareDone;
      if Rc <> 1 then
      begin
        FLastError := 'LF_PrepareDone failed: ' + FEndpoint;
        try LF_ExitMainThread; except end;
        try LF_Shutdown; except end;
        Exit;
      end;
      FTLFMeshPrepared := True;
    end;
    AppA := FAppName;
    T0 := GetTimeTick();
    while (GetTimeTick() - T0) < TimeoutMS do
    begin
      if LF_CheckApp(PAnsiChar(AppA)) = 1 then
      begin
        FActive := True;
        FLastError := '';
        Exit(True);
      end;
      Sleep(25);
    end;
    FLastError := 'zFileTunnel app "' + FAppName + '" not found on ' + FEndpoint;
    if not FAttached then
    begin
      try LF_ExitMainThread; except end;
      try LF_Shutdown; except end;
      FTLFMeshPrepared := False;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TFTLFClient.Disconnect;
begin
  FLock.Enter;
  try
    if not FActive then Exit;
    FActive := False;
    if FAttached then Exit;
    if not FTLFMeshPrepared then Exit;
    try LF_ExitMainThread; except end;
    try LF_Shutdown; except end;
    FTLFMeshPrepared := False;
  finally
    FLock.Leave;
  end;
end;

function TFTLFClient.Connected: Boolean;
begin
  Result := FActive;
end;

function TFTLFClient.Call(const Req: TFTRequest; TimeoutMS: Int64): TFTResponse;
var
  InD, OutD: TDFE;
  InB, OutB: TFTBytes;
  H, Res: TDataHnd___;
  OpA, AppA: AnsiString;
begin
  Result := FTErrorResponse(C_FT_E_TRANSPORT, 'lf client not connected');
  FLock.Enter;
  try
    if not FActive then
    begin
      Result.Error := 'lf client not connected';
      Exit;
    end;
    if Trim(Req.Op) = '' then
    begin
      Result := FTErrorResponse(C_FT_E_BAD_REQUEST, 'lf call: empty op');
      Exit;
    end;
    InD := EncodeRequest(Req);
    try
      InB := PackDFEToBytes(InD);
    finally
      DisposeObject(InD);
    end;
    OpA := Req.Op;
    AppA := FAppName;
    H := LF_CreateData(PAnsiChar(OpA));
    if H = nil then
    begin
      Result := FTErrorResponse(C_FT_E_TRANSPORT, 'LF_CreateData failed for op: ' + Req.Op);
      Exit;
    end;
    Res := nil;
    try
      BytesToHandle(H, InB);
      Res := LF_Call(PAnsiChar(AppA), H, TimeoutMS);
      if Res = nil then
      begin
        Result := FTErrorResponse(C_FT_E_TRANSPORT, 'lf call failed or timed out: ' + Req.Op);
        Exit;
      end;
      OutB := HandleToBytes(Res);
      LF_FreeData(Res);
      Res := nil;
    finally
      if Res <> nil then LF_FreeData(Res);
      LF_FreeData(H);
    end;
    OutD := UnpackDFEFromBytes(OutB);
    if OutD = nil then
    begin
      Result := FTErrorResponse(C_FT_E_TRANSPORT, 'lf: malformed or empty response frame');
      Exit;
    end;
    try
      Result := DecodeResponse(OutD);
    finally
      DisposeObject(OutD);
    end;
    Inc(FCallCount);
  finally
    FLock.Leave;
  end;
end;

function TFTLFClient.Ping(out ServerInfo: string; TimeoutMS: Int64): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  ServerInfo := '';
  Req := NewFTRequest(C_FT_OP_PING);
  Resp := Call(Req, TimeoutMS);
  Result := Resp.Ok;
  if Result then ServerInfo := Resp.Text else ServerInfo := Resp.Error;
end;

end.