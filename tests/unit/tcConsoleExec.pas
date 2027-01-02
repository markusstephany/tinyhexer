(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ running console programs and reading their output (uConsoleExec), with cmd.exe }
unit tcConsoleExec;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpcunit, testregistry, uConsoleExec;

type
  TTestConsoleExec = class(TTestCase)
  private
    procedure Refused(const App, Msg: string);
  published
    procedure OutputAndExitCode;
    procedure OemOutput;
    procedure LongOutput;
    procedure WorkingDirectory;
    procedure BatchFile;
    procedure NotRunnable;
  end;

implementation

procedure TTestConsoleExec.OutputAndExitCode;
var
  S: string;
begin
  S := 'old';
  AssertEquals('exit code', 7, Integer(ExecConsoleApp('cmd.exe', '/c echo abc& exit 7', nil, S)));
  AssertEquals('output', 'abc'#13#10, S);
  AssertEquals('without extension', 0, Integer(ExecConsoleApp('cmd', '/c exit 0', nil, S)));
  AssertEquals('no output', '', S);
end;

// cmd writes to a pipe in the oem code page
procedure TTestConsoleExec.OemOutput;
var
  S: string;
begin
  ExecConsoleApp('cmd.exe', '/c echo äöü', nil, S);
  AssertEquals('äöü'#13#10, S);
end;

// more than one read and more than the pipe holds
procedure TTestConsoleExec.LongOutput;
var
  S: string;
begin
  ExecConsoleApp('cmd.exe', '/c for /l %i in (1,1,3000) do @echo 0123456789012345678901234567', nil, S);
  AssertEquals(3000 * 30, Length(S));
end;

procedure TTestConsoleExec.WorkingDirectory;
var
  S, Dir: string;
begin
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'th-ä-' + IntToStr(GetProcessID);
  AssertTrue('folder', ForceDirectories(Dir));
  try
    ExecConsoleApp('cmd.exe', '/c cd', PChar(Dir), S);
    AssertEquals(ExtractFileName(Dir), ExtractFileName(Trim(S)));
  finally
    RemoveDir(Dir);
  end;
end;

procedure TTestConsoleExec.BatchFile;
var
  S, FN: string;
  L: TStringList;
begin
  FN := IncludeTrailingPathDelimiter(GetTempDir) + 'th test ' + IntToStr(GetProcessID) + '.cmd';
  L := TStringList.Create;
  try
    L.Text := '@echo [%~1]'#13#10'@exit 3';
    L.SaveToFile(FN);
  finally
    L.Free;
  end;
  try
    AssertEquals('exit code', 3, Integer(ExecConsoleApp(FN, '"a b"', nil, S)));
    AssertEquals('parameter', '[a b]'#13#10, S);
  finally
    DeleteFile(FN);
  end;
end;

procedure TTestConsoleExec.Refused(const App, Msg: string);
var
  S, Text: string;
begin
  Text := '';
  try
    ExecConsoleApp(App, '', nil, S);
  except
    on E: EInOutError do
      Text := E.Message;
  end;
  AssertEquals(App, Msg, Text);
end;

procedure TTestConsoleExec.NotRunnable;
begin
  Refused('th-no-such-program.exe', 'Cannot find th-no-such-program.exe');
  Refused('explorer.exe', 'explorer.exe is not a console program');
  Refused('some.txt', 'some.txt has invalid file extension');
end;

initialization
  RegisterTest(TTestConsoleExec);
end.
