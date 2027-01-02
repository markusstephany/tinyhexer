(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the version resource of a file (THVersion) }
unit tcVersion;

{$mode delphi}

interface

uses
  Windows, SysUtils, fpcunit, testregistry, THVersion;

type
  TTestVersion = class(TTestCase)
  published
    procedure Text;
    procedure WithoutVersionInfo;
    procedure SystemFile;
    procedure InstanceNumbers;
  end;

implementation

uses
  uUtils;

procedure TTestVersion.Text;
var
  Info: TVSFixedFileInfo;
begin
  FillChar(Info, SizeOf(Info), 0);
  AssertEquals('zeros', '0.0.0.0', VersionText(Info));
  Info.dwFileVersionMS := $00010009;
  Info.dwFileVersionLS := $00000003;
  AssertEquals('1.9.0.3', VersionText(Info));
end;

procedure TTestVersion.WithoutVersionInfo;
var
  Info: TVSFixedFileInfo;
  F: string;
begin
  F := GetTempDir + 'th_no_such_file.exe';
  AssertFalse('no file', FileVersionInfo(F, Info));
  AssertEquals('no file', '0.0.0.0', FileVersionText(F));
  // the test program has no version resource
  AssertEquals('no resource', '0.0.0.0', FileVersionText(ParamStr(0)));
  AssertEquals('empty name', '0.0.0.0', FileVersionText);
  AssertEquals('no copyright', '', FileCopyright);
end;

procedure TTestVersion.SystemFile;
var
  F: string;
  Info: TVSFixedFileInfo;
begin
  F := SysUtils.GetEnvironmentVariable('SystemRoot') + '\System32\kernel32.dll';
  AssertTrue('read', FileVersionInfo(F, Info));
  AssertTrue('version: ' + FileVersionText(F), FileVersionText(F) <> '0.0.0.0');
  AssertEquals('same', VersionText(Info), FileVersionText(F));
  // the copyright of the program, when a build is there
  F := ExtractFilePath(ParamStr(0)) + '..\..\bin\dbg\tinyhexer.exe';
  if FileExists(F) then
    AssertTrue('copyright: ' + FileCopyright(F), Pos('Markus Stephany', FileCopyright(F)) > 0);
end;

// the smallest free one, also a gap
procedure TTestVersion.InstanceNumbers;
var
  Name: string;
  A, B, C: THandle;
begin
  Name := 'th unit test instance ' + IntToStr(GetCurrentProcessId) + ' ';
  AssertEquals(1, TakeInstanceNumber(Name, A));
  AssertEquals(2, TakeInstanceNumber(Name, B));
  AssertEquals(3, TakeInstanceNumber(Name, C));
  CloseHandle(B);
  AssertEquals('gap', 2, TakeInstanceNumber(Name, B));
  CloseHandle(A);
  CloseHandle(B);
  CloseHandle(C);
  AssertEquals('all free', 1, TakeInstanceNumber(Name, A));
  CloseHandle(A);
  AssertEquals('1', SubstituteEnvVars('%INSTANCE%'));
end;

initialization
  RegisterTest(TTestVersion);

end.
