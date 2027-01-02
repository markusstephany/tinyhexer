(*
  Tiny Hexer - unit tests: small units of the interface
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcSmallUnits;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, StdCtrls, Menus, ExtCtrls, Graphics, ActnList, LCLType,
  fpcunit, testregistry, THThemeCore, THGdi, THMenuPainter, uLclModalCursor, uCmdEffect,
  uCmdCatalog, uCmdActions, fdlgWriteProcess, fdlgEditTool, uToolsMenu,
  fdlgLog, uLog, uPersistence, uSettings, uUtils, uElevation, THPanels;

type
  { who draws a menu, and its background (THMenuPainter) }
  TTestMenuPainter = class(TTestCase)
  private
    FSavedDark: Boolean;
    FForm: TForm;
    FPopup: TPopupMenu;
    FSub: TMenuItem;
    procedure OwnDraw(Sender: TObject; ACanvas: TCanvas; ARect: TRect; AState: TOwnerDrawState);
    function Back(AMenu: HMENU): HBRUSH;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure DarkAndBack;
    procedure Backgrounds;
    procedure ForeignDrawingStays;
    procedure AllMenusOfAForm;
  end;

  { the cursor while a dialog is open (uLclModalCursor) }
  TTestModalCursor = class(TTestCase)
  private
    FSeen: TCursor;
    procedure Shown(Sender: TObject);
  protected
    procedure TearDown; override;
  published
    procedure NormalInADialog;
  end;

  { actions nobody described (uCmdActions) }
  TTestMissingActions = class(TTestCase)
  private
    FSaved: TCmdCatalog;
    FOwner: TComponent;
    FList: TActionList;
    procedure AddAction(const AName: string);
    procedure Describe(const AName: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AllDescribed;
    procedure NamesTheMissing;
    procedure NamesTheWindow;
  end;

  { write the memory of a process (fdlgWriteProcess) }
  TTestWriteProcess = class(TTestCase)
  private
    FDialog: TdlgWriteProcess;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AddressBothWays;
    procedure RefusesNoNumber;
    procedure OnlyTheSelection;
  end;

  { an entry of the tools menu (fdlgEditTool) }
  TTestEditTool = class(TTestCase)
  private
    FTimer: TTimer;
    FTool: TTool;
    FProgram, FCaption: string;
    FResult: TModalResult;
    FOkEnabled: Boolean;
    procedure Tick(Sender: TObject);
    function Edit(const AProgram, ACaption: string; AResult: TModalResult): Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FillsNameAndFolder;
    procedure KeepsWhatWasTyped;
    procedure FindsInTheSearchPath;
    procedure UnknownProgramStays;
    procedure CancelChangesNothing;
    procedure NeedsAProgram;
  end;

  { the log window (fdlgLog) }
  TTestLogDialog = class(TTestCase)
  private
    FFile: string;
    FOldSettings: TSettingsFile;
    FOldNoSettings: Boolean;
    FSaved: TLogMemoryAppender;
    FDialog: TdlgLog;
    FTimer: TTimer;
    FMessages: Integer;
    procedure CloseMessage(Sender: TObject);
    procedure Apply(const ALevels: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure NothingToShow;
    procedure FilterByLevel;
    procedure FilterByCategory;
    procedure AppliesAndSaves;
    procedure NamesBadLevels;
  end;

  { the hint above a dialog without administrator rights (uElevation) }
  TTestElevationHint = class(TTestCase)
  private
    FForm: TForm;
    FEdit: TEdit;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AddsItsHeight;
    procedure ContentKeepsItsPlace;
    procedure OnlyOnce;
  end;

implementation

{ TTestMenuPainter }

procedure TTestMenuPainter.SetUp;
var
  Item: TMenuItem;
begin
  FSavedDark := THThemeDark;
  FForm := TForm.CreateNew(nil);
  FPopup := TPopupMenu.Create(FForm);
  FSub := TMenuItem.Create(FForm);
  FSub.Caption := 'sub';
  FPopup.Items.Add(FSub);
  Item := TMenuItem.Create(FForm);
  Item.Caption := 'item';
  FSub.Add(Item);
end;

procedure TTestMenuPainter.TearDown;
begin
  THThemeDark := FSavedDark;
  FreeAndNil(FForm);
end;

procedure TTestMenuPainter.OwnDraw(Sender: TObject; ACanvas: TCanvas; ARect: TRect;
  AState: TOwnerDrawState);
begin
end;

function TTestMenuPainter.Back(AMenu: HMENU): HBRUSH;
var
  MI: TMenuInfo;
begin
  FillChar(MI, SizeOf(MI), 0);
  MI.cbSize := SizeOf(MI);
  MI.fMask := MIM_BACKGROUND;
  AssertTrue('GetMenuInfo', GetMenuInfo(AMenu, @MI));
  Result := MI.hbrBack;
end;

procedure TTestMenuPainter.DarkAndBack;
begin
  THThemeDark := False;
  ThemeMenu(FPopup);
  AssertFalse('light: drawn by the lcl', Assigned(FPopup.OnDrawItem));
  THThemeDark := True;
  ThemeMenu(FPopup);
  AssertTrue('dark: drawn by the theme', Assigned(FPopup.OnDrawItem));
  THThemeDark := False;
  ThemeMenu(FPopup);
  AssertFalse('light again', Assigned(FPopup.OnDrawItem));
end;

procedure TTestMenuPainter.Backgrounds;
var
  Want: HBRUSH;
begin
  THThemeDark := True;
  // creates the handles
  AssertTrue('handle', FPopup.Handle <> 0);
  AssertTrue('handle of the submenu', FSub.Handle <> 0);
  ThemeMenu(FPopup);
  Want := CachedBrush(ColorToRGB(THTheme.Surface));
  AssertTrue('brush', Want <> 0);
  AssertTrue('menu', Back(FPopup.Handle) = Want);
  AssertTrue('submenu', Back(FSub.Handle) = Want);
  THThemeDark := False;
  ThemeMenu(FPopup);
  AssertTrue('menu, light', Back(FPopup.Handle) = 0);
  AssertTrue('submenu, light', Back(FSub.Handle) = 0);
end;

procedure TTestMenuPainter.ForeignDrawingStays;
var
  Mine: TMenuDrawItemEvent;
begin
  Mine := OwnDraw;
  THThemeDark := False;
  FPopup.OnDrawItem := Mine;
  ThemeMenu(FPopup);
  AssertTrue(TMethod(FPopup.OnDrawItem).Code = TMethod(Mine).Code);
end;

procedure TTestMenuPainter.AllMenusOfAForm;
var
  Second: TPopupMenu;
begin
  Second := TPopupMenu.Create(FForm);
  THThemeDark := True;
  ThemeMenus(FForm);
  AssertTrue('first', Assigned(FPopup.OnDrawItem));
  AssertTrue('second', Assigned(Second.OnDrawItem));
end;

{ TTestModalCursor }

procedure TTestModalCursor.TearDown;
begin
  Screen.Cursor := crDefault;
end;

procedure TTestModalCursor.Shown(Sender: TObject);
begin
  FSeen := Screen.Cursor;
  TForm(Sender).ModalResult := mrCancel;
end;

procedure TTestModalCursor.NormalInADialog;
var
  F: TForm;
begin
  Screen.Cursor := crHourGlass;
  FSeen := crHourGlass;
  F := TForm.CreateNew(nil);
  try
    F.SetBounds(0, 0, 120, 60);
    F.OnShow := Shown;
    F.ShowModal;
  finally
    F.Free;
  end;
  AssertEquals('in the dialog', crDefault, FSeen);
  AssertEquals('afterwards', crHourGlass, Screen.Cursor);
end;

{ TTestMissingActions }

procedure TTestMissingActions.SetUp;
begin
  FSaved := CmdCatalog;
  CmdCatalog := TCmdCatalog.Create;
  FOwner := TComponent.Create(nil);
  FList := TActionList.Create(FOwner);
end;

procedure TTestMissingActions.TearDown;
begin
  FreeAndNil(FOwner);
  CmdCatalog.Free;
  CmdCatalog := FSaved;
end;

procedure TTestMissingActions.AddAction(const AName: string);
var
  A: TAction;
begin
  A := TAction.Create(FOwner);
  A.Name := AName;
  A.ActionList := FList;
end;

procedure TTestMissingActions.Describe(const AName: string);
var
  Info: TCmdInfo;
begin
  Info.Space := csMenu;
  Info.Name := AName;
  Info.Category := ccFile;
  Info.Description := 'Does something.';
  Info.Always := [ceEditorRead];
  Info.Possible := [];
  Info.Rules := nil;
  CmdCatalog.Add(Info);
end;

procedure TTestMissingActions.AllDescribed;
begin
  AssertEquals('empty list', '', CmdMissingActions(FList, ''));
  AddAction('acFileOpen');
  Describe('FileOpen');
  AssertEquals('', CmdMissingActions(FList, ''));
end;

procedure TTestMissingActions.NamesTheMissing;
begin
  AddAction('acFileOpen');
  AddAction('acFileClose');
  // no command: the name does not begin with ac
  AddAction('Helper');
  AddAction('acFileSave');
  Describe('FileClose');
  AssertEquals('FileOpen FileSave', CmdMissingActions(FList, ''));
end;

procedure TTestMissingActions.NamesTheWindow;
begin
  AddAction('acAdd');
  AddAction('acDelete');
  Describe('PosList.Add');
  // the same name without the window is another command
  Describe('Delete');
  AssertEquals('PosList.Delete', CmdMissingActions(FList, 'PosList'));
end;

{ TTestWriteProcess }

procedure TTestWriteProcess.SetUp;
begin
  FDialog := TdlgWriteProcess.Create(nil);
end;

procedure TTestWriteProcess.TearDown;
begin
  FreeAndNil(FDialog);
end;

procedure TTestWriteProcess.AddressBothWays;
begin
  // beyond 32 bits
  FDialog.BaseAddress := PtrUInt($7FF612345678);
  AssertTrue(FDialog.BaseAddress = PtrUInt($7FF612345678));
  FDialog.edCBase.Text := '0x1000';
  AssertTrue('typed', FDialog.BaseAddress = $1000);
end;

procedure TTestWriteProcess.RefusesNoNumber;
begin
  FDialog.edCBase.Text := '0x1000';
  AssertTrue('number', FDialog.btnOK.Enabled);
  FDialog.edCBase.Text := '';
  AssertFalse('empty', FDialog.btnOK.Enabled);
  FDialog.edCBase.Text := '0x2000';
  AssertTrue('number again', FDialog.btnOK.Enabled);
end;

procedure TTestWriteProcess.OnlyTheSelection;
begin
  FDialog.AllowSelectedOnly := True;
  FDialog.cbSelectedOnly.Checked := True;
  AssertTrue('checked', FDialog.SelectedOnly);
  FDialog.cbSelectedOnly.Checked := False;
  AssertFalse('not checked', FDialog.SelectedOnly);
  FDialog.AllowSelectedOnly := False;
  AssertFalse('without a selection', FDialog.SelectedOnly);
end;

{ TTestEditTool }

procedure TTestEditTool.SetUp;
begin
  FTool := Default(TTool);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := 20;
  FTimer.OnTimer := Tick;
end;

procedure TTestEditTool.TearDown;
begin
  FreeAndNil(FTimer);
end;

// fills the open dialog and ends it
procedure TTestEditTool.Tick(Sender: TObject);
var
  i: Integer;
  D: TdlgEditTool;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i] is TdlgEditTool then
    begin
      FTimer.Enabled := False;
      D := TdlgEditTool(Screen.CustomForms[i]);
      D.edProgram.Text := FProgram;
      D.edCaption.Text := FCaption;
      FOkEnabled := D.btnOK.Enabled;
      D.ModalResult := FResult;
      Exit;
    end;
end;

function TTestEditTool.Edit(const AProgram, ACaption: string; AResult: TModalResult): Boolean;
begin
  FProgram := AProgram;
  FCaption := ACaption;
  FResult := AResult;
  FTimer.Enabled := True;
  Result := EditTool(nil, FTool);
end;

procedure TTestEditTool.FillsNameAndFolder;
begin
  AssertTrue(Edit(ParamStr(0), '', mrOK));
  AssertEquals('caption', ChangeFileExt(ExtractFileName(ParamStr(0)), ''), FTool.Caption);
  AssertEquals('folder', ExtractFilePath(ExpandFileName(ParamStr(0))), FTool.Folder);
end;

procedure TTestEditTool.KeepsWhatWasTyped;
begin
  FTool.Folder := 'C:\somewhere';
  FTool.Params := '$(FILE)';
  AssertTrue(Edit(ParamStr(0), 'My tool', mrOK));
  AssertEquals('caption', 'My tool', FTool.Caption);
  AssertEquals('folder', 'C:\somewhere', FTool.Folder);
  AssertEquals('arguments', '$(FILE)', FTool.Params);
end;

procedure TTestEditTool.FindsInTheSearchPath;
begin
  AssertTrue(Edit('notepad.exe', '', mrOK));
  AssertTrue('with its folder: ' + FTool.FileName, FileExists(FTool.FileName) and
    (ExtractFilePath(FTool.FileName) <> ''));
  AssertTrue('name', SameText(ExtractFileName(FTool.FileName), 'notepad.exe'));
end;

procedure TTestEditTool.UnknownProgramStays;
begin
  AssertTrue(Edit('no such program.exe', '', mrOK));
  AssertEquals('no such program.exe', FTool.FileName);
  AssertEquals('no such program', FTool.Caption);
end;

procedure TTestEditTool.CancelChangesNothing;
begin
  FTool.Caption := 'old';
  FTool.FileName := 'old.exe';
  AssertFalse(Edit('new.exe', 'new', mrCancel));
  AssertEquals('old', FTool.Caption);
  AssertEquals('old.exe', FTool.FileName);
end;

procedure TTestEditTool.NeedsAProgram;
begin
  Edit('', 'name only', mrCancel);
  AssertFalse('without', FOkEnabled);
  Edit('new.exe', 'name', mrCancel);
  AssertTrue('with', FOkEnabled);
end;

{ TTestLogDialog }

procedure TTestLogDialog.SetUp;
begin
  FSaved := LogRecent;
  LogRecent := TLogMemoryAppender.Create(100);
  LogAddAppender(LogRecent);
  LogResetLevels;
  LogSetLevel('', llTrace);
  // settings of its own
  FFile := GetTempFileName(GetTempDir(False), 'thl');
  SysUtils.DeleteFile(FFile);
  FOldSettings := SettingsFile;
  FOldNoSettings := DEF_FORCENOSETTINGS;
  SettingsFile := TSettingsFile.Create(FFile);
  DEF_FORCENOSETTINGS := False;
  FDialog := TdlgLog.Create(nil);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := 20;
  FTimer.OnTimer := CloseMessage;
  FMessages := 0;
end;

procedure TTestLogDialog.TearDown;
var
  Own: TLogMemoryAppender;
begin
  FreeAndNil(FTimer);
  FreeAndNil(FDialog);
  Own := LogRecent;
  LogRecent := FSaved;
  LogRemoveAppender(Own);
  Own.Free;
  LogResetLevels;
  SettingsFile.Free;
  SettingsFile := FOldSettings;
  DEF_FORCENOSETTINGS := FOldNoSettings;
  SysUtils.DeleteFile(FFile);
end;

procedure TTestLogDialog.CloseMessage(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
    if (fsModal in Screen.CustomForms[i].FormState) and (Screen.CustomForms[i] <> FDialog) then
    begin
      FTimer.Enabled := False;
      Inc(FMessages);
      Screen.CustomForms[i].ModalResult := mrOK;
      Exit;
    end;
end;

procedure TTestLogDialog.Apply(const ALevels: string);
begin
  FDialog.edLevels.Text := ALevels;
  FTimer.Enabled := True;
  FDialog.btnApplyClick(nil);
  FTimer.Enabled := False;
end;

procedure TTestLogDialog.NothingToShow;
begin
  LogRecent.Clear;
  FDialog.FormShow(nil);
  AssertEquals('No entries.', Trim(FDialog.memLog.Text));
  AssertFalse('nothing to copy', FDialog.btnCopy.Enabled);
end;

procedure TTestLogDialog.FilterByLevel;
begin
  Log(llInfo, 'Probe', 'quiet one');
  Log(llError, 'Probe', 'loud one');
  FDialog.FormShow(nil);
  AssertTrue('all: info', Pos('quiet one', FDialog.memLog.Text) > 0);
  AssertTrue('all: error', Pos('loud one', FDialog.memLog.Text) > 0);
  AssertTrue('copy', FDialog.btnCopy.Enabled);
  FDialog.cbLevel.ItemIndex := Ord(llError);
  FDialog.cbLevelChange(nil);
  AssertEquals('error: info', 0, Pos('quiet one', FDialog.memLog.Text));
  AssertTrue('error: error', Pos('loud one', FDialog.memLog.Text) > 0);
end;

procedure TTestLogDialog.FilterByCategory;
begin
  Log(llInfo, 'Probe', 'own');
  Log(llInfo, 'Probe.Sub', 'below');
  Log(llInfo, 'Probes', 'other');
  FDialog.FormShow(nil);
  FDialog.edCategory.Text := ' probe ';
  FDialog.btnRefreshClick(nil);
  AssertTrue('own', Pos(') own', FDialog.memLog.Text) > 0);
  AssertTrue('sub category', Pos(') below', FDialog.memLog.Text) > 0);
  AssertEquals('other', 0, Pos(') other', FDialog.memLog.Text));
end;

procedure TTestLogDialog.AppliesAndSaves;
begin
  FDialog.FormShow(nil);
  FDialog.cbLogFile.Checked := False;
  Apply(' *=WARN; Probe=DEBUG ');
  AssertEquals('no message', 0, FMessages);
  AssertTrue('root', LogLevelOf('Other') = llWarn);
  AssertTrue('category', LogLevelOf('Probe') = llDebug);
  AssertEquals('saved', '*=WARN; Probe=DEBUG', LoadConfigString(nil, 'LogLevels', ''));
  AssertEquals('file off', 0, LoadConfigInt(nil, 'LogFile', 1));
  FDialog.FormShow(nil);
  AssertFalse('shown again', FDialog.cbLogFile.Checked);
  // what is not named any more falls back
  Apply('*=WARN');
  AssertTrue('category again', LogLevelOf('Probe') = llWarn);
end;

procedure TTestLogDialog.NamesBadLevels;
begin
  FDialog.FormShow(nil);
  Apply('Probe=LOUD; Probe2=ERROR');
  AssertEquals('message', 1, FMessages);
  AssertTrue('the good part applies', LogLevelOf('Probe2') = llError);
end;

{ TTestElevationHint }

procedure TTestElevationHint.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.ClientWidth := 400;
  FForm.ClientHeight := 200;
  FEdit := TEdit.Create(FForm);
  FEdit.Parent := FForm;
  FEdit.SetBounds(10, 20, 380, 24);
  FEdit.Anchors := [akLeft, akTop, akRight];
end;

procedure TTestElevationHint.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TTestElevationHint.AddsItsHeight;
var
  Bar: TTHInfoBar;
begin
  FForm.Constraints.MinHeight := 100;
  AddElevationHint(FForm, 'Needs more rights');
  Bar := FForm.FindComponent('pnElevationHint') as TTHInfoBar;
  AssertEquals('text', 'Needs more rights', Bar.Caption);
  AssertTrue('height', Bar.Height > 0);
  AssertEquals('form', 200 + Bar.Height, FForm.ClientHeight);
  AssertEquals('smallest form', 100 + Bar.Height, FForm.Constraints.MinHeight);
  AssertTrue('button in it', (FForm.FindComponent('btnStartAsAdmin') as TControl).Parent = Bar);
end;

procedure TTestElevationHint.ContentKeepsItsPlace;
var
  Content: TPanel;
begin
  AddElevationHint(FForm, 'Needs more rights');
  Content := FForm.FindComponent('pnElevationContent') as TPanel;
  AssertTrue('moved', FEdit.Parent = Content);
  AssertEquals('top', 20, FEdit.Top);
  AssertEquals('width', 380, FEdit.Width);
  FForm.Left := -5000;
  FForm.Show;
  FForm.ClientWidth := 500;
  AssertEquals('anchors', 480, FEdit.Width);
end;

procedure TTestElevationHint.OnlyOnce;
var
  H: Integer;
begin
  AddElevationHint(FForm, 'Needs more rights');
  H := FForm.ClientHeight;
  AddElevationHint(FForm, 'Needs more rights');
  AssertEquals(H, FForm.ClientHeight);
end;

initialization
  RegisterTest(TTestLogDialog);
  RegisterTest(TTestElevationHint);
  RegisterTest(TTestWriteProcess);
  RegisterTest(TTestEditTool);
  RegisterTest(TTestMenuPainter);
  RegisterTest(TTestModalCursor);
  RegisterTest(TTestMissingActions);
end.
