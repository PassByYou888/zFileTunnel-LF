unit Z.FileTunnel.MCP;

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

// MCP (Model Context Protocol) server bridge for zFileTunnel-LF.
//
// The bridge speaks JSON-RPC 2.0 MCP on top of the ordinary encrypted
// TFTClient session, so every MCP call still travels through LingoFuse with
// the same authentication, AES-256-CBC + HMAC-SHA256 chunk sealing and
// server-side path sandbox as the desktop / CLI / Web clients.
//
// Transports:
//   * stdio  - one JSON-RPC message per line (handled by demo zft_mcp.lpr)
//   * HTTP   - POST /mcp (JSON reply, optional Bearer / X-MCP-Token auth),
//              GET /health
//
// Tools: zft_ping, zft_list, zft_stat, zft_hash, zft_mkdir, zft_rename,
//        zft_remove, zft_upload, zft_download, zft_upload_tree,
//        zft_download_tree, zft_read_text, zft_write_text, zft_search.

{$mode delphi}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, Classes, fpjson, fphttpserver, httpdefs, httpprotocol, Z.Core,
  Z.FileTunnel.Crypto, Z.FileTunnel.Protocol, Z.FileTunnel.Client;

const
  C_ZFT_MCP_PROTOCOL_DEFAULT = '2025-06-18';
  C_ZFT_MCP_VERSION = '5.0.0';
  C_ZFT_MCP_SERVER_DEFAULT = 'zfiletunnel-mcp';
  C_ZFT_MCP_HTTP_PATH = '/mcp';
  C_ZFT_MCP_HTTP_DEFAULT = '127.0.0.1:19899';

type
  TFTMCPCore = class
  private
    FClient: TFTClient;
    FServerName: string;
    FLocalRoot: string;
    FReadOnly: Boolean;
    FLock: TCritical;
    FToolCallCount: Int64;
    FLastError: string;
    function MakeTool(const AName, ADesc: string; AProps: TJSONObject;
      ARequired: TJSONArray): TJSONObject;
    function StrProp(const AName, ADesc: string): TJSONObject;
    function BoolProp(const AName, ADesc: string; ADefault: Boolean): TJSONObject;
    function MakeIntProp(const AName, ADesc: string; ADefault: Integer): TJSONObject;
    function ResolveLocalPath(const AInput: string; out AFull, AErr: string): Boolean;
    function CanWrite(out AErr: string): Boolean;
    function ToolPing(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolList(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolStat(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolHash(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolMkdir(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolRename(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolRemove(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolUpload(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolDownload(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolUploadTree(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolDownloadTree(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolReadText(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolWriteText(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function ToolSearch(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
    function UploadTreeRec(const ALocalDir, ARemoteDir: string;
      AOverwrite, AResume: Boolean; out ACount, ABytes: Int64;
      out AErr: string): Boolean;
    function DownloadTreeRec(const ARemoteDir, ALocalDir: string;
      AOverwrite, AResume: Boolean; out ACount, ABytes: Int64;
      out AErr: string): Boolean;
  public
    constructor Create(AClient: TFTClient; const AServerName, ALocalRoot: string;
      AReadOnly: Boolean);
    destructor Destroy; override;
    function ToolDefinitions: TJSONArray;
    function ExecuteTool(const AName: string; AArgs: TJSONObject;
      out AText: UTF8String; out AIsError: Boolean): Boolean;
    function HandleJson(const AReqText: RawByteString; out ARespText: UTF8String): Boolean;
    property Client: TFTClient read FClient;
    property ServerName: string read FServerName;
    property LocalRoot: string read FLocalRoot;
    property ReadOnly: Boolean read FReadOnly;
    property ToolCallCount: Int64 read FToolCallCount;
    property LastError: string read FLastError;
  end;

  TFTMCPHttpBase = class(TFPHTTPServer)
  private
    function GetBindAddress: string;
    procedure SetBindAddress(const V: string);
  public
    property BindAddress: string read GetBindAddress write SetBindAddress;
  end;

  TFTMCPAcceptThread = class(TThread)
  public
    Http: TFTMCPHttpBase;
    Started: Boolean;
    ErrorText: string;
    procedure Execute; override;
  end;

  // Streamable-HTTP listener (one JSON request per POST, JSON reply).
  TFTMCPHttpServer = class
  private
    FCore: TFTMCPCore;
    FHttp: TFTMCPHttpBase;
    FWorker: TFTMCPAcceptThread;
    FBindHost: string;
    FPort: Word;
    FPath: string;
    FToken: string;
    FRunning: Boolean;
    FLastError: string;
    FRequestCount: Int64;
    procedure DoRequest(Sender: TObject; var ARequest: TFPHTTPConnectionRequest;
      var AResponse: TFPHTTPConnectionResponse);
  public
    constructor Create(ACore: TFTMCPCore; const ABindAddr, APath, AToken: string);
    destructor Destroy; override;
    function Start(out AErr: string): Boolean;
    procedure Stop;
    property Running: Boolean read FRunning;
    property BindHost: string read FBindHost;
    property Port: Word read FPort;
    property Path: string read FPath;
    property Token: string read FToken;
    property LastError: string read FLastError;
    property RequestCount: Int64 read FRequestCount;
  end;

implementation

const
  C_MCP_MAX_BODY = 256 * 1024;

// ---------------------------------------------------------------------------
// JSON / string helpers
// ---------------------------------------------------------------------------

function JsonEscape(const S: UTF8String): UTF8String;
var
  I, N: Integer;
  C: Char;
  Code: Byte;

  procedure AddUnicode(const V: Integer);
  const
    HexDigits = '0123456789abcdef';
  begin
    Result := Result + '\u' + HexDigits[(V shr 12) and $F] + HexDigits[(V shr 8) and $F] +
      HexDigits[(V shr 4) and $F] + HexDigits[V and $F];
  end;

begin
  Result := '';
  N := Length(S);
  I := 1;
  while I <= N do
  begin
    C := S[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #8: Result := Result + '\b';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #12: Result := Result + '\f';
      #13: Result := Result + '\r';
      #0..#7, #11, #14..#31:
        begin
          Code := Ord(C);
          AddUnicode(Code);
        end;
    else
      Result := Result + C;
    end;
    Inc(I);
  end;
end;

function JsonStrVal(const S: UTF8String): UTF8String;
begin
  Result := '"' + JsonEscape(S) + '"';
end;

function JsonGetStr(Obj: TJSONObject; const Key, Def: string): string;
var
  D: TJSONData;
begin
  Result := Def;
  if Obj = nil then Exit;
  D := Obj.Find(Key);
  if (D <> nil) and (D.JSONType = jtString) then
    Result := D.AsString;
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

function JsonGetInt(Obj: TJSONObject; const Key: string; Def: Integer): Integer;
var
  D: TJSONData;
begin
  Result := Def;
  if Obj = nil then Exit;
  D := Obj.Find(Key);
  if (D <> nil) and ((D.JSONType = jtNumber) or (D.JSONType = jtString)) then
  begin
    try
      Result := D.AsInteger;
    except
      Result := Def;
    end;
  end;
end;

function AsciiLower(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in ['A'..'Z'] then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function NormalizeRemote(const P: string): string;
var
  Tmp: string;
begin
  Tmp := Trim(P);
  Tmp := StringReplace(Tmp, '\', '/', [rfReplaceAll]);
  while (Length(Tmp) > 0) and (Tmp[1] = '/') do Delete(Tmp, 1, 1);
  while (Length(Tmp) > 1) and (Tmp[Length(Tmp)] = '/') do
    Delete(Tmp, Length(Tmp), 1);
  if Tmp = '.' then Tmp := '';
  Result := Tmp;
end;

function RpcError(const AIdJson: UTF8String; ACode: Integer; const AMsg: UTF8String): UTF8String;
begin
  Result := '{"jsonrpc":"2.0","id":' + AIdJson + ',"error":{"code":' +
    IntToStr(ACode) + ',"message":' + JsonStrVal(AMsg) + '}}';
end;

function ToolEnvelope(const AIdJson, AText: UTF8String; AIsError: Boolean): UTF8String;
var
  IsErrStr: string;
begin
  if AIsError then IsErrStr := 'true' else IsErrStr := 'false';
  Result := '{"jsonrpc":"2.0","id":' + AIdJson + ',"result":{"content":[{"type":"text","text":' +
    JsonStrVal(AText) + '}],"isError":' + IsErrStr + '}}';
end;

function BytesAsUtf8(const A: RawByteString): RawByteString;
var
  N: Integer;
begin
  N := Length(A);
  SetLength(Result, N);
  if N > 0 then
    Move(A[1], Result[1], N);
end;

function RawToNative(const B: UTF8String): string;
var
  N: Integer;
begin
  N := Length(B);
  SetLength(Result, N);
  if N > 0 then Move(B[1], Result[1], N);
end;

function ExtractFirstLine(const S: string): string;
var
  P: Integer;
begin
  Result := S;
  P := Pos(#10, Result);
  if P > 0 then
    Result := Copy(Result, 1, P - 1);
  P := Pos(#13, Result);
  if P > 0 then
    Result := Copy(Result, 1, P - 1);
  Result := Trim(Result);
end;

function IsWithinRoot(const FullPath, Root: string): Boolean;
var
  F, R, Pref: string;
begin
  if Root = '' then Exit(False);
  if Root = PathDelim then Pref := Root
  else Pref := IncludeTrailingPathDelimiter(Root);
  {$IFDEF MSWINDOWS}
  F := LowerCase(FullPath);
  R := LowerCase(ExcludeTrailingPathDelimiter(Root));
  if Root = PathDelim then R := Root;
  Pref := LowerCase(Pref);
  {$ELSE}
  F := FullPath;
  R := ExcludeTrailingPathDelimiter(Root);
  if Root = PathDelim then R := Root;
  {$ENDIF}
  if Pref = PathDelim then
    Result := Copy(F, 1, 1) = PathDelim
  else
    Result := (F = R) or (Copy(F, 1, Length(Pref)) = Pref);
end;

function LooksAbsolutePath(const P: string): Boolean;
begin
  Result := (P <> '') and ((P[1] = '/') or (P[1] = '\') or
    ((Length(P) >= 2) and (P[2] = ':')));
end;

// ---------------------------------------------------------------------------
// TFTMCPCore
// ---------------------------------------------------------------------------

constructor TFTMCPCore.Create(AClient: TFTClient; const AServerName, ALocalRoot: string;
  AReadOnly: Boolean);
var
  R: string;
begin
  inherited Create;
  FClient := AClient;
  if Trim(AServerName) = '' then
    FServerName := C_ZFT_MCP_SERVER_DEFAULT
  else
    FServerName := Trim(AServerName);
  R := Trim(ALocalRoot);
  if R = '' then R := GetCurrentDir;
  FClient := AClient;
  FLocalRoot := ExcludeTrailingPathDelimiter(ExpandFileName(R));
  if FLocalRoot = '' then FLocalRoot := PathDelim;
  FReadOnly := AReadOnly;
  FLock := TCritical.Create;
  FToolCallCount := 0;
  FLastError := '';
end;

destructor TFTMCPCore.Destroy;
begin
  if FLock <> nil then FreeAndNil(FLock);
  inherited Destroy;
end;

function TFTMCPCore.StrProp(const AName, ADesc: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('type', 'string');
  Result.Add('description', ADesc);
end;

function TFTMCPCore.BoolProp(const AName, ADesc: string; ADefault: Boolean): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('type', 'boolean');
  Result.Add('description', ADesc);
  Result.Add('default', ADefault);
end;

function TFTMCPCore.MakeIntProp(const AName, ADesc: string; ADefault: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('type', 'integer');
  Result.Add('description', ADesc);
  Result.Add('default', ADefault);
end;

function TFTMCPCore.MakeTool(const AName, ADesc: string; AProps: TJSONObject;
  ARequired: TJSONArray): TJSONObject;
var
  Schema: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('name', AName);
  Result.Add('description', ADesc);
  Schema := TJSONObject.Create;
  Schema.Add('type', 'object');
  Schema.Add('properties', AProps);
  if ARequired <> nil then
    Schema.Add('required', ARequired);
  Result.Add('inputSchema', Schema);
end;

function TFTMCPCore.ToolDefinitions: TJSONArray;
var
  P: TJSONObject;
  Req: TJSONArray;

  function NewProps: TJSONObject;
  begin
    Result := TJSONObject.Create;
  end;

  function ReqList(const A: array of string): TJSONArray;
  var
    K: Integer;
  begin
    Result := TJSONArray.Create;
    for K := 0 to High(A) do
      Result.Add(A[K]);
  end;

begin
  Result := TJSONArray.Create;

  Result.Add(MakeTool('zft_ping',
    'Check the encrypted LingoFuse tunnel to the zFileTunnel server and return server capabilities.',
    NewProps, nil));

  P := NewProps;
  P.Add('path', StrProp('path', 'Remote directory path relative to the server root. Empty or "." means the root.'));
  Result.Add(MakeTool('zft_list',
    'List files and directories in a remote directory on the zFileTunnel server.',
    P, ReqList(['path'])));

  P := NewProps;
  P.Add('path', StrProp('path', 'Remote file or directory path relative to the server root.'));
  Result.Add(MakeTool('zft_stat',
    'Return metadata (isDir, size, mtime) for a remote file or directory.',
    P, ReqList(['path'])));

  P := NewProps;
  P.Add('path', StrProp('path', 'Remote file path to hash.'));
  Result.Add(MakeTool('zft_hash',
    'Compute the SHA-256 digest of a remote file on the server.',
    P, ReqList(['path'])));

  P := NewProps;
  P.Add('path', StrProp('path', 'New remote directory path relative to the server root.'));
  Result.Add(MakeTool('zft_mkdir',
    'Create a directory on the remote server. Requires a writable server and session.',
    P, ReqList(['path'])));

  P := NewProps;
  P.Add('oldPath', StrProp('oldPath', 'Existing remote path to rename or move.'));
  P.Add('newPath', StrProp('newPath', 'Destination remote path.'));
  Result.Add(MakeTool('zft_rename',
    'Rename or move a remote file or directory. Requires a writable server and session.',
    P, ReqList(['oldPath', 'newPath'])));

  P := NewProps;
  P.Add('path', StrProp('path', 'Remote file or directory path to delete.'));
  P.Add('recursive', BoolProp('recursive', 'Delete directories recursively when true.', False));
  Result.Add(MakeTool('zft_remove',
    'Delete a remote file or directory. Set recursive=true to delete non-empty directories.',
    P, ReqList(['path'])));

  P := NewProps;
  P.Add('localPath', StrProp('localPath', 'Local source file path; relative paths resolve inside the MCP localRoot sandbox.'));
  P.Add('remotePath', StrProp('remotePath', 'Remote destination path relative to the server root.'));
  P.Add('overwrite', BoolProp('overwrite', 'Replace an existing remote file when true.', True));
  P.Add('resume', BoolProp('resume', 'Resume an interrupted upload when a partial file exists.', True));
  Result.Add(MakeTool('zft_upload',
    'Upload a local file to the remote server through the encrypted tunnel.',
    P, ReqList(['localPath', 'remotePath'])));

  P := NewProps;
  P.Add('remotePath', StrProp('remotePath', 'Remote source file path.'));
  P.Add('localPath', StrProp('localPath', 'Local destination file path; relative paths resolve inside the MCP localRoot sandbox. Defaults to the remote file name in localRoot.'));
  P.Add('overwrite', BoolProp('overwrite', 'Replace an existing local file when true.', True));
  P.Add('resume', BoolProp('resume', 'Resume an interrupted download when a partial file exists.', True));
  Result.Add(MakeTool('zft_download',
    'Download a remote file from the server to the local machine through the encrypted tunnel.',
    P, ReqList(['remotePath'])));

  P := NewProps;
  P.Add('localPath', StrProp('localPath', 'Local source directory; relative paths resolve inside the MCP localRoot sandbox.'));
  P.Add('remotePath', StrProp('remotePath', 'Remote destination directory relative to the server root.'));
  P.Add('overwrite', BoolProp('overwrite', 'Replace existing remote files when true.', True));
  P.Add('resume', BoolProp('resume', 'Resume interrupted uploads when true.', True));
  Result.Add(MakeTool('zft_upload_tree',
    'Recursively upload a local directory to the remote server, creating directories as needed.',
    P, ReqList(['localPath', 'remotePath'])));

  P := NewProps;
  P.Add('remotePath', StrProp('remotePath', 'Remote source directory relative to the server root.'));
  P.Add('localPath', StrProp('localPath', 'Local destination directory; relative paths resolve inside localRoot. Defaults to the remote directory name in localRoot.'));
  P.Add('overwrite', BoolProp('overwrite', 'Replace existing local files when true.', True));
  P.Add('resume', BoolProp('resume', 'Resume interrupted downloads when true.', True));
  Result.Add(MakeTool('zft_download_tree',
    'Recursively download a remote directory tree to the local machine.',
    P, ReqList(['remotePath'])));

  P := NewProps;
  P.Add('path', StrProp('path', 'Remote text file path.'));
  P.Add('maxBytes', MakeIntProp('maxBytes', 'Maximum number of bytes to read (default 65536, max 1048576).', 65536));
  Result.Add(MakeTool('zft_read_text',
    'Read a UTF-8 text file from the remote server, truncated to maxBytes when larger.',
    P, ReqList(['path'])));

  P := NewProps;
  P.Add('path', StrProp('path', 'Remote destination text file path.'));
  P.Add('content', StrProp('content', 'UTF-8 text content to write.'));
  P.Add('overwrite', BoolProp('overwrite', 'Replace an existing remote file when true.', True));
  Result.Add(MakeTool('zft_write_text',
    'Write UTF-8 text to a remote file through the encrypted tunnel.',
    P, ReqList(['path', 'content'])));

  P := NewProps;
  P.Add('path', StrProp('path', 'Remote directory to search recursively; empty means the server root.'));
  P.Add('pattern', StrProp('pattern', 'Case-insensitive name substring to match; empty matches every entry.'));
  P.Add('maxResults', MakeIntProp('maxResults', 'Maximum number of matches to return (default 200, max 1000).', 200));
  Result.Add(MakeTool('zft_search',
    'Recursively search remote file and directory names under a remote path.',
    P, ReqList(['path'])));
end;

function TFTMCPCore.CanWrite(out AErr: string): Boolean;
begin
  AErr := '';
  if FReadOnly then
  begin
    AErr := 'MCP bridge is running in read-only mode';
    Exit(False);
  end;
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    AErr := 'client is not connected';
    Exit(False);
  end;
  if FClient.ServerReadOnly then
  begin
    AErr := 'server is running in read-only mode';
    Exit(False);
  end;
  Result := True;
end;

function TFTMCPCore.ResolveLocalPath(const AInput: string; out AFull, AErr: string): Boolean;
var
  P, Root: string;
begin
  Result := False;
  AFull := '';
  AErr := '';
  P := Trim(AInput);
  if P = '' then
  begin
    AErr := 'localPath is required';
    Exit;
  end;
  if LooksAbsolutePath(P) then
    AFull := ExpandFileName(P)
  else
    AFull := ExpandFileName(IncludeTrailingPathDelimiter(FLocalRoot) + P);
  Root := FLocalRoot;
  if not IsWithinRoot(AFull, Root) then
  begin
    AErr := 'local path escapes local-root sandbox: ' + P;
    AFull := '';
    Exit;
  end;
  Result := True;
end;

function TFTMCPCore.ToolPing(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  Info: string;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    AText := 'Error: client is not connected'; AIsError := True; Exit;
  end;
  if not FClient.Ping(Info) then
  begin
    AText := 'Error: ping failed: ' + FClient.LastError; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('serverInfo', Info);
    Obj.Add('label', FClient.ServerLabel);
    Obj.Add('user', FClient.User);
    Obj.Add('readonly', FReadOnly or FClient.ServerReadOnly);
    Obj.Add('chunkSize', FClient.ServerChunkSize);
    Obj.Add('mcpServer', FServerName);
    Obj.Add('mcpVersion', C_ZFT_MCP_VERSION);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolList(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  Path, Err: string;
  Entries: TFTEntries;
  Obj, E: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
begin
  Result := True;
  AIsError := False;
  AText := '';
  Path := Trim(JsonGetStr(AArgs, 'path', ''));
  if Path = '.' then Path := '';
  if not FClient.List(Path, Entries, Err) then
  begin
    AText := 'Error: list failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('path', Path);
    Arr := TJSONArray.Create;
    for I := 0 to High(Entries) do
    begin
      E := TJSONObject.Create;
      E.Add('name', Entries[I].Name);
      E.Add('isDir', Entries[I].IsDir);
      E.Add('size', Entries[I].Size);
      E.Add('mtime', Entries[I].MTimeUnix);
      Arr.Add(E);
    end;
    Obj.Add('entries', Arr);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolStat(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  Path, Err: string;
  IsDir: Boolean;
  Size, MTime: Int64;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  Path := Trim(JsonGetStr(AArgs, 'path', ''));
  if Path = '' then
  begin
    AText := 'Error: path is required'; AIsError := True; Exit;
  end;
  if not FClient.Stat(Path, IsDir, Size, MTime, Err) then
  begin
    AText := 'Error: stat failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('path', Path);
    Obj.Add('isDir', IsDir);
    Obj.Add('size', Size);
    Obj.Add('mtime', MTime);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolHash(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  Path, HashHex, Err: string;
  Size: Int64;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  Path := Trim(JsonGetStr(AArgs, 'path', ''));
  if Path = '' then
  begin
    AText := 'Error: path is required'; AIsError := True; Exit;
  end;
  if not FClient.HashFile(Path, HashHex, Size, Err) then
  begin
    AText := 'Error: hash failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('path', Path);
    Obj.Add('sha256', HashHex);
    Obj.Add('size', Size);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolMkdir(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  Path, Err: string;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  Path := Trim(JsonGetStr(AArgs, 'path', ''));
  if Path = '' then
  begin
    AText := 'Error: path is required'; AIsError := True; Exit;
  end;
  if not FClient.Mkdir(Path, Err) then
  begin
    AText := 'Error: mkdir failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('path', Path);
    Obj.Add('created', True);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolRename(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  OldPath, NewPath, Err: string;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  OldPath := Trim(JsonGetStr(AArgs, 'oldPath', ''));
  NewPath := Trim(JsonGetStr(AArgs, 'newPath', ''));
  if (OldPath = '') or (NewPath = '') then
  begin
    AText := 'Error: oldPath and newPath are required'; AIsError := True; Exit;
  end;
  if not FClient.Rename(OldPath, NewPath, Err) then
  begin
    AText := 'Error: rename failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('oldPath', OldPath);
    Obj.Add('newPath', NewPath);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolRemove(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  Path, Err: string;
  Recursive: Boolean;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  Path := Trim(JsonGetStr(AArgs, 'path', ''));
  if Path = '' then
  begin
    AText := 'Error: path is required'; AIsError := True; Exit;
  end;
  Recursive := JsonGetBool(AArgs, 'recursive', False);
  if not FClient.Remove(Path, Recursive, Err) then
  begin
    AText := 'Error: remove failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('path', Path);
    Obj.Add('recursive', Recursive);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolUpload(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  LocalIn, RemotePath, Full, Err: string;
  Overwrite, Resume: Boolean;
  Size: Int64;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  LocalIn := Trim(JsonGetStr(AArgs, 'localPath', ''));
  RemotePath := Trim(JsonGetStr(AArgs, 'remotePath', ''));
  if RemotePath = '' then
  begin
    AText := 'Error: remotePath is required'; AIsError := True; Exit;
  end;
  if not ResolveLocalPath(LocalIn, Full, Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  if DirectoryExists(Full) then
  begin
    AText := 'Error: localPath is a directory: ' + LocalIn; AIsError := True; Exit;
  end;
  if not FileExists(Full) then
  begin
    AText := 'Error: local file not found: ' + LocalIn; AIsError := True; Exit;
  end;
  if not FTLocalFileSize(Full, Size) then
  begin
    AText := 'Error: cannot read local file size: ' + LocalIn; AIsError := True; Exit;
  end;
  Overwrite := JsonGetBool(AArgs, 'overwrite', True);
  Resume := JsonGetBool(AArgs, 'resume', True);
  if not FClient.UploadFile(Full, RemotePath, Overwrite, Resume, nil, Err) then
  begin
    AText := 'Error: upload failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('localPath', Full);
    Obj.Add('remotePath', RemotePath);
    Obj.Add('size', Size);
    Obj.Add('overwrite', Overwrite);
    Obj.Add('resume', Resume);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolDownload(const AArgs: TJSONObject; out AText: UTF8String; out AIsError: Boolean): Boolean;
var
  RemotePath, LocalIn, Full, Err: string;
  Overwrite, Resume: Boolean;
  Size: Int64;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  RemotePath := Trim(JsonGetStr(AArgs, 'remotePath', ''));
  if RemotePath = '' then
  begin
    AText := 'Error: remotePath is required'; AIsError := True; Exit;
  end;
  LocalIn := Trim(JsonGetStr(AArgs, 'localPath', ''));
  if LocalIn = '' then
    LocalIn := ExtractFileName(StringReplace(RemotePath, '\', '/', [rfReplaceAll]));
  if not ResolveLocalPath(LocalIn, Full, Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  if not ForceDirectories(ExtractFileDir(Full)) then
  begin
    AText := 'Error: cannot create local parent directory for: ' + LocalIn; AIsError := True; Exit;
  end;
  Overwrite := JsonGetBool(AArgs, 'overwrite', True);
  Resume := JsonGetBool(AArgs, 'resume', True);
  if (not Overwrite) and FileExists(Full) then
  begin
    AText := 'Error: local file already exists and overwrite=false: ' + LocalIn; AIsError := True; Exit;
  end;
  if not FClient.DownloadFile(RemotePath, Full, Overwrite, Resume, nil, Err) then
  begin
    AText := 'Error: download failed: ' + Err; AIsError := True; Exit;
  end;
  if not FTLocalFileSize(Full, Size) then Size := 0;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('remotePath', RemotePath);
    Obj.Add('localPath', Full);
    Obj.Add('size', Size);
    Obj.Add('overwrite', Overwrite);
    Obj.Add('resume', Resume);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.UploadTreeRec(const ALocalDir, ARemoteDir: string;
  AOverwrite, AResume: Boolean; out ACount, ABytes: Int64;
  out AErr: string): Boolean;
var
  SR: TSearchRec;
  Code: Integer;
  ChildLocal, ChildRemote, Err, TmpErr: string;
  IsDir: Boolean;
  Size, MTime: Int64;
begin
  Result := False;
  AErr := '';
  if not ForceDirectories(ARemoteDir) then
  begin
    AErr := 'cannot create local directory: ' + ARemoteDir;
    Exit;
  end;
  if not ForceDirectories(IncludeTrailingPathDelimiter(ARemoteDir)) then
  begin
    AErr := 'cannot ensure local directory: ' + ARemoteDir;
    Exit;
  end;
  Code := SysUtils.FindFirst(IncludeTrailingPathDelimiter(ARemoteDir) + '*', faAnyFile, SR);
  if Code <> 0 then
  begin
    AErr := 'cannot enumerate local directory: ' + ARemoteDir;
    Exit;
  end;
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      ChildLocal := IncludeTrailingPathDelimiter(ARemoteDir) + SR.Name;
      if ALocalDir = '' then ChildRemote := SR.Name
      else ChildRemote := ALocalDir + '/' + SR.Name;
      if (SR.Attr and faDirectory) <> 0 then
      begin
        TmpErr := '';
        if (not FClient.Stat(ChildRemote, IsDir, Size, MTime, TmpErr)) or (not IsDir) then
        begin
          Err := '';
          if not FClient.Mkdir(ChildRemote, Err) then
          begin
            AErr := 'mkdir ' + ChildRemote + ' failed: ' + Err;
            Exit;
          end;
        end;
        if not UploadTreeRec(ChildRemote, ChildLocal, AOverwrite, AResume,
          ACount, ABytes, TmpErr) then
        begin
          AErr := TmpErr;
          Exit;
        end;
      end
      else
      begin
        Err := '';
        if not FClient.UploadFile(ChildLocal, ChildRemote, AOverwrite, AResume, nil, Err) then
        begin
          AErr := 'upload ' + ChildRemote + ' failed: ' + Err;
          Exit;
        end;
        Inc(ACount);
        Inc(ABytes, SR.Size);
      end;
    until SysUtils.FindNext(SR) <> 0;
  finally
    SysUtils.FindClose(SR);
  end;
  Result := True;
end;

function TFTMCPCore.DownloadTreeRec(const ARemoteDir, ALocalDir: string;
  AOverwrite, AResume: Boolean; out ACount, ABytes: Int64;
  out AErr: string): Boolean;
var
  Entries: TFTEntries;
  I: Integer;
  ChildRemote, ChildLocal, Err: string;
begin
  Result := False;
  AErr := '';
  if not ForceDirectories(ALocalDir) then
  begin
    AErr := 'cannot create local directory: ' + ALocalDir;
    Exit;
  end;
  if not FClient.List(ARemoteDir, Entries, Err) then
  begin
    AErr := 'list ' + ARemoteDir + ' failed: ' + Err;
    Exit;
  end;
  for I := 0 to High(Entries) do
  begin
    if (Entries[I].Name = '.') or (Entries[I].Name = '..') then Continue;
    if ARemoteDir = '' then ChildRemote := Entries[I].Name
    else ChildRemote := ARemoteDir + '/' + Entries[I].Name;
    ChildLocal := IncludeTrailingPathDelimiter(ALocalDir) + Entries[I].Name;
    if Entries[I].IsDir then
    begin
      if not DownloadTreeRec(ChildRemote, ChildLocal, AOverwrite, AResume,
        ACount, ABytes, Err) then
      begin
        AErr := Err;
        Exit;
      end;
    end
    else
    begin
      Err := '';
      if not FClient.DownloadFile(ChildRemote, ChildLocal, AOverwrite, AResume, nil, Err) then
      begin
        AErr := 'download ' + ChildRemote + ' failed: ' + Err;
        Exit;
      end;
      Inc(ACount);
      Inc(ABytes, Entries[I].Size);
    end;
  end;
  Result := True;
end;

function TFTMCPCore.ToolUploadTree(const AArgs: TJSONObject; out AText: UTF8String;
  out AIsError: Boolean): Boolean;
var
  LocalIn, LocalFull, RemotePath, Err: string;
  Overwrite, Resume: Boolean;
  Files, Bytes: Int64;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  LocalIn := Trim(JsonGetStr(AArgs, 'localPath', ''));
  RemotePath := NormalizeRemote(JsonGetStr(AArgs, 'remotePath', ''));
  if RemotePath = '' then
  begin
    AText := 'Error: remotePath is required'; AIsError := True; Exit;
  end;
  if not ResolveLocalPath(LocalIn, LocalFull, Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  if not DirectoryExists(LocalFull) then
  begin
    AText := 'Error: localPath is not a directory: ' + LocalIn; AIsError := True; Exit;
  end;
  Overwrite := JsonGetBool(AArgs, 'overwrite', True);
  Resume := JsonGetBool(AArgs, 'resume', True);
  Files := 0;
  Bytes := 0;
  if not UploadTreeRec(RemotePath, LocalFull, Overwrite, Resume, Files, Bytes, Err) then
  begin
    AText := 'Error: upload_tree failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('localPath', LocalFull);
    Obj.Add('remotePath', RemotePath);
    Obj.Add('files', Files);
    Obj.Add('bytes', Bytes);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolDownloadTree(const AArgs: TJSONObject; out AText: UTF8String;
  out AIsError: Boolean): Boolean;
var
  RemotePath, LocalIn, LocalFull, Err: string;
  Overwrite, Resume: Boolean;
  Files, Bytes: Int64;
  IsDir: Boolean;
  Size, MTime: Int64;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  RemotePath := NormalizeRemote(JsonGetStr(AArgs, 'remotePath', ''));
  if RemotePath = '' then
  begin
    AText := 'Error: remotePath is required'; AIsError := True; Exit;
  end;
  Err := '';
  if not FClient.Stat(RemotePath, IsDir, Size, MTime, Err) then
  begin
    AText := 'Error: stat failed: ' + Err; AIsError := True; Exit;
  end;
  if not IsDir then
  begin
    AText := 'Error: remotePath is not a directory: ' + RemotePath; AIsError := True; Exit;
  end;
  LocalIn := Trim(JsonGetStr(AArgs, 'localPath', ''));
  if LocalIn = '' then
    LocalIn := ExtractFileName(StringReplace(RemotePath, '\\', '/', [rfReplaceAll]));
  if not ResolveLocalPath(LocalIn, LocalFull, Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  Overwrite := JsonGetBool(AArgs, 'overwrite', True);
  Resume := JsonGetBool(AArgs, 'resume', True);
  Files := 0;
  Bytes := 0;
  if not DownloadTreeRec(RemotePath, LocalFull, Overwrite, Resume, Files, Bytes, Err) then
  begin
    AText := 'Error: download_tree failed: ' + Err; AIsError := True; Exit;
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('remotePath', RemotePath);
    Obj.Add('localPath', LocalFull);
    Obj.Add('files', Files);
    Obj.Add('bytes', Bytes);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolReadText(const AArgs: TJSONObject; out AText: UTF8String;
  out AIsError: Boolean): Boolean;
var
  Path, TempPath, Err: string;
  MaxBytes, ReadN, TotalSize: Integer;
  F: TFileStream;
  Buf: RawByteString;
  Text: UTF8String;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if (FClient = nil) or (not FClient.Authenticated) then
  begin
    AText := 'Error: client is not connected'; AIsError := True; Exit;
  end;
  Path := NormalizeRemote(JsonGetStr(AArgs, 'path', ''));
  if Path = '' then
  begin
    AText := 'Error: path is required'; AIsError := True; Exit;
  end;
  MaxBytes := JsonGetInt(AArgs, 'maxBytes', 65536);
  if MaxBytes < 1 then MaxBytes := 1;
  if MaxBytes > 1048576 then MaxBytes := 1048576;
  ForceDirectories(FLocalRoot);
  TempPath := IncludeTrailingPathDelimiter(FLocalRoot) + '.zft_mcp_read_' +
    IntToStr(GetTickCount64) + '.tmp';
  Err := '';
  if not FClient.DownloadFile(Path, TempPath, True, True, nil, Err) then
  begin
    DeleteFile(TempPath);
    AText := 'Error: download failed: ' + Err; AIsError := True; Exit;
  end;
  try
    TotalSize := 0;
    ReadN := 0;
    try
      F := TFileStream.Create(TempPath, fmOpenRead or fmShareDenyNone);
      try
        TotalSize := F.Size;
        ReadN := MaxBytes;
        if ReadN > TotalSize then ReadN := TotalSize;
        SetLength(Buf, ReadN);
        if ReadN > 0 then F.ReadBuffer(Buf[1], ReadN);
      finally
        F.Free;
      end;
    except
      on E: Exception do
      begin
        AText := 'Error: cannot read downloaded temp file: ' + E.Message;
        AIsError := True;
        Exit;
      end;
    end;
    SetString(Text, PAnsiChar(Buf), ReadN);
    Obj := TJSONObject.Create;
    try
      Obj.Add('ok', True);
      Obj.Add('path', Path);
      Obj.Add('size', TotalSize);
      Obj.Add('bytesRead', ReadN);
      Obj.Add('truncated', ReadN < TotalSize);
      Obj.Add('encoding', 'utf-8');
      Obj.Add('text', string(Text));
      AText := Obj.AsJSON;
    finally
      Obj.Free;
    end;
  finally
    DeleteFile(TempPath);
  end;
end;

function TFTMCPCore.ToolWriteText(const AArgs: TJSONObject; out AText: UTF8String;
  out AIsError: Boolean): Boolean;
var
  Path, Err, TempPath: string;
  Content: string;
  Overwrite: Boolean;
  Bytes: RawByteString;
  F: TFileStream;
  Obj: TJSONObject;
begin
  Result := True;
  AIsError := False;
  AText := '';
  if not CanWrite(Err) then
  begin
    AText := 'Error: ' + Err; AIsError := True; Exit;
  end;
  Path := NormalizeRemote(JsonGetStr(AArgs, 'path', ''));
  if Path = '' then
  begin
    AText := 'Error: path is required'; AIsError := True; Exit;
  end;
  if AArgs = nil then Content := '' else Content := JsonGetStr(AArgs, 'content', '');
  Overwrite := JsonGetBool(AArgs, 'overwrite', True);
  ForceDirectories(FLocalRoot);
  TempPath := IncludeTrailingPathDelimiter(FLocalRoot) + '.zft_mcp_write_' +
    IntToStr(GetTickCount64) + '.tmp';
  Bytes := RawByteString(Content);
  try
    try
      F := TFileStream.Create(TempPath, fmCreate);
      try
        if Length(Bytes) > 0 then F.WriteBuffer(Bytes[1], Length(Bytes));
      finally
        F.Free;
      end;
      Err := '';
      if not FClient.UploadFile(TempPath, Path, Overwrite, False, nil, Err) then
      begin
        AText := 'Error: upload failed: ' + Err; AIsError := True; Exit;
      end;
    except
      on E: Exception do
      begin
        AText := 'Error: write_text failed: ' + E.Message; AIsError := True; Exit;
      end;
    end;
  finally
    DeleteFile(TempPath);
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Add('ok', True);
    Obj.Add('path', Path);
    Obj.Add('bytes', Length(Bytes));
    Obj.Add('overwrite', Overwrite);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ToolSearch(const AArgs: TJSONObject; out AText: UTF8String;
  out AIsError: Boolean): Boolean;
var
  RootPath, Pattern, ListErr: string;
  MaxResults, VisitedDirs: Integer;
  Obj: TJSONObject;
  Arr: TJSONArray;

  procedure Walk(const ADir: string; ADepth: Integer);
  var
    Entries: TFTEntries;
    Err, FullPath, NameUtf8: string;
    I: Integer;
    Matched: Boolean;
    E: TJSONObject;
  begin
    if (Arr.Count >= MaxResults) or (VisitedDirs >= 2000) or (ADepth > 16) then Exit;
    if ListErr <> '' then Exit;
    Inc(VisitedDirs);
    Err := '';
    if not FClient.List(ADir, Entries, Err) then
    begin
      ListErr := 'list ' + ADir + ' failed: ' + Err;
      Exit;
    end;
    for I := 0 to High(Entries) do
    begin
      if Arr.Count >= MaxResults then Exit;
      if (Entries[I].Name = '.') or (Entries[I].Name = '..') then Continue;
      if ADir = '' then FullPath := Entries[I].Name
      else FullPath := ADir + '/' + Entries[I].Name;
      NameUtf8 := UTF8Encode(Entries[I].Name);
      if Pattern = '' then Matched := True
      else Matched := Pos(Pattern, AsciiLower(NameUtf8)) > 0;
      if Matched then
      begin
        E := TJSONObject.Create;
        E.Add('path', FullPath);
        E.Add('name', Entries[I].Name);
        E.Add('isDir', Entries[I].IsDir);
        E.Add('size', Entries[I].Size);
        E.Add('mtime', Entries[I].MTimeUnix);
        Arr.Add(E);
      end;
      if Entries[I].IsDir then
        Walk(FullPath, ADepth + 1);
    end;
  end;

begin
  Result := True;
  AIsError := False;
  AText := '';
  RootPath := NormalizeRemote(JsonGetStr(AArgs, 'path', ''));
  Pattern := AsciiLower(Trim(JsonGetStr(AArgs, 'pattern', '')));
  MaxResults := JsonGetInt(AArgs, 'maxResults', 200);
  if MaxResults < 1 then MaxResults := 1;
  if MaxResults > 1000 then MaxResults := 1000;
  Obj := TJSONObject.Create;
  try
    Arr := TJSONArray.Create;
    ListErr := '';
    VisitedDirs := 0;
    Obj.Add('ok', True);
    Obj.Add('path', RootPath);
    Obj.Add('pattern', Pattern);
    Obj.Add('entries', Arr);
    Walk(RootPath, 0);
    if ListErr <> '' then
    begin
      Obj.Add('ok', False);
      Obj.Add('error', ListErr);
    end;
    Obj.Add('truncated', Arr.Count >= MaxResults);
    Obj.Add('visitedDirs', VisitedDirs);
    AText := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

function TFTMCPCore.ExecuteTool(const AName: string; AArgs: TJSONObject;
  out AText: UTF8String; out AIsError: Boolean): Boolean;
begin
  AText := '';
  AIsError := False;
  Result := True;
  if AName = 'zft_ping' then Result := ToolPing(AArgs, AText, AIsError)
  else if AName = 'zft_list' then Result := ToolList(AArgs, AText, AIsError)
  else if AName = 'zft_stat' then Result := ToolStat(AArgs, AText, AIsError)
  else if AName = 'zft_hash' then Result := ToolHash(AArgs, AText, AIsError)
  else if AName = 'zft_mkdir' then Result := ToolMkdir(AArgs, AText, AIsError)
  else if AName = 'zft_rename' then Result := ToolRename(AArgs, AText, AIsError)
  else if AName = 'zft_remove' then Result := ToolRemove(AArgs, AText, AIsError)
  else if AName = 'zft_upload' then Result := ToolUpload(AArgs, AText, AIsError)
  else if AName = 'zft_download' then Result := ToolDownload(AArgs, AText, AIsError)
  else if AName = 'zft_upload_tree' then Result := ToolUploadTree(AArgs, AText, AIsError)
  else if AName = 'zft_download_tree' then Result := ToolDownloadTree(AArgs, AText, AIsError)
  else if AName = 'zft_read_text' then Result := ToolReadText(AArgs, AText, AIsError)
  else if AName = 'zft_write_text' then Result := ToolWriteText(AArgs, AText, AIsError)
  else if AName = 'zft_search' then Result := ToolSearch(AArgs, AText, AIsError)
  else
  begin
    AText := 'unknown tool: ' + AName;
    AIsError := True;
    Result := False;
  end;
  if Result then Inc(FToolCallCount);
end;

function TFTMCPCore.HandleJson(const AReqText: RawByteString; out ARespText: UTF8String): Boolean;
var
  Root, IdNode, ParamsNode, ArgsNode, NameNode, OwnedArgs, Res: TJSONData;
  Method, ToolName, ToolText, IdJson, ReqProto, Proto, JsonIn: UTF8String;
  HasId, IsNotification, ToolIsError, ToolOk, IdIsNull: Boolean;
  RootObj, ArgsObj, InvokeArgs: TJSONObject;
  ToolsArr: TJSONArray;
begin
  ARespText := '';
  FLastError := '';
  FLock.Enter;
  try
    Root := nil;
    try
      try
        SetString(JsonIn, PAnsiChar(AReqText), Length(AReqText));
        SetCodePage(RawByteString(JsonIn), CP_UTF8, False);
        Root := GetJSON(JsonIn);
      except
        on E: Exception do
        begin
          FLastError := 'parse error: ' + E.Message;
          ARespText := RpcError('null', -32700, FLastError);
          Exit(False);
        end;
      end;
      if (Root = nil) or (Root.JSONType <> jtObject) then
      begin
        ARespText := RpcError('null', -32600, 'invalid JSON-RPC request');
        Exit(False);
      end;
      RootObj := TJSONObject(Root);
      ParamsNode := RootObj.Find('params');
      IdNode := RootObj.Find('id');
      HasId := (IdNode <> nil) and (IdNode.JSONType <> jtNull);
      IdIsNull := (IdNode = nil) or (IdNode.JSONType = jtNull);
      if IdIsNull then IdJson := 'null' else IdJson := IdNode.AsJSON;
      NameNode := RootObj.Find('method');
      if (NameNode = nil) or (NameNode.JSONType <> jtString) then
      begin
        ARespText := RpcError(IdJson, -32600, 'invalid JSON-RPC request: missing method');
        Exit(False);
      end;
      Method := NameNode.AsString;

      if ParamsNode <> nil then
      begin
        if ParamsNode.JSONType = jtObject then
          ArgsNode := ParamsNode
        else
          ArgsNode := nil;
      end
      else
        ArgsNode := nil;

      if (Pos('notifications/', Method) = 1) or (not HasId and (Method <> 'initialize')) then
      begin
        // Notifications never receive a response.
        ARespText := '';
        Exit(True);
      end;

      if Method = 'initialize' then
      begin
        Proto := C_ZFT_MCP_PROTOCOL_DEFAULT;
        ReqProto := '';
        if ArgsNode <> nil then
          ReqProto := JsonGetStr(TJSONObject(ArgsNode), 'protocolVersion', '');
        if (ReqProto = '2025-06-18') or (ReqProto = '2025-03-26') or (ReqProto = '2024-11-05') then
          Proto := ReqProto;
        Res := TJSONObject.Create;
        try
          TJSONObject(Res).Add('protocolVersion', Proto);
          TJSONObject(Res).Add('capabilities', TJSONObject.Create);
          TJSONObject(TJSONObject(Res).Find('capabilities')).Add('tools', TJSONObject.Create);
          TJSONObject(TJSONObject(TJSONObject(Res).Find('capabilities')).Find('tools')).Add('listChanged', False);
          TJSONObject(Res).Add('serverInfo', TJSONObject.Create);
          TJSONObject(TJSONObject(Res).Find('serverInfo')).Add('name', FServerName);
          TJSONObject(TJSONObject(Res).Find('serverInfo')).Add('version', C_ZFT_MCP_VERSION);
          TJSONObject(Res).Add('instructions',
            'zFileTunnel-LF MCP server: encrypted LingoFuse file tunnel tools. ' +
            'Call zft_ping first, then use zft_list / zft_stat / zft_hash for inspection, ' +
            'zft_mkdir / zft_rename / zft_remove for remote management, and ' +
            'zft_upload / zft_download to transfer files. Local paths are confined to localRoot.');
          ARespText := '{"jsonrpc":"2.0","id":' + IdJson + ',"result":' + Res.AsJSON + '}';
        finally
          Res.Free;
        end;
        Exit(True);
      end;

      if Method = 'ping' then
      begin
        ARespText := '{"jsonrpc":"2.0","id":' + IdJson + ',"result":{}}';
        Exit(True);
      end;

      if Method = 'tools/list' then
      begin
        ToolsArr := ToolDefinitions;
        Res := TJSONObject.Create;
        try
          TJSONObject(Res).Add('tools', ToolsArr);
          ToolsArr := nil;
          ARespText := '{"jsonrpc":"2.0","id":' + IdJson + ',"result":' + Res.AsJSON + '}';
        finally
          ToolsArr.Free;
          Res.Free;
        end;
        Exit(True);
      end;

      if Method = 'tools/call' then
      begin
        if ArgsNode = nil then
        begin
          ARespText := RpcError(IdJson, -32602, 'missing params');
          Exit(False);
        end;
        ArgsObj := TJSONObject(ArgsNode);
        NameNode := ArgsObj.Find('name');
        if (NameNode = nil) or (NameNode.JSONType <> jtString) or
          (Trim(NameNode.AsString) = '') then
        begin
          ARespText := RpcError(IdJson, -32602, 'missing tool name');
          Exit(False);
        end;
        ToolName := Trim(NameNode.AsString);
        OwnedArgs := nil;
        InvokeArgs := nil;
        if ArgsObj.Find('arguments') <> nil then
        begin
          if ArgsObj.Find('arguments').JSONType = jtObject then
            InvokeArgs := TJSONObject(ArgsObj.Find('arguments'));
        end;
        if InvokeArgs = nil then
        begin
          OwnedArgs := TJSONObject.Create;
          InvokeArgs := TJSONObject(OwnedArgs);
        end;
        try
          ToolOk := ExecuteTool(ToolName, InvokeArgs, ToolText, ToolIsError);
        finally
          OwnedArgs.Free;
        end;
        if not ToolOk then
        begin
          ARespText := RpcError(IdJson, -32602, ToolText);
          Exit(False);
        end;
        ARespText := ToolEnvelope(IdJson, ToolText, ToolIsError);
        Exit(True);
      end;

      if Method = 'resources/list' then
      begin
        ARespText := '{"jsonrpc":"2.0","id":' + IdJson + ',"result":{"resources":[]}}';
        Exit(True);
      end;

      if Method = 'prompts/list' then
      begin
        ARespText := '{"jsonrpc":"2.0","id":' + IdJson + ',"result":{"prompts":[]}}';
        Exit(True);
      end;

      FLastError := 'method not found: ' + Method;
      ARespText := RpcError(IdJson, -32601, FLastError);
      Exit(False);
    finally
      Root.Free;
    end;
  finally
    FLock.Leave;
  end;
end;

// ---------------------------------------------------------------------------
// Streamable HTTP listener
// ---------------------------------------------------------------------------

function TFTMCPHttpBase.GetBindAddress: string;
begin
  Result := Address;
end;

procedure TFTMCPHttpBase.SetBindAddress(const V: string);
begin
  Address := V;
end;

procedure TFTMCPAcceptThread.Execute;
begin
  Started := True;
  try
    Http.Active := True;
  except
    on E: Exception do ErrorText := E.Message;
  end;
end;

procedure SplitBindAddress(const AAddr: string; out AHost: string; out APort: Word);
var
  S: string;
  P: Integer;
begin
  AHost := '127.0.0.1';
  APort := 19899;
  S := Trim(AAddr);
  if S = '' then Exit;
  if Pos('http://', LowerCase(S)) = 1 then
    Delete(S, 1, 7);
  P := LastDelimiter(':', S);
  if P > 0 then
  begin
    if P > 1 then AHost := Copy(S, 1, P - 1) else AHost := '127.0.0.1';
    APort := Word(StrToIntDef(Copy(S, P + 1, MaxInt), 19899));
  end
  else
    AHost := S;
  if AHost = '' then AHost := '127.0.0.1';
end;

constructor TFTMCPHttpServer.Create(ACore: TFTMCPCore; const ABindAddr, APath, AToken: string);
var
  Txt, UsePath: string;
  P: Integer;
begin
  inherited Create;
  FCore := ACore;
  UsePath := Trim(APath);
  Txt := Trim(ABindAddr);
  if Txt = '' then Txt := C_ZFT_MCP_HTTP_DEFAULT;
  if Pos('http://', LowerCase(Txt)) = 1 then Delete(Txt, 1, 7);
  P := Pos('/', Txt);
  if P > 0 then
  begin
    if UsePath = '' then UsePath := Copy(Txt, P, MaxInt);
    Txt := Copy(Txt, 1, P - 1);
  end;
  SplitBindAddress(Txt, FBindHost, FPort);
  if UsePath = '' then UsePath := C_ZFT_MCP_HTTP_PATH;
  FPath := UsePath;
  if FPath[1] <> '/' then FPath := '/' + FPath;
  FToken := Trim(AToken);
  FHttp := nil;
  FWorker := nil;
  FRunning := False;
  FLastError := '';
  FRequestCount := 0;
end;

destructor TFTMCPHttpServer.Destroy;
begin
  Stop;
  inherited Destroy;
end;

function TFTMCPHttpServer.Start(out AErr: string): Boolean;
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
    FHttp := TFTMCPHttpBase.Create(nil);
    FHttp.Threaded := True;
    FHttp.QueueSize := 32;
    FHttp.AcceptIdleTimeout := 200;
    FHttp.BindAddress := FBindHost;
    FHttp.Port := FPort;
    FHttp.OnRequest := DoRequest;
    FWorker := TFTMCPAcceptThread.Create(True);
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
    Sleep(250);
    if FWorker.Terminated then
    begin
      if FWorker.ErrorText <> '' then AErr := FWorker.ErrorText
      else AErr := 'MCP HTTP listener failed to start';
      FLastError := AErr;
      FreeAndNil(FWorker);
      FreeAndNil(FHttp);
      FRunning := False;
      Exit(False);
    end;
    FRunning := True;
    Result := True;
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
end;

procedure TFTMCPHttpServer.Stop;
begin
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
  if FHttp <> nil then FreeAndNil(FHttp);
  FRunning := False;
end;

procedure TFTMCPHttpServer.DoRequest(Sender: TObject;
  var ARequest: TFPHTTPConnectionRequest; var AResponse: TFPHTTPConnectionResponse);
var
  Method, PathName, AuthHdr, ErrText: string;
  Body: RawByteString;
  Resp: UTF8String;
  P: Integer;
  Obj: TJSONObject;
  Defs: TJSONArray;
  ToolsCount: Integer;
begin
  try
    Inc(FRequestCount);
    AResponse.SetCustomHeader('X-Content-Type-Options', 'nosniff');
    AResponse.SetCustomHeader('Cache-Control', 'no-store');
    AResponse.SetCustomHeader('Referrer-Policy', 'no-referrer');
    Method := UpperCase(Trim(ARequest.Method));
    PathName := ARequest.URL;
    P := Pos('?', PathName);
    if P > 0 then PathName := Copy(PathName, 1, P - 1);

    if (Method = 'GET') and ((PathName = '/health') or (PathName = '')) then
    begin
      Obj := TJSONObject.Create;
      try
        Obj.Add('ok', True);
        Obj.Add('server', FCore.ServerName);
        Obj.Add('version', C_ZFT_MCP_VERSION);
        Obj.Add('transport', 'http');
        Obj.Add('path', FPath);
        Obj.Add('authRequired', FToken <> '');
        Defs := FCore.ToolDefinitions;
        try
          ToolsCount := Defs.Count;
        finally
          Defs.Free;
        end;
        Obj.Add('tools', ToolsCount);
        Obj.Add('calls', FCore.ToolCallCount);
        AResponse.Code := 200;
        AResponse.ContentType := 'application/json; charset=utf-8';
        AResponse.Content := Obj.AsJSON;
      finally
        Obj.Free;
      end;
      Exit;
    end;

    if PathName <> FPath then
    begin
      AResponse.Code := 404;
      AResponse.ContentType := 'application/json; charset=utf-8';
      AResponse.Content := '{"ok":false,"error":"not found"}';
      Exit;
    end;

    if Method = 'OPTIONS' then
    begin
      AResponse.Code := 204;
      AResponse.SetCustomHeader('Allow', 'POST, OPTIONS');
      AResponse.Content := '';
      Exit;
    end;

    if Method <> 'POST' then
    begin
      AResponse.Code := 405;
      AResponse.SetCustomHeader('Allow', 'POST, OPTIONS');
      AResponse.ContentType := 'application/json; charset=utf-8';
      AResponse.Content := '{"ok":false,"error":"method not allowed; use POST"}';
      Exit;
    end;

    if FToken <> '' then
    begin
      AuthHdr := Trim(ARequest.Authorization);
      if (Length(AuthHdr) >= 7) and (LowerCase(Copy(AuthHdr, 1, 7)) = 'bearer ') then
        AuthHdr := Trim(Copy(AuthHdr, 8, MaxInt))
      else
        AuthHdr := '';
      if AuthHdr = '' then
        AuthHdr := Trim(ARequest.GetCustomHeader('X-MCP-Token'));
      if AuthHdr <> FToken then
      begin
        AResponse.Code := 401;
        AResponse.SetCustomHeader('WWW-Authenticate', 'Bearer realm="zfiletunnel-mcp"');
        AResponse.ContentType := 'application/json; charset=utf-8';
        AResponse.Content := '{"ok":false,"error":"unauthorized"}';
        Exit;
      end;
    end;

    Body := BytesAsUtf8(ARequest.Content);
    if (Length(Body) > C_MCP_MAX_BODY) then
    begin
      AResponse.Code := 413;
      AResponse.ContentType := 'application/json; charset=utf-8';
      AResponse.Content := '{"ok":false,"error":"request body too large"}';
      Exit;
    end;
    if Trim(Body) = '' then
    begin
      AResponse.Code := 400;
      AResponse.ContentType := 'application/json; charset=utf-8';
      AResponse.Content := '{"ok":false,"error":"empty request body"}';
      Exit;
    end;

    FCore.HandleJson(Body, Resp);
    if Resp = '' then
    begin
      AResponse.Code := 202;
      AResponse.ContentType := 'application/json; charset=utf-8';
      AResponse.Content := '';
    end
    else
    begin
      AResponse.Code := 200;
      AResponse.ContentType := 'application/json; charset=utf-8';
      AResponse.Content := RawToNative(Resp);
    end;
  except
    on E: Exception do
    begin
      ErrText := E.Message;
      try
        AResponse.Code := 500;
        AResponse.ContentType := 'application/json; charset=utf-8';
        AResponse.Content := RawToNative('{"ok":false,"error":' + JsonStrVal(ErrText) + '}');
      except
      end;
    end;
  end;
end;

end.