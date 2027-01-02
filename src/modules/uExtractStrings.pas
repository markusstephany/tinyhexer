(*
  Tiny Hexer - module: strings in binary data
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the search itself (ExtractStrings) needs no script and no window: the script
  function EXTRACTSTRINGS and the ai tool extract_strings call it. all use the
  names of TExtractParams.
*)
unit uExtractStrings;

{$mode delphi}

interface

uses
  Classes, THHexEditor, uModules, uPlugins;

const
  // a tab and the printable characters of ascii
  DEF_STRING_CHARS = '?HT?SP!"#$%&''()*+,-./0123456789:;<=>?QM@' +
    'ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~';
  DEF_STRING_LENGTH = 4;
  DEF_STRING_RESULTS = 100;

type
  TExtractParams = record
    // see StringCharset
    Charset: Integer;
    // in characters
    MinLength: Integer;
    { the characters of a string and those it can begin with ('': the same).
      in utf-8 DEF_STRING_CHARS stands for all characters beyond ascii, too.
      escapes: ?QM ? ?SP ?HT ?VT ?LF ?FF ?CR, ?X<4 digits> for the code of a
      character in the character set }
    Chars, StartChars: string;
    // the range; Length -1: up to the end
    From, Length: Int64;
    // the first ones are taken, then sorted
    MaxResults: Integer;
    // by the text instead of the position
    Sort: Boolean;
    // longer texts are cut to so many characters, 0: never
    MaxText: Integer;
  end;

  TFoundString = record
    Offset: Int64;
    // in bytes
    Length: Int64;
    // two bytes for a character
    Wide, BigEndian: Boolean;
    // Text is not all of it (MaxText)
    Cut: Boolean;
    // control characters are blanks
    Text: WideString;
  end;
  TFoundStrings = array of TFoundString;

  // raises an exception to cancel
  TExtractProgress = procedure(const Max, Current: Int64) of object;

const
  // texts of both; no value of TEXTCONVERT_
  CS_ASCII_UTF16 = 100;

resourcestring
  SE_CHARSET = 'Unknown character set: %s';

function DefExtractParams: TExtractParams;
{ the character set of a name (ansi, dos, ascii, mac, ebcdic, utf16, utf8, custom,
  ascii+utf16) or of the number of a TEXTCONVERT_ value; -1: there is none.
  EditorCharset is the one for 'editor' and 254. utf16 has no byte order: the
  texts of both are found, at even and odd offsets }
function StringCharset(const AName: string; EditorCharset: Integer): Integer;

function ExtractStrings(Data: TStream; const Params: TExtractParams;
  Progress: TExtractProgress = nil): TFoundStrings; overload;
// Found keeps the texts found before Progress cancelled
procedure ExtractStrings(Data: TStream; const Params: TExtractParams;
  var Found: TFoundStrings; Progress: TExtractProgress); overload;
// by the text
procedure SortStrings(var Found: TFoundStrings);
// the same for the data of an editor
function ExtractEditorStrings(Editor: TCustomTHHexEditor;
  const Params: TExtractParams; Progress: TExtractProgress = nil): TFoundStrings;
  overload;
procedure ExtractEditorStrings(Editor: TCustomTHHexEditor;
  const Params: TExtractParams; var Found: TFoundStrings;
  Progress: TExtractProgress); overload;
// the whole text of Found, found with Params
function ReadEditorString(Editor: TCustomTHHexEditor; const Params: TExtractParams;
  const Found: TFoundString): WideString;
// it contains AUpper, a text in upper case; the case is ignored
function EditorStringContains(Editor: TCustomTHHexEditor; const Params: TExtractParams;
  const Found: TFoundString; const AUpper: WideString): Boolean;
// the TEXTCONVERT_ value of what the editor shows
function EditorCharset(Editor: TCustomTHHexEditor): Integer;

type
  TExtractStrings = class(TModule)
  private
    procedure Extract(Sender: TCustomPlugin; const Args: TPluginVars;
      var Res: TPluginVar);
  public
    class function Name: string; override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

implementation

uses
  SysUtils, Math, StrUtils, uCmdEffect, uExpression, uDataConv, uUtils, THAnsiText, THCharsets;

resourcestring
  SE_INVALIDESCAPEX = 'Invalid escape: ?X%s';
  SE_INVALIDESCAPE = 'Invalid escape: ?%s';
  SE_CANNOTCONVERT = 'Cannot convert %s';

const
  CS_ANSI = TEXTCONVERT_ANSI;
  CS_ASCII = TEXTCONVERT_ASCII7;
  // of both byte orders
  CS_UTF16 = TEXTCONVERT_UTF16LE;
  CS_UTF8 = TEXTCONVERT_UTF8;
  CS_EDITOR = 254;
  CS_CUSTOM = TEXTCONVERT_CUSTOM;

function DefExtractParams: TExtractParams;
begin
  Result := Default(TExtractParams);
  Result.Charset := CS_ASCII_UTF16;
  Result.MinLength := DEF_STRING_LENGTH;
  Result.Chars := DEF_STRING_CHARS;
  Result.Length := -1;
  Result.MaxResults := DEF_STRING_RESULTS;
end;

function StringCharset(const AName: string; EditorCharset: Integer): Integer;
const
  NAMES: array[1..6] of string = ('ansi', 'dos', 'ascii', 'mac', 'ebcdic',
    'utf16');
begin
  if not TryStrToInt(AName, Result) then
    if SameText(AName, 'editor') then
      Result := CS_EDITOR
    else if SameText(AName, 'custom') then
      Result := CS_CUSTOM
    else if SameText(AName, 'utf8') then
      Result := CS_UTF8
    else if SameText(AName, 'ascii+utf16') then
      Exit(CS_ASCII_UTF16)
    else
      Result := AnsiIndexText(AName, NAMES) + 1;
  if Result = CS_EDITOR then
    Result := EditorCharset;
  if Result = TEXTCONVERT_UTF16BE then
    Result := CS_UTF16;
  if not (Result in [CS_ANSI..CS_UTF16, CS_UTF8, CS_CUSTOM]) then
    Result := -1;
end;

type
  // the characters that are accepted, by their code
  TCharFlags = array[Word] of Boolean;
  PCharFlags = ^TCharFlags;

{ the characters of a list like 'abc?SP?X0041'. an escaped code is one of the
  character set itself. Strict: a character the set does not have is an
  error; not for the ascii part of ascii+utf16, where it counts for utf16 }
procedure GetCharFlags(const AChars: string; ACharset: Integer;
  out Flags: TCharFlags; Strict: Boolean = True);
const
  ESCAPES: array[0..6] of string = ('HT', 'QM', 'VT', 'FF', 'LF', 'CR', 'SP');
  ESCAPED: array[0..6] of WideChar = (#9, '?', #11, #12, #10, #13, #32);
var
  i, k, Code: Integer;
  L: WideString;
  s: string;

  procedure Add(C: WideChar);
  var
    b: RawByteString;
    Code: Byte;
    Charset: TTHCharset;
  begin
    if ACharset in [CS_UTF16, CS_UTF8] then
      Flags[Ord(C)] := True
    else if ACharset = CS_ASCII then
    begin
      if C < #128 then
        Flags[Ord(C)] := True
      else if Strict then
        raise Exception.CreateFmt(SE_CANNOTCONVERT, [UTF8Encode(WideString(C))]);
    end
    else if C < #128 then
    begin
      // also the tab, which is a picture in the table of dos. a set without the character
      // gives '?', the accepted characters by default are none to refuse
      b := TextConvertI(Char(Ord(C)), CS_ANSI, ACharset);
      if (Length(b) = 1) and ((C = '?') or (b <> TextConvertI('?', CS_ANSI, ACharset))) then
        Flags[Ord(b[1])] := True;
    end
    else
    begin
      // exactly this character, no best fit
      Charset := CharsetOfScript(ACharset);
      if not Charset.CharToByte(C, Code) or (Charset.ByteToChar(Code) <> C) then
        raise Exception.CreateFmt(SE_CANNOTCONVERT, [UTF8Encode(WideString(C))]);
      Flags[Code] := True;
    end;
  end;

begin
  FillChar(Flags, SizeOf(Flags), 0);
  // no control characters. those beyond U+FFFF: by their two units
  if (ACharset = CS_UTF8) and (AChars = DEF_STRING_CHARS) then
    for i := $A0 to High(Word) do
      Flags[i] := True;
  L := UTF8Decode(AChars);
  i := 1;
  while i <= Length(L) do
    if L[i] <> '?' then
    begin
      Add(L[i]);
      Inc(i);
    end
    else
    begin
      s := UpperCase(UTF8Encode(Copy(L, i + 1, 2)));
      if Copy(s, 1, 1) = 'X' then
      begin
        s := UpperCase(UTF8Encode(Copy(L, i + 2, 4)));
        if (Length(s) <> 4) or not TryStrToInt('$' + s, Code) then
          raise Exception.CreateFmt(SE_INVALIDESCAPEX, [s]);
        if (ACharset = CS_ASCII) and (Code >= $80) then
        begin
          if Strict then
            raise Exception.CreateFmt(SE_CANNOTCONVERT, ['?X' + s]);
        end
        else
          Flags[Code] := True;
        Inc(i, 6);
      end
      else
      begin
        k := AnsiIndexStr(s, ESCAPES);
        if k < 0 then
          raise Exception.CreateFmt(SE_INVALIDESCAPE, [s]);
        Add(ESCAPED[k]);
        Inc(i, 3);
      end;
    end;
end;

// Count: in bytes
function ReadText(Data: TStream; Charset: Integer; const Found: TFoundString;
  Count: Int64): WideString;
var
  s: RawByteString;
  i: Integer;
begin
  SetLength(s, Count);
  Data.Position := Found.Offset;
  Data.ReadBuffer(s[1], Count);
  if Found.Wide then
  begin
    SetLength(Result, Count div 2);
    Move(s[1], Result[1], Count);
    if Found.BigEndian then
      for i := 1 to Length(Result) do
        Result[i] := WideChar(Swap(Word(Result[i])));
  end
  else
  begin
    if Charset = CS_ASCII_UTF16 then
      Charset := CS_ANSI;
    Result := CharsetOfScript(Charset).BytesToText(s);
  end;
  for i := 1 to Length(Result) do
    if Result[i] < #32 then
      Result[i] := ' ';
end;

type
  { a way to read the data: single bytes, or two bytes in one of the byte orders
    from an even or an odd offset on }
  TReading = record
    Wide, BigEndian: Boolean;
    Odd: Integer;
    // the text that is not yet at its end
    Start, Length: Int64;
    // utf-8: the characters of it, and the one that is not yet at its end
    Chars: Int64;
    Bytes: array[0..3] of Byte;
    Got, Need: Integer;
  end;

  TExtractor = class
  private
    FData: TStream;
    FParams: TExtractParams;
    // [False]: single bytes
    FChars, FFirst: array[Boolean] of PCharFlags;
    FReadings: array of TReading;
    // texts that can overlap with another one that is not yet at its end
    FHits: array of TFoundString;
    FHitCount: Integer;
    FHitsEnd: Int64;
    FFound: TFoundStrings;
    FCount: Integer;
    procedure AddReading(Wide, BigEndian: Boolean; Odd: Integer);
    procedure AddFlags(Wide: Boolean; Charset: Integer);
    procedure EndText(var R: TReading);
    procedure ReadChar(var R: TReading; const Pos: Int64; Code: Word);
    procedure ReadUtf8(var R: TReading; const Pos: Int64; B: Byte);
    function MinBytes(Wide: Boolean): Int64;
    function CodeAt(const Hit: TFoundString): Word;
    procedure CutHits;
    procedure TakeHits;
    procedure TakeBest(L, R: Integer);
    procedure Take(const Hit: TFoundString);
    function Full: Boolean;
  public
    constructor Create(AData: TStream; const AParams: TExtractParams);
    destructor Destroy; override;
    procedure Run(Progress: TExtractProgress);
  end;

constructor TExtractor.Create(AData: TStream; const AParams: TExtractParams);
begin
  inherited Create;
  FData := AData;
  FParams := AParams;
  case FParams.Charset of
    CS_ASCII_UTF16:
      begin
        AddFlags(False, CS_ASCII);
        AddFlags(True, CS_UTF16);
      end;
    CS_UTF16: AddFlags(True, CS_UTF16);
    CS_ANSI..CS_UTF16 - 1, CS_UTF8, CS_CUSTOM: AddFlags(False, FParams.Charset);
  else
    raise Exception.CreateFmt(SE_CHARSET, [IntToStr(FParams.Charset)]);
  end;
end;

destructor TExtractor.Destroy;
var
  Wide: Boolean;
begin
  for Wide := False to True do
  begin
    FreeMem(FChars[Wide]);
    FreeMem(FFirst[Wide]);
  end;
  inherited Destroy;
end;

procedure TExtractor.AddReading(Wide, BigEndian: Boolean; Odd: Integer);
var
  R: TReading;
begin
  R := Default(TReading);
  R.Wide := Wide;
  R.BigEndian := BigEndian;
  R.Odd := Odd;
  Insert(R, FReadings, Length(FReadings));
end;

procedure TExtractor.AddFlags(Wide: Boolean; Charset: Integer);
var
  Strict: Boolean;
begin
  GetMem(FChars[Wide], SizeOf(TCharFlags));
  GetMem(FFirst[Wide], SizeOf(TCharFlags));
  Strict := FParams.Charset <> CS_ASCII_UTF16;
  GetCharFlags(FParams.Chars, Charset, FChars[Wide]^, Strict);
  GetCharFlags(IfThen(FParams.StartChars = '', FParams.Chars, FParams.StartChars),
    Charset, FFirst[Wide]^, Strict);
  AddReading(Wide, False, 0);
  if Wide then
  begin
    AddReading(True, True, 0);
    AddReading(True, False, 1);
    AddReading(True, True, 1);
  end;
end;

function TExtractor.MinBytes(Wide: Boolean): Int64;
begin
  Result := Int64(Max(1, FParams.MinLength)) * (1 + Ord(Wide));
end;

function TExtractor.Full: Boolean;
begin
  Result := FCount >= Max(1, FParams.MaxResults);
end;

procedure TExtractor.EndText(var R: TReading);
begin
  // the bytes of utf-8 can be enough with too few characters
  if (R.Length > 0) and (R.Length >= MinBytes(R.Wide)) and
    ((FParams.Charset <> CS_UTF8) or (R.Chars >= FParams.MinLength)) then
  begin
    if FHitCount = Length(FHits) then
      SetLength(FHits, FHitCount * 2 + 16);
    FHits[FHitCount].Offset := R.Start;
    FHits[FHitCount].Length := R.Length;
    FHits[FHitCount].Wide := R.Wide;
    FHits[FHitCount].BigEndian := R.BigEndian;
    Inc(FHitCount);
    FHitsEnd := Max(FHitsEnd, R.Start + R.Length);
  end;
  R.Length := 0;
  R.Chars := 0;
end;

procedure TExtractor.ReadChar(var R: TReading; const Pos: Int64; Code: Word);
begin
  if (R.Length > 0) and not FChars[R.Wide]^[Code] then
    EndText(R);
  if R.Length > 0 then
    Inc(R.Length, 1 + Ord(R.Wide))
  else if FFirst[R.Wide]^[Code] then
  begin
    R.Start := Pos;
    R.Length := 1 + Ord(R.Wide);
  end;
end;

procedure TExtractor.ReadUtf8(var R: TReading; const Pos: Int64; B: Byte);
var
  Code: Cardinal;

  function Accepted(Flags: PCharFlags): Boolean;
  var
    U: UnicodeString;
  begin
    U := CodeToText(Code);
    Result := Flags^[Ord(U[1])] and Flags^[Ord(U[System.Length(U)])];
  end;

begin
  // no byte of a character that began before
  if (R.Got > 0) and (B and $C0 <> $80) then
  begin
    R.Got := 0;
    EndText(R);
  end;
  if R.Got = 0 then
    case B of
      0..$7F: R.Need := 1;
      $C2..$DF: R.Need := 2;
      $E0..$EF: R.Need := 3;
      $F0..$F4: R.Need := 4;
    else
      EndText(R);
      Exit;
    end;
  R.Bytes[R.Got] := B;
  Inc(R.Got);
  if R.Got < R.Need then
    Exit;
  R.Got := 0;
  if Utf8CharAt(@R.Bytes, R.Need, Code) = 0 then
  begin
    EndText(R);
    Exit;
  end;
  if (R.Length > 0) and not Accepted(FChars[False]) then
    EndText(R);
  if R.Length = 0 then
  begin
    if not Accepted(FFirst[False]) then
      Exit;
    R.Start := Pos - R.Need + 1;
  end;
  Inc(R.Length, R.Need);
  Inc(R.Chars);
end;

// the first character of a text of two bytes per character
function TExtractor.CodeAt(const Hit: TFoundString): Word;
begin
  FData.Position := Hit.Offset;
  FData.ReadBuffer(Result, 2);
  if Hit.BigEndian then
    Result := Swap(Result);
end;

{ the last byte of a text of single bytes and the 0 behind it look like the first
  character of a text of two bytes per character that follows: it is none }
procedure TExtractor.CutHits;
var
  i, k: Integer;

  // B is one of single bytes
  procedure CutHit(var H: TFoundString; const B: TFoundString);
  begin
    if (H.Offset < B.Offset + B.Length) and (H.Offset + 2 >= B.Offset + B.Length) and
      (H.Offset >= B.Offset) then
      repeat
        Inc(H.Offset, 2);
        Dec(H.Length, 2);
      until (H.Length <= 0) or FFirst[True]^[CodeAt(H)]
    else if (H.Offset + H.Length > B.Offset) and
      (H.Offset + H.Length - 2 <= B.Offset) and (H.Offset < B.Offset) then
      Dec(H.Length, 2);
  end;

begin
  if (FChars[False] = nil) or (FChars[True] = nil) then
    Exit;
  for i := 0 to FHitCount - 1 do
    if FHits[i].Wide then
      for k := 0 to FHitCount - 1 do
        if not FHits[k].Wide then
          CutHit(FHits[i], FHits[k]);
  k := 0;
  for i := 0 to FHitCount - 1 do
    if FHits[i].Length >= MinBytes(FHits[i].Wide) then
    begin
      FHits[k] := FHits[i];
      Inc(k);
    end;
  FHitCount := k;
end;

{ of texts that overlap the longest one is taken. both byte orders can be possible
  between zeros: then the zero ends a text of single bytes before it, or the one at
  an even offset is taken }
procedure TExtractor.TakeBest(L, R: Integer);
var
  i, Best, n: Integer;
  Hit: TFoundString;

  // B begins with the zero behind a character, A behind that zero
  function AfterZero(const A, B: TFoundString): Boolean;
  var
    C: Byte;
  begin
    Result := B.BigEndian and not A.BigEndian and (A.Offset = B.Offset + 1) and
      (B.Offset > Max(0, FParams.From));
    if Result then
    begin
      FData.Position := B.Offset - 1;
      FData.ReadBuffer(C, 1);
      Result := C >= 32;
    end;
  end;

  function Better(const A, B: TFoundString): Boolean;
  begin
    if A.Length <> B.Length then
      Result := A.Length > B.Length
    else if A.Wide <> B.Wide then
      Result := not A.Wide
    else if AfterZero(A, B) or AfterZero(B, A) then
      Result := AfterZero(A, B)
    else if Odd(A.Offset) <> Odd(B.Offset) then
      Result := Odd(B.Offset)
    else
      Result := A.Offset < B.Offset;
  end;

begin
  if (L > R) or Full then
    Exit;
  Best := L;
  for i := L + 1 to R do
    if Better(FHits[i], FHits[Best]) then
      Best := i;
  Hit := FHits[Best];
  // the ones completely before and behind it, still by the offset
  n := L;
  for i := L to R do
    if FHits[i].Offset + FHits[i].Length <= Hit.Offset then
    begin
      FHits[n] := FHits[i];
      Inc(n);
    end;
  TakeBest(L, n - 1);
  Take(Hit);
  while (Best <= R) and (FHits[Best].Offset < Hit.Offset + Hit.Length) do
    Inc(Best);
  TakeBest(Best, R);
end;

procedure TExtractor.TakeHits;
var
  i, k: Integer;
  Hit: TFoundString;
begin
  CutHits;
  // almost sorted: they come by their ends
  for i := 1 to FHitCount - 1 do
  begin
    Hit := FHits[i];
    k := i - 1;
    while (k >= 0) and (FHits[k].Offset > Hit.Offset) do
    begin
      FHits[k + 1] := FHits[k];
      Dec(k);
    end;
    FHits[k + 1] := Hit;
  end;
  TakeBest(0, FHitCount - 1);
  FHitCount := 0;
  FHitsEnd := 0;
end;

procedure TExtractor.Take(const Hit: TFoundString);
var
  n: Int64;
  T: WideString;
begin
  if Full then
    Exit;
  n := Hit.Length;
  if FParams.MaxText > 0 then
    if FParams.Charset = CS_UTF8 then
      n := Min(n, Int64(FParams.MaxText) * 4)
    else
      n := Min(n, Int64(FParams.MaxText) * (1 + Ord(Hit.Wide)));
  if FCount = Length(FFound) then
    SetLength(FFound, FCount * 2 + 16);
  FFound[FCount] := Hit;
  T := ReadText(FData, FParams.Charset, Hit, n);
  FFound[FCount].Cut := n < Hit.Length;
  if (FParams.Charset = CS_UTF8) and (FParams.MaxText > 0) and (Length(T) > FParams.MaxText) then
  begin
    SetLength(T, FParams.MaxText);
    // not within a character
    if Ord(T[Length(T)]) and $FC00 = $D800 then
      SetLength(T, Length(T) - 1);
    FFound[FCount].Cut := True;
  end;
  FFound[FCount].Text := T;
  Inc(FCount);
end;

procedure TExtractor.Run(Progress: TExtractProgress);
var
  Buf: array[0..$FFFF] of Byte;
  From, Pos, Last: Int64;
  i, k, Count: Integer;
  B, Before: Byte;

  // a text that is not yet at its end overlaps with one of FHits
  function HitsOpen: Boolean;
  var
    R: TReading;
  begin
    for R in FReadings do
      if (R.Length > 0) and (R.Start < FHitsEnd) then
        Exit(True);
    Result := False;
  end;

begin
  From := Max(0, FParams.From);
  Last := FData.Size;
  if (FParams.Length >= 0) and (FParams.Length < Last - From) then
    Last := From + FParams.Length;
  Pos := From;
  B := 0;
  while (Pos < Last) and not Full do
  begin
    if Assigned(Progress) then
      Progress(Last, Pos);
    // the texts found are read in between
    FData.Position := Pos;
    Count := FData.Read(Buf, Min(Last - Pos, SizeOf(Buf)));
    if Count <= 0 then
      Break;
    for i := 0 to Count - 1 do
    begin
      Before := B;
      B := Buf[i];
      for k := 0 to High(FReadings) do
        with FReadings[k] do
        begin
          if FParams.Charset = CS_UTF8 then
            ReadUtf8(FReadings[k], Pos, B)
          else if not Wide then
            ReadChar(FReadings[k], Pos, B)
          else if (Pos > From) and ((Pos - 1) and 1 = Odd) then
            if BigEndian then
              ReadChar(FReadings[k], Pos - 1, Before shl 8 or B)
            else
              ReadChar(FReadings[k], Pos - 1, B shl 8 or Before);
        end;
      Inc(Pos);
      // a text of two bytes per character can begin at the byte before
      if (FHitCount > 0) and (Pos > FHitsEnd) and not HitsOpen then
      begin
        TakeHits;
        if Full then
          Break;
      end;
    end;
  end;
  for k := 0 to High(FReadings) do
    EndText(FReadings[k]);
  TakeHits;
end;

procedure SortFound(var F: array of TFoundString; L, R: Integer);
var
  i, j: Integer;
  P, T: TFoundString;
begin
  repeat
    i := L;
    j := R;
    P := F[(L + R) div 2];
    repeat
      while WideCompareStr(F[i].Text, P.Text) < 0 do Inc(i);
      while WideCompareStr(F[j].Text, P.Text) > 0 do Dec(j);
      if i <= j then
      begin
        T := F[i];
        F[i] := F[j];
        F[j] := T;
        Inc(i);
        Dec(j);
      end;
    until i > j;
    if L < j then
      SortFound(F, L, j);
    L := i;
  until i >= R;
end;

procedure SortStrings(var Found: TFoundStrings);
begin
  if Found <> nil then
    SortFound(Found, 0, High(Found));
end;

function ExtractStrings(Data: TStream; const Params: TExtractParams;
  Progress: TExtractProgress): TFoundStrings;
begin
  Result := nil;
  ExtractStrings(Data, Params, Result, Progress);
end;

procedure ExtractStrings(Data: TStream; const Params: TExtractParams;
  var Found: TFoundStrings; Progress: TExtractProgress);
var
  E: TExtractor;
begin
  Found := nil;
  E := TExtractor.Create(Data, Params);
  try
    try
      E.Run(Progress);
    finally
      Found := Copy(E.FFound, 0, E.FCount);
      if Params.Sort then
        SortStrings(Found);
    end;
  finally
    E.Free;
  end;
end;

type
  // the data of an editor, to read
  TEditorStream = class(TStream)
  private
    FEditor: TCustomTHHexEditor;
    FPos: Int64;
  protected
    function GetSize: Int64; override;
  public
    constructor Create(AEditor: TCustomTHHexEditor);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TEditorStream.Create(AEditor: TCustomTHHexEditor);
begin
  inherited Create;
  FEditor := AEditor;
end;

function TEditorStream.GetSize: Int64;
begin
  Result := FEditor.DataSize;
end;

function TEditorStream.Read(var Buffer; Count: Longint): Longint;
begin
  Result := Max(0, Min(Count, FEditor.DataSize - FPos));
  if Result > 0 then
    FEditor.ReadBuffer(Buffer, FPos, Result);
  Inc(FPos, Result);
end;

function TEditorStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  case Origin of
    soBeginning: FPos := Offset;
    soCurrent: Inc(FPos, Offset);
    soEnd: FPos := FEditor.DataSize + Offset;
  end;
  Result := FPos;
end;

function ExtractEditorStrings(Editor: TCustomTHHexEditor;
  const Params: TExtractParams; Progress: TExtractProgress): TFoundStrings;
begin
  Result := nil;
  ExtractEditorStrings(Editor, Params, Result, Progress);
end;

procedure ExtractEditorStrings(Editor: TCustomTHHexEditor;
  const Params: TExtractParams; var Found: TFoundStrings;
  Progress: TExtractProgress);
var
  Data: TEditorStream;
begin
  Data := TEditorStream.Create(Editor);
  try
    ExtractStrings(Data, Params, Found, Progress);
  finally
    Data.Free;
  end;
end;

function ReadEditorString(Editor: TCustomTHHexEditor; const Params: TExtractParams;
  const Found: TFoundString): WideString;
var
  Data: TEditorStream;
begin
  Data := TEditorStream.Create(Editor);
  try
    Result := ReadText(Data, Params.Charset, Found, Found.Length);
  finally
    Data.Free;
  end;
end;

function EditorStringContains(Editor: TCustomTHHexEditor; const Params: TExtractParams;
  const Found: TFoundString; const AUpper: WideString): Boolean;
const
  PART = $10000;
var
  Data: TEditorStream;
  F: TFoundString;
  Last, Overlap: Int64;
begin
  // a text can be as long as the data: in parts. a character of utf-16 has up to three
  // bytes in utf-8, and the first one of a part may be cut there
  Overlap := 4 * (Int64(Length(AUpper)) + 1);
  F := Found;
  // the data can be shorter by now
  Last := Min(Found.Offset + Found.Length, Editor.DataSize);
  Data := TEditorStream.Create(Editor);
  try
    while F.Offset < Last do
    begin
      F.Length := Min(PART + Overlap, Last - F.Offset);
      if Pos(AUpper, WideUpperCase(ReadText(Data, Params.Charset, F, F.Length))) > 0 then
        Exit(True);
      Inc(F.Offset, PART);
    end;
  finally
    Data.Free;
  end;
  Result := False;
end;

function EditorCharset(Editor: TCustomTHHexEditor): Integer;
begin
  Result := Editor.Charset.Id;
end;

{ TExtractStrings }

class function TExtractStrings.Name: string;
begin
  Result := 'extractstrings';
end;

procedure TExtractStrings.AddFunctions(Script: TCustomPlugin);
begin
  Script.AddExtFunc('EXTRACTSTRINGS', 1, 9, vkText, Extract, nil,
    [ceEditorRead, ceFileRead]);
end;

{ EXTRACTSTRINGS(file[, charset[, minlength[, chars[, startchars[, from[,
  length[, maxresults[, sort]]]]]]]]): lines of offset, length and text with
  tabs between them }
procedure TExtractStrings.Extract(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Data: TPluginFile;
  P: TExtractParams;
  F: TFoundString;
  Cs: string;
  L: TStringList;

  function Num(Index: Integer; const Default: Int64): Int64;
  begin
    if High(Args) >= Index then
      Result := Sender.OrdinalVarValue(Args[Index])
    else
      Result := Default;
  end;

begin
  P := DefExtractParams;
  Cs := 'editor';
  if High(Args) >= 1 then
    if Args[1].Kind in [vkText, vkChar] then
      Cs := Sender.TextVarValue(Args[1])
    else
      Cs := IntToStr(Sender.OrdinalVarValue(Args[1]));
  if High(Args) >= 2 then
    P.MinLength := Sender.CountVarValue(Args[2]);
  if High(Args) >= 3 then
    P.Chars := Sender.TextVarValue(Args[3]);
  if High(Args) >= 4 then
    P.StartChars := Sender.TextVarValue(Args[4]);
  P.From := Num(5, 0);
  P.Length := Num(6, -1);
  if High(Args) >= 7 then
    P.MaxResults := Sender.CountVarValue(Args[7]);
  P.Sort := Num(8, 0) <> 0;
  L := nil;
  Data := TPluginFile.Create(Sender, Sender.TextVarValue(Args[0]), 'r');
  try
    P.Charset := StringCharset(Cs, CS_ANSI);
    if SameText(Cs, 'editor') or (Cs = IntToStr(CS_EDITOR)) then
      // a file on disk has none
      if Data.IsSpecial then
        P.Charset := Data.OrdProp('CharacterMode');
    if P.Charset < 0 then
      Sender.Error(SE_CHARSET, Cs, PLUGIN_ERROR_PARAMS);
    L := TStringList.Create;
    try
      for F in ExtractStrings(Data, P, Sender.ShowProgress) do
        L.Add(IntToStr(F.Offset) + #9 + IntToStr(F.Length) + #9 + UTF8Encode(F.Text));
    except
      // cancelled: none
      on EAbort do;
    end;
    Res.Kind := vkText;
    Res._Tag.HasTag := False;
    Res.T_Value := L.Text;
  finally
    L.Free;
    Data.Free;
    Sender.HideProgress;
  end;
end;

initialization
  RegisterModule(TExtractStrings);

end.
