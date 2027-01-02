(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the wildcard byte of a search (uUtils Prepare_FindWildcard). the
  expected bytes assume the ansi code page 1252; the editor is not shown }
unit tcFindWildcard;

{$mode delphi}

interface

uses
  THAnsiText, Windows, SysUtils, Classes, Forms, fpcunit, testregistry,
  THHexEditor, THCharsets, THHexEditorEx, uUtils;

type
  TTestFindWildcard = class(TTestCase)
  published
    procedure CharacterAndHex;
    procedure Translated;
  end;

implementation

procedure TTestFindWildcard.CharacterAndHex;
var
  F: TForm;
  E: TTHHexEditorEx;

  procedure Check(const AWildcard: string; AIgnoreCase: Boolean; AExpected: Byte);
  begin
    AssertEquals(AWildcard, Integer(AExpected), Ord(Prepare_FindWildcard(E,
      AWildcard, AIgnoreCase, nil)));
  end;

begin
  F := TForm.CreateNew(nil);
  try
    E := TTHHexEditorEx.Create(F);
    E.Parent := F;
    Check('''a', False, Ord('a'));
    Check('''A', True, Ord('a'));
    Check('''A', False, Ord('A'));
    Check('''ab', False, Ord('a'));
    Check('''', False, 0);
    Check('', False, 0);
    Check('zz', False, 0);
    Check('3F', True, $3F);
    Check('41', True, $61);
    Check('41', False, $41);
    Check('1FF', False, $FF);
    if GetACP = 1252 then
    begin
      Check('''' + #$C3#$84, False, $C4);
      Check('''' + #$C3#$84, True, $E4);
      Check('''' + #$E2#$82#$AC, False, $80);
    end;
  finally
    F.Free;
  end;
end;

procedure TTestFindWildcard.Translated;
var
  F: TForm;
  E: TTHHexEditorEx;
  Expected: AnsiChar;
  Source: AnsiChar;
begin
  F := TForm.CreateNew(nil);
  try
    E := TTHHexEditorEx.Create(F);
    E.Parent := F;
    if GetACP <> 1252 then
      Exit;
    Source := #$E4;
    Expected := csDos.TextToBytes(UnicodeString(AnsiByteToWide(Source)))[1];
    AssertEquals('translation of the caller', Ord(Expected),
      Ord(Prepare_FindWildcard(E, '''' + #$C3#$A4, False, csDos)));
    // nil takes the translation of the editor, not the one given
    AssertEquals('translation of the editor', $E4,
      Ord(Prepare_FindWildcard(E, '''' + #$C3#$A4, False, nil)));
  finally
    F.Free;
  end;
end;

initialization
  RegisterTest(TTestFindWildcard);
end.
