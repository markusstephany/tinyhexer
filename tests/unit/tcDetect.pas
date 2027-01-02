(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the formats of the structure scripts (uDetect, OPTION DETECT) }
unit tcDetect;

{$mode delphi}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, uDetect;

type
  TTestDetect = class(TTestCase)
  private
    FData: RawByteString;
    FSource: TDetectSource;
    FStart: Int64;
    function Read(APos: Int64; var Buffer; Count: Integer): Boolean;
    function Score(const Rules: array of string; const Data: RawByteString): Integer;
    procedure Bad(const S: string);
    // the scripts that know this sample, the most precise first
    function Known(const Sample: string): string;
  protected
    procedure SetUp; override;
  published
    procedure Bytes;
    procedure Texts;
    procedure Positions;
    procedure Precision;
    procedure SizeOfData;
    procedure Sources;
    procedure FromAPlace;
    procedure Matches;
    procedure Mistakes;
    procedure InScripts;
    procedure EveryScript;
    procedure EverySample;
    procedure SimilarFormats;
  end;

implementation

uses
  StrUtils, uScript;

var
  // from the folder of the program, the tests may be started anywhere
  SCRIPTS, SAMPLES: string;
  // read once
  Names: TStringList = nil;
  Rules: array of TDetectRules;

procedure LoadScripts;
var
  R: TSearchRec;
  L: TStringList;
  S: string;
  n: Integer;
begin
  if Names <> nil then
    Exit;
  Names := TStringList.Create;
  L := TStringList.Create;
  if FindFirst(SCRIPTS + '*.ths', faAnyFile, R) = 0 then
  try
    repeat
      SetLength(Rules, Length(Rules) + 1);
      // not compiled: that is the work of thcheck in the build
      L.LoadFromFile(SCRIPTS + R.Name);
      for S in L do
        if Pos('option detect,', LowerCase(S)) = 1 then
        begin
          n := Length(Rules[High(Rules)]);
          SetLength(Rules[High(Rules)], n + 1);
          if not TextToDetect(Unquoted(Copy(S, 15, MaxInt)), Rules[High(Rules)][n]) then
            raise Exception.Create(R.Name + ': ' + S);
        end;
      Names.Add(ChangeFileExt(R.Name, ''));
    until FindNext(R) <> 0;
  finally
    FindClose(R);
    L.Free;
  end;
end;

procedure TTestDetect.SetUp;
begin
  LoadScripts;
  FSource := dsFile;
  FStart := 0;
end;

function TTestDetect.Read(APos: Int64; var Buffer; Count: Integer): Boolean;
begin
  Result := APos + Count <= Length(FData);
  if Result then
    Move(FData[APos + 1], Buffer, Count);
end;

function TTestDetect.Score(const Rules: array of string; const Data: RawByteString): Integer;
var
  R: TDetectRules;
  i: Integer;
begin
  R := nil;
  SetLength(R, Length(Rules));
  for i := 0 to High(Rules) do
    AssertTrue(Rules[i], TextToDetect(Rules[i], R[i]));
  FData := Data;
  Result := DetectScore(R, DetectData(Read, FSource, FStart));
end;

procedure TTestDetect.Bad(const S: string);
var
  R: TDetectRule;
begin
  AssertFalse(S, TextToDetect(S, R));
end;

procedure TTestDetect.Bytes;
begin
  AssertTrue('fits', Score(['0: 4D 5A'], 'MZ') > 0);
  AssertEquals('one byte differs', 0, Score(['0: 4D 5A'], 'MY'));
  AssertTrue('any byte', Score(['0: 4D ?? 5A'], 'MxZ') > 0);
  AssertTrue('range, its first', Score(['0: 30-39'], '0') > 0);
  AssertTrue('range, its last', Score(['0: 30-39'], '9') > 0);
  AssertEquals('behind the range', 0, Score(['0: 30-39'], ':'));
  AssertTrue('choice', Score(['0: 00/80'], #$80) > 0);
  AssertEquals('not in the choice', 0, Score(['0: 00/80'], #1));
  AssertTrue('any but this', Score(['0: 4D !EE'], 'MZ') > 0);
  AssertEquals('this one', 0, Score(['0: 4D !EE'], 'M'#$EE));
  AssertTrue('none of these', Score(['0: !00/30-39/FF'], 'M') > 0);
  AssertEquals('one of these', 0, Score(['0: !00/30-39/FF'], '5'));
  AssertTrue('range in a choice', Score(['0: 20/30-37'], '7') > 0);
end;

procedure TTestDetect.Texts;
begin
  AssertTrue('text', Score(['0: ''RIFF'''], 'RIFF') > 0);
  AssertEquals('case matters', 0, Score(['0: ''RIFF'''], 'riff'));
  AssertTrue('with bytes, blanks and signs', Score(['0: 7F ''a ; b'' 00'], #$7F'a ; b'#0) > 0);
end;

procedure TTestDetect.Positions;
begin
  AssertTrue('two places', Score(['0: ''RIFF''; 8: ''WAVE'''], 'RIFF....WAVE') > 0);
  AssertEquals('only one of them', 0, Score(['0: ''RIFF''; 8: ''WAVE'''], 'RIFF....AVI '));
  AssertTrue('hex', Score(['0x10: 41'], StringOfChar(' ', 16) + 'A') > 0);
  AssertEquals('data too short', 0, Score(['0: ''RIFF'''], 'RIF'));
  AssertEquals('no data', 0, Score(['0: 41'], ''));
  AssertTrue('the second line', Score(['0: 41', '0: 42'], 'B') > 0);
  AssertEquals('no lines', 0, Score([], 'B'));
end;

procedure TTestDetect.Precision;
begin
  AssertEquals('8 bits a byte', 160, Score(['0: 4D 5A'], 'MZ'));
  AssertEquals('half of the values: 1 bit', 10, Score(['0: 00-7F'], 'M'));
  AssertEquals('any byte says nothing', 80, Score(['0: 4D ??'], 'MZ'));
  AssertEquals('the best line', 160, Score(['0: 4D', '0: 4D 5A'], 'MZ'));
end;

procedure TTestDetect.SizeOfData;
const
  RULE = '1: SIZE=5+2*N';
begin
  AssertEquals('as much as 32 bits', 320, Score([RULE], 'x'#2#0#0#0'abcd'));
  AssertEquals('too short', 0, Score([RULE], 'x'#2#0#0#0'abc'));
  AssertEquals('too long', 0, Score([RULE], 'x'#2#0#0#0'abcde'));
  AssertTrue('nothing behind it', Score([RULE], 'x'#0#0#0#0) > 0);
  AssertEquals('no longword', 0, Score([RULE], 'x'#0#0#0));
  AssertEquals('a big one', 0, Score([RULE], 'x'#$FF#$FF#$FF#$FF'ab'));
  AssertEquals('with bytes', 400, Score(['0: ''x''; ' + RULE], 'x'#0#0#0#0));
  AssertEquals('with other bytes', 0, Score([RULE + '; 0: ''y'''], 'x'#0#0#0#0));
end;

procedure TTestDetect.Sources;
const
  ALL: array[TDetectSource] of string = ('', 'file', 'drive', 'image', 'process');
var
  Src: TDetectSource;
begin
  for Src in TDetectSource do
  begin
    FSource := Src;
    AssertTrue(ALL[Src], KindToSource(ALL[Src]) = Src);
    AssertEquals('file ' + ALL[Src], Src = dsFile, Score(['SOURCE=file'], '') > 0);
    AssertEquals('disk ' + ALL[Src], Src = dsDisk, Score(['SOURCE=disk'], '') > 0);
    AssertEquals('image ' + ALL[Src], Src = dsImage, Score(['SOURCE=image'], '') > 0);
    AssertEquals('process ' + ALL[Src], Src = dsProcess, Score(['SOURCE=process'], '') > 0);
    AssertEquals('several ' + ALL[Src], Src in [dsDisk, dsImage], Score(['SOURCE=disk/image'], '') > 0);
    AssertEquals('any but a new window ' + ALL[Src], Src <> dsNone,
      Score(['SOURCE=file/disk/image/process'], '') > 0);
  end;
  FSource := dsDisk;
  AssertEquals('1 of 4: 2 bits', 180, Score(['SOURCE=disk; 0: 4D 5A'], 'MZ'));
  AssertEquals('2 of 4: 1 bit', 170, Score(['0: 4D 5A; SOURCE=disk/image'], 'MZ'));
  AssertEquals('other bytes', 0, Score(['SOURCE=disk; 0: 4D 5A'], 'MY'));
  AssertEquals('other source', 0, Score(['SOURCE=file; 0: 4D 5A'], 'MZ'));
  AssertTrue('the second line', Score(['SOURCE=file', 'SOURCE=Disk'], '') > 0);
end;

procedure TTestDetect.FromAPlace;
begin
  FStart := 2;
  AssertTrue('counted from there', Score(['0: 4D 5A'], 'xxMZ') > 0);
  AssertEquals('not from the first byte', 0, Score(['0: 4D 5A'], 'MZxx'));
  AssertTrue('size from there', Score(['0: SIZE=4+1*N'], 'xx'#1#0#0#0'a') > 0);
  AssertEquals('far behind the data', 0, Score(['0x7FFFFFFFFFFFFFFF: 4D'], 'xxMZ'));
end;

procedure TTestDetect.Matches;

  function Find(const Data, FileName: string; Chosen: Integer): string;
  const
    RULES: array[0..4] of string = ('0: 4D', '0: 4D 5A', '', '0: 4D 5A', '0: 50');
    EXTS: array[0..4] of string = ('', '', 'txt; MZ', '', 'mz');
    REASONS: array[TDetectReason] of string = ('e', 'd', 'c');
  var
    Types: array of TDetectType;
    M: TDetectMatch;
    i: Integer;
  begin
    Types := nil;
    SetLength(Types, Length(RULES));
    for i := 0 to High(Types) do
    begin
      Types[i].Extensions := EXTS[i];
      SetLength(Types[i].Rules, 1);
      if RULES[i] <> '' then
        TextToDetect(RULES[i], Types[i].Rules[0]);
    end;
    FData := Data;
    Result := '';
    for M in DetectMatches(Types, DetectData(Read, dsFile), FileName, Chosen) do
      Result := Result + IntToStr(M.Index) + REASONS[M.Reason] + ' ';
  end;

begin
  AssertEquals('the most precise first, equal ones in order', '1d 3d 0d ', Find('MZ', '', -1));
  AssertEquals('the extension behind them', '1d 3d 0d 2e 4e ', Find('MZ', 'C:\a.mz', -1));
  AssertEquals('by hand before all', '4c 1d 3d 0d 2e ', Find('MZ', 'a.mz', 4));
  AssertEquals('by hand and by the data', '0c 1d 3d ', Find('MZ', '', 0));
  AssertEquals('only the extension', '2e ', Find('??', 'a.TXT', -1));
  AssertEquals('none', '', Find('??', 'a', -1));
end;

procedure TTestDetect.Mistakes;
begin
  Bad('SOURCE=');
  Bad('SOURCE=floppy');
  Bad('SOURCE=disk/');
  Bad('SOURCE=disk 00');
  Bad('SOURCE=disk;');
  Bad('0: SOURCE=disk');
  Bad('0: SIZE=');
  Bad('0: SIZE=5');
  Bad('0: SIZE=5+0*N');
  Bad('0: SIZE=5+2*');
  Bad('0: SIZE=5+2*N 00');
  Bad('0: SIZE=5+2*N;');
  Bad('0: 00 SIZE=5+2*N');
  Bad('');
  Bad('4D 5A');
  Bad('0:');
  Bad('0: ');
  Bad('0: 4');
  Bad('0: 4G');
  Bad('0: 4D5A');
  Bad('0: 4D,5A');
  Bad('0: 39-30');
  Bad('0: 30-');
  Bad('0: 30/');
  Bad('0: ''RIFF');
  Bad('0: ''''');
  Bad('-4: 4D');
  Bad('x: 4D');
  Bad('0: 4D;');
  Bad('0: ?? ??');
  Bad('0: !');
  Bad('0: !??');
  Bad('0: !00-FF');
  Bad('0: 4D/!5A');
  Bad('0: ' + StringOfChar('?', 0) + StringReplace(StringOfChar('x', 257), 'x', '41 ', [rfReplaceAll]));
end;

procedure TTestDetect.InScripts;

  function Options(const Id, Text: string; out Err: string): TScriptOptions;
  var
    L: TStringList;
    Name: string;
  begin
    // another name each time: the options of the last file are kept for a while
    Name := GetTempDir + 'thdetect' + Id + '.ths';
    L := TStringList.Create;
    try
      L.Text := Text;
      L.SaveToFile(Name);
      Result := ScriptGetOptions(Name, Err);
    finally
      L.Free;
      DeleteFile(Name);
    end;
  end;

var
  Err: string;
begin
  AssertEquals('two lines', 2,
    Length(Options('1', 'option detect, "0: ''MZ''"'#13#10'option detect, "0: 50 4B"', Err).Detect));
  AssertEquals('', Err);
  Options('2', 'option detect, "MZ"', Err);
  AssertTrue('a mistake is told: ' + Err, Pos('MZ', Err) > 0);
end;

procedure TTestDetect.EveryScript;
var
  i: Integer;
begin
  AssertTrue('scripts found', Names.Count > 30);
  for i := 0 to Names.Count - 1 do
    AssertTrue(Names[i] + ' says how its format is recognized', Rules[i] <> nil);
end;

function TTestDetect.Known(const Sample: string): string;
var
  F: TFileStream;
  i, j, n: Integer;
  Scores: array of Integer;
begin
  F := TFileStream.Create(SAMPLES + Sample, fmOpenRead or fmShareDenyNone);
  try
    SetLength(FData, F.Size);
    F.ReadBuffer(FData[1], F.Size);
  finally
    F.Free;
  end;
  Scores := nil;
  SetLength(Scores, Names.Count);
  for i := 0 to Names.Count - 1 do
    Scores[i] := DetectScore(Rules[i], DetectData(Read, dsFile));
  Result := '';
  repeat
    n := -1;
    for j := 0 to High(Scores) do
      if (Scores[j] > 0) and ((n < 0) or (Scores[j] > Scores[n])) then
        n := j;
    if n < 0 then
      Exit;
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Names[n];
    Scores[n] := 0;
  until False;
end;

procedure TTestDetect.EverySample;
var
  R: TSearchRec;
  Name, Found: string;
begin
  AssertEquals(0, FindFirst(SAMPLES + '*.bin', faAnyFile, R));
  try
    repeat
      Name := Copy(R.Name, 1, Pos('.', R.Name) - 1);
      Found := Known(R.Name);
      // two scripts read these boot sectors
      AssertTrue(R.Name + ' is taken for: ' + Found, (Found = Name) or
        (AnsiMatchStr(Found, ['fat, fatdir', 'ntfs, ntfs files']) and
        AnsiContainsStr(Found, Name)) or
        // cut off before the signature at its end
        ((Pos('.short.', R.Name) > 0) and ((Found = '') or AnsiContainsStr(Found, Name))));
    until FindNext(R) <> 0;
  finally
    FindClose(R);
  end;
end;

procedure TTestDetect.SimilarFormats;
begin
  // the same signature CA FE BA BE
  AssertEquals('java', Known('java.bin'));
  AssertEquals('mach-o', Known('mach-o.universal.bin'));
  // 55 AA at 510 in all of them
  AssertEquals('mbr', Known('mbr.bin'));
  // only the third entry is used
  FillChar(FData[447], 64, 0);
  FData[483] := #7;
  AssertTrue('first entry empty', DetectScore(Rules[Names.IndexOf('mbr')], DetectData(Read, dsFile)) > 0);
  FData[483] := #0;
  AssertEquals('no entries', 0, DetectScore(Rules[Names.IndexOf('mbr')], DetectData(Read, dsFile)));
  // its mbr is only there for old programs
  AssertEquals('gpt', Known('gpt.bin'));
  AssertEquals('fat, fatdir', Known('fat.bin'));
  AssertEquals('exfat', Known('exfat.bin'));
  AssertEquals('ntfs, ntfs files', Known('ntfs.bin'));
  // an old tar has digits and blanks at these places, a text as well
  FData := StringOfChar(' ', 1024);
  AssertEquals('text', 0, DetectScore(Rules[Names.IndexOf('tar')], DetectData(Read, dsFile)));
end;

initialization
  SCRIPTS := ExtractFilePath(ParamStr(0)) + '..\..\runtime\scripts\Structure Viewer\';
  SAMPLES := ExtractFilePath(ParamStr(0)) + '..\struct\';
  RegisterTest(TTestDetect);

finalization
  Names.Free;

end.
