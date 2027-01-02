(*
  Tiny Hexer - unit tests of the keyboard mapping
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcKeyMap;

{$mode delphi}

interface

uses
  fpcunit, testregistry, Classes, SysUtils, Forms, uKeyMap, uGlobalOptions, fraSetKeyboard;

type
  TTestKeyMap = class(TTestCase)
  private
    // the table as stored until 1.9, with two changes in each field
    function OldMap(const ACodePage: Cardinal): TKeyMap;
  published
    procedure Lookup;
    procedure StoredForm;
    procedure OldForm;
    procedure DamagedForm;
    procedure KeyTexts;
  end;

  // the page of the settings dialog
  TTestKeyPage = class(TTestCase)
  private
    FForm: TForm;
    FOptions: TGlobalOptions;
    FPage: TKeyboardSettings;
    function Applied: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Unchanged;
    procedure ChangeOne;
    procedure AddAndRemove;
    procedure FieldsFollowTheList;
  end;

implementation

procedure TTestKeyMap.Lookup;
var
  m: TKeyMap;
begin
  m := nil;
  AssertEquals('empty map', $416, Ord(MapKey(m, True, WideChar($416))));
  AddMappedKey(m, False, 'q', '0');
  AddMappedKey(m, True, WideChar($416), WideChar($4E2D));
  AddMappedKey(m, True, 'x', 'x');
  AssertEquals('same key left out', 2, Length(m));
  AssertEquals('hex field', Ord('0'), Ord(MapKey(m, False, 'q')));
  AssertEquals('not in the other field', Ord('q'), Ord(MapKey(m, True, 'q')));
  AssertEquals('beyond ansi', $4E2D, Ord(MapKey(m, True, WideChar($416))));
  AddMappedKey(m, False, 'q', '1');
  AssertEquals('the last one counts', Ord('1'), Ord(MapKey(m, False, 'q')));
end;

procedure TTestKeyMap.StoredForm;
var
  m, r: TKeyMap;
  s: TMemoryStream;
begin
  m := nil;
  AddMappedKey(m, False, 'q', '0');
  AddMappedKey(m, True, 'a', WideChar($20AC));
  s := TMemoryStream.Create;
  try
    WriteKeyMap(s, m);
    s.Position := 0;
    ReadKeyMap(s, r);
    AssertEquals('count', 2, Length(r));
    AssertEquals('hex field', Ord('0'), Ord(MapKey(r, False, 'q')));
    AssertEquals('character field', $20AC, Ord(MapKey(r, True, 'a')));
    s.Clear;
    WriteKeyMap(s, nil);
    AssertEquals('empty', 0, s.Size);
    ReadKeyMap(s, r);
    AssertEquals('empty again', 0, Length(r));
  finally
    s.Free;
  end;
end;

function TTestKeyMap.OldMap(const ACodePage: Cardinal): TKeyMap;
var
  t: array[Boolean, Byte] of Byte;
  f: Boolean;
  b: Byte;
  s: TMemoryStream;
begin
  for f := False to True do
    for b := 0 to 255 do
      t[f, b] := b;
  t[False, Ord('q')] := Ord('0');
  t[True, $C4] := Ord('A');
  t[True, Ord('a')] := $80;
  s := TMemoryStream.Create;
  try
    s.WriteBuffer(t, SizeOf(t));
    s.Position := 0;
    ReadKeyMap(s, Result, ACodePage);
  finally
    s.Free;
  end;
end;

procedure TTestKeyMap.OldForm;
var
  m: TKeyMap;
begin
  m := OldMap(1252);
  AssertEquals('only the changes', 3, Length(m));
  AssertEquals('ascii', Ord('0'), Ord(MapKey(m, False, 'q')));
  AssertEquals('A umlaut', Ord('A'), Ord(MapKey(m, True, WideChar($C4))));
  AssertEquals('euro', $20AC, Ord(MapKey(m, True, 'a')));
  // the same bytes are other characters on a cyrillic system
  m := OldMap(1251);
  AssertEquals('de', Ord('A'), Ord(MapKey(m, True, WideChar($414))));
  AssertEquals('dje', $402, Ord(MapKey(m, True, 'a')));
  AssertEquals('no A umlaut', $C4, Ord(MapKey(m, True, WideChar($C4))));
end;

procedure TTestKeyMap.DamagedForm;
var
  m: TKeyMap;
  s: TMemoryStream;
begin
  s := TMemoryStream.Create;
  try
    s.Size := 7;
    s.Position := 0;
    ReadKeyMap(s, m);
    AssertEquals('nothing read', 0, Length(m));
  finally
    s.Free;
  end;
end;

procedure TTestKeyMap.KeyTexts;

  procedure Both(const Code: Word; const Text: string);
  var
    k: WideChar;
  begin
    AssertEquals(Text, Text, KeyToText(WideChar(Code)));
    AssertTrue(Text + ' is a key', TextToKey(Text, k));
    AssertEquals(Text + ' and back', Code, Ord(k));
  end;

var
  k: WideChar;
begin
  Both(Ord('a'), 'a');
  Both(Ord('0'), '0');
  Both($E4, #$C3#$A4);
  Both($20AC, #$E2#$82#$AC);
  Both($4E2D, #$E4#$B8#$AD);
  Both(9, '0x09');
  Both(32, '0x20');
  Both($A0, '0xA0');
  Both($D800, '0xD800');
  AssertTrue('empty', TextToKey('', k) and (k = #0));
  AssertFalse('on the way to a number', TextToKey('0x', k));
  AssertFalse('two characters', TextToKey('ab', k));
  AssertFalse('no number', TextToKey('0xg', k));
  AssertFalse('emoji', TextToKey(#$F0#$9F#$98#$80, k));
end;

procedure TTestKeyPage.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FOptions := Default(TGlobalOptions);
  AddMappedKey(FOptions.KeyMap, False, 'q', '0');
  AddMappedKey(FOptions.KeyMap, True, 'a', WideChar($20AC));
  AddMappedKey(FOptions.KeyMap, False, 'w', '1');
  AddMappedKey(FOptions.KeyMap, False, 'x', #0);
  TGlobalPage.Options := @FOptions;
  FPage := TKeyboardSettings.Create(FForm);
  FPage.Parent := FForm;
  FPage.HandleNeeded;
  FPage.lvKeyHex.HandleNeeded;
  FPage.lvKeyChar.HandleNeeded;
  FPage.Fill;
end;

procedure TTestKeyPage.TearDown;
begin
  TGlobalPage.Options := nil;
  FreeAndNil(FForm);
  FOptions := Default(TGlobalOptions);
end;

// the map after OK: field, from, to
function TTestKeyPage.Applied: string;
var
  i: Integer;
begin
  FPage.Apply;
  Result := '';
  for i := 0 to High(FOptions.KeyMap) do
    with FOptions.KeyMap[i] do
      Result := Result + Format('%d:%x-%x ', [Ord(InCharField), Ord(KeyFrom), Ord(KeyTo)]);
  Result := Trim(Result);
end;

procedure TTestKeyPage.Unchanged;
begin
  AssertEquals('0:71-30 0:77-31 0:78-0 1:61-20AC', Applied);
end;

procedure TTestKeyPage.ChangeOne;
begin
  FPage.lvKeyHex.ItemIndex := 1;
  FPage.lvKeyHexClick(nil);
  FPage.edKeyHexFrom.Text := 'e';
  FPage.edKeyHexTo.Text := '';
  AssertEquals('0:71-30 0:65-0 0:78-0 1:61-20AC', Applied);
  // the beginning of a number changes nothing yet
  FPage.edKeyHexTo.Text := '12';
  AssertEquals('0:71-30 0:65-0 0:78-0 1:61-20AC', Applied);
end;

procedure TTestKeyPage.AddAndRemove;
begin
  FPage.sbKeyCharNewClick(nil);
  AssertEquals('new one selected', 1, FPage.lvKeyChar.ItemIndex);
  AssertEquals('a key to itself is left out', '0:71-30 0:77-31 0:78-0 1:61-20AC', Applied);
  FPage.edKeyCharTo.Text := 'B';
  AssertEquals('0:71-30 0:77-31 0:78-0 1:61-20AC 1:41-42', Applied);
  FPage.lvKeyHex.ItemIndex := 0;
  FPage.sbKeyHexDelClick(nil);
  AssertEquals('0:77-31 0:78-0 1:61-20AC 1:41-42', Applied);
  FPage.sbKeyHexClearClick(nil);
  AssertEquals('1:61-20AC 1:41-42', Applied);
  AssertFalse('nothing to remove', FPage.sbKeyHexDel.Enabled or FPage.sbKeyHexClear.Enabled);
end;

procedure TTestKeyPage.FieldsFollowTheList;
begin
  AssertFalse('nothing selected', FPage.edKeyHexFrom.Enabled);
  FPage.lvKeyHex.ItemIndex := 1;
  FPage.lvKeyHexClick(nil);
  AssertTrue('selected', FPage.edKeyHexFrom.Enabled and FPage.sbKeyHexDel.Enabled);
  AssertEquals('from', 'w', FPage.edKeyHexFrom.Text);
  AssertEquals('to', '1', FPage.edKeyHexTo.Text);
  AssertFalse('the other field', FPage.edKeyCharFrom.Enabled);
  FPage.lvKeyHex.ItemIndex := 0;
  FPage.lvKeyHexClick(nil);
  AssertEquals('looking changes nothing', '0:71-30 0:77-31 0:78-0 1:61-20AC', Applied);
end;

initialization
  RegisterTest(TTestKeyPage);
  RegisterTest(TTestKeyMap);
end.
