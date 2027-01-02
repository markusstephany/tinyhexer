(*
  Tiny Hexer - what the command palette lists and finds
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  without the lcl, the window is fdlgPalette, the entries come from the main
  window.
*)
unit uPalette;

{$mode delphi}

interface

uses
  Classes, Types;

const
  PALETTE_RECENT_SHOWN = 10;
  PALETTE_RECENT_KEPT = 20;

type
  TPaletteKind = (pkCommand, pkPage, pkFile);

  TPaletteItem = record
    Kind: TPaletteKind;
    Name: string;
    Path: string;          // of the menu, or the folder of a file
    Command: string;       // for scripts, without CMD.
    Key: string;           // to remember it, '' not
    ShortCut: TShortCut;
    CanChange: Boolean;    // the shortcut, on the page of the settings
    Enabled, Checked: Boolean;
    Target: Pointer;       // for the main window
  end;
  TPaletteItems = array of TPaletteItem;

{ how well all words of Search fit, in any order; -1: not all of them are there.
  the beginning of a word counts more than its middle, the name more than the rest }
function PaletteScore(const Search: string; const Item: TPaletteItem): Integer;

{ the rows of the list, as indexes of Items: what can be done now, the open files,
  what cannot. RecentRows: without words the first rows are those used last }
function PaletteRows(const Items: TPaletteItems; const Search: string;
  Recent: TStrings; out RecentRows: Integer): TIntegerDynArray;

// Key was used now
procedure PaletteRemember(Recent: TStrings; const Key: string);

implementation

uses
  SysUtils, LazUTF8;

function IsLetter(C: Char): Boolean;
begin
  Result := C in ['0'..'9', 'A'..'Z', 'a'..'z', #$80..#$FF];
end;

type
  TPlace = (plNone, plInside, plWord, plFirst);

// the best place of Part; both in lower case
function PlaceOf(const Part, Text: string): TPlace;
var
  P: Integer;
begin
  Result := plNone;
  P := Pos(Part, Text);
  if P = 1 then
    Exit(plFirst);
  while P > 0 do
  begin
    // a part that begins with a sign (".ths") has no beginning of a word
    if not IsLetter(Text[P - 1]) then
      Exit(plWord);
    Result := plInside;
    P := Pos(Part, Text, P + 1);
  end;
end;

// FileSaveAs: File Save As
function CommandWords(const Command: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(Command) do
  begin
    if (i > 1) and (Command[i] in ['A'..'Z']) and not (Command[i - 1] in ['A'..'Z']) then
      Result := Result + ' ';
    Result := Result + Command[i];
  end;
end;

function PaletteScore(const Search: string; const Item: TPaletteItem): Integer;
const
  IN_NAME: array[TPlace] of Integer = (-1, 1, 3, 4);
  IN_REST: array[TPlace] of Integer = (-1, 0, 2, 2);
var
  Part, Name, Path, Command, Words: string;
  Best: Integer;

  procedure Take(Value: Integer);
  begin
    if Value > Best then
      Best := Value;
  end;

begin
  Result := 0;
  Name := UTF8LowerCase(Item.Name);
  Path := UTF8LowerCase(Item.Path);
  Command := LowerCase(Item.Command);
  Words := LowerCase(CommandWords(Item.Command));
  for Part in UTF8LowerCase(Search).Split([' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    Best := -1;
    Take(IN_NAME[PlaceOf(Part, Name)]);
    Take(IN_REST[PlaceOf(Part, Path)]);
    Take(IN_REST[PlaceOf(Part, Command)]);
    Take(IN_REST[PlaceOf(Part, Words)]);
    if Best < 0 then
      Exit(-1);
    Inc(Result, Best);
  end;
end;

function PaletteRows(const Items: TPaletteItems; const Search: string;
  Recent: TStrings; out RecentRows: Integer): TIntegerDynArray;
var
  Score: TIntegerDynArray;
  Count: Integer;
  Rows: TIntegerDynArray;

  function GroupOf(const Item: TPaletteItem): Integer;
  begin
    if not Item.Enabled then
      Result := 2
    else if Item.Kind = pkFile then
      Result := 1
    else
      Result := 0;
  end;

  procedure Add(Index: Integer);
  begin
    Rows[Count] := Index;
    Inc(Count);
    Score[Index] := -1;
  end;

var
  i, k, Group, Best: Integer;
begin
  RecentRows := 0;
  Count := 0;
  SetLength(Score, Length(Items));
  SetLength(Rows, Length(Items));
  for i := 0 to High(Items) do
    Score[i] := PaletteScore(Search, Items[i]);
  if (Trim(Search) = '') and (Recent <> nil) then
  begin
    for k := 0 to Recent.Count - 1 do
      for i := 0 to High(Items) do
        if (Count < PALETTE_RECENT_SHOWN) and Items[i].Enabled and (Score[i] >= 0) and
          (Items[i].Key <> '') and (Items[i].Key = Recent[k]) then
        begin
          Add(i);
          Break;
        end;
    RecentRows := Count;
  end;
  for Group := 0 to 2 do
  begin
    Best := -1;
    for i := 0 to High(Items) do
      if (GroupOf(Items[i]) = Group) and (Score[i] > Best) then
        Best := Score[i];
    // the same score: in the order of the menus
    for k := Best downto 0 do
      for i := 0 to High(Items) do
        if (Score[i] = k) and (GroupOf(Items[i]) = Group) then
          Add(i);
  end;
  SetLength(Rows, Count);
  Result := Rows;
end;

procedure PaletteRemember(Recent: TStrings; const Key: string);
var
  i: Integer;
begin
  if Key = '' then
    Exit;
  for i := Recent.Count - 1 downto 0 do
    if Recent[i] = Key then
      Recent.Delete(i);
  Recent.Insert(0, Key);
  while Recent.Count > PALETTE_RECENT_KEPT do
    Recent.Delete(Recent.Count - 1);
end;

end.
