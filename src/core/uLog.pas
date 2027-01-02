(*
  Tiny Hexer - central log
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  one log for the program and scripts, in the manner of log4net:
  hierarchical categories ('Mcp.Server'), a level per category that the
  sub categories inherit, and appenders (file with rotation, debug output,
  memory). entries are queued and written by a writer thread, so the main
  thread does not wait for the disk; errors are written at once. registered
  secrets never reach an appender. without forms, so the unit tests, thmcp
  and the program share it.
*)
unit uLog;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs;

type
  // may be in the log already, see LogKnows
  EKnown = class(Exception)
  public
    Logged: Boolean;
  end;

  TLogLevel = (llTrace, llDebug, llInfo, llWarn, llError, llFatal, llOff);

  TLogEntry = record
    Time: TDateTime;        // local time
    Level: TLogLevel;
    Category: string;
    Text: string;
    ThreadId: TThreadID;
    ExceptClass: string;    // '' without exception
    Stack: string;          // one frame per line, '' without exception
  end;

  { the target of the entries; Write runs in the writer thread (or in the
    caller without LogStartAsync), one entry at a time, never in parallel }
  TLogAppender = class
  public
    procedure Write(const E: TLogEntry); virtual; abstract;
    // after the last one of those that were written together
    procedure Written; virtual;
    procedure Flush; virtual;
  end;

  { a text file in UTF-8; when it would grow past MaxSize, it becomes
    name.1 (name.1 becomes name.2 ...), at most MaxFiles old files stay.
    all instances write into the same one: it is open and locked only for the
    entries that are written together }
  TLogFileAppender = class(TLogAppender)
  private
    FFileName: string;
    FMaxSize: Int64;
    FMaxFiles: Integer;
    FStream: TFileStream;
    FLock: TObject;
    // not before, in ticks
    FNextLock, FNextOpen: QWord;
    function OpenFile: Boolean;
    procedure Rotate;
  public
    constructor Create(const AFileName: string; AMaxSize: Int64 = 1048576;
      AMaxFiles: Integer = 3);
    destructor Destroy; override;
    procedure Write(const E: TLogEntry); override;
    procedure Written; override;
    property FileName: string read FFileName;
  end;

  { OutputDebugString, to read with DebugView or a debugger }
  TLogDebugAppender = class(TLogAppender)
  public
    procedure Write(const E: TLogEntry); override;
  end;

  { the last Capacity entries, for the log window, the mcp tool read_log and the tests }
  TLogMemoryAppender = class(TLogAppender)
  private
    FLock: TCriticalSection;
    FEntries: array of TLogEntry;
    FCount, FFirst, FCapacity: Integer;
  public
    constructor Create(ACapacity: Integer = 1000);
    destructor Destroy; override;
    procedure Write(const E: TLogEntry); override;
    procedure Clear;
    function Count: Integer;
    function Entry(Index: Integer): TLogEntry; // 0 = oldest
  end;

const
  LOG_LEVEL_NAMES: array[TLogLevel] of string =
    ('TRACE', 'DEBUG', 'INFO', 'WARN', 'ERROR', 'FATAL', 'OFF');
  LOG_SECRET_MASK = '***';

// the level of a category ('' = root); the sub categories inherit it
procedure LogSetLevel(const Category: string; Level: TLogLevel);
// removes the own level of a category, it inherits again
procedure LogResetLevel(const Category: string);
// removes all levels; the root is llWarn again
procedure LogResetLevels;
// the level that applies to a category (own or inherited)
function LogLevelOf(const Category: string): TLogLevel;
function LogEnabled(const Category: string; Level: TLogLevel): Boolean;
// 'TRACE' .. 'OFF' (any case, blanks around) or '0' .. '6'
function LogLevelFromName(const S: string; out Level: TLogLevel): Boolean;
{ levels from a setting: 'Mcp=INFO; Script.Foo=DEBUG; *=WARN' (* or an empty
  name is the root); separated by ';' or ','. returns the parts it did not
  understand, '' when all were fine }
function LogApplyLevels(const Spec: string): string;

procedure Log(Level: TLogLevel; const Category, Text: string);
procedure LogFmt(Level: TLogLevel; const Category, Fmt: string;
  const Args: array of const);
{ an exception as llError with class and call stack, nothing for one that is in
  the log already (EKnown); inside the except block
  of E the stack is the one of the raise, otherwise the caller's }
procedure LogException(const Category: string; E: Exception;
  const Text: string = ''; Level: TLogLevel = llError);

{ an error in the program (access violation, invalid cast, ...), not a wrong input
  of whoever called: only then the stack is worth logging }
function LogIsBug(E: TObject): Boolean;

{ a wrong input as one line, a bug with its stack (LogException) }
procedure LogFailure(const Category: string; E: Exception; const Text: string;
  Level: TLogLevel = llWarn);

{ True if whoever raised E has written the reason to the log already (a step that
  was not allowed): who only passes it on writes nothing }
function LogKnows(E: TObject): Boolean;

// the log owns the appender from now on
procedure LogAddAppender(A: TLogAppender);
// takes it back (the caller frees it)
procedure LogRemoveAppender(A: TLogAppender);
// frees all appenders
procedure LogClearAppenders;

{ a text that is replaced by LOG_SECRET_MASK in every entry (key of the MCP
  server ...); empty texts are ignored }
procedure LogAddSecret(const Secret: string);
procedure LogRemoveSecret(const Secret: string);

{ True: entries go through the writer thread; False (default until
  LogStartAsync): the caller writes them itself }
procedure LogStartAsync;
procedure LogStopAsync;
// writes everything queued, in order, and flushes the appenders
procedure LogFlush;

// one line per entry (more lines for an exception), as the file has it
function LogFormatEntry(const E: TLogEntry): string;
{ the entries of M from MinLevel on whose category is Category or one below
  it ('' = all), the newest Max of them, oldest first, a line ending after each }
function LogRecentText(M: TLogMemoryAppender; MinLevel: TLogLevel;
  const Category: string; Max: Integer): string;
// module and offset per frame: 'tinyhexer.exe+0x1A2B3'
function LogStackText(Addr: CodePointer; FrameCount: Longint;
  Frames: PCodePointer): string;

var
  // the recent entries of the program (log window, MCP read_log); nil if none
  LogRecent: TLogMemoryAppender = nil;
  // the log file of the program, '' without one
  LogFileName: string = '';

implementation

uses
  Windows,
  THFileGate;

const
  // for another instance that is writing, in milliseconds
  LOCK_WAIT = 2000;
  // after a failure that took time: each entry would wait again
  PAUSE_AFTER_FAILURE = 60000;
  SLOW_FAILURE = 100;
  GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS = 4;
  GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT = 2;

function GetModuleHandleExW(dwFlags: DWORD; lpModuleName: Pointer;
  var phModule: HMODULE): BOOL; stdcall; external 'kernel32.dll';

type
  TLogWriter = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  QueueLock, WriteLock, ConfigLock: SyncObjs.TCriticalSection;
  Queue: array of TLogEntry;
  QueueCount: Integer;
  Appenders: TList;
  Levels: TStringList;          // category (lower case) -> Ord(level)
  RootLevel: TLogLevel = llWarn;
  Secrets: TStringList;
  Writer: TLogWriter;
  WakeUp: SyncObjs.TEvent;

{ TLogAppender }

procedure TLogAppender.Written;
begin
end;

procedure TLogAppender.Flush;
begin
end;

{ TLogFileAppender }

constructor TLogFileAppender.Create(const AFileName: string; AMaxSize: Int64;
  AMaxFiles: Integer);
begin
  inherited Create;
  FFileName := AFileName;
  FMaxSize := AMaxSize;
  FMaxFiles := AMaxFiles;
end;

destructor TLogFileAppender.Destroy;
begin
  Written;
  inherited Destroy;
end;

// False: not now
function TLogFileAppender.OpenFile: Boolean;
var
  T: QWord;
begin
  T := GetTickCount64;
  Result := T >= FNextOpen;
  if not Result then
    Exit;
  try
    OwnFolder(ExtractFileDir(FFileName));
    if (FLock = nil) and (T >= FNextLock) then
    begin
      FLock := TFileLock.Create(FFileName + '.lock', LOCK_WAIT);
      // no right to make files there: the log may be writable all the same
      if not TFileLock(FLock).Locked then
        FNextLock := GetTickCount64 + PAUSE_AFTER_FAILURE;
      T := GetTickCount64;
    end;
    if FileExists(FFileName) then
      FStream := TOwnFileStream.Create(FFileName, fmOpenReadWrite or fmShareDenyWrite)
    else
      FStream := TOwnFileStream.Create(FFileName, fmCreate or fmShareDenyWrite);
    FStream.Seek(0, soEnd);
  except
    if GetTickCount64 - T >= SLOW_FAILURE then
      FNextOpen := GetTickCount64 + PAUSE_AFTER_FAILURE;
    raise;
  end;
end;

procedure TLogFileAppender.Rotate;
var
  i: Integer;
begin
  FreeAndNil(FStream);
  if FMaxFiles < 1 then
  begin
    OwnDelete(FFileName);
    Exit;
  end;
  OwnDelete(FFileName + '.' + IntToStr(FMaxFiles));
  for i := FMaxFiles - 1 downto 1 do
    if FileExists(FFileName + '.' + IntToStr(i)) then
      OwnRename(FFileName + '.' + IntToStr(i), FFileName + '.' + IntToStr(i + 1));
  OwnRename(FFileName, FFileName + '.1');
end;

procedure TLogFileAppender.Write(const E: TLogEntry);
var
  S: string;
begin
  S := LogFormatEntry(E) + LineEnding;
  try
    if (FStream = nil) and not OpenFile then
      Exit;
    if (FMaxSize > 0) and (FStream.Size > 0) and
      (FStream.Size + Length(S) > FMaxSize) then
    begin
      Rotate;
      if not OpenFile then
        Exit;
    end;
    FStream.WriteBuffer(PChar(S)^, Length(S));
  except
    // the log must never break the program; the entry is lost
    FreeAndNil(FStream);
  end;
end;

procedure TLogFileAppender.Written;
begin
  FreeAndNil(FStream);
  FreeAndNil(FLock);
end;

{ TLogDebugAppender }

procedure TLogDebugAppender.Write(const E: TLogEntry);
begin
  OutputDebugStringW(PWideChar(UnicodeString('Tiny Hexer ' + LogFormatEntry(E))));
end;

{ TLogMemoryAppender }

constructor TLogMemoryAppender.Create(ACapacity: Integer);
begin
  inherited Create;
  FLock := SyncObjs.TCriticalSection.Create;
  if ACapacity < 1 then
    ACapacity := 1;
  FCapacity := ACapacity;
  SetLength(FEntries, FCapacity);
end;

destructor TLogMemoryAppender.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TLogMemoryAppender.Write(const E: TLogEntry);
begin
  FLock.Enter;
  try
    if FCount < FCapacity then
    begin
      FEntries[(FFirst + FCount) mod FCapacity] := E;
      Inc(FCount);
    end
    else
    begin
      FEntries[FFirst] := E;
      FFirst := (FFirst + 1) mod FCapacity;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TLogMemoryAppender.Clear;
begin
  FLock.Enter;
  try
    FCount := 0;
    FFirst := 0;
  finally
    FLock.Leave;
  end;
end;

function TLogMemoryAppender.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FCount;
  finally
    FLock.Leave;
  end;
end;

function TLogMemoryAppender.Entry(Index: Integer): TLogEntry;
begin
  FLock.Enter;
  try
    if (Index < 0) or (Index >= FCount) then
      raise EListError.CreateFmt('log entry %d out of range', [Index]);
    Result := FEntries[(FFirst + Index) mod FCapacity];
  finally
    FLock.Leave;
  end;
end;

{ levels }

procedure LogSetLevel(const Category: string; Level: TLogLevel);
var
  i: Integer;
  Key: string;
begin
  Key := LowerCase(Category);
  ConfigLock.Enter;
  try
    if Key = '' then
      RootLevel := Level
    else
    begin
      i := Levels.IndexOf(Key);
      if i < 0 then
        Levels.AddObject(Key, TObject(PtrInt(Ord(Level))))
      else
        Levels.Objects[i] := TObject(PtrInt(Ord(Level)));
    end;
  finally
    ConfigLock.Leave;
  end;
end;

procedure LogResetLevel(const Category: string);
var
  i: Integer;
begin
  ConfigLock.Enter;
  try
    if Category = '' then
      RootLevel := llWarn
    else
    begin
      i := Levels.IndexOf(LowerCase(Category));
      if i >= 0 then
        Levels.Delete(i);
    end;
  finally
    ConfigLock.Leave;
  end;
end;

procedure LogResetLevels;
begin
  ConfigLock.Enter;
  try
    Levels.Clear;
    RootLevel := llWarn;
  finally
    ConfigLock.Leave;
  end;
end;

function LogLevelOf(const Category: string): TLogLevel;
var
  Key: string;
  i, p: Integer;
begin
  Key := LowerCase(Category);
  ConfigLock.Enter;
  try
    // 'a.b.c', then 'a.b', then 'a', then the root
    while Key <> '' do
    begin
      i := Levels.IndexOf(Key);
      if i >= 0 then
        Exit(TLogLevel(PtrInt(Levels.Objects[i])));
      p := LastDelimiter('.', Key);
      if p > 0 then
        Key := Copy(Key, 1, p - 1)
      else
        Key := '';
    end;
    Result := RootLevel;
  finally
    ConfigLock.Leave;
  end;
end;

function LogLevelFromName(const S: string; out Level: TLogLevel): Boolean;
var
  T: string;
  L: TLogLevel;
begin
  T := UpperCase(Trim(S));
  for L := Low(TLogLevel) to High(TLogLevel) do
    if (T = LOG_LEVEL_NAMES[L]) or (T = IntToStr(Ord(L))) then
    begin
      Level := L;
      Exit(True);
    end;
  Level := llOff;
  Result := False;
end;

function LogApplyLevels(const Spec: string): string;
var
  Parts: TStringList;
  i, p: Integer;
  Part, Name: string;
  L: TLogLevel;
begin
  Result := '';
  Parts := TStringList.Create;
  try
    Parts.Delimiter := ';';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := StringReplace(Spec, ',', ';', [rfReplaceAll]);
    for i := 0 to Parts.Count - 1 do
    begin
      Part := Trim(Parts[i]);
      if Part = '' then
        Continue;
      p := Pos('=', Part);
      Name := Trim(Copy(Part, 1, p - 1));
      if Name = '*' then
        Name := '';
      if (p > 0) and LogLevelFromName(Copy(Part, p + 1, MaxInt), L) then
        LogSetLevel(Name, L)
      else
      begin
        if Result <> '' then
          Result := Result + '; ';
        Result := Result + Part;
      end;
    end;
  finally
    Parts.Free;
  end;
end;

function LogEnabled(const Category: string; Level: TLogLevel): Boolean;
begin
  Result := (Level < llOff) and (Level >= LogLevelOf(Category));
end;

{ secrets }

procedure LogAddSecret(const Secret: string);
begin
  if Secret = '' then
    Exit;
  ConfigLock.Enter;
  try
    if Secrets.IndexOf(Secret) < 0 then
      Secrets.Add(Secret);
  finally
    ConfigLock.Leave;
  end;
end;

procedure LogRemoveSecret(const Secret: string);
var
  i: Integer;
begin
  ConfigLock.Enter;
  try
    i := Secrets.IndexOf(Secret);
    if i >= 0 then
      Secrets.Delete(i);
  finally
    ConfigLock.Leave;
  end;
end;

function MaskSecrets(const S: string): string;
var
  i: Integer;
begin
  Result := S;
  ConfigLock.Enter;
  try
    for i := 0 to Secrets.Count - 1 do
      Result := StringReplace(Result, Secrets[i], LOG_SECRET_MASK, [rfReplaceAll]);
  finally
    ConfigLock.Leave;
  end;
end;

{ queue and writing }

// writes all queued entries in order; WriteLock keeps writer thread and
// LogFlush apart
procedure Drain;
var
  Batch: array of TLogEntry;
  n, i, j: Integer;
begin
  WriteLock.Enter;
  try
    repeat
      QueueLock.Enter;
      try
        n := QueueCount;
        Batch := Copy(Queue, 0, n);
        QueueCount := 0;
      finally
        QueueLock.Leave;
      end;
      for i := 0 to n - 1 do
        for j := 0 to Appenders.Count - 1 do
          try
            TLogAppender(Appenders[j]).Write(Batch[i]);
          except
            // a broken appender must not stop the others
          end;
      if n > 0 then
        for j := 0 to Appenders.Count - 1 do
          try
            TLogAppender(Appenders[j]).Written;
          except
          end;
    until n = 0;
  finally
    WriteLock.Leave;
  end;
end;

procedure Enqueue(var E: TLogEntry);
begin
  E.Text := MaskSecrets(E.Text);
  E.Stack := MaskSecrets(E.Stack);
  QueueLock.Enter;
  try
    if QueueCount = Length(Queue) then
      SetLength(Queue, QueueCount * 2 + 16);
    Queue[QueueCount] := E;
    Inc(QueueCount);
  finally
    QueueLock.Leave;
  end;
  if E.Level >= llError then
    LogFlush // an error is on disk before the caller goes on
  else if Writer = nil then
    Drain
  else
    WakeUp.SetEvent;
end;

function NewEntry(Level: TLogLevel; const Category, Text: string): TLogEntry;
begin
  Result.Time := Now;
  Result.Level := Level;
  Result.Category := Category;
  Result.Text := Text;
  Result.ThreadId := GetCurrentThreadId;
  Result.ExceptClass := '';
  Result.Stack := '';
end;

procedure Log(Level: TLogLevel; const Category, Text: string);
var
  E: TLogEntry;
begin
  if not LogEnabled(Category, Level) then
    Exit;
  E := NewEntry(Level, Category, Text);
  Enqueue(E);
end;

procedure LogFmt(Level: TLogLevel; const Category, Fmt: string;
  const Args: array of const);
begin
  if LogEnabled(Category, Level) then
    Log(Level, Category, Format(Fmt, Args));
end;

function LogKnows(E: TObject): Boolean;
begin
  Result := (E is EKnown) and EKnown(E).Logged;
end;

function LogIsBug(E: TObject): Boolean;
begin
  Result := (E is EExternal) or (E is EInvalidCast) or (E is EAbstractError) or
    (E is EAssertionFailed) or (E is EInvalidPointer) or (E is EOutOfMemory);
end;

procedure LogFailure(const Category: string; E: Exception; const Text: string;
  Level: TLogLevel);
begin
  if LogIsBug(E) then
    LogException(Category, E, Text, Level)
  else if not LogKnows(E) then
    // one line also when the message has line breaks (the place of a script error)
    Log(Level, Category, StringReplace(StringReplace(Text + ': ' + E.Message,
      #13#10, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
end;

procedure LogException(const Category: string; E: Exception;
  const Text: string; Level: TLogLevel);
var
  Entry: TLogEntry;
  Msg: string;
begin
  if not LogEnabled(Category, Level) or LogKnows(E) then
    Exit;
  if E = nil then
    Msg := Text
  else if Text = '' then
    Msg := E.Message
  else
    Msg := Text + ': ' + E.Message;
  Entry := NewEntry(Level, Category, Msg);
  if E <> nil then
  begin
    Entry.ExceptClass := E.ClassName;
    if ExceptObject = TObject(E) then
      Entry.Stack := LogStackText(ExceptAddr, ExceptFrameCount, ExceptFrames)
    else
      Entry.Stack := LogStackText(get_caller_addr(get_frame), 0, nil);
  end;
  Enqueue(Entry);
end;

procedure LogFlush;
var
  i: Integer;
begin
  Drain;
  WriteLock.Enter;
  try
    for i := 0 to Appenders.Count - 1 do
      try
        TLogAppender(Appenders[i]).Flush;
      except
      end;
  finally
    WriteLock.Leave;
  end;
end;

{ TLogWriter }

procedure TLogWriter.Execute;
begin
  while not Terminated do
  begin
    WakeUp.WaitFor(500);
    Drain;
  end;
end;

procedure LogStartAsync;
begin
  if Writer <> nil then
    Exit;
  Writer := TLogWriter.Create(False);
end;

procedure LogStopAsync;
begin
  if Writer = nil then
    Exit;
  Writer.Terminate;
  WakeUp.SetEvent;
  Writer.WaitFor;
  FreeAndNil(Writer);
  LogFlush;
end;

{ appenders }

procedure LogAddAppender(A: TLogAppender);
begin
  if A = nil then
    Exit;
  WriteLock.Enter;
  try
    if Appenders.IndexOf(A) < 0 then
      Appenders.Add(A);
  finally
    WriteLock.Leave;
  end;
end;

procedure LogRemoveAppender(A: TLogAppender);
begin
  LogFlush;
  WriteLock.Enter;
  try
    Appenders.Remove(A);
  finally
    WriteLock.Leave;
  end;
end;

procedure LogClearAppenders;
var
  i: Integer;
begin
  LogFlush;
  WriteLock.Enter;
  try
    for i := 0 to Appenders.Count - 1 do
      TObject(Appenders[i]).Free;
    Appenders.Clear;
  finally
    WriteLock.Leave;
  end;
end;

{ text }

function LocalOffsetText: string;
var
  m: Integer;
begin
  m := -GetLocalTimeOffset; // GetLocalTimeOffset: UTC - local in minutes
  if m < 0 then
    Result := '-'
  else
    Result := '+';
  m := Abs(m);
  Result := Result + Format('%.2d:%.2d', [m div 60, m mod 60]);
end;

function LogRecentText(M: TLogMemoryAppender; MinLevel: TLogLevel;
  const Category: string; Max: Integer): string;
var
  Picked: array of TLogEntry;
  E: TLogEntry;
  i, n: Integer;
  C: string;
begin
  Result := '';
  if (M = nil) or (Max <= 0) then
    Exit;
  C := LowerCase(Category);
  Picked := nil;
  SetLength(Picked, Max);
  n := 0;
  i := M.Count - 1;
  while (i >= 0) and (n < Max) do
  begin
    E := M.Entry(i);
    if (E.Level >= MinLevel) and ((C = '') or (LowerCase(E.Category) = C) or
      (Pos(C + '.', LowerCase(E.Category)) = 1)) then
    begin
      Picked[n] := E;
      Inc(n);
    end;
    Dec(i);
  end;
  for i := n - 1 downto 0 do
    Result := Result + LogFormatEntry(Picked[i]) + LineEnding;
end;

function LogFormatEntry(const E: TLogEntry): string;
var
  L: TStringList;
  i: Integer;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss"."zzz', E.Time) + ' ' +
    LocalOffsetText + ' ' + Format('%-5s', [LOG_LEVEL_NAMES[E.Level]]) + ' ' +
    E.Category + ' (' + IntToStr(PtrUInt(E.ThreadId)) + ') ' + E.Text;
  if E.ExceptClass <> '' then
    Result := Result + ' [' + E.ExceptClass + ']';
  if E.Stack <> '' then
  begin
    L := TStringList.Create;
    try
      L.Text := E.Stack;
      for i := 0 to L.Count - 1 do
        Result := Result + LineEnding + '    at ' + L[i];
    finally
      L.Free;
    end;
  end;
end;

function FrameText(Addr: CodePointer): string;
var
  M: HMODULE;
  Buf: array[0..MAX_PATH] of WideChar;
  n: DWORD;
begin
  M := 0;
  if GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS or
    GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, Addr, M) and (M <> 0) then
  begin
    n := GetModuleFileNameW(M, Buf, MAX_PATH);
    Result := ExtractFileName(UTF8Encode(UnicodeString(Copy(Buf, 0, n)))) +
      '+0x' + IntToHex(PtrUInt(Addr) - PtrUInt(M), 1);
  end
  else
    Result := '0x' + IntToHex(PtrUInt(Addr), SizeOf(Pointer) * 2);
end;

function LogStackText(Addr: CodePointer; FrameCount: Longint;
  Frames: PCodePointer): string;
var
  i: Integer;
begin
  Result := '';
  if Addr <> nil then
    Result := FrameText(Addr);
  if Frames <> nil then
    for i := 0 to FrameCount - 1 do
      Result := Result + LineEnding + FrameText(Frames[i]);
end;

initialization
  QueueLock := SyncObjs.TCriticalSection.Create;
  WriteLock := SyncObjs.TCriticalSection.Create;
  ConfigLock := SyncObjs.TCriticalSection.Create;
  WakeUp := SyncObjs.TEvent.Create(nil, False, False, '');
  Appenders := TList.Create;
  Levels := TStringList.Create;
  Levels.Sorted := True;
  Secrets := TStringList.Create;
  Secrets.CaseSensitive := True;

finalization
  LogStopAsync;
  LogRecent := nil; // freed with the appenders
  LogClearAppenders;
  Secrets.Free;
  Levels.Free;
  Appenders.Free;
  WakeUp.Free;
  ConfigLock.Free;
  WriteLock.Free;
  QueueLock.Free;
end.
