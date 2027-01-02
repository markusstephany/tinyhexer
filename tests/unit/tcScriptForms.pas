(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)


{ the forms of scripts (uScriptForms, uScriptControls) }
unit tcScriptForms;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpcunit, testregistry, Controls, Forms, StdCtrls, uModules, uPlugins,
  uScript;

type
  TTestScriptForms = class(TTestCase)
  private
    FScript: TScript;
    FShown: string;
    FClicks: Integer;
    procedure ShowError(Sender: TObject; E: Exception);
    procedure CountClick(Sender: TObject);
    procedure RunIn(Script: TScript; const Lines: array of string);
    procedure Run(const Lines: array of string);
    // the value of an expression; the forms stay from call to call
    function Eval(const Expr: string): string;
    function ErrorOf(const Expr: string): string;
    function FormNamed(const AName: string): TForm;
    procedure MakeClickForm(Script: TScript; const OnClick: string);
    procedure Click;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AllClasses;
    procedure PathsAndParents;
    procedure GroupBox;
    procedure RadioGroup;
    procedure RadioGroupKeys;
    procedure Properties;
    procedure PropertyErrors;
    procedure Kinds;
    procedure Items;
    procedure ItemErrors;
    procedure Selection;
    procedure FailedCreateLeavesNothing;
    procedure EventCallsLabel;
    procedure EventGetAndClear;
    procedure DoubleClickShift;
    procedure EventNumberRefused;
    procedure EventErrorIsShown;
    procedure EventAfterScript;
    procedure EventOfOtherScript;
    procedure DestroyInEvent;
    procedure FormOutlivesScript;
    procedure StopFreesForms;
    procedure NoDialogs;
    procedure OnlyForScripts;
  end;

implementation

uses
  LCLType, Math, uExpression, uUtils, uScriptForms, uScriptControls;

procedure TTestScriptForms.ShowError(Sender: TObject; E: Exception);
begin
  FShown := E.Message;
end;

procedure TTestScriptForms.SetUp;
begin
  FShown := '';
  Application.OnException := ShowError;
  Modules.Start;
  FScript := TScript.Create;
  Modules.AddFunctions(FScript);
end;

procedure TTestScriptForms.TearDown;
begin
  FreeAndNil(FScript);
  Modules.Stop;
  Application.OnException := nil;
end;

procedure TTestScriptForms.RunIn(Script: TScript; const Lines: array of string);
var
  s, L: string;
begin
  s := 'option globalvars, 1'#10'var h longword'#10'var r text'#10;
  for L in Lines do
    s := s + L + #10;
  Script.LoadFromString(s, 'unittest');
  try
    Script.Run;
  except
    Script.RaiseScriptError;
    raise;
  end;
end;

procedure TTestScriptForms.Run(const Lines: array of string);
begin
  RunIn(FScript, Lines);
end;

function TTestScriptForms.Eval(const Expr: string): string;
begin
  Run(['r = text(' + Expr + ')']);
  Result := FScript.TextVarValue(FScript.LastAssignment);
  // TEXT() writes a 64 bit number as 0x...
  if (Length(Result) = 18) and (Copy(Result, 1, 2) = '0x') then
    Result := IntToStr(StrToInt64('$' + Copy(Result, 3, 16)));
end;

function TTestScriptForms.ErrorOf(const Expr: string): string;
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

function TTestScriptForms.FormNamed(const AName: string): TForm;
var
  i: Integer;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
    if (Screen.CustomForms[i] is TForm) and (Screen.CustomForms[i].Name = AName) then
      Exit(TForm(Screen.CustomForms[i]));
  Result := nil;
end;

// a form f with a button f.b
procedure TTestScriptForms.MakeClickForm(Script: TScript; const OnClick: string);
begin
  RunIn(Script, ['h = guicreate("FORM", "f", "CAPTION", "new")',
    'h = guicreate("BUTTON", "f.b", "ONCLICK", "on_click")', 'end',
    '@@on_click', OnClick, 'return']);
end;

procedure TTestScriptForms.Click;
begin
  TButton(FormNamed('f').FindComponent('b')).Click;
end;

procedure TTestScriptForms.AllClasses;
const
  KINDS: array[0..9] of string = ('Static', 'edit', 'BUTTON', 'CHECKBOX', 'RADIOBUTTON',
    'COMBOBOX', 'LISTBOX', 'MEMO', 'GROUPBOX', 'RADIOGROUP');
var
  i: Integer;
begin
  AssertTrue(Eval('guicreate("FORM", "f")') <> '0');
  for i := 0 to High(KINDS) do
    AssertTrue(KINDS[i], Eval(Format('guicreate("%s", "f.c%d")', [KINDS[i], i])) <> '0');
  // a static has no window
  AssertEquals('1', Eval('guiexists("f.c0")'));
  AssertEquals(10, FormNamed('f').ControlCount);
  AssertEquals('Unknown GUI element class "NONE"', ErrorOf('guicreate("NONE", "g")'));
end;

procedure TTestScriptForms.PathsAndParents;
begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("GROUPBOX", "f.g")');
  Eval('guicreate("EDIT", "f.g.e")');
  AssertTrue(FormNamed('f').FindComponent('e') <> nil);
  AssertEquals('g', TControl(FormNamed('f').FindComponent('e')).Parent.Name);
  AssertTrue(Eval('guiexists("f.e")') <> '0');
  AssertEquals('0', Eval('guiexists("f.none")'));
  AssertEquals('a missing form is no error here', '0', Eval('guiexists("x.none")'));
  // names of forms are case sensitive, those in them not
  AssertEquals('0', Eval('guiexists("F")'));
  AssertTrue(Eval('guiexists("f.E")') <> '0');
  AssertTrue('there already', Pos('f.e', ErrorOf('guicreate("EDIT", "f.e")')) > 0);
  AssertTrue('no root', ErrorOf('guicreate("EDIT", "x.e")') <> '');
  AssertTrue('no parent', ErrorOf('guicreate("EDIT", "f.x.e")') <> '');
  AssertTrue('no name', ErrorOf('guicreate("FORM", "")') <> '');
  Eval('guidestroy("f")');
  AssertTrue(FormNamed('f') = nil);
  AssertEquals('No GUI element named "f" found', ErrorOf('guidestroy("f")'));
end;

// places in it count from its corner
procedure TTestScriptForms.GroupBox;
var
  G: TScriptGroupBox;
begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("GROUPBOX", "f.g", "CAPTION", "Head", "LEFT", 10, "TOP", 20)');
  Eval('guicreate("RADIOBUTTON", "f.g.r", "LEFT", 4, "TOP", 16)');
  G := FormNamed('f').FindComponent('g') as TScriptGroupBox;
  AssertEquals('185x105', Format('%dx%d', [G.Width, G.Height]));
  AssertEquals('4 16', Format('%d %d', [G.Controls[0].Left, G.Controls[0].Top]));
  AssertEquals('4', Eval('guigetprop("f.r", "LEFT")'));
  AssertEquals('Head', Eval('guigetprop("f.g", "CAPTION")'));
  AssertFalse('no stop of its own', G.TabStop);
end;

procedure TTestScriptForms.RadioGroup;
var
  G: TScriptRadioGroup;

  function Checked: string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to G.ControlCount - 1 do
      Result := Result + IntToStr(Ord((G.Controls[i] as TRadioButton).Checked)) +
        IntToStr(Ord(TRadioButton(G.Controls[i]).TabStop)) + ' ';
  end;

begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("RADIOGROUP", "f.g", "WIDTH", 210, "HEIGHT", 60, "COLUMNS", 2, "ITEMS", "a\r\nb\r\nc")');
  G := FormNamed('f').FindComponent('g') as TScriptRadioGroup;
  AssertEquals('-1', Eval('guigetprop("f.g", "ITEMINDEX")'));
  AssertEquals('tab goes to the first', '01 00 00 ', Checked);
  Eval('guisetprop("f.g", "ITEMINDEX", 1)');
  AssertEquals('00 11 00 ', Checked);
  AssertTrue('one below the other', (G.ButtonBounds(1).Left = G.ButtonBounds(0).Left) and
    (G.ButtonBounds(1).Top >= G.ButtonBounds(0).Bottom));
  AssertTrue('then the next column', (G.ButtonBounds(2).Left = G.ButtonBounds(0).Right) and
    (G.ButtonBounds(2).Top = G.ButtonBounds(0).Top));
  TRadioButton(G.Controls[2]).Checked := True;
  AssertEquals('2', Eval('guigetprop("f.g", "ITEMINDEX")'));
  AssertTrue(Pos('(3)', ErrorOf('guisetprop("f.g", "ITEMINDEX", 3)')) > 0);
  Eval('guideleteitem("f.g", 2)');
  AssertEquals('the last', '1', Eval('guigetprop("f.g", "ITEMINDEX")'));
  AssertEquals('00 11 ', Checked);
  Eval('guisetprop("f.g", "ITEMINDEX", -1)');
  AssertEquals('01 00 ', Checked);
end;

procedure TTestScriptForms.CountClick(Sender: TObject);
begin
  Inc(FClicks);
end;

// 0 2
// 1
procedure TTestScriptForms.RadioGroupKeys;
var
  G: TScriptRadioGroup;

  function After(Key: Word): Integer;
  begin
    with TRadioButton(G.Controls[Max(G.ItemIndex, 0)]) do
      OnKeyDown(G.Controls[Max(G.ItemIndex, 0)], Key, []);
    AssertEquals('used', 0, Key);
    Result := G.ItemIndex;
  end;

begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("RADIOGROUP", "f.g", "COLUMNS", 2, "ITEMS", "a\r\nb\r\nc")');
  G := FormNamed('f').FindComponent('g') as TScriptRadioGroup;
  FClicks := 0;
  G.OnClick := CountClick;
  AssertEquals(0, After(VK_DOWN));
  AssertEquals(1, After(VK_DOWN));
  AssertEquals(2, After(VK_DOWN));
  AssertEquals(0, After(VK_DOWN));
  AssertEquals(2, After(VK_UP));
  AssertEquals(0, After(VK_LEFT));
  AssertEquals(2, After(VK_RIGHT));
  AssertEquals(1, After(VK_RIGHT));
  AssertEquals(0, After(VK_RIGHT));
  AssertEquals('each change once', 9, FClicks);
end;

procedure TTestScriptForms.Properties;
begin
  Eval('guicreate("FORM", "f", "CAPTION", "Title", "CLIENTWIDTH", 300, "CLIENTHEIGHT", 200)');
  AssertEquals('Title', Eval('guigetprop("f", "caption")'));
  AssertEquals('300', Eval('guigetprop("f", "CLIENTWIDTH")'));
  Eval('guicreate("EDIT", "f.e", "LEFT", 7, "TEXT", "abc", "COLOR", 255)');
  AssertEquals('7', Eval('guigetprop("f.e", "LEFT")'));
  AssertEquals('abc', Eval('guigetprop("f.e", "TEXT")'));
  AssertEquals('255', Eval('guigetprop("f.e", "COLOR")'));
  // FONTHEIGHT is FONT.HEIGHT
  Eval('guisetprop("f.e", "FONTHEIGHT", 12)');
  AssertEquals('12', Eval('guigetprop("f.e", "FONT.HEIGHT")'));
  Eval('guisetprop("f.e", "FONT.STYLE", 3)');
  AssertEquals('3', Eval('guigetprop("f.e", "FONT.STYLE")'));
  // enumerations by number and by name
  Eval('guisetprop("f", "BORDERSTYLE", "bsDialog")');
  AssertEquals('3', Eval('guigetprop("f", "BORDERSTYLE")'));
  Eval('guicreate("CHECKBOX", "f.c", "CHECKED", 1)');
  AssertEquals('1', Eval('guigetprop("f.c", "CHECKED")'));
  Eval('guisetprop("f.e", "TAG", 5)');
  AssertEquals('5', Eval('guigetprop("f.e", "TAG")'));
end;

procedure TTestScriptForms.PropertyErrors;
begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("EDIT", "f.e")');
  AssertTrue(Pos('NONE', ErrorOf('guisetprop("f.e", "NONE", 1)')) > 0);
  AssertTrue('of another class', ErrorOf('guigetprop("f.e", "CHECKED")') <> '');
  AssertTrue('range', ErrorOf('guisetprop("f", "BORDERSTYLE", 99)') <> '');
  AssertTrue('name of a value', ErrorOf('guisetprop("f", "BORDERSTYLE", "bsNone2")') <> '');
end;

// a character is a text, a text no number
procedure TTestScriptForms.Kinds;
begin
  Eval('guicreate("FORM", "f")');
  AssertEquals('Type mismatch', ErrorOf('guisetprop("f", "LEFT", "7")'));
  AssertEquals('Type mismatch', ErrorOf('guisetprop("f", "CAPTION", 7)'));
  AssertEquals('Type mismatch', ErrorOf('guiexists(1)'));
  AssertTrue('odd number', ErrorOf('guicreate("FORM", "g", "CAPTION")') <> '');
  AssertEquals('0', Eval('guiexists("g")'));
end;

procedure TTestScriptForms.Items;
begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("LISTBOX", "f.l", "ITEMS", "a\r\nb")');
  AssertEquals('2', Eval('guigetitemcount("f.l")'));
  Eval('guiadditem("f.l", "d")');
  Eval('guiadditem("f.l", "c", 2)');
  AssertEquals('c', Eval('guigetitem("f.l", 2)'));
  AssertEquals('d', Eval('guigetitem("f.l", 3)'));
  Eval('guisetitem("f.l", 0, "x")');
  Eval('guideleteitem("f.l", 1)');
  AssertEquals('x'#13#10'c'#13#10'd'#13#10, Eval('guigetprop("f.l", "ITEMS")'));
end;

procedure TTestScriptForms.ItemErrors;
begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("LISTBOX", "f.l", "ITEMS", "a")');
  Eval('guicreate("EDIT", "f.e")');
  AssertTrue(ErrorOf('guigetitem("f.l", 1)') <> '');
  AssertTrue(ErrorOf('guisetitem("f.l", -1, "x")') <> '');
  AssertTrue(ErrorOf('guideleteitem("f.l", 1)') <> '');
  AssertTrue(ErrorOf('guiadditem("f.l", "x", 2)') <> '');
  AssertTrue(ErrorOf('guigetitemcount("f.e")') <> '');
  AssertEquals('1', Eval('guigetitemcount("f.l")'));
end;

procedure TTestScriptForms.Selection;
begin
  Eval('guicreate("FORM", "f")');
  Eval('guicreate("LISTBOX", "f.l", "MULTISELECT", 1, "ITEMS", "a\r\nb\r\nc")');
  Eval('guiselectitem("f.l", 0, 1)');
  Eval('guiselectitem("f.l", 2, 1)');
  AssertEquals('1', Eval('guiitemselected("f.l", 2)'));
  AssertEquals('0', Eval('guiitemselected("f.l", 1)'));
  AssertEquals('2', Eval('guigetprop("f.l", "SELCOUNT")'));
end;

procedure TTestScriptForms.FailedCreateLeavesNothing;
begin
  AssertTrue(ErrorOf('guicreate("FORM", "f", "NONE", 1)') <> '');
  AssertEquals('0', Eval('guiexists("f")'));
  AssertTrue(FormNamed('f') = nil);
end;

procedure TTestScriptForms.EventCallsLabel;
begin
  MakeClickForm(FScript, 'h = guisetprop("f", "CAPTION", "clicked")');
  Click;
  AssertEquals('clicked', FormNamed('f').Caption);
end;

procedure TTestScriptForms.EventGetAndClear;
begin
  MakeClickForm(FScript, 'h = guisetprop("f", "CAPTION", "clicked")');
  AssertEquals('on_click', Eval('guigetprop("f.b", "ONCLICK")'));
  Eval('guisetprop("f.b", "ONCLICK", "")');
  AssertEquals('', Eval('guigetprop("f.b", "ONCLICK")'));
  Click;
  AssertEquals('new', FormNamed('f').Caption);
end;

// GUI_SHIFT_MDBL (64) comes with a double click, and only with it
procedure TTestScriptForms.DoubleClickShift;
var
  E: TEdit;
begin
  Run(['h = guicreate("FORM", "f", "CAPTION", "new")',
    'h = guicreate("EDIT", "f.e", "ONDBLCLICK", "on_event")', 'h = guisetprop("f.e", "ONCLICK", "on_event")', 'end',
    '@@on_event', 'h = guisetprop("f", "CAPTION", dec(guigetprop("f.e", "SHIFT") and 64))', 'return']);
  E := FormNamed('f').FindComponent('e') as TEdit;
  E.OnDblClick(E);
  AssertEquals('double click', '64', FormNamed('f').Caption);
  E.OnClick(E);
  AssertEquals('click', '0', FormNamed('f').Caption);
  AssertEquals('on_event', LowerCase(Eval('guigetprop("f.e", "ONDBLCLICK")')));
end;

procedure TTestScriptForms.EventNumberRefused;
begin
  Eval('guicreate("FORM", "f")');
  Eval('guisetprop("f", "ONCLICK", 0)');
  AssertTrue(Pos('ONCLICK', ErrorOf('guisetprop("f", "ONCLICK", 5)')) > 0);
end;

procedure TTestScriptForms.EventErrorIsShown;
begin
  MakeClickForm(FScript, 'h = guisetprop("f.none", "CAPTION", "x")');
  Click;
  AssertTrue(FShown, Pos('No GUI element named "f.none" found', FShown) > 0);
end;

// the script has run, but is still there
procedure TTestScriptForms.EventAfterScript;
begin
  MakeClickForm(FScript, 'h = guisetprop("f", "CAPTION", guigetprop("f", "CAPTION") + "!")');
  Click;
  Click;
  AssertEquals('new!!', FormNamed('f').Caption);
end;

procedure TTestScriptForms.EventOfOtherScript;
var
  Other: TScript;
begin
  Other := TScript.Create;
  try
    Modules.AddFunctions(Other);
    MakeClickForm(Other, 'h = guisetprop("f", "CAPTION", "other")');
    Eval('guisetprop("f", "CAPTION", "mine")');
    Click;
    AssertEquals('other', FormNamed('f').Caption);
  finally
    Other.Free;
  end;
end;

procedure TTestScriptForms.DestroyInEvent;
begin
  Run(['h = guicreate("FORM", "f")', 'h = guicreate("FORM", "g")',
    'h = guicreate("BUTTON", "g.b", "ONCLICK", "on_click")', 'end',
    '@@on_click', 'h = guidestroy("f")', 'return']);
  TButton(FormNamed('g').FindComponent('b')).Click;
  AssertTrue(FormNamed('f') = nil);
  AssertTrue(FormNamed('g') <> nil);
  AssertEquals('', FShown);
end;

procedure TTestScriptForms.FormOutlivesScript;
var
  i: Integer;
begin
  MakeClickForm(FScript, 'h = guisetprop("f", "CAPTION", "clicked")');
  FreeAndNil(FScript);
  Click;
  AssertEquals('new', FormNamed('f').Caption);
  // also not a new script, maybe at the same address
  for i := 1 to 3 do
  begin
    FreeAndNil(FScript);
    FScript := TScript.Create;
    Modules.AddFunctions(FScript);
    Run(['r = "x"', 'end', '@@on_click', 'h = guisetprop("f", "CAPTION", "wrong")', 'return']);
    Click;
    AssertEquals('new', FormNamed('f').Caption);
  end;
  AssertEquals('', FShown);
  AssertTrue(Eval('guidestroy("f")') = '1');
end;

procedure TTestScriptForms.StopFreesForms;
begin
  Run(['h = guicreate("FORM", "f")', 'h = guicreate("FORM", "g")']);
  FreeAndNil(FScript);
  Modules.Stop;
  AssertTrue(FormNamed('f') = nil);
  AssertTrue(FormNamed('g') = nil);
end;

// scripts of an ai and /BATCH: answered with cancel instead of waiting
procedure TTestScriptForms.NoDialogs;
var
  Log, Old: string;
  L: TStringList;
begin
  Log := GetTempDir + 'th_scriptforms_test.log';
  Old := SCRIPT_LOG;
  SCRIPT_LOG := Log;
  try
    Eval('guicreate("FORM", "f")');
    AssertEquals(IntToStr(mrCancel), Eval('guishowmodal("f")'));
    L := TStringList.Create;
    try
      L.LoadFromFile(Log);
      AssertTrue(L.Text, Pos('GUISHOWMODAL f', L.Text) > 0);
    finally
      L.Free;
    end;
  finally
    SCRIPT_LOG := Old;
    SysUtils.DeleteFile(Log);
  end;
end;

procedure TTestScriptForms.OnlyForScripts;
var
  P: TCustomPlugin;

  function Has(Script: TCustomPlugin): Boolean;
  var
    i: Integer;
  begin
    Result := False;
    // one more at the end: its number is the count
    for i := 0 to Script.AddExtFunc('TESTEND', 0, 0, vkByte, nil, nil, []) - 1 do
      if Script.ExtFuncName(i) = 'GUICREATE' then
        Result := True;
  end;

begin
  P := TCustomPlugin.Create;
  try
    Modules.AddFunctions(P);
    AssertFalse(Has(P));
    AssertTrue(Has(FScript));
  finally
    P.Free;
  end;
end;

initialization
  RegisterTests([TTestScriptForms]);

end.
