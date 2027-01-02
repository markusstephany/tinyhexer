(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany
  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ the settings file: missing, empty and damaged text, values of a wrong type,
  files of an earlier build, keeping a damaged file aside, replacing the file }
unit tcSettings;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, fpcunit, testregistry, fpjson, uSettings;

type
  TTestSettings = class(TTestCase)
  private
    FDir: string;
    procedure WriteRaw(const F, S: string);
    function ReadRaw(const F: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestsNeverUseRealSettings;
    procedure RepairKeepsValidUTF8;
    procedure RepairConvertsAnsi;
    procedure RepairNeverLeavesInvalid;
    procedure StripBom;
    procedure FileWithBomLoads;
    procedure WrongTypesCountAsMissing;
    procedure NumbersOfThePlugins;
    procedure ValuesAsText;
    procedure BooleansAreTrueOrFalse;
    procedure SaveReplacesFile;
    procedure AtomicWrite;
    procedure DamagedFileLoadsEmpty;
    procedure MissingFileLoadsEmpty;
    procedure EmptyFileIsDamaged;
    procedure NoObjectIsDamaged;
    procedure SectionOfWrongType;
    procedure AnsiFileLoads;
    procedure BrokenFileMovedAside;
    procedure BrokenNamesUsedUp;
    procedure BrokenFileLocked;
    procedure SaveOnlyWhenModified;
    procedure SaveIntoNewFolder;
    procedure SaveFailureKeepsOld;
    procedure ConfigWrongTypes;
    procedure ConfigRoundTrip;
    procedure StoredRectWrongData;
    procedure ScriptsHaveTheirOwnSection;
    procedure ScriptSectionAsksToWrite;
    procedure SharedSection;
    procedure SharedSectionAsks;
    procedure TwoInstances;
    procedure UnchangedKeepsOthers;
    procedure DefaultKeepsOthers;
    procedure ListsAsAWhole;
    procedure DeletedByOne;
    procedure DamagedMeanwhile;
    procedure TakeFromFile;
    procedure ManyAtOnce;
  end;

{ the functions of uPersistence on a settings file of the test: the program
  runs with /NOSETTINGS, so SettingsFile is set and the switch put off for a
  moment }
type
  TConfigScope = record
    OldFile: TSettingsFile;
    OldNoSettings: boolean;
  end;

function UseSettings(const AFileName: string; out Scope: TConfigScope): TSettingsFile;
procedure EndSettings(const Scope: TConfigScope);

implementation

uses
  LazUTF8, uUtils, uPersistence, THFileGate, uCmdEffect, uCmdCatalog, uPermit;

function UseSettings(const AFileName: string; out Scope: TConfigScope): TSettingsFile;
begin
  Scope.OldFile := SettingsFile;
  Scope.OldNoSettings := DEF_FORCENOSETTINGS;
  Result := TSettingsFile.Create(AFileName);
  Result.Load;
  SettingsFile := Result;
  DEF_FORCENOSETTINGS := False;
end;

procedure EndSettings(const Scope: TConfigScope);
var
  S: TSettingsFile;
begin
  S := SettingsFile;
  SettingsFile := Scope.OldFile;
  DEF_FORCENOSETTINGS := Scope.OldNoSettings;
  S.Free;
end;

// two instances with the same file, and what is in it at the end
type
  TSaver = class(TThread)
  public
    FileName, Key, Error: string;
  protected
    procedure Execute; override;
  end;

procedure TSaver.Execute;
var
  S: TSettingsFile;
  i: integer;
begin
  S := TSettingsFile.Create(FileName);
  try
    try
      S.Load;
      for i := 1 to 40 do
      begin
        S.SetValue('t', Key + IntToStr(i), TJSONIntegerNumber.Create(i));
        S.Save;
      end;
    except
      on E: Exception do
        Error := E.Message;
    end;
  finally
    S.Free;
  end;
end;

function Loaded(const F: string): TSettingsFile;
begin
  Result := TSettingsFile.Create(F);
  if not Result.Load then
    TAssert.Fail('not loaded');
end;

function InFile(const F, Section, Name: string): string;
var
  S: TSettingsFile;
begin
  S := Loaded(F);
  try
    Result := 'none';
    if S.GetValue(Section, Name) <> nil then
      Result := S.GetValue(Section, Name).AsString;
  finally
    S.Free;
  end;
end;

function TTestSettings.ReadRaw(const F: string): string;
var
  fs: TFileStream;
begin
  fs := TFileStream.Create(F, fmOpenRead or fmShareDenyNone);
  try
    Result := '';
    SetLength(Result, fs.Size);
    if Result <> '' then
      fs.ReadBuffer(Result[1], Length(Result));
  finally
    fs.Free;
  end;
end;

procedure TTestSettings.WriteRaw(const F, S: string);
var
  fs: TFileStream;
  n: integer;
begin
  // a virus scanner or the indexer may still look at the file written just
  // before: try again for a short while instead of failing at once
  n := 0;
  repeat
    try
      fs := TFileStream.Create(F, fmCreate);
      Break;
    except
      on EFCreateError do
      begin
        Inc(n);
        if n >= 40 then
          raise;
        Sleep(50);
      end;
    end;
  until False;
  try
    if S <> '' then
      fs.WriteBuffer(S[1], Length(S));
  finally
    fs.Free;
  end;
end;

procedure TTestSettings.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'th_settings_test_' +
    IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(FDir);
end;

procedure TTestSettings.TearDown;
var
  SR: TSearchRec;
begin
  if FindFirst(FDir + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Attr and faDirectory) = 0 then
        DeleteFile(FDir + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(FDir);
end;

procedure TTestSettings.AtomicWrite;

  function Content(const F: string): string;
  var
    fs: TFileStream;
  begin
    fs := TFileStream.Create(F, fmOpenRead);
    try
      Result := '';
      SetLength(Result, fs.Size);
      if Result <> '' then
        fs.ReadBuffer(Result[1], Length(Result));
    finally
      fs.Free;
    end;
  end;

var
  F: string;
begin
  F := FDir + 'status.json';
  WriteFileAtomic(F, 'first');
  AssertEquals('first', Content(F));
  WriteFileAtomic(F, 'next', F + '.7.tmp');
  AssertEquals('next', Content(F));
  AssertFalse(FileExists(F + '.tmp'));
  AssertFalse(FileExists(F + '.7.tmp'));
  // the target is a folder: an error, the new file does not stay
  ForceDirectories(FDir + 'sub');
  try
    try
      WriteFileAtomic(FDir + 'sub', 'x');
      Fail('a folder replaced');
    except
      on E: EOSError do
        ;
    end;
    AssertFalse(FileExists(FDir + 'sub.tmp'));
  finally
    RemoveDir(FDir + 'sub');
  end;
end;

// also without /NOSETTINGS, which git bash turns into a path
procedure TTestSettings.TestsNeverUseRealSettings;
begin
  AssertTrue('no settings', DEF_FORCENOSETTINGS);
end;

procedure TTestSettings.RepairKeepsValidUTF8;
begin
  // valid utf-8 around one damaged byte stays as it is
  AssertEquals('C:\Жук_äé.bin', RepairUTF8('C:\Жук_ä' + #$E9 + '.bin'));
  AssertEquals('unchanged', 'Grüße €', RepairUTF8('Grüße €'));
end;

procedure TTestSettings.RepairConvertsAnsi;
begin
  // a file of an earlier build: code page 1252
  AssertEquals('Grüße €', RepairUTF8('Gr' + #$FC + #$DF + 'e ' + #$80));
end;

procedure TTestSettings.RepairNeverLeavesInvalid;
var
  b: integer;
  s: string;
begin
  for b := $80 to $FF do
  begin
    s := RepairUTF8(AnsiChar(b));
    AssertTrue(IntToHex(b, 2), (s <> '') and
      (FindInvalidUTF8Codepoint(PChar(s), Length(s)) < 0));
  end;
end;

procedure TTestSettings.StripBom;
begin
  AssertEquals('empty', '', StripUtf8Bom(''));
  AssertEquals('bom only', '', StripUtf8Bom(#$EF#$BB#$BF));
  AssertEquals('bom', 'abc', StripUtf8Bom(#$EF#$BB#$BF'abc'));
  AssertEquals('a part of it', #$EF#$BB, StripUtf8Bom(#$EF#$BB));
  AssertEquals('none', 'abc', StripUtf8Bom('abc'));
end;

// an editor may save settings.json with a byte order mark
procedure TTestSettings.FileWithBomLoads;
var
  S: TSettingsFile;
  d: TJSONData;
begin
  WriteRaw(FDir + 'bom.json', #$EF#$BB#$BF'{"a": {"b": "c"}}');
  S := TSettingsFile.Create(FDir + 'bom.json');
  try
    AssertTrue('loaded', S.Load);
    d := S.GetValue('a', 'b');
    AssertTrue('value', d <> nil);
    AssertEquals('c', d.AsString);
  finally
    S.Free;
  end;
end;

procedure TTestSettings.NumbersOfThePlugins;
var
  Scope: TConfigScope;
begin
  UseSettings(GetTempDir + 'th_options.json', Scope);
  try
    SaveConfigString(nil, 'Off', '0', 'Module\x');
    SaveConfigString(nil, 'Many', '17', 'Module\x');
    SaveConfigString(nil, 'Bad', 'x', 'Module\x');
    SaveConfigInt(nil, 'Number', 5, 'Module\x');
    SaveOptionInt('Module\x', 'New', -3);
    AssertEquals('the text 0', 0, LoadOptionInt('Module\x', 'Off', 9));
    AssertEquals(17, LoadOptionInt('Module\x', 'Many', 9));
    AssertEquals('a number', 5, LoadOptionInt('Module\x', 'Number', 9));
    AssertEquals(9, LoadOptionInt('Module\x', 'Missing', 9));
    AssertEquals('as before', '-3', LoadConfigString(nil, 'New', '', 'Module\x'));
  finally
    EndSettings(Scope);
  end;
end;

procedure TTestSettings.ValuesAsText;
const
  NAMES = 'Pattern Regex items\';
var
  Scope: TConfigScope;
begin
  UseSettings(GetTempDir + 'th_options.json', Scope);
  try
    AssertEquals('nothing yet', '', ConfigText('x', NAMES));
    SaveConfigString(nil, 'Pattern', 'a=b'#13#10'c', 'x');
    SaveConfigInt(nil, 'regex', 5, 'x');
    SaveConfigString(nil, 'Other', 'secret', 'x');
    SaveConfigString(nil, 'Id', 'u8', 'x\items\3');
    SaveConfigString(nil, 'Id', 'u8', 'x\itemsmore');
    AssertEquals('Pattern=a=b  c'#13#10'Regex=5'#13#10'items\3\Id=u8'#13#10, ConfigText('x', NAMES));
    AssertFalse('another value', SetConfigText('x', NAMES, 'Pattern=new'#10'Other=1'));
    AssertFalse('another section', SetConfigText('x', NAMES, 'Pattern=new'#10'more\Id=1'));
    AssertFalse('no name', SetConfigText('x', NAMES, 'Pattern=new'#10'=1'));
    AssertFalse('no value', SetConfigText('x', NAMES, 'Pattern=new'#10'Regex'));
    AssertFalse('no name in the section', SetConfigText('x', NAMES, 'Pattern=new'#10'items\=1'));
    AssertEquals('nothing changed', 'a=b'#13#10'c', LoadConfigString(nil, 'Pattern', '', 'x'));
    AssertTrue(SetConfigText('x', NAMES, #10'pattern=c=d'#10));
    AssertEquals('the others stay', 'Pattern=c=d'#13#10'Regex=5'#13#10'items\3\Id=u8'#13#10, ConfigText('x', NAMES));
    AssertTrue(SetConfigText('x', NAMES, 'items\Count=1'#10'items\0\Id=u16'));
    AssertEquals('all of the section', 'Pattern=c=d'#13#10'Regex=5'#13#10'items\Count=1'#13#10'items\0\Id=u16'#13#10,
      ConfigText('x', NAMES));
    AssertEquals('beside it', 'u8', LoadConfigString(nil, 'Id', '', 'x\itemsmore'));
    AssertEquals('secret', LoadConfigString(nil, 'Other', '', 'x'));
  finally
    EndSettings(Scope);
  end;
end;

procedure TTestSettings.BooleansAreTrueOrFalse;
var
  Scope: TConfigScope;
  i: Integer;
  B: Boolean;
begin
  UseSettings(GetTempDir + 'th_options.json', Scope);
  try
    for i := 1 to 256 do
    begin
      SaveConfigInt(nil, 'B', i, 'x');
      B := LoadConfigBool(nil, 'B', False, 'x');
      AssertEquals(IntToStr(i), 1, PByte(@B)^);
    end;
    SaveConfigInt(nil, 'B', 0, 'x');
    AssertFalse('0', LoadConfigBool(nil, 'B', True, 'x'));
    AssertTrue('missing', LoadConfigBool(nil, 'C', True, 'x'));
    AssertFalse('missing', LoadConfigBool(nil, 'C', False, 'x'));
  finally
    EndSettings(Scope);
  end;
end;

procedure TTestSettings.WrongTypesCountAsMissing;
var
  o: TJSONObject;
  m: TMemoryStream;
begin
  o := TJSONObject(GetJSON('{"value": 1, "time": "yesterday"}'));
  try
    AssertEquals('time as text', 0, JSONTime(o));
  finally
    o.Free;
  end;
  o := TJSONObject(GetJSON('{"binary": 42}'));
  m := TMemoryStream.Create;
  try
    AssertFalse('binary as number', JSONToBinary(o, m));
    AssertEquals('nothing written', 0, m.Size);
  finally
    m.Free;
    o.Free;
  end;
end;

procedure TTestSettings.SaveReplacesFile;
var
  F: string;
  S: TSettingsFile;
  v: TJSONData;
begin
  F := FDir + 'settings.json';
  WriteRaw(F, '{"a": {"x": 1}}');
  S := TSettingsFile.Create(F);
  try
    AssertTrue('load', S.Load);
    S.SetValue('a', 'x', TJSONIntegerNumber.Create(2));
    S.Save;
  finally
    S.Free;
  end;
  AssertFalse('temporary file left', FileExists(F + '.tmp'));
  S := TSettingsFile.Create(F);
  try
    AssertTrue('load again', S.Load);
    v := S.GetValue('a', 'x');
    AssertTrue('value', Assigned(v));
    AssertEquals('new value', 2, v.AsInteger);
  finally
    S.Free;
  end;
end;

procedure TTestSettings.DamagedFileLoadsEmpty;
var
  F: string;
  S: TSettingsFile;
begin
  F := FDir + 'settings.json';
  WriteRaw(F, '{"a": {"x": 1');
  S := TSettingsFile.Create(F);
  try
    AssertFalse('damaged', S.Load);
    S.ReadOnly := True;
    S.SetValue('a', 'x', TJSONIntegerNumber.Create(2));
    S.Save;
  finally
    S.Free;
  end;
  // nothing was saved over the damaged file
  with TStringList.Create do
  try
    LoadFromFile(F);
    AssertEquals('kept', '{"a": {"x": 1', Trim(Text));
  finally
    Free;
  end;
end;

{ no settings file yet (the first start): loaded, empty, and nothing is written
  until something was set }
procedure TTestSettings.MissingFileLoadsEmpty;
var
  F: string;
  S: TSettingsFile;
  Names: TStringList;
begin
  F := FDir + 'missing.json';
  S := TSettingsFile.Create(F);
  Names := TStringList.Create;
  try
    AssertTrue('loaded', S.Load);
    AssertTrue('no value', S.GetValue('a', 'b') = nil);
    S.GetValueNames('a', Names);
    AssertEquals('no names', 0, Names.Count);
    S.DeleteValue('a', 'b');
    S.DeleteSection('a');
    AssertFalse('not modified', S.Modified);
    S.Save;
    AssertFalse('not written', FileExists(F));
    S.SetValue('a', 'b', TJSONString.Create('c'));
    S.Save;
    AssertTrue('written', FileExists(F));
  finally
    Names.Free;
    S.Free;
  end;
end;

{ an empty file is no json: damaged, the program keeps it aside (uUtils) }
procedure TTestSettings.EmptyFileIsDamaged;
const
  TEXTS: array[0..3] of string = ('', '   '#13#10, #$EF#$BB#$BF, #0#0#0#0);
var
  i: integer;
  S: TSettingsFile;
begin
  for i := 0 to High(TEXTS) do
  begin
    WriteRaw(FDir + 'empty.json', TEXTS[i]);
    S := TSettingsFile.Create(FDir + 'empty.json');
    try
      AssertFalse('damaged ' + IntToStr(i), S.Load);
      AssertTrue('starts empty ' + IntToStr(i), S.GetValue('a', 'b') = nil);
      // usable as an empty one
      S.SetValue('a', 'b', TJSONIntegerNumber.Create(1));
      AssertEquals('set ' + IntToStr(i), 1, S.GetValue('a', 'b').AsInteger);
    finally
      S.Free;
    end;
  end;
end;

{ valid json that is no object on the top level counts as damaged (text after
  the object is not looked at: GetJSON is not strict) }
procedure TTestSettings.NoObjectIsDamaged;
const
  TEXTS: array[0..5] of string = ('[1, 2]', '"text"', '42', 'null', 'true',
    '["a", {"b": 1}]');
var
  i: integer;
  S: TSettingsFile;
begin
  for i := 0 to High(TEXTS) do
  begin
    WriteRaw(FDir + 'noobj.json', TEXTS[i]);
    S := TSettingsFile.Create(FDir + 'noobj.json');
    try
      AssertFalse(TEXTS[i], S.Load);
      AssertTrue(TEXTS[i] + ': empty', S.GetValue('a', 'b') = nil);
    finally
      S.Free;
    end;
  end;
end;

{ a section that is no object (edited by hand) has no values and is replaced
  when one is set }
procedure TTestSettings.SectionOfWrongType;
var
  S: TSettingsFile;
  Names: TStringList;
begin
  WriteRaw(FDir + 'section.json', '{"a": 5, "b": [1, 2], "c": null, "d": {"x": [1]}}');
  S := TSettingsFile.Create(FDir + 'section.json');
  Names := TStringList.Create;
  try
    AssertTrue('loaded', S.Load);
    AssertTrue('number section', S.GetValue('a', 'x') = nil);
    AssertTrue('array section', S.GetValue('b', '0') = nil);
    AssertTrue('null section', S.GetValue('c', 'x') = nil);
    S.GetValueNames('a', Names);
    AssertEquals('no names', 0, Names.Count);
    S.DeleteValue('b', 'x');
    S.SetValue('a', 'x', TJSONIntegerNumber.Create(3));
    AssertEquals('replaced', 3, S.GetValue('a', 'x').AsInteger);
    // a value of a wrong type is given as it is: the helpers check the type
    AssertTrue('array value', S.GetValue('d', 'x') is TJSONArray);
    AssertTrue('names case insensitive', S.GetValue('D', 'X') is TJSONArray);
  finally
    Names.Free;
    S.Free;
  end;
end;

{ a settings file of an earlier build: its texts in code page 1252 }
procedure TTestSettings.AnsiFileLoads;
var
  S: TSettingsFile;
  d: TJSONData;
begin
  WriteRaw(FDir + 'ansi.json', '{"Recent": {"File1": "C:\\Gr' + #$FC + #$DF + 'e.bin", ' +
    '"File2": "C:\\Жук.bin", "Euro": "' + #$80 + '"}}');
  S := TSettingsFile.Create(FDir + 'ansi.json');
  try
    AssertTrue('loaded', S.Load);
    d := S.GetValue('Recent', 'File1');
    AssertTrue('ansi value', d is TJSONString);
    AssertEquals('ansi text', 'C:\Grüße.bin', d.AsString);
    // valid utf-8 in the same file stays as it is
    AssertEquals('utf-8 text', 'C:\Жук.bin', S.GetValue('Recent', 'File2').AsString);
    AssertEquals('euro', '€', S.GetValue('Recent', 'Euro').AsString);
    // saved again: utf-8
    S.SetValue('Recent', 'File3', TJSONString.Create('x'));
    S.Save;
  finally
    S.Free;
  end;
  AssertTrue('utf-8 written', Pos('Grüße', ReadRaw(FDir + 'ansi.json')) > 0);
end;

{ a damaged file is kept as <name>.broken, then .broken2, ... }
procedure TTestSettings.BrokenFileMovedAside;
var
  F, B: string;
begin
  F := FDir + 'settings.json';
  WriteRaw(F, '{damaged');
  AssertTrue('moved', MoveBrokenFile(F, B));
  AssertEquals('name', F + '.broken', B);
  AssertFalse('gone', FileExists(F));
  AssertEquals('kept', '{damaged', ReadRaw(B));
  WriteRaw(F, '{damaged again');
  AssertTrue('moved again', MoveBrokenFile(F, B));
  AssertEquals('second name', F + '.broken2', B);
  AssertEquals('first kept', '{damaged', ReadRaw(F + '.broken'));
  AssertEquals('second kept', '{damaged again', ReadRaw(B));
  // a gap is filled
  DeleteFile(F + '.broken');
  WriteRaw(F, '{3');
  AssertTrue('into the gap', MoveBrokenFile(F, B));
  AssertEquals('gap name', F + '.broken', B);
  // a missing file cannot be moved
  AssertFalse('missing', MoveBrokenFile(FDir + 'none.json', B));
end;

{ .broken and .broken2 to .broken100 taken: the file stays where it is }
procedure TTestSettings.BrokenNamesUsedUp;
var
  F, B: string;
  i: integer;
begin
  F := FDir + 'full.json';
  WriteRaw(F + '.broken', 'x');
  for i := 2 to 100 do
    WriteRaw(F + '.broken' + IntToStr(i), 'x');
  WriteRaw(F, '{damaged');
  AssertFalse('no free name', MoveBrokenFile(F, B));
  AssertEquals('stays', '{damaged', ReadRaw(F));
  AssertEquals('last name tried', F + '.broken100', B);
  for i := 2 to 100 do
    AssertEquals('kept ' + IntToStr(i), 'x', ReadRaw(F + '.broken' + IntToStr(i)));
end;

{ a damaged file held open by another program cannot be moved: it stays, and
  the settings must then not be saved over it (ReadOnly, DamagedFileLoadsEmpty) }
procedure TTestSettings.BrokenFileLocked;
var
  F, B: string;
  fs: TFileStream;
begin
  F := FDir + 'locked.json';
  WriteRaw(F, '{damaged');
  fs := TFileStream.Create(F, fmOpenRead or fmShareExclusive);
  try
    AssertFalse('not moved', MoveBrokenFile(F, B));
  finally
    fs.Free;
  end;
  AssertEquals('stays', '{damaged', ReadRaw(F));
  AssertFalse('no copy', FileExists(F + '.broken'));
end;

{ Save writes only what has changed: an unchanged file keeps its bytes }
procedure TTestSettings.SaveOnlyWhenModified;
const
  ORIG = '{ "a" : { "x" : 1 } }';
var
  F: string;
  S: TSettingsFile;
begin
  F := FDir + 'same.json';
  WriteRaw(F, ORIG);
  S := TSettingsFile.Create(F);
  try
    AssertTrue('load', S.Load);
    S.GetValue('a', 'x');
    S.DeleteValue('a', 'none');
    S.Save;
    AssertEquals('untouched', ORIG, ReadRaw(F));
    S.DeleteValue('a', 'x');
    AssertTrue('modified', S.Modified);
    S.Save;
    AssertFalse('saved', S.Modified);
    AssertTrue('written', ReadRaw(F) <> ORIG);
  finally
    S.Free;
  end;
end;

{ the folder of the settings is made when they are saved the first time }
procedure TTestSettings.SaveIntoNewFolder;
var
  D, F: string;
  S: TSettingsFile;
begin
  D := FDir + 'new\deeper\';
  F := D + 'settings.json';
  S := TSettingsFile.Create(F);
  try
    AssertTrue('load', S.Load);
    S.SetValue('a', 'x', TJSONIntegerNumber.Create(1));
    S.Save;
    AssertTrue('written', FileExists(F));
  finally
    S.Free;
    DeleteFile(F);
    RemoveDir(D);
    RemoveDir(FDir + 'new');
  end;
end;

{ the file is held open by another program: Save fails, the old file stays
  whole, no temporary file is left, and the changes are saved later }
procedure TTestSettings.SaveFailureKeepsOld;
const
  ORIG = '{"a": {"x": 1}}';
var
  F: string;
  S: TSettingsFile;
  fs: TFileStream;
  Raised: boolean;
begin
  F := FDir + 'busy.json';
  WriteRaw(F, ORIG);
  S := TSettingsFile.Create(F);
  try
    AssertTrue('load', S.Load);
    S.SetValue('a', 'x', TJSONIntegerNumber.Create(2));
    fs := TFileStream.Create(F, fmOpenRead or fmShareExclusive);
    try
      Raised := False;
      try
        S.Save;
      except
        on E: EOSError do
          Raised := True;
      end;
      AssertTrue('failed', Raised);
    finally
      fs.Free;
    end;
    AssertEquals('old file whole', ORIG, ReadRaw(F));
    AssertFalse('no temporary file', FileExists(F + '.tmp'));
    AssertTrue('still modified', S.Modified);
    S.Save;
    AssertFalse('saved later', S.Modified);
  finally
    S.Free;
  end;
  S := TSettingsFile.Create(F);
  try
    AssertTrue('load again', S.Load);
    AssertEquals('new value', 2, S.GetValue('a', 'x').AsInteger);
  finally
    S.Free;
  end;
end;

{ values of a wrong type (an edited file) give the default in uPersistence }
procedure TTestSettings.ConfigWrongTypes;
var
  Scope: TConfigScope;
  m: TMemoryStream;
  v: string;
begin
  WriteRaw(FDir + 'types.json', '{"T": {' +
    '"num": 12, "text": "34", "char": "x", "word": "abc", "bool": true, ' +
    '"null": null, "arr": [1], "obj": {"y": 1}, "float": 1.6, ' +
    '"huge": 1e300, "tiny": -1e300, "long": 123456789012345678901234567890, ' +
    '"qword": 18446744073709551615, ' +
    '"timed": {"value": "56", "time": "yesterday"}, "bin": {"binary": "3738"}, ' +
    '"badbin": {"binary": 42}, "oddbin": {"binary": "3"}, "hexbin": {"binary": "zz41"}, ' +
    '"range": 50, "data": "plain"}}');
  UseSettings(FDir + 'types.json', Scope);
  try
    AssertEquals('number', 12, LoadConfigInt(nil, 'num', 7, 'T'));
    AssertEquals('number text', 34, LoadConfigInt(nil, 'text', 7, 'T'));
    AssertEquals('one character', Ord('x'), LoadConfigInt(nil, 'char', 7, 'T'));
    AssertEquals('word', 7, LoadConfigInt(nil, 'word', 7, 'T'));
    AssertEquals('boolean', 7, LoadConfigInt(nil, 'bool', 7, 'T'));
    AssertEquals('null', 7, LoadConfigInt(nil, 'null', 7, 'T'));
    AssertEquals('array', 7, LoadConfigInt(nil, 'arr', 7, 'T'));
    AssertEquals('object', 7, LoadConfigInt(nil, 'obj', 7, 'T'));
    AssertEquals('float', 2, LoadConfigInt(nil, 'float', 7, 'T'));
    // out of the range of Int64: no exception
    AssertEquals('huge', 7, LoadConfigInt(nil, 'huge', 7, 'T'));
    AssertEquals('tiny', 7, LoadConfigInt(nil, 'tiny', 7, 'T'));
    AssertEquals('long', 7, LoadConfigInt(nil, 'long', 7, 'T'));
    AssertEquals('qword', 7, LoadConfigInt(nil, 'qword', 7, 'T'));
    AssertEquals('timed', 56, LoadConfigInt(nil, 'timed', 7, 'T'));
    AssertEquals('binary', 78, LoadConfigInt(nil, 'bin', 7, 'T'));
    AssertEquals('binary as number', 7, LoadConfigInt(nil, 'badbin', 7, 'T'));
    AssertEquals('missing', 7, LoadConfigInt(nil, 'none', 7, 'T'));
    AssertEquals('missing section', 7, LoadConfigInt(nil, 'num', 7, 'none'));
    AssertEquals('in range', 12, LoadConfigRange(nil, 'num', 3, 0, 20, 'T'));
    AssertEquals('out of range', 3, LoadConfigRange(nil, 'range', 3, 0, 10, 'T'));
    AssertEquals('huge in range', 3, LoadConfigRange(nil, 'huge', 3, 0, 10, 'T'));
    AssertEquals('string', '34', LoadConfigString(nil, 'text', 'def', 'T'));
    AssertEquals('number as string', 'def', LoadConfigString(nil, 'num', 'def', 'T'));
    AssertEquals('array as string', 'def', LoadConfigString(nil, 'arr', 'def', 'T'));
    AssertEquals('timed string', '56', LoadConfigString(nil, 'timed', 'def', 'T'));
    AssertEquals('binary string', '78', LoadConfigString(nil, 'bin', 'def', 'T'));
    // half a byte at the end is left out, wrong hex digits give 0
    AssertEquals('odd binary', '', LoadConfigString(nil, 'oddbin', 'def', 'T'));
    AssertEquals('wrong hex', #0'A', LoadConfigString(nil, 'hexbin', 'def', 'T'));
    m := TMemoryStream.Create;
    try
      LoadConfigData(nil, m, 'data', 'T');
      AssertEquals('text as data', 0, m.Size);
      LoadConfigData(nil, m, 'badbin', 'T');
      AssertEquals('number as data', 0, m.Size);
      LoadConfigData(nil, m, 'bin', 'T');
      AssertEquals('data', 2, m.Size);
    finally
      m.Free;
    end;
    // the script functions (HKS = the settings file)
    SettingsFile.SetValue('Scripts\A\T', 'num', TJSONIntegerNumber.Create(12));
    SettingsFile.SetValue('Scripts\A\T', 'huge', TJSONFloatNumber.Create(1e300));
    SettingsFile.SetValue('Scripts\A\T', 'arr', TJSONArray.Create);
    AssertTrue('script number', Reg_GetValue('A', 'HKS\T', 'num', v));
    AssertEquals('script number value', '12', v);
    AssertFalse('script huge', Reg_GetValue('A', 'HKS\T', 'huge', v));
    AssertFalse('script array', Reg_GetValue('A', 'HKS\T', 'arr', v));
  finally
    EndSettings(Scope);
  end;
end;

{ values written by uPersistence are read back, also texts with #0 (as
  binary data) and with a time stamp }
procedure TTestSettings.ConfigRoundTrip;
var
  Scope: TConfigScope;
  F: string;
  m: TMemoryStream;
  d: TJSONData;
  b: array[0..3] of Byte;
begin
  F := FDir + 'round.json';
  UseSettings(F, Scope);
  try
    SaveConfigString(nil, 'zero', 'a'#0'b', 'T');
    SaveConfigString(nil, 'timed', 'Жук', 'T', True);
    SaveConfigInt(nil, 'big', High(Int64), 'T');
    SaveConfigInt(nil, 'neg', -5, 'T');
    b[0] := 0; b[1] := 1; b[2] := $FE; b[3] := $FF;
    m := TMemoryStream.Create;
    try
      m.WriteBuffer(b, SizeOf(b));
      m.Position := 0;
      SaveConfigData(nil, m, 'data', 'T');
    finally
      m.Free;
    end;
    FlushSettings;
  finally
    EndSettings(Scope);
  end;
  AssertTrue('written', FileExists(F));
  UseSettings(F, Scope);
  try
    AssertEquals('#0', 'a'#0'b', LoadConfigString(nil, 'zero', '', 'T'));
    AssertEquals('timed', 'Жук', LoadConfigString(nil, 'timed', '', 'T'));
    d := SettingsFile.GetValue('T', 'timed');
    AssertTrue('time stamp', JSONTime(d) <> 0);
    AssertEquals('big', High(Int64), LoadConfigInt(nil, 'big', 0, 'T'));
    AssertEquals('neg', -5, LoadConfigInt(nil, 'neg', 0, 'T'));
    m := TMemoryStream.Create;
    try
      LoadConfigData(nil, m, 'data', 'T');
      AssertEquals('data size', 4, m.Size);
      AssertTrue('data', CompareMem(m.Memory, @b, 4));
    finally
      m.Free;
    end;
    // one value, never the section for want of a name
    DeleteConfig(nil, 'T', 'data');
    DeleteConfig(nil, 'T', '');
    AssertTrue('others stay', LoadConfigInt(nil, 'neg', 0, 'T') <> 0);
    // deleted with the sections below it
    SaveConfigInt(nil, 'x', 1, 'T\Sub');
    DeleteConfigSection(nil, 'T');
    AssertEquals('section gone', 0, LoadConfigInt(nil, 'neg', 0, 'T'));
    AssertEquals('sub section gone', 0, LoadConfigInt(nil, 'x', 0, 'T\Sub'));
  finally
    EndSettings(Scope);
  end;
end;

{ a window place of a wrong size or an empty rectangle is not used }
procedure TTestSettings.StoredRectWrongData;
var
  Scope: TConfigScope;
  p: TWindowPlacement;
  R: TRect;
begin
  FillChar(p, SizeOf(p), 0);
  UseSettings(FDir + 'place.json', Scope);
  try
    AssertFalse('none', StoredWindowRect('W', R));
    SettingsFile.SetValue('W', 'Placement', TJSONString.Create('2C000000'));
    AssertFalse('text', StoredWindowRect('W', R));
    SettingsFile.SetValue('W', 'Placement', JSONBinary(p, 4));
    AssertFalse('too short', StoredWindowRect('W', R));

    p.length := SizeOf(p);
    p.rcNormalPosition := Rect(100, 100, 50, 50);
    SettingsFile.SetValue('W', 'Placement', JSONBinary(p, SizeOf(p)));
    AssertFalse('inverted', StoredWindowRect('W', R));
    p.rcNormalPosition := Rect(10, 20, 310, 220);
    SettingsFile.SetValue('W', 'Placement', JSONBinary(p, SizeOf(p)));
    AssertTrue('valid', StoredWindowRect('W', R));
    AssertEquals('left', 10, R.Left);
    AssertEquals('bottom', 220, R.Bottom);
  finally
    EndSettings(Scope);
  end;
end;

{ HKEY_SETTINGS of the scripts is a section of its own: no way of writing the key
  leads to the settings of the program }
procedure TTestSettings.ScriptsHaveTheirOwnSection;
const
  KEYS: array[0..9] of string = ('HKEY_SETTINGS\T', 'HKS\T', 'hks\T', '\HKS\T',
    'HKS\\T', 'HKS\T\', '%APPREGKEY%\T', '%appregkey%T', '\%appregkey%\T',
    'HKEY_SETTINGS\\\T\');
  OUTSIDE: array[0..4] of string = ('HKS\..\T', 'HKS\Scripts\..\..\T', 'HKS\.\T',
    'HKS\/T', 'HKS\_\T');
  ROOTS: array[0..4] of string = ('HKS', 'HKS\', 'HKEY_SETTINGS', '%appregkey%', '%appregkey%\');
var
  Scope: TConfigScope;
  i: Integer;
  v: string;
begin
  UseSettings(FDir + 'scripts.json', Scope);
  try
    SaveConfigString(nil, 'secret', 'program', 'T');
    SaveConfigString(nil, 'secret', 'program');
    for i := Low(KEYS) to High(KEYS) do
    begin
      AssertFalse('read ' + KEYS[i], Reg_GetValue('A', KEYS[i], 'secret', v));
      Reg_SetString('A', KEYS[i], 'x', IntToStr(i));
      AssertEquals('one section ' + KEYS[i], IntToStr(i),
        LoadConfigString(nil, 'x', '', 'Scripts\A\T'));
    end;
    for i := Low(OUTSIDE) to High(OUTSIDE) do
    begin
      AssertFalse('read ' + OUTSIDE[i], Reg_GetValue('A', OUTSIDE[i], 'secret', v));
      Reg_SetString('A', OUTSIDE[i], 'secret', 'script');
      Reg_DeleteValue('A', OUTSIDE[i], 'secret');
      Reg_DeleteKey('A', OUTSIDE[i]);
    end;
    for i := Low(ROOTS) to High(ROOTS) do
    begin
      AssertFalse('read ' + ROOTS[i], Reg_GetValue('A', ROOTS[i], 'secret', v));
      Reg_SetCardinal('A', ROOTS[i], 'n', i);
      AssertTrue('root ' + ROOTS[i], Reg_GetValue('A', 'HKS', 'n', v));
      AssertEquals('root ' + ROOTS[i], IntToStr(i), v);
    end;
    Reg_DeleteValue('A', 'HKS\T', 'secret');
    Reg_DeleteKey('A', 'HKS\T');
    AssertFalse('deleted', Reg_GetValue('A', 'HKS\T', 'x', v));
    Reg_DeleteKey('A', 'HKS');
    AssertEquals('the program keeps its section', 'program',
      LoadConfigString(nil, 'secret', '', 'T'));
    AssertEquals('and the one without a name', 'program',
      LoadConfigString(nil, 'secret', ''));
  finally
    EndSettings(Scope);
  end;
end;

var
  Asked: Integer;
  Allow: Boolean;
  AskedFor: TCmdEffect;

function CountAsk(const Actor: TActor; const Text: string; const ACalls: TCmdCalls; out Said: string): Boolean;
begin
  Inc(Asked);
  AskedFor := ACalls[0].Effect;
  Result := Allow;
end;

{ an AI script reads the section of the scripts without a question and is asked
  once before it changes it; the registry has its own question }
procedure TTestSettings.ScriptSectionAsksToWrite;
var
  Scope: TConfigScope;
  OldAsk: TPermitAsk;
  v: string;
  i: Integer;

  procedure Change(Index: Integer);
  begin
    case Index of
      0: Reg_SetString('A', 'HKS\T', 's', 'b');
      1: Reg_SetCardinal('A', '%appregkey%\T', 'n', 6);
      2: Reg_DeleteValue('A', 'HKEY_SETTINGS\T', 's');
      3: Reg_DeleteKey('A', 'HKS\T');
    end;
  end;

begin
  UseSettings(FDir + 'ask.json', Scope);
  OldAsk := PermitAsk;
  PermitAsk := CountAsk;
  Asked := 0;
  Allow := False;
  try
    Reg_SetString('A', 'HKS\T', 's', 'a');
    Reg_SetCardinal('A', 'HKS\T', 'n', 5);
    AssertEquals('the user', 0, Asked);
    PushActor(akAi);
    try
      for i := 0 to 3 do
        try
          Change(i);
          Fail('changed ' + IntToStr(i));
        except
          on EPermitDenied do
            AssertTrue(AskedFor = ceScriptSettingsWrite);
        end;
      AssertEquals('asked for each', 4, Asked);
      AssertTrue('text', Reg_GetValue('A', 'HKEY_SETTINGS\T', 's', v));
      AssertEquals('unchanged', 'a', v);
      AssertTrue('number', Reg_GetValue('A', 'HKS\T', 'n', v));
      AssertEquals('unchanged', '5', v);
      AssertEquals('reading is free', 4, Asked);
      Allow := True;
      for i := 0 to 3 do
        Change(i);
      AssertEquals('once', 5, Asked);
      AssertFalse('deleted', Reg_GetValue('A', 'HKS\T', 'n', v));
      Allow := False;
      // the name of a real key is no way around the question
      try
        Reg_GetValue('A', 'HKCU\HKS\T', 'x', v);
        Fail('registry read');
      except
        on EPermitDenied do ;
      end;
      try
        Reg_SetString('A', 'HKCU\Software\TinyHexerTest', 'x', 'y');
        Fail('registry written');
      except
        on EPermitDenied do ;
      end;
    finally
      PopActor;
    end;
  finally
    PermitAsk := OldAsk;
    EndSettings(Scope);
  end;
end;

procedure TTestSettings.SharedSection;
const
  SAME: array[0..5] of string = ('HKEY_SHARED_SETTINGS\N\T', 'hkey_shared_settings\n\t',
    '\HKEY_SHARED_SETTINGS\N\T', 'HKEY_SHARED_SETTINGS\\N\T', 'HKEY_SHARED_SETTINGS\N\T\',
    'HKEY_SHARED_SETTINGS\ N \T');
  NONAME: array[0..5] of string = ('HKEY_SHARED_SETTINGS', 'HKEY_SHARED_SETTINGS\',
    'hkey_shared_settings\\\', '\HKEY_SHARED_SETTINGS', 'HKEY_SHARED_SETTINGS\ ',
    'HKEY_SHARED_SETTINGS\ \T');
var
  Scope: TConfigScope;
  i, n: Integer;
  v: string;
begin
  UseSettings(FDir + 'shared.json', Scope);
  try
    SaveConfigString(nil, 'secret', 'program', 'T');
    Reg_SetString('A', 'HKS\N\T', 'own', 'a');
    for i := Low(SAME) to High(SAME) do
    begin
      Reg_SetString('A', SAME[i], 'x', IntToStr(i));
      AssertTrue(SAME[i], Reg_GetValue('B', SAME[0], 'x', v));
      AssertEquals('for all scripts ' + SAME[i], IntToStr(i), v);
      AssertFalse(Reg_GetValue('A', SAME[i], 'own', v));
      AssertFalse(Reg_GetValue('A', SAME[i], 'secret', v));
    end;
    AssertFalse('not in the values of a script', Reg_GetValue('N', 'HKS\T', 'x', v));
    AssertFalse('nor of the other', Reg_GetValue('A', 'HKS\N\T', 'x', v));
    AssertFalse('nor of the program', Reg_GetValue('A', 'HKEY_SHARED_SETTINGS\..\T', 'secret', v));
    n := 0;
    for i := Low(NONAME) to High(NONAME) do
      try
        Reg_DeleteKey('A', NONAME[i]);
        Fail('no name: ' + NONAME[i]);
      except
        on E: EAssertionFailedError do
          raise;
        on E: Exception do
          Inc(n);
      end;
    AssertEquals(Length(NONAME), n);
    AssertTrue('still there', Reg_GetValue('A', SAME[0], 'x', v));
    Reg_SetCardinal('A', 'HKEY_SHARED_SETTINGS\M', 'n', 7);
    Reg_DeleteValue('B', SAME[0], 'x');
    AssertFalse('deleted', Reg_GetValue('A', SAME[0], 'x', v));
    Reg_DeleteKey('B', 'HKEY_SHARED_SETTINGS\N');
    AssertTrue('another name', Reg_GetValue('A', 'HKEY_SHARED_SETTINGS\M', 'n', v));
    AssertEquals('7', v);
    AssertTrue('its own', Reg_GetValue('A', 'HKS\N\T', 'own', v));
  finally
    EndSettings(Scope);
  end;
end;

{ the values that scripts share: an AI script asks once for each name to read them
  and once to change them, a no leaves them as they are }
procedure TTestSettings.SharedSectionAsks;
const
  K = 'HKEY_SHARED_SETTINGS\N\T';
var
  Scope: TConfigScope;
  OldAsk: TPermitAsk;
  v: string;
  i: Integer;

  procedure Use(Index: Integer);
  begin
    case Index of
      0: Reg_GetValue('A', K, 's', v);
      1: Reg_SetString('A', K, 's', 'b');
      2: Reg_SetCardinal('A', K + '2', 'n', 6);
      3: Reg_DeleteValue('A', K, 'x');
      4: Reg_DeleteKey('A', K + '2');
    end;
  end;

begin
  UseSettings(FDir + 'askshared.json', Scope);
  OldAsk := PermitAsk;
  PermitAsk := CountAsk;
  Asked := 0;
  Allow := False;
  try
    Reg_SetString('A', K, 's', 'a');
    PushActor(akOwnScript);
    try
      AssertTrue(Reg_GetValue('A', K, 's', v));
      Reg_SetCardinal('A', K + '2', 'n', 5);
    finally
      PopActor;
    end;
    AssertEquals('the user and own scripts', 0, Asked);
    PushActor(akAi);
    try
      v := '';
      for i := 0 to 4 do
        try
          Use(i);
          Fail('not denied ' + IntToStr(i));
        except
          on EPermitDenied do
            AssertTrue(AskedFor in [ceSharedSettingsRead, ceSharedSettingsWrite]);
        end;
      AssertEquals('nothing read', '', v);
      AssertEquals('asked for each', 5, Asked);
      Allow := True;
      Asked := 0;
      Use(0);
      AssertEquals('unchanged', 'a', v);
      Use(0);
      AssertEquals('reading, once', 1, Asked);
      for i := 1 to 3 do
        Use(i);
      AssertEquals('changing, once', 2, Asked);
      Use(4);
      AssertEquals('a whole key', 3, Asked);
    finally
      PopActor;
    end;
  finally
    PermitAsk := OldAsk;
    EndSettings(Scope);
  end;
end;

{ each saves only what it has changed. both the same value: the one saved last }
procedure TTestSettings.TwoInstances;
var
  F: string;
  A, B: TSettingsFile;
begin
  F := FDir + 'two.json';
  WriteRaw(F, '{"s": {"a": 1, "b": 1, "both": 1, "gone": 1}}');
  A := Loaded(F);
  B := Loaded(F);
  try
    A.SetValue('s', 'a', TJSONIntegerNumber.Create(2));
    A.SetValue('s', 'both', TJSONIntegerNumber.Create(2));
    A.SetValue('new', 'x', TJSONString.Create('y'));
    A.DeleteValue('s', 'gone');
    B.SetValue('S', 'B', TJSONIntegerNumber.Create(3));
    B.SetValue('s', 'both', TJSONIntegerNumber.Create(3));
    A.Save;
    B.Save;
    AssertEquals('a', '2', InFile(F, 's', 'a'));
    AssertEquals('b', '3', InFile(F, 's', 'b'));
    AssertEquals('both', '3', InFile(F, 's', 'both'));
    AssertEquals('new', 'y', InFile(F, 'new', 'x'));
    AssertEquals('gone', 'none', InFile(F, 's', 'gone'));
    // B still has the old values and does not bring them back later
    AssertEquals('B: a', 1, B.GetValue('s', 'a').AsInteger);
    B.SetValue('s', 'b', TJSONIntegerNumber.Create(4));
    B.Save;
    AssertEquals('a again', '2', InFile(F, 's', 'a'));
    AssertEquals('gone again', 'none', InFile(F, 's', 'gone'));
    AssertFalse('no lock left', FileExists(F + '.lock'));
  finally
    A.Free;
    B.Free;
  end;
end;

{ the program sets all of its values when it ends, also the same ones }
procedure TTestSettings.UnchangedKeepsOthers;
var
  F, Raw: string;
  A, B: TSettingsFile;
begin
  F := FDir + 'unchanged.json';
  WriteRaw(F, '{"s": {"a": 1, "t": "x", "d": {"binary": "3738"}}}');
  A := Loaded(F);
  B := Loaded(F);
  try
    A.SetValue('s', 'a', TJSONIntegerNumber.Create(2));
    A.SetValue('s', 't', TJSONString.Create('z'));
    A.Save;
    Raw := ReadRaw(F);
    B.SetValue('s', 'a', TJSONIntegerNumber.Create(1));
    B.SetValue('s', 't', TJSONString.Create('x'));
    B.SetValue('s', 'd', TJSONObject.Create(['binary', '3738']));
    B.Save;
    AssertEquals('untouched', Raw, ReadRaw(F));
  finally
    A.Free;
    B.Free;
  end;
end;

{ a value that was missing is saved with its default: what another instance has
  chosen meanwhile stays }
procedure TTestSettings.DefaultKeepsOthers;
var
  F: string;
  Scope: TConfigScope;
  A: TSettingsFile;
begin
  F := FDir + 'default.json';
  WriteRaw(F, '{}');
  A := Loaded(F);
  UseSettings(F, Scope);
  try
    AssertEquals('n', 5, LoadConfigInt(nil, 'n', 5, 's'));
    AssertEquals('t', 'text', LoadConfigString(nil, 't', 'text', 's'));
    AssertEquals('own', 5, LoadConfigInt(nil, 'own', 5, 's'));
    AssertEquals('alone', 5, LoadConfigInt(nil, 'alone', 5, 's'));
    A.SetValue('s', 'n', TJSONIntegerNumber.Create(9));
    A.SetValue('s', 't', TJSONString.Create('other'));
    A.SetValue('s', 'own', TJSONIntegerNumber.Create(9));
    A.Save;
    SaveConfigInt(nil, 'n', 5, 's');
    SaveConfigString(nil, 't', 'text', 's');
    SaveConfigInt(nil, 'own', 6, 's');
    SaveConfigInt(nil, 'alone', 5, 's');
    FlushSettings;
    AssertEquals('n stays', '9', InFile(F, 's', 'n'));
    AssertEquals('t stays', 'other', InFile(F, 's', 't'));
    AssertEquals('own change', '6', InFile(F, 's', 'own'));
    AssertEquals('nobody else', '5', InFile(F, 's', 'alone'));
    // now a change, although it is the default
    SaveConfigInt(nil, 'own', 5, 's');
    FlushSettings;
    AssertEquals('back to the default', '5', InFile(F, 's', 'own'));
  finally
    EndSettings(Scope);
    A.Free;
  end;
end;

{ Item0, Item1 ... of two instances must not be mixed }
procedure TTestSettings.ListsAsAWhole;
var
  F: string;
  A, B, C: TSettingsFile;

  procedure List(S: TSettingsFile; const Items: array of string);
  var
    i: integer;
  begin
    S.DeleteSection('list');
    S.SetValue('list', 'Count', TJSONIntegerNumber.Create(Length(Items)));
    for i := 0 to High(Items) do
      S.SetValue('list', 'Item' + IntToStr(i), TJSONString.Create(Items[i]));
  end;

begin
  F := FDir + 'list.json';
  WriteRaw(F, '{"list": {"Count": 1, "Item0": "old"}}');
  A := Loaded(F);
  B := Loaded(F);
  C := Loaded(F);
  try
    List(A, ['a', 'b', 'old']);
    A.Save;
    // unchanged
    List(C, ['old']);
    C.Save;
    AssertEquals('kept', '3', InFile(F, 'list', 'Count'));
    List(B, ['x', 'old']);
    B.Save;
    AssertEquals('count', '2', InFile(F, 'list', 'Count'));
    AssertEquals('0', 'x', InFile(F, 'list', 'Item0'));
    AssertEquals('1', 'old', InFile(F, 'list', 'Item1'));
    AssertEquals('no rest', 'none', InFile(F, 'list', 'Item2'));
    // emptied is a change
    List(B, []);
    B.Save;
    AssertEquals('empty', '0', InFile(F, 'list', 'Count'));
  finally
    A.Free;
    B.Free;
    C.Free;
  end;
  // there was no list at the start, and there is still none here
  WriteRaw(F, '{}');
  A := Loaded(F);
  B := Loaded(F);
  try
    List(A, ['a']);
    A.Save;
    List(B, []);
    B.Save;
    AssertEquals('of the other one', '1', InFile(F, 'list', 'Count'));
  finally
    A.Free;
    B.Free;
  end;
end;

procedure TTestSettings.DeletedByOne;
var
  F: string;
  A, B: TSettingsFile;
begin
  F := FDir + 'deleted.json';
  WriteRaw(F, '{"s": {"a": 1}, "s\\sub": {"b": 1}, "t": {"c": 1}}');
  A := Loaded(F);
  B := Loaded(F);
  try
    B.SetValue('s', 'new', TJSONIntegerNumber.Create(1));
    B.Save;
    A.DeleteSection('s');
    A.Save;
    AssertEquals('a', 'none', InFile(F, 's', 'a'));
    AssertEquals('sub', 'none', InFile(F, 's\sub', 'b'));
    AssertEquals('of the other one', '1', InFile(F, 's', 'new'));
    AssertEquals('t', '1', InFile(F, 't', 'c'));
    AssertEquals('no empty section', 0, Pos('sub', ReadRaw(F)));
  finally
    A.Free;
    B.Free;
  end;
end;

{ another program has damaged the file: it is kept aside, all values are written }
procedure TTestSettings.DamagedMeanwhile;
var
  F: string;
  A: TSettingsFile;
begin
  F := FDir + 'meanwhile.json';
  WriteRaw(F, '{"s": {"a": 1, "b": 1}}');
  A := Loaded(F);
  try
    WriteRaw(F, '{"s": ');
    A.SetValue('s', 'a', TJSONIntegerNumber.Create(2));
    A.Save;
    AssertEquals('a', '2', InFile(F, 's', 'a'));
    AssertEquals('b', '1', InFile(F, 's', 'b'));
    AssertEquals('kept', '{"s": ', ReadRaw(F + '.broken'));
    // deleted: written again as a whole
    DeleteFile(F);
    A.SetValue('s', 'a', TJSONIntegerNumber.Create(3));
    A.Save;
    AssertEquals('b again', '1', InFile(F, 's', 'b'));
  finally
    A.Free;
    DeleteFile(F + '.broken');
  end;
end;

procedure TTestSettings.TakeFromFile;
var
  F: string;
  A, B: TSettingsFile;
begin
  F := FDir + 'take.json';
  WriteRaw(F, '{"s": {"a": 1, "b": 1, "c": 1}}');
  A := Loaded(F);
  B := Loaded(F);
  try
    AssertFalse('nothing new', B.TakeFromFile('s', ['a', 'b', 'c', 'd']));
    A.SetValue('s', 'a', TJSONIntegerNumber.Create(2));
    A.SetValue('s', 'c', TJSONIntegerNumber.Create(2));
    A.SetValue('s', 'd', TJSONIntegerNumber.Create(2));
    A.DeleteValue('s', 'b');
    A.Save;
    AssertTrue('new', B.TakeFromFile('s', ['a', 'b', 'd']));
    AssertEquals('a', 2, B.GetValue('s', 'a').AsInteger);
    AssertTrue('b', B.GetValue('s', 'b') = nil);
    AssertEquals('d', 2, B.GetValue('s', 'd').AsInteger);
    AssertEquals('c was not asked for', 1, B.GetValue('s', 'c').AsInteger);
    // taken values are no changes of its own
    A.SetValue('s', 'a', TJSONIntegerNumber.Create(3));
    A.Save;
    B.SetValue('s', 'e', TJSONIntegerNumber.Create(1));
    B.Save;
    AssertEquals('not brought back', '3', InFile(F, 's', 'a'));
  finally
    A.Free;
    B.Free;
  end;
end;

{ nothing is lost although they read and write at the same time }
procedure TTestSettings.ManyAtOnce;
var
  F: string;
  T: array[0..3] of TSaver;
  S: TSettingsFile;
  i, k: integer;
begin
  F := FDir + 'many.json';
  WriteRaw(F, '{}');
  for i := 0 to High(T) do
  begin
    T[i] := TSaver.Create(True);
    T[i].FileName := F;
    T[i].Key := Chr(Ord('a') + i);
    T[i].Start;
  end;
  for i := 0 to High(T) do
  begin
    T[i].WaitFor;
    AssertEquals('error', '', T[i].Error);
    T[i].Free;
  end;
  S := Loaded(F);
  try
    for i := 0 to High(T) do
      for k := 1 to 40 do
        AssertTrue(Chr(Ord('a') + i) + IntToStr(k),
          S.GetValue('t', Chr(Ord('a') + i) + IntToStr(k)) <> nil);
  finally
    S.Free;
  end;
end;

initialization
  RegisterTest(TTestSettings);
end.
