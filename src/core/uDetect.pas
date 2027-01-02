(*
  Tiny Hexer - recognizes a file format by its bytes and where they come from
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a structure script says with OPTION DETECT which bytes its format has:

    option detect, "0: 'RIFF'; 8: 'WAVE'"
    option detect, "0: CA FE BA BE; 7: 2D-FF"
    option detect, "80: SIZE=84+50*N"
    option detect, "SOURCE=disk/image; 510: 55 AA"

  a position (decimal or 0x...), then bytes in hex: 4D, a range 30-39, a
  choice 00/80 (also of ranges), any but these !EE or !00/EE, any byte ??, or a text in single quotes. in
  place of the bytes SIZE=a+b*N: N is the longword there, and the data end after so many bytes.
  without a position SOURCE=file, disk, image or process, also several with a /.
  all parts of a line must fit; of several lines one is enough. only bytes are
  compared, no script runs for it
*)
unit uDetect;

{$mode objfpc}{$H+}

interface

type
  TDetectSet = set of Byte;

  // where the data come from; dsNone: a new window, the clipboard
  TDetectSource = (dsNone, dsFile, dsDisk, dsImage, dsProcess);
  TDetectSources = set of TDetectSource;

  TDetectPart = record
    // not []: no bytes, the data are of one of these
    Sources: TDetectSources;
    Pos: Int64;
    Bytes: array of TDetectSet;
    // not 0: no bytes, the size of the data is Base + Each * the longword at Pos
    Each, Base: Integer;
  end;

  TDetectRule = array of TDetectPart;
  TDetectRules = array of TDetectRule;

  // False if not all of the bytes are there
  TDetectRead = function(APos: Int64; var Buffer; Count: Integer): Boolean of object;

  TDetectData = record
    Read: TDetectRead;
    Source: TDetectSource;
    Start: Int64;          // positions are counted from here
  end;

  // something that belongs to a format: a structure script, a profile
  TDetectType = record
    Rules: TDetectRules;
    Extensions: string;    // 'wav;aif', '' if they do not count
  end;

  // the later, the stronger
  TDetectReason = (drExtension, drContent, drChosen);

  TDetectMatch = record
    Index: Integer;        // of the type
    Reason: TDetectReason;
    Score: Integer;        // drContent: see DetectScore
  end;
  TDetectMatches = array of TDetectMatch;

function DetectData(Read: TDetectRead; Source: TDetectSource; Start: Int64 = 0): TDetectData;
// of the file property SourceKind
function KindToSource(const Kind: string): TDetectSource;
// False: not in the form above
function TextToDetect(const S: string; out Rule: TDetectRule): Boolean;
{ 0: no rule fits. otherwise how much the best one says about the data, in
  tenths of bits: the more, the more precise }
function DetectScore(const Rules: TDetectRules; const Data: TDetectData): Integer;
{ the types that fit, the best one first: Chosen (by hand, -1: none), then those
  that fit the data, the most precise first, then those of the extension. equal
  ones stay in the order of Types }
function DetectMatches(const Types: array of TDetectType; const Data: TDetectData;
  const FileName: string = ''; Chosen: Integer = -1): TDetectMatches;

implementation

uses
  SysUtils, StrUtils, Math;

const
  // of one part; enough for every signature
  MAX_BYTES = 256;
  ANY = [Low(Byte)..High(Byte)];
  SOURCES: array[dsFile..dsProcess] of string = ('file', 'disk', 'image', 'process');

function DetectData(Read: TDetectRead; Source: TDetectSource; Start: Int64): TDetectData;
begin
  Result.Read := Read;
  Result.Source := Source;
  Result.Start := Start;
end;

function KindToSource(const Kind: string): TDetectSource;
begin
  case AnsiIndexText(Kind, ['file', 'drive', 'image', 'process']) of
    0: Result := dsFile;
    1: Result := dsDisk;
    2: Result := dsImage;
    3: Result := dsProcess;
  else
    Result := dsNone;
  end;
end;

function TextToDetect(const S: string; out Rule: TDetectRule): Boolean;
var
  i: Integer;

  procedure Blanks;
  begin
    while (i <= Length(S)) and (S[i] = ' ') do
      Inc(i);
  end;

  function At(C: Char): Boolean;
  begin
    Result := (i <= Length(S)) and (S[i] = C);
    if Result then
      Inc(i);
  end;

  function HexByte(out B: Integer): Boolean;
  begin
    Result := (i < Length(S)) and (S[i] in ['0'..'9', 'A'..'F', 'a'..'f']) and
      (S[i + 1] in ['0'..'9', 'A'..'F', 'a'..'f']);
    if Result then
      B := StrToInt('$' + Copy(S, i, 2));
    Inc(i, 2);
  end;

  function Number(out N: Integer): Boolean;
  var
    First: Integer;
  begin
    First := i;
    while (i <= Length(S)) and (S[i] in ['0'..'9']) do
      Inc(i);
    Result := TryStrToInt(Copy(S, First, i - First), N);
  end;

  // SIZE=84+50*N
  function Size(out Base, Each: Integer): Boolean;
  begin
    Inc(i, 5);
    Result := Number(Base) and At('+') and Number(Each) and (Each > 0) and At('*') and At('N');
    Blanks;
    Result := Result and ((i > Length(S)) or (S[i] = ';'));
  end;

  // SOURCE=disk/image
  function Source(out From: TDetectSources): Boolean;
  var
    First, n: Integer;
  begin
    From := [];
    Inc(i, 7);
    repeat
      First := i;
      while (i <= Length(S)) and (S[i] in ['a'..'z', 'A'..'Z']) do
        Inc(i);
      n := AnsiIndexText(Copy(S, First, i - First), SOURCES);
      if n < 0 then
        Exit(False);
      Include(From, TDetectSource(Ord(Low(SOURCES)) + n));
    until not At('/');
    Blanks;
    Result := (i > Length(S)) or (S[i] = ';');
  end;

  // 4D, 30-39 or ??, several with a / between them; a ! before all of it: the others
  function Choice(out B: TDetectSet): Boolean;
  var
    First, Last: Integer;
    Others: Boolean;
  begin
    B := [];
    Others := At('!');
    if not Others and (Copy(S, i, 2) = '??') then
    begin
      B := ANY;
      Inc(i, 2);
      Exit(True);
    end;
    repeat
      if not HexByte(First) then
        Exit(False);
      Last := First;
      if At('-') and (not HexByte(Last) or (Last < First)) then
        Exit(False);
      B := B + [First..Last];
    until not At('/');
    if Others then
      B := ANY - B;
    Result := B <> [];
  end;

var
  Start: Integer;
  B: TDetectSet;
  Part: TDetectPart;
  Known: Boolean;
begin
  Rule := nil;
  Result := False;
  i := 1;
  Known := False;
  repeat
    Part := Default(TDetectPart);
    Blanks;
    if Copy(S, i, 7) = 'SOURCE=' then
    begin
      if not Source(Part.Sources) then
        Exit;
      Known := True;
      Insert(Part, Rule, MaxInt);
      Continue;
    end;
    Start := i;
    while (i <= Length(S)) and (S[i] in ['0'..'9', 'A'..'F', 'a'..'f', 'x', 'X']) do
      Inc(i);
    if not TryStrToInt64(Copy(S, Start, i - Start), Part.Pos) or (Part.Pos < 0) then
      Exit;
    Blanks;
    if not At(':') then
      Exit;
    Blanks;
    if Copy(S, i, 5) = 'SIZE=' then
    begin
      if not Size(Part.Base, Part.Each) then
        Exit;
      Known := True;
      Insert(Part, Rule, MaxInt);
      Continue;
    end;
    while (i <= Length(S)) and (S[i] <> ';') do
    begin
      if At('''') then
      begin
        Start := i;
        while (i <= Length(S)) and (S[i] <> '''') do
        begin
          B := [Byte(S[i])];
          Insert(B, Part.Bytes, MaxInt);
          Inc(i);
        end;
        if (i = Start) or not At('''') then
          Exit;
        Known := True;
      end
      else
      begin
        if not Choice(B) then
          Exit;
        Insert(B, Part.Bytes, MaxInt);
        Known := Known or (B <> ANY);
      end;
      // a blank between the bytes
      if (i <= Length(S)) and not (S[i] in [' ', ';']) then
        Exit;
      Blanks;
    end;
    if (Part.Bytes = nil) or (Length(Part.Bytes) > MAX_BYTES) then
      Exit;
    Insert(Part, Rule, MaxInt);
  until not At(';');
  Result := Known;
end;

function RuleScore(const Rule: TDetectRule; const Data: TDetectData): Integer;

  function Read(APos: Int64; var Buffer; Count: Integer): Boolean;
  begin
    Result := (APos <= High(Int64) - Data.Start - Count) and
      Data.Read(Data.Start + APos, Buffer, Count);
  end;

var
  Src: TDetectSource;
  Buffer: array[0..MAX_BYTES - 1] of Byte;
  Bits: Double;
  P, i, n: Integer;
  B: Byte;
  Size: Int64;
begin
  Bits := 0;
  for P := 0 to High(Rule) do
  begin
    if Rule[P].Sources <> [] then
    begin
      if not (Data.Source in Rule[P].Sources) then
        Exit(0);
      n := 0;
      for Src in Rule[P].Sources do
        Inc(n);
      Bits := Bits + Log2(Length(SOURCES) / n);
      Continue;
    end;
    if Rule[P].Each > 0 then
    begin
      if not Read(Rule[P].Pos, Buffer, 4) then
        Exit(0);
      Size := Rule[P].Base + Int64(Rule[P].Each) * LEtoN(PLongWord(@Buffer)^);
      // the last byte is there and none behind it
      if (Size < 1) or not Read(Size - 1, Buffer, 1) or Read(Size, Buffer, 1) then
        Exit(0);
      Bits := Bits + 32;
      Continue;
    end;
    if not Read(Rule[P].Pos, Buffer, Length(Rule[P].Bytes)) then
      Exit(0);
    for i := 0 to High(Rule[P].Bytes) do
    begin
      if not (Buffer[i] in Rule[P].Bytes[i]) then
        Exit(0);
      n := 0;
      for B in Rule[P].Bytes[i] do
        Inc(n);
      Bits := Bits + 8 - Log2(n);
    end;
  end;
  Result := Max(1, Round(Bits * 10));
end;

function DetectScore(const Rules: TDetectRules; const Data: TDetectData): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(Rules) do
    if Rules[i] <> nil then
      Result := Max(Result, RuleScore(Rules[i], Data));
end;

function DetectMatches(const Types: array of TDetectType; const Data: TDetectData;
  const FileName: string; Chosen: Integer): TDetectMatches;
var
  M: TDetectMatch;
  Ext, E: string;
  i, j: Integer;

  function Fits: Boolean;
  begin
    M.Score := 0;
    if i = Chosen then
    begin
      M.Reason := drChosen;
      Exit(True);
    end;
    M.Reason := drContent;
    M.Score := DetectScore(Types[i].Rules, Data);
    if M.Score > 0 then
      Exit(True);
    M.Reason := drExtension;
    Result := False;
    if Ext <> '' then
      for E in SplitString(Types[i].Extensions, ';') do
        if AnsiSameText(Trim(E), Ext) then
          Exit(True);
  end;

begin
  Result := nil;
  Ext := Copy(ExtractFileExt(FileName), 2, MaxInt);
  for i := 0 to High(Types) do
  begin
    M.Index := i;
    if not Fits then
      Continue;
    j := Length(Result);
    while (j > 0) and ((Result[j - 1].Reason < M.Reason) or
      ((Result[j - 1].Reason = M.Reason) and (Result[j - 1].Score < M.Score))) do
      Dec(j);
    Insert(M, Result, j);
  end;
end;

end.
