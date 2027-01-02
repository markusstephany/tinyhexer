(*
  Tiny Hexer - sorted positions of the position list
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uTaggedPositions;

{$mode delphi}

interface

type
  TTaggedInt64 = record
    Value: Int64;
    Tag: Int64;
  end;

  TTaggedInt64Array = array of TTaggedInt64;

  TTaggedInt64Block = record
    Items: array of TTaggedInt64; // longer than Count while growing
    Count: Integer;
  end;

  { sorted by Value, then by Tag, without duplicates. new entries are collected
    in a small sorted block and merged from time to time, so adding many entries
    in any order does not move the whole list each time }
  TTaggedPositions = class
  private
    FEntries: TTaggedInt64Block;
    FNew: TTaggedInt64Block;
    procedure Merge;
    function GetCount: Integer;
    function GetItem(Index: Integer): TTaggedInt64;
  public
    { index of the entry, also when it was there already }
    function Add(const AValue: Int64; const ATag: Int64 = 0): Integer;
    { Index: of the entry, or where Add would put it }
    function Find(const AEntry: TTaggedInt64; out Index: Integer): Boolean;
    procedure Delete(Index: Integer);
    procedure Clear;
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TTaggedInt64 read GetItem; default;
  end;

implementation

uses
  SysUtils, RTLConsts;

function IsLess(const A, B: TTaggedInt64): Boolean; inline;
begin
  Result := (A.Value < B.Value) or ((A.Value = B.Value) and (A.Tag < B.Tag));
end;

{ AIndex: number of the first AEnd entries that are less than AEntry }
function FindEntry(const ABlock: TTaggedInt64Block; const AEntry: TTaggedInt64;
  AEnd: Integer; out AIndex: Integer): Boolean;
var
  LEnd, LMid: Integer;
begin
  AIndex := 0;
  LEnd := AEnd;
  while AIndex < LEnd do
  begin
    LMid := AIndex + (LEnd - AIndex) div 2;
    if IsLess(ABlock.Items[LMid], AEntry) then
      AIndex := LMid + 1
    else
      LEnd := LMid;
  end;
  Result := (AIndex < AEnd) and not IsLess(AEntry, ABlock.Items[AIndex]);
end;

procedure Grow(var ABlock: TTaggedInt64Block; AMore: Integer);
begin
  Inc(ABlock.Count, AMore);
  if ABlock.Count > Length(ABlock.Items) then
    SetLength(ABlock.Items, ABlock.Count + ABlock.Count div 2 + 16);
end;

procedure MoveEntries(var ABlock: TTaggedInt64Block; AFrom, ATo, ACount: Integer);
begin
  if ACount > 0 then
    Move(ABlock.Items[AFrom], ABlock.Items[ATo], ACount * SizeOf(TTaggedInt64));
end;

procedure InsertEntry(var ABlock: TTaggedInt64Block; AIndex: Integer; const AEntry: TTaggedInt64);
begin
  Grow(ABlock, 1);
  MoveEntries(ABlock, AIndex, AIndex + 1, ABlock.Count - 1 - AIndex);
  ABlock.Items[AIndex] := AEntry;
end;

function TTaggedPositions.Add(const AValue, ATag: Int64): Integer;
var
  LEntry: TTaggedInt64;
  LIndex, LNewIndex: Integer;
  LFound, LFoundNew: Boolean;
begin
  LEntry.Value := AValue;
  LEntry.Tag := ATag;
  LFound := FindEntry(FEntries, LEntry, FEntries.Count, LIndex);
  LFoundNew := FindEntry(FNew, LEntry, FNew.Count, LNewIndex);
  Result := LIndex + LNewIndex;
  if LFound or LFoundNew then
    Exit;
  if (FNew.Count = 0) and (LIndex = FEntries.Count) then
    InsertEntry(FEntries, LIndex, LEntry)
  else
  begin
    InsertEntry(FNew, LNewIndex, LEntry);
    // balances moving inside FNew against the number of merges
    if FNew.Count > 1000 + 2 * Sqrt(FEntries.Count) then
      Merge;
  end;
end;

procedure TTaggedPositions.Merge;
var
  i, LEnd, LIndex: Integer;
begin
  if FNew.Count = 0 then
    Exit;
  LEnd := FEntries.Count;
  Grow(FEntries, FNew.Count);
  // from the end: the old entries behind each new one move as a block
  for i := FNew.Count - 1 downto 0 do
  begin
    FindEntry(FEntries, FNew.Items[i], LEnd, LIndex);
    MoveEntries(FEntries, LIndex, LIndex + i + 1, LEnd - LIndex);
    FEntries.Items[LIndex + i] := FNew.Items[i];
    LEnd := LIndex;
  end;
  FNew.Count := 0;
end;

function TTaggedPositions.Find(const AEntry: TTaggedInt64; out Index: Integer): Boolean;
begin
  Merge;
  Result := FindEntry(FEntries, AEntry, FEntries.Count, Index);
end;

function TTaggedPositions.GetCount: Integer;
begin
  Result := FEntries.Count + FNew.Count;
end;

procedure CheckIndex(AIndex, ACount: Integer);
begin
  if (AIndex < 0) or (AIndex >= ACount) then
    raise ERangeError.CreateFmt(SListIndexError, [AIndex]);
end;

function TTaggedPositions.GetItem(Index: Integer): TTaggedInt64;
begin
  Merge;
  CheckIndex(Index, FEntries.Count);
  Result := FEntries.Items[Index];
end;

procedure TTaggedPositions.Delete(Index: Integer);
begin
  Merge;
  CheckIndex(Index, FEntries.Count);
  MoveEntries(FEntries, Index + 1, Index, FEntries.Count - 1 - Index);
  Dec(FEntries.Count);
end;

procedure TTaggedPositions.Clear;
begin
  FNew := Default(TTaggedInt64Block);
  FEntries := Default(TTaggedInt64Block);
end;

end.
