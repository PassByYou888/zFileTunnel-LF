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
// Double-click (no arguments) starts a zero-config local share with a random
// password, opens the built-in Web console and stays open.
// Example (advanced):
//   zft_server.exe --root=.\deploy\www --listen=0.0.0.0:9897 --password-file=pwd.txt

{$mode delphi}{$H+}
{$codepage utf8}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  {$IFDEF MSWINDOWS}Windows, ShellApi,{$ENDIF}
  SysUtils, Classes, Z.Core,
  Z.FileTunnel.Crypto, Z.FileTunnel.Protocol, Z.FileTunnel.LingoFuse,
  Z.FileTunnel.Web;

const
  VERSION = '5.1.0';

var
  OptRoot, OptListen, OptAdvert, OptApp, OptLabel: string;
  OptPassword, OptPasswordFile, OptClientDir: string;
  OptReadOnly: Boolean = False;
  OptChunk: Int64 = C_FT_CHUNK_SIZE_DEFAULT;
  OptSmokeSeconds: Integer = 0;
  OptSmoke: Boolean = False;
  OptWeb: Boolean = True;
  OptWebAddr: string = '';
  OptNoBrowser: Boolean = False;
  OptNoPause: Boolean = False;
  AutoShare: Boolean = False;
  ShowHelp: Boolean = False;

{$IFDEF MSWINDOWS}
procedure OutLn(const S: string);
var
  H: THandle;
  Raw: UTF8String;
  Written: DWORD;
begin
  // Windows: switch the console output code page to UTF-8 and write raw UTF-8
  // bytes to every handle (conhost, Windows Terminal, pipes, redirected files).
  // This avoids both the old WriteLn ANSI conversion mojibake and any
  // wide-string conversion surprises.
  H := GetStdHandle(STD_OUTPUT_HANDLE);
  if (H = INVALID_HANDLE_VALUE) or (H = 0) then Exit;
  if GetFileType(H) = FILE_TYPE_CHAR then
    SetConsoleOutputCP(CP_UTF8);
  Raw := UTF8String(S) + UTF8String(#13#10);
  if Length(Raw) > 0 then
    WriteFile(H, Raw[1], Length(Raw), Written, nil);
end;

function IsOwnConsole: Boolean;
var
  Pids: array[0..3] of DWORD;
begin
  Result := GetConsoleProcessList(@Pids, 4) = 1;
end;

procedure OpenBrowser(const URL: string);
var
  W: UnicodeString;
begin
  W := UnicodeString(UTF8Decode(URL));
  ShellExecuteW(0, 'open', PWideChar(W), nil, nil, SW_SHOWNORMAL);
end;
{$ELSE}
procedure OutLn(const S: string);
begin
  WriteLn(S);
end;

function IsOwnConsole: Boolean;
begin
  Result := False;
end;

procedure OpenBrowser(const URL: string);
begin
  // Desktop companion app / Linux users open the printed URL manually.
end;
{$ENDIF}

procedure PauseBeforeExit;
begin
  if OptNoPause then Exit;
  if (ParamCount = 0) or IsOwnConsole then
  begin
    OutLn('');
    OutLn('按 Enter 键退出...');
    try
      ReadLn;
    except
      // ignore
    end;
  end;
end;

procedure FailExit(const ACode: Integer);
begin
  PauseBeforeExit;
  Halt(ACode);
end;

procedure WriteUsage;
begin
  OutLn('zFileTunnel-LF 加密文件服务 ' + VERSION);
  OutLn('用法: zft_server.exe [选项]');
  OutLn('');
  OutLn('  不带任何参数双击启动：一键本地分享（自动选择共享文件夹与随机口令，并打开 Web 控制台）');
  OutLn('');
  OutLn('  --root=<目录>             对外发布的根目录（默认 zft_root）');
  OutLn('  --listen=<地址:端口>      监听地址（默认 0.0.0.0:9897）');
  OutLn('  --advert=<地址:端口>      服务端对外通告地址（默认由 listen 推导）');
  OutLn('  --app=<名称>             LingoFuse 应用名（默认 zFileTunnel）');
  OutLn('  --label=<名称>            向客户端展示的服务标签（默认目录名）');
  OutLn('  --password=<口令>         认证口令（也可用 --password-file 或环境变量 ZFT_PASSWORD）');
  OutLn('  --password-file=<文件>    从文本文件首行读取口令');
  OutLn('  --readonly                只读模式：拒绝上传、删除、改名、建目录');
  OutLn('  --chunk=<大小>            分块大小，支持 K/M 后缀（默认 1M，最大 4M）');
  OutLn('  --web=<地址:端口>         内置 Web 控制台监听（默认 0.0.0.0:9898）');
  OutLn('  --auto                    一键本地分享模式（可配合 --root/--password 覆盖默认值）');
  OutLn('  --no-web                  禁用内置 Web 控制台');
  OutLn('  --no-browser              启动时不自动打开浏览器');
  OutLn('  --no-pause                出错退出时不等待按键（脚本/自动化推荐）');
  OutLn('  --client-dir=<目录>       Web 客户端下载目录（默认 <程序目录>/clients）');
  OutLn('  --smoke[=<秒>]            启动后等待若干秒自动退出（默认 2 秒，用于自检）');
  OutLn('  --help                    显示本帮助');
  OutLn('  --version                 显示版本');
  OutLn('');
  OutLn('图形界面服务端：双击 zft_server_gui.exe（推荐给不熟悉命令行的用户）。');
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

function GenPassword: string;
const
  Alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
var
  I: Integer;
begin
  Result := 'ZFT-';
  for I := 1 to 8 do
    Result := Result + Alphabet[Random(Length(Alphabet)) + 1];
end;

function DefaultShareDir: string;
var
  Base: string;
begin
  Base := Trim(GetEnvironmentVariable('USERPROFILE'));
  if Base = '' then Base := Trim(GetEnvironmentVariable('HOME'));
  if Base = '' then Base := GetCurrentDir;
  Result := IncludeTrailingPathDelimiter(Base) + 'zFileTunnelShare';
end;

procedure EnsureSampleFile(const Dir: string);
var
  FS: TFileStream;
  Text: UTF8String;
begin
  try
    ForceDirectories(Dir);
  except
    // best effort
  end;
  if not FileExists(IncludeTrailingPathDelimiter(Dir) + '欢迎使用.txt') then
  try
    Text := '欢迎使用 zFileTunnel 加密文件隧道！' + #13#10 +
      '这里是你刚刚一键创建的共享文件夹，可以把要传输的文件放进这个目录。' + #13#10 +
      '客户端使用顶部显示的地址、任意用户名和口令进行连接。' + #13#10;
    FS := TFileStream.Create(IncludeTrailingPathDelimiter(Dir) + '欢迎使用.txt', fmCreate);
    try
      if Length(Text) > 0 then FS.WriteBuffer(Text[1], Length(Text));
    finally
      FS.Free;
    end;
  except
    // best effort
  end;
end;

function ReadPasswordFile(const Path: string): string;
var
  SL: TStringList;
begin
  Result := '';
  if not FileExists(Path) then
  begin
    OutLn('错误: 找不到口令文件: ' + Path);
    FailExit(2);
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
      OutLn(VERSION);
      Halt(0);
    end;
    if A = '--readonly' then
    begin
      OptReadOnly := True;
      Continue;
    end;
    if A = '--auto' then
    begin
      AutoShare := True;
      Continue;
    end;
    if A = '--no-web' then
    begin
      OptWeb := False;
      Continue;
    end;
    if A = '--no-browser' then
    begin
      OptNoBrowser := True;
      Continue;
    end;
    if A = '--no-pause' then
    begin
      OptNoPause := True;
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
      OutLn('错误: 无法识别的参数: ' + A);
      FailExit(2);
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
        OutLn('错误: 无效的分块大小: ' + Val);
        FailExit(2);
      end;
    end
    else
    begin
      OutLn('错误: 未知选项: --' + Key);
      FailExit(2);
    end;
  end;
end;

var
  Pwd, Err, WebErr, WebHost: string;
  WebPort, Code: Integer;
  WebServer: TFTWebServer;
  Server: TFTLFServer;
  I: Integer;
  WebURL: string;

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
  SetConsoleTitleW(PWideChar(UnicodeString(UTF8Decode('zFileTunnel 加密文件服务'))));
  {$ENDIF}
  AutoShare := ParamCount = 0;
  ParseArgs;
  if ShowHelp then
  begin
    WriteUsage;
    Halt(0);
  end;
  if AutoShare then
  begin
    // Double-click friendly mode: zero configuration, stays open, opens Web console.
    OptRoot := DefaultShareDir;
    OptLabel := 'zFileTunnel 本地分享';
    Randomize;
    Pwd := GenPassword;
    EnsureSampleFile(OptRoot);
  end;
  if Pwd = '' then
  begin
    Pwd := OptPassword;
    if (Pwd = '') and (OptPasswordFile <> '') then
      Pwd := ReadPasswordFile(OptPasswordFile);
    if Pwd = '' then
      Pwd := Trim(GetEnvironmentVariable('ZFT_PASSWORD'));
  end;
  if Pwd = '' then
  begin
    OutLn('错误: 必须提供服务口令（--password、--password-file 或环境变量 ZFT_PASSWORD）。');
    OutLn('提示: 直接双击 zft_server.exe 可不带参数进入「一键本地分享」模式；');
    OutLn('      也可以双击 zft_server_gui.exe 使用图形界面服务端。');
    OutLn('      命令行用法请运行 zft_server.exe --help。');
    FailExit(2);
  end;
  if OptChunk < 64 * 1024 then
  begin
    OutLn('错误: 分块大小不能小于 64 KiB。');
    FailExit(2);
  end;
  if OptChunk > C_FT_CHUNK_SIZE_MAX then
  begin
    OutLn('错误: 分块大小不能超过 4 MiB。');
    FailExit(2);
  end;
  WebHost := '0.0.0.0';
  WebPort := C_ZFT_WEB_DEFAULT_PORT;
  if OptWeb then
  begin
    if not ParseWebAddr(OptWebAddr, WebHost, WebPort) then
    begin
      OutLn('错误: 无效的 Web 监听地址: ' + OptWebAddr + '（示例: 0.0.0.0:9898）');
      FailExit(2);
    end;
  end;
  WebServer := nil;
  Server := nil;
  try
    Server := TFTLFServer.Create(OptRoot, Pwd, OptReadOnly, OptLabel, OptApp, OptChunk);
  except
    on E: Exception do
    begin
      OutLn('错误: 初始化服务失败: ' + E.Message);
      OutLn('请检查共享目录是否可写，或换一个 --root 目录。');
      FailExit(1);
    end;
  end;
  I := 0;
  try
    if not Server.Start(OptListen, OptAdvert, Pwd) then
    begin
      OutLn('错误: 启动加密文件服务失败: ' + Server.LastError);
      OutLn('请检查端口 9897 是否被占用（可加 --listen=0.0.0.0:其他端口）。');
      I := 1;
    end
    else
    begin
      if AutoShare then
      begin
        OutLn('==============================================================');
        OutLn('  zFileTunnel 加密文件服务  ' + VERSION + '  （一键本地分享）');
        OutLn('==============================================================');
      end
      else
        OutLn('zFileTunnel-LF 加密文件服务 ' + VERSION);
      OutLn('  共享文件夹 : ' + Server.Service.Config.RootDir);
      OutLn('  服务地址   : ' + Server.ListenAddr + '  (对外通告 ' + Server.AdvertAddr + ')');
      OutLn('  应用 / 标签: ' + Server.AppName + ' / ' + Server.Service.Config.LabelName);
      if AutoShare then
        OutLn('  访问口令   : ' + Pwd + '  （本次自动生成）')
      else
        OutLn('  访问口令   : ' + Pwd);
      OutLn('  访问权限   : ' + BoolToStr(OptReadOnly, '只读', '读写（可上传）'));
      OutLn('  分块大小   : ' + IntToStr(OptChunk) + ' 字节');
      WebURL := '';
      if OptWeb then
      begin
        WebServer := TFTWebServer.Create(Server.Service, WebHost, WebPort, OptClientDir);
        WebErr := '';
        if not WebServer.Start(WebErr) then
        begin
          OutLn('错误: 启动 Web 控制台失败（' + WebHost + ':' + IntToStr(WebPort) + '）: ' + WebErr);
          OutLn('服务本身仍在运行，可改用 zft_studio 客户端连接；或关闭占用 9898 端口的程序。');
          WebServer.Free;
          WebServer := nil;
        end
        else
        begin
          if (WebHost = '0.0.0.0') or (WebHost = '::') or (WebHost = '') then
            WebURL := 'http://127.0.0.1:' + IntToStr(WebPort) + '/'
          else
            WebURL := 'http://' + WebHost + ':' + IntToStr(WebPort) + '/';
          OutLn('  Web 控制台 : ' + WebURL);
          OutLn('  客户端下载 : ' + WebServer.ClientDir);
          OutLn('  局域网访问 : 把 127.0.0.1 换成这台电脑的 IP 即可');
        end;
      end;
      Flush(Output);
      if I = 0 then
      begin
        if OptSmoke then
        begin
          OutLn('  smoke      : waiting ' + IntToStr(OptSmokeSeconds) + ' s ...');
          for I := 1 to OptSmokeSeconds * 10 do
            Sleep(100);
          OutLn(Format('SMOKE_OK calls=%d auth=%d web=%s', [Server.CallCount,
            Server.Service.AuthCount, BoolToStr((WebServer <> nil) and WebServer.Running, 'yes', 'no')]));
          I := 0;
        end
        else
        begin
          if AutoShare and (WebServer <> nil) and (not OptNoBrowser) then
            OpenBrowser(WebURL);
          if AutoShare then
            OutLn('服务已就绪：请保持本窗口打开（关闭窗口即停止服务），按 Enter 停止。')
          else
            OutLn('服务已就绪，按 Enter 停止...');
          Flush(Output);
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
    if Server <> nil then
    begin
      OutLn(Format('停止服务。calls=%d auths=%d bytes_up=%d bytes_down=%d',
        [Server.CallCount, Server.Service.AuthCount, Server.Service.BytesUp, Server.Service.BytesDown]));
      Server.Stop;
      Server.Free;
    end;
  end;
  if I <> 0 then FailExit(I);
end.