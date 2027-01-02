(*
  Tiny Hexer - search for regular expressions
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uRegExpSearch;

{$mode delphi}

interface

uses
  SysUtils, Generics.Collections, THCharsets;

type
  ERegExpError = class(Exception);

  { replaces the characters of the pattern (ansi code page) by the bytes that
    stand for them in the data }
  TRegExpTranslateEvent = procedure(var AChars: TSysCharSet) of object;

  TRegExpOption = (
    roIgnoreCase,
    { both cases of the characters below U+0100, in [...] only: the pattern of a search in
      utf-16 (Utf16RegExp) }
    roFoldSets,
    { pattern and data are utf-8: a letter, '.' and [...] stand for a character, \xNN for a
      byte }
    roUtf8);
  TRegExpOptions = set of TRegExpOption;

  { set of pattern elements, one bit for each }
  TRegExpBits = array of Cardinal;

  { what may follow what: the pattern as automaton without empty steps. each
    element is a set of bytes and matches one byte }
  TRegExpGraph = record
    First, Last: TRegExpBits;
    Follow: array of TRegExpBits;
  end;

  { runs a graph over the data. the states are sets of elements that may match
    the next byte, one set for each start position that is still in the race,
    the earliest one first. they are built when they are needed for the first
    time and kept for the next search }
  TRegExpScanner = class
  private
    FGraph: TRegExpGraph;
    FAnchored, FShortest: Boolean;
    FWords: Integer;
    FClassOf: array[Byte] of Byte;
    FClassCount: Integer;
    FClassElements: array of TRegExpBits;
    FStates: TDictionary<RawByteString, Integer>;
    FKeys: array of RawByteString;
    FNext: array of Integer;
    procedure Clear;
    function StateOf(const AKey: RawByteString): Integer;
    function BuildNext(AState, AClass: Integer): Integer;
    function StartKey: RawByteString;
  public
    constructor Create(const AGraph: TRegExpGraph; const ASets: array of TSysCharSet;
      AAnchored, AShortest: Boolean);
    destructor Destroy; override;
    { AStep 1: forward, -1: backward. result: number of bytes up to the end of
      the match, 0 without a match }
    function Run(AData: PByte; ACount: PtrInt; AStep: Integer): PtrInt;
  end;

  { search for a regular expression in binary data: the earliest match, there the
    longest one (the shortest one with ? at the start of the pattern). the time
    depends only on the size of the data, not on the pattern }
  TByteRegExp = class
  private type
    TPart = record
      CanBeEmpty: Boolean;
      First, Last: TRegExpBits;
    end;
    { one character of the pattern, or a class like \d }
    TItem = record
      IsClass, IsByte: Boolean;
      Chars: TSysCharSet;
      Code: Cardinal;
    end;
    TCodeRange = record
      Low, High: Cardinal;
    end;
    { characters by their code; AsBytes: bytes of the data }
    TCodeSet = record
      Ranges: array of TCodeRange;
      AsBytes: Boolean;
    end;
  private
    FPattern: string;
    FPos, FEnd: Integer;
    FOptions: TRegExpOptions;
    FAnchored, FAtEnd: Boolean;
    FDataStart, FDataEnd: Boolean;
    FOnTranslate: TRegExpTranslateEvent;
    FGraph: TRegExpGraph;
    FSets: array of TSysCharSet;
    FForward, FBackward: TRegExpScanner;
    procedure ReadPrefix(out AShortest: Boolean);
    procedure Connect(const AFrom, ATo: TRegExpBits);
    function EmptyPart: TPart;
    function ReadBranches(ADepth: Integer): TPart;
    function ReadSequence(ADepth: Integer): TPart;
    function ReadElement(ADepth: Integer): TPart;
    function ReadSet: TPart;
    function ReadItem: TItem;
    function DataBytes(const AChars: TSysCharSet): TSysCharSet;
    function AddElement(const ABytes: TSysCharSet): TPart;
    function AddItem(const AItem: TItem): TPart;
    function AddSet(ASet: TCodeSet; ANegated, AFold: Boolean): TPart;
    function AddUtf8(const ASet: TCodeSet; ANegated: Boolean): TPart;
    function AddUtf8Range(ALow, AHigh: Cardinal; AMore: Integer; AMark: Byte): TPart;
    procedure CompleteGraph;
    function ReversedGraph: TRegExpGraph;
  public
    { without AOnTranslate the data is searched for the characters themselves and
      roIgnoreCase works for a-z (with roUtf8 for all letters); else the event has
      to care for the case }
    constructor Create(const APattern: string; AOptions: TRegExpOptions;
      AOnTranslate: TRegExpTranslateEvent = nil);
    destructor Destroy; override;
    { AStart counts from 0; empty matches are ignored }
    function Find(AData: Pointer; ASize: PtrInt; out AStart, ALength: PtrInt): Boolean;
    { AData begins with the start of the data (default), else ^ finds nothing }
    property DataStart: Boolean read FDataStart write FDataStart;
    { AData goes up to the end of the data (default), else $ finds nothing }
    property DataEnd: Boolean read FDataEnd write FDataEnd;
  end;

// $ at the end, not escaped
function HasEndMark(const APattern: string): Boolean;

resourcestring
  SRegExpEmpty = 'The regular expression is empty';
  SRegExpBackslash = 'Regular expression: nothing follows the last backslash';
  SRegExpRepeat = 'Regular expression: nothing to repeat before "%s"';
  SRegExpOpenGroup = 'Regular expression: a closing parenthesis is missing';
  SRegExpCloseGroup = 'Regular expression: closing parenthesis without an opening one';
  SRegExpOpenSet = 'Regular expression: the closing bracket of a set is missing';
  SRegExpEmptySet = 'Regular expression: empty set';
  SRegExpRange = 'Regular expression: a range in a set is in the wrong order';
  SRegExpTooLong = 'The regular expression is too long';
  SRegExpHexByte = 'Regular expression: two hexadecimal digits must follow \x';
  SRegExpMixedSet = 'Regular expression: characters beyond ASCII and bytes from \x80 on cannot be in the same [...]';

implementation

const
  ALL_BYTES = [#0..#255];
  LETTERS = ['A'..'Z', 'a'..'z'];
  DIGITS = ['0'..'9'];
  HEX_DIGITS = ['0'..'9', 'A'..'F', 'a'..'f'];
  MAX_ELEMENTS = 8192;
  MAX_DEPTH = 1000;
  MAX_STATES = 8192;

  // key of a state: a flag word, then the element sets
  KEY_MATCH = 1; // the last byte completed a match
  KEY_FOUND = 2; // there was a match, no later start is of interest

  // FNext contains (state * 2) for ordinary states
  NEXT_SPECIAL = 1; // to be looked at: a match, or nothing can follow
  NEXT_UNKNOWN = -1;

type
  PWords = ^TWords;
  TWords = array[0..MaxInt div 8] of Cardinal;

{ sets of elements }

// the sets grow with the pattern
procedure AddBits(var ATarget: TRegExpBits; const ASource: TRegExpBits);
var
  i: Integer;
begin
  if Length(ATarget) < Length(ASource) then
    SetLength(ATarget, Length(ASource));
  for i := 0 to High(ASource) do
    ATarget[i] := ATarget[i] or ASource[i];
end;

procedure SetBit(var ATarget: TRegExpBits; AIndex: Integer);
begin
  if Length(ATarget) <= AIndex shr 5 then
    SetLength(ATarget, AIndex shr 5 + 1);
  ATarget[AIndex shr 5] := ATarget[AIndex shr 5] or (Cardinal(1) shl (AIndex and 31));
end;

function HasBit(const ABits: TRegExpBits; AIndex: Integer): Boolean;
begin
  Result := (AIndex shr 5 < Length(ABits)) and
    (ABits[AIndex shr 5] and (Cardinal(1) shl (AIndex and 31)) <> 0);
end;

function HasEndMark(const APattern: string): Boolean;
var
  LBackslashes: Integer;
begin
  Result := (APattern <> '') and (APattern[Length(APattern)] = '$');
  if not Result then
    Exit;
  LBackslashes := 0;
  while (Length(APattern) - LBackslashes > 1) and
    (APattern[Length(APattern) - LBackslashes - 1] = '\') do
    Inc(LBackslashes);
  Result := not Odd(LBackslashes);
end;

{ TRegExpScanner }

constructor TRegExpScanner.Create(const AGraph: TRegExpGraph;
  const ASets: array of TSysCharSet; AAnchored, AShortest: Boolean);
var
  i, b, LOld: Integer;
  LSplit: array[Byte, Boolean] of Integer;
begin
  inherited Create;
  FGraph := AGraph;
  FAnchored := AAnchored;
  FShortest := AShortest;
  FWords := Length(AGraph.First);
  FStates := TDictionary<RawByteString, Integer>.Create;
  // bytes that no element tells apart share a class
  FClassCount := 1;
  for i := 0 to High(ASets) do
  begin
    FillChar(LSplit, SizeOf(LSplit), $FF);
    FClassCount := 0;
    for b := 0 to 255 do
    begin
      LOld := FClassOf[b];
      if LSplit[LOld, Chr(b) in ASets[i]] < 0 then
      begin
        LSplit[LOld, Chr(b) in ASets[i]] := FClassCount;
        Inc(FClassCount);
      end;
      FClassOf[b] := LSplit[LOld, Chr(b) in ASets[i]];
    end;
  end;
  SetLength(FClassElements, FClassCount);
  for b := 0 to 255 do
    if FClassElements[FClassOf[b]] = nil then
    begin
      SetLength(FClassElements[FClassOf[b]], FWords);
      for i := 0 to High(ASets) do
        if Chr(b) in ASets[i] then
          SetBit(FClassElements[FClassOf[b]], i);
    end;
end;

destructor TRegExpScanner.Destroy;
begin
  FStates.Free;
  inherited Destroy;
end;

procedure TRegExpScanner.Clear;
begin
  FStates.Clear;
  FKeys := nil;
  FNext := nil;
end;

function TRegExpScanner.StartKey: RawByteString;
begin
  SetLength(Result, (1 + FWords) * SizeOf(Cardinal));
  PCardinal(Result)^ := 0;
  Move(FGraph.First[0], PWords(Result)^[1], FWords * SizeOf(Cardinal));
end;

function TRegExpScanner.StateOf(const AKey: RawByteString): Integer;
var
  i: Integer;
begin
  if FStates.TryGetValue(AKey, Result) then
    Exit;
  Result := FStates.Count;
  FStates.Add(AKey, Result);
  if Result >= Length(FKeys) then
  begin
    SetLength(FKeys, Result * 2 + 16);
    SetLength(FNext, Length(FKeys) * FClassCount);
  end;
  FKeys[Result] := AKey;
  for i := Result * FClassCount to (Result + 1) * FClassCount - 1 do
    FNext[i] := NEXT_UNKNOWN;
end;

{ the entry for FNext }
function TRegExpScanner.BuildNext(AState, AClass: Integer): Integer;
var
  LKey, LNewKey: RawByteString;
  LSet, LNewSet: PWords;
  LTaken: TRegExpBits;
  LSets, LNewSets, LDone, i, w, LElement: Integer;
  LBits, LFlags: Cardinal;
  LMatch: Boolean;

  // elements that an earlier start has already would only repeat its way
  procedure KeepNewSet;
  var
    k: Integer;
    LAny: Cardinal;
  begin
    LAny := 0;
    for k := 0 to FWords - 1 do
    begin
      LNewSet^[k] := LNewSet^[k] and not LTaken[k];
      LTaken[k] := LTaken[k] or LNewSet^[k];
      LAny := LAny or LNewSet^[k];
    end;
    if LAny <> 0 then
    begin
      Inc(LNewSets);
      Inc(PCardinal(LNewSet), FWords);
    end;
  end;

begin
  LKey := FKeys[AState];
  LSets := (Length(LKey) div SizeOf(Cardinal) - 1) div FWords;
  SetLength(LNewKey, (1 + (LSets + 1) * FWords) * SizeOf(Cardinal));
  LSet := @PWords(LKey)^[1];
  LNewSet := @PWords(LNewKey)^[1];
  LNewSets := 0;
  LTaken := nil;
  SetLength(LTaken, FWords);
  LFlags := PCardinal(LKey)^ and KEY_FOUND;
  LMatch := False;
  LDone := 0;
  while (LDone < LSets) and not LMatch do
  begin
    FillChar(LNewSet^, FWords * SizeOf(Cardinal), 0);
    for w := 0 to FWords - 1 do
    begin
      LBits := LSet^[w] and FClassElements[AClass][w];
      while LBits <> 0 do
      begin
        LElement := w * 32 + Integer(BsfDWord(LBits));
        LBits := LBits and (LBits - 1);
        if HasBit(FGraph.Last, LElement) then
          LMatch := True;
        for i := 0 to FWords - 1 do
          LNewSet^[i] := LNewSet^[i] or FGraph.Follow[LElement][i];
      end;
    end;
    // a match ends the race for all later starts, and for this one if the
    // shortest match is wanted
    if not (LMatch and FShortest) then
      KeepNewSet;
    Inc(PCardinal(LSet), FWords);
    Inc(LDone);
  end;
  if LMatch then
    LFlags := KEY_MATCH or KEY_FOUND;
  if (LFlags = 0) and not FAnchored then
  begin
    // the next byte may be a start, too
    Move(FGraph.First[0], LNewSet^, FWords * SizeOf(Cardinal));
    KeepNewSet;
  end;
  PCardinal(LNewKey)^ := LFlags;
  SetLength(LNewKey, (1 + LNewSets * FWords) * SizeOf(Cardinal));

  if (FStates.Count >= MAX_STATES) and not FStates.ContainsKey(LNewKey) then
  begin
    // start again with an empty table; AState is gone
    Clear;
    AState := -1;
  end;
  Result := StateOf(LNewKey) * 2;
  if LMatch or (LNewSets = 0) then
    Result := Result or NEXT_SPECIAL;
  if AState >= 0 then
    FNext[AState * FClassCount + AClass] := Result;
end;

function TRegExpScanner.Run(AData: PByte; ACount: PtrInt; AStep: Integer): PtrInt;
var
  LDone: PtrInt;
  LRow, LEntry, LClasses: Integer;
  LNext: PInteger;
  LKey: PWords;
begin
  Result := 0;
  LClasses := FClassCount;
  LRow := StateOf(StartKey) * LClasses;
  LNext := @FNext[0];
  LDone := 0;
  while LDone < ACount do
  begin
    LEntry := LNext[LRow + FClassOf[AData^]];
    if LEntry = NEXT_UNKNOWN then
    begin
      LEntry := BuildNext(LRow div LClasses, FClassOf[AData^]);
      LNext := @FNext[0];
    end;
    Inc(AData, AStep);
    Inc(LDone);
    LRow := (LEntry shr 1) * LClasses;
    if LEntry and NEXT_SPECIAL <> 0 then
    begin
      LKey := PWords(FKeys[LEntry shr 1]);
      if LKey^[0] and KEY_MATCH <> 0 then
        Result := LDone;
      if Length(FKeys[LEntry shr 1]) = SizeOf(Cardinal) then
        Exit; // nothing can follow
    end;
  end;
end;

{ TByteRegExp }

constructor TByteRegExp.Create(const APattern: string; AOptions: TRegExpOptions;
  AOnTranslate: TRegExpTranslateEvent);
var
  LShortest: Boolean;
  LAll: TPart;
begin
  inherited Create;
  FPattern := APattern;
  FOptions := AOptions;
  FOnTranslate := AOnTranslate;
  FDataStart := True;
  FDataEnd := True;
  ReadPrefix(LShortest);
  LAll := ReadBranches(0);
  if FPos <= FEnd then
    raise ERegExpError.Create(SRegExpCloseGroup);
  FGraph.First := LAll.First;
  FGraph.Last := LAll.Last;
  CompleteGraph;
  FForward := TRegExpScanner.Create(FGraph, FSets, FAnchored, LShortest);
  FBackward := TRegExpScanner.Create(ReversedGraph, FSets, True, False);
end;

destructor TByteRegExp.Destroy;
begin
  FForward.Free;
  FBackward.Free;
  inherited Destroy;
end;

{ sets the limits FPos..FEnd without the characters for the whole pattern }
procedure TByteRegExp.ReadPrefix(out AShortest: Boolean);
begin
  FPos := 1;
  FEnd := Length(FPattern);
  AShortest := False;
  // ? and ^ in any order, each of them once
  while (FPos <= FEnd) and (((FPattern[FPos] = '?') and not AShortest) or
    ((FPattern[FPos] = '^') and not FAnchored)) do
  begin
    if FPattern[FPos] = '?' then
      AShortest := True
    else
      FAnchored := True;
    Inc(FPos);
  end;
  FAtEnd := (FPos <= FEnd) and HasEndMark(FPattern);
  if FAtEnd then
    Dec(FEnd);
  if FPos > FEnd then
    raise ERegExpError.Create(SRegExpEmpty);
end;

function TByteRegExp.EmptyPart: TPart;
begin
  Result.CanBeEmpty := True;
  Result.First := nil;
  Result.Last := nil;
end;

procedure TByteRegExp.Connect(const AFrom, ATo: TRegExpBits);
var
  i: Integer;
begin
  for i := 0 to High(FSets) do
    if HasBit(AFrom, i) then
      AddBits(FGraph.Follow[i], ATo);
end;

function TByteRegExp.ReadBranches(ADepth: Integer): TPart;
var
  LBranch: TPart;
begin
  if ADepth > MAX_DEPTH then
    raise ERegExpError.Create(SRegExpTooLong);
  Result := ReadSequence(ADepth);
  while (FPos <= FEnd) and (FPattern[FPos] = '|') do
  begin
    Inc(FPos);
    LBranch := ReadSequence(ADepth);
    Result.CanBeEmpty := Result.CanBeEmpty or LBranch.CanBeEmpty;
    AddBits(Result.First, LBranch.First);
    AddBits(Result.Last, LBranch.Last);
  end;
end;

function TByteRegExp.ReadSequence(ADepth: Integer): TPart;
var
  LNext: TPart;
begin
  Result := EmptyPart;
  while (FPos <= FEnd) and not (FPattern[FPos] in ['|', ')']) do
  begin
    LNext := ReadElement(ADepth);
    Connect(Result.Last, LNext.First);
    if Result.CanBeEmpty then
      AddBits(Result.First, LNext.First);
    if LNext.CanBeEmpty then
      AddBits(Result.Last, LNext.Last)
    else
      Result.Last := LNext.Last;
    Result.CanBeEmpty := Result.CanBeEmpty and LNext.CanBeEmpty;
  end;
end;

{ a character, set or group with the modifiers behind it }
function TByteRegExp.ReadElement(ADepth: Integer): TPart;
var
  LAll: TCodeSet;
begin
  case FPattern[FPos] of
    '*', '+', '?':
      raise ERegExpError.CreateFmt(SRegExpRepeat, [FPattern[FPos]]);
    '(':
      begin
        Inc(FPos);
        Result := ReadBranches(ADepth + 1);
        if FPos > FEnd then
          raise ERegExpError.Create(SRegExpOpenGroup);
        Inc(FPos);
      end;
    '[':
      Result := ReadSet;
    '.':
      begin
        // all but nothing
        LAll.Ranges := nil;
        LAll.AsBytes := not (roUtf8 in FOptions);
        Result := AddSet(LAll, True, False);
        Inc(FPos);
      end;
  else
    Result := AddItem(ReadItem);
  end;
  while (FPos <= FEnd) and (FPattern[FPos] in ['*', '+', '?']) do
  begin
    if FPattern[FPos] <> '?' then
      Connect(Result.Last, Result.First);
    if FPattern[FPos] <> '+' then
      Result.CanBeEmpty := True;
    Inc(FPos);
  end;
end;

function TByteRegExp.ReadItem: TItem;
var
  LLength, LDigits, LError: Integer;
begin
  Result.IsClass := False;
  Result.IsByte := not (roUtf8 in FOptions);
  Result.Chars := [];
  Result.Code := 0;
  if FPattern[FPos] = '\' then
  begin
    if FPos >= FEnd then
      raise ERegExpError.Create(SRegExpBackslash);
    Inc(FPos);
    case FPattern[FPos] of
      'a': Result.Chars := LETTERS;
      'd': Result.Chars := DIGITS;
      'w': Result.Chars := LETTERS + DIGITS;
      'n': Result.Chars := [#10, #13];
      'b': Result.Chars := [' ', #9];
      't':
        begin
          Inc(FPos);
          Result.Code := 9;
          Exit;
        end;
      'x':
        if roUtf8 in FOptions then
        begin
          // val also takes a sign or a prefix
          LError := 1;
          if (FPos + 2 <= FEnd) and (FPattern[FPos + 1] in HEX_DIGITS) and
            (FPattern[FPos + 2] in HEX_DIGITS) then
            Val('$' + Copy(FPattern, FPos + 1, 2), LDigits, LError);
          if LError <> 0 then
            raise ERegExpError.Create(SRegExpHexByte);
          Inc(FPos, 3);
          Result.IsByte := True;
          Result.Code := LDigits;
          Exit;
        end;
    end;
    if Result.Chars <> [] then
    begin
      Result.IsClass := True;
      Inc(FPos);
      Exit;
    end;
  end;
  LLength := 0;
  if roUtf8 in FOptions then
    LLength := Utf8CharAt(@FPattern[FPos], FEnd - FPos + 1, Result.Code);
  if LLength = 0 then
  begin
    LLength := 1;
    Result.IsByte := True;
    Result.Code := Ord(FPattern[FPos]);
  end;
  Inc(FPos, LLength);
end;

procedure AddRange(var ASet: TByteRegExp.TCodeSet; ALow, AHigh: Cardinal);
begin
  SetLength(ASet.Ranges, Length(ASet.Ranges) + 1);
  ASet.Ranges[High(ASet.Ranges)].Low := ALow;
  ASet.Ranges[High(ASet.Ranges)].High := AHigh;
end;

procedure AddChars(var ASet: TByteRegExp.TCodeSet; const AChars: TSysCharSet);
var
  c: Char;
begin
  for c in AChars do
    AddRange(ASet, Ord(c), Ord(c));
end;

function TByteRegExp.AddItem(const AItem: TItem): TPart;
var
  LSet: TCodeSet;
begin
  LSet.Ranges := nil;
  LSet.AsBytes := AItem.IsByte;
  if AItem.IsClass then
    AddChars(LSet, AItem.Chars)
  else
    AddRange(LSet, AItem.Code, AItem.Code);
  Result := AddSet(LSet, False, False);
end;

function TByteRegExp.ReadSet: TPart;
var
  LSet: TCodeSet;
  LNegated, LHighBytes, LHighCodes: Boolean;

  function NextItem: TItem;
  begin
    Result := ReadItem;
    if Result.Code >= $80 then
      if Result.IsByte then
        LHighBytes := True
      else
        LHighCodes := True;
  end;

  procedure AddLimit(const AItem: TItem);
  begin
    if AItem.IsClass then
      AddChars(LSet, AItem.Chars)
    else
      AddRange(LSet, AItem.Code, AItem.Code);
  end;

var
  LItem, LLimit: TItem;
begin
  Inc(FPos);
  LNegated := (FPos <= FEnd) and (FPattern[FPos] = '^');
  if LNegated then
    Inc(FPos);
  LHighBytes := False;
  LHighCodes := False;
  LSet.Ranges := nil;
  while (FPos <= FEnd) and (FPattern[FPos] <> ']') do
  begin
    LItem := NextItem;
    // a hyphen is a range between two characters, else it stands for itself
    if not LItem.IsClass and (FPos < FEnd) and (FPattern[FPos] = '-') and
      (FPattern[FPos + 1] <> ']') then
    begin
      Inc(FPos);
      LLimit := NextItem;
      if not LLimit.IsClass then
      begin
        if LItem.Code > LLimit.Code then
          raise ERegExpError.Create(SRegExpRange);
        AddRange(LSet, LItem.Code, LLimit.Code);
        Continue;
      end;
      AddRange(LSet, Ord('-'), Ord('-'));
      AddLimit(LLimit);
    end;
    AddLimit(LItem);
  end;
  if FPos > FEnd then
    raise ERegExpError.Create(SRegExpOpenSet);
  if LSet.Ranges = nil then
    raise ERegExpError.Create(SRegExpEmptySet);
  Inc(FPos);
  if LHighBytes and LHighCodes then
    raise ERegExpError.Create(SRegExpMixedSet);
  LSet.AsBytes := LHighBytes or not (roUtf8 in FOptions);
  Result := AddSet(LSet, LNegated, roFoldSets in FOptions);
end;

{ AFold: both cases of the characters below U+0100 }
function TByteRegExp.AddSet(ASet: TCodeSet; ANegated, AFold: Boolean): TPart;
var
  LBytes: TSysCharSet;
  i: Integer;
  b: Byte;
begin
  if not ASet.AsBytes then
    Exit(AddUtf8(ASet, ANegated));
  LBytes := [];
  for i := 0 to High(ASet.Ranges) do
    LBytes := LBytes + [Chr(ASet.Ranges[i].Low)..Chr(ASet.Ranges[i].High)];
  // in utf-8 these are bytes, not letters
  if not (roUtf8 in FOptions) then
    LBytes := DataBytes(LBytes);
  if AFold then
    for b := $41 to $DE do
      if (b in [$41..$5A, $C0..$DE] - [$D7]) and
        ((Chr(b) in LBytes) or (Chr(b + 32) in LBytes)) then
        LBytes := LBytes + [Chr(b), Chr(b + 32)];
  if ANegated then
    LBytes := ALL_BYTES - LBytes;
  Result := AddElement(LBytes);
end;

{ the characters one by one: windows knows only for single ones the other case }
function TByteRegExp.AddUtf8(const ASet: TCodeSet; ANegated: Boolean): TPart;
const
  // the last code with so many bytes behind the first one, and the mark of the first one
  LAST_CODE: array[0..3] of Cardinal = ($7F, $7FF, $FFFF, MAX_CODE);
  MARK: array[0..3] of Byte = (0, $C0, $E0, $F0);
var
  LWanted, LLower: array of Boolean;
  LCode, LFrom: Cardinal;
  LPart: TPart;
  i, LMore: Integer;
begin
  LWanted := nil;
  SetLength(LWanted, MAX_CODE + 1);
  for i := 0 to High(ASet.Ranges) do
    FillChar(LWanted[ASet.Ranges[i].Low], ASet.Ranges[i].High - ASet.Ranges[i].Low + 1, True);
  if roIgnoreCase in FOptions then
  begin
    LLower := nil;
    SetLength(LLower, High(Word) + 1);
    for LCode := 0 to High(Word) do
      if LWanted[LCode] then
        LLower[LowerCode(LCode)] := True;
    for LCode := 0 to High(Word) do
      if LLower[LowerCode(LCode)] then
        LWanted[LCode] := True;
  end;
  // the surrogates of utf-16 are no characters
  FillChar(LWanted[$D800], $800, ANegated);
  Result := EmptyPart;
  Result.CanBeEmpty := False;
  LCode := 0;
  for LMore := 0 to 3 do
    while LCode <= LAST_CODE[LMore] do
    begin
      LFrom := LCode;
      while (LCode <= LAST_CODE[LMore]) and (LWanted[LCode] <> ANegated) do
        Inc(LCode);
      if LCode > LFrom then
      begin
        LPart := AddUtf8Range(LFrom, LCode - 1, LMore, MARK[LMore]);
        AddBits(Result.First, LPart.First);
        AddBits(Result.Last, LPart.Last);
      end
      else
        Inc(LCode);
    end;
end;

{ characters with AMore bytes behind the first one; AMark: the fixed bits of this one }
function TByteRegExp.AddUtf8Range(ALow, AHigh: Cardinal; AMore: Integer; AMark: Byte): TPart;
var
  LBlock, LEnd: Cardinal;
  LHead, LTail: TPart;
begin
  if AMore = 0 then
    Exit(AddElement([Chr(AMark or ALow)..Chr(AMark or AHigh)]));
  Result := EmptyPart;
  Result.CanBeEmpty := False;
  // so many characters have the same first byte
  LBlock := 1 shl (6 * AMore);
  while ALow <= AHigh do
  begin
    // complete blocks at once, else the part of a single one
    if (ALow mod LBlock = 0) and (AHigh - ALow >= LBlock - 1) then
      LEnd := (AHigh + 1) div LBlock * LBlock - 1
    else if ALow div LBlock = AHigh div LBlock then
      LEnd := AHigh
    else
      LEnd := ALow or (LBlock - 1);
    LHead := AddElement([Chr(AMark or ALow div LBlock)..Chr(AMark or LEnd div LBlock)]);
    LTail := AddUtf8Range(ALow mod LBlock, LEnd mod LBlock, AMore - 1, $80);
    Connect(LHead.Last, LTail.First);
    AddBits(Result.First, LHead.First);
    AddBits(Result.Last, LTail.Last);
    ALow := LEnd + 1;
  end;
end;

function TByteRegExp.DataBytes(const AChars: TSysCharSet): TSysCharSet;
var
  c: Char;
begin
  Result := AChars;
  if Assigned(FOnTranslate) then
    FOnTranslate(Result)
  else if roIgnoreCase in FOptions then
    for c := 'A' to 'Z' do
      if (c in AChars) or (Chr(Ord(c) + 32) in AChars) then
        Result := Result + [c, Chr(Ord(c) + 32)];
end;

function TByteRegExp.AddElement(const ABytes: TSysCharSet): TPart;
var
  LIndex: Integer;
begin
  LIndex := Length(FSets);
  if LIndex >= MAX_ELEMENTS then
    raise ERegExpError.Create(SRegExpTooLong);
  SetLength(FSets, LIndex + 1);
  FSets[LIndex] := ABytes;
  SetLength(FGraph.Follow, LIndex + 1);
  Result := EmptyPart;
  Result.CanBeEmpty := False;
  SetBit(Result.First, LIndex);
  SetBit(Result.Last, LIndex);
end;

{ all sets of elements with the same length, as the scanner needs them }
procedure TByteRegExp.CompleteGraph;
var
  i, LLength: Integer;
begin
  LLength := High(FSets) div 32 + 1;
  SetLength(FGraph.First, LLength);
  SetLength(FGraph.Last, LLength);
  for i := 0 to High(FSets) do
    SetLength(FGraph.Follow[i], LLength);
end;

function TByteRegExp.ReversedGraph: TRegExpGraph;
var
  i, k: Integer;
begin
  Result.First := FGraph.Last;
  Result.Last := FGraph.First;
  Result.Follow := nil;
  SetLength(Result.Follow, Length(FSets));
  for i := 0 to High(FSets) do
    SetLength(Result.Follow[i], Length(FGraph.First));
  for i := 0 to High(FSets) do
    for k := 0 to High(FSets) do
      if HasBit(FGraph.Follow[i], k) then
        SetBit(Result.Follow[k], i);
end;

function TByteRegExp.Find(AData: Pointer; ASize: PtrInt; out AStart, ALength: PtrInt): Boolean;
var
  LEnd: PtrInt;
begin
  AStart := 0;
  ALength := 0;
  Result := False;
  if (ASize <= 0) or (FAnchored and not FDataStart) or (FAtEnd and not FDataEnd) then
    Exit;
  if FAtEnd then
  begin
    // the earliest start of the matches that go up to the end
    ALength := FBackward.Run(PByte(AData) + ASize - 1, ASize, -1);
    Result := (ALength > 0) and (not FAnchored or (ALength = ASize));
    if Result then
      AStart := ASize - ALength
    else
      ALength := 0;
    Exit;
  end;
  LEnd := FForward.Run(AData, ASize, 1);
  Result := LEnd > 0;
  if not Result then
    Exit;
  // the earliest start for this end is the start of the match: an earlier one
  // would have won the forward run
  ALength := LEnd;
  if not FAnchored then
    ALength := FBackward.Run(PByte(AData) + LEnd - 1, LEnd, -1);
  AStart := LEnd - ALength;
end;

end.
