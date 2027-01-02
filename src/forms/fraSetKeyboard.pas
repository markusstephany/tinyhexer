(*
  Tiny Hexer - settings page: keyboard mapping
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetKeyboard;

{$MODE DELPHI}

interface

uses
  Windows, Classes, StdCtrls, ComCtrls, THButtons, THFields, THLists, uKeyMap, uGlobalOptions, uSettingsPages;

type
  TKeyboardSettings = class(TGlobalPage)
    Label9: TLabel;
    lvKeyHex: TTHListView;
    Label11: TLabel;
    edKeyHexFrom: TTHEdit;
    Label12: TLabel;
    edKeyHexTo: TTHEdit;
    sbKeyHexNew: TTHButton;
    sbKeyHexDel: TTHButton;
    sbKeyHexClear: TTHButton;
    Label10: TLabel;
    lvKeyChar: TTHListView;
    Label13: TLabel;
    edKeyCharFrom: TTHEdit;
    Label14: TLabel;
    edKeyCharTo: TTHEdit;
    sbKeyCharNew: TTHButton;
    sbKeyCharDel: TTHButton;
    sbKeyCharClear: TTHButton;
    procedure sbKeyHexClearClick(Sender: TObject);
    procedure sbKeyCharClearClick(Sender: TObject);
    procedure sbKeyHexDelClick(Sender: TObject);
    procedure sbKeyCharDelClick(Sender: TObject);
    procedure sbKeyHexNewClick(Sender: TObject);
    procedure sbKeyCharNewClick(Sender: TObject);
    procedure lvKeyHexClick(Sender: TObject);
    procedure lvKeyHexSelectItem(Sender: TObject; Item: ComCtrls.TListItem;
      Selected: Boolean);
    procedure lvKeyCharClick(Sender: TObject);
    procedure lvKeyCharSelectItem(Sender: TObject; Item: ComCtrls.TListItem;
      Selected: Boolean);
    procedure edKeyHexFromChange(Sender: TObject);
    procedure edKeyHexToChange(Sender: TObject);
    procedure edKeyCharFromChange(Sender: TObject);
    procedure edKeyCharToChange(Sender: TObject);
  private
    function KeyMapText(const KeyFrom, KeyTo: WideChar): string;
    function CharsToPtr(c1, c2: WideChar): Pointer;
    function AddKeyItem(List: TTHListView; const s: string; p: Pointer): Integer;
    procedure PtrToChars(p: Pointer; out c1, c2: WideChar);
    procedure KeyEdited(List: TTHListView; Edit: TObject; const IsTo: Boolean);
    procedure UpdateKeyHex;
    procedure UpdateKeyChar;
    procedure SetKeyMap(const Map: TKeyMap);
    procedure GetKeyMap(out Map: TKeyMap);
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    procedure Fill; override;
    procedure Apply; override;
  end;

implementation

uses
  SysUtils, uUtils, uStrings;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Keyboard mapping';

class function TKeyboardSettings.PageName: string;
begin
  Result := 'keyboard';
end;

class function TKeyboardSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TKeyboardSettings.Group: TSettingsGroup;
begin
  Result := sgCustomize;
end;

class function TKeyboardSettings.Place: Integer;
begin
  Result := 40;
end;

procedure TKeyboardSettings.Fill;
begin
  SetKeyMap(Options^.KeyMap);
end;

procedure TKeyboardSettings.Apply;
begin
  GetKeyMap(Options^.KeyMap);
end;

procedure TKeyboardSettings.sbKeyHexClearClick(Sender: TObject);
begin
  lvKeyHex.Items.Clear;
  UpdateKeyHex;
end;

procedure TKeyboardSettings.sbKeyCharClearClick(Sender: TObject);
begin
  lvKeyChar.Items.Clear;
  UpdateKeyChar;
end;

procedure TKeyboardSettings.sbKeyHexDelClick(Sender: TObject);
begin
  if lvKeyHex.ItemIndex > -1 then
    lvKeyHex.Items.Delete(lvKeyHex.ItemIndex);
  UpdateKeyHex;
end;

procedure TKeyboardSettings.sbKeyCharDelClick(Sender: TObject);
begin
  if lvKeyChar.ItemIndex > -1 then
    lvKeyChar.Items.Delete(lvKeyChar.ItemIndex);
  UpdateKeyChar;
end;

procedure TKeyboardSettings.sbKeyHexNewClick(Sender: TObject);
var
  i: integer;
  s: string;
begin
  s := KeyMapText('A', 'A');
  i := AddKeyItem(lvKeyHex, s, CharsToPtr('A', 'A'));
  lvKeyHex.ItemIndex := i;
  UpdateKeyHex;
end;

procedure TKeyboardSettings.sbKeyCharNewClick(Sender: TObject);
var
  i: integer;
  s: string;
begin
  s := KeyMapText('A', 'A');
  i := AddKeyItem(lvKeyChar, s, CharsToPtr('A', 'A'));
  lvKeyChar.ItemIndex := i;
  UpdateKeyChar;
end;

procedure TKeyboardSettings.lvKeyHexClick(Sender: TObject);
begin
  UpdateKeyHex;
end;

procedure TKeyboardSettings.lvKeyHexSelectItem(Sender: TObject; Item: ComCtrls.TListItem;
  Selected: Boolean);
begin
  lvKeyHexClick(Sender);
end;

procedure TKeyboardSettings.lvKeyCharClick(Sender: TObject);
begin
  UpdateKeyChar;
end;

procedure TKeyboardSettings.lvKeyCharSelectItem(Sender: TObject; Item: ComCtrls.TListItem;
  Selected: Boolean);
begin
  lvKeyCharClick(Sender);
end;

procedure TKeyboardSettings.edKeyHexFromChange(Sender: TObject);
begin
  KeyEdited(lvKeyHex, Sender, False);
end;

procedure TKeyboardSettings.edKeyHexToChange(Sender: TObject);
begin
  KeyEdited(lvKeyHex, Sender, True);
end;

procedure TKeyboardSettings.edKeyCharFromChange(Sender: TObject);
begin
  KeyEdited(lvKeyChar, Sender, False);
end;

procedure TKeyboardSettings.edKeyCharToChange(Sender: TObject);
begin
  KeyEdited(lvKeyChar, Sender, True);
end;

function TKeyboardSettings.KeyMapText(const KeyFrom, KeyTo: WideChar): string;
begin
  Result := Format(STR_OPT_KEYMAP, [KeyToText(KeyFrom), KeyToText(KeyTo)]);
end;

function TKeyboardSettings.CharsToPtr(c1, c2: WideChar): Pointer;
begin
  Result := Pointer(PtrUInt(Ord(c1)) or (PtrUInt(Ord(c2)) shl 16));
end;

function TKeyboardSettings.AddKeyItem(List: TTHListView; const s: string; p: Pointer): Integer;
begin
  with List.Items.Add do
  begin
    Caption := s;
    Data := p;
    Result := Index;
  end;
end;

procedure TKeyboardSettings.PtrToChars(p: Pointer; out c1, c2: WideChar);
begin
  c1 := WideChar(PtrUInt(p) and $FFFF);
  c2 := WideChar((PtrUInt(p) shr 16) and $FFFF);
end;

procedure TKeyboardSettings.KeyEdited(List: TTHListView; Edit: TObject;
  const IsTo: Boolean);
var
  c, c1, New: WideChar;
begin
  if (List.ItemIndex = -1) or not TextToKey((Edit as TEdit).Text, New) then
    Exit;
  with List.Items[List.ItemIndex] do
  begin
    PtrToChars(Data, c, c1);
    if IsTo then
      c1 := New
    else
      c := New;
    Caption := KeyMapText(c, c1);
    Data := CharsToPtr(c, c1);
  end;
end;

procedure TKeyboardSettings.UpdateKeyHex;
var
  i: integer;
  c, c1: WideChar;
begin
  sbKeyHexClear.Enabled := Bool(lvKeyHex.Items.Count);
  edKeyHexFrom.OnChange := nil;
  edKeyHexTo.OnChange := nil;
  try
    i := lvKeyHex.ItemIndex;
    if i = -1 then
    begin
      edKeyHexFrom.Text := '';
      edKeyHexFrom.Enabled := False;
      edKeyHexTo.Text := '';
      edKeyHexTo.Enabled := False;
      Label11.Enabled := False;
      Label12.Enabled := False;
      sbKeyHexDel.Enabled := False;
    end
    else
    begin
      PtrToChars(lvKeyHex.Items[i].Data, c, c1);
      edKeyHexFrom.Text := KeyToText(c);
      edKeyHexTo.Text := KeyToText(c1);
      edKeyHexFrom.Enabled := True;
      edKeyHexTo.Enabled := True;
      Label11.Enabled := True;
      Label12.Enabled := True;
      sbKeyHexDel.Enabled := True;
    end;
  finally
    edKeyHexFrom.OnChange := edKeyHexFromChange;
    edKeyHexTo.OnChange := edKeyHexToChange;
  end;
end;

procedure TKeyboardSettings.UpdateKeyChar;
var
  i: integer;
  c, c1: WideChar;
begin
  sbKeyCharClear.Enabled := Bool(lvKeyChar.Items.Count);
  edKeyCharFrom.OnChange := nil;
  edKeyCharTo.OnChange := nil;
  try
    i := lvKeyChar.ItemIndex;
    if i = -1 then
    begin
      edKeyCharFrom.Text := '';
      edKeyCharTo.Text := '';
      edKeyCharFrom.Enabled := False;
      edKeyCharTo.Enabled := False;
      Label13.Enabled := False;
      Label14.Enabled := False;
      sbKeyCharDel.Enabled := False;
    end
    else
    begin
      PtrToChars(lvKeyChar.Items[i].Data, c, c1);
      edKeyCharFrom.Text := KeyToText(c);
      edKeyCharTo.Text := KeyToText(c1);
      edKeyCharFrom.Enabled := True;
      edKeyCharTo.Enabled := True;
      Label13.Enabled := True;
      Label14.Enabled := True;
      sbKeyCharDel.Enabled := True;
    end;
  finally
    edKeyCharFrom.OnChange := edKeyCharFromChange;
    edKeyCharTo.OnChange := edKeyCharToChange;
  end;
end;

procedure TKeyboardSettings.SetKeyMap(const Map: TKeyMap);
var
  i: integer;
  l: TTHListView;
begin
  for i := 0 to High(Map) do
  begin
    if Map[i].InCharField = 0 then
      l := lvKeyHex
    else
      l := lvKeyChar;
    AddKeyItem(l, KeyMapText(Map[i].KeyFrom, Map[i].KeyTo),
      CharsToPtr(Map[i].KeyFrom, Map[i].KeyTo));
  end;
  UpdateKeyChar;
  UpdateKeyHex;
end;

procedure TKeyboardSettings.GetKeyMap(out Map: TKeyMap);

  procedure Add(List: TTHListView; const InCharField: Boolean);
  var
    i: integer;
    c, c1: WideChar;
  begin
    for i := 0 to Pred(List.Items.Count) do
    begin
      PtrToChars(List.Items[i].Data, c, c1);
      AddMappedKey(Map, InCharField, c, c1);
    end;
  end;

begin
  Map := nil;
  Add(lvKeyHex, False);
  Add(lvKeyChar, True);
end;

initialization
  RegisterSettingsPage(TKeyboardSettings);

end.
