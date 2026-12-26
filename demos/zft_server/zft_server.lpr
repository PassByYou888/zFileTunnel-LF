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
program zft_server;

// zFileTunnel-LF server: publishes a sandboxed directory tree over LingoFuse.
// Example:
//   zft_server.exe --root=.\deploy\www --listen=0.0.0.0:9897 --password-file=pwd.txt

{$mode delphi}{$H+}
{$codepage utf8}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  SysUtils, Classes, Z.Core,
  Z.FileTunnel.Crypto, Z.FileTunnel.Protocol, Z.FileTunnel.LingoFuse,
  Z.FileTunnel.Web;

const
  VERSION = '2.0.0';

var
  OptRoot, OptListen, OptAdvert, OptApp, OptLabel: string;
  OptPassword, OptPasswordFile, OptClientDir: string;
  OptReadOnly: Boolean = False;
  OptChunk: Int64 = C_FT_CHUNK_SIZE_DEFAULT;
  OptSmokeSeconds: Integer = 0;
  OptSmoke: Boolean = False;
  OptWeb: Boolean = True;
  OptWebAddr: string = '';
  ShowHelp: Boolean = False;

procedure WriteUsage;
begin
  WriteLn('zFileTunnel-LF server ', VERSION);
  WriteLn('用法: zft_server.exe [选项]');
  WriteLn;
  WriteLn('  --root=<目录>             对外发布的根目录（默认 zft_root）');
  WriteLn('  --listen=<地址:端口>      监听地址（默认 0.0.0.0:9897）');
  WriteLn('  --advert=<地址:端口>      服务端对外通告地址（默认由 listen 推导）');
  WriteLn('  --app=<名称>             LingoFuse 应用名（默认 zFileTunnel）');
  WriteLn('  --label=<名称>            向客户端展示的服务标签（默认目录名）');
  WriteLn('  --password=<口令>         认证口令（也可用 --password-file 或环境变量 ZFT_PASSWORD）');
  WriteLn('  --password-file=<文件>    从文本文件首行读取口令');
  WriteLn('  --readonly                只读模式：拒绝上传、删除、改名、建目录');
  WriteLn('  --chunk=<大小>            分块大小，支持 K/M 后缀（默认 1M，最大 4M）');
  WriteLn('  --web=<地址:端口>         内置 Web 控制台监听（默认 0.0.0.0:9898）');
  WriteLn('  --no-web                  禁用内置 Web 控制台');
  WriteLn('  --client-dir=<目录>       Web 客户端下载目录（默认 <程序目录>/clients）');
  WriteLn('  --smoke[=<秒>]            启动后等待若干秒自动退出（默认 2 秒，用于自检）');
  WriteLn('  --help                    显示本帮助');
  WriteLn('  --version                 显示版本');
end;

function ParseSize(const S: string): Int64;
var
  T: string;
  Mult: Int64;
  V: Int64;
  Code: Integer;
begin
  T := LowerCase(Trim(S));
  Mult := 1;
  if (Length(T) > 3) and (Copy(T, Length(T) - 2, 3) = 'kib') then
  begin
    Mult := 1024;
    Delete(T, Length(T) - 2, 3);
  end
  else if (Length(T) > 3) and (Copy(T, Length(T) - 2, 3) = 'mib') then
  begin
    Mult := 1024 * 1024;
    Delete(T, Length(T) - 2, 3);
  end
  else if (Length(T) > 2) and (Copy(T, Length(T) - 1, 2) = 'kb') then
  begin
    Mult := 1024;
    Delete(T, Length(T) - 1, 2);
  end
  else if (Length(T) > 2) and (Copy(T, Length(T) - 1, 2) = 'mb') then
  begin
    Mult := 1024 * 1024;
    Delete(T, Length(T) - 1, 2);
  end
  else if (Length(T) > 1) and (T[Length(T)] = 'k') then
  begin
    Mult := 1024;
    Delete(T, Length(T), 1);
  end
  else if (Length(T) > 1) and (T[Length(T)] = 'm') then
  begin
    Mult := 1024 * 1024;
    Delete(T, Length(T), 1);
  end;
  Val(T, V, Code);
  if (Code <> 0) or (V <= 0) then
    Result := 0
  else
    Result := V * Mult;
end;

function ReadPasswordFile(const Path: string): string;
var
  SL: TStringList;
begin
  Result := '';
  if not FileExists(Path) then
  begin
    WriteLn('错误: 找不到口令文件: ', Path);
    Halt(2);
  end;
  SL := TStringList.Create;
  try
    SL.LoadFromFile(Path);
    if SL.Count > 0 then
      Result := Trim(SL[0]);
  finally
    SL.Free;
  end;
end;

procedure ParseArgs;
var
  I: Integer;
  A, Key, Val: string;
  P: Integer;
begin
  OptRoot := 'zft_root';
  OptListen := C_FT_LISTEN_DEFAULT;
  OptAdvert := '';
  OptApp := C_FT_APP_DEFAULT;
  OptLabel := '';
  OptPassword := '';
  OptPasswordFile := '';
  OptWebAddr := '0.0.0.0:' + IntToStr(C_ZFT_WEB_DEFAULT_PORT);
  I := 1;
  while I <= ParamCount do
  begin
    A := ParamStr(I);
    Inc(I);
    if (A = '--help') or (A = '-h') or (A = '/?') then
    begin
      ShowHelp := True;
      Exit;
    end;
    if (A = '--version') then
    begin
      WriteLn(VERSION);
      Halt(0);
    end;
    if A = '--readonly' then
    begin
      OptReadOnly := True;
      Continue;
    end;
    if A = '--no-web' then
    begin
      OptWeb := False;
      Continue;
    end;
    if Copy(A, 1, 8) = '--smoke=' then
    begin
      OptSmoke := True;
      OptSmokeSeconds := StrToIntDef(Copy(A, 9, MaxInt), 2);
      if OptSmokeSeconds <= 0 then OptSmokeSeconds := 2;
      Continue;
    end;
    if A = '--smoke' then
    begin
      OptSmoke := True;
      OptSmokeSeconds := 2;
      Continue;
    end;
    if Copy(A, 1, 2) <> '--' then
    begin
      WriteLn('错误: 无法识别的参数: ', A);
      Halt(2);
    end;
    P := Pos('=', A);
    if P > 0 then
    begin
      Key := Copy(A, 3, P - 3);
      Val := Copy(A, P + 1, MaxInt);
    end
    else
    begin
      Key := Copy(A, 3, MaxInt);
      // Support "--key value" in addition to "--key=value".
      if I <= ParamCount then
      begin
        Val := ParamStr(I);
        Inc(I);
      end
      else
        Val := '';
    end;
    if Key = 'root' then OptRoot := Val
    else if Key = 'listen' then OptListen := Val
    else if Key = 'advert' then OptAdvert := Val
    else if Key = 'app' then OptApp := Val
    else if Key = 'label' then OptLabel := Val
    else if Key = 'password' then OptPassword := Val
    else if Key = 'password-file' then OptPasswordFile := Val
    else if Key = 'web' then
    begin
      OptWeb := True;
      OptWebAddr := Val;
    end
    else if Key = 'client-dir' then OptClientDir := Val
    else if Key = 'chunk' then
    begin
      OptChunk := ParseSize(Val);
      if OptChunk = 0 then
      begin
        WriteLn('错误: 无效的分块大小: ', Val);
        Halt(2);
      end;
    end
    else
    begin
      WriteLn('错误: 未知选项: --', Key);
      Halt(2);
    end;
  end;
end;

var
  Pwd, Err, WebErr, WebHost: string;
  WebPort, Code: Integer;
  WebServer: TFTWebServer;
  Server: TFTLFServer;
  I: Integer;

function ParseWebAddr(const S: string; out AHost: string; out APort: Integer): Boolean;
var
  P: Integer;
  HostPart, PortPart: string;
begin
  Result := False;
  AHost := '0.0.0.0';
  APort := 0;
  if Trim(S) = '' then Exit;
  P := LastDelimiter(':', S);
  if P > 0 then
  begin
    HostPart := Trim(Copy(S, 1, P - 1));
    PortPart := Trim(Copy(S, P + 1, MaxInt));
  end
  else
  begin
    HostPart := '';
    PortPart := Trim(S);
  end;
  if HostPart <> '' then AHost := HostPart;
  Val(PortPart, APort, Code);
  Result := (Code = 0) and (APort > 0) and (APort <= 65535);
end;

begin
  {$IFDEF MSWINDOWS}
  SetConsoleOutputCP(CP_UTF8);
  {$ENDIF}
  ParseArgs;
  if ShowHelp then
  begin
    WriteUsage;
    Halt(0);
  end;
  Pwd := OptPassword;
  if (Pwd = '') and (OptPasswordFile <> '') then
    Pwd := ReadPasswordFile(OptPasswordFile);
  if (Pwd = '') then
  begin
    Pwd := Trim(GetEnvironmentVariable('ZFT_PASSWORD'));
  end;
  if Pwd = '' then
  begin
    WriteLn('错误: 必须提供服务口令（--password、--password-file 或环境变量 ZFT_PASSWORD）。');
    WriteLn('提示: 生产环境优先使用环境变量或口令文件，避免口令出现在进程命令行中。');
    Halt(2);
  end;
  if OptChunk < 64 * 1024 then
  begin
    WriteLn('错误: 分块大小不能小于 64 KiB。');
    Halt(2);
  end;
  if OptChunk > C_FT_CHUNK_SIZE_MAX then
  begin
    WriteLn('错误: 分块大小不能超过 4 MiB。');
    Halt(2);
  end;
  WebHost := '0.0.0.0';
  WebPort := C_ZFT_WEB_DEFAULT_PORT;
  if OptWeb then
  begin
    if not ParseWebAddr(OptWebAddr, WebHost, WebPort) then
    begin
      WriteLn('错误: 无效的 Web 监听地址: ', OptWebAddr, '（示例: 0.0.0.0:9898）');
      Halt(2);
    end;
  end;
  WebServer := nil;
  try
    Server := TFTLFServer.Create(OptRoot, Pwd, OptReadOnly, OptLabel, OptApp, OptChunk);
  except
    on E: Exception do
    begin
      WriteLn('错误: 初始化服务失败: ', E.Message);
      Halt(1);
    end;
  end;
  I := 0;
  try
    Err := '';
    if not Server.Start(OptListen, OptAdvert, Pwd) then
    begin
      WriteLn('错误: 启动 LingoFuse 服务失败: ', Server.LastError);
      I := 1;
    end
    else
    begin
      WriteLn('zFileTunnel-LF server ', VERSION);
      WriteLn('  root     : ', Server.Service.Config.RootDir);
      WriteLn('  listen   : ', Server.ListenAddr);
      WriteLn('  advert   : ', Server.AdvertAddr);
      WriteLn('  app      : ', Server.AppName);
      WriteLn('  label    : ', Server.Service.Config.LabelName);
      WriteLn('  readonly : ', BoolToStr(OptReadOnly, 'yes', 'no'));
      WriteLn('  chunk    : ', OptChunk, ' bytes');
      if OptWeb then
      begin
        WebServer := TFTWebServer.Create(Server.Service, WebHost, WebPort, OptClientDir);
        WebErr := '';
        if not WebServer.Start(WebErr) then
        begin
          WriteLn('错误: 启动 Web 控制台失败（', WebHost, ':', WebPort, '）: ', WebErr);
          I := 1;
        end
        else
        begin
          if (WebHost = '0.0.0.0') or (WebHost = '::') or (WebHost = '') then
            WriteLn('  web      : http://127.0.0.1:', WebPort, '/  (bind ', WebHost, ':', WebPort, ')')
          else
            WriteLn('  web      : http://', WebHost, ':', WebPort, '/');
          WriteLn('  clients  : ', WebServer.ClientDir);
        end;
      end;
      Flush(Output);
      if I = 0 then
      begin
        if OptSmoke then
        begin
          WriteLn('  smoke    : waiting ', OptSmokeSeconds, ' s ...');
          for I := 1 to OptSmokeSeconds * 10 do
            Sleep(100);
          WriteLn(Format('SMOKE_OK calls=%d auth=%d web=%s', [Server.CallCount,
            Server.Service.AuthCount, BoolToStr((WebServer <> nil) and WebServer.Running, 'yes', 'no')]));
          I := 0;
        end
        else
        begin
          WriteLn('服务已就绪，按 Enter 停止...');
          if not EOF(Input) then
            ReadLn
          else
            while True do
              Sleep(500);
        end;
      end;
    end;
  finally
    if WebServer <> nil then
    begin
      WebServer.Stop;
      WebServer.Free;
      WebServer := nil;
    end;
    WriteLn(Format('停止服务。calls=%d auths=%d bytes_up=%d bytes_down=%d',
      [Server.CallCount, Server.Service.AuthCount, Server.Service.BytesUp, Server.Service.BytesDown]));
    Server.Stop;
    Server.Free;
  end;
  if I <> 0 then Halt(I);
end.