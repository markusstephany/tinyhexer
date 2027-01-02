(*
  Tiny Hexer - unit tests: own files, character sets
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcDataFile;

{$mode delphi}{$H+}

interface

uses
  SysUtils, Classes, fpcunit, testregistry, fpjson, uDataFile;

type
  TTestDataFile = class(TTestCase)
  private
    FFile: string;
    procedure Put(const Data: string);
    function Error(const Data: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Form;
    procedure Refused;
    procedure Members;
    procedure CharTable;
    procedure CharTableDamaged;
  end;

  TTestCharTables = class(TTestCase)
  published
    procedure BothWays;
    procedure KnownBytes;
    procedure List;
    procedure Convert;
    procedure Cases;
    procedure FirstCounts;
    procedure RegExpBytes;
  end;

implementation

uses
  Windows, THHexEditor, THCharsets, THCharTables, THAnsiText, uCustomTable, uDataConv, uRegExpHelper, uUtils;

procedure TTestDataFile.SetUp;
begin
  FFile := GetTempDir + 'th_datafile.tmp';
end;

procedure TTestDataFile.TearDown;
begin
  SysUtils.DeleteFile(FFile);
end;

procedure TTestDataFile.Put(const Data: string);
begin
  with TFileStream.Create(FFile, fmCreate) do
  try
    if Data <> '' then
      WriteBuffer(Data[1], Length(Data));
  finally
    Free;
  end;
end;

// without the name of the file
function TTestDataFile.Error(const Data: string): string;
begin
  Put(Data);
  try
    TDataFile.Load(FFile, 'thing').Free;
    Result := '';
  except
    on E: EDataFile do
      Result := StringReplace(E.Message, '"' + FFile + '"', 'F', []);
  end;
end;

procedure TTestDataFile.Form;
var
  D: TDataFile;
  S: TStringList;
  Name: string;
begin
  // not as a constant, the compiler would convert it
  Name := 'a"\';
  Name := Name + Chr($C3) + Chr($A4);
  D := TDataFile.Create('thing');
  try
    D.Root.Add('name', Name);
    D.Root.Add('empty', TJSONArray.Create);
    D.Root.Add('list', TJSONArray.Create([1, 2]));
    D.Root.Add('objects', TJSONArray.Create([TJSONObject.Create(['x', True])]));
    D.Save(FFile);
  finally
    D.Free;
  end;
  S := TStringList.Create;
  try
    S.LoadFromFile(FFile);
    AssertEquals('{'#13#10'  "TinyHexer": "thing",'#13#10'  "version": 1,'#13#10 +
      '  "name": "a\"\\'#$C3#$A4'",'#13#10'  "empty": [],'#13#10'  "list": [1, 2],'#13#10 +
      '  "objects": ['#13#10'    {'#13#10'      "x": true'#13#10'    }'#13#10'  ]'#13#10'}'#13#10,
      S.Text);
  finally
    S.Free;
  end;
  D := TDataFile.Load(FFile, 'thing');
  try
    AssertEquals(Name, D.Text(D.Root, 'name'));
    AssertEquals(2, D.NumberAt(D.List(D.Root, 'list'), 1, 'list'));
  finally
    D.Free;
  end;
end;

procedure TTestDataFile.Refused;
const
  OTHER = 'F is not a thing of Tiny Hexer.';
begin
  AssertEquals('empty', OTHER, Error(''));
  AssertEquals('text', OTHER, Error('C:\a.bin'#13#10));
  AssertEquals('list', OTHER, Error('[1]'));
  AssertEquals('cut', OTHER, Error('{"TinyHexer":"thing","version":1'));
  AssertEquals('no kind', OTHER, Error('{"version":1}'));
  AssertEquals('other kind', OTHER, Error('{"TinyHexer":"thong","version":1}'));
  AssertEquals('very deep', OTHER, Error('{"TinyHexer":"thing","a":' + StringOfChar('[', 1000000)));
  AssertEquals('version', 'F is damaged: "version" is missing or wrong.', Error('{"TinyHexer":"thing"}'));
  AssertEquals('newer', 'F was saved by a newer version of Tiny Hexer.',
    Error('{"TinyHexer":"thing","version":2}'));
  AssertEquals('good', '', Error('{"TinyHexer":"thing","version":1}'));
  AssertEquals('byte order mark', '', Error(#$EF#$BB#$BF' {"version":1,"TinyHexer":"thing"}'));
  AssertEquals('brackets in a text', '',
    Error('{"TinyHexer":"thing","version":1,"a":"\"' + StringOfChar('[', 100) + '"}'));
end;

procedure TTestDataFile.Members;
var
  D: TDataFile;

  procedure Bad(const Name: string; Which: Integer);
  begin
    try
      case Which of
        0: D.Text(D.Root, 'n');
        1: D.Text(D.Root, 'missing');
        2: D.Flag(D.Root, 't', False);
        3: D.List(D.Root, 't');
        4: D.NumberAt(D.List(D.Root, 'l'), 1, 'l');
        5: D.NumberAt(D.List(D.Root, 'l'), 5, 'l');
        6: D.TextAt(D.List(D.Root, 'l'), 0, 'l');
        7: D.ObjectAt(D.List(D.Root, 'l'), 0, 'l');
        8: D.Section(D.Root, 'l');
      end;
    except
      on EDataFile do
        Exit;
    end;
    Fail(Name);
  end;

var
  i: Integer;
begin
  Put('{"TinyHexer":"thing","version":1,"n":5,"t":"x","l":[1,2.5]}');
  D := TDataFile.Load(FFile, 'thing');
  try
    for i := 0 to 8 do
      Bad(IntToStr(i), i);
    AssertEquals('default', 'y', D.Text(D.Root, 'missing', 'y'));
    AssertTrue('default flag', D.Flag(D.Root, 'missing', True));
  finally
    D.Free;
  end;
end;

procedure TTestDataFile.CharTable;
var
  T: TTHCharTable;
begin
  SaveCharTable(TH_CHARS_MAC, FFile);
  T := LoadCharTable(FFile);
  AssertTrue(CompareMem(@T, @TH_CHARS_MAC, SizeOf(T)));
end;

procedure TTestDataFile.CharTableDamaged;
var
  S: TStringList;
  i: Integer;
begin
  SaveCharTable(TH_CHARS_MAC, FFile);
  S := TStringList.Create;
  try
    S.LoadFromFile(FFile);
    i := S.IndexOf('    "41": "A",');
    AssertTrue(S[4], i > 0);
    S[i] := '    "41": "AB",';
    S.SaveToFile(FFile);
  finally
    S.Free;
  end;
  try
    LoadCharTable(FFile);
  except
    on E: EDataFile do
    begin
      AssertTrue(E.Message, Pos('"41"', E.Message) > 0);
      Exit;
    end;
  end;
  Fail('loaded');
end;

{ TTestCharTables }

// every byte has a character of its own there
procedure TTestCharTables.BothWays;
var
  k: Integer;
  i: Integer;
  b: Byte;
begin
  for k in [CHARSET_MAC, CHARSET_EBCDIC, CHARSET_DOS] do
    with CharsetById(k) do
      for i := 0 to 255 do
        AssertTrue(Format('%s %d', [Name, i]), CharToByte(ByteToChar(i), b) and (b = i));
end;

// independent of the ansi code page of the system
procedure TTestCharTables.KnownBytes;
var
  b: Byte;
begin
  AssertEquals('mac not equal', $2260, Ord(csMac.ByteToChar($AD)));
  AssertEquals('mac bullet', $2022, Ord(csMac.ByteToChar($A5)));
  AssertEquals('mac euro', $20AC, Ord(csMac.ByteToChar($DB)));
  AssertEquals('ebcdic A', Ord('A'), Ord(csEbcdic.ByteToChar($C1)));
  AssertEquals('ebcdic [', Ord('['), Ord(csEbcdic.ByteToChar($4A)));
  AssertFalse('no line in mac', csMac.CharToByte(#$2500, b));
  if GetOEMCP = 850 then
  begin
    AssertEquals('dos line', $2500, Ord(csDos.ByteToChar($C4)));
    AssertTrue(csDos.CharToByte(#$2500, b) and (b = $C4));
    AssertFalse('no control character for a bullet', csDos.CharToByte(#$2022, b));
  end;
end;

// the list: numbers for scripts and settings, places for menus and dialogs
procedure TTestCharTables.List;
var
  i, k: Integer;
  c: TTHCharset;
begin
  for i := 0 to CharsetCount - 1 do
  begin
    c := CharsetAt(i);
    AssertTrue(c.Name, CharsetById(c.Id) = c);
    AssertEquals(c.Name, i, CharsetIndex(c));
    AssertTrue('a name of its own', (c.Name <> '') and (c.ShortName <> ''));
    for k := 0 to i - 1 do
      AssertFalse(c.Name, SameText(c.Name, CharsetAt(k).Name) or
        SameText(c.ShortName, CharsetAt(k).ShortName));
    AssertTrue(CharsetOfArg(c.Name, c) and (c = CharsetAt(i)));
    AssertTrue(CharsetOfArg(c.ShortName, c) and (c = CharsetAt(i)));
    AssertTrue(CharsetOfArg(IntToStr(c.Id), c) and (c = CharsetAt(i)));
    AssertEquals('settings', i, SaveToCharset(CharsetToSave(i, False), False));
    AssertEquals('settings', i + 1, SaveToCharset(CharsetToSave(i + 1, True), True));
  end;
  AssertEquals('as in the editor', 0, SaveToCharset(CharsetToSave(0, True), True));
  AssertTrue(IndexToCharset(0, True) = nil);
  AssertTrue('without an editor', ResolveCharset(nil, nil) = csAnsi);
  AssertNull(CharsetById(77));
  AssertFalse(CharsetOfArg('klingon', c));
end;

procedure TTestCharTables.Convert;
var
  S: string;
begin
  // a, not equal, umlaut; the ansi code page has not the second one
  S := TextConvert(#$61#$AD#$8A, 3, csMac, csUtf16BE);
  AssertEquals('0061226000E4', StrBin2Hex(S, False));
  AssertEquals('61AD8A', StrBin2Hex(TextConvert(PChar(S), 6, csUtf16BE,
    csMac), False));
  if GetACP = 1252 then
    AssertEquals('613FE4', StrBin2Hex(TextConvert(#$61#$AD#$8A, 3, csMac,
      csAnsi), False));
  // the question mark of the target
  AssertEquals('816F', StrBin2Hex(TextConvert(#$61#$AD, 2, csMac,
    csEbcdic), False));
end;

procedure TTestCharTables.Cases;
begin
  // ebcdic: a 81, A C1; mac: ae ligature BE, AE
  AssertEquals($81, csEbcdic.ByteInCase($C1, False));
  AssertEquals($C1, csEbcdic.ByteInCase($81, True));
  AssertEquals($BE, csMac.ByteInCase($AE, False));
  AssertEquals('no letter', $AD, csMac.ByteInCase($AD, True));
end;

procedure TTestCharTables.FirstCounts;
var
  Before: TTHCharTable;
  b: Byte;
begin
  Before := THCustomChars;
  try
    THCustomChars := TH_CHARS_MAC;
    THCustomChars[$42] := Ord('A');
    AssertTrue(csCustom.CharToByte('A', b));
    AssertEquals($41, b);
    AssertFalse('no B any more', csCustom.CharToByte('B', b));
    THCustomChars[$41] := $2500;
    AssertTrue(csCustom.CharToByte('A', b));
    AssertEquals($42, b);
  finally
    THCustomChars := Before;
  end;
end;

// every byte of the data can be matched, also one without an ansi character
procedure TTestCharTables.RegExpBytes;
var
  i: Integer;
  k: TTHCharset;
  ToData, FromData: TRegExpBytes;
  c: Char;
begin
  for i := 0 to CharsetCount - 1 do
  begin
    k := CharsetAt(i);
    if k.AllChars then
      Continue;
    GetRegExpBytes(k, ToData, FromData);
    for c := #0 to #255 do
      AssertTrue(Format('%d %d', [k.Id, Ord(c)]), FromData[ToData[c]] = c);
    if k <> csCustom then
      AssertEquals('letter', 'a', FromData[k.TextToBytes('a')[1]]);
  end;
  GetRegExpBytes(csMac, ToData, FromData);
  AssertEquals('a character only mac has', FromData[#$AD], TextToRegExp(#$E2#$89#$A0, csMac));
  AssertEquals('ansi', '\w[a-z]+', TextToRegExp('\w[a-z]+', csEbcdic));
  for i := 0 to CharsetCount - 1 do
  try
    k := CharsetAt(i);
    if k.AllChars or (k = csCustom) then
      Continue;
    TextToRegExp('a'#$D0#$96'b', k);
    Fail('no error: ' + k.Name);
  except
    on E: EAssertionFailedError do
      raise;
    on E: Exception do
      AssertTrue(E.Message, Pos('"'#$D0#$96'"', E.Message) > 0);
  end;
end;

initialization
  RegisterTests([TTestDataFile, TTestCharTables]);

end.
