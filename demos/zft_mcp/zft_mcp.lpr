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
program zft_mcp;

// zFileTunnel-LF MCP server (Model Context Protocol, JSON-RPC 2.0).
//
//   zft_mcp --endpoint=127.0.0.1:9897 --user=ops --password-file=pwd.txt \
//           --local-root=. --transport=stdio
//   zft_mcp --endpoint=127.0.0.1:9897 --user=ops --password-file=pwd.txt \
//           --local-root=. --transport=http --http=127.0.0.1:19899 \
//           --http-path=/mcp --token=<token> --run-ms=0
//
// Transports:
//   stdio - one MCP JSON-RPC message per line on stdin/stdout; diagnostics on stderr
//   http  - POST /mcp (JSON reply) and GET /health; optional Bearer / X-MCP-Token
//
// Tools: zft_ping, zft_list, zft_stat, zft_hash, zft_mkdir, zft_rename,
//        zft_remove, zft_upload, zft_download.

{$mode delphi}{$H+}
{$codepage utf8}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  SysUtils, Classes, Z.Core,
  Z.FileTunnel.Protocol, Z.FileTunnel.Client, Z.FileTunnel.MCP;

const
  VERSION = '5.2.3';

procedure WriteUsage;
begin
  WriteLn('zFileTunnel-LF MCP server ', VERSION);
  WriteLn('用法: zft_mcp [选项]');
  WriteLn;
  WriteLn('  --endpoint=<地址:端口>      zFileTunnel 服务端地址（默认 ' + C_FT_ADDR_DEFAULT + '）');
  WriteLn('  --user=<用户>               认证用户（默认 user）');
  WriteLn('  --password=<口令>           认证口令（也可用 --password-file / 环境变量 ZFT_PASSWORD）');
  WriteLn('  --password-file=<文件>      从文本文件首行读取口令');
  WriteLn('  --app=<名称>                LingoFuse 应用名（默认 ' + C_FT_APP_DEFAULT + '）');
  WriteLn('  --local-root=<目录>         上传/下载可访问的本地沙箱目录（默认当前目录）');
  WriteLn('  --readonly                  只读模式：禁用上传、下载写入、新建、改名、删除');
  WriteLn('  --transport=stdio|http      传输方式（默认 stdio）');
  WriteLn('  --http=<地址:端口>          HTTP 监听地址（同时启用 http 传输，默认 ' + C_ZFT_MCP_HTTP_DEFAULT + '）');
  WriteLn('  --http-listen=<地址:端口>   同 --http');
  WriteLn('  --http-path=<路径>          MCP 端点路径（默认 ' + C_ZFT_MCP_HTTP_PATH + '）');
  WriteLn('  --token=<令牌>              HTTP Bearer / X-MCP-Token 鉴权令牌（留空则不鉴权，仅建议监听 127.0.0.1）');
  WriteLn('  --server-name=<名称>        MCP serverInfo.name（默认 ' + C_ZFT_MCP_SERVER_DEFAULT + '）');
  WriteLn('  --run-ms=<毫秒>             HTTP 模式运行指定毫秒后自动退出（0 表示一直运行）');
  WriteLn('  --help, --version');
  WriteLn;
  WriteLn('工具: zft_ping, zft_list, zft_stat, zft_hash, zft_mkdir, zft_rename,');
  WriteLn('      zft_remove, zft_upload, zft_download');
end;

function ReadPasswordFile(const AFile: string; out APwd: string): Boolean;
var
  SL: TStringList;
  S: string;
begin
  Result := False;
  APwd := '';
  if not FileExists(AFile) then Exit;
  SL := TStringList.Create;
  try
    try
      SL.LoadFromFile(AFile);
    except
      Exit;
    end;
    if SL.Count = 0 then Exit;
    S := SL[0];
    if (Length(S) >= 3) and (Ord(S[1]) = $EF) and (Ord(S[2]) = $BB) and (Ord(S[3]) = $BF) then
      Delete(S, 1, 3);
    APwd := Trim(S);
    Result := APwd <> '';
  finally
    SL.Free;
  end;
end;

procedure Diag(const S: string);
begin
  WriteLn(StdErr, S);
  Flush(StdErr);
end;

var
  I: Integer;
  Arg, Key, Val, Endpoint, User, Password, PasswordFile, AppName, LocalRoot,
  Transport, HttpListen, HttpPath, Token, ServerName, Info, PwdFilePwd: string;
  Line: UTF8String;
  Resp: UTF8String;
  HasVal: Boolean;
  P, RunMS: Int64;
  ReadOnlyOpt: Boolean;
  Client: TFTClient;
  Core: TFTMCPCore;
  HttpServer: TFTMCPHttpServer;
  StartTick: TTimeTick;
  Err: string;
begin
  {$IFDEF MSWINDOWS}
  SetConsoleOutputCP(CP_UTF8);
  SetConsoleCP(CP_UTF8);
  {$ENDIF}
  SetTextCodePage(Input, CP_UTF8);
  Endpoint := C_FT_ADDR_DEFAULT;
  User := 'user';
  Password := '';
  PasswordFile := '';
  AppName := C_FT_APP_DEFAULT;
  LocalRoot := GetCurrentDir;
  Transport := 'stdio';
  HttpListen := C_ZFT_MCP_HTTP_DEFAULT;
  HttpPath := C_ZFT_MCP_HTTP_PATH;
  Token := '';
  ServerName := C_ZFT_MCP_SERVER_DEFAULT;
  RunMS := 0;
  ReadOnlyOpt := False;

  I := 1;
  while I <= ParamCount do
  begin
    Arg := Trim(ParamStr(I));
    Key := Arg;
    Val := '';
    HasVal := False;
    P := Pos('=', Arg);
    if P > 0 then
    begin
      Key := Copy(Arg, 1, P - 1);
      Val := Copy(Arg, P + 1, MaxInt);
      HasVal := True;
    end;

    if (Key = '-h') or (Key = '--help') or (Key = '/?') then
    begin
      WriteUsage;
      ExitCode := 0;
      Exit;
    end
    else if Key = '--version' then
    begin
      WriteLn('zft_mcp ', VERSION);
      ExitCode := 0;
      Exit;
    end
    else if Key = '--readonly' then
      ReadOnlyOpt := True
    else if (Key = '--endpoint') or (Key = '--user') or (Key = '--password') or
      (Key = '--password-file') or (Key = '--app') or (Key = '--local-root') or
      (Key = '--transport') or (Key = '--http') or (Key = '--http-listen') or
      (Key = '--http-path') or (Key = '--token') or (Key = '--server-name') or
      (Key = '--run-ms') then
    begin
      if not HasVal then
      begin
        Inc(I);
        if I > ParamCount then
        begin
          Diag('[error] missing value for ' + Key);
          ExitCode := 2;
          Exit;
        end;
        Val := ParamStr(I);
      end;
      if Key = '--endpoint' then Endpoint := Trim(Val)
      else if Key = '--user' then User := Trim(Val)
      else if Key = '--password' then Password := Val
      else if Key = '--password-file' then PasswordFile := Trim(Val)
      else if Key = '--app' then AppName := Trim(Val)
      else if Key = '--local-root' then LocalRoot := Trim(Val)
      else if Key = '--transport' then Transport := LowerCase(Trim(Val))
      else if Key = '--http' then begin Transport := 'http'; HttpListen := Trim(Val); end
      else if Key = '--http-listen' then begin Transport := 'http'; HttpListen := Trim(Val); end
      else if Key = '--http-path' then HttpPath := Trim(Val)
      else if Key = '--token' then Token := Trim(Val)
      else if Key = '--server-name' then ServerName := Trim(Val)
      else if Key = '--run-ms' then RunMS := StrToInt64Def(Trim(Val), 0);
    end
    else
    begin
      Diag('[error] unknown argument: ' + Arg);
      WriteUsage;
      ExitCode := 2;
      Exit;
    end;
    Inc(I);
  end;

  if Transport = '' then Transport := 'stdio';
  if (Transport <> 'stdio') and (Transport <> 'http') then
  begin
    Diag('[error] unsupported transport: ' + Transport);
    ExitCode := 2;
    Exit;
  end;
  if AppName = '' then AppName := C_FT_APP_DEFAULT;
  if User = '' then User := 'user';
  if Endpoint = '' then Endpoint := C_FT_ADDR_DEFAULT;
  if LocalRoot = '' then LocalRoot := GetCurrentDir;
  LocalRoot := ExpandFileName(LocalRoot);
  if not DirectoryExists(LocalRoot) then
  begin
    try
      if not ForceDirectories(LocalRoot) then
      begin
        Diag('[error] cannot create local-root: ' + LocalRoot);
        ExitCode := 2;
        Exit;
      end;
    except
      on E: Exception do
      begin
        Diag('[error] invalid local-root: ' + E.Message);
        ExitCode := 2;
        Exit;
      end;
    end;
  end;

  if PasswordFile <> '' then
  begin
    if not FileExists(PasswordFile) then
    begin
      Diag('[error] password-file not found: ' + PasswordFile);
      ExitCode := 2;
      Exit;
    end;
    if not ReadPasswordFile(PasswordFile, PwdFilePwd) then
    begin
      Diag('[error] password-file is empty or unreadable: ' + PasswordFile);
      ExitCode := 2;
      Exit;
    end;
    Password := PwdFilePwd;
  end;
  if Password = '' then
    Password := GetEnvironmentVariable('ZFT_PASSWORD');
  if Password = '' then
  begin
    Diag('[error] password required: use --password, --password-file or ZFT_PASSWORD');
    ExitCode := 2;
    Exit;
  end;

  Client := TFTClient.Create(AppName);
  Core := nil;
  HttpServer := nil;
  try
    if not Client.Connect(Endpoint, Password, User, 20000) then
    begin
      Diag('[error] connect failed [' + Client.LastCode + ']: ' + Client.LastError);
      ExitCode := 1;
      Exit;
    end;
    if not Client.Ping(Info) then
    begin
      Diag('[error] ping failed: ' + Client.LastError);
      ExitCode := 1;
      Exit;
    end;
    Diag('[node] ' + Info + ' | label=' + Client.ServerLabel +
      ' | readonly=' + BoolToStr(ReadOnlyOpt or Client.ServerReadOnly, 'true', 'false') +
      ' | chunk=' + IntToStr(Client.ServerChunkSize));

    Core := TFTMCPCore.Create(Client, ServerName, LocalRoot, ReadOnlyOpt);

    if Transport = 'stdio' then
    begin
      Diag('[ready] zFileTunnel MCP stdio server="' + Core.ServerName +
        '" endpoint="' + Endpoint + '" local-root="' + Core.LocalRoot + '" tools=9');
      while not EOF(Input) do
      begin
        ReadLn(Line);
        if (Length(Line) >= 3) and (Ord(Line[1]) = $EF) and (Ord(Line[2]) = $BB) and (Ord(Line[3]) = $BF) then
          Delete(Line, 1, 3);
        Line := Trim(Line);
        if Line = '' then Continue;
        Core.HandleJson(Line, Resp);
        if Resp <> '' then
        begin
          WriteLn(Output, Resp);
          Flush(Output);
        end;
      end;
      Diag('[stopped] calls=' + IntToStr(Core.ToolCallCount));
    end
    else
    begin
      HttpServer := TFTMCPHttpServer.Create(Core, HttpListen, HttpPath, Token);
      if not HttpServer.Start(Err) then
      begin
        Diag('[error] MCP HTTP start failed: ' + Err);
        ExitCode := 1;
        Exit;
      end;
      Diag('[ready] zFileTunnel MCP http="http://' + HttpServer.BindHost + ':' +
        IntToStr(HttpServer.Port) + HttpServer.Path + '" tools=9 auth=' +
        BoolToStr(HttpServer.Token <> '', 'Bearer/X-MCP-Token', 'none'));
      StartTick := GetTimeTick();
      while True do
      begin
        Sleep(100);
        if (RunMS > 0) and ((GetTimeTick() - StartTick) >= TTimeTick(RunMS)) then
          Break;
      end;
      HttpServer.Stop;
      Diag('[stopped] requests=' + IntToStr(HttpServer.RequestCount) +
        ' calls=' + IntToStr(Core.ToolCallCount));
    end;
  finally
    HttpServer.Free;
    Core.Free;
    if Client.Authenticated then Client.Disconnect;
    Client.Free;
  end;
end.