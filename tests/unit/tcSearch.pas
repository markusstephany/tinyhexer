(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ Boyer-Moore-Horspool search and the bit array of the editor }
unit tcSearch;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry;

type
  TTestSearch = class(TTestCase)
  published
    procedure Found;
    procedure NotFound;
    procedure Edges;
    procedure CaseTable;
    procedure BitArray;
  end;

implementation

uses
  uByteSearch, THHexEditor;

function Find(const Data, Pattern: string): Int64;
var
  s: TByteSearch;
begin
  s := TByteSearch.Create;
  try
    Result := s.Find(PChar(Data), Length(Data), Pattern);
  finally
    s.Free;
  end;
end;

procedure TTestSearch.Found;
begin
  AssertEquals('middle', 6, Find('hello world hello', 'world'));
  AssertEquals('first of two', 0, Find('hello world hello', 'hello'));
  AssertEquals('binary', 2, Find(#0#1#2#0#3, #2#0#3));
end;

procedure TTestSearch.NotFound;
begin
  AssertEquals('missing', -1, Find('hello world', 'xyz'));
  AssertEquals('case', -1, Find('hello world', 'WORLD'));
  AssertEquals('longer than data', -1, Find('abc', 'abcd'));
  AssertEquals('empty pattern', -1, Find('abc', ''));
  AssertEquals('no data', -1, Find('', 'a'));
end;

procedure TTestSearch.Edges;
begin
  AssertEquals('at end', 8, Find('abcdefghij', 'ij'));
  AssertEquals('whole', 0, Find('abc', 'abc'));
  AssertEquals('single byte', 2, Find('abc', 'c'));
end;

procedure TTestSearch.CaseTable;
var
  s: TByteSearch;
  t: TByteMap;
  c: Char;
  Data, Pattern: string;
begin
  for c := Low(t) to High(t) do
    t[c] := UpCase(c);
  Data := 'Hello World';
  Pattern := 'WORLD'; // the table maps the data, the pattern is given mapped
  s := TByteSearch.Create;
  try
    AssertEquals('ignore case', 6, s.Find(PChar(Data), Length(Data), Pattern, @t));
  finally
    s.Free;
  end;
end;

procedure TTestSearch.BitArray;
var
  b: TTHBitArray;
begin
  b := TTHBitArray.Create;
  try
    b.Size := 100000;
    AssertFalse('initial', b[63]);
    b[63] := True;
    b[64] := True;
    b[99999] := True;
    AssertTrue('63', b[63]);
    AssertTrue('64', b[64]);
    AssertFalse('65', b[65]);
    AssertTrue('last', b[99999]);
    b[64] := False;
    AssertFalse('cleared', b[64]);
    AssertTrue('neighbour kept', b[63]);
  finally
    b.Free;
  end;
end;

initialization
  RegisterTest(TTestSearch);
end.
