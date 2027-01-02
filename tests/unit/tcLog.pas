(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the central log (uLog): levels, inherited categories, appenders, file
  rotation, writer thread, secrets, exceptions with call stack }
unit tcLog;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, fpcunit, testregistry, uLog;

type
  TTestLog = class(TTestCase)
  private
    FMem: TLogMemoryAppender;
    FDir: string;
    function LastText: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure RootLevelDefault;
    procedure InheritedLevels;
    procedure CategoryCaseInsensitive;
    procedure OffSuppresses;
    procedure EntryFields;
    procedure FormatLine;
    procedure SecretsMasked;
    procedure ExceptionWithStack;
    procedure FailureOfInputWithoutStack;
    procedure ExceptionOutsideExcept;
    procedure FileAppenderWritesUtf8;
    procedure FileRotation;
    procedure TwoInstancesOneFile;
    procedure NoRightForTheLock;
    procedure AsyncKeepsOrder;
    procedure ErrorWrittenAtOnce;
    procedure BrokenAppenderDoesNotStopOthers;
    procedure LevelsFromSetting;
    procedure RecentText;
  end;

implementation

type
  TBrokenAppender = class(TLogAppender)
  public
    procedure Write(const E: TLogEntry); override;
  end;

procedure TBrokenAppender.Write(const E: TLogEntry);
begin
  raise Exception.Create('broken appender');
end;

function ReadFileText(const AName: string): string;
var
  F: TFileStream;
begin
  F := TFileStream.Create(AName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if F.Size > 0 then
      F.ReadBuffer(Result[1], F.Size);
  finally
    F.Free;
  end;
end;

procedure TTestLog.SetUp;
begin
  LogStopAsync;
  LogClearAppenders;
  LogResetLevels;
  FMem := TLogMemoryAppender.Create(100);
  LogAddAppender(FMem);
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'thunit-log-' +
    IntToStr(GetCurrentProcessId) + PathDelim;
  ForceDirectories(FDir);
end;

procedure TTestLog.TearDown;
var
  SR: TSearchRec;
begin
  LogStopAsync;
  LogClearAppenders; // frees FMem
  FMem := nil;
  LogResetLevels;
  if FindFirst(FDir + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Attr and faDirectory) = 0 then
        DeleteFile(FDir + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(FDir);
end;

function TTestLog.LastText: string;
begin
  LogFlush;
  if FMem.Count = 0 then
    Result := ''
  else
    Result := FMem.Entry(FMem.Count - 1).Text;
end;

procedure TTestLog.RootLevelDefault;
begin
  CheckTrue(LogLevelOf('Anything') = llWarn, 'root default');
  Log(llInfo, 'App', 'info');
  Log(llWarn, 'App', 'warn');
  LogFlush;
  CheckEquals(1, FMem.Count, 'only warn and higher by default');
  CheckEquals('warn', FMem.Entry(0).Text);
end;

procedure TTestLog.InheritedLevels;
begin
  LogSetLevel('Mcp', llInfo);
  LogSetLevel('Mcp.Server', llDebug);
  CheckTrue(LogLevelOf('Mcp') = llInfo, 'Mcp');
  CheckTrue(LogLevelOf('Mcp.Server') = llDebug, 'Mcp.Server');
  CheckTrue(LogLevelOf('Mcp.Server.Http') = llDebug, 'inherits from Mcp.Server');
  CheckTrue(LogLevelOf('Mcp.Guard') = llInfo, 'inherits from Mcp');
  CheckTrue(LogLevelOf('Mcpx') = llWarn, 'no prefix match without dot');
  LogResetLevel('Mcp.Server');
  CheckTrue(LogLevelOf('Mcp.Server.Http') = llInfo, 'after reset');
  LogSetLevel('', llError);
  CheckTrue(LogLevelOf('Other') = llError, 'root');
end;

procedure TTestLog.CategoryCaseInsensitive;
begin
  LogSetLevel('Script.Engine', llTrace);
  CheckTrue(LogEnabled('script.engine', llTrace));
  CheckTrue(LogEnabled('SCRIPT.ENGINE.Parser', llTrace));
end;

procedure TTestLog.OffSuppresses;
begin
  LogSetLevel('Quiet', llOff);
  Log(llFatal, 'Quiet', 'x');
  Log(llOff, 'Loud', 'y'); // llOff is no level to write with
  LogFlush;
  CheckEquals(0, FMem.Count);
end;

procedure TTestLog.EntryFields;
var
  E: TLogEntry;
begin
  LogSetLevel('', llTrace);
  LogFmt(llDebug, 'Editor.Save', 'saved %d bytes', [42]);
  LogFlush;
  CheckEquals(1, FMem.Count);
  E := FMem.Entry(0);
  CheckTrue(E.Level = llDebug, 'level');
  CheckEquals('Editor.Save', E.Category);
  CheckEquals('saved 42 bytes', E.Text);
  CheckTrue(E.ThreadId = GetCurrentThreadId, 'thread');
  CheckTrue(Abs(E.Time - Now) < 1 / 86400 * 5, 'time');
  CheckEquals('', E.ExceptClass);
end;

procedure TTestLog.FormatLine;
var
  E: TLogEntry;
  S: string;
begin
  E.Time := EncodeDate(2026, 12, 28) + EncodeTime(14, 3, 5, 123);
  E.Level := llInfo;
  E.Category := 'Mcp.Server';
  E.Text := 'started';
  E.ThreadId := 7;
  E.ExceptClass := '';
  E.Stack := '';
  S := LogFormatEntry(E);
  CheckEquals(1, Pos('2026-12-28 14:03:05.123 ', S), S);
  CheckTrue(Pos(' INFO  Mcp.Server (7) started', S) > 0, S);
  E.ExceptClass := 'EFoo';
  E.Stack := 'a.exe+0x10' + LineEnding + 'a.exe+0x20';
  S := LogFormatEntry(E);
  CheckTrue(Pos('started [EFoo]' + LineEnding + '    at a.exe+0x10' + LineEnding +
    '    at a.exe+0x20', S) > 0, S);
end;

procedure TTestLog.SecretsMasked;
begin
  LogAddSecret('s3cr3t-token');
  LogAddSecret('');
  try
    Log(llError, 'Mcp', 'key is s3cr3t-token, again s3cr3t-token');
    CheckEquals('key is ***, again ***', LastText);
  finally
    LogRemoveSecret('s3cr3t-token');
  end;
  Log(llError, 'Mcp', 's3cr3t-token');
  CheckEquals('s3cr3t-token', LastText, 'removed');
end;

procedure TTestLog.ExceptionWithStack;
var
  E: TLogEntry;
begin
  try
    raise EConvertError.Create('bad number');
  except
    on X: Exception do
      LogException('Script.Engine', X, 'while parsing');
  end;
  LogFlush;
  CheckEquals(1, FMem.Count);
  E := FMem.Entry(0);
  CheckTrue(E.Level = llError, 'level');
  CheckEquals('while parsing: bad number', E.Text);
  CheckEquals('EConvertError', E.ExceptClass);
  CheckTrue(Pos('thunit.exe+0x', E.Stack) = 1, E.Stack);
end;

procedure TTestLog.FailureOfInputWithoutStack;
var
  P: PInteger;
begin
  // a wrong input: one line
  try
    raise EConvertError.Create('bad' + LineEnding + 'number');
  except
    on X: Exception do
      LogFailure('Mcp.Tools', X, 'tool find');
  end;
  // a bug: with its stack
  try
    P := nil;
    P^ := 1;
  except
    on X: Exception do
      LogFailure('Mcp.Tools', X, 'tool read_bytes');
  end;
  LogFlush;
  CheckEquals(2, FMem.Count);
  CheckTrue(FMem.Entry(0).Level = llWarn, 'level');
  CheckEquals('tool find: bad number', FMem.Entry(0).Text);
  CheckEquals('', FMem.Entry(0).Stack, 'no stack');
  CheckEquals('EAccessViolation', FMem.Entry(1).ExceptClass);
  CheckTrue(Pos('thunit.exe+0x', FMem.Entry(1).Stack) = 1, FMem.Entry(1).Stack);
end;

procedure TTestLog.ExceptionOutsideExcept;
var
  X: Exception;
begin
  X := Exception.Create('kept');
  try
    LogException('App', X);
  finally
    X.Free;
  end;
  LogFlush;
  CheckEquals(1, FMem.Count);
  CheckEquals('kept', FMem.Entry(0).Text);
  CheckTrue(Pos('thunit.exe+0x', FMem.Entry(0).Stack) = 1, FMem.Entry(0).Stack);
end;

procedure TTestLog.FileAppenderWritesUtf8;
var
  F: TLogFileAppender;
  S: string;
begin
  F := TLogFileAppender.Create(FDir + 'sub' + PathDelim + 'log.txt');
  LogAddAppender(F);
  Log(llWarn, 'App', 'Größe € 中');
  LogFlush;
  LogRemoveAppender(F);
  F.Free;
  S := ReadFileText(FDir + 'sub' + PathDelim + 'log.txt');
  CheckTrue(Pos('WARN  App (', S) > 0, S);
  CheckTrue(Pos('Größe € 中' + LineEnding, S) > 0, 'utf-8 text');
  DeleteFile(FDir + 'sub' + PathDelim + 'log.txt');
  RemoveDir(FDir + 'sub');
end;

procedure TTestLog.FileRotation;
var
  F: TLogFileAppender;
  i: Integer;
begin
  F := TLogFileAppender.Create(FDir + 'r.log', 400, 2);
  LogAddAppender(F);
  for i := 1 to 30 do
    LogFmt(llWarn, 'App', 'line %.3d %s', [i, StringOfChar('x', 40)]);
  LogFlush;
  LogRemoveAppender(F);
  F.Free;
  CheckTrue(FileExists(FDir + 'r.log'), 'current');
  CheckTrue(FileExists(FDir + 'r.log.1'), 'first old');
  CheckTrue(FileExists(FDir + 'r.log.2'), 'second old');
  CheckFalse(FileExists(FDir + 'r.log.3'), 'at most two old');
  CheckTrue(Length(ReadFileText(FDir + 'r.log')) <= 400, 'size');
  CheckTrue(Pos('line 030', ReadFileText(FDir + 'r.log')) > 0, 'newest in current');
end;

{ two instances have the same file: the entries of both are in it, also when it gets full }
{ no lock file can be made: written all the same, and only the first entry waits for it }
procedure TTestLog.NoRightForTheLock;
var
  A: TLogFileAppender;
  E: TLogEntry;
  S: string;
  T: QWord;
  i: Integer;
begin
  // a folder in its place: access denied
  CheckTrue(CreateDir(FDir + 'nolock.log.lock'), 'folder');
  E := Default(TLogEntry);
  E.Level := llError;
  E.Category := 'App';
  A := TLogFileAppender.Create(FDir + 'nolock.log');
  try
    T := GetTickCount64;
    for i := 1 to 50 do
    begin
      E.Text := Format('entry %.2d', [i]);
      A.Write(E);
      A.Written;
    end;
    T := GetTickCount64 - T;
  finally
    A.Free;
    RemoveDir(FDir + 'nolock.log.lock');
  end;
  S := ReadFileText(FDir + 'nolock.log');
  CheckTrue(Pos('entry 01', S) > 0, 'first');
  CheckTrue(Pos('entry 50', S) > 0, 'last');
  CheckTrue(T < 2000, IntToStr(T) + ' ms');
end;

procedure TTestLog.TwoInstancesOneFile;
var
  A, B: TLogFileAppender;
  S: string;
  i: Integer;

  procedure Put(AAppender: TLogFileAppender; const AText: string);
  var
    E: TLogEntry;
  begin
    E := Default(TLogEntry);
    E.Level := llError;
    E.Category := 'App';
    E.Text := AText;
    AAppender.Write(E);
    AAppender.Written;
  end;

begin
  A := TLogFileAppender.Create(FDir + 'two.log', 400, 9);
  B := TLogFileAppender.Create(FDir + 'two.log', 400, 9);
  try
    for i := 1 to 10 do
    begin
      Put(A, Format('first %.2d', [i]));
      Put(B, Format('second %.2d', [i]));
    end;
  finally
    A.Free;
  end;
  try
    Put(B, 'second alone');
  finally
    B.Free;
  end;
  S := ReadFileText(FDir + 'two.log');
  CheckTrue(FileExists(FDir + 'two.log.1'), 'it was full');
  for i := 1 to 9 do
    if FileExists(FDir + 'two.log.' + IntToStr(i)) then
      S := S + ReadFileText(FDir + 'two.log.' + IntToStr(i));
  for i := 1 to 10 do
  begin
    CheckTrue(Pos(Format('first %.2d', [i]), S) > 0, Format('first %d', [i]));
    CheckTrue(Pos(Format('second %.2d', [i]), S) > 0, Format('second %d', [i]));
  end;
  CheckTrue(Pos('second alone', S) > 0, 'alone');
  CheckFalse(FileExists(FDir + 'two.log.lock'), 'no lock is left');
end;

procedure TTestLog.AsyncKeepsOrder;
var
  i: Integer;
begin
  LogStartAsync;
  for i := 1 to 50 do
    LogFmt(llWarn, 'App', '%d', [i]);
  LogFlush;
  CheckEquals(50, FMem.Count);
  for i := 1 to 50 do
    CheckEquals(IntToStr(i), FMem.Entry(i - 1).Text);
  LogStopAsync;
end;

procedure TTestLog.ErrorWrittenAtOnce;
begin
  LogStartAsync;
  Log(llError, 'App', 'now');
  // no LogFlush: an error is written before Log returns
  CheckEquals(1, FMem.Count);
  CheckEquals('now', FMem.Entry(0).Text);
  LogStopAsync;
end;

procedure TTestLog.BrokenAppenderDoesNotStopOthers;
begin
  LogAddAppender(TBrokenAppender.Create);
  LogAddAppender(TLogMemoryAppender.Create); // freed with the others
  Log(llError, 'App', 'still there');
  CheckEquals('still there', LastText);
end;

procedure TTestLog.LevelsFromSetting;
var
  L: TLogLevel;
begin
  CheckEquals('', LogApplyLevels(' Mcp = info ; Script.Foo=0, *=ERROR;;'));
  CheckTrue(LogLevelOf('Mcp.Server') = llInfo, 'Mcp');
  CheckTrue(LogLevelOf('script.foo') = llTrace, 'number');
  CheckTrue(LogLevelOf('Other') = llError, 'root');
  CheckEquals('Bad=LOUD; nolevel', LogApplyLevels('Bad=LOUD; nolevel; App=OFF'));
  CheckTrue(LogLevelOf('App') = llOff, 'the good part is applied');
  CheckTrue(LogLevelFromName(' warn ', L) and (L = llWarn), 'name');
  CheckFalse(LogLevelFromName('7', L), 'out of range');
end;

procedure TTestLog.RecentText;
var
  M: TLogMemoryAppender;
  S: string;
begin
  LogSetLevel('', llTrace);
  M := TLogMemoryAppender.Create(10);
  LogAddAppender(M);
  try
    Log(llInfo, 'Mcp.Server', 'one');
    Log(llWarn, 'Mcp', 'two');
    Log(llDebug, 'Mcpx', 'three');
    Log(llError, 'Script.a', 'four');
    LogFlush;
    S := LogRecentText(M, llTrace, 'mcp', 10);
    CheckTrue(Pos('one', S) > 0, 'child category');
    CheckTrue(Pos('one', S) < Pos('two', S), 'oldest first');
    CheckEquals(0, Pos('three', S), 'not a prefix of a word');
    CheckEquals(0, Pos('four', S), 'other category');
    S := LogRecentText(M, llWarn, '', 10);
    CheckEquals(0, Pos('one', S), 'level');
    CheckTrue((Pos('two', S) > 0) and (Pos('four', S) > 0), 'all from warn');
    S := LogRecentText(M, llTrace, '', 1);
    CheckTrue((Pos('four', S) > 0) and (Pos('two', S) = 0), 'the newest');
    CheckEquals('', LogRecentText(nil, llTrace, '', 5), 'nil');
  finally
    LogRemoveAppender(M);
    M.Free;
    LogResetLevels;
  end;
end;

initialization
  RegisterTest(TTestLog);
end.
