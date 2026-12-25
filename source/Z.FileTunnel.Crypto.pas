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
unit Z.FileTunnel.Crypto;

// zFileTunnel-LF application-layer cryptography:
//   * incremental SHA-256 (FIPS 180-4)
//   * HMAC-SHA256 and PBKDF2-HMAC-SHA256
//   * challenge-response authentication proof
//   * AES-256-CBC + HMAC-SHA256 encrypt-then-MAC chunk envelope
//
// All primitives are implemented locally or use Z.Cipher's raw Rijndael
// context, so the project builds on Windows and POSIX with the same units.

{$DEFINE FPC_DELPHI_MODE}
{$I Z.Define.inc}

interface

uses
  SysUtils, Classes, Z.Core, Z.Cipher;

const
  C_FT_HASH_LEN = 32;
  C_FT_BLOCK_LEN = 16;
  C_FT_TOKEN_LEN = 32;
  C_FT_NONCE_LEN = 32;
  C_FT_AUTH_ITERS = 20000;
  C_FT_AUTH_SALT = 'zFileTunnel-LF/auth/v1|';

type
  TFTBytes = TBytes;

  TFTIncrementalSHA256 = record
    State: array [0 .. 7] of LongWord;
    Buf: array [0 .. 63] of Byte;
    BufLen: Integer;
    TotalLen: Int64;
  end;

function BytesOfString(const S: string): TFTBytes;
function StringOfBytes(const B: TFTBytes): string;
function ConcatBytes(const A, B: TFTBytes): TFTBytes;
function CloneBytes(const A: TFTBytes): TFTBytes;

function SHA256Bytes(const Data: TFTBytes): TFTBytes; overload;
function SHA256Bytes(const Data: PByte; Len: Integer): TFTBytes; overload;
function SHA256String(const S: string): TFTBytes;
function SHA256FileHex(const FilePath: string; out HashHex: string; out ErrMsg: string): Boolean;

procedure SHA256Init(out Ctx: TFTIncrementalSHA256);
procedure SHA256Update(var Ctx: TFTIncrementalSHA256; const Data: TFTBytes);
procedure SHA256UpdatePtr(var Ctx: TFTIncrementalSHA256; P: PByte; Len: Integer);
function SHA256Final(var Ctx: TFTIncrementalSHA256): TFTBytes;

function BytesToHex(const B: TFTBytes): string;
function HexToBytes(const H: string; out B: TFTBytes): Boolean;
function ConstantTimeEqual(const A, B: TFTBytes): Boolean;
function ConstantTimeEqualStrings(const A, B: string): Boolean;

function HMACSHA256(const Key, Data: TFTBytes): TFTBytes;
function PBKDF2HMACSHA256(const Password, Salt: TFTBytes; Iterations, DKLen: Integer): TFTBytes;

function RandomBytes(N: Integer): TFTBytes;
function RandomHex(N: Integer): string;

function DeriveAuthKey(const Password, AppName: string): TFTBytes;
function DeriveEncKey(const AuthKey: TFTBytes; const SessionToken: string): TFTBytes;
function DeriveMacKey(const AuthKey: TFTBytes; const SessionToken: string): TFTBytes;
function ComputeAuthProof(const AuthKey: TFTBytes; const User, NonceHex: string): string;

function AES256CBCEncrypt(const Plain, Key: TFTBytes; const IV: TFTBytes): TFTBytes;
function AES256CBCDecrypt(const Cipher, Key: TFTBytes; const IV: TFTBytes;
  out Plain: TFTBytes): Boolean;

// Envelope layout: IV(16) || AES-256-CBC(PKCS#7 plaintext) || HMAC-SHA256(tag 32).
// The HMAC covers AAD || IV || ciphertext.
function SealPayload(const Plain, EncKey, MacKey: TFTBytes;
  const AAD: string): TFTBytes;
function OpenPayload(const Envelope, EncKey, MacKey: TFTBytes;
  const AAD: string; out Plain: TFTBytes): Boolean;

implementation

uses
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  Z.PascalStrings;

type
  {$IFDEF MSWINDOWS}
  TBCryptGenRandom = function(hAlgorithm: Pointer; pbBuffer: PByte;
    cbBuffer: LongWord; dwFlags: LongWord): LongInt; stdcall;
  {$ENDIF}
  TSHA256Block = array [0 .. 15] of LongWord;

const
  SHA256_K: array [0 .. 63] of LongWord = (
    $428a2f98, $71374491, $b5c0fbcf, $e9b5dba5, $3956c25b, $59f111f1, $923f82a4, $ab1c5ed5,
    $d807aa98, $12835b01, $243185be, $550c7dc3, $72be5d74, $80deb1fe, $9bdc06a7, $c19bf174,
    $e49b69c1, $efbe4786, $0fc19dc6, $240ca1cc, $2de92c6f, $4a7484aa, $5cb0a9dc, $76f988da,
    $983e5152, $a831c66d, $b00327c8, $bf597fc7, $c6e00bf3, $d5a79147, $06ca6351, $14292967,
    $27b70a85, $2e1b2138, $4d2c6dfc, $53380d13, $650a7354, $766a0abb, $81c2c92e, $92722c85,
    $a2bfe8a1, $a81a664b, $c24b8b70, $c76c51a3, $d192e819, $d6990624, $f40e3585, $106aa070,
    $19a4c116, $1e376c08, $2748774c, $34b0bcb5, $391c0cb3, $4ed8aa4a, $5b9cca4f, $682e6ff3,
    $748f82ee, $78a5636f, $84c87814, $8cc70208, $90befffa, $a4506ceb, $bef9a3f7, $c67178f2);

function ROR32(X: LongWord; N: Byte): LongWord; inline;
begin
  Result := (X shr N) or (X shl (32 - N));
end;

function BytesOfString(const S: string): TFTBytes;
begin
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

function StringOfBytes(const B: TFTBytes): string;
begin
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function ConcatBytes(const A, B: TFTBytes): TFTBytes;
begin
  SetLength(Result, Length(A) + Length(B));
  if Length(A) > 0 then Move(A[0], Result[0], Length(A));
  if Length(B) > 0 then Move(B[0], Result[Length(A)], Length(B));
end;

function CloneBytes(const A: TFTBytes): TFTBytes;
begin
  SetLength(Result, Length(A));
  if Length(A) > 0 then Move(A[0], Result[0], Length(A));
end;

procedure SHA256Compress(var State: array of LongWord; const Block: PByte);
var
  W: array [0 .. 63] of LongWord;
  A, B, C, D, E, F, G, H: LongWord;
  T1, T2: LongWord;
  I: Integer;
begin
  for I := 0 to 15 do
    W[I] := (LongWord(Block[I * 4]) shl 24) or (LongWord(Block[I * 4 + 1]) shl 16) or
      (LongWord(Block[I * 4 + 2]) shl 8) or LongWord(Block[I * 4 + 3]);
  for I := 16 to 63 do
  begin
    T1 := ROR32(W[I - 2], 17) xor ROR32(W[I - 2], 19) xor (W[I - 2] shr 10);
    T2 := ROR32(W[I - 15], 7) xor ROR32(W[I - 15], 18) xor (W[I - 15] shr 3);
    W[I] := T1 + W[I - 7] + T2 + W[I - 16];
  end;
  A := State[0]; B := State[1]; C := State[2]; D := State[3];
  E := State[4]; F := State[5]; G := State[6]; H := State[7];
  for I := 0 to 63 do
  begin
    T1 := H + (ROR32(E, 6) xor ROR32(E, 11) xor ROR32(E, 25)) +
      ((E and F) xor ((not E) and G)) + SHA256_K[I] + W[I];
    T2 := (ROR32(A, 2) xor ROR32(A, 13) xor ROR32(A, 22)) +
      ((A and B) xor (A and C) xor (B and C));
    H := G; G := F; F := E; E := D + T1;
    D := C; C := B; B := A; A := T1 + T2;
  end;
  Inc(State[0], A); Inc(State[1], B); Inc(State[2], C); Inc(State[3], D);
  Inc(State[4], E); Inc(State[5], F); Inc(State[6], G); Inc(State[7], H);
end;

procedure SHA256Init(out Ctx: TFTIncrementalSHA256);
begin
  FillChar(Ctx, SizeOf(Ctx), 0);
  Ctx.State[0] := $6a09e667;
  Ctx.State[1] := $bb67ae85;
  Ctx.State[2] := $3c6ef372;
  Ctx.State[3] := $a54ff53a;
  Ctx.State[4] := $510e527f;
  Ctx.State[5] := $9b05688c;
  Ctx.State[6] := $1f83d9ab;
  Ctx.State[7] := $5be0cd19;
end;

procedure SHA256UpdatePtr(var Ctx: TFTIncrementalSHA256; P: PByte; Len: Integer);
var
  Take: Integer;
begin
  if (P = nil) or (Len <= 0) then Exit;
  Inc(Ctx.TotalLen, Len);
  if Ctx.BufLen > 0 then
  begin
    Take := 64 - Ctx.BufLen;
    if Take > Len then Take := Len;
    Move(P^, Ctx.Buf[Ctx.BufLen], Take);
    Inc(Ctx.BufLen, Take);
    Inc(P, Take);
    Dec(Len, Take);
    if Ctx.BufLen = 64 then
    begin
      SHA256Compress(Ctx.State, @Ctx.Buf[0]);
      Ctx.BufLen := 0;
    end;
  end;
  while Len >= 64 do
  begin
    SHA256Compress(Ctx.State, P);
    Inc(P, 64);
    Dec(Len, 64);
  end;
  if Len > 0 then
  begin
    Move(P^, Ctx.Buf[0], Len);
    Ctx.BufLen := Len;
  end;
end;

procedure SHA256Update(var Ctx: TFTIncrementalSHA256; const Data: TFTBytes);
begin
  if Length(Data) > 0 then
    SHA256UpdatePtr(Ctx, @Data[0], Length(Data));
end;

function SHA256Final(var Ctx: TFTIncrementalSHA256): TFTBytes;
var
  Bits: Int64;
  Pad: array [0 .. 127] of Byte;
  PadLen: Integer;
  I: Integer;
  W: LongWord;
begin
  Bits := Ctx.TotalLen * 8;
  FillChar(Pad, SizeOf(Pad), 0);
  Pad[0] := $80;
  if Ctx.BufLen < 56 then
    PadLen := 56 - Ctx.BufLen
  else
    PadLen := 120 - Ctx.BufLen;
  SHA256UpdatePtr(Ctx, @Pad[0], PadLen);
  // Append 64-bit big-endian bit length directly; Ctx.TotalLen already
  // includes the padding bytes, so do not call SHA256UpdatePtr again.
  FillChar(Pad, 8, 0);
  for I := 0 to 7 do
    Pad[I] := Byte((Bits shr (56 - I * 8)) and $FF);
  Move(Pad[0], Ctx.Buf[Ctx.BufLen], 8);
  Ctx.BufLen := Ctx.BufLen + 8;
  if Ctx.BufLen = 64 then
    SHA256Compress(Ctx.State, @Ctx.Buf[0]);
  SetLength(Result, 32);
  for I := 0 to 7 do
  begin
    W := Ctx.State[I];
    Result[I * 4] := Byte((W shr 24) and $FF);
    Result[I * 4 + 1] := Byte((W shr 16) and $FF);
    Result[I * 4 + 2] := Byte((W shr 8) and $FF);
    Result[I * 4 + 3] := Byte(W and $FF);
  end;
end;

function SHA256Bytes(const Data: TFTBytes): TFTBytes;
var
  Ctx: TFTIncrementalSHA256;
begin
  SHA256Init(Ctx);
  SHA256Update(Ctx, Data);
  Result := SHA256Final(Ctx);
end;

function SHA256Bytes(const Data: PByte; Len: Integer): TFTBytes;
var
  Ctx: TFTIncrementalSHA256;
begin
  SHA256Init(Ctx);
  SHA256UpdatePtr(Ctx, Data, Len);
  Result := SHA256Final(Ctx);
end;

function SHA256String(const S: string): TFTBytes;
var
  B: TFTBytes;
begin
  B := BytesOfString(S);
  Result := SHA256Bytes(B);
end;

function SHA256FileHex(const FilePath: string; out HashHex: string; out ErrMsg: string): Boolean;
var
  FS: TFileStream;
  Buf: array of Byte;
  Ctx: TFTIncrementalSHA256;
  N: Integer;
begin
  Result := False;
  HashHex := '';
  ErrMsg := '';
  Ctx := Default(TFTIncrementalSHA256);
  try
    FS := TFileStream.Create(FilePath, fmOpenRead or fmShareDenyNone);
    try
      SHA256Init(Ctx);
      SetLength(Buf, 256 * 1024);
      repeat
        N := FS.Read(Buf[0], Length(Buf));
        if N > 0 then
          SHA256UpdatePtr(Ctx, @Buf[0], N);
      until N <= 0;
      HashHex := BytesToHex(SHA256Final(Ctx));
      Result := True;
    finally
      FS.Free;
    end;
  except
    on E: Exception do
      ErrMsg := E.Message;
  end;
end;

function BytesToHex(const B: TFTBytes): string;
const
  HEX: array [0 .. 15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  SetLength(Result, Length(B) * 2);
  for I := 0 to High(B) do
  begin
    Result[I * 2 + 1] := HEX[B[I] shr 4];
    Result[I * 2 + 2] := HEX[B[I] and $0F];
  end;
end;

function HexVal(C: Char): Integer; inline;
begin
  case C of
    '0' .. '9': Result := Ord(C) - Ord('0');
    'a' .. 'f': Result := Ord(C) - Ord('a') + 10;
    'A' .. 'F': Result := Ord(C) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

function HexToBytes(const H: string; out B: TFTBytes): Boolean;
var
  I, Hi, Lo: Integer;
begin
  Result := False;
  SetLength(B, 0);
  if (Length(H) mod 2) <> 0 then Exit;
  SetLength(B, Length(H) div 2);
  I := 1;
  while I <= Length(H) do
  begin
    Hi := HexVal(H[I]);
    Lo := HexVal(H[I + 1]);
    if (Hi < 0) or (Lo < 0) then
    begin
      SetLength(B, 0);
      Exit;
    end;
    B[(I - 1) div 2] := Byte((Hi shl 4) or Lo);
    Inc(I, 2);
  end;
  Result := True;
end;

function ConstantTimeEqual(const A, B: TFTBytes): Boolean;
var
  Diff: Integer;
  I: Integer;
begin
  if Length(A) <> Length(B) then Exit(False);
  Diff := 0;
  for I := 0 to High(A) do
    Diff := Diff or (Integer(A[I]) xor Integer(B[I]));
  Result := Diff = 0;
end;

function ConstantTimeEqualStrings(const A, B: string): Boolean;
var
  Diff: Integer;
  I: Integer;
begin
  if Length(A) <> Length(B) then Exit(False);
  Diff := 0;
  for I := 1 to Length(A) do
    Diff := Diff or (Ord(A[I]) xor Ord(B[I]));
  Result := Diff = 0;
end;

function HMACSHA256(const Key, Data: TFTBytes): TFTBytes;
const
  BLOCK = 64;
var
  K, Inner, Outer, KPad, IPad, OPad: TFTBytes;
  Ctx: TFTIncrementalSHA256;
  I: Integer;
begin
  if Length(Key) > BLOCK then
    K := SHA256Bytes(Key)
  else
    K := CloneBytes(Key);
  SetLength(KPad, BLOCK);
  FillChar(KPad[0], BLOCK, 0);
  if Length(K) > 0 then Move(K[0], KPad[0], Length(K));
  SetLength(IPad, BLOCK);
  SetLength(OPad, BLOCK);
  for I := 0 to BLOCK - 1 do
  begin
    IPad[I] := KPad[I] xor $36;
    OPad[I] := KPad[I] xor $5c;
  end;
  SHA256Init(Ctx);
  SHA256Update(Ctx, IPad);
  SHA256Update(Ctx, Data);
  Inner := SHA256Final(Ctx);
  SHA256Init(Ctx);
  SHA256Update(Ctx, OPad);
  SHA256Update(Ctx, Inner);
  Result := SHA256Final(Ctx);
end;

function PBKDF2HMACSHA256(const Password, Salt: TFTBytes; Iterations, DKLen: Integer): TFTBytes;
var
  Blocks, I, J, Posn, Take: Integer;
  Counter: array [0 .. 3] of Byte;
  CounterBytes: TFTBytes;
  U, T, Msg: TFTBytes;
begin
  if DKLen <= 0 then Exit(nil);
  if Iterations < 1 then Iterations := 1;
  SetLength(Result, DKLen);
  Blocks := (DKLen + 31) div 32;
  Posn := 0;
  for I := 1 to Blocks do
  begin
    Counter[0] := Byte((I shr 24) and $FF);
    Counter[1] := Byte((I shr 16) and $FF);
    Counter[2] := Byte((I shr 8) and $FF);
    Counter[3] := Byte(I and $FF);
    SetLength(CounterBytes, 4);
    Move(Counter[0], CounterBytes[0], 4);
    Msg := ConcatBytes(Salt, CounterBytes);
    U := HMACSHA256(Password, Msg);
    T := CloneBytes(U);
    for J := 2 to Iterations do
    begin
      U := HMACSHA256(Password, U);
      for Take := 0 to High(T) do
        T[Take] := T[Take] xor U[Take];
    end;
    Take := DKLen - Posn;
    if Take > 32 then Take := 32;
    if Take > 0 then
    begin
      Move(T[0], Result[Posn], Take);
      Inc(Posn, Take);
    end;
  end;
end;

function RandomBytes(N: Integer): TFTBytes;
var
  {$IFDEF MSWINDOWS}
  Lib: THandle;
  Fn: Pointer;
  Status: LongInt;
  {$ENDIF}
  FS: TFileStream;
  Got: Integer;
  I: Integer;
  Seed: QWord;
begin
  SetLength(Result, N);
  if N <= 0 then Exit;
  {$IFDEF MSWINDOWS}
  // BCryptGenRandom with BCRYPT_USE_SYSTEM_PREFERRED_RNG (2).
  Lib := LoadLibrary('bcrypt.dll');
  if Lib <> 0 then
  begin
    try
      Fn := GetProcAddress(Lib, 'BCryptGenRandom');
      if Fn <> nil then
      begin
        Status := TBCryptGenRandom(Fn)(nil, @Result[0], LongWord(N), 2);
        if Status = 0 then Exit;
      end;
    finally
      FreeLibrary(Lib);
    end;
  end;
  {$ELSE}
  try
    FS := TFileStream.Create('/dev/urandom', fmOpenRead or fmShareDenyNone);
    try
      Got := 0;
      while Got < N do
      begin
        I := FS.Read(Result[Got], N - Got);
        if I <= 0 then Break;
        Inc(Got, I);
      end;
      if Got = N then Exit;
    finally
      FS.Free;
    end;
  except
    // fall through to the non-cryptographic fallback below
  end;
  {$ENDIF}
  // Fallback (only if the OS RNG is unavailable): time + PRNG. Still never
  // used for password-derived keys, only for nonces/tokens.
  Seed := QWord(GetTimeTick()) xor (QWord(GetCurrentThreadId) shl 32) xor
    QWord(PtrUInt(@Seed));
  RandSeed := LongInt(Seed and $7FFFFFFF);
  for I := 0 to N - 1 do
    Result[I] := Byte(Random(256));
end;

function RandomHex(N: Integer): string;
begin
  Result := BytesToHex(RandomBytes(N));
end;

function DeriveAuthKey(const Password, AppName: string): TFTBytes;
var
  Salt: TFTBytes;
begin
  Salt := BytesOfString(C_FT_AUTH_SALT + LowerCase(AppName));
  Result := PBKDF2HMACSHA256(BytesOfString(Password), Salt, C_FT_AUTH_ITERS, 32);
end;

function DeriveEncKey(const AuthKey: TFTBytes; const SessionToken: string): TFTBytes;
begin
  Result := HMACSHA256(AuthKey, BytesOfString('enc|' + SessionToken));
end;

function DeriveMacKey(const AuthKey: TFTBytes; const SessionToken: string): TFTBytes;
begin
  Result := HMACSHA256(AuthKey, BytesOfString('mac|' + SessionToken));
end;

function ComputeAuthProof(const AuthKey: TFTBytes; const User, NonceHex: string): string;
begin
  Result := BytesToHex(HMACSHA256(AuthKey,
    BytesOfString('auth|' + User + '|' + LowerCase(NonceHex))));
end;

function AES256CBCEncrypt(const Plain, Key: TFTBytes; const IV: TFTBytes): TFTBytes;
var
  Ctx: TRijndaelkey;
  Prev: TRijndaelBlock;
  Block: TRijndaelBlock;
  PadLen, Total, Off, I: Integer;
begin
  if Length(Key) <> 32 then raise Exception.Create('AES-256 key must be 32 bytes');
  if Length(IV) <> C_FT_BLOCK_LEN then raise Exception.Create('AES-CBC IV must be 16 bytes');
  PadLen := C_FT_BLOCK_LEN - (Length(Plain) mod C_FT_BLOCK_LEN);
  Total := Length(Plain) + PadLen;
  SetLength(Result, Total);
  Move(IV[0], Prev[0], C_FT_BLOCK_LEN);
  TRijndael.InitKey(@Key[0], 32, Ctx);
  Off := 0;
  while Off < Total do
  begin
    FillChar(Block, SizeOf(Block), 0);
    for I := 0 to C_FT_BLOCK_LEN - 1 do
    begin
      if Off + I < Length(Plain) then
        Block[I] := Plain[Off + I]
      else if Off + I >= Total - PadLen then
        Block[I] := Byte(PadLen)
      else
        Block[I] := 0;
      Block[I] := Block[I] xor Prev[I];
    end;
    TRijndael.Encrypt(Ctx, Block);
    Move(Block[0], Result[Off], C_FT_BLOCK_LEN);
    Move(Block[0], Prev[0], C_FT_BLOCK_LEN);
    Inc(Off, C_FT_BLOCK_LEN);
  end;
end;

function AES256CBCDecrypt(const Cipher, Key: TFTBytes; const IV: TFTBytes;
  out Plain: TFTBytes): Boolean;
var
  Ctx: TRijndaelkey;
  Prev: TRijndaelBlock;
  Cur: TRijndaelBlock;
  Block: TRijndaelBlock;
  Off, I, PadLen: Integer;
begin
  Result := False;
  SetLength(Plain, 0);
  if Length(Key) <> 32 then Exit;
  if Length(IV) <> C_FT_BLOCK_LEN then Exit;
  if (Length(Cipher) = 0) or ((Length(Cipher) mod C_FT_BLOCK_LEN) <> 0) then Exit;
  TRijndael.InitKey(@Key[0], 32, Ctx);
  Move(IV[0], Prev[0], C_FT_BLOCK_LEN);
  SetLength(Plain, Length(Cipher));
  Off := 0;
  while Off < Length(Cipher) do
  begin
    Move(Cipher[Off], Cur[0], C_FT_BLOCK_LEN);
    Move(Cur[0], Block[0], C_FT_BLOCK_LEN);
    TRijndael.Decrypt(Ctx, Block);
    for I := 0 to C_FT_BLOCK_LEN - 1 do
      Block[I] := Block[I] xor Prev[I];
    Move(Block[0], Plain[Off], C_FT_BLOCK_LEN);
    Move(Cur[0], Prev[0], C_FT_BLOCK_LEN);
    Inc(Off, C_FT_BLOCK_LEN);
  end;
  PadLen := Plain[Length(Plain) - 1];
  if (PadLen < 1) or (PadLen > C_FT_BLOCK_LEN) then Exit;
  for I := Length(Plain) - PadLen to High(Plain) do
    if Plain[I] <> Byte(PadLen) then Exit;
  SetLength(Plain, Length(Plain) - PadLen);
  Result := True;
end;

function SealPayload(const Plain, EncKey, MacKey: TFTBytes;
  const AAD: string): TFTBytes;
var
  IV, Cipher, MacInput, Tag: TFTBytes;
begin
  IV := RandomBytes(C_FT_BLOCK_LEN);
  Cipher := AES256CBCEncrypt(Plain, EncKey, IV);
  MacInput := ConcatBytes(ConcatBytes(BytesOfString(AAD), IV), Cipher);
  Tag := HMACSHA256(MacKey, MacInput);
  Result := ConcatBytes(ConcatBytes(IV, Cipher), Tag);
end;

function OpenPayload(const Envelope, EncKey, MacKey: TFTBytes;
  const AAD: string; out Plain: TFTBytes): Boolean;
var
  IV, Cipher, Tag, MacInput, Calc: TFTBytes;
  CipherLen: Integer;
begin
  Result := False;
  SetLength(Plain, 0);
  if Length(Envelope) < C_FT_BLOCK_LEN * 2 + C_FT_HASH_LEN then Exit;
  CipherLen := Length(Envelope) - C_FT_BLOCK_LEN - C_FT_HASH_LEN;
  if (CipherLen <= 0) or ((CipherLen mod C_FT_BLOCK_LEN) <> 0) then Exit;
  IV := Copy(Envelope, 0, C_FT_BLOCK_LEN);
  Cipher := Copy(Envelope, C_FT_BLOCK_LEN, CipherLen);
  Tag := Copy(Envelope, C_FT_BLOCK_LEN + CipherLen, C_FT_HASH_LEN);
  MacInput := ConcatBytes(ConcatBytes(BytesOfString(AAD), IV), Cipher);
  Calc := HMACSHA256(MacKey, MacInput);
  if not ConstantTimeEqual(Tag, Calc) then Exit;
  Result := AES256CBCDecrypt(Cipher, EncKey, IV, Plain);
end;

end.