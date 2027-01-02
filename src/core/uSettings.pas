(*
  Tiny Hexer - settings file
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the settings are kept in memory and stored as a json file (utf-8):

    {
      "fmTinyHexer1Main": { "NumberFormat": 0, "Placement": { "binary": "2C000000..." } },
      "fmTinyHexer1Main\\Editor": { "c:\\data\\x.bin": { "value": "...", "time": 1234 } }
    }

  every section is one object on the top level, its name is the full path
  (parts separated by a backslash). a value is a string, a number, an object
  with a time stamp ("value" and "time") or binary data ("binary", hex text).
  section and value names are compared without regard to case.

  several instances of the program share the file. each keeps what it has read
  and changed itself; Save reads the file again and changes there only what is
  different from what this instance has read or saved before. a section with a
  value "Count" is a list and belongs together: it is replaced as a whole, or
  merged by its owner (MergeListWith).
*)

unit uSettings;

{$MODE DELPHI}

interface

uses
  Classes, SysUtils, fpjson;

// texts that are not valid utf-8 (a file in the ansi code page, or one damaged byte) are read
// byte by byte in the ansi code page, valid utf-8 around them stays as it is.
// uUtils.FileTextToUtf8 converts such files as a whole instead
function RepairUTF8(const S: string): string;

// the text without a leading utf-8 byte order mark
function StripUtf8Bom(const S: string): string;

{ keeps a damaged file aside as <name>.broken (.broken2 ... .broken100): False if
  there is no free name or the file cannot be renamed (it stays as it is) }
function MoveBrokenFile(const AFileName: string; out ABrokenName: string): boolean;

type
  { a list has been changed here, and maybe by another instance too. Base: as this
    instance has read or saved it last; Mine: as it is here; Theirs: as it is in the
    file. nil: there is none. Result: what is written, a new object }
  TListMerge = function(Base, Mine, Theirs: TJSONObject): TJSONObject;

  TSettingsFile = class
  private
    FFileName: string;
    FRoot: TJSONObject;
    // as read or saved last: what differs from it in FRoot was changed here
    FBase: TJSONObject;
    // the texts of the values that were missing when they were read
    FDefaults: TJSONObject;
    FModified: boolean;
    FReadOnly: boolean;
    function FindSection(const Section: string; CanCreate: boolean): TJSONObject;
    function Lock: TObject;
    // nil: no valid json. an empty object if there is no file. raises if it cannot be read
    function ReadFile: TJSONObject;
    // brings the changes made here into Root; False: there are none
    function Merge(Root: TJSONObject): boolean;
    function IsDefault(const Section, Name: string; Value: TJSONData): boolean;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    // reads the file; returns False (and starts empty) if it is not valid json
    function Load: boolean;
    // writes what has been changed here into the file
    procedure Save;
    // these values as they are in the file now; True if one is another than here
    function TakeFromFile(const Section: string; const Names: array of string): boolean;
    { the value is missing and counts as Default. saved with this text, it does not
      replace what another instance has saved meanwhile }
    procedure NoteDefault(const Section, Name, Default: string);
    // nil if there is no such value
    function GetValue(const Section, Name: string): TJSONData;
    // takes ownership of Value
    procedure SetValue(const Section, Name: string; Value: TJSONData);
    procedure DeleteValue(const Section, Name: string);
    // deletes the section and all sections below it
    procedure DeleteSection(const Section: string);
    // names of the values of a section
    procedure GetValueNames(const Section: string; Names: TStrings);
    // the section, if there is one, and all sections below it
    procedure GetSections(const Section: string; Names: TStrings);
    property FileName: string read FFileName;
    property Modified: boolean read FModified;
    // Save does nothing (a damaged file that could not be kept aside must not be overwritten)
    property ReadOnly: boolean read FReadOnly write FReadOnly;
  end;

// also from a unit initialization
procedure MergeListWith(const Section: string; Merge: TListMerge);
// the value of a section as text; '' if there is none
function SectionText(Section: TJSONObject; const Name: string): string;

// helpers for typed values
function JSONBinary(const Data; Size: integer): TJSONData;
function JSONToBinary(Value: TJSONData; Stream: TStream): boolean;
// binary data with an odd number of hex digits: JSONToBinary drops the last one
function JSONHalfByte(Value: TJSONData): boolean;
function JSONTimed(Value: TJSONData; Time: integer): TJSONData;
// the plain value of a timed value
function JSONPlain(Value: TJSONData): TJSONData;
function JSONTime(Value: TJSONData): integer;

implementation

uses
  jsonparser, LazUTF8, THAnsiText, THFileGate;

const
  KEY_BINARY = 'binary';
  KEY_VALUE = 'value';
  KEY_TIME = 'time';

resourcestring
  STR_NOT_ASIDE = '"%s" is damaged and could not be renamed.';

function MoveBrokenFile(const AFileName: string; out ABrokenName: string): boolean;
var
  i: integer;
begin
  ABrokenName := AFileName + '.broken';
  i := 1;
  while FileExists(ABrokenName) and (i < 100) do
  begin
    Inc(i);
    ABrokenName := AFileName + '.broken' + IntToStr(i);
  end;
  Result := (not FileExists(ABrokenName)) and OwnRename(AFileName, ABrokenName);
end;

{ TSettingsFile }

constructor TSettingsFile.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  FRoot := TJSONObject.Create;
  FBase := TJSONObject.Create;
  FDefaults := TJSONObject.Create;
end;

destructor TSettingsFile.Destroy;
begin
  FDefaults.Free;
  FBase.Free;
  FRoot.Free;
  inherited Destroy;
end;

// never nil. another instance has the file only for a moment
function TSettingsFile.Lock: TObject;
begin
  Result := TFileLock.Create(FFileName + '.lock', 5000);
end;

function TSettingsFile.ReadFile: TJSONObject;
var
  fs: TFileStream;
  d: TJSONData;
  t: string;
begin
  if not FileExists(FFileName) then
    Exit(TJSONObject.Create);
  t := '';
  try
    fs := TOwnFileStream.Create(FFileName, fmOpenRead or fmShareDenyWrite);
  except
    on E: EFOpenError do
      raise EOSError.Create(E.Message);
  end;
  try
    SetLength(t, fs.Size);
    if t <> '' then
      fs.ReadBuffer(t[1], Length(t));
  finally
    fs.Free;
  end;
  // a byte order mark (written by an editor) is no json
  t := StripUtf8Bom(t);
  // texts in the ansi code page
  if FindInvalidUTF8Codepoint(PChar(t), Length(t)) >= 0 then
    t := RepairUTF8(t);
  try
    d := GetJSON(t, True);
  except
    d := nil;
  end;
  if d is TJSONObject then
    Exit(TJSONObject(d));
  d.Free;
  Result := nil;
end;

function TSettingsFile.Load: boolean;
var
  l: TObject;
begin
  FreeAndNil(FRoot);
  FreeAndNil(FBase);
  FDefaults.Clear;
  FModified := False;
  l := Lock;
  try
    try
      FRoot := ReadFile;
    except
      // counts as damaged
    end;
  finally
    l.Free;
  end;
  Result := FRoot <> nil;
  if not Result then
    FRoot := TJSONObject.Create;
  FBase := TJSONObject(FRoot.Clone);
end;

procedure TSettingsFile.Save;
var
  l: TObject;
  r: TJSONObject;
  s: string;
begin
  if not FModified or FReadOnly then
    Exit;
  OwnFolder(ExtractFilePath(FFileName));
  r := nil;
  l := Lock;
  try
    if not FileExists(FFileName) then
      r := TJSONObject(FRoot.Clone)
    else
    begin
      r := ReadFile;
      if r = nil then
      begin
        // damaged meanwhile
        if not MoveBrokenFile(FFileName, s) then
          raise EOSError.CreateFmt(STR_NOT_ASIDE, [FFileName]);
        r := TJSONObject(FRoot.Clone);
      end
      else if not Merge(r) then
        FreeAndNil(r);
    end;
    if r <> nil then
      WriteFileAtomic(FFileName, r.FormatJSON);
  finally
    l.Free;
    r.Free;
  end;
  FreeAndNil(FBase);
  FBase := TJSONObject(FRoot.Clone);
  FModified := False;
end;

function SectionOf(Root: TJSONObject; const Section: string; CanCreate: boolean): TJSONObject;
var
  i: integer;
begin
  Result := nil;
  i := Root.IndexOfName(Section, True);
  if (i >= 0) and (Root.Items[i] is TJSONObject) then
    Result := TJSONObject(Root.Items[i])
  else
    if CanCreate then
    begin
      if i >= 0 then
        Root.Delete(i);
      Result := TJSONObject.Create;
      Root.Add(Section, Result);
    end;
end;

function ValueOf(Section: TJSONObject; const Name: string): TJSONData;
var
  i: integer;
begin
  Result := nil;
  if Section = nil then
    Exit;
  i := Section.IndexOfName(Name, True);
  if i >= 0 then
    Result := Section.Items[i];
end;

// takes Value over; nil: deletes it
procedure PutValue(Root: TJSONObject; const Section, Name: string; Value: TJSONData);
var
  o: TJSONObject;
  i: integer;
begin
  o := SectionOf(Root, Section, Value <> nil);
  if o = nil then
    Exit;
  i := o.IndexOfName(Name, True);
  if i >= 0 then
    o.Delete(i);
  if Value <> nil then
    o.Add(Name, Value);
end;

function CopyOf(Value: TJSONData): TJSONData;
begin
  Result := nil;
  if Value <> nil then
    Result := Value.Clone;
end;

function SameValue(A, B: TJSONData): boolean;
begin
  if (A = nil) or (B = nil) then
    Result := A = B
  else
    Result := A.AsJSON = B.AsJSON;
end;

// the names of both, each once
procedure AllNames(A, B: TJSONObject; Names: TStrings);
var
  i: integer;
begin
  Names.Clear;
  if A <> nil then
    for i := 0 to A.Count - 1 do
      Names.Add(A.Names[i]);
  if B <> nil then
    for i := 0 to B.Count - 1 do
      if (A = nil) or (A.IndexOfName(B.Names[i], True) < 0) then
        Names.Add(B.Names[i]);
end;

function PlainText(Value: TJSONData): string;
begin
  Value := JSONPlain(Value);
  Result := #0;
  if (Value is TJSONString) or (Value is TJSONNumber) then
    Result := Value.AsString;
end;

var
  ListMerges: array of record
    Section: string;
    Merge: TListMerge;
  end;

procedure MergeListWith(const Section: string; Merge: TListMerge);
begin
  SetLength(ListMerges, Length(ListMerges) + 1);
  ListMerges[High(ListMerges)].Section := Section;
  ListMerges[High(ListMerges)].Merge := Merge;
end;

function SectionText(Section: TJSONObject; const Name: string): string;
begin
  Result := PlainText(ValueOf(Section, Name));
  if Result = #0 then
    Result := '';
end;

function MergedList(const Section: string; Base, Mine, Theirs: TJSONObject): TJSONObject;
var
  i: integer;
begin
  for i := 0 to High(ListMerges) do
    if SameText(ListMerges[i].Section, Section) then
      Exit(ListMerges[i].Merge(Base, Mine, Theirs));
  Result := nil;
  if Mine <> nil then
    Result := TJSONObject(Mine.Clone);
end;

function TSettingsFile.IsDefault(const Section, Name: string; Value: TJSONData): boolean;
var
  d: TJSONData;
begin
  d := ValueOf(SectionOf(FDefaults, Section, False), Name);
  Result := (d <> nil) and (d.AsString = PlainText(Value));
end;

procedure TSettingsFile.NoteDefault(const Section, Name, Default: string);
begin
  PutValue(FDefaults, Section, Name, TJSONString.Create(Default));
end;

function TSettingsFile.Merge(Root: TJSONObject): boolean;
const
  LIST_COUNT = 'Count';
var
  sections, names: TStringList;
  sec, name: string;
  mine, base, list: TJSONObject;
  i, k: integer;
  v, old, count: TJSONData;
begin
  Result := False;
  sections := TStringList.Create;
  names := TStringList.Create;
  try
    AllNames(FBase, FRoot, sections);
    for i := 0 to sections.Count - 1 do
    begin
      sec := sections[i];
      mine := SectionOf(FRoot, sec, False);
      base := SectionOf(FBase, sec, False);
      count := ValueOf(mine, LIST_COUNT);
      if (count <> nil) or (ValueOf(base, LIST_COUNT) <> nil) then
      begin
        if SameValue(mine, base) then
          Continue;
        // an empty list that was not there at the start has not been changed
        if (base = nil) and (PlainText(count) = '0') and (SectionOf(Root, sec, False) <> nil) then
          Continue;
        list := MergedList(sec, base, mine, SectionOf(Root, sec, False));
        k := Root.IndexOfName(sec, True);
        if k >= 0 then
          Root.Delete(k);
        if list <> nil then
          Root.Add(sec, list);
        Result := True;
        Continue;
      end;
      AllNames(base, mine, names);
      for k := 0 to names.Count - 1 do
      begin
        name := names[k];
        v := ValueOf(mine, name);
        old := ValueOf(base, name);
        if SameValue(v, old) then
          Continue;
        if (old = nil) and IsDefault(sec, name, v) and
          (ValueOf(SectionOf(Root, sec, False), name) <> nil) then
          Continue;
        PutValue(Root, sec, name, CopyOf(v));
        Result := True;
      end;
      // deleted here as a whole, and nobody else has added something
      if mine = nil then
      begin
        k := Root.IndexOfName(sec, True);
        if (k >= 0) and (Root.Items[k] is TJSONObject) and (Root.Items[k].Count = 0) then
          Root.Delete(k);
      end;
    end;
  finally
    names.Free;
    sections.Free;
  end;
end;

function TSettingsFile.TakeFromFile(const Section: string; const Names: array of string): boolean;
var
  l: TObject;
  r: TJSONObject;
  v: TJSONData;
  n: string;
begin
  Result := False;
  r := nil;
  l := Lock;
  try
    if FileExists(FFileName) then
      r := ReadFile;
  finally
    l.Free;
  end;
  if r <> nil then
  try
    for n in Names do
    begin
      v := ValueOf(SectionOf(r, Section, False), n);
      if SameValue(v, GetValue(Section, n)) then
        Continue;
      PutValue(FRoot, Section, n, CopyOf(v));
      PutValue(FBase, Section, n, CopyOf(v));
      Result := True;
    end;
  finally
    r.Free;
  end;
end;

function TSettingsFile.FindSection(const Section: string;
  CanCreate: boolean): TJSONObject;
begin
  Result := SectionOf(FRoot, Section, CanCreate);
end;

function TSettingsFile.GetValue(const Section, Name: string): TJSONData;
begin
  Result := ValueOf(FindSection(Section, False), Name);
end;

procedure TSettingsFile.SetValue(const Section, Name: string; Value: TJSONData);
begin
  PutValue(FRoot, Section, Name, Value);
  FModified := True;
end;

procedure TSettingsFile.DeleteValue(const Section, Name: string);
var
  o: TJSONObject;
  i: integer;
begin
  o := FindSection(Section, False);
  if o <> nil then
  begin
    i := o.IndexOfName(Name, True);
    if i >= 0 then
    begin
      o.Delete(i);
      FModified := True;
    end;
  end;
end;

procedure TSettingsFile.DeleteSection(const Section: string);
var
  i: integer;
  sub: string;
begin
  sub := UpperCase(Section) + '\';
  for i := FRoot.Count - 1 downto 0 do
    if SameText(FRoot.Names[i], Section) or
      (Pos(sub, UpperCase(FRoot.Names[i])) = 1) then
    begin
      FRoot.Delete(i);
      FModified := True;
    end;
end;

procedure TSettingsFile.GetValueNames(const Section: string; Names: TStrings);
var
  o: TJSONObject;
  i: integer;
begin
  Names.Clear;
  o := FindSection(Section, False);
  if o <> nil then
    for i := 0 to o.Count - 1 do
      Names.Add(o.Names[i]);
end;

procedure TSettingsFile.GetSections(const Section: string; Names: TStrings);
var
  i: integer;
begin
  Names.Clear;
  for i := 0 to FRoot.Count - 1 do
    if SameText(FRoot.Names[i], Section) or
      SameText(Copy(FRoot.Names[i], 1, Length(Section) + 1), Section + '\') then
      Names.Add(FRoot.Names[i]);
end;

{ helpers }

function StripUtf8Bom(const S: string): string;
begin
  Result := S;
  if Copy(Result, 1, 3) = #$EF#$BB#$BF then
    Delete(Result, 1, 3);
end;

function RepairUTF8(const S: string): string;
var
  i, n: integer;
begin
  Result := '';
  i := 1;
  while i <= Length(S) do
  begin
    if Ord(S[i]) < $80 then
      n := 1
    else
    begin
      n := UTF8CodepointSize(@S[i]);
      if (n < 2) or (i + n - 1 > Length(S)) or
        (FindInvalidUTF8Codepoint(@S[i], n) >= 0) then
        n := 0;
    end;
    if n = 0 then
    begin
      Result := Result + UTF8Encode(UnicodeString(AnsiByteToWide(S[i])));
      Inc(i);
    end
    else
    begin
      Result := Result + Copy(S, i, n);
      Inc(i, n);
    end;
  end;
end;

function JSONBinary(const Data; Size: integer): TJSONData;
var
  s: string;
  p: PByte;
  i: integer;
begin
  SetLength(s, Size * 2);
  p := @Data;
  for i := 0 to Size - 1 do
  begin
    s[i * 2 + 1] := IntToHex(p[i], 2)[1];
    s[i * 2 + 2] := IntToHex(p[i], 2)[2];
  end;
  Result := TJSONObject.Create([KEY_BINARY, s]);
end;

function JSONToBinary(Value: TJSONData; Stream: TStream): boolean;
var
  s: string;
  i: integer;
  b: Byte;
begin
  Result := (Value is TJSONObject) and
    (TJSONObject(Value).Find(KEY_BINARY) is TJSONString);
  if not Result then
    Exit;
  s := TJSONObject(Value).Strings[KEY_BINARY];
  for i := 1 to Length(s) div 2 do
  begin
    b := StrToIntDef('$' + Copy(s, i * 2 - 1, 2), 0);
    Stream.WriteBuffer(b, 1);
  end;
end;

function JSONHalfByte(Value: TJSONData): boolean;
begin
  Result := (Value is TJSONObject) and
    (TJSONObject(Value).Find(KEY_BINARY) is TJSONString) and
    Odd(Length(TJSONObject(Value).Strings[KEY_BINARY]));
end;

function JSONTimed(Value: TJSONData; Time: integer): TJSONData;
begin
  Result := TJSONObject.Create;
  TJSONObject(Result).Add(KEY_VALUE, Value);
  TJSONObject(Result).Add(KEY_TIME, Time);
end;

function JSONPlain(Value: TJSONData): TJSONData;
var
  i: integer;
begin
  Result := Value;
  if Value is TJSONObject then
  begin
    i := TJSONObject(Value).IndexOfName(KEY_VALUE);
    if i >= 0 then
      Result := TJSONObject(Value).Items[i];
  end;
end;

function JSONTime(Value: TJSONData): integer;
begin
  Result := 0;
  // a value of a wrong type (edited by hand) counts as missing
  if (Value is TJSONObject) and (TJSONObject(Value).Find(KEY_TIME) is TJSONIntegerNumber) then
    Result := TJSONObject(Value).Integers[KEY_TIME];
end;

end.
