(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ that nobody loads a dll past the gate (uDllGate) }
unit tcDllGate;

{$mode delphi}

interface

uses
  SysUtils, Classes, RegExpr, fpcunit, testregistry;

type
  TTestDllGate = class(TTestCase)
  published
    procedure OnlyPlaceThatLoads;
  end;

implementation

{ windows looks for a bare name in the program folder first: system dlls come
  from LoadSystemDll, the dlls of scripts from uDllGate }
procedure TTestDllGate.OnlyPlaceThatLoads;
var
  Found: string;

  procedure Scan(const Dir: string);
  var
    F: TSearchRec;
    L: TStringList;
    R: TRegExpr;
  begin
    if FindFirst(Dir + '*', faAnyFile, F) <> 0 then
      Exit;
    L := TStringList.Create;
    R := TRegExpr.Create('(?i)LoadLibrary\w*\s*\(');
    try
      repeat
        if F.Name[1] = '.' then
          Continue;
        if F.Attr and faDirectory <> 0 then
        begin
          if F.Name <> 'lib' then
            Scan(Dir + F.Name + '\');
          Continue;
        end;
        if Pos(LowerCase(ExtractFileExt(F.Name)) + '.', '.pas.lpr.inc.') = 0 then
          Continue;
        L.LoadFromFile(Dir + F.Name);
        if R.Exec(L.Text) then
          Found := Found + F.Name + ' ';
      until FindNext(F) <> 0;
    finally
      R.Free;
      L.Free;
      SysUtils.FindClose(F);
    end;
  end;

begin
  Found := '';
  Scan(ExtractFilePath(ParamStr(0)) + '..\..\src\');
  AssertEquals('THSysDll.pas uDllGate.pas ', Found);
end;

initialization
  RegisterTest(TTestDllGate);
end.
