(*
  Tiny Hexer - loading and saving of window states and options
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uPersistence;

{$MODE DELPHI}

interface
uses
  Classes, Forms, Windows, SysUtils, uSettings, fpjson;

function LoadConfigString(fm: TForm; SKey, SDefault: string; Section: string =
  ''): string;
procedure SaveConfigString(fm: TForm; SKey, SValue: string;
  Section: string = ''; UpdateTimeStamp: boolean = False);
function LoadConfigInt(fm: TForm; SKey: string; IDefault: Int64; Section: string
  =
  ''): Int64;
// like LoadConfigInt, a value outside Lo..Hi (an enumeration of an edited file) gives IDefault
function LoadConfigRange(fm: TForm; SKey: string; IDefault, Lo, Hi: Int64;
  Section: string = ''): Int64;
// everything but 0 is True (a cast would keep the number, which equals neither True nor False)
function LoadConfigBool(fm: TForm; SKey: string; Default: Boolean; Section: string = ''): Boolean;
// numbers in the sections of the modules, written as text: '1' is
// 1 there, LoadConfigInt takes a single character for its code
function LoadOptionInt(const Section, Key: string; Default: Int64): Int64;
procedure SaveOptionInt(const Section, Key: string; Value: Int64);

procedure SaveConfigInt(fm: TForm; SKey: string; IValue: Int64; Section: string
  =
  '');
procedure LoadConfigData(fm: TForm; str: TStream; SKey: string = '';
  SSection: string = '');
procedure SaveConfigData(fm: TForm; str: TStream; SKey: string = '';
  SSection: string = '');

// one value; without a name nothing happens
procedure DeleteConfig(fm: TForm; const Section, Name: string);
procedure DeleteConfigSection(fm: TForm; const Section: string = ''); overload;
// without the values whose names end like this, and without sections below
procedure DeleteConfigSection(fm: TForm; const Section: string;
  const AKeepSuffixes: array of string); overload;

{ values of Section as text, one Name=Value in each line, for scripts. Names: divided by
  spaces; "items\" is all of the section below, its values are items\0\Id=... }
function ConfigText(const Section, Names: string): string;
{ a value without a line stays; the lines of a section below replace all of it.
  False: there is a line that is none of Names, nothing is changed }
function SetConfigText(const Section, Names, Text: string): Boolean;

procedure LoadWindowState(wnd: THandle; Name: string); overload;
procedure LoadWindowState(fm: TForm); overload;
procedure SaveWindowState(wnd: THandle; Name: string; State: TWindowState;
  Visible: boolean); overload;
procedure SaveWindowState(fm: TForm); overload;
// the normal (not maximized) place stored for a window, False if none
function StoredWindowRect(const Name: string; out R: TRect): boolean;


function Reg_GetValue(const Area: string; Key, Name: string; var Value: string): Boolean;
procedure Reg_DeleteKey(const Area: string; Key: string);
procedure Reg_DeleteValue(const Area: string; Key, Name: string);
procedure Reg_SetString(const Area: string; Key, Name, Value: string);
procedure Reg_SetCardinal(const Area: string; Key, Name: string; const Value: Cardinal);

procedure CheckDatabase;
procedure FlushSettings;
// takes these values as another instance has saved them; True: one has changed
function ReloadConfig(fm: TForm; const Keys: array of string): Boolean;

implementation
uses                                        
  uUtils, StrUtils, Registry, THHexEditorEx,
  THFileGate, uCmdEffect, uPermit;

// window state loading/saving
// config persistence

// section of a form setting: "<form>\<section>", "_" for an empty one
function SectionName(fm: TForm; sec: string): string;
begin
  if fm <> nil then
    Result := fm.Name + '\' + sec
  else
    Result := sec;
  while (Result <> '') and (Result[1] = '\') do
    Delete(Result, 1, 1);
  Result := ExcludeTrailingPathDelimiter(Result);
  if Result = '' then
    Result := '_';
end;

// strings with #0 cannot be kept in json text, they are stored as binary data
function StringValue(const s: string): TJSONData;
begin
  if Pos(#0, s) > 0 then
    Result := JSONBinary(Pointer(s)^, Length(s))
  else
    Result := TJSONString.Create(s);
end;

function ValueString(d: TJSONData; var s: string): boolean;
var
  ms: TMemoryStream;
begin
  d := JSONPlain(d);
  Result := d is TJSONString;
  if Result then
    s := d.AsString
  else
  begin
    ms := TMemoryStream.Create;
    try
      Result := JSONToBinary(d, ms);
      if Result then
        SetString(s, PChar(ms.Memory), ms.Size);
    finally
      ms.Free;
    end;
  end;
end;

// a text or a number
function ValueText(d: TJSONData; out s: string): boolean;
begin
  s := '';
  d := JSONPlain(d);
  Result := (d is TJSONString) or (d is TJSONNumber);
  if Result then
    s := d.AsString;
end;

// a number as Int64; False for no number or one out of its range (1e300 of an
// edited file would raise in Round)
function NumberValue(d: TJSONData; out I: Int64): boolean;
var
  f: Double;
begin
  Result := False;
  I := 0;
  if d is TJSONFloatNumber then
  begin
    f := d.AsFloat;
    Result := (f >= -9.2e18) and (f <= 9.2e18);
    if Result then
      I := Round(f);
  end
  else if d is TJSONQWordNumber then
  begin
    // above High(Int64) AsInt64 would wrap to a negative number
    Result := d.AsQWord <= QWord(High(Int64));
    if Result then
      I := d.AsInt64;
  end
  else if d is TJSONNumber then
  begin
    I := d.AsInt64;
    Result := True;
  end;
end;

// window state loading/saving

procedure LoadWindowState(fm: TForm);
begin
  LoadWindowState(fm.Handle, fm.Name);
end;

procedure LoadWindowState(wnd: THandle; Name: string);
var
  pl, pl1: TWindowPlacement;
  w, h: integer;
  ms: TMemoryStream;
begin
  if  DEF_FORCENOSETTINGS then
    exit;
  ms := TMemoryStream.Create;
  try
    if JSONToBinary(SettingsFile.GetValue(SectionName(nil, Name), 'Placement'), ms) and
      (ms.Size = sizeof(TWindowPlacement)) then
    begin
      pl := PWindowPlacement(ms.Memory)^;
      if (GetWindowLong(wnd, GWL_STYLE) and WS_THICKFRAME) = 0 then
      begin
        pl1.length := sizeof(pl1);
        if GetWindowPlacement(wnd, @pl1) then
        begin
          w := pl1.rcNormalPosition.Right - pl1.rcNormalPosition.Left;
          h := pl1.rcNormalPosition.Bottom - pl1.rcNormalPosition.Top;
          pl.rcNormalPosition.Right := pl.rcNormalPosition.Left + w;
          pl.rcNormalPosition.Bottom := pl.rcNormalPosition.Top + h;
        end;
      end;
      SetWindowPlacement(wnd, @pl);
    end;
  finally
    ms.Free;
  end;
end;

function StoredWindowRect(const Name: string; out R: TRect): boolean;
var
  ms: TMemoryStream;
begin
  FillChar(R, SizeOf(R), 0);
  Result := False;
  if DEF_FORCENOSETTINGS then
    exit;
  ms := TMemoryStream.Create;
  try
    if JSONToBinary(SettingsFile.GetValue(SectionName(nil, Name), 'Placement'), ms) and
      (ms.Size = sizeof(TWindowPlacement)) then
    begin
      R := PWindowPlacement(ms.Memory)^.rcNormalPosition;
      Result := (R.Right > R.Left) and (R.Bottom > R.Top);
    end;
  finally
    ms.Free;
  end;
end;

procedure SaveWindowState(fm: TForm);
begin
  SaveWindowState(fm.Handle, fm.Name, fm.WindowState, fm.Visible);
end;

procedure SaveWindowState(wnd: THandle; Name: string; State: TWindowState;
  Visible: boolean);
var
  p: TWindowPlacement;
begin
  if  DEF_FORCENOSETTINGS then
    exit;
  p.length := sizeof(TWindowPlacement);
  GetWindowPlacement(wnd, @p);
  if State = wsMaximized then
    p.showCmd := SW_SHOWMAXIMIZED;
  if not Visible then
    p.showCmd := SW_HIDE;
  SettingsFile.SetValue(SectionName(nil, Name), 'Placement', JSONBinary(p, p.length));
end;

function LoadConfigString(fm: TForm; SKey, SDefault: string; Section: string =
  ''): string;
var
  d: TJSONData;
begin
  Result := '';
  if DEF_FORCENOSETTINGS then
    Exit(SDefault);
  d := SettingsFile.GetValue(SectionName(fm, Section), SKey);
  if d = nil then
    SettingsFile.NoteDefault(SectionName(fm, Section), SKey, SDefault);
  if not ValueString(d, Result) then
    Result := SDefault;
end;

procedure SaveConfigString(fm: TForm; SKey, SValue: string;
  Section: string = ''; UpdateTimeStamp: boolean = False);
var
  d: TJSONData;
begin
  if DEF_FORCENOSETTINGS then
    exit;
  d := StringValue(SValue);
  if UpdateTimeStamp then
    d := JSONTimed(d, DateTimeToFileDate(Now));
  SettingsFile.SetValue(SectionName(fm, Section), SKey, d);
end;

function LoadConfigInt(fm: TForm; SKey: string; IDefault: Int64; Section: string
  =
  ''): Int64;
var
  d: TJSONData;
  s: string;
  i: Int64;
begin
  Result := IDefault;
  if DEF_FORCENOSETTINGS then
    exit;
  d := JSONPlain(SettingsFile.GetValue(SectionName(fm, Section), SKey));
  if d = nil then
    SettingsFile.NoteDefault(SectionName(fm, Section), SKey, IntToStr(IDefault));
  if d is TJSONNumber then
  begin
    if NumberValue(d, i) then
      Result := i;
  end
  else
    if ValueString(d, s) then
      // a single character is its code
      if Length(s) = 1 then
        Result := Ord(s[1])
      else
        Result := StrToInt64Def(s, IDefault);
end;

function LoadConfigBool(fm: TForm; SKey: string; Default: Boolean; Section: string): Boolean;
begin
  Result := LoadConfigInt(fm, SKey, Ord(Default), Section) <> 0;
end;

function LoadOptionInt(const Section, Key: string; Default: Int64): Int64;
begin
  if not TryStrToInt64(LoadConfigString(nil, Key, '', Section), Result) then
    Result := LoadConfigInt(nil, Key, Default, Section);
end;

procedure SaveOptionInt(const Section, Key: string; Value: Int64);
begin
  SaveConfigString(nil, Key, IntToStr(Value), Section);
end;

function LoadConfigRange(fm: TForm; SKey: string; IDefault, Lo, Hi: Int64;
  Section: string = ''): Int64;
begin
  Result := LoadConfigInt(fm, SKey, IDefault, Section);
  if (Result < Lo) or (Result > Hi) then
    Result := IDefault;
end;

procedure SaveConfigInt(fm: TForm; SKey: string; IValue: Int64; Section: string
  =
  '');
begin
  if DEF_FORCENOSETTINGS then
    exit;
  SettingsFile.SetValue(SectionName(fm, Section), SKey, TJSONInt64Number.Create(IValue));
end;

procedure LoadConfigData(fm: TForm; str: TStream; SKey: string = '';
  SSection: string = '');
begin
  if DEF_FORCENOSETTINGS then
    exit;
  if sKey = '' then
    sKey := '(Data)';
  JSONToBinary(SettingsFile.GetValue(SectionName(fm, SSection), SKey), str);
end;

procedure SaveConfigData(fm: TForm; str: TStream; SKey: string = '';
  SSection: string = '');
var
  Stream: TMemoryStream;
begin
  if DEF_FORCENOSETTINGS then
    exit;
  if sKey = '' then
    sKey := '(Data)';
  Stream := TMemoryStream.Create;
  try
    Stream.CopyFrom(str, str.Size - str.Position);
    SettingsFile.SetValue(SectionName(fm, SSection), sKey,
      JSONBinary(Stream.Memory^, Stream.Size));
  finally
    Stream.Free;
  end;
end;

procedure DeleteConfig(fm: TForm; const Section, Name: string);
begin
  if DEF_FORCENOSETTINGS or (Name = '') then
    exit;
  SettingsFile.DeleteValue(SectionName(fm, Section), Name);
end;

procedure DeleteConfigSection(fm: TForm; const Section: string = '');
begin
  if DEF_FORCENOSETTINGS then
    exit;
  SettingsFile.DeleteSection(SectionName(fm, Section));
end;

procedure DeleteConfigSection(fm: TForm; const Section: string;
  const AKeepSuffixes: array of string);
var
  Names: TStringList;
  Name, Suffix: string;
  Keep: Boolean;
begin
  if DEF_FORCENOSETTINGS then
    exit;
  Names := TStringList.Create;
  try
    SettingsFile.GetValueNames(SectionName(fm, Section), Names);
    for Name in Names do
    begin
      Keep := False;
      for Suffix in AKeepSuffixes do
        Keep := Keep or AnsiEndsText(Suffix, Name);
      if not Keep then
        SettingsFile.DeleteValue(SectionName(fm, Section), Name);
    end;
  finally
    Names.Free;
  end;
end;

function ConfigText(const Section, Names: string): string;
var
  Name, Sec, Path, Value: string;
  Secs, Values: TStringList;

  procedure Add(const ASection, AName, ALine: string);
  begin
    if ValueText(SettingsFile.GetValue(ASection, AName), Value) then
      Result := Result + ALine + '=' + StringReplace(StringReplace(Value, #13, ' ',
        [rfReplaceAll]), #10, ' ', [rfReplaceAll]) + #13#10;
  end;

begin
  Result := '';
  if DEF_FORCENOSETTINGS then
    Exit;
  Secs := TStringList.Create;
  Values := TStringList.Create;
  try
    for Name in Names.Split([' ']) do
      if Name.EndsWith('\') then
      begin
        SettingsFile.GetSections(Section + '\' + ExcludeTrailingPathDelimiter(Name), Secs);
        for Sec in Secs do
        begin
          Path := Copy(Sec, Length(Section) + 2, MaxInt) + '\';
          SettingsFile.GetValueNames(Sec, Values);
          for Value in Values.ToStringArray do
            Add(Sec, Value, Path + Value);
        end;
      end
      else
        Add(Section, Name, Name);
  finally
    Values.Free;
    Secs.Free;
  end;
end;

function SetConfigText(const Section, Names, Text: string): Boolean;
var
  Lines: TStringList;
  All: TStringArray;
  Line, Path, Name, Below: string;
  Write: Boolean;
  p: Integer;
begin
  All := Names.Split([' ']);
  Below := '';
  Lines := TStringList.Create;
  try
    Lines.Text := Text;
    // looks through all of it first
    for Write := False to True do
      for Line in Lines do
      begin
        p := Pos('=', Line);
        if Line = '' then
          Continue;
        Path := Copy(Line, 1, p - 1);
        p := LastDelimiter('\', Path);
        Name := Copy(Path, p + 1, MaxInt);
        Path := Copy(Path, 1, p);
        if not Write then
        begin
          if (Name = '') or (Path = '') and (AnsiIndexText(Name, All) < 0) or (Path <> '') and
            (AnsiIndexText(Copy(Path, 1, Pos('\', Path)), All) < 0) then
            Exit(False);
        end
        else if not DEF_FORCENOSETTINGS then
        begin
          if (Path <> '') and (Pos(#10 + LowerCase(Copy(Path, 1, Pos('\', Path))), Below) = 0) then
          begin
            Below := Below + #10 + LowerCase(Copy(Path, 1, Pos('\', Path)));
            DeleteConfigSection(nil, Section + '\' + Copy(Path, 1, Pos('\', Path) - 1));
          end;
          SaveConfigString(nil, Name, Copy(Line, Pos('=', Line) + 1, MaxInt),
            ExcludeTrailingPathDelimiter(Section + '\' + Path));
        end;
      end;
    Result := True;
  finally
    Lines.Free;
  end;
end;

procedure FlushSettings;
begin
  if not DEF_FORCENOSETTINGS then
    SettingsFile.Save;
end;

function ReloadConfig(fm: TForm; const Keys: array of string): Boolean;
begin
  Result := not DEF_FORCENOSETTINGS and SettingsFile.TakeFromFile(SectionName(fm, ''), Keys);
end;

const
  HKEY_SETTINGS = DWORD($A0000000);
  HKEY_SHARED_SETTINGS = DWORD($A0000001);
  SHARED_ROOT = 'HKEY_SHARED_SETTINGS';
  // the section of the settings file for the scripts, each has an area below it
  SCRIPT_SECTION = 'Scripts';
  // and for the values that scripts share, the name is below it
  SHARED_SECTION = 'Shared script settings';

resourcestring
  STR_SHARED_NAME = 'There is no name in "%s". It has to be ' + SHARED_ROOT + '\<name>.';


// registry for scripting
function Reg_ExtractRootKey(var Key: string): HKEY;
const
  REG_ROOT: array[0..13] of string = (
    'HKEY_CLASSES_ROOT', 'HKCR',
    'HKEY_CURRENT_USER', 'HKCU',
    'HKEY_LOCAL_MACHINE', 'HKLM',
    'HKEY_USERS', 'HKU',
    'HKEY_PERFORMANCE_DATA',
    'HKEY_CURRENT_CONFIG',
    'HKEY_DYN_DATA',
    'HKEY_SETTINGS', 'HKS',
    SHARED_ROOT
    );
var
  i: integer;
  k: string;
begin
  if (Pos('%APPREGKEY%', UpperCase(Key)) = 1) then
  begin
    Delete(Key, 1, 11);
    i := Pos('\', Key);
    if i = 1 then
      Delete(Key, 1, 1);
    Result := HKEY_SETTINGS;
    Exit;
  end;
  if (Pos('\%APPREGKEY%', UpperCase(Key)) = 1) then
  begin
    Delete(Key, 1, 12);
    i := Pos('\', Key);
    if i = 1 then
      Delete(Key, 1, 1);
    Result := HKEY_SETTINGS;
    Exit;
  end;
  Result := HKEY_CURRENT_USER;
  i := Pos('\', Key);
  if i = 1 then
    Delete(Key, 1, 1);
  i := Pos('\', Key);
  if i > 1 then
  begin
    k := Copy(Key, 1, i - 1);
    Key := Copy(Key, i + 1, MaxInt);
    case AnsiIndexText(k, REG_ROOT) of
      0, 1: Result := HKEY_CLASSES_ROOT;
      2, 3: ;
      4, 5: Result := HKEY_LOCAL_MACHINE;
      6, 7: Result := HKEY_USERS;
      8: Result := HKEY_PERFORMANCE_DATA;
      9: Result := HKEY_CURRENT_CONFIG;
      10: Result := HKEY_DYN_DATA;
      11, 12: Result := HKEY_SETTINGS;
      13: Result := HKEY_SHARED_SETTINGS;
    else
      Key := k + '\' + Key;
    end;
  end
  else
    case AnsiIndexText(Key, REG_ROOT) of
      11, 12:
        begin
          Result := HKEY_SETTINGS;
          Key := '';
        end;
      13:
        begin
          Result := HKEY_SHARED_SETTINGS;
          Key := '';
        end;
    end;
  if Copy(Key, 1, 1) <> '\' then
    Key := '\' + Key;

end;

// the root key of Key, asks before the registry is used. for HKEY_SETTINGS Key
// becomes a section below the area of the script: no key leads to the settings of
// the program or to another area. reading there is free, writing has an effect of
// its own. HKEY_SHARED_SETTINGS\<name> is there for all scripts, it has effects of
// its own as well. both have the result HKEY_SETTINGS
function Reg_Open(AEffect: TCmdEffect; const Area: string; var Key: string; const AHint: string = ''): HKEY;
var
  Full, Name: string;
begin
  Full := Key;
  Result := Reg_ExtractRootKey(Key);
  if Result = HKEY_SETTINGS then
  begin
    Key := SCRIPT_SECTION + '\' + Area + '\' + SectionName(nil, Key);
    if AEffect <> ceRegRead then
      PermitCheck(ceScriptSettingsWrite, Full + AHint);
  end
  else if Result = HKEY_SHARED_SETTINGS then
  begin
    Result := HKEY_SETTINGS;
    Key := SectionName(nil, Key);
    Name := Trim(Copy(Key, 1, Pos('\', Key + '\') - 1));
    if (Name = '') or (Name = SectionName(nil, '')) then
      raise Exception.CreateFmt(STR_SHARED_NAME, [Full]);
    Key := SHARED_SECTION + '\' + Name + Copy(Key, Pos('\', Key + '\'), MaxInt);
    if AEffect = ceRegRead then
      PermitCheck(ceSharedSettingsRead, SHARED_ROOT + '\' + Name)
    else
      PermitCheck(ceSharedSettingsWrite, SHARED_ROOT + '\' + Name + AHint);
  end
  else
    PermitCheck(AEffect, Full + AHint);
end;

function Reg_GetValue(const Area: string; Key, Name: string; var Value: string): Boolean;
var
  vd: TRegDataInfo;
  hk: HKEY;
  oreg: TRegistry;
  d: TJSONData;
  i: Int64;
begin
  hk := Reg_Open(ceRegRead, Area, Key);
  Result := False;
  if hk = HKEY_SETTINGS then
  begin
    if DEF_FORCENOSETTINGS then
      exit;
    d := JSONPlain(SettingsFile.GetValue(Key, Name));
    if d is TJSONNumber then
    begin
      Result := NumberValue(d, i);
      if Result then
        Value := IntToStr(Cardinal(i));
    end
    else
      Result := ValueString(d, Value);
  end
  else
  begin
    oReg := TRegistry.Create(KEY_READ);
    try
      oReg.RootKey := hk;
      if oReg.OpenKeyReadOnly(Key) and oReg.GetDataInfo(Name, vd) then
      begin
        case vd.RegData of
          rdString, rdExpandString:
            begin
              Value := oReg.ReadString(Name);
              Result := True;
            end;
          rdInteger:
            begin
              Value := IntToStr(Cardinal(oReg.ReadInteger(Name)));
              Result := True;
            end;
        end;
      end;
    finally
      oReg.Free;
    end;
  end;
end;

procedure Reg_DeleteKey(const Area: string; Key: string);
var
  hk: HKEY;
  err: LongInt;
begin
  hk := Reg_Open(ceRegWrite, Area, Key, ' (delete the whole key)');
  if hk = HKEY_SETTINGS then
  begin
    if DEF_FORCENOSETTINGS then
      exit;
    SettingsFile.DeleteSection(Key);
  end
  else
  begin
    // with the subkeys (TRegistry.DeleteKey of fpc fails on them)
    err := RegDeleteKeyTree(hk, Key);
    if err <> ERROR_SUCCESS then
      RaiseLastOSError(err);
  end;
end;

procedure Reg_DeleteValue(const Area: string; Key, Name: string);
var
  hk: HKEY;
  oreg: TRegistry;
  b: boolean;
  err: LongInt;
begin
  hk := Reg_Open(ceRegWrite, Area, Key);
  if hk = HKEY_SETTINGS then
  begin
    if DEF_FORCENOSETTINGS then
      exit;
    SettingsFile.DeleteValue(Key, Name);
  end
  else
  begin
    b := False;
    err := ERROR_SUCCESS;
    oReg := TRegistry.Create();
    try
      oReg.RootKey := hk;
      if oReg.KeyExists(Key) then
      begin
        if oReg.OpenKey(Key, False) then
        begin
          if oReg.ValueExists(Name) then
            b := oReg.DeleteValue(Name)
          else
            b := True;
        end;
      end
      else
        b := True;
      // the registry functions return their error, GetLastError is not set
      if not b then
        err := oReg.LastError;
    finally
      oReg.Free;
    end;
    if not b then
      RaiseLastOSError(err);
  end;
end;

procedure Reg_SetString(const Area: string; Key, Name, Value: string);
var
  hk: HKEY;
  oreg: TRegistry;
  b: boolean;
  err: LongInt;
begin
  hk := Reg_Open(ceRegWrite, Area, Key);
  if hk = HKEY_SETTINGS then
  begin
    if DEF_FORCENOSETTINGS then
      exit;
    SettingsFile.SetValue(Key, Name, StringValue(Value));
  end
  else
  begin
    b := False;
    err := ERROR_SUCCESS;
    oReg := TRegistry.Create();
    try
      oReg.RootKey := hk;
      if oReg.OpenKey(Key, True) then
      begin
        // the stored size of a string includes its #0, WriteString of fpc leaves it out
        oReg.WriteString(Name, Value + #0);
        b := True;
      end
      else
        err := oReg.LastError;
    finally
      oReg.Free;
    end;
    // a failed write raises ERegistryException itself
    if not b then
      RaiseLastOSError(err);
  end;
end;

procedure Reg_SetCardinal(const Area: string; Key, Name: string; const Value: Cardinal);
var
  hk: HKEY;
  oreg: TRegistry;
  b: boolean;
  err: LongInt;
begin
  hk := Reg_Open(ceRegWrite, Area, Key);
  if hk = HKEY_SETTINGS then
  begin
    if DEF_FORCENOSETTINGS then
      exit;
    SettingsFile.SetValue(Key, Name,
      TJSONIntegerNumber.Create(Integer(Value)));
  end
  else
  begin
    b := False;
    err := ERROR_SUCCESS;
    oReg := TRegistry.Create();
    try
      oReg.RootKey := hk;
      if oReg.OpenKey(Key, True) then
      begin
        oReg.WriteInteger(Name, Integer(Value));
        b := True;
      end
      else
        err := oReg.LastError;
    finally
      oReg.Free;
    end;
    // a failed write raises ERegistryException itself
    if not b then
      RaiseLastOSError(err);
  end;
end;


const
  CacheKey = 'fmtinyhexer1main\Editor';
  // number of files whose editor settings are kept
  CacheSize = 64;

var
  _Checked: boolean = False;

function CompareTimeDesc(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := PtrInt(List.Objects[Index2]) - PtrInt(List.Objects[Index1]);
end;

// keeps the settings of the CacheSize files used last (value names without
// "|"); "<file>|cv" and "<file>|bm" go with their file
procedure CleanupEditorCache;
var
  names, files: TStringList;
  i, p: integer;
begin
  if DEF_FORCENOSETTINGS then
    exit;
  names := TStringList.Create;
  files := TStringList.Create;
  try
    SettingsFile.GetValueNames(CacheKey, names);
    for i := 0 to names.Count - 1 do
      if Pos('|', names[i]) = 0 then
        files.AddObject(names[i],
          TObject(PtrInt(JSONTime(SettingsFile.GetValue(CacheKey, names[i])))));
    if files.Count <= CacheSize then
      Exit;
    files.CustomSort(CompareTimeDesc);
    while files.Count > CacheSize do
      files.Delete(files.Count - 1);
    files.CaseSensitive := False;
    for i := 0 to names.Count - 1 do
    begin
      p := Pos('|', names[i]);
      if p = 0 then
        p := Length(names[i]) + 1;
      if files.IndexOf(Copy(names[i], 1, p - 1)) < 0 then
        SettingsFile.DeleteValue(CacheKey, names[i]);
    end;
  finally
    files.Free;
    names.Free;
  end;
end;

procedure CheckDatabase;
var
  d: TJSONData;
  last: TDateTime;
begin
  if DEF_FORCENOSETTINGS then
    exit;
  if _Checked then
    Exit;
  _Checked := True;
  d := SettingsFile.GetValue('Settings', 'LastCleanup');
  if d is TJSONNumber then
    last := d.AsFloat
  else
    last := 0;
  if (now - last) > 7 then
  begin
    CleanupEditorCache;
    SettingsFile.SetValue('Settings', 'LastCleanup', TJSONFloatNumber.Create(now));
    SettingsFile.Save;
  end;
end;




end.
