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
unit Z.FileTunnel.Protocol;

// zFileTunnel-LF wire protocol v1.
//
// Every LingoFuse API maps to one operation name (ping, challenge, auth,
// list, upload_chunk, ...). Requests and responses are TDFE frames: scalar
// fields first, then one binary payload stream, then the optional directory
// entry table. TDFE keeps strings and binary payloads UTF-8/byte safe.

{$DEFINE FPC_DELPHI_MODE}
{$I Z.Define.inc}

interface

uses
  {$IFNDEF MSWINDOWS}cwstring,{$ENDIF}
  SysUtils, Classes, Z.Core, Z.PascalStrings, Z.DFE, Z.MemoryStream;

const
  C_FT_PROTOCOL_VERSION = 1;
  C_FT_APP_DEFAULT = 'zFileTunnel';
  C_FT_ADDR_DEFAULT = '127.0.0.1:9897';
  C_FT_LISTEN_DEFAULT = '0.0.0.0:9897';
  C_FT_CHUNK_SIZE_DEFAULT = 1024 * 1024;
  C_FT_CHUNK_SIZE_MAX = 4 * 1024 * 1024;
  C_FT_SUFFIX_PART = '.zft.part';
  C_FT_CALL_TIMEOUT_DEFAULT = 30000;
  C_FT_HANDSHAKE_TIMEOUT = 60000;
  C_FT_MAX_ENTRIES = 200000;

  C_FT_FLAG_OVERWRITE = 1;
  C_FT_FLAG_RESUME = 2;
  C_FT_FLAG_RECURSIVE = 4;

  C_FT_OP_PING = 'ping';
  C_FT_OP_CHALLENGE = 'challenge';
  C_FT_OP_AUTH = 'auth';
  C_FT_OP_LOGOUT = 'logout';
  C_FT_OP_LIST = 'list';
  C_FT_OP_STAT = 'stat';
  C_FT_OP_MKDIR = 'mkdir';
  C_FT_OP_REMOVE = 'remove';
  C_FT_OP_RENAME = 'rename';
  C_FT_OP_HASH = 'hash';
  C_FT_OP_UPLOAD_BEGIN = 'upload_begin';
  C_FT_OP_UPLOAD_CHUNK = 'upload_chunk';
  C_FT_OP_UPLOAD_COMMIT = 'upload_commit';
  C_FT_OP_UPLOAD_ABORT = 'upload_abort';
  C_FT_OP_DOWNLOAD_BEGIN = 'download_begin';
  C_FT_OP_DOWNLOAD_CHUNK = 'download_chunk';
  C_FT_OP_DOWNLOAD_END = 'download_end';

  C_FT_E_OK = 'ok';
  C_FT_E_BAD_REQUEST = 'bad_request';
  C_FT_E_AUTH_FAILED = 'auth_failed';
  C_FT_E_UNAUTHENTICATED = 'unauthenticated';
  C_FT_E_FORBIDDEN = 'forbidden';
  C_FT_E_READONLY = 'readonly';
  C_FT_E_NOT_FOUND = 'not_found';
  C_FT_E_ALREADY_EXISTS = 'already_exists';
  C_FT_E_NOT_DIR = 'not_dir';
  C_FT_E_IS_DIR = 'is_dir';
  C_FT_E_NOT_EMPTY = 'not_empty';
  C_FT_E_BAD_PATH = 'bad_path';
  C_FT_E_BAD_TAG = 'bad_tag';
  C_FT_E_BAD_OFFSET = 'bad_offset';
  C_FT_E_BAD_STATE = 'bad_state';
  C_FT_E_TOO_LARGE = 'too_large';
  C_FT_E_HASH_MISMATCH = 'hash_mismatch';
  C_FT_E_TRANSPORT = 'transport_error';
  C_FT_E_IO = 'io_error';
  C_FT_E_INTERNAL = 'internal_error';

type
  TFTBytes = TBytes;

  TFTEntry = record
    Name: string;
    IsDir: Boolean;
    Size: Int64;
    MTimeUnix: Int64;
  end;
  TFTEntries = array of TFTEntry;

  TFTRequest = record
    Op: string;
    Session: string;
    User: string;
    Name: string;
    Path: string;
    Path2: string;
    Proof: string;
    Text: string;
    SHA256: string;
    Flags: Int64;
    Offset: Int64;
    Size: Int64;
    Index: Int64;
    Payload: TFTBytes;
  end;

  TFTResponse = record
    Ok: Boolean;
    Code: string;
    Error: string;
    Session: string;
    Nonce: string;
    Text: string;
    Path: string;
    Offset: Int64;
    Size: Int64;
    Value: Int64;
    ChunkSize: Int64;
    SHA256: string;
    Payload: TFTBytes;
    Entries: TFTEntries;
  end;

function NewFTRequest(const AOp: string = ''): TFTRequest;
function NewFTResponse: TFTResponse;
function FTErrorResponse(const ACode, AError: string): TFTResponse;

function FTNativeToUtf8(const S: string): string;
function FTUtf8ToNative(const S: string): string;

function EncodeRequest(const Req: TFTRequest): TDFE;
function DecodeRequest(D: TDFE): TFTRequest;
function EncodeResponse(const Resp: TFTResponse): TDFE;
function DecodeResponse(D: TDFE): TFTResponse;
function PackDFEToBytes(D: TDFE): TFTBytes;
function UnpackDFEFromBytes(const B: TFTBytes): TDFE;

function FTFlagsHas(Flags: Int64; Flag: Int64): Boolean;
function FTMakeErrorCode(const Code: string): string;
function FTUtf8PathToken(const S: string): string;
function FTUploadAAD(const UploadId: string; Index, Offset, PlainSize: Int64;
  const RemoteRel: string): string;
function FTUploadAADLegacyNative(const UploadId: string; Index, Offset,
  PlainSize: Int64; const RemoteRel: string): RawByteString;
function FTDownloadAAD(const DownloadId: string; Index, Offset, PlainSize: Int64): string;

implementation

function NewFTRequest(const AOp: string): TFTRequest;
begin
  Result.Op := AOp;
  Result.Session := '';
  Result.User := '';
  Result.Name := '';
  Result.Path := '';
  Result.Path2 := '';
  Result.Proof := '';
  Result.Text := '';
  Result.SHA256 := '';
  Result.Flags := 0;
  Result.Offset := 0;
  Result.Size := 0;
  Result.Index := 0;
  Result.Payload := nil;
end;

function NewFTResponse: TFTResponse;
begin
  Result.Ok := False;
  Result.Code := '';
  Result.Error := '';
  Result.Session := '';
  Result.Nonce := '';
  Result.Text := '';
  Result.Path := '';
  Result.Offset := 0;
  Result.Size := 0;
  Result.Value := 0;
  Result.ChunkSize := 0;
  Result.SHA256 := '';
  Result.Payload := nil;
  Result.Entries := nil;
end;

function FTErrorResponse(const ACode, AError: string): TFTResponse;
begin
  Result := NewFTResponse;
  Result.Ok := False;
  Result.Code := ACode;
  Result.Error := AError;
end;

// Internal strings use the platform ANSI code page; the wire format is UTF-8.
function FTNativeToUtf8(const S: string): string;
var
  W: UnicodeString;
begin
  if S = '' then Exit('');
  W := S;
  Result := UTF8Encode(W);
end;

function FTUtf8ToNative(const S: string): string;
var
  W: UnicodeString;
begin
  if S = '' then Exit('');
  W := UTF8Decode(S);
  Result := W;
end;

function EncodeRequest(const Req: TFTRequest): TDFE;
var
  MS: TMS64;
begin
  Result := TDFE.Create;
  Result.WriteString(FTNativeToUtf8(Req.Op));
  Result.WriteString(FTNativeToUtf8(Req.Session));
  Result.WriteString(FTNativeToUtf8(Req.User));
  Result.WriteString(FTNativeToUtf8(Req.Name));
  Result.WriteString(FTNativeToUtf8(Req.Path));
  Result.WriteString(FTNativeToUtf8(Req.Path2));
  Result.WriteString(FTNativeToUtf8(Req.Proof));
  Result.WriteString(FTNativeToUtf8(Req.Text));
  Result.WriteString(FTNativeToUtf8(Req.SHA256));
  Result.WriteInt64(Req.Flags);
  Result.WriteInt64(Req.Offset);
  Result.WriteInt64(Req.Size);
  Result.WriteInt64(Req.Index);
  MS := TMS64.Create;
  try
    if Length(Req.Payload) > 0 then
      MS.WriteBytes(Req.Payload);
    Result.WriteStream(MS);
  finally
    DisposeObject(MS);
  end;
end;

function DecodeRequest(D: TDFE): TFTRequest;
var
  MS: TMS64;
begin
  Result := NewFTRequest('');
  if D = nil then Exit;
  if D.Reader.NotEnd then Result.Op := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Session := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.User := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Name := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Path := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Path2 := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Proof := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Text := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.SHA256 := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Flags := D.Reader.ReadInt64;
  if D.Reader.NotEnd then Result.Offset := D.Reader.ReadInt64;
  if D.Reader.NotEnd then Result.Size := D.Reader.ReadInt64;
  if D.Reader.NotEnd then Result.Index := D.Reader.ReadInt64;
  if D.Reader.NotEnd then
  begin
    MS := TMS64.Create;
    try
      D.Reader.ReadStream(MS);
      if MS.Size > 0 then
      begin
        SetLength(Result.Payload, MS.Size);
        Move(MS.Memory^, Result.Payload[0], MS.Size);
      end;
    finally
      DisposeObject(MS);
    end;
  end;
end;

function EncodeResponse(const Resp: TFTResponse): TDFE;
var
  MS: TMS64;
  I: Integer;
begin
  Result := TDFE.Create;
  Result.WriteBool(Resp.Ok);
  Result.WriteString(FTNativeToUtf8(Resp.Code));
  Result.WriteString(FTNativeToUtf8(Resp.Error));
  Result.WriteString(FTNativeToUtf8(Resp.Session));
  Result.WriteString(FTNativeToUtf8(Resp.Nonce));
  Result.WriteString(FTNativeToUtf8(Resp.Text));
  Result.WriteString(FTNativeToUtf8(Resp.Path));
  Result.WriteInt64(Resp.Offset);
  Result.WriteInt64(Resp.Size);
  Result.WriteInt64(Resp.Value);
  Result.WriteInt64(Resp.ChunkSize);
  Result.WriteString(FTNativeToUtf8(Resp.SHA256));
  MS := TMS64.Create;
  try
    if Length(Resp.Payload) > 0 then
      MS.WriteBytes(Resp.Payload);
    Result.WriteStream(MS);
  finally
    DisposeObject(MS);
  end;
  Result.WriteInt64(Length(Resp.Entries));
  for I := 0 to High(Resp.Entries) do
  begin
    Result.WriteString(FTNativeToUtf8(Resp.Entries[I].Name));
    Result.WriteBool(Resp.Entries[I].IsDir);
    Result.WriteInt64(Resp.Entries[I].Size);
    Result.WriteInt64(Resp.Entries[I].MTimeUnix);
  end;
end;

function DecodeResponse(D: TDFE): TFTResponse;
var
  MS: TMS64;
  Count, I: Int64;
begin
  Result := NewFTResponse;
  if D = nil then Exit;
  if D.Reader.NotEnd then Result.Ok := D.Reader.ReadBool;
  if D.Reader.NotEnd then Result.Code := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Error := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Session := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Nonce := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Text := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Path := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then Result.Offset := D.Reader.ReadInt64;
  if D.Reader.NotEnd then Result.Size := D.Reader.ReadInt64;
  if D.Reader.NotEnd then Result.Value := D.Reader.ReadInt64;
  if D.Reader.NotEnd then Result.ChunkSize := D.Reader.ReadInt64;
  if D.Reader.NotEnd then Result.SHA256 := FTUtf8ToNative(D.Reader.ReadString);
  if D.Reader.NotEnd then
  begin
    MS := TMS64.Create;
    try
      D.Reader.ReadStream(MS);
      if MS.Size > 0 then
      begin
        SetLength(Result.Payload, MS.Size);
        Move(MS.Memory^, Result.Payload[0], MS.Size);
      end;
    finally
      DisposeObject(MS);
    end;
  end;
  if D.Reader.NotEnd then
  begin
    Count := D.Reader.ReadInt64;
    if (Count < 0) or (Count > C_FT_MAX_ENTRIES) then
      Count := 0;
    SetLength(Result.Entries, Count);
    for I := 0 to Count - 1 do
    begin
      if not D.Reader.NotEnd then Break;
      Result.Entries[I].Name := FTUtf8ToNative(D.Reader.ReadString);
      if D.Reader.NotEnd then Result.Entries[I].IsDir := D.Reader.ReadBool;
      if D.Reader.NotEnd then Result.Entries[I].Size := D.Reader.ReadInt64;
      if D.Reader.NotEnd then Result.Entries[I].MTimeUnix := D.Reader.ReadInt64;
    end;
  end;
end;

function PackDFEToBytes(D: TDFE): TFTBytes;
begin
  Result := nil;
  if D <> nil then
    D.EncodeToBytes(False, True, Result);
end;

function UnpackDFEFromBytes(const B: TFTBytes): TDFE;
var
  Tmp: TFTBytes;
begin
  Result := nil;
  if Length(B) = 0 then Exit;
  try
    Tmp := Copy(B, 0, Length(B));
    Result := TDFE.Create;
    Result.DecodeFromBytes(Tmp, True);
  except
    FreeAndNil(Result);
  end;
end;

function FTFlagsHas(Flags: Int64; Flag: Int64): Boolean;
begin
  Result := (Flags and Flag) <> 0;
end;

function FTMakeErrorCode(const Code: string): string;
begin
  if Code = '' then
    Result := C_FT_E_INTERNAL
  else
    Result := Code;
end;

function FTUtf8PathToken(const S: string): string;
var
  W: UnicodeString;
  U: RawByteString;
  I: Integer;
  NeedsHex: Boolean;
begin
  if S = '' then Exit('');
  W := S;
  if W = '' then Exit('');
  U := UTF8Encode(W);
  NeedsHex := False;
  for I := 1 to Length(U) do
    if (Ord(U[I]) < $20) or (Ord(U[I]) > $7E) or (U[I] = '|') then
    begin
      NeedsHex := True;
      Break;
    end;
  if not NeedsHex then Exit(string(U));
  Result := 'u8hex:';
  for I := 1 to Length(U) do
    Result := Result + LowerCase(IntToHex(Ord(U[I]), 2));
end;

function FTUploadAAD(const UploadId: string; Index, Offset, PlainSize: Int64;
  const RemoteRel: string): string;
begin
  // Keep the AAD byte-identical in every process. The old expression mixed
  // UTF-8 text with the process DefaultSystemCodePage, so a 936 console
  // server wrote GBK path bytes while a 65001 LCL GUI wrote UTF-8 bytes.
  // FTUtf8PathToken is pure ASCII, so concatenation cannot re-encode it.
  Result := 'zft1|upload|' + UploadId + '|' + IntToStr(Index) + '|' +
    IntToStr(Offset) + '|' + IntToStr(PlainSize) + '|' +
    FTUtf8PathToken(RemoteRel);
end;

function FTUploadAADLegacyNative(const UploadId: string; Index, Offset,
  PlainSize: Int64; const RemoteRel: string): RawByteString;
var
  Prefix: RawByteString;
begin
  Prefix := 'zft1|upload|' + UploadId + '|' + IntToStr(Index) + '|' +
    IntToStr(Offset) + '|' + IntToStr(PlainSize) + '|';
  SetLength(Result, Length(Prefix) + Length(RemoteRel));
  if Length(Prefix) > 0 then
    Move(Prefix[1], Result[1], Length(Prefix));
  if Length(RemoteRel) > 0 then
    Move(RemoteRel[1], Result[Length(Prefix) + 1], Length(RemoteRel));
end;

function FTDownloadAAD(const DownloadId: string; Index, Offset, PlainSize: Int64): string;
begin
  Result := 'zft1|download|' + DownloadId + '|' + IntToStr(Index) + '|' +
    IntToStr(Offset) + '|' + IntToStr(PlainSize);
end;

initialization
  {$IFNDEF MSWINDOWS}
  // Linux/macOS use UTF-8 as the native ANSI code page.  Without cwstring +
  // this setting FPC converts UnicodeString back to AnsiString as ASCII
  // ('??'), which corrupts Chinese paths coming from fpjson.
  SetMultiByteConversionCodePage(CP_UTF8);
  DefaultSystemCodePage := CP_UTF8;
  {$ENDIF}

end.
