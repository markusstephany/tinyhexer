(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the html entities and code points as utf-8 (THHtmlText) }
unit tcHtmlText;

{$mode delphi}

interface

uses
  SysUtils, LazUTF8, fpcunit, testregistry, THHtmlText;

type
  TTestHtmlText = class(TTestCase)
  published
    procedure Entities;
    procedure CodePoints;
    procedure BadCodePoints;
  end;

implementation

procedure TTestHtmlText.Entities;
begin
  AssertEquals('first', 34, HtmlEntityCode('quot'));
  AssertEquals('last', 9830, HtmlEntityCode('diams'));
  AssertEquals('nbsp', 160, HtmlEntityCode('nbsp'));
  AssertEquals('yuml', 255, HtmlEntityCode('yuml'));
  AssertEquals('Yuml', 376, HtmlEntityCode('Yuml'));
  AssertEquals('sigmaf', 962, HtmlEntityCode('sigmaf'));
  AssertEquals('euro', 8364, HtmlEntityCode('euro'));
  AssertEquals('prime', 8242, HtmlEntityCode('prime'));
  AssertEquals('Prime', 8243, HtmlEntityCode('Prime'));
  AssertEquals('case', -1, HtmlEntityCode('NBSP'));
  AssertEquals('unknown', -1, HtmlEntityCode('nosuch'));
  AssertEquals('empty', -1, HtmlEntityCode(''));
end;

// the borders of each length, against the lcl
procedure TTestHtmlText.CodePoints;
const
  C: array[0..10] of Cardinal = (1, $7F, $80, $7FF, $800, $20AC, $D7FF, $E000,
    $FFFF, $10000, $10FFFF);
var
  I: Integer;
begin
  for I := Low(C) to High(C) do
    AssertEquals(IntToHex(C[I], 6), UnicodeToUTF8(C[I]), HtmlCodePointToUTF8(C[I]));
end;

procedure TTestHtmlText.BadCodePoints;
begin
  AssertEquals('negative', '?', HtmlCodePointToUTF8(-1));
  AssertEquals('first surrogate', '?', HtmlCodePointToUTF8($D800));
  AssertEquals('last surrogate', '?', HtmlCodePointToUTF8($DFFF));
  AssertEquals('too large', '?', HtmlCodePointToUTF8($110000));
  AssertEquals('64 bits', '?', HtmlCodePointToUTF8(Int64($100000041)));
end;

initialization
  RegisterTest(TTestHtmlText);
end.
