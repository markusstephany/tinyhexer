(*
  Tiny Hexer - a field for a keyboard shortcut
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit THShortcutEdit;

{$MODE DELPHI}

interface

uses
  Classes, LMessages, THAccessible, THFields;

type
  { shows a shortcut and takes the keys pressed as the new one. backspace: none.
    tab, return and escape stay with the dialog }
  TTHShortcutEdit = class(TTHEdit)
  private
    FHotKey: TShortCut;
    FOnHotKey: TNotifyEvent;
    procedure SetHotKey(Value: TShortCut);
    procedure ShowHotKey;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
  protected
    procedure CreateWnd; override;
    procedure Loaded; override;
    procedure WndProc(var Message: TLMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    // a key as if pressed here; False: it is not for this field
    function TakeKey(Key: Word; Shift: TShiftState): Boolean;
  published
    property HotKey: TShortCut read FHotKey write SetHotKey default 0;
    // by keys, not by the program
    property OnHotKey: TNotifyEvent read FOnHotKey write FOnHotKey;
  end;

// '' for none and for a key without a name
function HotKeyText(Value: TShortCut): string;

implementation

uses
  Windows, Menus, LCLType, LCLProc, Forms;

resourcestring
  STR_NONE = 'None';

function HotKeyText(Value: TShortCut): string;
var
  Key: Word;
  Shift: TShiftState;
begin
  ShortCutToKey(Value, Key, Shift);
  if (Key = 0) or (KeyAndShiftStateToKeyString(Key, []) = KeyAndShiftStateToKeyString(VK_UNKNOWN, [])) then
    Result := ''
  else
    Result := ShortCutToText(Value);
end;

constructor TTHShortcutEdit.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ReadOnly := True;
  ShowHotKey;
end;

procedure TTHShortcutEdit.Loaded;
begin
  inherited Loaded;
  ShowHotKey;
end;

procedure TTHShortcutEdit.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe);
end;

procedure TTHShortcutEdit.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_TEXT;
  Info.Name := UTF8Decode(AccessibleName);
  Info.Value := UTF8Decode(Text);
end;

procedure TTHShortcutEdit.SetHotKey(Value: TShortCut);
begin
  FHotKey := Value;
  ShowHotKey;
end;

procedure TTHShortcutEdit.ShowHotKey;
begin
  if FHotKey = 0 then
    Text := STR_NONE
  else
    Text := HotKeyText(FHotKey);
  if HandleAllocated then
    AccChanged(Self, EVENT_OBJECT_VALUECHANGE);
end;

{ what types a character without ctrl or alt stays a character: such a
  shortcut would take it away from the editor }
function Types(Key: Word): Boolean;
begin
  case Key of
    VK_SPACE, VK_0..VK_9, VK_A..VK_Z, VK_NUMPAD0..VK_DIVIDE, VK_OEM_1..VK_OEM_3,
    VK_OEM_4..VK_OEM_8, VK_OEM_102:
      Result := True;
  else
    Result := False;
  end;
end;

function TTHShortcutEdit.TakeKey(Key: Word; Shift: TShiftState): Boolean;
var
  New: TShortCut;
begin
  Shift := Shift * [ssShift, ssCtrl, ssAlt];
  if ((Key in [VK_RETURN, VK_ESCAPE]) and (Shift = [])) or
    ((Key = VK_TAB) and (Shift - [ssShift] = [])) or
    ((Key = VK_F4) and (Shift = [ssAlt])) then
    Exit(False);
  Result := True;
  case Key of
    0, VK_SHIFT, VK_CONTROL, VK_MENU, VK_LSHIFT..VK_RMENU, VK_LWIN, VK_RWIN, VK_APPS,
    VK_CAPITAL, VK_NUMLOCK, VK_SCROLL:
      Exit;
  end;
  if (Key = VK_BACK) and (Shift = []) then
    New := 0
  else
  begin
    if Types(Key) and (Shift - [ssShift] = []) then
      Exit;
    New := Menus.ShortCut(Key, Shift);
    if HotKeyText(New) = '' then
      Exit;
  end;
  if New = FHotKey then
    Exit;
  HotKey := New;
  if Assigned(FOnHotKey) then
    FOnHotKey(Self);
end;

procedure TTHShortcutEdit.WndProc(var Message: TLMessage);
begin
  case Message.Msg of
    // before the shortcuts and accelerators of the form
    CN_KEYDOWN, CN_SYSKEYDOWN:
      if TakeKey(Word(Message.WParam), KeyDataToShiftState(Message.LParam)) then
      begin
        Message.Result := 1;
        Exit;
      end;
    CN_CHAR, CN_SYSCHAR:
      if not (Message.WParam in [VK_RETURN, VK_ESCAPE, VK_TAB]) then
      begin
        Message.Result := 1; // no beep
        Exit;
      end;
  end;
  inherited WndProc(Message);
  if (Message.Msg = LM_SETFOCUS) and HandleAllocated then
    HideCaret(Handle);
end;

initialization
  RegisterClasses([TTHShortcutEdit]);

end.
