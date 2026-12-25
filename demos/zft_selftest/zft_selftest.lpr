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
program zft_selftest;

// Self-test for zFileTunnel-LF:
//   A. SHA-256 / HMAC / PBKDF2 / AES-256-CBC known-answer vectors
//   B. TDFE protocol round-trip
//   C. In-process service tests (path jail, upload/download, tamper, resume)
//   D. LingoFuse loopback mesh tests with the high-level client

{$mode delphi}{$H+}
{$codepage utf8}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Z.Core, Z.DFE,
  Z.FileTunnel.Crypto, Z.FileTunnel.Protocol, Z.FileTunnel.Service,
  Z.FileTunnel.LingoFuse, Z.FileTunnel.Client;

var
  GPass: Integer = 0;
  GFail: Integer = 0;

procedure Check(const Name: string; Cond: Boolean; const Detail: string = '');
begin
  if Cond then
  begin
    Inc(GPass);
    WriteLn('  [PASS] ', Name);
  end
  else
  begin
    Inc(GFail);
    if Detail <> '' then
      WriteLn('  [FAIL] ', Name, ' :: ', Detail)
    else
      WriteLn('  [FAIL] ', Name);
  end;
end;

function HexOf(const B: TFTBytes): string;
begin
  Result := BytesToHex(B);
end;

function MakeTestData(Size, Seed: Integer): TFTBytes;
var
  I: Integer;
begin
  SetLength(Result, Size);
  for I := 0 to Size - 1 do
    Result[I] := Byte((I * 37 + Seed * 11 + (I shr 8)) and $FF);
end;

procedure WriteFileBytes(const Path: string; const Data: TFTBytes);
var
  FS: TFileStream;
begin
  ForceDirectories(ExtractFileDir(Path));
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Length(Data) > 0 then
      FS.WriteBuffer(Data[0], Length(Data));
  finally
    FS.Free;
  end;
end;

function ReadFileBytes(const Path: string): TFTBytes;
var
  FS: TFileStream;
  N: Integer;
begin
  Result := nil;
  if not FileExists(Path) then Exit;
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    N := FS.Size;
    SetLength(Result, N);
    if N > 0 then
      FS.ReadBuffer(Result[0], N);
  finally
    FS.Free;
  end;
end;

procedure DeleteTree(const Path: string);
var
  SR: TSearchRec;
  Full: string;
begin
  if not DirectoryExists(Path) then
  begin
    if FileExists(Path) then DeleteFile(Path);
    Exit;
  end;
  if FindFirst(IncludeTrailingPathDelimiter(Path) + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        Full := IncludeTrailingPathDelimiter(Path) + SR.Name;
        if (SR.Attr and faDirectory) <> 0 then
          DeleteTree(Full)
        else
        begin
          FileSetAttr(Full, 0);
          DeleteFile(Full);
        end;
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(Path);
end;

procedure TestCrypto;
var
  H: TFTBytes;
  Key, Data, Salt, OutB, Plain, Cipher, AADBytes: TFTBytes;
  EncKey, MacKey, Env, Got: TFTBytes;
  Ok: Boolean;
  KeyBuf: array [0..31] of Byte;
  IV: TFTBytes;
  I: Integer;
begin
  WriteLn('[A] crypto known-answer vectors');
  H := SHA256Bytes(BytesOfString('abc'));
  Check('SHA256("abc")', BytesToHex(H) = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad', BytesToHex(H));
  H := SHA256Bytes(nil);
  Check('SHA256("")', BytesToHex(H) = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855', BytesToHex(H));
  H := HMACSHA256(BytesOfString('Jefe'), BytesOfString('what do ya want for nothing?'));
  Check('HMAC-SHA256 RFC4231 #2', BytesToHex(H) = '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843', BytesToHex(H));
  H := PBKDF2HMACSHA256(BytesOfString('password'), BytesOfString('salt'), 1, 32);
  Check('PBKDF2 c=1', BytesToHex(H) = '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b', BytesToHex(H));
  H := PBKDF2HMACSHA256(BytesOfString('password'), BytesOfString('salt'), 2, 32);
  Check('PBKDF2 c=2', BytesToHex(H) = 'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43', BytesToHex(H));

  // FIPS-197 C.3 AES-256 single-block vector (ECB == CBC with zero IV)
  Key := nil; SetLength(Key, 32);
  Check('HexToBytes key', HexToBytes('000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f', Key));
  IV := nil; SetLength(IV, 16);
  Check('HexToBytes zero iv', HexToBytes('00000000000000000000000000000000', IV));
  Plain := nil; SetLength(Plain, 16);
  Check('HexToBytes plain', HexToBytes('00112233445566778899aabbccddeeff', Plain));
  Cipher := AES256CBCEncrypt(Plain, Key, IV);
  Check('AES-256 NIST FIPS-197 block', BytesToHex(Copy(Cipher, 0, 16)) = '8ea2b7ca516745bfeafc49904b496089', BytesToHex(Copy(Cipher, 0, 16)));
  Ok := AES256CBCDecrypt(Cipher, Key, IV, Got);
  Check('AES-256-CBC round-trip 64 bytes', Ok and ConstantTimeEqual(Got, Plain));

  EncKey := SHA256String('enc-key');
  MacKey := SHA256String('mac-key');
  Plain := MakeTestData(1234, 7);
  Env := SealPayload(Plain, EncKey, MacKey, 'aad|test');
  Check('SealPayload/OpenPayload round-trip', OpenPayload(Env, EncKey, MacKey, 'aad|test', Got) and ConstantTimeEqual(Got, Plain));
  Check('OpenPayload rejects bad AAD', not OpenPayload(Env, EncKey, MacKey, 'aad|other', Got));
  if Length(Env) > 10 then Env[10] := Env[10] xor $55;
  Check('OpenPayload rejects tampered ciphertext', not OpenPayload(Env, EncKey, MacKey, 'aad|test', Got));

  Key := RandomBytes(32);
  Data := RandomBytes(64);
  Check('RandomBytes length', (Length(Key) = 32) and (Length(Data) = 64));
  I := 0;
  repeat Inc(I); until (I > 32) or not ConstantTimeEqual(Key, RandomBytes(32));
  Check('RandomBytes not constant', I <= 32);
  EncKey := RandomBytes(32); MacKey := RandomBytes(32);
  Plain := nil;
  Env := SealPayload(Plain, EncKey, MacKey, 'x');
  Check('SealPayload empty-plaintext length', Length(Env) = 16 + 16 + 32);
  Check('OpenPayload empty-plaintext round-trip', OpenPayload(Env, EncKey, MacKey, 'x', Got) and (Length(Got) = 0));
end;

procedure TestProtocol;
var
  Req, Req2: TFTRequest;
  Resp, Resp2: TFTResponse;
  D: TDFE;
  B: TFTBytes;
  Payload: TFTBytes;
begin
  WriteLn('[B] TDFE protocol round-trip');
  Payload := nil; SetLength(Payload, 64);
  Payload[0] := 0; Payload[1] := 255; Payload[13] := 42; Payload[63] := 7;
  Req := NewFTRequest(C_FT_OP_UPLOAD_CHUNK);
  Req.Session := 'sess-token';
  Req.User := 'user';
  Req.Name := 'upload-id';
  Req.Path := 'dir/中文.bin';
  Req.Path2 := 'dir/new.bin';
  Req.Proof := 'proof';
  Req.Text := 'text';
  Req.SHA256 := 'abc123';
  Req.Flags := C_FT_FLAG_OVERWRITE or C_FT_FLAG_RESUME;
  Req.Offset := 12345;
  Req.Size := 64;
  Req.Index := 3;
  Req.Payload := Payload;
  D := EncodeRequest(Req);
  try
    B := PackDFEToBytes(D);
  finally
    DisposeObject(D);
  end;
  D := UnpackDFEFromBytes(B);
  try
    Req2 := DecodeRequest(D);
  finally
    DisposeObject(D);
  end;
  Check('Request scalar round-trip', (Req2.Op = Req.Op) and (Req2.Session = Req.Session) and
    (Req2.Path = Req.Path) and (Req2.SHA256 = Req.SHA256) and (Req2.Offset = Req.Offset) and
    (Req2.Flags = Req.Flags) and (Req2.Index = Req.Index));
  Check('Request binary payload round-trip', ConstantTimeEqual(Req2.Payload, Payload));

  Resp := NewFTResponse;
  Resp.Ok := True;
  Resp.Code := C_FT_E_OK;
  Resp.Session := 's';
  Resp.Nonce := 'n';
  Resp.Text := 't';
  Resp.Path := 'p';
  Resp.Offset := 11;
  Resp.Size := 22;
  Resp.Value := 33;
  Resp.ChunkSize := 65536;
  Resp.SHA256 := 'deadbeef';
  Resp.Payload := Payload;
  SetLength(Resp.Entries, 2);
  Resp.Entries[0].Name := 'alpha';
  Resp.Entries[0].IsDir := True;
  Resp.Entries[0].Size := 0;
  Resp.Entries[0].MTimeUnix := 1700000000;
  Resp.Entries[1].Name := 'beta.bin';
  Resp.Entries[1].IsDir := False;
  Resp.Entries[1].Size := 999;
  Resp.Entries[1].MTimeUnix := 1700000001;
  D := EncodeResponse(Resp);
  try
    B := PackDFEToBytes(D);
  finally
    DisposeObject(D);
  end;
  D := UnpackDFEFromBytes(B);
  try
    Resp2 := DecodeResponse(D);
  finally
    DisposeObject(D);
  end;
  Check('Response scalar round-trip', Resp2.Ok and (Resp2.Code = Resp.Code) and (Resp2.Path = Resp.Path) and
    (Resp2.Offset = Resp.Offset) and (Resp2.Size = Resp.Size) and (Resp2.ChunkSize = Resp.ChunkSize));
  Check('Response payload round-trip', ConstantTimeEqual(Resp2.Payload, Payload));
  Check('Response entries round-trip', (Length(Resp2.Entries) = 2) and (Resp2.Entries[0].Name = 'alpha') and
    Resp2.Entries[0].IsDir and (Resp2.Entries[1].Name = 'beta.bin') and (Resp2.Entries[1].Size = 999) and
    (Resp2.Entries[1].MTimeUnix = 1700000001));
end;

function DirectAuth(Svc: TFileTunnelService; const Password: string;
  out Session: string; out EncKey, MacKey: TFTBytes; out ErrCode: string): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
  AuthKey: TFTBytes;
begin
  Result := False;
  Session := ''; EncKey := nil; MacKey := nil; ErrCode := '';
  Req := NewFTRequest(C_FT_OP_CHALLENGE);
  Resp := Svc.HandleRequest(Req);
  if not Resp.Ok then begin ErrCode := Resp.Code; Exit; end;
  AuthKey := DeriveAuthKey(Password, C_FT_APP_DEFAULT);
  Req := NewFTRequest(C_FT_OP_AUTH);
  Req.User := 'tester';
  Req.Name := Resp.Nonce;
  Req.Proof := ComputeAuthProof(AuthKey, 'tester', Resp.Nonce);
  Resp := Svc.HandleRequest(Req);
  if not Resp.Ok then begin ErrCode := Resp.Code; Exit; end;
  Session := Resp.Session;
  EncKey := DeriveEncKey(AuthKey, Session);
  MacKey := DeriveMacKey(AuthKey, Session);
  Result := True;
end;

function DirectUpload(Svc: TFileTunnelService; const Session: string;
  const EncKey, MacKey, Data: TFTBytes; const Remote: string; Flags: Int64;
  out UploadId: string; out RespOut: TFTResponse): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
  Hash, Off, ChunkSize, Index, Want: Int64;
  Len, N: Int64;
  Plain, Env: TFTBytes;
  AAD, Rel: string;
begin
  Result := False;
  UploadId := '';
  Req := NewFTRequest(C_FT_OP_UPLOAD_BEGIN);
  Req.Session := Session;
  Req.Path := Remote;
  Req.Size := Length(Data);
  Req.SHA256 := BytesToHex(SHA256Bytes(Data));
  Req.Flags := Flags;
  Resp := Svc.HandleRequest(Req);
  RespOut := Resp;
  if not Resp.Ok then Exit;
  UploadId := Resp.Text;
  Rel := Resp.Path;
  Off := Resp.Offset;
  ChunkSize := Resp.ChunkSize;
  Index := Off div ChunkSize;
  Len := Length(Data);
  while Off < Len do
  begin
    Want := ChunkSize;
    if Off + Want > Len then Want := Len - Off;
    Plain := Copy(Data, Off, Want);
    AAD := FTUploadAAD(UploadId, Index, Off, Want, Rel);
    Env := SealPayload(Plain, EncKey, MacKey, AAD);
    Req := NewFTRequest(C_FT_OP_UPLOAD_CHUNK);
    Req.Session := Session;
    Req.Name := UploadId;
    Req.Index := Index;
    Req.Offset := Off;
    Req.Size := Want;
    Req.Payload := Env;
    Resp := Svc.HandleRequest(Req);
    if not Resp.Ok then begin RespOut := Resp; Exit; end;
    Inc(Off, Want);
    Inc(Index);
  end;
  Req := NewFTRequest(C_FT_OP_UPLOAD_COMMIT);
  Req.Session := Session;
  Req.Name := UploadId;
  Resp := Svc.HandleRequest(Req);
  RespOut := Resp;
  Result := Resp.Ok;
end;

function DirectDownload(Svc: TFileTunnelService; const Session: string;
  const EncKey, MacKey: TFTBytes; const Remote: string; StartOff: Int64;
  out Data: TFTBytes): Boolean;
var
  Req: TFTRequest;
  Resp: TFTResponse;
  Id, Rel, AAD: string;
  FileSize, ChunkSize, Off, Index, Want, PlainLen: Int64;
  Env, Plain: TFTBytes;
begin
  Result := False;
  Data := nil;
  Req := NewFTRequest(C_FT_OP_DOWNLOAD_BEGIN);
  Req.Session := Session;
  Req.Path := Remote;
  Req.Offset := StartOff;
  Resp := Svc.HandleRequest(Req);
  if not Resp.Ok then Exit;
  Id := Resp.Text;
  FileSize := Resp.Size;
  ChunkSize := Resp.ChunkSize;
  Off := Resp.Offset;
  Index := Off div ChunkSize;
  while Off < FileSize do
  begin
    Req := NewFTRequest(C_FT_OP_DOWNLOAD_CHUNK);
    Req.Session := Session;
    Req.Name := Id;
    Req.Index := Index;
    Resp := Svc.HandleRequest(Req);
    if not Resp.Ok then Exit;
    PlainLen := Resp.Size;
    Want := ChunkSize;
    if Off + Want > FileSize then Want := FileSize - Off;
    if (Resp.Offset <> Off) or (PlainLen <> Want) then Exit;
    AAD := FTDownloadAAD(Id, Index, Resp.Offset, PlainLen);
    if not OpenPayload(Resp.Payload, EncKey, MacKey, AAD, Plain) then Exit;
    if Length(Plain) <> PlainLen then Exit;
    if StartOff = 0 then
      Data := ConcatBytes(Data, Plain)
    else
      Data := ConcatBytes(Data, Plain);
    Inc(Off, PlainLen);
    Inc(Index);
  end;
  Req := NewFTRequest(C_FT_OP_DOWNLOAD_END);
  Req.Session := Session;
  Req.Name := Id;
  Svc.HandleRequest(Req);
  Result := True;
end;

procedure TestServiceDirect;
const
{$IFDEF MSWINDOWS}
  BadPaths: array[0..6] of string = ('../outside.txt', '..\outside.txt', '/etc/passwd', 'C' + ':/Windows/win.ini', 'a/../../b', 'CON', 'inbox/aux.txt');
{$ELSE}
  BadPaths: array[0..4] of string = ('../outside.txt', '..\outside.txt', '/etc/passwd', 'C' + ':/Windows/win.ini', 'a/../../b');
{$ENDIF}
var
  Root: string;
  Cfg: TFTServiceConfig;
  Svc: TFileTunnelService;
  Session, ErrCode, UploadId: string;
  EncKey, MacKey, Data, Got, Tampered, Env, Plain: TFTBytes;
  Req: TFTRequest;
  Resp: TFTResponse;
  Flags: Int64;
  Ok: Boolean;
  I: Integer;
begin
  WriteLn('[C] direct service: auth, sandbox, upload/download, tamper, resume');
  Root := IncludeTrailingPathDelimiter(GetTempDir()) + 'zft_selftest_svc_' + IntToStr(GetTickCount64);
  ForceDirectories(Root);
  Svc := TFileTunnelService.Create(Root, 'pw-service-test', False, 'svc-test', 64 * 1024);
  try
    // Auth failure then success
    Ok := DirectAuth(Svc, 'wrong-password', Session, EncKey, MacKey, ErrCode);
    Check('direct auth rejects wrong password', (not Ok) and (ErrCode = C_FT_E_AUTH_FAILED), ErrCode);
    Ok := DirectAuth(Svc, 'pw-service-test', Session, EncKey, MacKey, ErrCode);
    Check('direct auth accepts correct password', Ok and (Session <> ''), ErrCode);
    if not Ok then Exit;

    // mkdir / list
    Req := NewFTRequest(C_FT_OP_MKDIR); Req.Session := Session; Req.Path := 'inbox';
    Resp := Svc.HandleRequest(Req);
    Check('mkdir inbox', Resp.Ok and (Resp.Path = 'inbox'), Resp.Code + ' ' + Resp.Error);
    Req := NewFTRequest(C_FT_OP_LIST); Req.Session := Session; Req.Path := '';
    Resp := Svc.HandleRequest(Req);
    Check('list root shows inbox', Resp.Ok and (Length(Resp.Entries) = 1) and Resp.Entries[0].IsDir and (Resp.Entries[0].Name = 'inbox'));

    // path jail
    Ok := True;
    for I := Low(BadPaths) to High(BadPaths) do
    begin
      ErrCode := BadPaths[I];
      Req := NewFTRequest(C_FT_OP_MKDIR); Req.Session := Session; Req.Path := ErrCode;
      Resp := Svc.HandleRequest(Req);
      if Resp.Ok or (Resp.Code <> C_FT_E_BAD_PATH) then
      begin
        Ok := False;
        WriteLn('    accepted or wrong code for path "', ErrCode, '": ', Resp.Code);
      end;
    end;
    Check('path jail rejects traversal/absolute/device paths', Ok);
    ErrCode := '';

    // upload a 150 KiB binary file (3 chunks at 64 KiB)
    Data := MakeTestData(150 * 1024 + 37, 11);
    Flags := C_FT_FLAG_OVERWRITE;
    Ok := DirectUpload(Svc, Session, EncKey, MacKey, Data, 'inbox/alpha.bin', Flags, UploadId, Resp);
    Check('upload 150 KiB (3 chunks)', Ok and (Resp.Ok) and (LowerCase(Resp.SHA256) = BytesToHex(SHA256Bytes(Data))), Resp.Code + ': ' + Resp.Error);

    // hash / stat / list
    Req := NewFTRequest(C_FT_OP_HASH); Req.Session := Session; Req.Path := 'inbox/alpha.bin';
    Resp := Svc.HandleRequest(Req);
    Check('remote hash matches', Resp.Ok and (LowerCase(Resp.SHA256) = BytesToHex(SHA256Bytes(Data))));
    Req := NewFTRequest(C_FT_OP_STAT); Req.Session := Session; Req.Path := 'inbox/alpha.bin';
    Resp := Svc.HandleRequest(Req);
    Check('stat file size', Resp.Ok and (Resp.Offset = 0) and (Resp.Size = Length(Data)));
    Req := NewFTRequest(C_FT_OP_LIST); Req.Session := Session; Req.Path := 'inbox';
    Resp := Svc.HandleRequest(Req);
    Check('list inbox shows alpha.bin', Resp.Ok and (Length(Resp.Entries) = 1) and (Resp.Entries[0].Name = 'alpha.bin') and (Resp.Entries[0].Size = Length(Data)));

    // download full and resumed
    Ok := DirectDownload(Svc, Session, EncKey, MacKey, 'inbox/alpha.bin', 0, Got);
    Check('download full matches', Ok and ConstantTimeEqual(Got, Data));
    Ok := DirectDownload(Svc, Session, EncKey, MacKey, 'inbox/alpha.bin', 64 * 1024, Got);
    Check('download resumed from chunk 1 matches suffix', Ok and ConstantTimeEqual(Got, Copy(Data, 64 * 1024, Length(Data) - 64 * 1024)));

    // tampered chunk rejected
    Req := NewFTRequest(C_FT_OP_UPLOAD_BEGIN); Req.Session := Session;
    Req.Path := 'inbox/tamper.bin'; Req.Size := 100; Req.SHA256 := BytesToHex(SHA256Bytes(MakeTestData(100, 1)));
    Req.Flags := C_FT_FLAG_OVERWRITE;
    Resp := Svc.HandleRequest(Req);
    Ok := Resp.Ok;
    if Ok then
    begin
      UploadId := Resp.Text;
      Plain := MakeTestData(100, 2);
      Env := SealPayload(Plain, EncKey, MacKey, FTUploadAAD(UploadId, 0, 0, 100, Resp.Path));
      Tampered := Copy(Env, 0, Length(Env));
      Tampered[20] := Tampered[20] xor $FF;
      Req := NewFTRequest(C_FT_OP_UPLOAD_CHUNK); Req.Session := Session; Req.Name := UploadId;
      Req.Index := 0; Req.Offset := 0; Req.Size := 100; Req.Payload := Tampered;
      Resp := Svc.HandleRequest(Req);
      Check('tampered upload chunk rejected', (not Resp.Ok) and (Resp.Code = C_FT_E_BAD_TAG), Resp.Code);
      Req := NewFTRequest(C_FT_OP_UPLOAD_ABORT); Req.Session := Session; Req.Name := UploadId;
      Svc.HandleRequest(Req);
    end
    else
      Check('tampered upload chunk rejected', False, 'upload_begin failed: ' + Resp.Error);

    // upload resume: pre-create part file with first chunk
    Data := MakeTestData(140 * 1024 + 3, 21);
    Flags := C_FT_FLAG_OVERWRITE or C_FT_FLAG_RESUME;
    // first chunk is 64 KiB; simulate interrupted upload by writing part file
    WriteFileBytes(IncludeTrailingPathDelimiter(Root) + 'inbox' + PathDelim + 'resume.bin' + C_FT_SUFFIX_PART, Copy(Data, 0, 64 * 1024));
    Ok := DirectUpload(Svc, Session, EncKey, MacKey, Data, 'inbox/resume.bin', Flags, UploadId, Resp);
    Check('upload resumes from existing .zft.part', Ok and (Resp.Ok), Resp.Code + ': ' + Resp.Error);
    Ok := DirectDownload(Svc, Session, EncKey, MacKey, 'inbox/resume.bin', 0, Got);
    Check('resumed upload content matches', Ok and ConstantTimeEqual(Got, Data));

    // rename and remove
    Req := NewFTRequest(C_FT_OP_RENAME); Req.Session := Session; Req.Path := 'inbox/alpha.bin'; Req.Path2 := 'inbox/beta.bin';
    Resp := Svc.HandleRequest(Req);
    Check('rename alpha -> beta', Resp.Ok, Resp.Code);
    Req := NewFTRequest(C_FT_OP_REMOVE); Req.Session := Session; Req.Path := 'inbox';
    Resp := Svc.HandleRequest(Req);
    Check('non-recursive remove non-empty dir rejected', (not Resp.Ok) and (Resp.Code = C_FT_E_NOT_EMPTY), Resp.Code);
    Req := NewFTRequest(C_FT_OP_REMOVE); Req.Session := Session; Req.Path := 'inbox'; Req.Flags := C_FT_FLAG_RECURSIVE;
    Resp := Svc.HandleRequest(Req);
    Check('recursive remove inbox', Resp.Ok, Resp.Code);
    Check('inbox removed from disk', not DirectoryExists(IncludeTrailingPathDelimiter(Root) + 'inbox'));

    // logout rejects subsequent requests
    Req := NewFTRequest(C_FT_OP_LOGOUT); Req.Session := Session;
    Svc.HandleRequest(Req);
    Req := NewFTRequest(C_FT_OP_LIST); Req.Session := Session; Req.Path := '';
    Resp := Svc.HandleRequest(Req);
    Check('logout invalidates session', (not Resp.Ok) and (Resp.Code = C_FT_E_UNAUTHENTICATED), Resp.Code);

    // readonly service
    Cfg := Svc.Config;
    Cfg.ReadOnly := True;
    Svc.Config := Cfg;
    if DirectAuth(Svc, 'pw-service-test', Session, EncKey, MacKey, ErrCode) then
    begin
      Req := NewFTRequest(C_FT_OP_MKDIR); Req.Session := Session; Req.Path := 'blocked';
      Resp := Svc.HandleRequest(Req);
      Check('readonly rejects mkdir', (not Resp.Ok) and (Resp.Code = C_FT_E_READONLY), Resp.Code);
    end
    else
      Check('readonly auth', False, ErrCode);
  finally
    Svc.Free;
    DeleteTree(Root);
  end;
end;

type
  TCountProgress = class(TFTProgressSink)
  public
    Count: Integer;
    LastStage: string;
    LastDone, LastTotal: Int64;
    procedure Report(Done, Total: Int64; const Stage: string); override;
  end;

procedure TCountProgress.Report(Done, Total: Int64; const Stage: string);
begin
  Inc(Count);
  LastStage := Stage;
  LastDone := Done;
  LastTotal := Total;
end;

procedure TestLingoFuseEndToEnd;
const
  TEST_PORT = 19931;
  TEST_PASS = 'pw-lf-e2e-9f3a';
var
  Root, LocalDir, LocalFile, LocalDownload, LocalResume: string;
  Server: TFTLFServer;
  Client: TFTClient;
  Entries: TFTEntries;
  Err, Info, HashHex, RemoteHash: string;
  Size, MTime: Int64;
  IsDir: Boolean;
  Data, Got: TFTBytes;
  Progress: TCountProgress;
  Ok: Boolean;
  PartPath: string;
begin
  WriteLn('[D] LingoFuse loopback end-to-end');
  Root := IncludeTrailingPathDelimiter(GetTempDir()) + 'zft_selftest_lf_' + IntToStr(GetTickCount64);
  LocalDir := Root + PathDelim + 'local';
  ForceDirectories(LocalDir);
  Server := TFTLFServer.Create(Root + PathDelim + 'server', TEST_PASS, False, 'lf-test', C_FT_APP_DEFAULT, 64 * 1024);
  try
    Ok := Server.Start('127.0.0.1:' + IntToStr(TEST_PORT), '', TEST_PASS);
    Check('LingoFuse server start (127.0.0.1:' + IntToStr(TEST_PORT) + ')', Ok, Server.LastError);
    if not Ok then Exit;

    Client := TFTClient.Create(C_FT_APP_DEFAULT);
    try
      Ok := Client.Connect('127.0.0.1:' + IntToStr(TEST_PORT), TEST_PASS, 'tester');
      Check('client connect + challenge auth', Ok, Client.LastError);
      if not Ok then Exit;
      Check('server label/chunk advertised', (Client.ServerLabel = 'lf-test') and (Client.ServerChunkSize = 64 * 1024),
        Client.ServerLabel + ' chunk=' + IntToStr(Client.ServerChunkSize));

      // Ping without auth is also part of the raw transport
      Check('high-level ping', Client.Ping(Info) and (Pos('zFileTunnel-LF', Info) = 1), Info);

      // wrong password client (same-process mesh, app-level auth must fail)
      // NOTE: creating a second client over the same attached mesh is fine.
      // We test it after disconnecting the main client? No: mesh remains; use a
      // separate TFTClient and expect Connect=False at the challenge/auth step.
      // (Implemented below after main operations.)

      // mkdir / list over LingoFuse
      Ok := Client.Mkdir('docs', Err);
      Check('client mkdir docs', Ok, Err);
      Data := MakeTestData(1500, 31);
      LocalFile := LocalDir + PathDelim + 'hello.bin';
      WriteFileBytes(LocalFile, Data);
      Progress := TCountProgress.Create;
      try
        Ok := Client.UploadFile(LocalFile, 'docs/hello.bin', True, False, Progress, Err);
        Check('client upload 1.5 KiB over LingoFuse', Ok and (Progress.Count >= 2) and (Progress.LastStage = UTF8Encode('完成')),
          Err + ' progress=' + IntToStr(Progress.Count));
      finally
        Progress.Free;
      end;

      Ok := Client.HashFile('docs/hello.bin', RemoteHash, Size, Err);
      Check('client remote hash', Ok and (RemoteHash = BytesToHex(SHA256Bytes(Data))) and (Size = Length(Data)), Err);

      LocalDownload := LocalDir + PathDelim + 'hello.out';
      Progress := TCountProgress.Create;
      try
        Ok := Client.DownloadFile('docs/hello.bin', LocalDownload, True, False, Progress, Err);
        Check('client download over LingoFuse', Ok and FileExists(LocalDownload) and (Progress.LastStage = UTF8Encode('完成')), Err);
      finally
        Progress.Free;
      end;
      if FileExists(LocalDownload) then
      begin
        Got := ReadFileBytes(LocalDownload);
        Check('downloaded bytes match uploaded bytes', ConstantTimeEqual(Got, Data));
      end
      else
        Check('downloaded bytes match uploaded bytes', False, 'download file missing');

      // larger 2.5 MiB file: chunking + progress
      Data := MakeTestData(2 * 1024 * 1024 + 512 * 1024 + 17, 41);
      LocalFile := LocalDir + PathDelim + 'large.bin';
      WriteFileBytes(LocalFile, Data);
      Progress := TCountProgress.Create;
      try
        Ok := Client.UploadFile(LocalFile, 'docs/large.bin', True, False, Progress, Err);
        Check('client upload 2.5 MiB (40 chunks)', Ok and (Progress.Count >= 40), Err + ' progress=' + IntToStr(Progress.Count));
      finally
        Progress.Free;
      end;
      Ok := Client.HashFile('docs/large.bin', RemoteHash, Size, Err);
      Check('large file remote hash', Ok and (RemoteHash = BytesToHex(SHA256Bytes(Data))), Err);

      // download resume: pre-create local part with first chunk
      LocalDownload := LocalDir + PathDelim + 'large.resumed.bin';
      LocalResume := LocalDownload + C_FT_SUFFIX_PART;
      Data := MakeTestData(2 * 1024 * 1024 + 512 * 1024 + 17, 41);
      WriteFileBytes(LocalResume, Copy(Data, 0, 64 * 1024));
      Progress := TCountProgress.Create;
      try
        Ok := Client.DownloadFile('docs/large.bin', LocalDownload, True, True, Progress, Err);
        Check('client download resumes from 64 KiB part', Ok and (Progress.Count >= 2), Err);
      finally
        Progress.Free;
      end;
      if FileExists(LocalDownload) then
        Check('resumed download bytes match', ConstantTimeEqual(ReadFileBytes(LocalDownload), Data))
      else
        Check('resumed download bytes match', False, 'missing');

      // upload resume: pre-create server part with first 64 KiB, then upload with resume
      PartPath := Root + PathDelim + 'server' + PathDelim + 'docs' + PathDelim + 'upload_resume.bin' + C_FT_SUFFIX_PART;
      WriteFileBytes(PartPath, Copy(Data, 0, 64 * 1024));
      LocalFile := LocalDir + PathDelim + 'upload_resume.bin';
      WriteFileBytes(LocalFile, Data);
      Progress := TCountProgress.Create;
      try
        Ok := Client.UploadFile(LocalFile, 'docs/upload_resume.bin', True, True, Progress, Err);
        Check('client upload resumes from server 64 KiB part', Ok, Err);
      finally
        Progress.Free;
      end;
      Ok := Client.HashFile('docs/upload_resume.bin', RemoteHash, Size, Err);
      Check('resumed upload remote hash', Ok and (RemoteHash = BytesToHex(SHA256Bytes(Data))), Err);

      // list / stat / rename / delete
      Ok := Client.List('docs', Entries, Err);
      Check('client list docs', Ok and (Length(Entries) >= 3), Err + ' count=' + IntToStr(Length(Entries)));
      Ok := Client.Stat('docs/hello.bin', IsDir, Size, MTime, Err);
      Check('client stat hello.bin', Ok and (not IsDir) and (Size = 1500), Err);
      Ok := Client.Rename('docs/hello.bin', 'docs/hello2.bin', Err);
      Check('client rename', Ok, Err);
      Ok := Client.Remove('docs/hello2.bin', False, Err);
      Check('client remove file', Ok, Err);
      Ok := Client.Remove('docs', True, Err);
      Check('client recursive remove docs', Ok, Err);

      // wrong password over the already prepared mesh must fail app auth
      Ok := Client.Connect('127.0.0.1:' + IntToStr(TEST_PORT), 'definitely-wrong', 'tester');
      Check('wrong password rejected', not Ok, 'unexpectedly authenticated');
    finally
      Client.Free;
    end;
  finally
    Server.Stop;
    Server.Free;
    DeleteTree(Root);
  end;
end;

begin
  WriteLn('zFileTunnel-LF selftest');
  try
    TestCrypto;
    TestProtocol;
    TestServiceDirect;
    TestLingoFuseEndToEnd;
  except
    on E: Exception do
    begin
      Inc(GFail);
      WriteLn('  [FAIL] unhandled exception: ', E.ClassName, ': ', E.Message);
    end;
  end;
  WriteLn(Format('RESULT  pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then Halt(1) else Halt(0);
end.