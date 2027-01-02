(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ F1: windows sends WM_HELP to the focused window, the form shows its page.
  nothing is shown, the page is only noted }
unit tcHelpKey;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, ActnList, StdCtrls, Dialogs, fpcunit, testregistry;

type
  TTestHelpKey = class(TTestCase)
  private
    FPage: string;
    procedure Note(const ATopic: string);
    // the page for F1 in the window AFocused
    function F1(AFocused: HWND): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FormAndControls;
    procedure ControlWithAction;
    procedure FocusIsNoControl;
    procedure KeyInTheEditor;
    procedure KeyOfACommand;
    procedure ShortcutField;
    procedure DerivedDialog;
    procedure Message;
    procedure PagesExist;
    procedure MessagesHavePages;
    procedure ScriptTopics;
  end;

implementation

uses
  Menus, LCLType, ExtCtrls, uHelp, uMTHForm, uVclDialogs, fdlgCalc, fdlgSelect, fdlgFindReplace, THButtons, THHexEditorEx,
  THShortcutEdit, THThemedForm, uMcpText;

type
  TdlgFindOther = class(TdlgFindReplace);

procedure TTestHelpKey.Note(const ATopic: string);
begin
  FPage := LowerCase(ExtractFileName(ATopic));
end;

function TTestHelpKey.F1(AFocused: HWND): string;
var
  H: THelpInfo;
begin
  FPage := '';
  FillChar(H, SizeOf(H), 0);
  H.cbSize := SizeOf(H);
  H.iContextType := HELPINFO_WINDOW;
  H.hItemHandle := AFocused;
  SendMessage(AFocused, WM_HELP, 0, LPARAM(@H));
  Result := FPage;
end;

procedure TTestHelpKey.SetUp;
begin
  HelpHook := Note;
  HelpFolderOverride := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..\..\help');
end;

procedure TTestHelpKey.TearDown;
begin
  HelpHook := nil;
  HelpFolderOverride := '';
end;

procedure TTestHelpKey.FormAndControls;
var
  F: TdlgCalc;
  i, n: Integer;
begin
  F := TdlgCalc.Create(nil);
  try
    AssertEquals('form', 'calculator.html', F1(F.Handle));
    n := 0;
    for i := 0 to F.ComponentCount - 1 do
      if (F.Components[i] is TWinControl) and TWinControl(F.Components[i]).HandleAllocated then
      begin
        AssertEquals(F.Components[i].Name, 'calculator.html', F1(TWinControl(F.Components[i]).Handle));
        Inc(n);
      end;
    AssertTrue('controls', n > 0);
  finally
    F.Free;
  end;
end;

procedure TTestHelpKey.ControlWithAction;
var
  F: TdlgCalc;
  B: TButton;
  A: TAction;
begin
  F := TdlgCalc.Create(nil);
  try
    A := TAction.Create(F);
    A.HelpKeyword := 'acFileNew';
    A.HelpType := htKeyword;
    B := TButton.Create(F);
    B.Parent := F;
    B.Action := A;
    AssertEquals('calculator.html', F1(B.Handle));
  finally
    F.Free;
  end;
end;

procedure TTestHelpKey.FocusIsNoControl;
var
  F: TdlgCalc;
  W: HWND;
begin
  // like the empty workspace of the main window
  F := TdlgCalc.Create(nil);
  try
    W := CreateWindowExW(0, 'STATIC', nil, WS_CHILD, 0, 0, 10, 10, F.Handle, 0, HInstance, nil);
    AssertTrue(W <> 0);
    AssertEquals('calculator.html', F1(W));
  finally
    F.Free;
  end;
end;

procedure TTestHelpKey.KeyInTheEditor;
const
  WM_KEYF1 = $004D; // not documented
var
  F: TdlgCalc;
  E: TTHHexEditorEx;
begin
  // windows posts this for the real key only, not for a posted WM_KEYDOWN;
  // the editor must leave it to windows, which makes WM_HELP
  F := TdlgCalc.Create(nil);
  try
    E := TTHHexEditorEx.Create(F);
    E.Parent := F;
    E.HandleNeeded;
    FPage := '';
    PostMessage(E.Handle, WM_KEYF1, 0, 0);
    Application.ProcessMessages;
    AssertEquals('calculator.html', FPage);
  finally
    F.Free;
  end;
end;

type
  // the main window while another one is active: it takes its shortcuts away
  TMainOff = class(TTHThemedForm)
  public
    Off: TShortCut;
    function OwnsShortCut(Key: TShortCut): Boolean; override;
  end;

function TMainOff.OwnsShortCut(Key: TShortCut): Boolean;
begin
  Result := (Key = Off) or inherited OwnsShortCut(Key);
end;

// F1 is the shortcut of a command of the main window: only the command
procedure TTestHelpKey.KeyOfACommand;
var
  Main: TMainOff;
  Docked, Floating: TdlgCalc;
  L: TActionList;
  A: TAction;
begin
  AssertNull('no main window in the tests', Application.MainForm);
  Application.CreateForm(TMainOff, Main);
  Floating := TdlgCalc.Create(nil);
  try
    Docked := TdlgCalc.Create(Main);
    Docked.Parent := Main;
    AssertTrue('main window', Application.MainForm = Main);
    L := TActionList.Create(Main);
    A := TAction.Create(Main);
    A.ActionList := L;
    AssertEquals('free', 'calculator.html', F1(Docked.Handle));
    A.ShortCut := ShortCut(VK_F1, [ssCtrl]);
    AssertEquals('other key', 'calculator.html', F1(Docked.Handle));
    A.ShortCut := ShortCut(VK_F1, []);
    AssertEquals('docked', '', F1(Docked.Handle));
    AssertEquals('a control of it', '', F1(TWinControl(Docked.FindComponent('btnOK')).Handle));
    AssertEquals('floating', 'calculator.html', F1(Floating.Handle));
    A.Enabled := False;
    AssertEquals('command not enabled', '', F1(Docked.Handle));
    A.ShortCut := 0;
    AssertEquals('free again', 'calculator.html', F1(Docked.Handle));
    // the command has opened a window before the help comes
    Main.Off := ShortCut(VK_F1, []);
    AssertEquals('switched off for the moment', '', F1(Docked.Handle));
  finally
    Floating.Free;
    Main.Free;
  end;
  AssertNull('gone', Application.MainForm);
end;

// the field takes F1 as the new shortcut
procedure TTestHelpKey.ShortcutField;
var
  F: TdlgSelect;
  E: TTHShortcutEdit;
  B: TTHButton;
begin
  F := TdlgSelect.Create(nil);
  try
    E := TTHShortcutEdit.Create(F);
    E.Parent := F;
    AssertEquals('field', '', F1(E.Handle));
    AssertEquals('beside it', 'set_selection.html', F1(F.Handle));
    B := TTHButton(F.FindComponent('btnHelp'));
    AssertNotNull('button', B);
    FPage := '';
    B.Click;
    AssertEquals('help button', 'set_selection.html', FPage);
  finally
    F.Free;
  end;
end;

procedure TTestHelpKey.DerivedDialog;
var
  F: TdlgFindOther;
begin
  F := TdlgFindOther.Create(nil);
  try
    AssertEquals('find_replace.html', F1(F.Handle));
  finally
    F.Free;
  end;
end;

procedure TTestHelpKey.Message;
var
  F: TForm;
begin
  F := CreateMessageDialog('text', mtError, [mbOK]);
  try
    AssertEquals('no context', '', F1(F.Handle));
    F.HelpContext := 100;
    AssertEquals('process_not_readable.html', F1(F.Handle));
  finally
    F.Free;
  end;
end;

// each window has a page, except the one that shows the text of a script
procedure TTestHelpKey.PagesExist;
const
  DIRS: array[0..1] of string = ('forms', 'modules');
  NO_PAGE = ' TdlgTextBox ';
  NO_FILE: array[0..8] of string = ('TdlgPalette', 'TdlgImport', 'TdlgEditorOptions', 'TdlgMcpServer', 'TdlgCustomizeTB',
    'TdlgCustomTranslation', 'TdlgSetHighlightValues', 'TdlgEditTools', 'version');
var
  Dir, s, Name, Bad: string;
  R: TSearchRec;
  L: TStringList;
  n: Integer;
begin
  n := 0;
  Bad := '';
  L := TStringList.Create;
  try
    for s in DIRS do
    begin
      Dir := HelpFolderOverride + '\..\src\' + s + '\';
      if SysUtils.FindFirst(Dir + 'f*.lfm', faAnyFile, R) <> 0 then
        Fail('no forms in ' + Dir);
      repeat
        L.LoadFromFile(Dir + R.Name);
        Name := Trim(Copy(L[0], Pos(':', L[0]) + 1, MaxInt));
        if (Copy(Name, 1, 4) <> 'Tdlg') and (Copy(Name, 1, 3) <> 'Tfm') then
          Continue; // a page of the settings
        Inc(n);
        if (HelpTopicPage(Name) = '') <> (Pos(' ' + Name + ' ', NO_PAGE) > 0) then
          Bad := Bad + Name + ' ';
      until SysUtils.FindNext(R) <> 0;
      SysUtils.FindClose(R);
    end;
  finally
    L.Free;
  end;
  for s in NO_FILE do
    if HelpTopicPage(s) = '' then
      Bad := Bad + s + ' ';
  AssertTrue('forms: ' + IntToStr(n), n > 25);
  AssertEquals('', Bad);
  AssertEquals('index.html', ExtractFileName(HelpTopicPath('nothing')));
end;

// each number that a message can have
procedure TTestHelpKey.MessagesHavePages;
var
  L: TStringList;
  s, Bad: string;
  n, Number: Integer;
begin
  n := 0;
  Bad := '';
  L := TStringList.Create;
  try
    L.LoadFromFile(HelpFolderOverride + '\..\src\core\uHelpIndices.pas');
    for s in L do
      if Pos('  IDH_', s) = 1 then
      begin
        Number := StrToInt(Trim(Copy(s, Pos('=', s) + 1, Pos(';', s) - Pos('=', s) - 1)));
        if Number = 0 then
          Continue;
        Inc(n);
        if HelpTopicPage(IntToStr(Number)) = '' then
          Bad := Bad + IntToStr(Number) + ' ';
      end;
  finally
    L.Free;
  end;
  AssertTrue('numbers: ' + IntToStr(n), n > 20);
  AssertEquals('', Bad);
end;

// those that the description of script_help names
procedure TTestHelpKey.ScriptTopics;
var
  s: string;
begin
  for s in SCRIPT_HELP_TOPICS do
    AssertTrue(s, HelpTopicPage('script.' + s) <> '');
  AssertEquals('', HelpTopicPage('script.nothing'));
  AssertEquals('a name, no path', '', HelpTopicPage('script.\..\index'));
end;

initialization
  RegisterTest(TTestHelpKey);
end.
