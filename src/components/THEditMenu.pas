(*
  Tiny Hexer - the context menu of all input fields
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit THEditMenu;

{$MODE DELPHI}

interface

uses
  Windows, Classes, Menus;

{ for every new window of the ui thread (THThemeEngine): an edit of windows,
  also the one in a combo box, gets our menu instead of the one of windows. a
  menu of its own (PopupMenu) goes first, the dialogs of windows keep theirs }
procedure HookEditMenu(Wnd: HWND);

type
  TTHEditMenu = class(TPopupMenu)
  private
    FEdit: HWND;
    FUndo, FCut, FCopy, FPaste, FDelete, FAll: TMenuItem;
    function AddItem(const ACaption: string): TMenuItem;
    procedure ItemClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    // what is possible now
    procedure Prepare(Edit: HWND);
  end;

// the one menu there is
function EditMenu: TTHEditMenu;

implementation

uses
  SysUtils, Messages, CommCtrl, Forms, THCallbacks, THAccessible, THMenuPainter;

const
  EDITMENU_SUBCLASS_ID = $4D45;

resourcestring
  STR_UNDO = '&Undo';
  STR_CUT = 'Cu&t';
  STR_COPY = '&Copy';
  STR_PASTE = '&Paste';
  STR_DELETE = '&Delete';
  STR_ALL = 'Select &all';

var
  Menu: TTHEditMenu;

function EditMenu: TTHEditMenu;
begin
  if Menu = nil then
    Menu := TTHEditMenu.Create(Application);
  Result := Menu;
end;

constructor TTHEditMenu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FUndo := AddItem(STR_UNDO);
  AddItem('-');
  FCut := AddItem(STR_CUT);
  FCopy := AddItem(STR_COPY);
  FPaste := AddItem(STR_PASTE);
  FDelete := AddItem(STR_DELETE);
  AddItem('-');
  FAll := AddItem(STR_ALL);
end;

function TTHEditMenu.AddItem(const ACaption: string): TMenuItem;
begin
  Result := TMenuItem.Create(Self);
  Result.Caption := ACaption;
  Result.OnClick := ItemClick;
  Items.Add(Result);
end;

procedure TTHEditMenu.Prepare(Edit: HWND);
var
  First, Last, Size: DWORD;
  Fixed, Secret, Selected: Boolean;
begin
  FEdit := Edit;
  First := 0;
  Last := 0;
  SendMessageW(Edit, EM_GETSEL, WPARAM(@First), LPARAM(@Last));
  Size := SendMessageW(Edit, WM_GETTEXTLENGTH, 0, 0);
  Fixed := GetWindowLong(Edit, GWL_STYLE) and ES_READONLY <> 0;
  Secret := SendMessageW(Edit, EM_GETPASSWORDCHAR, 0, 0) <> 0;
  Selected := Last > First;
  FUndo.Enabled := not Fixed and (SendMessageW(Edit, EM_CANUNDO, 0, 0) <> 0);
  FCut.Enabled := Selected and not Fixed and not Secret;
  FCopy.Enabled := Selected and not Secret;
  FPaste.Enabled := not Fixed and IsClipboardFormatAvailable(CF_UNICODETEXT);
  FDelete.Enabled := Selected and not Fixed;
  FAll.Enabled := (Size > 0) and not ((First = 0) and (Last >= Size));
end;

procedure TTHEditMenu.ItemClick(Sender: TObject);
begin
  // a posted message brings the click, the field may be gone
  if not IsWindow(FEdit) then
    Exit;
  if Sender = FUndo then
    SendMessageW(FEdit, EM_UNDO, 0, 0)
  else if Sender = FCut then
    SendMessageW(FEdit, WM_CUT, 0, 0)
  else if Sender = FCopy then
    SendMessageW(FEdit, WM_COPY, 0, 0)
  else if Sender = FPaste then
    SendMessageW(FEdit, WM_PASTE, 0, 0)
  else if Sender = FDelete then
    SendMessageW(FEdit, WM_CLEAR, 0, 0)
  else if Sender = FAll then
    SendMessageW(FEdit, EM_SETSEL, 0, -1);
end;

// in a dialog of windows
function IsForeign(Edit: HWND): Boolean;
var
  Cls: array[0..31] of AnsiChar;
begin
  Result := (GetClassNameA(GetAncestor(Edit, GA_ROOT), Cls, Length(Cls)) > 0) and
    (StrComp(Cls, '#32770') = 0);
end;

procedure ShowEditMenu(Edit: HWND; LP: LPARAM);
var
  P: TPoint;
  R: TRect;
begin
  if Assigned(InputLocked) and InputLocked(Edit) then
    Exit;
  if GetFocus <> Edit then
    SetFocus(Edit);
  P := Point(SmallInt(LoWord(DWORD(LP))), SmallInt(HiWord(DWORD(LP))));
  if (P.X = -1) and (P.Y = -1) then // by the keyboard
  begin
    if not GetCaretPos(P) then
      P := Point(0, 0);
    Windows.GetClientRect(Edit, R);
    if not PtInRect(R, P) then
      P := Point(0, 0);
    Windows.ClientToScreen(Edit, P);
  end;
  EditMenu.Prepare(Edit);
  ThemeMenu(EditMenu);
  EditMenu.PopUp(P.X, P.Y);
end;

function EditMenuProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    if (Msg = WM_CONTEXTMENU) and not IsForeign(Wnd) then
    begin
      ShowEditMenu(Wnd, LP);
      Exit(0);
    end;
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, SUBCLASSPROC(@EditMenuProc), Id);
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure HookEditMenu(Wnd: HWND);
var
  Cls: array[0..31] of AnsiChar;
begin
  if (GetClassNameA(Wnd, Cls, Length(Cls)) > 0) and (StrIComp(Cls, 'Edit') = 0) then
    SetWindowSubclass(Wnd, SUBCLASSPROC(@EditMenuProc), EDITMENU_SUBCLASS_ID, 0);
end;

end.
