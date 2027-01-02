(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ what screen readers and ui automation get from the self drawn controls: the
  controls that describe themselves (THAccessible) and the texts of the status bar (TTHStatusBar) }
unit tcAccessible;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, CommCtrl, ComCtrls, Graphics, ExtCtrls, fpcunit, testregistry,
  THAccessible, THButtons, THLists, THPanels, THColorPicker, THFieldCalc, THHexEditor;

type
  TTestAccessible = class(TTestCase)
  private
    FForm: TForm;
    FButton: TTHButton;
    FClicks: Integer;
    FKey: Integer;
    procedure Clicked(Sender: TObject);
    procedure KeyPressed(Sender: TObject; Index: Integer);
    procedure DescribeFails(Part: Integer; var Info: TTHAccInfo);
    function AccOf(C: TWinControl): IAccessible;
    function Acc: IAccessible;
    function NameOf(A: IAccessible; Part: Integer): string;
    function ValueOf(A: IAccessible): string;
    function RoleOf(A: IAccessible; Part: Integer): Integer;
    function StateOf(A: IAccessible; Part: Integer): Integer;
    function State: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ButtonRoleAndName;
    procedure ButtonState;
    procedure DefaultActionClicks;
    procedure NoClickWhileDisabled;
    procedure NoClickBehindDialog;
    procedure KeptLongerThanButton;
    procedure StatusBarTexts;
    procedure ListEntries;
    procedure ListEntryPlaces;
    procedure ListScrollsToTheChosen;
    procedure KeyPadKeys;
    procedure ChildWindowsStay;
    procedure NoticeText;
    procedure ColorValue;
    procedure ProgressValue;
    procedure ProgressDoesNotErase;
    procedure FailureStaysInside;
    procedure ByteAtCursor;
  end;

implementation

const
  OBJID_CLIENT = DWORD($FFFFFFFC);

function AccessibleObjectFromWindow(Wnd: HWND; dwId: DWORD; const riid: TGUID;
  out ppvObject): HRESULT; stdcall; external 'oleacc.dll';
procedure SysFreeString(S: Pointer); stdcall; external 'oleaut32.dll';

function PartNo(Part: Integer): TVarData;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.vtype := varInteger;
  Result.vinteger := Part;
end;

function Self0: TVarData;
begin
  Result := PartNo(0);
end;

procedure TTestAccessible.SetUp;
begin
  FClicks := 0;
  // shown, but off the screen
  FForm := TForm.CreateNew(nil);
  FForm.Left := -3000;
  FForm.Top := -3000;
  FForm.ShowInTaskBar := stNever;
  FButton := TTHButton.Create(FForm);
  FButton.Parent := FForm;
  FButton.Caption := '&Find';
  FButton.OnClick := Clicked;
  FForm.Show;
end;

procedure TTestAccessible.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TTestAccessible.Clicked(Sender: TObject);
begin
  Inc(FClicks);
end;

procedure TTestAccessible.KeyPressed(Sender: TObject; Index: Integer);
begin
  FKey := Index;
end;

function TTestAccessible.AccOf(C: TWinControl): IAccessible;
begin
  AssertEquals('object', S_OK, AccessibleObjectFromWindow(C.Handle, OBJID_CLIENT,
    IAccessible, Result));
end;

function TTestAccessible.Acc: IAccessible;
begin
  Result := AccOf(FButton);
end;

function TakeText(P: Pointer): string;
begin
  Result := UTF8Encode(UnicodeString(PWideChar(P)));
  SysFreeString(P);
end;

function TTestAccessible.NameOf(A: IAccessible; Part: Integer): string;
var
  P: Pointer;
begin
  P := nil;
  AssertEquals('name', S_OK, A.get_accName(PartNo(Part), @P));
  Result := TakeText(P);
end;

function TTestAccessible.ValueOf(A: IAccessible): string;
var
  P: Pointer;
begin
  P := nil;
  AssertEquals('value', S_OK, A.get_accValue(Self0, @P));
  Result := TakeText(P);
end;

function TTestAccessible.RoleOf(A: IAccessible; Part: Integer): Integer;
var
  V: TVarData;
begin
  AssertEquals('role', S_OK, A.get_accRole(PartNo(Part), @V));
  Result := V.vinteger;
end;

function TTestAccessible.StateOf(A: IAccessible; Part: Integer): Integer;
var
  V: TVarData;
begin
  AssertEquals('state', S_OK, A.get_accState(PartNo(Part), @V));
  Result := V.vinteger;
end;

function TTestAccessible.State: Integer;
var
  V: TVarData;
begin
  AssertEquals('state', S_OK, Acc.get_accState(Self0, @V));
  Result := V.vinteger;
end;

procedure TTestAccessible.ButtonRoleAndName;
var
  V: TVarData;
  P: Pointer;
begin
  AssertEquals('role', S_OK, Acc.get_accRole(Self0, @V));
  AssertEquals('push button', ROLE_SYSTEM_PUSHBUTTON, V.vinteger);
  P := nil;
  AssertEquals('name', S_OK, Acc.get_accName(Self0, @P));
  AssertEquals('Find', UTF8Encode(UnicodeString(PWideChar(P))));
  SysFreeString(P);
end;

procedure TTestAccessible.ButtonState;
begin
  AssertEquals('enabled', 0, State and (STATE_SYSTEM_UNAVAILABLE or STATE_SYSTEM_DEFAULT));
  FButton.Default := True;
  AssertEquals('default', STATE_SYSTEM_DEFAULT, State and STATE_SYSTEM_DEFAULT);
  FButton.Enabled := False;
  AssertEquals('disabled', STATE_SYSTEM_UNAVAILABLE, State and STATE_SYSTEM_UNAVAILABLE);
end;

// the click comes later, the caller does not wait for it
procedure TTestAccessible.DefaultActionClicks;
begin
  AssertEquals(S_OK, Acc.accDoDefaultAction(Self0));
  AssertEquals('not yet', 0, FClicks);
  Application.ProcessMessages;
  AssertEquals('clicked', 1, FClicks);
end;

procedure TTestAccessible.NoClickWhileDisabled;
begin
  FButton.Enabled := False;
  AssertTrue('refused', Acc.accDoDefaultAction(Self0) <> S_OK);
  SendMessage(FButton.Handle, BM_CLICK, 0, 0);
  Application.ProcessMessages;
  AssertEquals(0, FClicks);
end;

// an open dialog disables the other windows of the program
procedure TTestAccessible.NoClickBehindDialog;
begin
  EnableWindow(FForm.Handle, False);
  AssertTrue('refused', Acc.accDoDefaultAction(Self0) <> S_OK);
  SendMessage(FButton.Handle, BM_CLICK, 0, 0);
  Application.ProcessMessages;
  AssertEquals('behind a dialog', 0, FClicks);
  EnableWindow(FForm.Handle, True);
  SendMessage(FButton.Handle, BM_CLICK, 0, 0);
  AssertEquals('dialog closed', 1, FClicks);
end;

procedure TTestAccessible.KeptLongerThanButton;
var
  A: IAccessible;
  V: TVarData;
begin
  A := Acc;
  FreeAndNil(FButton);
  AssertTrue('answers with an error', A.get_accRole(Self0, @V) <> S_OK);
  A := nil;
end;

procedure TTestAccessible.StatusBarTexts;
var
  Bar: TTHStatusBar;
  Buf: array[0..99] of WideChar;
  Edges: array[0..1] of LongInt;
begin
  Bar := TTHStatusBar.Create(FForm);
  Bar.Parent := FForm;
  Bar.Panels.Add.Width := 100;
  Bar.Panels.Add.Width := 50;
  Bar.FlattenPanels;
  Bar.Panels[0].Text := 'Pos: 0x10';
  Bar.Panels[1].Text := 'grüß';
  Application.ProcessMessages;
  AssertEquals('parts', 2, SendMessage(Bar.Handle, SB_GETPARTS, 2, LPARAM(@Edges)));
  AssertEquals('first edge', 100, Edges[0]);
  AssertEquals('second edge', 150, Edges[1]);
  FillChar(Buf, SizeOf(Buf), $FF);
  AssertEquals('length', 9, SendMessageW(Bar.Handle, SB_GETTEXTLENGTHW, 0, 0));
  SendMessageW(Bar.Handle, SB_GETTEXTW, 0, LPARAM(@Buf));
  AssertEquals('Pos: 0x10', UTF8Encode(UnicodeString(PWideChar(@Buf))));
  AssertEquals('length in characters', 4, SendMessageW(Bar.Handle, SB_GETTEXTLENGTHW, 1, 0));
  SendMessageW(Bar.Handle, SB_GETTEXTW, 1, LPARAM(@Buf));
  AssertEquals('grüß', UTF8Encode(UnicodeString(PWideChar(@Buf))));
  AssertEquals('no such panel', 0, SendMessageW(Bar.Handle, SB_GETTEXTLENGTHW, 7, 0));
end;

procedure TTestAccessible.ListEntries;
var
  Nav: TTHNavList;
  A: IAccessible;
  N: LongInt;
  V: TVarData;
begin
  Nav := TTHNavList.Create(FForm);
  Nav.Parent := FForm;
  Nav.Items.CommaText := 'General,Editing,Fonts';
  Nav.SetBounds(0, 0, 180, 300);
  A := AccOf(Nav);
  AssertEquals(S_OK, A.get_accChildCount(@N));
  AssertEquals('entries', 3, N);
  AssertEquals('list', ROLE_SYSTEM_LIST, RoleOf(A, 0));
  AssertEquals('entry', ROLE_SYSTEM_LISTITEM, RoleOf(A, 2));
  AssertEquals('Editing', NameOf(A, 2));
  AssertEquals('first selected', STATE_SYSTEM_SELECTED, StateOf(A, 1) and STATE_SYSTEM_SELECTED);
  AssertEquals('second not', 0, StateOf(A, 2) and STATE_SYSTEM_SELECTED);
  AssertTrue('no fourth', A.get_accRole(PartNo(4), @V) <> S_OK);
  AssertEquals('select', S_OK, A.accSelect(2, PartNo(3)));
  Application.ProcessMessages;
  AssertEquals('page', 2, Nav.ItemIndex);
  AssertEquals(S_OK, A.get_accSelection(@V));
  AssertEquals('selection', 3, V.vinteger);
  // fewer entries by the time the click comes
  AssertEquals(S_OK, A.accDoDefaultAction(PartNo(2)));
  Nav.Items.CommaText := 'General';
  Application.ProcessMessages;
  AssertEquals('entry gone', 2, Nav.ItemIndex);
end;

procedure TTestAccessible.ListEntryPlaces;
var
  Nav: TTHNavList;
  A: IAccessible;
  X, Y, W, H: LongInt;
  V: TVarData;
  P: TPoint;
begin
  Nav := TTHNavList.Create(FForm);
  Nav.Parent := FForm;
  Nav.Items.CommaText := 'General,Editing,Fonts';
  Nav.Headings[1] := 'Editor';
  Nav.SetBounds(20, 30, 180, 300);
  A := AccOf(Nav);
  AssertEquals(S_OK, A.accLocation(@X, @Y, @W, @H, PartNo(2)));
  P := Nav.ClientToScreen(Classes.Point(0, 0));
  AssertTrue('on the screen, right of the edge', X >= P.X);
  AssertTrue('below the first', Y > P.Y);
  AssertEquals(S_OK, A.accHitTest(X + W div 2, Y + H div 2, @V));
  AssertEquals('found again', 2, V.vinteger);
  AssertEquals(S_OK, A.accHitTest(X + W div 2, Y - 10, @V));
  AssertEquals('a heading is no entry', 0, V.vinteger);
end;

// more entries than fit: the chosen one is always in the window
procedure TTestAccessible.ListScrollsToTheChosen;
var
  Nav: TTHNavList;
  A: IAccessible;
  i: Integer;

  procedure CheckShown(Index: Integer);
  var
    X, Y, W, H: LongInt;
    P: TPoint;
  begin
    AssertEquals(S_OK, A.accLocation(@X, @Y, @W, @H, PartNo(Index + 1)));
    P := Nav.ClientToScreen(Classes.Point(0, 0));
    AssertTrue('shown ' + IntToStr(Index), (Y >= P.Y) and (Y + H <= P.Y + Nav.Height));
  end;

begin
  Nav := TTHNavList.Create(FForm);
  Nav.Parent := FForm;
  Nav.SetBounds(0, 0, 180, 120);
  for i := 0 to 11 do
    Nav.Items.Add('Page ' + IntToStr(i));
  Nav.Headings[0] := 'First';
  Nav.Headings[6] := 'Second';
  A := AccOf(Nav);
  for i := 1 to 11 do
  begin
    Nav.ItemIndex := i;
    CheckShown(i);
  end;
  Nav.Height := 80;
  CheckShown(11);
  for i := 10 downto 0 do
  begin
    Nav.ItemIndex := i;
    CheckShown(i);
  end;
end;

procedure TTestAccessible.KeyPadKeys;
var
  Pad: TTHKeyGrid;
  A: IAccessible;
begin
  Pad := TTHKeyGrid.Create(FForm);
  Pad.Parent := FForm;
  Pad.SetBounds(0, 0, 100, 40);
  Pad.AddKey('Hex', '*', fkAction, 0, 0, 40, 28);
  Pad.AddKey('7', '7', fkDigit, 40, 0, 40, 28);
  Pad.OnKey := KeyPressed;
  FKey := -1;
  A := AccOf(Pad);
  AssertEquals('Hex', NameOf(A, 1));
  AssertEquals('chosen radix', STATE_SYSTEM_PRESSED, StateOf(A, 1) and STATE_SYSTEM_PRESSED);
  AssertEquals(S_OK, A.accDoDefaultAction(PartNo(2)));
  Application.ProcessMessages;
  AssertEquals('second key', 1, FKey);
  Pad.Enabled := False;
  AssertEquals('disabled with the pad', STATE_SYSTEM_UNAVAILABLE,
    StateOf(A, 2) and STATE_SYSTEM_UNAVAILABLE);
  AssertTrue('refused', A.accDoDefaultAction(PartNo(1)) <> S_OK);
end;

// a button on a notice is still found
procedure TTestAccessible.ChildWindowsStay;
var
  Bar: TTHInfoBar;
  A: IAccessible;
  N: LongInt;
  Child: Pointer;
begin
  Bar := TTHInfoBar.Create(FForm);
  Bar.Parent := FForm;
  FButton.Parent := Bar;
  A := AccOf(Bar);
  AssertEquals(S_OK, A.get_accChildCount(@N));
  AssertEquals('the button', 1, N);
  Child := nil;
  AssertEquals(S_OK, A.get_accChild(PartNo(1), @Child));
  AssertTrue('an object', Child <> nil);
  IUnknown(Child)._Release;
end;

procedure TTestAccessible.NoticeText;
var
  Bar: TTHInfoBar;
  Empty: TTHEmptyState;
  P: Pointer;
begin
  Bar := TTHInfoBar.Create(FForm);
  Bar.Parent := FForm;
  Bar.Kind := ikError;
  Bar.Caption := 'R&D failed';
  AssertEquals('R&D failed', NameOf(AccOf(Bar), 0));
  P := nil;
  AssertEquals(S_OK, AccOf(Bar).get_accDescription(Self0, @P));
  AssertEquals('Error', TakeText(P));
  Empty := TTHEmptyState.Create(FForm);
  Empty.Parent := FForm;
  Empty.Caption := 'No disks';
  Empty.Detail := 'Start as administrator';
  AssertEquals('No disks'#13#10'Start as administrator', NameOf(AccOf(Empty), 0));
end;

procedure TTestAccessible.ColorValue;
var
  Pick: TTHColorPicker;
begin
  Pick := TTHColorPicker.Create(FForm);
  Pick.Parent := FForm;
  Pick.Selected := $0000FF;
  AssertEquals('combo box', ROLE_SYSTEM_COMBOBOX, RoleOf(AccOf(Pick), 0));
  AssertEquals(THColorText($0000FF), ValueOf(AccOf(Pick)));
end;

procedure TTestAccessible.ProgressValue;
var
  Bar: TTHProgressBar;
begin
  Bar := TTHProgressBar.Create(FForm);
  Bar.Parent := FForm;
  Bar.Max := 200;
  Bar.Position := 50;
  AssertEquals('progress bar', ROLE_SYSTEM_PROGRESSBAR, RoleOf(AccOf(Bar), 0));
  AssertEquals('25%', ValueOf(AccOf(Bar)));
end;

// the dark design must not flash: the background is left alone
procedure TTestAccessible.ProgressDoesNotErase;
var
  Bar: TTHProgressBar;
  Bmp: TBitmap;
begin
  Bar := TTHProgressBar.Create(FForm);
  Bar.Parent := FForm;
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(20, 10);
    Bmp.Canvas.Brush.Color := $123456;
    Bmp.Canvas.FillRect(0, 0, 20, 10);
    AssertEquals('handled', 1, SendMessage(Bar.Handle, WM_ERASEBKGND, Bmp.Canvas.Handle, 0));
    AssertEquals($123456, ColorToRGB(Bmp.Canvas.Pixels[5, 5]));
  finally
    Bmp.Free;
  end;
end;

procedure TTestAccessible.DescribeFails(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_PANE;
  raise Exception.Create('describe');
end;

// oleacc is the caller, an exception must not reach it
procedure TTestAccessible.FailureStaysInside;
var
  P: TPanel;
  Old: TNotifyEvent;
begin
  P := TPanel.Create(FForm);
  P.Parent := FForm;
  MakeAccessible(P, DescribeFails);
  Old := ApplicationHandleException;
  ApplicationHandleException := nil; // no error window
  try
    AssertEquals('nothing known', 0, RoleOf(AccOf(P), 0));
    Sleep(30);
    Application.ProcessMessages;
  finally
    ApplicationHandleException := Old;
  end;
end;

procedure TTestAccessible.ByteAtCursor;
var
  Ed: TTHHexEditor;
  V: string;
begin
  Ed := TTHHexEditor.Create(FForm);
  Ed.Parent := FForm;
  Ed.SetBounds(0, 0, 600, 200);
  Ed.AsText := 'xAy';
  Ed.SelStart := 1;
  Application.ProcessMessages;
  V := ValueOf(AccOf(Ed));
  AssertTrue(V, Pos(': 41 A', V) > 0);
end;

initialization
  RegisterTest(TTestAccessible);
end.
