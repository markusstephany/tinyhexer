(*
  Tiny Hexer - tests of the pages of the settings dialog
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit tcSettingsPages;

{$mode delphi}

interface

uses
  Classes, Forms, ExtCtrls, ComCtrls, THScriptFiles, fpcunit, testregistry, THPanels, THLists, uSettingsPages,
  uGlobalOptions, fraSetFiles, fraSetToolbar, fraSetAiTools, fraSetPermissions, fraSetScripts, uScriptEvents, tcSettings, uPermitRules;

type
  TTestSettingsPages = class(TTestCase)
  private
    FForm: TForm;
    FNav: TTHNavList;
    FPages: TSettingsPages;
    FMade: string;
    FLookNav: TTHNavList;
    FLook: TSettingsPages;
    procedure MakeLookPages;
    procedure LookNavChange(Sender: TObject);
    procedure Made(Page: TSettingsPage);
    procedure NavChange(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure GroupsAndOrder;
    procedure MadeWhenShown;
    procedure MistakeShowsItsPage;
    procedure AppliedAfterAll;
    procedure NoSuchPage;
    procedure FailedPageIsNotKept;
    procedure AllPagesHaveTheirForm;
    procedure EnterAndLeave;
    procedure PagesOfTheEditor;
    procedure LookGoesFromPageToPage;
    procedure LookShowsHexDigits;
    procedure LookUnchanged;
    procedure LookChangesNothingElse;
    procedure LookKeepsFixedSize;
    procedure LookWithoutFile;
    procedure LookAsDefault;
    procedure TextColorOnly;
  end;

  // the page "Toolbar"
  TTestFilesPage = class(TTestCase)
  published
    procedure BackupExtension;
  end;

  TTestToolbarPage = class(TTestCase)
  private
    FForm: TForm;
    FPage: TToolbarSettings;
    FOptions: TGlobalOptions;
    FTaken: string;
    procedure Take(const Lines: string);
    function Shown(List: TTHListView): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ShowsBothLists;
    procedure SearchFindsNameAndMenu;
    procedure UnchangedIsNotTaken;
    procedure AddsBehindTheSelected;
    procedure RemovedGoesBack;
    procedure MovesUpAndDown;
    procedure BackToTheDefault;
  end;

  // the page "AI tools"
  TTestAiToolsPage = class(TTestCase)
  private
    FForm: TForm;
    FPage: TAiToolsSettings;
    FOptions: TGlobalOptions;
    FTaken: Boolean;
    FNew: TMcpOptions;
    procedure Take(const Value: TMcpOptions);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TakesTheValues;
    procedure WrongPortStaysOpen;
    procedure SwitchedOnMakesKey;
    procedure ScriptsAsTools;
    procedure NotThereForAi;
    procedure AiChangesNothing;
  end;

  // the scripts that run automatically on events, on the page "Scripts"
  TTestScriptsPage = class(TTestCase)
  private
    FForm: TForm;
    FPage: TScriptSettings;
    FEvents: TScriptEvents;
    FOptions: TGlobalOptions;
    FScope: TConfigScope;
    function Row(const FileName: string): TListItem;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure NoScripts;
    procedure SwitchOn;
    procedure AiChangesNothing;
  end;

  // the page "Permissions"
  TTestPermissionsPage = class(TTestCase)
  private
    FForm: TForm;
    FPage: TPermissionSettings;
    FOptions: TGlobalOptions;
    // the answers for ai tools, a letter for each row
    function Ai: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ShowsTheRules;
    procedure LevelChangesAllRows;
    procedure RowChangesTheLevel;
    procedure WarnsOfPowerful;
    procedure TellsOfSafeFolders;
    procedure ExceptionsAreKept;
    procedure UnchangedIsTheSame;
    procedure AiChangesNothing;
  end;

implementation

uses
  SysUtils, uMacro, uPersistence, uPermit, uCmdEffect, THHexEditorEx, uEditorDefaults, fraEditorLook, fraSetLayout, fraSetColors;

{$R *.lfm}

type
  // only in the dialog during these tests
  TFakePage = class(TSettingsPage)
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Available: Boolean; override;
    procedure Fill; override;
    function Check(out Why: string): Boolean; override;
    procedure Apply; override;
    procedure Applied; override;
    procedure Enter; override;
    procedure Leave; override;
  end;

  TFakeB = class(TFakePage)
    class function Place: Integer; override;
  end;

  TFakeA = class(TFakePage)
    class function Place: Integer; override;
  end;

  TFakeLast = class(TFakePage)
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
  end;

var
  Testing: Boolean = False;
  Moves: string;
  Log, Mistake, Broken: string;

class function TFakePage.PageName: string;
begin
  Result := ClassName;
end;

class function TFakePage.Title: string;
begin
  Result := 'The ' + ClassName;
end;

class function TFakePage.Group: TSettingsGroup;
begin
  Result := sgProgram;
end;

class function TFakePage.Available: Boolean;
begin
  Result := Testing;
end;

procedure TFakePage.Fill;
begin
  if Broken = ClassName then
    raise Exception.Create('broken');
  Log := Log + 'fill ' + ClassName + ' ';
end;

function TFakePage.Check(out Why: string): Boolean;
begin
  Why := '';
  Result := Mistake <> ClassName;
  if not Result then
    Why := 'wrong';
end;

procedure TFakePage.Apply;
begin
  Log := Log + 'apply ' + ClassName + ' ';
end;

procedure TFakePage.Applied;
begin
  Log := Log + 'applied ' + ClassName + ' ';
end;

procedure TFakePage.Enter;
begin
  Moves := Moves + 'enter ' + ClassName + ' ';
end;

procedure TFakePage.Leave;
begin
  Moves := Moves + 'leave ' + ClassName + ' ';
end;

class function TFakeB.Place: Integer;
begin
  Result := 1002;
end;

class function TFakeA.Place: Integer;
begin
  Result := 1001;
end;

class function TFakeLast.Group: TSettingsGroup;
begin
  Result := sgAutomation;
end;

class function TFakeLast.Place: Integer;
begin
  Result := 1001;
end;

procedure TTestSettingsPages.Made(Page: TSettingsPage);
begin
  FMade := FMade + Page.PageName + ' ';
end;

procedure TTestSettingsPages.NavChange(Sender: TObject);
begin
  if FPages <> nil then
    FPages.ShowPage;
end;

procedure TTestSettingsPages.SetUp;
var
  P: TPanel;
begin
  Testing := True;
  Log := '';
  Moves := '';
  Mistake := '';
  Broken := '';
  FMade := '';
  FForm := TForm.CreateNew(nil);
  FNav := TTHNavList.Create(FForm);
  FNav.Parent := FForm;
  FNav.OnChange := NavChange;
  P := TPanel.Create(FForm);
  P.Parent := FForm;
  FPages := TSettingsPages.Create(FForm, FNav, P);
  FPages.OnCreatePage := Made;
end;

procedure TTestSettingsPages.TearDown;
begin
  FPages := nil;
  FreeAndNil(FForm);
  Testing := False;
end;

procedure TTestSettingsPages.GroupsAndOrder;
var
  A, B, L: Integer;
begin
  A := FNav.Items.IndexOf('The TFakeA');
  B := FNav.Items.IndexOf('The TFakeB');
  L := FNav.Items.IndexOf('The TFakeLast');
  AssertTrue('by place, not as registered', (A >= 0) and (B = A + 1));
  AssertTrue('by group', L > B);
  AssertEquals('one heading for a group', '', FNav.Headings[B]);
  AssertEquals('the first group', 'Program', FNav.Headings[0]);
end;

procedure TTestSettingsPages.MadeWhenShown;
begin
  AssertEquals('', Log);
  AssertTrue(FPages.SelectPage('tfakeb'));
  AssertEquals('fill TFakeB ', Log);
  AssertEquals('TFakeB ', FMade);
  AssertTrue(FPages.SelectPage('TFakeA'));
  AssertTrue(FPages.SelectPage('TFakeB'));
  AssertEquals('only once', 'fill TFakeB fill TFakeA ', Log);
  AssertEquals('TFakeB', FPages.PageName);
  AssertTrue(FPages.Current is TFakeB);
  AssertTrue(FPages.Current.Visible);
end;

procedure TTestSettingsPages.MistakeShowsItsPage;
var
  Why: string;
begin
  Mistake := 'TFakeA';
  FPages.SelectPage('TFakeB');
  AssertTrue('a page never shown cannot be wrong', FPages.Check(Why));
  FPages.SelectPage('TFakeA');
  FPages.SelectPage('TFakeB');
  AssertFalse(FPages.Check(Why));
  AssertEquals('wrong', Why);
  AssertEquals('TFakeA', FPages.PageName);
end;

procedure TTestSettingsPages.AppliedAfterAll;
begin
  FPages.SelectPage('TFakeB');
  FPages.SelectPage('TFakeA');
  Log := '';
  FPages.Apply;
  AssertEquals('apply TFakeA apply TFakeB applied TFakeA applied TFakeB ', Log);
end;

procedure TTestSettingsPages.NoSuchPage;
begin
  FPages.SelectPage('TFakeA');
  AssertFalse(FPages.SelectPage('nosuchpage'));
  AssertEquals('stays', 'TFakeA', FPages.PageName);
end;

procedure TTestSettingsPages.FailedPageIsNotKept;
begin
  Broken := 'TFakeB';
  try
    FPages.SelectPage('TFakeB');
    Fail('no error');
  except
    on E: EAssertionFailedError do
      raise;
    on E: Exception do
      AssertEquals('broken', E.Message);
  end;
  Log := '';
  FPages.Apply;
  AssertEquals('OK leaves it out', '', Log);
end;

// the frames of the program can be made: names and handlers fit their form
procedure TTestSettingsPages.AllPagesHaveTheirForm;
var
  C: TSettingsPageClass;
  n: Integer;
begin
  n := 0;
  for C in SettingsPageClasses do
    if not C.InheritsFrom(TFakePage) then
    begin
      C.Create(FForm).Free;
      AssertTrue(C.ClassName, (C.PageName <> '') and (C.Title <> ''));
      Inc(n);
    end;
  AssertTrue('pages', n >= 11);
end;

// what one page changed is there for the next
procedure TTestSettingsPages.EnterAndLeave;
begin
  FPages.SelectPage('TFakeA');
  FPages.SelectPage('TFakeB');
  AssertEquals('enter TFakeA leave TFakeA enter TFakeB ', Moves);
  Moves := '';
  FPages.Apply;
  AssertEquals('the page shown', 'leave TFakeB ', Moves);
end;

procedure TTestSettingsPages.PagesOfTheEditor;
var
  F: TForm;
  Nav: TTHNavList;
  P: TPanel;
  i: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    Nav := TTHNavList.Create(F);
    Nav.Parent := F;
    P := TPanel.Create(F);
    P.Parent := F;
    TSettingsPages.Create(F, Nav, P, EDITOR_SETTINGS);
    AssertEquals('Layout' + LineEnding + 'Colors', Trim(Nav.Items.Text));
    AssertEquals('View', Nav.Headings[0]);
    AssertEquals('one heading', '', Nav.Headings[1]);
    for i := 0 to Nav.Items.Count - 1 do
      AssertEquals('only in one dialog', -1, FNav.Items.IndexOf(Nav.Items[i]));
  finally
    F.Free;
  end;
end;

procedure TTestSettingsPages.LookNavChange(Sender: TObject);
begin
  if FLook <> nil then
    FLook.ShowPage;
end;

procedure TTestSettingsPages.MakeLookPages;
var
  P: TPanel;
begin
  FLook := nil;
  FLookNav := TTHNavList.Create(FForm);
  FLookNav.Parent := FForm;
  FLookNav.OnChange := LookNavChange;
  P := TPanel.Create(FForm);
  P.Parent := FForm;
  FLook := TSettingsPages.Create(FForm, FLookNav, P, EDITOR_SETTINGS);
  FLook.ShowPage; // the first, as the dialog does
end;

// the example has the digits of the settings
procedure TTestSettingsPages.LookShowsHexDigits;
var
  Look: TEditorLook;
  Lower: Boolean;
begin
  for Lower := False to True do
  begin
    StartEditorLook(Look, '');
    Look.HexLowerCase := Lower;
    TEditorLookPage.Look := @Look;
    MakeLookPages;
    try
      AssertTrue(FLook.SelectPage('layout'));
      AssertEquals(Lower, (FLook.Current as TLayoutSettings).Hexer.HexLowerCase);
      AssertTrue(FLook.SelectPage('colors'));
      AssertEquals(Lower, (FLook.Current as TColorSettings).Hexer.HexLowerCase);
      FLook.Apply;
      AssertFalse('no change', Look.Changed);
    finally
      TEditorLookPage.Look := nil;
    end;
  end;
end;

procedure TTestSettingsPages.LookGoesFromPageToPage;
var
  Look: TEditorLook;
begin
  StartEditorLook(Look, '');
  Look.HasFile := True;
  TEditorLookPage.Look := @Look;
  MakeLookPages;
  try
    AssertTrue(FLook.SelectPage('layout'));
    (FLook.Current as TLayoutSettings).cbRulerBar.Checked := False;
    AssertTrue(FLook.SelectPage('colors'));
    AssertTrue('example of changed bytes', (FLook.Current as TColorSettings).Hexer.ByteChanged[2]);
    AssertFalse('in the preview of the other page', (FLook.Current as TColorSettings).Hexer.ShowRuler);
    (FLook.Current as TColorSettings).Hexer.Colors.ChangedText := $123456;
    FLook.Apply;
    AssertTrue(Look.Changed);
    with TTHHexEditorEx.Create(FForm) do
    begin
      Parent := FForm;
      PropertiesAsString := Look.Result;
      AssertFalse('layout', ShowRuler);
      AssertEquals('color', $123456, Colors.ChangedText);
    end;
  finally
    TEditorLookPage.Look := nil;
  end;
end;

procedure TTestSettingsPages.LookUnchanged;
var
  Look: TEditorLook;
begin
  StartEditorLook(Look, '');
  Look.HasFile := True;
  TEditorLookPage.Look := @Look;
  MakeLookPages;
  try
    FLook.SelectPage('layout');
    FLook.SelectPage('colors');
    FLook.SelectPage('layout');
    FLook.Apply;
    AssertFalse(Look.Changed);
  finally
    TEditorLookPage.Look := nil;
  end;
end;

// one change does not give new files another font or cursor
procedure TTestSettingsPages.LookChangesNothingElse;
var
  Look: TEditorLook;
  Before, After: TTHHexEditorEx;
begin
  StartEditorLook(Look, '');
  Look.HasFile := True;
  TEditorLookPage.Look := @Look;
  MakeLookPages;
  try
    FLook.SelectPage('layout');
    (FLook.Current as TLayoutSettings).cbRulerBar.Checked := False;
    FLook.Apply;
  finally
    TEditorLookPage.Look := nil;
  end;
  Before := TTHHexEditorEx.Create(FForm);
  Before.Parent := FForm;
  SetEditorDefaults(Before);
  Before.ShowRuler := False;
  After := TTHHexEditorEx.Create(FForm);
  After.Parent := FForm;
  SetEditorDefaults(After);
  After.PropertiesAsString := Look.Result;
  AssertEquals(Before.PropertiesAsString, After.PropertiesAsString);
end;

// without a file the values are the default anyway
procedure TTestSettingsPages.LookWithoutFile;
var
  Look: TEditorLook;
begin
  StartEditorLook(Look, '');
  TEditorLookPage.Look := @Look;
  try
    MakeLookPages;
    AssertEquals('the same without a file', 'View', FLookNav.Headings[0]);
    FLook.SelectPage('layout');
    with FLook.Current as TLayoutSettings do
    begin
      AssertTrue(cbDefault.Checked);
      AssertTrue(lbApplyNote.Caption, Pos('new files', lbApplyNote.Caption) > 0);
      AssertFalse(cbDefault.Enabled);
      AssertFalse(cbAll.Enabled);
    end;
    FLook.Apply;
    AssertFalse('nothing changed', Look.Changed);
  finally
    TEditorLookPage.Look := nil;
  end;
end;

// set on one page, seen on the other; OK then applies the values unchanged
{ the background of the active field stays when only a text color is chosen }
procedure TTestSettingsPages.TextColorOnly;
var
  F: TForm;
  Nav: TTHNavList;
  P: TPanel;
  Pages: TSettingsPages;
  Look: TEditorLook;
  Page: TColorSettings;
  i: Integer;
  Bad: string;
begin
  StartEditorLook(Look, '');
  Look.HasFile := True;
  TEditorLookPage.Look := @Look;
  F := TForm.CreateNew(nil);
  try
    Nav := TTHNavList.Create(F);
    Nav.Parent := F;
    P := TPanel.Create(F);
    P.Parent := F;
    Pages := TSettingsPages.Create(F, Nav, P, EDITOR_SETTINGS);
    Pages.ShowPage;
    AssertTrue(Pages.SelectPage('colors'));
    Pages.ShowPage;
    Page := Pages.Current as TColorSettings;
    Bad := '';
    for i := 2 to 9 do
    begin
      Page.cbColors.ItemIndex := 10;
      Page.cbColorsSelect(Page.cbColors);
      Page.cbBack.Selected := $80FFFF;
      Page.cbForeSelect(Page.cbBack);
      AssertEquals('set', $80FFFF, Page.Hexer.Colors.ActiveFieldBackground);
      Page.cbColors.ItemIndex := i;
      Page.cbColorsSelect(Page.cbColors);
      Page.cbFore.Selected := $123456 + i;
      Page.cbForeSelect(Page.cbFore);
      if Page.Hexer.Colors.ActiveFieldBackground <> $80FFFF then
        Bad := Bad + Page.cbColors.Items[i] + '; ';
    end;
    AssertEquals('text color', $123456 + 6, Page.Hexer.Colors.Grid);
    AssertEquals('lost with', '', Bad);
  finally
    F.Free;
    TEditorLookPage.Look := nil;
  end;
end;

procedure TTestSettingsPages.LookAsDefault;
var
  Look: TEditorLook;
begin
  StartEditorLook(Look, '');
  Look.HasFile := True;
  Look.CanApplyToAll := True;
  TEditorLookPage.Look := @Look;
  try
    MakeLookPages;
    FLook.SelectPage('layout');
    AssertFalse((FLook.Current as TLayoutSettings).cbDefault.Checked);
    (FLook.Current as TLayoutSettings).cbDefault.Checked := True;
    FLook.SelectPage('colors');
    AssertTrue((FLook.Current as TColorSettings).cbDefault.Checked);
    AssertTrue((FLook.Current as TColorSettings).cbAll.Enabled);
    FLook.Apply;
    AssertTrue(Look.AsDefault and Look.Changed and not Look.ApplyToAll);
  finally
    TEditorLookPage.Look := nil;
  end;
end;

procedure TTestSettingsPages.LookKeepsFixedSize;
var
  Look, Again: TEditorLook;
begin
  StartEditorLook(Look, '');
  Look.HasFile := True;
  TEditorLookPage.Look := @Look;
  MakeLookPages;
  try
    FLook.SelectPage('layout');
    (FLook.Current as TLayoutSettings).cbFixedFile.Checked := True;
    FLook.SelectPage('colors');
    FLook.Apply;
    AssertTrue(Look.Changed);
    StartEditorLook(Again, Look.Result);
    AssertTrue(Again.FixedSize);
  finally
    TEditorLookPage.Look := nil;
  end;
end;

{ TTestToolbarPage }

procedure TTestToolbarPage.Take(const Lines: string);
begin
  FTaken := StringReplace(Lines, LineEnding, ',', [rfReplaceAll]);
end;

function TTestToolbarPage.Shown(List: TTHListView): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to List.Items.Count - 1 do
    Result := Result + List.Items[i].Caption + ',';
end;

procedure TTestToolbarPage.SetUp;
const
  NAMES: array[0..3] of string = ('acNew', 'acOpen', 'acSave', '#Tool');
var
  A: uMacro.TAction;
  N: string;
  P: PHotKeyRec;
begin
  FForm := TForm.CreateNew(nil);
  FTaken := 'nothing';
  FOptions := Default(TGlobalOptions);
  FOptions.ToolBarActions := TStringList.Create;
  FOptions.HotKeyList := TStringList.Create;
  for N in NAMES do
  begin
    A := uMacro.TAction.Create(FForm);
    A.Caption := Copy(N, Length(N) - 3, 4);
    FOptions.ToolBarActions.AddObject(N, A);
    New(P);
    P^ := Default(THotKeyRec);
    P^.a := A;
    P^.Menu := 'File/' + N[3];
    FOptions.HotKeyList.AddObject('', TObject(P));
  end;
  // the item of the last line is not there now
  FOptions.ToolBar := 'acNew'#13#10#13#10'#Tool'#13#10'#Gone';
  FOptions.ToolBarDefault := 'acOpen'#13#10#13#10'acSave';
  FOptions.TakeToolBar := Take;
  TGlobalPage.Options := @FOptions;
  FPage := TToolbarSettings.Create(FForm);
  FPage.Parent := FForm;
  FPage.lvAvailable.HandleNeeded;
  FPage.lvCurrent.HandleNeeded;
  FPage.Fill;
end;

procedure TTestToolbarPage.TearDown;
var
  i: Integer;
begin
  FreeAndNil(FForm);
  TGlobalPage.Options := nil;
  FreeAndNil(FOptions.ToolBarActions);
  for i := 0 to FOptions.HotKeyList.Count - 1 do
    Dispose(PHotKeyRec(FOptions.HotKeyList.Objects[i]));
  FreeAndNil(FOptions.HotKeyList);
end;

procedure TTestToolbarPage.ShowsBothLists;
begin
  AssertEquals('cNew,Separator,Tool,', Shown(FPage.lvCurrent));
  AssertEquals('Separator,Open,Save,', Shown(FPage.lvAvailable));
  AssertFalse(FPage.btnAdd.Enabled or FPage.btnRemove.Enabled or
    FPage.btnUp.Enabled or FPage.btnDown.Enabled);
end;

procedure TTestToolbarPage.SearchFindsNameAndMenu;
begin
  FPage.edSearch.Text := 'OPEN';
  AssertEquals('Open,', Shown(FPage.lvAvailable));
  FPage.edSearch.Text := 'file ave';
  AssertEquals('menu and name', 'Save,', Shown(FPage.lvAvailable));
  AssertEquals('only the available', 'cNew,Separator,Tool,', Shown(FPage.lvCurrent));
  FPage.lvAvailable.ItemIndex := 0;
  FPage.btnAddClick(nil);
  AssertEquals('the search stays', '', Shown(FPage.lvAvailable));
  FPage.edSearch.Text := '';
  AssertEquals('Separator,Open,', Shown(FPage.lvAvailable));
end;

// it would lose the button that is hidden for the moment
procedure TTestToolbarPage.UnchangedIsNotTaken;
begin
  FPage.Apply;
  AssertEquals('nothing', FTaken);
end;

procedure TTestToolbarPage.AddsBehindTheSelected;
begin
  FPage.lvCurrent.ItemIndex := 0;
  FPage.lvAvailable.ItemIndex := 2;
  FPage.btnAddClick(nil);
  FPage.lvAvailable.ItemIndex := 0;
  FPage.btnAddClick(nil);
  AssertEquals('the separator stays', 'Separator,Open,', Shown(FPage.lvAvailable));
  FPage.Apply;
  AssertEquals('acNew,acSave,,,#Tool,', FTaken);
end;

procedure TTestToolbarPage.RemovedGoesBack;
begin
  FPage.lvCurrent.ItemIndex := 0;
  FPage.btnRemoveClick(nil);
  AssertEquals('Separator,cNew,Open,Save,', Shown(FPage.lvAvailable));
  AssertEquals('the next is selected', 0, FPage.lvCurrent.ItemIndex);
  FPage.btnRemoveClick(nil);
  AssertEquals('one separator is enough', 'Separator,cNew,Open,Save,', Shown(FPage.lvAvailable));
  FPage.Apply;
  AssertEquals('#Tool,', FTaken);
end;

procedure TTestToolbarPage.MovesUpAndDown;
begin
  FPage.lvCurrent.ItemIndex := 0;
  FPage.btnDownClick(nil);
  AssertEquals(1, FPage.lvCurrent.ItemIndex);
  FPage.btnDownClick(nil);
  AssertFalse('last', FPage.btnDown.Enabled);
  FPage.btnUpClick(nil);
  FPage.Apply;
  AssertEquals(',acNew,#Tool,', FTaken);
end;

procedure TTestToolbarPage.BackToTheDefault;
begin
  FPage.btnResetClick(nil);
  AssertEquals('Separator,cNew,Tool,', Shown(FPage.lvAvailable));
  FPage.Apply;
  AssertEquals('acOpen,,acSave,', FTaken);
end;

{ TTestAiToolsPage }

procedure TTestAiToolsPage.Take(const Value: TMcpOptions);
begin
  FTaken := True;
  FNew := Value;
end;

procedure TTestAiToolsPage.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FTaken := False;
  FOptions := Default(TGlobalOptions);
  FOptions.Mcp.Port := 7345;
  FOptions.Mcp.Token := 'key';
  FOptions.TakeMcp := Take;
  TGlobalPage.Options := @FOptions;
  FPage := TAiToolsSettings.Create(FForm);
  FPage.Parent := FForm;
  FPage.Fill;
end;

procedure TTestAiToolsPage.TearDown;
begin
  FreeAndNil(FForm);
  TGlobalPage.Options := nil;
end;

procedure TTestAiToolsPage.TakesTheValues;
var
  Why: string;
begin
  FPage.edPort.Text := '8000';
  AssertTrue(FPage.Check(Why));
  FPage.Apply;
  AssertFalse('the server starts after all pages', FTaken);
  FPage.Applied;
  AssertFalse(FNew.Enabled);
  AssertEquals(8000, FNew.Port);
  AssertEquals('key', FNew.Token);
end;

procedure TTestAiToolsPage.WrongPortStaysOpen;
var
  Why: string;
begin
  FPage.edPort.Text := '80';
  AssertFalse(FPage.Check(Why));
  AssertTrue(Why, Pos('1024', Why) > 0);
  FPage.edPort.Text := '';
  AssertFalse(FPage.Check(Why));
end;

procedure TTestAiToolsPage.SwitchedOnMakesKey;
begin
  FPage.cbEnabled.Checked := True;
  AssertEquals('the old key stays', 'key', FPage.edToken.Text);
  FPage.cbEnabled.Checked := False;
  FPage.edToken.Text := '';
  FPage.cbEnabled.Checked := True;
  AssertTrue(FPage.edToken.Text <> '');
end;

procedure TTestAiToolsPage.NotThereForAi;
begin
  AssertTrue(Pos('aitools', SettingsPageNames) > 0);
  PushActor(akAi);
  try
    // also in a script that the ai runs
    PushActor(akOwnScript);
    try
      AssertEquals(0, Pos('aitools', SettingsPageNames));
    finally
      PopActor;
    end;
  finally
    PopActor;
  end;
end;

// only what is ticked is kept; a script with a problem cannot be ticked
procedure WriteScript(const Name, Text: string);
begin
  ForceDirectories(ScriptsFolder);
  with TStringStream.Create(Text) do
  try
    SaveToFile(ScriptsFolder + Name);
  finally
    Free;
  end;
end;

procedure TTestAiToolsPage.ScriptsAsTools;

  function Row(const FileName: string): TListItem;
  begin
    for Result in FPage.lvScripts.Items do
      if Result.SubItems[0] = FileName then
        Exit;
    Fail(FileName);
  end;

begin
  WriteScript('th_page1.ths', 'option tool, "th_one"'#13#10'option tooltext, "One"'#13#10);
  WriteScript('th_page2.ths', 'option tool, "th_two"'#13#10'option tooltext, "Two"'#13#10);
  WriteScript('th_page3.ths', 'option tool, "th_three"'#13#10);
  try
    FOptions.Mcp.Scripts.Names := 'th_page2.ths|gone.ths|th_page3.ths';
    FPage.Fill;
    AssertEquals('user_th_one', Row('th_page1.ths').Caption);
    AssertEquals('One', Row('th_page1.ths').SubItems[1]);
    AssertFalse(Row('th_page1.ths').Checked);
    AssertTrue(Row('th_page2.ths').Checked);
    AssertTrue(Pos('TOOLTEXT', Row('th_page3.ths').SubItems[1]) > 0);
    AssertFalse(Row('th_page3.ths').Checked);
    Row('th_page3.ths').Checked := True;
    FPage.lvScriptsItemChecked(FPage.lvScripts, Row('th_page3.ths'));
    AssertFalse('has a problem', Row('th_page3.ths').Checked);
    Row('th_page1.ths').Checked := True;
    FPage.Applied;
    AssertEquals('th_page1.ths|th_page2.ths', FNew.Scripts.Names);
  finally
    SysUtils.DeleteFile(ScriptsFolder + 'th_page1.ths');
    SysUtils.DeleteFile(ScriptsFolder + 'th_page2.ths');
    SysUtils.DeleteFile(ScriptsFolder + 'th_page3.ths');
  end;
end;

// a page that is there anyway
procedure TTestAiToolsPage.AiChangesNothing;
var
  Why: string;
  Denied: Integer;
begin
  Denied := 0;
  PushActor(akAi);
  try
    AssertFalse(FPage.Check(Why));
    try
      FPage.Applied;
    except
      on EPermitDenied do
        Inc(Denied);
    end;
    try
      FPage.Fill;
    except
      on EPermitDenied do
        Inc(Denied);
    end;
  finally
    PopActor;
  end;
  AssertEquals(2, Denied);
  AssertFalse(FTaken);
end;

{ TTestPermissionsPage }

procedure TTestPermissionsPage.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FOptions := Default(TGlobalOptions);
  FOptions.Permits.Rules[raOwn] := 'programs=ask';
  FOptions.Permits.Folders := 'c:\a\' + LineEnding + 'c:\b\';
  FOptions.Permits.Servers := 'nas';
  FOptions.Permits.Scripts := 'c:\x\y.ths';
  TGlobalPage.Options := @FOptions;
  FPage := TPermissionSettings.Create(FForm);
  FPage.Parent := FForm;
  FPage.lvRules.HandleNeeded;
  FPage.lvExceptions.HandleNeeded;
  FPage.Fill;
end;

procedure TTestPermissionsPage.TearDown;
begin
  FreeAndNil(FForm);
  TGlobalPage.Options := nil;
  SetPermitOptions(Default(TPermitOptions));
end;

function TTestPermissionsPage.Ai: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FPage.lvRules.Items.Count - 1 do
    Result := Result + FPage.lvRules.Items[i].SubItems[1][2];
end;

procedure TTestPermissionsPage.ShowsTheRules;
begin
  // aLlow, aSk, dEny
  AssertEquals('lsss' + 'ee' + 'sssssss' + 'e' + 's', Ai);
  AssertEquals('Custom', FPage.cbLevelOwn.Text);
  AssertEquals('Ask', FPage.cbLevelAi.Text);
  AssertEquals('Start programs', FPage.lvRules.Items[Ord(pwPrograms)].Caption);
  AssertEquals('Ask', FPage.lvRules.Items[Ord(pwPrograms)].SubItems[0]);
  AssertEquals('ai has no standard', -1, FPage.cbLevelAi.Items.IndexOf('Standard'));
  FPage.lvRules.ItemIndex := Ord(pwDlls);
  AssertEquals('Ask', FPage.cbRowOwn.Text);
  AssertEquals('Deny', FPage.cbRowAi.Text);
end;

procedure TTestPermissionsPage.LevelChangesAllRows;
begin
  FPage.cbLevelAi.ItemIndex := FPage.cbLevelAi.Items.IndexOf('Allow everything');
  FPage.cbLevelSelect(FPage.cbLevelAi);
  AssertEquals(StringOfChar('l', Ord(High(TPermitRow)) + 1), Ai);
  AssertEquals('Allow', FPage.cbRowAi.Text);
  FPage.cbLevelAi.ItemIndex := FPage.cbLevelAi.Items.IndexOf('Custom');
  FPage.cbLevelSelect(FPage.cbLevelAi);
  AssertEquals('nothing changed', 'Allow everything', FPage.cbLevelAi.Text);
  FPage.cbLevelOwn.ItemIndex := FPage.cbLevelOwn.Items.IndexOf('Standard');
  FPage.cbLevelSelect(FPage.cbLevelOwn);
  FPage.Apply;
  AssertEquals('', FOptions.Permits.Rules[raOwn]);
end;

procedure TTestPermissionsPage.RowChangesTheLevel;
begin
  FPage.lvRules.ItemIndex := Ord(pwWriteFiles);
  FPage.cbRowAi.ItemIndex := Ord(paDeny);
  FPage.cbRowSelect(FPage.cbRowAi);
  AssertEquals('Custom', FPage.cbLevelAi.Text);
  AssertEquals('Deny', FPage.lvRules.Items[Ord(pwWriteFiles)].SubItems[1]);
  FPage.Apply;
  AssertEquals('writefiles=deny', FOptions.Permits.Rules[raAi]);
  AssertTrue('counts at once', RowAnswer(akAi, pwWriteFiles) = paDeny);
end;

procedure TTestPermissionsPage.WarnsOfPowerful;
begin
  AssertEquals('', FPage.lbWarning.Caption);
  FPage.lvRules.ItemIndex := Ord(pwDlls);
  FPage.cbRowAi.ItemIndex := Ord(paAllow);
  FPage.cbRowSelect(FPage.cbRowAi);
  AssertTrue(FPage.lbWarning.Caption <> '');
end;

procedure TTestPermissionsPage.TellsOfSafeFolders;

  procedure Answer(AAnswer: TPermitAnswer);
  begin
    FPage.lvRules.ItemIndex := Ord(pwReadFiles);
    FPage.cbRowAi.ItemIndex := Ord(AAnswer);
    FPage.cbRowSelect(FPage.cbRowAi);
  end;

begin
  AssertEquals('asks', '', FPage.lbSafeFolders.Caption);
  Answer(paDeny);
  AssertTrue('denied', FPage.lbSafeFolders.Caption <> '');
  AssertEquals('no other warning', '', FPage.lbWarning.Caption);
  Answer(paAllow);
  AssertEquals('allowed', '', FPage.lbSafeFolders.Caption);
  Answer(paDeny);
  // the two folders, servers and scripts do not matter
  FPage.lvExceptions.ItemIndex := 0;
  FPage.btnRemoveClick(nil);
  AssertTrue('one left', FPage.lbSafeFolders.Caption <> '');
  FPage.lvExceptions.ItemIndex := 0;
  FPage.btnRemoveClick(nil);
  AssertEquals('none left', '', FPage.lbSafeFolders.Caption);
end;

procedure TTestPermissionsPage.ExceptionsAreKept;
begin
  AssertEquals(4, FPage.lvExceptions.Items.Count);
  AssertFalse(FPage.btnRemove.Enabled);
  FPage.lvExceptions.ItemIndex := 0;
  FPage.btnRemoveClick(nil);
  FPage.Apply;
  AssertEquals('c:\b\' + LineEnding, FOptions.Permits.Folders);
  AssertEquals('nas' + LineEnding, FOptions.Permits.Servers);
  AssertEquals('c:\x\y.ths' + LineEnding, FOptions.Permits.Scripts);
end;

procedure TTestPermissionsPage.UnchangedIsTheSame;
begin
  FPage.Apply;
  AssertEquals('programs=ask', FOptions.Permits.Rules[raOwn]);
  AssertEquals('', FOptions.Permits.Rules[raAi]);
end;

procedure TTestPermissionsPage.AiChangesNothing;
var
  Why: string;
  Denied: Boolean;
begin
  AssertTrue(Pos('permissions', SettingsPageNames) > 0);
  Denied := False;
  PushActor(akAi);
  try
    AssertEquals(0, Pos('permissions', SettingsPageNames));
    AssertFalse(FPage.Check(Why));
    try
      FPage.Apply;
    except
      on EPermitDenied do
        Denied := True;
    end;
  finally
    PopActor;
  end;
  AssertTrue(Denied);
  AssertEquals('programs=ask', FOptions.Permits.Rules[raOwn]);
end;

{ TTestFilesPage }

procedure TTestFilesPage.BackupExtension;
const
  GOOD: array[0..3] of string = ('.old', 'old', '.a b', '.old.');
  BAD: array[0..5] of string = ('.', '..', ' ', '. .', '.a\b', '.a:b');
var
  F: TForm;
  P: TFileSettings;
  O: TGlobalOptions;
  s, Why: string;
begin
  O := Default(TGlobalOptions);
  O.CreateBackups := True;
  O.BackupFileExt := '.bak';
  F := TForm.CreateNew(nil);
  TGlobalPage.Options := @O;
  try
    P := TFileSettings.Create(F);
    P.Parent := F;
    P.Fill;
    for s in BAD do
    begin
      P.edBackupExt.Text := s;
      AssertFalse('"' + s + '"', P.Check(Why));
      AssertTrue('says why', Why <> '');
    end;
    // without backups it does not matter, but it is not taken
    P.cbCreateBackups.Checked := False;
    AssertTrue('off', P.Check(Why));
    P.Apply;
    AssertEquals('.bak', O.BackupFileExt);
    P.cbCreateBackups.Checked := True;
    P.edBackupExt.Text := '';
    AssertTrue('empty', P.Check(Why));
    P.Apply;
    AssertEquals('empty keeps the old one', '.bak', O.BackupFileExt);
    for s in GOOD do
    begin
      P.edBackupExt.Text := s;
      AssertTrue('"' + s + '"', P.Check(Why));
      P.Apply;
      AssertEquals(s, O.BackupFileExt);
    end;
  finally
    TGlobalPage.Options := nil;
    F.Free;
  end;
end;

{ TTestScriptsPage }

procedure TTestScriptsPage.SetUp;
begin
  UseSettings(GetTempDir + 'th_events_page.json', FScope);
  FForm := TForm.CreateNew(nil);
  FOptions := Default(TGlobalOptions);
  TGlobalPage.Options := @FOptions;
  FEvents := TScriptEvents.Create;
  FEvents.Start;
  WriteScript('th_event1.ths', 'option title, "First"'#13#10'option event, "open, theme"'#13#10);
  WriteScript('th_event2.ths', 'option event, "selection"'#13#10);
  WriteScript('th_event3.ths', 'option event, "close"'#13#10);
  WriteScript('th_event4.ths', 'option window, "W"'#13#10);
  WriteScript('th_event5.ths', 'option event, "end, start"'#13#10);
  WriteScript('th_event2.ths:Zone.Identifier', '[ZoneTransfer]'#13#10'ZoneId=3'#13#10);
  FPage := TScriptSettings.Create(FForm);
  FPage.Parent := FForm;
end;

procedure TTestScriptsPage.TearDown;
begin
  SysUtils.DeleteFile(ScriptsFolder + 'th_event1.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event2.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event3.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event4.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event5.ths');
  FEvents.Stop;
  FreeAndNil(FEvents);
  FreeAndNil(FForm);
  TGlobalPage.Options := nil;
  EndSettings(FScope);
end;

function TTestScriptsPage.Row(const FileName: string): TListItem;
begin
  for Result in FPage.lvEvents.Items do
    if Result.SubItems[0] = FileName then
      Exit;
  Fail(FileName);
end;

procedure TTestScriptsPage.NoScripts;
begin
  SysUtils.DeleteFile(ScriptsFolder + 'th_event1.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event2.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event3.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event4.ths');
  SysUtils.DeleteFile(ScriptsFolder + 'th_event5.ths');
  FPage.Fill;
  AssertEquals(0, FPage.lvEvents.Items.Count);
  AssertFalse(FPage.lvEvents.Enabled);
  AssertTrue(Pos('OPTION EVENT', FPage.lbEventsNote.Caption) > 0);
end;

procedure TTestScriptsPage.SwitchOn;
begin
  FPage.Fill;
  AssertEquals('First', Row('th_event1.ths').Caption);
  AssertEquals('a window is opened, the theme changes', Row('th_event1.ths').SubItems[1]);
  AssertFalse(Row('th_event1.ths').Checked);
  AssertTrue(Pos('internet', Row('th_event2.ths').SubItems[1]) > 0);
  AssertEquals('its own window is shown', Row('th_event4.ths').SubItems[1]);
  AssertEquals('Tiny Hexer starts, Tiny Hexer ends', Row('th_event5.ths').SubItems[1]);
  AssertEquals('th_event3', Row('th_event3.ths').Caption);
  AssertTrue(Row('th_event3.ths').SubItems[1], Pos('close', Row('th_event3.ths').SubItems[1]) > 0);
  Row('th_event2.ths').Checked := True;
  FPage.lvEventsItemChecked(FPage.lvEvents, Row('th_event2.ths'));
  AssertFalse('has a problem', Row('th_event2.ths').Checked);
  Row('th_event1.ths').Checked := True;
  FPage.Applied;
  AssertEquals('th_event1.ths', FEvents.Files.Names);
  FPage.Fill;
  AssertTrue(Row('th_event1.ths').Checked);
  FEvents.LoadSettings;
  AssertEquals('kept', 'th_event1.ths', FEvents.Files.Names);
end;

procedure TTestScriptsPage.AiChangesNothing;
begin
  FPage.Fill;
  Row('th_event1.ths').Checked := True;
  PushActor(akAi);
  try
    FPage.Applied;
  finally
    PopActor;
  end;
  AssertEquals('', FEvents.Files.Names);
end;

initialization
  RegisterTest(TTestPermissionsPage);
  RegisterTest(TTestAiToolsPage);
  RegisterTest(TTestScriptsPage);
  RegisterTest(TTestToolbarPage);
  RegisterTest(TTestFilesPage);
  RegisterSettingsPage(TFakeB);
  RegisterSettingsPage(TFakeA);
  RegisterSettingsPage(TFakeLast);
  RegisterTest(TTestSettingsPages);

end.
