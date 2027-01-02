(*
  Tiny Hexer - unit tests: no frames around the sections of a window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a section has a heading, radio buttons that belong together have a panel
  without border. looks through the source of the program
*)
unit tcNoFrames;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry;

type
  TTestNoFrames = class(TTestCase)
  private
    FFound: TStringList;
    FFiles: Integer;
    procedure Look(const ADir: string);
  published
    procedure NoneAtAll;
  end;

implementation

uses
  RegExpr;

procedure TTestNoFrames.Look(const ADir: string);
var
  F: TSearchRec;
  L: TStringList;
  R: TRegExpr;
begin
  if FindFirst(ADir + '*', faAnyFile, F) <> 0 then
    Exit;
  L := TStringList.Create;
  R := TRegExpr.Create('(?i)\bT(Custom)?(RadioGroup|GroupBox)\b');
  try
    repeat
      if F.Attr and faDirectory <> 0 then
      begin
        // lib: what the compiler made
        if (F.Name[1] <> '.') and not SameText(F.Name, 'lib') then
          Look(ADir + F.Name + PathDelim);
      end
      else if SameText(ExtractFileExt(F.Name), '.pas') or
        SameText(ExtractFileExt(F.Name), '.lfm') or
        SameText(ExtractFileExt(F.Name), '.lpr') then
      begin
        Inc(FFiles);
        L.LoadFromFile(ADir + F.Name);
        if R.Exec(L.Text) then
          FFound.Add(F.Name);
      end;
    until FindNext(F) <> 0;
  finally
    SysUtils.FindClose(F);
    R.Free;
    L.Free;
  end;
end;

procedure TTestNoFrames.NoneAtAll;
begin
  FFiles := 0;
  FFound := TStringList.Create;
  try
    FFound.Sorted := True;
    Look(ExtractFilePath(ParamStr(0)) + '..\..\src\');
    AssertTrue('files: ' + IntToStr(FFiles), FFiles > 100);
    AssertEquals('', FFound.CommaText);
  finally
    FFound.Free;
  end;
end;

initialization
  RegisterTest(TTestNoFrames);

end.
