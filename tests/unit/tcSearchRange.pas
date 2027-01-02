(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ which hit a search finds next (uSearchRange), compared with a list of all hits }
unit tcSearchRange;

{$mode delphi}

interface

uses
  SysUtils, Classes, Math, fpcunit, testregistry, uSearchRange;

type
  TTestSearchRange = class(TTestCase)
  private
    FData: string;
    FPattern: string;
    FAny: Boolean;     // a run of the first byte of FPattern, as a+
    FCalls: Integer;
    function Find(Start, Stop: Int64; out Len: Int64): Int64;
    function Search(First, Last: Int64): TRangeSearch;
    function NextHit(Backwards, Wrap: Boolean; First, Last, From: Int64): string;
  published
    procedure Forwards;
    procedure Backwards;
    procedure Wraps;
    procedure InRange;
    procedure RunsBackwards;
    procedure NothingToSearch;
    procedure RandomData;
    procedure RandomRuns;
    procedure FarBack;
    procedure Place;
  end;

implementation

// checks that nobody reads outside
function TTestSearchRange.Find(Start, Stop: Int64; out Len: Int64): Int64;
var
  i: Int64;
begin
  Inc(FCalls);
  AssertTrue('start', Start >= 0);
  AssertTrue('stop', Stop < Length(FData));
  Len := Length(FPattern);
  for i := Start to Stop do
    if FAny then
    begin
      if FData[i + 1] = FPattern[1] then
      begin
        Len := 1;
        while (i + Len <= Stop) and (FData[i + Len + 1] = FPattern[1]) do
          Inc(Len);
        Exit(i);
      end;
    end
    else if (i + Len - 1 <= Stop) and (Copy(FData, i + 1, Len) = FPattern) then
      Exit(i);
  Result := -1;
end;

function TTestSearchRange.Search(First, Last: Int64): TRangeSearch;
begin
  Result := Default(TRangeSearch);
  Result.Find := Find;
  Result.First := First;
  Result.Last := Last;
  Result.MaxLen := Length(FPattern);
  Result.InOrder := FAny;
end;

// place+length, w: from the other end; - for none
function TTestSearchRange.NextHit(Backwards, Wrap: Boolean; First, Last, From: Int64): string;
var
  Hit, Len: Int64;
  Wrapped: Boolean;
begin
  Hit := Search(First, Last).Next(Backwards, Wrap, From, Len, Wrapped);
  if Hit < 0 then
    Exit('-');
  Result := IntToStr(Hit) + '+' + IntToStr(Len);
  if Wrapped then
    Result := Result + 'w';
end;

procedure TTestSearchRange.Forwards;
begin
  FData := 'ab..ab..ab';
  FPattern := 'ab';
  AssertEquals('0+2', NextHit(False, False, 0, 9, 0));
  AssertEquals('4+2', NextHit(False, False, 0, 9, 1));
  AssertEquals('8+2', NextHit(False, False, 0, 9, 8));
  AssertEquals('-', NextHit(False, False, 0, 9, 9));
  AssertEquals('-', NextHit(False, False, 0, 9, 10));
end;

procedure TTestSearchRange.Backwards;
begin
  FData := 'ab..ab..ab';
  FPattern := 'ab';
  AssertEquals('at the end', '8+2', NextHit(True, False, 0, 9, 10));
  AssertEquals('not half behind', '4+2', NextHit(True, False, 0, 9, 9));
  AssertEquals('4+2', NextHit(True, False, 0, 9, 8));
  AssertEquals('0+2', NextHit(True, False, 0, 9, 4));
  AssertEquals('-', NextHit(True, False, 0, 9, 1));
  AssertEquals('-', NextHit(True, False, 0, 9, 0));
end;

procedure TTestSearchRange.Wraps;
begin
  FData := 'ab..ab..ab';
  FPattern := 'ab';
  AssertEquals('0+2w', NextHit(False, True, 0, 9, 9));
  AssertEquals('8+2w', NextHit(True, True, 0, 9, 0));
  AssertEquals('not needed', '4+2', NextHit(False, True, 0, 9, 1));
  FData := '..ab..';
  AssertEquals('only this one', '2+2w', NextHit(False, True, 0, 5, 3));
  AssertEquals('only this one', '2+2w', NextHit(True, True, 0, 5, 2));
  FPattern := 'x';
  AssertEquals('-', NextHit(False, True, 0, 5, 3));
  AssertEquals('-', NextHit(True, True, 0, 5, 3));
end;

procedure TTestSearchRange.InRange;
begin
  FData := 'ab..ab..ab';
  FPattern := 'ab';
  AssertEquals('4+2', NextHit(False, False, 1, 8, 1));
  AssertEquals('half outside', '-', NextHit(False, False, 1, 8, 5));
  AssertEquals('half outside', '4+2', NextHit(True, False, 1, 8, 9));
  AssertEquals('wraps in the range', '4+2w', NextHit(False, True, 1, 8, 5));
  AssertEquals('wraps in the range', '4+2w', NextHit(True, True, 1, 8, 4));
  AssertEquals('from before the range', '4+2', NextHit(False, False, 1, 8, 0));
end;

procedure TTestSearchRange.RunsBackwards;
begin
  FAny := True;
  FData := 'aaa.aa.a';
  FPattern := 'a';
  AssertEquals('7+1', NextHit(True, False, 0, 7, 8));
  AssertEquals('4+2', NextHit(True, False, 0, 7, 7));
  AssertEquals('whole, not its last a', '0+3', NextHit(True, False, 0, 7, 4));
  AssertEquals('7+1w', NextHit(True, True, 0, 7, 0));
end;

procedure TTestSearchRange.NothingToSearch;
begin
  FData := '';
  FPattern := 'ab';
  AssertEquals('-', NextHit(False, True, 0, -1, 0));
  AssertEquals('-', NextHit(True, True, 0, -1, 0));
  FData := 'ab';
  // all was replaced by nothing
  AssertEquals('-', NextHit(False, True, 1, 0, 1));
  AssertEquals('-', NextHit(True, True, 1, 0, 1));
end;

procedure TTestSearchRange.RandomData;
var
  n, i, First, Last, From: Integer;
  Before, After, Lowest, Highest: Int64;
  Expected: string;

  function Hit(APlace: Int64; const AMark: string): string;
  begin
    Result := '-';
    if APlace >= 0 then
      Result := IntToStr(APlace) + '+' + IntToStr(Length(FPattern)) + AMark;
  end;

begin
  RandSeed := 46;
  for n := 1 to 1500 do
  begin
    SetLength(FData, 1 + Random(1200));
    // sometimes many hits, sometimes hardly one
    for i := 1 to Length(FData) do
      FData[i] := Chr(Ord('a') + Random(1 + n mod 7));
    FPattern := Copy('abaaab', 1 + Random(4), 1 + Random(3));
    First := Random(Length(FData));
    Last := First + Random(Length(FData) - First);
    From := First + Random(Last - First + 2);
    Before := -1;
    After := -1;
    Lowest := -1;
    Highest := -1;
    for i := First to Last - Length(FPattern) + 1 do
      if Copy(FData, i + 1, Length(FPattern)) = FPattern then
      begin
        if Lowest < 0 then
          Lowest := i;
        Highest := i;
        if (i >= From) and (After < 0) then
          After := i;
        if i + Length(FPattern) <= From then
          Before := i;
      end;
    AssertEquals('forwards', Hit(After, ''), NextHit(False, False, First, Last, From));
    AssertEquals('backwards', Hit(Before, ''), NextHit(True, False, First, Last, From));
    Expected := Hit(After, '');
    if After < 0 then
      Expected := Hit(Lowest, 'w');
    AssertEquals('forwards, on', Expected, NextHit(False, True, First, Last, From));
    Expected := Hit(Before, '');
    if Before < 0 then
      Expected := Hit(Highest, 'w');
    AssertEquals('backwards, on', Expected, NextHit(True, True, First, Last, From));
  end;
end;

// back and forth through all runs gives the same ones
procedure TTestSearchRange.RandomRuns;
var
  n, i: Integer;
  S: TRangeSearch;
  Hit, Len: Int64;
  There, Back: string;
begin
  RandSeed := 47;
  FAny := True;
  FPattern := 'a';
  for n := 1 to 200 do
  begin
    SetLength(FData, 1 + Random(100));
    for i := 1 to Length(FData) do
      FData[i] := Chr(Ord('a') + Random(2));
    S := Search(0, Length(FData) - 1);
    There := '';
    Back := '';
    Hit := S.Next(False, 0, Len);
    while Hit >= 0 do
    begin
      There := There + Format('%d+%d ', [Hit, Len]);
      Hit := S.Next(False, Hit + Len, Len);
    end;
    Hit := S.Next(True, Length(FData), Len);
    while Hit >= 0 do
    begin
      Back := Format('%d+%d ', [Hit, Len]) + Back;
      Hit := S.Next(True, Hit, Len);
    end;
    AssertEquals(There, Back);
  end;
end;

// neither one call per byte nor one per hit
procedure TTestSearchRange.FarBack;
begin
  FData := 'ab' + StringOfChar('.', 3000000);
  FPattern := 'ab';
  FCalls := 0;
  AssertEquals('0+2', NextHit(True, False, 0, Length(FData) - 1, Length(FData)));
  AssertTrue('calls ' + IntToStr(FCalls), FCalls < 100);
  FData := StringOfChar('a', 3000000) + '.....';
  FPattern := 'aa';
  FCalls := 0;
  AssertEquals('2999998+2', NextHit(True, False, 0, Length(FData) - 1, Length(FData)));
  AssertTrue('calls ' + IntToStr(FCalls), FCalls < 100);
end;

procedure TTestSearchRange.Place;
var
  P: TSearchPlace;
begin
  P := Default(TSearchPlace);
  AssertFalse('nothing yet', P.IsHere(nil, 0, 0));
  P.Editor := Self;
  P.SelStart := 5;
  P.SelCount := 2;
  AssertTrue('still there', P.IsHere(Self, 5, 2));
  AssertFalse('moved', P.IsHere(Self, 6, 2));
  AssertFalse('longer', P.IsHere(Self, 5, 3));
  AssertFalse('another editor', P.IsHere(@P, 5, 2));
end;

initialization
  RegisterTest(TTestSearchRange);

end.
