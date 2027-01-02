(*
  Tiny Hexer - search for bytes
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  finds a byte pattern in a block of memory (boyer-moore-horspool). with a map
  every byte of the data is translated before it is compared, e.g. for a search
  that ignores the case; the caller translates the pattern himself.
*)

unit uByteSearch;

{$MODE DELPHI}

interface

type
  PByteMap = ^TByteMap;
  TByteMap = array[Char] of Char;

  // At: the byte of the data that is compared next
  TByteSearchStep = procedure(At: PChar) of object;

  TByteSearch = class(TObject)
  private
    FOnStep: TByteSearchStep;
  public
    // the offset of the first occurrence, -1 without one
    function Find(Data: PChar; Size: Int64; const Pattern: string;
      Map: PByteMap = nil): Int64;
    property OnStep: TByteSearchStep read FOnStep write FOnStep;
  end;

implementation

function TByteSearch.Find(Data: PChar; Size: Int64; const Pattern: string;
  Map: PByteMap): Int64;
var
  Same: TByteMap;
  Skip: array[Char] of Integer;
  c: Char;
  Len, i: Integer;
  Last: Int64;
begin
  Result := -1;
  Len := Length(Pattern);
  if (Data = nil) or (Len = 0) or (Len > Size) then
    Exit;
  if Map = nil then
  begin
    for c := Low(Same) to High(Same) do
      Same[c] := c;
    Map := @Same;
  end;

  // how far the pattern may move on when this byte lies below its last one
  for c := Low(Skip) to High(Skip) do
    Skip[c] := Len;
  for i := 1 to Len - 1 do
    Skip[Pattern[i]] := Len - i;

  Last := Len - 1; // the offset below the last byte of the pattern
  while Last < Size do
  begin
    if Assigned(FOnStep) then
      FOnStep(Data + Last);
    i := 0;
    while (i < Len) and (Map^[Data[Last - i]] = Pattern[Len - i]) do
      Inc(i);
    if i = Len then
      Exit(Last - Len + 1);
    Inc(Last, Skip[Map^[Data[Last]]]);
  end;
end;

end.
