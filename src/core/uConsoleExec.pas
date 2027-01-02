(*
  Tiny Hexer - runs a console program and collects its output
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uConsoleExec;

{$MODE DELPHI}

interface

uses
  Windows, SysUtils, Classes, LazUTF8;

// runs ApplicationName with Parameters in Directory (nil: current directory)
// without a window and returns everything the program writes to its standard
// output in AppOutput, as utf-8: a program that writes valid utf-8 is taken as
// it is, anything else is read in the oem code page of the console. the result is the exit code of the program (STILL_ACTIVE
// if it did not end within 5 seconds after closing its output).
// raises an exception if the program cannot be found or is no console program.
function ExecConsoleApp(const ApplicationName, Parameters: string;
  Directory: PChar; var AppOutput: string): DWORD;

implementation

uses
  THFileGate;

resourcestring
  STR_ERR_NOT_FOUND = 'Cannot find %s';
  STR_ERR_NO_CONSOLE = '%s is not a console program';
  STR_ERR_INVALID_EXT = '%s has invalid file extension';

const
  WAIT_AFTER_OUTPUT = 5000;
  SUBSYSTEM_CONSOLE = 3;

type
  TExeKind = (ekOther, ekDos, ekConsole);

// looks into the exe header: dos program (no pe header), pe console program
// or anything else (gui, dll, ...)
function GetExeKind(const FileName: string): TExeKind;
var
  f: TFileStream;
  Magic: Word;
  PEOffset: Longint;
  Sig: DWORD;
  Characteristics, Subsystem: Word;
begin
  Result := ekOther;
  // only its header, to start it; the start itself is asked for
  f := TOwnFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    if (f.Read(Magic, 2) <> 2) or (Magic <> $5A4D) then // 'MZ'
      Exit;
    Result := ekDos;
    f.Position := $3C;
    if (f.Read(PEOffset, 4) <> 4) or (PEOffset <= 0) or (PEOffset > f.Size - 4) then
      Exit;
    f.Position := PEOffset;
    if f.Read(Sig, 4) <> 4 then
      Exit;
    case Sig and $FFFF of
      $4550: ; // 'PE', checked below
      $454E, $454C: // 'NE', 'LE': 16 bit windows / os/2
        begin
          Result := ekOther;
          Exit;
        end;
    else
      Exit; // plain dos program
    end;
    Result := ekOther;
    // file header (20 bytes): characteristics at 18
    f.Position := PEOffset + 4 + 18;
    if f.Read(Characteristics, 2) <> 2 then
      Exit;
    if (Characteristics and $0002 = 0) or (Characteristics and $2000 <> 0) then
      Exit; // not executable or a dll
    // optional header follows the file header: subsystem at 68 (pe32 and pe32+)
    f.Position := PEOffset + 4 + 20 + 68;
    if (f.Read(Subsystem, 2) = 2) and (Subsystem = SUBSYSTEM_CONSOLE) then
      Result := ekConsole;
  finally
    f.Free;
  end;
end;

// console output in the oem code page (or already utf-8) as utf-8
function ConsoleTextToUtf8(const S: string): string;
var
  W: UnicodeString;
  n: Integer;
begin
  if (S = '') or (FindInvalidUTF8Codepoint(PChar(S), Length(S)) < 0) then
    Exit(S);
  n := MultiByteToWideChar(GetOEMCP, 0, PChar(S), Length(S), nil, 0);
  SetLength(W, n);
  if n > 0 then
    MultiByteToWideChar(GetOEMCP, 0, PChar(S), Length(S), PWideChar(W), n);
  Result := UTF8Encode(W);
end;

// cmd.exe with its full path (not searched in the current folder)
function CmdExe: string;
var
  Buf: array[0..MAX_PATH] of WideChar;
begin
  if GetSystemDirectoryW(Buf, MAX_PATH) <> 0 then
    Result := IncludeTrailingPathDelimiter(UTF8Encode(UnicodeString(PWideChar(@Buf)))) +
      'cmd.exe'
  else
    Result := 'cmd.exe';
end;

function BuildCommandLine(const ApplicationName, Parameters: string): string;
var
  Ext: string;
  Buf: array[0..MAX_PATH] of WideChar;
  FilePart: PWideChar;
  Len: DWORD;
  Path: string;
  WPath: UnicodeString;
begin
  FilePart := nil;
  Ext := UpperCase(ExtractFileExt(ApplicationName));
  if (Ext = '.BAT') or (Ext = '.CMD') then
  begin
    Result := Format('"%s" %s', [ApplicationName, Parameters]);
    Exit;
  end;
  if (Ext <> '') and (Ext <> '.EXE') and (Ext <> '.COM') then
    raise EInOutError.CreateFmt(STR_ERR_INVALID_EXT, [ApplicationName]);
  Len := SearchPathW(nil, PWideChar(UnicodeString(ApplicationName)), '.EXE',
    Length(Buf), Buf, FilePart);
  if (Len = 0) or (Len >= DWORD(Length(Buf))) then
    raise EInOutError.CreateFmt(STR_ERR_NOT_FOUND, [ApplicationName]);
  SetString(WPath, PWideChar(@Buf[0]), Len);
  Path := UTF8Encode(WPath);
  if Ext = '.COM' then
    Result := Format('"%s" /c""%s" %s"', [CmdExe, Path, Parameters])
  else
    case GetExeKind(Path) of
      ekDos: Result := Format('"%s" /c""%s" %s"', [CmdExe, Path, Parameters]);
      ekConsole: Result := Format('"%s" %s', [Path, Parameters]);
    else
      raise EInOutError.CreateFmt(STR_ERR_NO_CONSOLE, [ApplicationName]);
    end;
end;

function ExecConsoleApp(const ApplicationName, Parameters: string;
  Directory: PChar; var AppOutput: string): DWORD;
var
  CommandLine, Chunk: string;
  sa: TSecurityAttributes;
  si: Windows.TStartupInfoW;
  CmdW, DirW: UnicodeString;
  PDir: PWideChar;
  pi: TProcessInformation;
  ReadPipe, WritePipe: THandle;
  Buf: array[0..1023] of AnsiChar;
  BytesRead: DWORD;
begin
  AppOutput := '';
  CommandLine := BuildCommandLine(ApplicationName, Parameters);

  FillChar(sa, SizeOf(sa), 0);
  sa.nLength := SizeOf(sa);
  sa.bInheritHandle := True;
  if not CreatePipe(ReadPipe, WritePipe, @sa, 0) then
    RaiseLastOSError;
  try
    // only the write end goes to the child
    if not SetHandleInformation(ReadPipe, HANDLE_FLAG_INHERIT, 0) then
      RaiseLastOSError;
    FillChar(si, SizeOf(si), 0);
    si.cb := SizeOf(si);
    si.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
    si.wShowWindow := SW_HIDE;
    si.hStdOutput := WritePipe;
    CmdW := UnicodeString(CommandLine); // CreateProcess may write to the buffer
    DirW := UnicodeString(string(Directory));
    if Directory = nil then
      PDir := nil
    else
      PDir := PWideChar(DirW);
    if not CreateProcessW(nil, PWideChar(CmdW), nil, nil, True,
      CREATE_NO_WINDOW, nil, PDir, si, pi) then
    begin
      CloseHandle(WritePipe);
      RaiseLastOSError;
    end;
    CloseHandle(pi.hThread);
    // our copy of the write end must be closed, otherwise ReadFile would not
    // return when the child ends
    CloseHandle(WritePipe);
    try
      while ReadFile(ReadPipe, Buf, SizeOf(Buf), BytesRead, nil) do
        if BytesRead > 0 then
        begin
          SetString(Chunk, PAnsiChar(@Buf[0]), BytesRead);
          AppOutput := AppOutput + Chunk;
        end;
      AppOutput := ConsoleTextToUtf8(AppOutput);
      WaitForSingleObject(pi.hProcess, WAIT_AFTER_OUTPUT);
      if not GetExitCodeProcess(pi.hProcess, Result) then
        Result := STILL_ACTIVE;
    finally
      CloseHandle(pi.hProcess);
    end;
  finally
    CloseHandle(ReadPipe);
  end;
end;

end.
