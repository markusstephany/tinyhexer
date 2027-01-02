(*
  Tiny Hexer - which hit a search finds next
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  forwards or backwards, in a range, and on at its other end. how to compare is
  up to the caller: the editor (dialog and scripts) or uMcpTools. without the lcl.
*)
unit uSearchRange;

{$mode delphi}

interface

type
  { the first hit that begins at Start or later and ends at Stop or before, -1 for
    none. Len: its bytes }
  TFindFirst = function(Start, Stop: Int64; out Len: Int64): Int64 of object;

  TRangeSearch = record
    Find: TFindFirst;
    First, Last: Int64;  // the range, Last is its last byte
    MaxLen: Int64;       // no hit has more bytes; not needed for InOrder
    { the hits are those that a search from First finds one after the other (regular
      expressions: a+ is all of "aaa"). else each place counts for itself }
    InOrder: Boolean;
    // the last hit that ends at Stop or before
    function FindLast(Stop: Int64; out Len: Int64): Int64;
    { forwards the first hit that begins at From or later, backwards the last one that
      ends before From. Wrapped: found only from the other end of the range on }
    function Next(Backwards, Wrap: Boolean; From: Int64; out Len: Int64; out Wrapped: Boolean): Int64; overload;
    function Next(Backwards: Boolean; From: Int64; out Len: Int64): Int64; overload;
  end;

  { where the last search or replacement has left the selection. as long as it is still
    there, the search goes on in the range of before }
  TSearchPlace = record
    Editor: Pointer;
    SelStart, SelCount: Int64;
    Hit: Int64;          // where it began, backwards the search goes on from there
    HasRange: Boolean;
    First, Last: Int64;
    function IsHere(AEditor: Pointer; ASelStart, ASelCount: Int64): Boolean;
  end;

implementation

uses
  Math;

const
  // the part searched backwards at first, and at most
  PART_MIN = 256;
  PART_MAX = 1 shl 20;

function TRangeSearch.FindLast(Stop: Int64; out Len: Int64): Int64;
var
  L: Int64;

  // the first hit that begins at A or later, but before B
  function FirstIn(A, B: Int64): Int64;
  begin
    Result := -1;
    if A < B then
      Result := Find(A, Min(Stop, B + MaxLen - 2), L);
    if Result >= B then
      Result := -1;
  end;

var
  A, B, Mid, Part, Hit: Int64;
begin
  Result := -1;
  Len := 0;
  Stop := Min(Stop, Last);
  if InOrder then
  begin
    A := First;
    while A <= Stop do
    begin
      Hit := Find(A, Last, L);
      if (Hit < 0) or (Hit + L - 1 > Stop) then
        Break;
      Result := Hit;
      Len := L;
      A := Hit + Max(L, 1);
    end;
    Exit;
  end;
  B := Stop + 1;
  Part := PART_MIN;
  while (B > First) and (Result < 0) do
  begin
    A := Max(First, B - Part);
    Result := FirstIn(A, B);
    if Result < 0 then
    begin
      B := A;
      Part := Min(Part * 2, PART_MAX);
    end;
  end;
  if Result < 0 then
    Exit;
  Len := L;
  // a later one in this part: always look into the upper half first
  while Result + 1 < B do
  begin
    Mid := (Result + 1 + B) div 2;
    Hit := FirstIn(Mid, B);
    if Hit < 0 then
    begin
      B := Mid;
      Hit := FirstIn(Result + 1, B);
      if Hit < 0 then
        Exit;
    end;
    Result := Hit;
    Len := L;
  end;
end;

function TRangeSearch.Next(Backwards, Wrap: Boolean; From: Int64; out Len: Int64;
  out Wrapped: Boolean): Int64;
begin
  Result := -1;
  Len := 0;
  Wrapped := False;
  if Backwards then
    Result := FindLast(From - 1, Len)
  else if From <= Last then
    Result := Find(Max(From, First), Last, Len);
  if (Result >= 0) or not Wrap then
    Exit;
  if Backwards then
    Result := FindLast(Last, Len)
  else if First <= Last then
    Result := Find(First, Last, Len);
  Wrapped := Result >= 0;
end;

function TRangeSearch.Next(Backwards: Boolean; From: Int64; out Len: Int64): Int64;
var
  Wrapped: Boolean;
begin
  Result := Next(Backwards, False, From, Len, Wrapped);
end;

function TSearchPlace.IsHere(AEditor: Pointer; ASelStart, ASelCount: Int64): Boolean;
begin
  Result := (AEditor <> nil) and (AEditor = Editor) and (ASelStart = SelStart) and (ASelCount = SelCount);
end;

end.
