(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)


{ the modules of the program: the list that runs them (uModules) and what they
  add to scripts }
unit tcModules;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpcunit, testregistry, uModules, uPlugins, uScript;

type
  TTestModules = class(TTestCase)
  private
    FList: TModules;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure InOrderAndBack;
    procedure DuplicateRefused;
    procedure FailedStartNotUsed;
    procedure ErrorStaysInModule;
    procedure CancelIsNoError;
    procedure EventIsNoRequest;
    procedure EditorOnlyIfGiven;
    procedure StopsOnce;
  end;

  TTestModuleFuncs = class(TTestCase)
  private
    FScript: TScript;
    FFile: string;
    procedure Put(const Data: RawByteString);
    // the value of an expression; F stands for the name of the file
    function Eval(const Expr: string): string;
    function ErrorOf(const Expr: string): string;
    // the lines with a value: position:length:text
    function Strings(const Args: string): string;
    procedure CancelNow(const Max, Current: Int64);
    procedure CancelLater(const Max, Current: Int64);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Checksums;
    procedure ChecksumOfPart;
    procedure ChecksumLargeFile;
    procedure ChecksumErrors;
    procedure DataValues;
    procedure DataValuesInvalid;
    procedure DataValueConstants;
    procedure ExtractAnsi;
    procedure ExtractStartChars;
    procedure ExtractPages;
    procedure ExtractSorted;
    procedure ExtractWide;
    procedure ExtractWideOther;
    procedure ExtractBoth;
    procedure ExtractCancelKeeps;
    procedure ExtractEscapes;
    procedure ExtractErrors;
    procedure ExtractOwnCharacters;
    procedure ExtractNothing;
    procedure ExtractRange;
    procedure ExtractFromEditor;
    procedure ExtractCutText;
    procedure ExtractCancel;
    procedure CharsetNames;
  end;

implementation

uses
  Forms, THHexEditor, THFileGate, THDataTypes, uAllModules, uExtractStrings, uPermit, uCmdEffect;

var
  Told: string;

type
  TModA = class(TModule)
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
    procedure LoadSettings; override;
  end;

  TModB = class(TModA)
    class function Name: string; override;
  end;

  TModBroken = class(TModule)
    class function Name: string; override;
    procedure Start; override;
  end;

  TModFails = class(TModule)
    class function Name: string; override;
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
  end;

class function TModA.Name: string;
begin
  Result := 'a';
end;

procedure TModA.Start;
begin
  Told := Told + Name + '+ ';
end;

procedure TModA.Stop;
begin
  Told := Told + Name + '- ';
end;

procedure TModA.LoadSettings;
begin
  Told := Told + Name + 'l ';
end;

procedure TModA.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  Told := Told + Name + IntToStr(Ord(AEvent));
  if Editor <> nil then
    Told := Told + 'e';
  if InEventOf(akAi) then
    // told, not asked for
    Told := Told + '!';
  Told := Told + ' ';
end;

class function TModB.Name: string;
begin
  Result := 'b';
end;

class function TModBroken.Name: string;
begin
  Result := 'broken';
end;

procedure TModBroken.Start;
begin
  raise Exception.Create('cannot start');
end;

class function TModFails.Name: string;
begin
  Result := 'fails';
end;

procedure TModFails.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  // an actor left behind is taken away, too
  PushActor(akUser);
  if AEvent = meClosing then
    Abort;
  raise Exception.Create('cannot do it');
end;

{ TTestModules }

procedure TTestModules.SetUp;
begin
  Told := '';
  FList := TModules.Create;
end;

procedure TTestModules.TearDown;
begin
  FreeAndNil(FList);
end;

procedure TTestModules.InOrderAndBack;
begin
  FList.Add(TModA);
  FList.Add(TModB);
  FList.Tell(meTheme);
  AssertEquals('nothing before the start', '', Told);
  FList.Start;
  FList.Start;
  FList.LoadSettings;
  FList.Stop;
  AssertEquals('a+ b+ al bl b- a- ', Told);
end;

procedure TTestModules.DuplicateRefused;
begin
  FList.Add(TModA);
  try
    FList.Add(TModA);
  except
    on E: Exception do
    begin
      AssertEquals('module a is registered twice', E.Message);
      Exit;
    end;
  end;
  Fail('taken twice');
end;

procedure TTestModules.FailedStartNotUsed;
begin
  FList.Add(TModBroken);
  FList.Add(TModA);
  FList.Start;
  AssertEquals('a', FList.Names);
end;

procedure TTestModules.ErrorStaysInModule;
var
  Depth: Integer;
begin
  FList.Add(TModFails);
  FList.Add(TModA);
  FList.Start;
  Told := '';
  Depth := ActorDepth;
  FList.Tell(meEditorOpened);
  AssertEquals('the next one is told', 'a0! ', Told);
  AssertEquals('actors', Depth, ActorDepth);
end;

procedure TTestModules.CancelIsNoError;
begin
  FList.Add(TModFails);
  FList.Add(TModA);
  FList.Start;
  Told := '';
  FList.Tell(meClosing);
  AssertEquals(Format('a%d! ', [Ord(meClosing)]), Told);
end;

// what a module does because of an event of an ai tool is not asked for
procedure TTestModules.EventIsNoRequest;
begin
  FList.Add(TModA);
  FList.Start;
  Told := '';
  PushActor(akAi);
  try
    FList.Tell(meEditorOpened);
  finally
    PopActor;
  end;
  AssertEquals('a0! ', Told);
end;

procedure TTestModules.EditorOnlyIfGiven;
var
  E: TCustomTHHexEditor;
begin
  FList.Add(TModA);
  FList.Start;
  Told := '';
  E := TCustomTHHexEditor.Create(nil);
  try
    FList.Tell(meLoadSave, E);
    FList.Tell(meTheme);
  finally
    E.Free;
  end;
  AssertEquals(Format('a%de! a%d! ', [Ord(meLoadSave), Ord(meTheme)]), Told);
end;

procedure TTestModules.StopsOnce;
begin
  FList.Add(TModA);
  FList.Start;
  FList.Stop;
  FList.Stop;
  FList.Tell(meTheme);
  AssertEquals('a+ a- ', Told);
end;

{ TTestModuleFuncs }

procedure TTestModuleFuncs.SetUp;
begin
  FFile := GetTempDir + 'th_modules_test.bin';
  FScript := TScript.Create;
  Modules.Start;
  Modules.AddFunctions(FScript);
end;

procedure TTestModuleFuncs.TearDown;
begin
  FreeAndNil(FScript);
  Modules.Stop;
  SysUtils.DeleteFile(FFile);
end;

procedure TTestModuleFuncs.Put(const Data: RawByteString);
begin
  WriteFileAtomic(FFile, Data);
end;

function TTestModuleFuncs.Eval(const Expr: string): string;
begin
  FScript.LoadFromString('var r text'#10'def F "' + StringReplace(FFile, '\', '\\',
    [rfReplaceAll]) + '"'#10'r = ' + Expr, 'unittest');
  try
    FScript.Run;
  except
    FScript.RaiseScriptError;
    raise;
  end;
  Result := FScript.TextVarValue(FScript.LastAssignment);
end;

function TTestModuleFuncs.ErrorOf(const Expr: string): string;
begin
  Result := '';
  try
    Eval(Expr);
  except
    on E: Exception do
      // without line and number
      Result := Copy(E.Message, Pos(': ', E.Message) + 2, MaxInt);
  end;
end;

function TTestModuleFuncs.Strings(const Args: string): string;
begin
  Result := Eval('EXTRACTSTRINGS(F, ' + Args + ')');
  Result := StringReplace(StringReplace(Result, #9, ':', [rfReplaceAll]), #13#10, '|',
    [rfReplaceAll]);
end;

procedure TTestModuleFuncs.CancelNow(const Max, Current: Int64);
begin
  Abort;
end;

procedure TTestModuleFuncs.Checksums;
begin
  Put('123456789');
  AssertEquals('4B37', Eval('FILECHECKSUM("CRC16", F)'));
  AssertEquals('CBF43926', Eval('FILECHECKSUM("crc32", F)'));
  AssertEquals('25F9E794323B453885F5181F1B624D0B', Eval('FILECHECKSUM("MD5", F)'));
  // $31 + ... + $39 = $1DD
  AssertEquals('DD', Eval('FILECHECKSUM("sum8", F)'));
  AssertEquals('sum8 of a part', '69', Eval('FILECHECKSUM("SUM8", F, 3, 2)'));
  Put('');
  AssertEquals('empty', '00', Eval('FILECHECKSUM("SUM8", F)'));
  AssertEquals('empty', 'D41D8CD98F00B204E9800998ECF8427E', Eval('FILECHECKSUM("MD5", F)'));
  AssertEquals('empty', '00000000', Eval('FILECHECKSUM("CRC32", F)'));
  AssertEquals('empty', 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855',
    Eval('FILECHECKSUM("SHA256", F)'));
  Put('abc');
  AssertEquals('BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD',
    Eval('FILECHECKSUM("SHA256", F)'));
end;

procedure TTestModuleFuncs.ChecksumOfPart;
begin
  Put('xx123456789yy');
  AssertEquals('part', 'CBF43926', Eval('FILECHECKSUM("CRC32", F, 2, 9)'));
  Put('xx123456789');
  AssertEquals('to the end', 'CBF43926', Eval('FILECHECKSUM("CRC32", F, 2, -1)'));
  AssertEquals('without count', 'CBF43926', Eval('FILECHECKSUM("CRC32", F, 2)'));
  Put('123456789');
  AssertEquals('start -1', 'CBF43926', Eval('FILECHECKSUM("CRC32", F, -1, -1)'));
end;

procedure TTestModuleFuncs.DataValues;
const
  G = '{00112233-4455-6677-8899-AABBCCDDEEFF}';
var
  Bytes: string;
begin
  AssertEquals('1601-01-01 00:00:00 UTC', Eval('DATA2VALUE(DATA2TEXT(SIGQWORD(0)), "filetime")'));
  AssertEquals('2009-02-13 23:31:30 UTC', Eval('DATA2VALUE(DATA2TEXT(LONGWORD(1234567890)), "unix32")'));
  AssertEquals('big endian', '2009-02-13 23:31:30 UTC',
    Eval('DATA2VALUEBE(DATA2TEXTBE(LONGWORD(1234567890)), "unix32")'));
  AssertEquals('-2', Eval('DATA2VALUE(DATA2TEXT(SIGWORD(-2)), "s16")'));
  // the first three fields of a guid are numbers, the others have no byte order
  Bytes := Eval('VALUE2DATABE("' + G + '", "guid")');
  AssertEquals(#$00#$11#$22#$33#$44#$55#$66#$77#$88#$99#$AA#$BB#$CC#$DD#$EE#$FF, Bytes);
  AssertEquals(#$33#$22#$11#$00#$55#$44#$77#$66, Copy(Eval('VALUE2DATA("' + G + '", "guid")'), 1, 8));
  AssertEquals(G, Eval('DATA2VALUEBE(VALUE2DATABE("' + G + '", "guid"), "guid")'));
  AssertEquals(#$01#$02, Eval('VALUE2DATABE("258", "u16")'));
end;

procedure TTestModuleFuncs.DataValuesInvalid;
const
  NO_VALUE = 'Not a valid value of the data type "%s"';
var
  i: Integer;
  T: TDataType;
begin
  AssertEquals('Unknown data type: "date"', ErrorOf('DATA2VALUE("", "date")'));
  AssertEquals('also with a text for invalid values', 'Unknown data type: "date"',
    ErrorOf('DATA2VALUE("", "date", "")'));
  AssertEquals('too short', Format(NO_VALUE, ['u32']), ErrorOf('DATA2VALUE("abc", "u32")'));
  AssertEquals('too long', Format(NO_VALUE, ['u8']), ErrorOf('DATA2VALUE("ab", "u8")'));
  AssertEquals('no date', Format(NO_VALUE, ['dostime']),
    ErrorOf('DATA2VALUE(DATA2TEXT(LONGWORD(0)), "dostime")'));
  AssertEquals('none', Eval('DATA2VALUE(DATA2TEXT(LONGWORD(0)), "dostime", "none")'));
  AssertEquals('', Eval('DATA2VALUE("", "u32", "")'));
  AssertEquals('too large', Format(NO_VALUE, ['u8']), ErrorOf('VALUE2DATA("256", "u8")'));
  for i := 0 to DataTypeCount - 1 do
  begin
    T := DataTypes(i);
    AssertEquals(T.Id, '?', Eval('VALUE2DATA("no value", "' + T.Id + '", "?")'));
    AssertEquals(T.Id + ' empty', '?', Eval('VALUE2DATA("", "' + T.Id + '", "?")'));
    AssertEquals(T.Id, Format(NO_VALUE, [T.Id]), ErrorOf('VALUE2DATA("no value", "' + T.Id + '")'));
  end;
end;

// each type has its constant <ID>_VALUE for scripts
procedure TTestModuleFuncs.DataValueConstants;
var
  L: TStringList;
  S: string;
  i, n: Integer;
begin
  L := TStringList.Create;
  try
    L.LoadFromFile(ExtractFilePath(ParamStr(0)) + '..\..\runtime\scripts\inc\def.ths');
    for i := 0 to DataTypeCount - 1 do
    begin
      S := DataTypes(i).Id;
      AssertTrue(S, L.IndexOf('DEF ' + UpperCase(S) + '_VALUE "' + S + '"') >= 0);
    end;
    n := 0;
    for S in L do
      if (Copy(S, 1, 4) = 'DEF ') and (Pos('_VALUE "', S) > 0) then
        Inc(n);
    AssertEquals('none without a type', DataTypeCount, n);
  finally
    L.Free;
  end;
end;

// more than one block
procedure TTestModuleFuncs.ChecksumLargeFile;
begin
  Put(StringOfChar('a', 1000000));
  AssertEquals('DC25BFBC', Eval('FILECHECKSUM("CRC32", F)'));
  AssertEquals('7707D6AE4E027C70EEA2A935C2296F21', Eval('FILECHECKSUM("MD5", F)'));
end;

procedure TTestModuleFuncs.ChecksumErrors;
begin
  Put('123');
  AssertEquals('Unknown kind of checksum: SHA1', ErrorOf('FILECHECKSUM("SHA1", F)'));
  AssertEquals('too few data', 'This part is not in the data: start 0, count 4',
    ErrorOf('FILECHECKSUM("CRC32", F, 0, 4)'));
  AssertEquals('00000000', Eval('FILECHECKSUM("CRC32", F, 3)'));
  AssertEquals('00000000', Eval('FILECHECKSUM("CRC32", F, 3, 0)'));
  AssertEquals('behind the end', 'This part is not in the data: start 4, count -1',
    ErrorOf('FILECHECKSUM("CRC32", F, 4)'));
  AssertTrue('no data behind the end', ErrorOf('FILECHECKSUM("CRC32", F, 4, 0)') <> '');
  AssertTrue('start', ErrorOf('FILECHECKSUM("CRC32", F, -2, 1)') <> '');
  AssertTrue('count', ErrorOf('FILECHECKSUM("CRC32", F, 0, -2)') <> '');
  AssertTrue('no file', ErrorOf('FILECHECKSUM("CRC32", F+"x")') <> '');
end;

procedure TTestModuleFuncs.ExtractAnsi;
begin
  Put(#1#2'abcd'#0'ab'#0'xbcde'#$E4#$FF'end!');
  AssertEquals('2:4:abcd|11:4:bcde|', Strings('1, 4, "abcdefn"'));
  // the list is text, the data are bytes of the code page
  AssertEquals('2:4:abcd|11:5:bcdeä|', Strings('"ansi", 4, "abcdeä"'));
  AssertEquals('defaults', '2:4:abcd|10:5:xbcde|17:4:end!|', Strings('1'));
end;

procedure TTestModuleFuncs.ExtractStartChars;
begin
  Put('123abc123');
  AssertEquals('3:6:abc123|', Strings('1, 3, "abc123", "abc"'));
  AssertEquals('0:9:123abc123|', Strings('1, 3, "abc123", ""'));
end;

procedure TTestModuleFuncs.ExtractPages;
begin
  Put('aaa'#0'bbb'#0'ccc'#0);
  AssertEquals('first', '0:3:aaa|4:3:bbb|', Strings('1, 3, "abc", "", 0, -1, 2'));
  AssertEquals('rest', '8:3:ccc|', Strings('1, 3, "abc", "", 7, -1, 2'));
end;

procedure TTestModuleFuncs.ExtractRange;
begin
  Put('aaaa'#0'bbbb'#0'cccc');
  AssertEquals('6:3:bbb|', Strings('1, 3, "abc", "", 6, 5'));
  AssertEquals('behind the end', '10:4:cccc|', Strings('1, 3, "abc", "", 9, 500'));
  AssertEquals('start behind the end', '', Strings('1, 3, "abc", "", 100, -1'));
  AssertEquals('nothing', '', Strings('1, 3, "abc", "", 0, 0'));
end;

procedure TTestModuleFuncs.ExtractSorted;
begin
  Put('ccc'#0'aaa'#0'bbb'#0'aab');
  AssertEquals('4:3:aaa|12:3:aab|8:3:bbb|0:3:ccc|', Strings('1, 3, "abc", "", 0, -1, 9, 1'));
  AssertEquals('the first two', '4:3:aaa|0:3:ccc|', Strings('1, 3, "abc", "", 0, -1, 2, 1'));
end;

procedure TTestModuleFuncs.ExtractWide;
begin
  Put('a'#0'b'#0'c'#0#0#0'a'#0'b'#0'x');
  AssertEquals('le', '0:6:abc|', Strings('6, 3, "abc"'));
  AssertEquals('le, 2', '0:6:abc|8:4:ab|', Strings('"utf16", 2, "abc"'));
  Put(#0'a'#0'b'#0'c');
  AssertEquals('be', '0:6:abc|', Strings('"utf16", 3, "abc"'));
  Put(#1'a'#0'b'#0'c'#0#1#0'a'#0'b'#0'c');
  AssertEquals('le at 1, be at 8', '1:6:abc|8:6:abc|', Strings('"utf16", 3, "abc"'));
  // zeros on both sides: the even offset
  Put(#0#0'a'#0'b'#0'c'#0#0#0);
  AssertEquals('le between zeros', '2:6:abc|', Strings('"utf16", 3, "abc"'));
  Put(#0#0#0'a'#0'b'#0'c'#0#0);
  AssertEquals('be between zeros', '2:6:abc|', Strings('"utf16", 3, "abc"'));
end;

// not only latin-1: the byte order with accepted characters
procedure TTestModuleFuncs.ExtractWideOther;
begin
  Put(#$16#$04#$17#$04#$18#$04#1#1#$04#$16#$04#$17#$04#$18);
  AssertEquals('0:6:ЖЗИ|8:6:ЖЗИ|', Strings('"utf16", 3, "ЖЗИ"'));
  AssertEquals('0:6:ЖЗИ|8:6:ЖЗИ|', Strings('"utf16", 3, "?X0416?X0417?X0418"'));
  AssertEquals('Cannot convert Ж', ErrorOf('EXTRACTSTRINGS(F, "ansi", 3, "aЖ")'));
  // ascii has no euro sign; with ascii+utf16 it counts for the utf-16 part
  AssertEquals('ascii', 'Cannot convert €', ErrorOf('EXTRACTSTRINGS(F, "ascii", 3, "a€")'));
  AssertEquals('ascii escaped', 'Cannot convert ?X20AC', ErrorOf('EXTRACTSTRINGS(F, "ascii", 3, "a?X20AC")'));
  Put('ab'#0#$AC#$20'c'#0'd'#0);
  AssertEquals('both', '3:6:€cd|', Strings('"ascii+utf16", 3, "a€cd"'));
end;

procedure TTestModuleFuncs.ExtractBoth;
begin
  Put('texts'#0'w'#0'i'#0'd'#0'e'#0#0#0'more'#0);
  AssertEquals('0:5:texts|6:8:wide|16:4:more|', Strings('"ascii+utf16"'));
  Put('text'#0'w'#0'i'#0'd'#0'e'#0#0#0'more'#0);
  AssertEquals('at an odd offset', '0:4:text|5:8:wide|15:4:more|', Strings('"ascii+utf16"'));
  Put('texts'#0'w'#0'i'#0'd'#0'e'#0#0#0'more'#0);
  AssertEquals('stopped', '0:5:texts|6:8:wide|', Strings('"ascii+utf16", 4, "a?X0062cdefghijklmnopqrstuvwxy", "", 0, -1, 2'));
  Put(#$E4#$E4#$E4#$E4#0'a'#0#$E4#0'a'#0'b');
  AssertEquals('ä only in utf-16', '4:8:aäab|', Strings('"ascii+utf16", 4, "abä"'));
end;

procedure TTestModuleFuncs.ExtractCancelKeeps;
var
  M: TStringStream;
  Found: TFoundStrings;
begin
  M := TStringStream.Create('abcdefgh' + StringOfChar(#0, 70000) + 'more');
  Found := nil;
  try
    try
      ExtractStrings(M, DefExtractParams, Found, CancelLater);
      Fail('not cancelled');
    except
      on EAbort do;
    end;
    AssertEquals(1, Length(Found));
  finally
    M.Free;
  end;
end;

procedure TTestModuleFuncs.CancelLater(const Max, Current: Int64);
begin
  if Current > 0 then
    Abort;
end;

procedure TTestModuleFuncs.ExtractEscapes;
begin
  Put('a?b c'#9#10'A');
  AssertEquals('0:8:a?b c  A|', Strings('1, 3, "abc?QM?SP?HT?LF?X0041"'));
end;

procedure TTestModuleFuncs.ExtractErrors;
begin
  Put('abc');
  AssertEquals('Unknown character set: 9', ErrorOf('EXTRACTSTRINGS(F, 9, 3, "abc")'));
  AssertEquals('Unknown character set: x', ErrorOf('EXTRACTSTRINGS(F, "x")'));
  AssertEquals('Invalid escape: ?ZZ', ErrorOf('EXTRACTSTRINGS(F, 1, 3, "?ZZ")'));
  AssertEquals('Invalid escape: ?X00G1', ErrorOf('EXTRACTSTRINGS(F, 1, 3, "?X00G1")'));
end;

// an empty file was a division by zero
// accepted characters that windows ansi does not have, or only it
procedure TTestModuleFuncs.ExtractOwnCharacters;

  function Offsets(const AData, AChars, ACharset: string): string;
  var
    P: TExtractParams;
    M: TStringStream;
    F: TFoundString;
  begin
    P := DefExtractParams;
    P.Charset := StringCharset(ACharset, 0);
    if AChars <> '' then
      P.Chars := AChars;
    Result := '';
    M := TStringStream.Create(AData);
    try
      try
        for F in ExtractStrings(M, P) do
          Result := Result + IntToStr(F.Offset) + ' ';
      except
        on E: Exception do
          Result := E.Message;
      end;
    finally
      M.Free;
    end;
  end;

const
  LINE = #$E2#$94#$80;
  EURO = #$E2#$82#$AC;
begin
  AssertEquals('a line, no minus', '1 ', Offsets(#0#$C4#$C4#$C4#$C4#0'-----'#0, LINE, 'dos'));
  AssertEquals('Cannot convert ' + EURO, Offsets('?????', EURO, 'dos'));
  AssertEquals('Cannot convert ' + LINE, Offsets('-----', LINE, 'ansi'));
  AssertEquals('1 ', Offsets(#0#$80#$80#$80#$80#0'????'#0, EURO, 'ansi'));
  // those by default, in each character set
  AssertEquals('dos', '1 ', Offsets(#0'a'#9'b?'#0, '', 'dos'));
  AssertEquals('mac', '1 ', Offsets(#0'a'#9'b?'#0, '', 'mac'));
  // ABC?
  AssertEquals('ebcdic', '1 ', Offsets(#0#$C1#$C2#$C3#$6F#0, '', 'ebcdic'));
  AssertEquals('custom', Offsets('abcd'#0, '', 'ansi'), Offsets('abcd'#0, '', 'custom'));
end;

procedure TTestModuleFuncs.ExtractNothing;
begin
  Put('');
  AssertEquals('', Strings('1, 3, "abc"'));
  Put('123');
  AssertEquals('', Strings('1, 0, "abc"'));
end;

procedure TTestModuleFuncs.ExtractFromEditor;
var
  W: TForm;
  E: TCustomTHHexEditor;
  P: TExtractParams;
  Found: TFoundStrings;
begin
  Put(StringOfChar(#0, 70000) + 'some text' + StringOfChar(#0, 70000) + 'more');
  W := TForm.CreateNew(nil);
  try
    E := TCustomTHHexEditor.Create(W);
    E.Parent := W;
    E.LoadFromFile(FFile);
    P := DefExtractParams;
    Found := ExtractEditorStrings(E, P);
    AssertEquals(2, Length(Found));
    AssertEquals(70000, Found[0].Offset);
    AssertEquals('some text', UTF8Encode(Found[0].Text));
    AssertEquals(140009, Found[1].Offset);
  finally
    W.Free;
  end;
end;

procedure TTestModuleFuncs.ExtractCutText;
var
  P: TExtractParams;
  M: TStringStream;
  Found: TFoundStrings;
begin
  P := DefExtractParams;
  P.MaxText := 5;
  M := TStringStream.Create('abcdefgh');
  try
    Found := ExtractStrings(M, P);
    AssertEquals('abcde', UTF8Encode(Found[0].Text));
    AssertEquals('whole length', 8, Found[0].Length);
  finally
    M.Free;
  end;
end;

procedure TTestModuleFuncs.ExtractCancel;
var
  M: TStringStream;
begin
  M := TStringStream.Create('abcdefgh');
  try
    try
      ExtractStrings(M, DefExtractParams, CancelNow);
    except
      on EAbort do
        Exit;
    end;
  finally
    M.Free;
  end;
  Fail('not cancelled');
end;

procedure TTestModuleFuncs.CharsetNames;
begin
  AssertEquals(1, StringCharset('ansi', 5));
  AssertEquals(6, StringCharset('UTF16', 5));
  AssertEquals('be', 6, StringCharset('editor', 7));
  AssertEquals(100, StringCharset('ASCII+UTF16', 5));
  AssertEquals('no number', -1, StringCharset('100', 5));
  AssertEquals(5, StringCharset('editor', 5));
  AssertEquals(5, StringCharset('254', 5));
  AssertEquals(255, StringCharset('custom', 5));
  AssertEquals(-1, StringCharset('', 5));
  AssertEquals(8, StringCharset('8', 5));
  AssertEquals(8, StringCharset('UTF8', 5));
  AssertEquals(-1, StringCharset('9', 5));
end;

initialization
  RegisterTests([TTestModules, TTestModuleFuncs]);

end.
