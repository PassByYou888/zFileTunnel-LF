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
program zft_cli;

// zFileTunnel-LF command line client (secure alternative to FTP/SFTP scripts).
// Example:
//   zft_cli.exe --endpoint=127.0.0.1:9897 --user=ops --password-file=pwd.txt ls /
//   zft_cli.exe --endpoint=127.0.0.1:9897 --user=ops --password-file=pwd.txt upload .\a.bin backup/a.bin

{$mode delphi}{$H+}
{$codepage utf8}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  SysUtils, Classes, DateUtils, Z.Core,
  Z.FileTunnel.Crypto, Z.FileTunnel.Protocol, Z.FileTunnel.LingoFuse,
  Z.FileTunnel.Client;

const
  VERSION = '5.2.0';

type
  TCliProgress = class(TFTProgressSink)
  public
    Quiet: Boolean;
    LastPct: Integer;
    LastStage: string;
    constructor Create(AQuiet: Boolean);
    procedure Report(Done, Total: Int64; const Stage: string); override;
  end;

constructor TCliProgress.Create(AQuiet: Boolean);
begin
  inherited Create;
  Quiet := AQuiet;
  LastPct := -1;
  LastStage := '';
end;

procedure TCliProgress.Report(Done, Total: Int64; const Stage: string);
var
  Pct: Integer;
begin
  if Quiet then Exit;
  if Total <= 0 then Pct := 100 else Pct := Integer((Done * 100) div Total);
  if (Stage = '完成') or (Stage <> LastStage) or (Pct >= LastPct + 2) then
  begin
    if Stage = '完成' then
      WriteLn(Format('[%s] 100%% (%d 字节)', [Stage, Done]))
    else
    begin
      Write(Format(#13'[%s] %3d%% (%d / %d 字节)  ', [Stage, Pct, Done, Total]));
      Flush(Output);
    end;
    LastStage := Stage;
    LastPct := Pct;
  end;
end;

var
  OptEndpoint, OptApp, OptUser: string;
  OptPassword, OptPasswordFile: string;
  OptTimeout: Integer = C_FT_CALL_TIMEOUT_DEFAULT;
  OptQuiet: Boolean = False;
  OptResume: Boolean = False;
  OptRecursive: Boolean = False;
  OptNoOverwrite: Boolean = False;
  OptHelp: Boolean = False;
  Args: array of string;
  Cmd: string;

procedure WriteUsage;
begin
  WriteLn('zFileTunnel-LF client ', VERSION);
  WriteLn('用法: zft_cli.exe [全局选项] <命令> [参数...]');
  WriteLn;
  WriteLn('全局选项:');
  WriteLn('  --endpoint=<地址:端口>    服务端地址（默认 127.0.0.1:9897）');
  WriteLn('  --app=<名称>              LingoFuse 应用名（默认 zFileTunnel）');
  WriteLn('  --user=<名称>             登录用户名（默认 user）');
  WriteLn('  --password=<口令>         登录口令（也可用 --password-file 或环境变量 ZFT_PASSWORD）');
  WriteLn('  --password-file=<文件>    从文本文件首行读取口令');
  WriteLn('  --timeout=<毫秒>          单次调用超时（默认 30000）');
  WriteLn('  --quiet                   不显示传输进度');
  WriteLn('  --help                    显示本帮助');
  WriteLn('  --version                 显示版本');
  WriteLn;
  WriteLn('命令:');
  WriteLn('  ping                              探测服务是否在线（无需应用层登录）');
  WriteLn('  ls [远端目录]                     列出目录（默认根目录）');
  WriteLn('  stat <远端路径>                   查看文件或目录属性');
  WriteLn('  mkdir <远端目录>                  创建目录');
  WriteLn('  rm [--recursive] <远端路径>       删除文件或目录');
  WriteLn('  mv <旧路径> <新路径>              重命名/移动');
  WriteLn('  hash <远端路径>                   计算远端文件 SHA-256');
  WriteLn('  upload [--resume] [--no-overwrite] <本地文件> <远端文件>');
  WriteLn('  download [--resume] [--no-overwrite] <远端文件> <本地文件>');
  WriteLn('  put / get                          upload / download 的别名');
end;

procedure ParseArgs;
var
  I: Integer;
  A, Key, Val: string;
  P: Integer;
begin
  OptEndpoint := C_FT_ADDR_DEFAULT;
  OptApp := C_FT_APP_DEFAULT;
  OptUser := 'user';
  OptPassword := '';
  OptPasswordFile := '';
  SetLength(Args, 0);
  I := 1;
  while I <= ParamCount do
  begin
    A := ParamStr(I);
    Inc(I);
    if (A = '--help') or (A = '-h') or (A = '/?') then
    begin
      OptHelp := True;
      Exit;
    end;
    if A = '--version' then
    begin
      WriteLn(VERSION);
      Halt(0);
    end;
    if A = '--quiet' then begin OptQuiet := True; Continue; end;
    if A = '--resume' then begin OptResume := True; Continue; end;
    if A = '--recursive' then begin OptRecursive := True; Continue; end;
    if A = '--no-overwrite' then begin OptNoOverwrite := True; Continue; end;
    if Copy(A, 1, 2) = '--' then
    begin
      P := Pos('=', A);
      if P > 0 then
      begin
        Key := Copy(A, 3, P - 3);
        Val := Copy(A, P + 1, MaxInt);
      end
      else
      begin
        Key := Copy(A, 3, MaxInt);
        if I <= ParamCount then
        begin
          Val := ParamStr(I);
          Inc(I);
        end
        else
          Val := '';
      end;
      if Key = 'endpoint' then OptEndpoint := Val
      else if Key = 'app' then OptApp := Val
      else if Key = 'user' then OptUser := Val
      else if Key = 'password' then OptPassword := Val
      else if Key = 'password-file' then OptPasswordFile := Val
      else if Key = 'timeout' then
      begin
        OptTimeout := StrToIntDef(Val, C_FT_CALL_TIMEOUT_DEFAULT);
        if OptTimeout < 1000 then OptTimeout := C_FT_CALL_TIMEOUT_DEFAULT;
      end
      else
      begin
        WriteLn('错误: 未知选项: --', Key);
        Halt(2);
      end;
    end
    else
    begin
      SetLength(Args, Length(Args) + 1);
      Args[High(Args)] := A;
    end;
  end;
end;

function ReadPassword: string;
var
  SL: TStringList;
begin
  Result := OptPassword;
  if (Result = '') and (OptPasswordFile <> '') then
  begin
    if not FileExists(OptPasswordFile) then
    begin
      WriteLn('错误: 找不到口令文件: ', OptPasswordFile);
      Halt(2);
    end;
    SL := TStringList.Create;
    try
      SL.LoadFromFile(OptPasswordFile);
      if SL.Count > 0 then
        Result := Trim(SL[0]);
    finally
      SL.Free;
    end;
  end;
  if Result = '' then
    Result := Trim(GetEnvironmentVariable('ZFT_PASSWORD'));
end;

function PosArg(Index: Integer): string;
begin
  if Index < Length(Args) then
    Result := Args[Index]
  else
    Result := '';
end;

function NeedPosArg(Index: Integer; const Name: string): string;
begin
  Result := PosArg(Index);
  if Result = '' then
  begin
    WriteLn('错误: 命令 ', Cmd, ' 缺少参数 <', Name, '>。');
    Halt(2);
  end;
end;

procedure RunPing(const Pwd: string);
var
  LC: TFTLFClient;
  Info, Err: string;
begin
  LC := TFTLFClient.Create(OptApp, OptEndpoint);
  try
    Err := '';
    if not LC.Connect(OptEndpoint, Pwd, OptTimeout) then
    begin
      WriteLn('错误: 无法连接到 ', OptEndpoint, ': ', LC.LastError);
      Halt(1);
    end;
    if LC.Ping(Info, OptTimeout) then
    begin
      WriteLn('PONG ', Info);
      LC.Disconnect;
    end
    else
    begin
      WriteLn('错误: ping 失败: ', LC.LastError);
      LC.Disconnect;
      Halt(1);
    end;
  finally
    LC.Free;
  end;
end;

procedure PrintEntries(const Entries: TFTEntries);
var
  I: Integer;
  Kind: string;
  MTime: Int64;
begin
  WriteLn(Format('%-4s %14s  %-19s %s', ['类型', '字节', '修改时间', '名称']));
  for I := 0 to High(Entries) do
  begin
    if Entries[I].IsDir then Kind := 'DIR' else Kind := 'FILE';
    MTime := Entries[I].MTimeUnix;
    WriteLn(Format('%-4s %14d  %-19s %s', [Kind, Entries[I].Size,
      FormatDateTime('yyyy-mm-dd hh:nn:ss', UnixToDateTime(MTime)),
      Entries[I].Name + BoolToStr(Entries[I].IsDir, '/', '')]));
  end;
  WriteLn(Format('共 %d 项', [Length(Entries)]));
end;

var
  Pwd, Err, Info, HashHex, OldPath, NewPath, A1, A2: string;
  Client: TFTClient;
  Entries: TFTEntries;
  IsDir: Boolean;
  Size, MTime: Int64;
  Progress: TCliProgress;
  Overwrite: Boolean;
  Rc: Integer;
begin
  {$IFDEF MSWINDOWS}
  SetConsoleOutputCP(CP_UTF8);
  {$ENDIF}
  ParseArgs;
  if OptHelp then
  begin
    WriteUsage;
    Halt(0);
  end;
  if Length(Args) = 0 then
  begin
    WriteUsage;
    Halt(2);
  end;
  Cmd := LowerCase(Args[0]);
  Pwd := ReadPassword;
  if Pwd = '' then
  begin
    WriteLn('错误: 必须提供服务口令（--password、--password-file 或环境变量 ZFT_PASSWORD）。');
    Halt(2);
  end;

  if Cmd = 'help' then
  begin
    WriteUsage;
    Halt(0);
  end;
  if Cmd = 'ping' then
  begin
    RunPing(Pwd);
    Halt(0);
  end;

  Client := TFTClient.Create(OptApp);
  Progress := TCliProgress.Create(OptQuiet);
  Rc := 0;
  try
    if not Client.Connect(OptEndpoint, Pwd, OptUser, OptTimeout) then
    begin
      WriteLn('错误: 连接或认证失败 [', Client.LastCode, ']: ', Client.LastError);
      Halt(1);
    end;
    if not OptQuiet then
      WriteLn(Format('已连接 %s（%s，分块 %d 字节，用户 %s）',
        [Client.ServerLabel, BoolToStr(Client.ServerReadOnly, '只读', '读写'),
         Client.ServerChunkSize, OptUser]));

    if Cmd = 'ls' then
    begin
      A1 := PosArg(1);
      if Client.List(A1, Entries, Err) then
        PrintEntries(Entries)
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else if Cmd = 'stat' then
    begin
      A1 := NeedPosArg(1, '远端路径');
      if Client.Stat(A1, IsDir, Size, MTime, Err) then
        WriteLn(Format('%s: %s  大小=%d 字节  修改时间=%s', [A1, BoolToStr(IsDir, 'DIR', 'FILE'),
          Size, FormatDateTime('yyyy-mm-dd hh:nn:ss', UnixToDateTime(MTime))]))
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else if Cmd = 'mkdir' then
    begin
      A1 := NeedPosArg(1, '远端目录');
      if Client.Mkdir(A1, Err) then
        WriteLn('已创建目录: ', A1)
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else if Cmd = 'rm' then
    begin
      A1 := NeedPosArg(1, '远端路径');
      if Client.Remove(A1, OptRecursive, Err) then
        WriteLn('已删除: ', A1)
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else if (Cmd = 'mv') or (Cmd = 'rename') then
    begin
      OldPath := NeedPosArg(1, '旧路径');
      NewPath := NeedPosArg(2, '新路径');
      if Client.Rename(OldPath, NewPath, Err) then
        WriteLn('已重命名: ', OldPath, ' -> ', NewPath)
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else if Cmd = 'hash' then
    begin
      A1 := NeedPosArg(1, '远端路径');
      if Client.HashFile(A1, HashHex, Size, Err) then
        WriteLn(Format('%s  %d 字节  SHA-256 %s', [A1, Size, HashHex]))
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else if (Cmd = 'upload') or (Cmd = 'put') then
    begin
      A1 := NeedPosArg(1, '本地文件');
      A2 := PosArg(2);
      if A2 = '' then A2 := ExtractFileName(A1);
      Overwrite := not OptNoOverwrite;
      if Client.UploadFile(A1, A2, Overwrite, OptResume, Progress, Err) then
      begin
        if OptQuiet then WriteLn('上传完成: ', A1, ' -> ', A2);
      end
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else if (Cmd = 'download') or (Cmd = 'get') then
    begin
      A1 := NeedPosArg(1, '远端文件');
      A2 := PosArg(2);
      if A2 = '' then A2 := ExtractFileName(A1);
      Overwrite := not OptNoOverwrite;
      if Client.DownloadFile(A1, A2, Overwrite, OptResume, Progress, Err) then
      begin
        if OptQuiet then WriteLn('下载完成: ', A1, ' -> ', A2);
      end
      else
      begin
        WriteLn('错误 [', Client.LastCode, ']: ', Err);
        Rc := 1;
      end;
    end
    else
    begin
      WriteLn('错误: 未知命令: ', Cmd);
      WriteUsage;
      Rc := 2;
    end;
  finally
    Progress.Free;
    Client.Disconnect;
    Client.Free;
  end;
  Halt(Rc);
end.