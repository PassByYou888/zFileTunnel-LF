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
unit Z.FileTunnel.Client;

// High-level zFileTunnel-LF client: handles challenge-response login, chunked
// encrypted uploads/downloads, resume, SHA-256 verification and the small
// directory/file operations used by the CLI and the Lazarus GUI.

{$DEFINE FPC_DELPHI_MODE}
{$I Z.Define.inc}
{$codepage utf8}

interface

uses
  SysUtils, Classes, Z.FileTunnel.Crypto, Z.FileTunnel.Protocol,
  Z.FileTunnel.LingoFuse;

type
  // FPC 3.2.2 (Delphi mode) rejects direct calls to procedural variables with
  // parameters in some cases; an abstract sink keeps the callback clean and
  // works identically in CLI, GUI worker threads and the self test.
  TFTProgressSink = class
  public
    procedure Report(Done, Total: Int64; const Stage: string); virtual; abstract;
  end;

  TFTClient = class
  private
    FLF: TFTLFClient;
    FUser: string;
    FSession: string;
    FEncKey: TFTBytes;
    FMacKey: TFTBytes;
    FAuthenticated: Boolean;
    FServerLabel: string;
    FServerReadOnly: Boolean;
    FServerChunkSize: Int64;
    FLastCode: string;
    FLastError: string;
    function AuthedCall(const Req: TFTRequest; out Resp: TFTResponse): Boolean;
    function GetLastTransportError: string;
  public
    constructor Create(const AAppName: string = C_FT_APP_DEFAULT);
    destructor Destroy; override;

    function Connect(const AEndpoint, APassword, AUser: string;
      TimeoutMS: Integer = C_FT_LF_CONNECT_TIMEOUT): Boolean;
    procedure Disconnect;
    function Authenticated: Boolean;
    function TransportConnected: Boolean;

    function Ping(out ServerInfo: string): Boolean;
    function List(const Path: string; out Entries: TFTEntries; out Error: string): Boolean;
    function Stat(const Path: string; out IsDir: Boolean; out Size, MTime: Int64;
      out Error: string): Boolean;
    function Mkdir(const Path: string; out Error: string): Boolean;
    function Remove(const Path: string; Recursive: Boolean; out Error: string): Boolean;
    function Rename(const OldPath, NewPath: string; out Error: string): Boolean;
    function HashFile(const Path: string; out HashHex: string; out Size: Int64;
      out Error: string): Boolean;
    function UploadFile(const LocalPath, RemotePath: string;
      Overwrite, Resume: Boolean; AProgress: TFTProgressSink;
      out Error: string): Boolean;
    function DownloadFile(const RemotePath, LocalPath: string;
      Overwrite, Resume: Boolean; AProgress: TFTProgressSink;
      out Error: string): Boolean;

    property User: string read FUser;
    property Session: string read FSession;
    property ServerLabel: string read FServerLabel;
    property ServerReadOnly: Boolean read FServerReadOnly;
    property ServerChunkSize: Int64 read FServerChunkSize;
    property LastCode: string read FLastCode;
    property LastError: string read FLastError;
    property LastTransportError: string read GetLastTransportError;
  end;

function FTResponseError(const Resp: TFTResponse): string;
function FTLocalFileSize(const Path: string; out Size: Int64): Boolean;

implementation

function FTResponseError(const Resp: TFTResponse): string;
begin
  if Resp.Error <> '' then
  begin
    if Resp.Code <> '' then
      Result := Resp.Code + ': ' + Resp.Error
    else
      Result := Resp.Error;
  end
  else if not Resp.Ok then
    Result := 'request failed'
  else
    Result := '';
end;

function FTLocalFileSize(const Path: string; out Size: Int64): Boolean;
var
  FS: TFileStream;
begin
  Result := False;
  Size := 0;
  if not FileExists(Path) then Exit;
  try
    FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
    try
      Size := FS.Size;
      Result := True;
    finally
      FS.Free;
    end;
  except
    Result := False;
  end;
end;

constructor TFTClient.Create(const AAppName: string);
begin
  inherited Create;
  FLF := TFTLFClient.Create(AAppName, C_FT_ADDR_DEFAULT);
  FUser := 'user';
  FSession := '';
  FEncKey := nil;
  FMacKey := nil;
  FAuthenticated := False;
  FServerLabel := '';
  FServerReadOnly := False;
  FServerChunkSize := C_FT_CHUNK_SIZE_DEFAULT;
  FLastCode := '';
  FLastError := '';
end;

destructor TFTClient.Destroy;
begin
  Disconnect;
  if FLF <> nil then FLF.Free;
  FLF := nil;
  FEncKey := nil;
  FMacKey := nil;
  inherited Destroy;
end;

function TFTClient.Authenticated: Boolean;
begin
  Result := FAuthenticated;
end;

function TFTClient.GetLastTransportError: string;
begin
  if FLF = nil then
    Result := ''
  else
    Result := FLF.LastError;
end;

function TFTClient.TransportConnected: Boolean;
begin
  Result := (FLF <> nil) and FLF.Connected;
end;

function TFTClient.Connect(const AEndpoint, APassword, AUser: string;
  TimeoutMS: Integer): Boolean;
var
  AuthKey, NonceBytes: TFTBytes;
  Req, AuthReq: TFTRequest;
  Resp, AuthResp: TFTResponse;
  U: string;
begin
  Result := False;
  FLastError := '';
  FLastCode := '';
  if FAuthenticated then Disconnect;
  if not FLF.Connect(AEndpoint, APassword, TimeoutMS) then
  begin
    FLastCode := C_FT_E_TRANSPORT;
    FLastError := FLF.LastError;
    Exit;
  end;
  U := Trim(AUser);
  if U = '' then U := 'user';
  Req := NewFTRequest(C_FT_OP_CHALLENGE);
  Req.User := U;
  Resp := FLF.Call(Req);
  if not Resp.Ok then
  begin
    FLastCode := Resp.Code;
    FLastError := FTResponseError(Resp);
    FLF.Disconnect;
    Exit;
  end;
  AuthKey := DeriveAuthKey(APassword, C_FT_APP_DEFAULT);
  AuthReq := NewFTRequest(C_FT_OP_AUTH);
  AuthReq.User := U;
  AuthReq.Name := Resp.Nonce;
  AuthReq.Proof := ComputeAuthProof(AuthKey, U, Resp.Nonce);
  AuthResp := FLF.Call(AuthReq);
  if not AuthResp.Ok then
  begin
    FLastCode := AuthResp.Code;
    FLastError := FTResponseError(AuthResp);
    AuthKey := nil;
    FLF.Disconnect;
    Exit;
  end;
  FUser := U;
  FSession := AuthResp.Session;
  FEncKey := DeriveEncKey(AuthKey, FSession);
  FMacKey := DeriveMacKey(AuthKey, FSession);
  AuthKey := nil; // release the password-derived key after deriving session keys
  FServerLabel := AuthResp.Text;
  FServerReadOnly := (AuthResp.Value and 1) <> 0;
  FServerChunkSize := AuthResp.ChunkSize;
  if (FServerChunkSize < 64 * 1024) or (FServerChunkSize > C_FT_CHUNK_SIZE_MAX) then
    FServerChunkSize := C_FT_CHUNK_SIZE_DEFAULT;
  FAuthenticated := True;
  FLastCode := C_FT_E_OK;
  Result := True;
end;

procedure TFTClient.Disconnect;
var
  Req: TFTRequest;
begin
  if FAuthenticated and (FLF <> nil) and FLF.Connected then
  begin
    Req := NewFTRequest(C_FT_OP_LOGOUT);
    Req.Session := FSession;
    FLF.Call(Req, 5000);
  end;
  FAuthenticated := False;
  FSession := '';
  FEncKey := nil;
  FMacKey := nil;
  if FLF <> nil then FLF.Disconnect;
end;

function TFTClient.AuthedCall(const Req: TFTRequest; out Resp: TFTResponse): Boolean;
var
  R: TFTRequest;
begin
  Result := False;
  Resp := FTErrorResponse(C_FT_E_UNAUTHENTICATED, '尚未登录');
  if not FAuthenticated then
  begin
    FLastCode := C_FT_E_UNAUTHENTICATED;
    FLastError := '尚未登录';
    Exit;
  end;
  R := Req;
  R.Session := FSession;
  Resp := FLF.Call(R);
  Result := Resp.Ok;
  FLastCode := Resp.Code;
  if Result then
    FLastError := ''
  else
    FLastError := FTResponseError(Resp);
end;

function TFTClient.Ping(out ServerInfo: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  ServerInfo := '';
  Req := NewFTRequest(C_FT_OP_PING);
  Resp := FLF.Call(Req);
  Result := Resp.Ok;
  if Result then
  begin
    ServerInfo := Resp.Text;
    FLastError := '';
    FLastCode := C_FT_E_OK;
  end
  else
  begin
    ServerInfo := FTResponseError(Resp);
    FLastError := ServerInfo;
    FLastCode := Resp.Code;
  end;
end;

function TFTClient.List(const Path: string; out Entries: TFTEntries;
  out Error: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  Entries := nil;
  Req := NewFTRequest(C_FT_OP_LIST);
  Req.Path := Path;
  Result := AuthedCall(Req, Resp);
  if Result then Entries := Resp.Entries else Error := FLastError;
  if Result then Error := '';
end;

function TFTClient.Stat(const Path: string; out IsDir: Boolean; out Size, MTime: Int64;
  out Error: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  IsDir := False;
  Size := 0;
  MTime := 0;
  Req := NewFTRequest(C_FT_OP_STAT);
  Req.Path := Path;
  Result := AuthedCall(Req, Resp);
  if Result then
  begin
    IsDir := Resp.Offset <> 0;
    Size := Resp.Size;
    MTime := Resp.Value;
    Error := '';
  end
  else
    Error := FLastError;
end;

function TFTClient.Mkdir(const Path: string; out Error: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  Req := NewFTRequest(C_FT_OP_MKDIR);
  Req.Path := Path;
  Result := AuthedCall(Req, Resp);
  if Result then Error := '' else Error := FLastError;
end;

function TFTClient.Remove(const Path: string; Recursive: Boolean; out Error: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  Req := NewFTRequest(C_FT_OP_REMOVE);
  Req.Path := Path;
  if Recursive then Req.Flags := C_FT_FLAG_RECURSIVE;
  Result := AuthedCall(Req, Resp);
  if Result then Error := '' else Error := FLastError;
end;

function TFTClient.Rename(const OldPath, NewPath: string; out Error: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  Req := NewFTRequest(C_FT_OP_RENAME);
  Req.Path := OldPath;
  Req.Path2 := NewPath;
  Result := AuthedCall(Req, Resp);
  if Result then Error := '' else Error := FLastError;
end;

function TFTClient.HashFile(const Path: string; out HashHex: string; out Size: Int64;
  out Error: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
begin
  HashHex := '';
  Size := 0;
  Req := NewFTRequest(C_FT_OP_HASH);
  Req.Path := Path;
  Result := AuthedCall(Req, Resp);
  if Result then
  begin
    HashHex := Resp.SHA256;
    Size := Resp.Size;
    Error := '';
  end
  else
    Error := FLastError;
end;

function TFTClient.UploadFile(const LocalPath, RemotePath: string;
  Overwrite, Resume: Boolean; AProgress: TFTProgressSink;
  out Error: string): Boolean;
var
  LFS: TFileStream;
  LocalSize, Offset, ChunkSize, Index, Want: Int64;
  LocalHash, Err, UploadId, ServerRel: string;
  Flags: Int64;
  Req: TFTRequest;
  Resp: TFTResponse;
  Plain, Envelope: TFTBytes;
  AAD: string;
  N: LongInt;
begin
  Result := False;
  Error := '';
  if not FAuthenticated then
  begin
    Error := '尚未登录';
    Exit;
  end;
  if not FileExists(LocalPath) then
  begin
    Error := '本地文件不存在: ' + LocalPath;
    Exit;
  end;
  if not SHA256FileHex(LocalPath, LocalHash, Err) then
  begin
    Error := '无法计算本地文件 SHA-256: ' + Err;
    Exit;
  end;
  LFS := TFileStream.Create(LocalPath, fmOpenRead or fmShareDenyNone);
  try
    LocalSize := LFS.Size;
    Flags := 0;
    if Overwrite then Flags := Flags or C_FT_FLAG_OVERWRITE;
    if Resume then Flags := Flags or C_FT_FLAG_RESUME;
    Req := NewFTRequest(C_FT_OP_UPLOAD_BEGIN);
    Req.Path := RemotePath;
    Req.Size := LocalSize;
    Req.SHA256 := LocalHash;
    Req.Flags := Flags;
    if not AuthedCall(Req, Resp) then
    begin
      Error := FLastError;
      Exit;
    end;
    UploadId := Resp.Text;
    ServerRel := Resp.Path;
    Offset := Resp.Offset;
    ChunkSize := Resp.ChunkSize;
    if (ChunkSize < 64 * 1024) or (ChunkSize > C_FT_CHUNK_SIZE_MAX) then
      ChunkSize := C_FT_CHUNK_SIZE_DEFAULT;
    if (UploadId = '') or (Offset < 0) or (Offset > LocalSize) then
    begin
      Error := '服务端返回的上传会话参数无效';
      Exit;
    end;
    Index := Offset div ChunkSize;
    LFS.Position := Offset;
    if AProgress <> nil then AProgress.Report(Offset, LocalSize, '上传');
    while Offset < LocalSize do
    begin
      Want := ChunkSize;
      if Offset + Want > LocalSize then Want := LocalSize - Offset;
      SetLength(Plain, Want);
      N := LFS.Read(Plain[0], LongInt(Want));
      if N <> Want then
      begin
        Error := '读取本地文件失败';
        Exit;
      end;
      AAD := FTUploadAAD(UploadId, Index, Offset, Want, ServerRel);
      Envelope := SealPayload(Plain, FEncKey, FMacKey, AAD);
      Req := NewFTRequest(C_FT_OP_UPLOAD_CHUNK);
      Req.Name := UploadId;
      Req.Index := Index;
      Req.Offset := Offset;
      Req.Size := Want;
      Req.Payload := Envelope;
      if not AuthedCall(Req, Resp) then
      begin
        Error := '上传分块失败（可加 --resume 续传）: ' + FLastError;
        Exit;
      end;
      if Resp.Offset <> Offset + Want then
      begin
        Error := '服务端确认的分块偏移异常';
        Exit;
      end;
      Inc(Offset, Want);
      Inc(Index);
      if AProgress <> nil then AProgress.Report(Offset, LocalSize, '上传');
    end;
    if AProgress <> nil then AProgress.Report(LocalSize, LocalSize, '校验');
    Req := NewFTRequest(C_FT_OP_UPLOAD_COMMIT);
    Req.Name := UploadId;
    if not AuthedCall(Req, Resp) then
    begin
      Error := '提交上传失败: ' + FLastError;
      Exit;
    end;
    if LowerCase(Resp.SHA256) <> LocalHash then
    begin
      Error := '服务端校验哈希与本地不一致';
      Exit;
    end;
    if AProgress <> nil then AProgress.Report(LocalSize, LocalSize, '完成');
    Result := True;
    Error := '';
  finally
    LFS.Free;
  end;
end;

function TFTClient.DownloadFile(const RemotePath, LocalPath: string;
  Overwrite, Resume: Boolean; AProgress: TFTProgressSink;
  out Error: string): Boolean;
var
  PartPath, DownloadId, ServerHash, LocalHash, Err, AAD: string;
  DReq: TFTRequest;
  DResp, Resp: TFTResponse;
  Off, FileSize, ChunkSize, Index, PlainLen, Want: Int64;
  PartSize: Int64;
  FS: TFileStream;
  Plain: TFTBytes;
  NeedEnd: Boolean;
  CurReq: TFTRequest;
begin
  Result := False;
  Error := '';
  if not FAuthenticated then
  begin
    Error := '尚未登录';
    Exit;
  end;
  if FileExists(LocalPath) and (not Overwrite) then
  begin
    Error := '本地目标文件已存在；覆盖需显式 --overwrite';
    Exit;
  end;
  if DirectoryExists(LocalPath) then
  begin
    Error := '本地目标是目录，无法写入文件';
    Exit;
  end;
  if ExtractFileDir(LocalPath) <> '' then
    if not ForceDirectories(ExtractFileDir(LocalPath)) then
    begin
      Error := '无法创建本地目标目录';
      Exit;
    end;
  PartPath := LocalPath + C_FT_SUFFIX_PART;
  Off := 0;
  if Resume and FileExists(PartPath) then
  begin
    if not FTLocalFileSize(PartPath, PartSize) then
    begin
      Error := '无法读取本地续传临时文件';
      Exit;
    end;
    Off := PartSize;
  end
  else if FileExists(PartPath) then
  begin
    if not SysUtils.DeleteFile(PartPath) then
    begin
      Error := '无法清理旧本地临时文件';
      Exit;
    end;
  end;
  DReq := NewFTRequest(C_FT_OP_DOWNLOAD_BEGIN);
  DReq.Path := RemotePath;
  DReq.Offset := Off;
  if Resume then DReq.Flags := C_FT_FLAG_RESUME;
  DResp := NewFTResponse;
  if not AuthedCall(DReq, DResp) then
  begin
    if (Off > 0) and (FLastCode = C_FT_E_BAD_OFFSET) then
    begin
      // Local partial file is stale or misaligned: restart from zero.
      SysUtils.DeleteFile(PartPath);
      Off := 0;
      DReq.Offset := 0;
      if not AuthedCall(DReq, DResp) then
      begin
        Error := FLastError;
        Exit;
      end;
    end
    else
    begin
      Error := FLastError;
      Exit;
    end;
  end;
  DownloadId := DResp.Text;
  FileSize := DResp.Size;
  ChunkSize := DResp.ChunkSize;
  ServerHash := LowerCase(DResp.SHA256);
  Off := DResp.Offset;
  if (DownloadId = '') or (FileSize < 0) or (Off < 0) or (Off > FileSize) then
  begin
    Error := '服务端返回的下载会话参数无效';
    Exit;
  end;
  if (ChunkSize < 64 * 1024) or (ChunkSize > C_FT_CHUNK_SIZE_MAX) then
    ChunkSize := C_FT_CHUNK_SIZE_DEFAULT;
  FS := nil;
  NeedEnd := True;
  try
    try
      if Off = 0 then
        FS := TFileStream.Create(PartPath, fmCreate)
      else
      begin
        if not FTLocalFileSize(PartPath, PartSize) or (PartSize <> Off) then
        begin
          Error := '本地临时文件大小与续传偏移不一致';
          Exit;
        end;
        FS := TFileStream.Create(PartPath, fmOpenReadWrite or fmShareDenyNone);
        FS.Position := Off;
      end;
      Index := Off div ChunkSize;
      if AProgress <> nil then AProgress.Report(Off, FileSize, '下载');
      while Off < FileSize do
      begin
        CurReq := NewFTRequest(C_FT_OP_DOWNLOAD_CHUNK);
        CurReq.Name := DownloadId;
        CurReq.Index := Index;
        if not AuthedCall(CurReq, Resp) then
        begin
          Error := '下载分块失败（可加 --resume 续传）: ' + FLastError;
          Exit;
        end;
        PlainLen := Resp.Size;
        Want := ChunkSize;
        if Off + Want > FileSize then Want := FileSize - Off;
        if (Resp.Offset <> Off) or (PlainLen <> Want) or (PlainLen <= 0) then
        begin
          Error := '服务端返回的下载分块偏移或长度异常';
          Exit;
        end;
        AAD := FTDownloadAAD(DownloadId, Index, Resp.Offset, PlainLen);
        if not OpenPayload(Resp.Payload, FEncKey, FMacKey, AAD, Plain) then
        begin
          Error := '下载分块解密或完整性校验失败';
          Exit;
        end;
        if Length(Plain) <> PlainLen then
        begin
          Error := '下载分块解密后长度异常';
          Exit;
        end;
        FS.WriteBuffer(Plain[0], Length(Plain));
        Inc(Off, PlainLen);
        Inc(Index);
        if AProgress <> nil then AProgress.Report(Off, FileSize, '下载');
      end;
      FS.Free;
      FS := nil;
    finally
      if FS <> nil then FS.Free;
      if NeedEnd then
      begin
        CurReq := NewFTRequest(C_FT_OP_DOWNLOAD_END);
        CurReq.Name := DownloadId;
        AuthedCall(CurReq, Resp);
      end;
    end;
    if AProgress <> nil then AProgress.Report(FileSize, FileSize, '校验');
    if not SHA256FileHex(PartPath, LocalHash, Err) then
    begin
      Error := '无法计算下载文件 SHA-256: ' + Err;
      Exit;
    end;
    if not ConstantTimeEqualStrings(LocalHash, ServerHash) then
    begin
      SysUtils.DeleteFile(PartPath);
      Error := C_FT_E_HASH_MISMATCH + ': 下载文件 SHA-256 与服务端不一致，已丢弃临时文件';
      Exit;
    end;
    if FileExists(LocalPath) then
    begin
      if not Overwrite then
      begin
        Error := '本地目标文件已存在；覆盖需显式 --overwrite';
        Exit;
      end;
      if not SysUtils.DeleteFile(LocalPath) then
      begin
        Error := '无法覆盖本地目标文件';
        Exit;
      end;
    end;
    if not RenameFile(PartPath, LocalPath) then
    begin
      Error := '无法将下载临时文件移动到目标路径';
      Exit;
    end;
    if AProgress <> nil then AProgress.Report(FileSize, FileSize, '完成');
    Result := True;
    Error := '';
  except
    on E: Exception do
    begin
      Error := '下载异常: ' + E.Message;
      Result := False;
    end;
  end;
end;

end.