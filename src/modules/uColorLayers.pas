(*
  Tiny Hexer - parts of the data that scripts show in colors
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uColorLayers;

{$mode delphi}

interface

uses
  Graphics;

type
  { a color of a script: an RGB value as in the GUI functions, or a name. a name
    is mixed with the color that is there, so it suits both themes }
  TLayerColor = record
    Kind: (lcNone, lcValue, lcName);
    Value: TColor; // lcName: the pure color
  end;

  TColorPart = record
    Start, Stop: Int64; // Stop: behind the last byte
    Back, Fore: TLayerColor;
    Bold: Boolean;
  end;

  // the parts of one script in one editor. they do not overlap, the last one wins
  TColorLayer = class
  private
    FParts: array of TColorPart;
    FCount: Integer;
    // the first part that ends behind Position
    function IndexOf(const Position: Int64): Integer;
    procedure Insert(Index: Integer; const Part: TColorPart);
  public
    Owner: string;
    Editor: TObject;
    procedure Add(const Part: TColorPart);
    procedure Clear;
    // False: no part is there, the colors stay
    function GetColors(const Position: Int64; var Fore, Back: TColor; var Bold: Boolean): Boolean;
    property Count: Integer read FCount;
  end;

  TColorLayers = class
  private
    FItems: array of TColorLayer;
    procedure Delete(Index: Integer);
  public
    destructor Destroy; override;
    // makes it if there is none
    function Layer(const Owner: string; Editor: TObject): TColorLayer;
    procedure RemoveOwner(const Owner: string);
    procedure RemoveEditor(Editor: TObject);
    procedure GetColors(Editor: TObject; const Position: Int64;
      var Fore, Back: TColor; var Bold: Boolean);
    function HasOwner(const Owner: string): Boolean;
  end;

const
  LAYER_COLOR_NAMES: array[0..7] of string = ('red', 'orange', 'yellow', 'green',
    'cyan', 'blue', 'purple', 'gray');

// False: no such name
function NamedLayerColor(const Name: string; out Color: TLayerColor): Boolean;
function ValueLayerColor(Value: TColor): TLayerColor;

implementation

uses
  StrUtils, THGdi;

const
  // $BBGGRR
  PURE: array[0..High(LAYER_COLOR_NAMES)] of TColor = ($3030E8, $1080F0, $20C8E8,
    $40B040, $C8B820, $E87830, $D050B0, $909090);
  BACK_PART = 0.35;
  FORE_PART = 0.55;

function NamedLayerColor(const Name: string; out Color: TLayerColor): Boolean;
var
  i: Integer;
begin
  i := AnsiIndexText(Name, LAYER_COLOR_NAMES);
  Result := i >= 0;
  Color.Kind := lcNone;
  Color.Value := 0;
  if Result then
  begin
    Color.Kind := lcName;
    Color.Value := PURE[i];
  end;
end;

function ValueLayerColor(Value: TColor): TLayerColor;
begin
  Result.Kind := lcValue;
  Result.Value := Value;
end;

function Seen(const Color: TLayerColor; There: TColor; Part: Double): TColor;
begin
  case Color.Kind of
    lcValue: Result := Color.Value;
    lcName: Result := TColor(BlendRgb(ColorToRGB(There), Color.Value, Part));
  else
    Result := There;
  end;
end;

{ TColorLayer }

function TColorLayer.IndexOf(const Position: Int64): Integer;
var
  a, b, m: Integer;
begin
  a := 0;
  b := FCount;
  while a < b do
  begin
    m := (a + b) div 2;
    if FParts[m].Stop <= Position then
      a := m + 1
    else
      b := m;
  end;
  Result := a;
end;

procedure TColorLayer.Insert(Index: Integer; const Part: TColorPart);
begin
  if FCount = Length(FParts) then
    SetLength(FParts, FCount * 2 + 16);
  if Index < FCount then
    Move(FParts[Index], FParts[Index + 1], (FCount - Index) * SizeOf(TColorPart));
  FParts[Index] := Part;
  Inc(FCount);
end;

procedure TColorLayer.Add(const Part: TColorPart);
var
  i, k: Integer;
  Rest: TColorPart;
begin
  if Part.Stop <= Part.Start then
    Exit;
  i := IndexOf(Part.Start);
  // one that begins before keeps its begin, and its end if it goes on behind
  if (i < FCount) and (FParts[i].Start < Part.Start) then
  begin
    Rest := FParts[i];
    FParts[i].Stop := Part.Start;
    Inc(i);
    if Rest.Stop > Part.Stop then
    begin
      Rest.Start := Part.Stop;
      Insert(i, Rest);
    end;
  end;
  // the covered ones go
  k := i;
  while (k < FCount) and (FParts[k].Stop <= Part.Stop) do
    Inc(k);
  if (k < FCount) and (FParts[k].Start < Part.Stop) then
    FParts[k].Start := Part.Stop;
  if k = i then
    Insert(i, Part)
  else
  begin
    FParts[i] := Part;
    if k > i + 1 then
    begin
      Move(FParts[k], FParts[i + 1], (FCount - k) * SizeOf(TColorPart));
      Dec(FCount, k - i - 1);
    end;
  end;
end;

procedure TColorLayer.Clear;
begin
  FParts := nil;
  FCount := 0;
end;

function TColorLayer.GetColors(const Position: Int64; var Fore, Back: TColor;
  var Bold: Boolean): Boolean;
var
  i: Integer;
begin
  i := IndexOf(Position);
  Result := (i < FCount) and (FParts[i].Start <= Position);
  if not Result then
    Exit;
  Back := Seen(FParts[i].Back, Back, BACK_PART);
  Fore := Seen(FParts[i].Fore, Fore, FORE_PART);
  if FParts[i].Bold then
    Bold := True;
end;

{ TColorLayers }

destructor TColorLayers.Destroy;
begin
  while FItems <> nil do
    Delete(High(FItems));
  inherited;
end;

procedure TColorLayers.Delete(Index: Integer);
begin
  FItems[Index].Free;
  System.Delete(FItems, Index, 1);
end;

function TColorLayers.Layer(const Owner: string; Editor: TObject): TColorLayer;
begin
  for Result in FItems do
    if (Result.Editor = Editor) and (Result.Owner = Owner) then
      Exit;
  Result := TColorLayer.Create;
  Result.Owner := Owner;
  Result.Editor := Editor;
  System.Insert(Result, FItems, Length(FItems));
end;

procedure TColorLayers.RemoveOwner(const Owner: string);
var
  i: Integer;
begin
  for i := High(FItems) downto 0 do
    if FItems[i].Owner = Owner then
      Delete(i);
end;

procedure TColorLayers.RemoveEditor(Editor: TObject);
var
  i: Integer;
begin
  for i := High(FItems) downto 0 do
    if FItems[i].Editor = Editor then
      Delete(i);
end;

procedure TColorLayers.GetColors(Editor: TObject; const Position: Int64;
  var Fore, Back: TColor; var Bold: Boolean);
var
  L: TColorLayer;
begin
  for L in FItems do
    if L.Editor = Editor then
      L.GetColors(Position, Fore, Back, Bold);
end;

function TColorLayers.HasOwner(const Owner: string): Boolean;
var
  L: TColorLayer;
begin
  Result := False;
  for L in FItems do
    Result := Result or ((L.Owner = Owner) and (L.Count > 0));
end;

end.
