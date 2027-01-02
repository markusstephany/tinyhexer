(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ the menu commands of the modules, with a main window that only notes what it
  is told, and the mathematical functions }
unit tcModuleMenus;

{$mode delphi}

interface

uses
  Classes, SysUtils, Forms, fpcunit, testregistry, uModules, uMacro, uScript, uPlugins,
  uHighlights,
  THHexEditorEx, THLists, tcSettings, uSettingsPages, uScriptWindow, uScriptControls, fraHighlights, fdlgStrings, fdlgFindADS;

type
  // a main window for the modules of a test (AddModules)
  TModuleHostTest = class(TTestCase, IModuleHost)
  private
    FList: TModules;
    FCmds: array of TModuleCommand;
    FWindows: array of TToolWindow;
    FFront: Integer;
    FForm: TForm;
    FArgs, FNames, FOpened: TStringList;
    FFile, FMenu, FAnswer: string;
    FClosed: Integer;
    FCancelAt: Integer; // the user presses Esc at this percentage, 0: never
    FHighlighter: THighlightProc;
    FCurrent: TTHHexEditorEx;
    FAsked, FRan, FParams, FUsed: string;
    FItems: array of TModuleItem;
    FScripts: array of TModuleItem;
    FReport: string; // the statistics for the script
    FOwnEntries: string; // of scripts, in the other menus
    FList2, FShown: string;
    // what the user does in the settings dialog: True for OK
    FInSettings: function(Dialog: TForm): Boolean of object;
    FHighlights: THighlightSettings;
    FPage: string; // shown first, and its help
    // the entries of the last list: caption,key,command,m (no macro)
    function Entries: string;
    procedure Run(const Name: string; const Args: array of string);
    function AddEditor(const FileName: string): TTHHexEditorEx;
    function Saved: string;
    // the window made for a test; the text of a line of the status window
    function Win(Index: Integer): TForm;
    function InfoLine(const Kind: string): string;
    procedure Moved;
    // the dialog of the status window: saves the list, empties and loads it
    procedure InDialog(Data: PtrInt);
    // the page of the highlighted values: loads FFile, saves it as FFile + 2
    function LoadsHighlights(Dialog: TForm): Boolean;
    function CancelsHighlights(Dialog: TForm): Boolean;
    function ClearsHighlights(Dialog: TForm): Boolean;
    function OnlyOk(Dialog: TForm): Boolean;
    function PicksAnyInChars(Dialog: TForm): Boolean;
    function PicksSequenceInHex(Dialog: TForm): Boolean;
    function PreviewHasEditorColors(Dialog: TForm): Boolean;
    function Drawn(const Data: string; HexPane: Boolean): string;
  protected
    procedure AddModules; virtual; abstract;
    procedure SetUp; override;
    procedure TearDown; override;
    procedure CheckDescribed;
  public
    // IModuleHost
    procedure AddCommand(const Cmd: TModuleCommand);
    procedure AddLine(const Beside: string; Place: TMenuPlace);
    procedure AddMenu(const Name, Caption, Beside: string; Place: TMenuPlace);
    procedure ShowItem(const Name: string; Value: Boolean);
    procedure SetItems(const List, Beside: string; Place: TMenuPlace;
      const Items: array of TModuleItem);
    procedure AddWindow(const Cmd: TModuleCommand; const Window: TToolWindow);
    function NextArg(var S: string): Boolean;
    function NextFlag(const Default: Boolean): Boolean;
    function CurrentEditor: TTHHexEditorEx;
    function EditorCount: Integer;
    function EditorAt(Index: Integer): TTHHexEditorEx;
    function EditorName(Index: Integer): string;
    procedure ActivateEditor(Index: Integer);
    function ShowEditor(Editor: TObject): Boolean;
    function NewEditor: TTHHexEditorEx;
    procedure CloseEditor(Editor: TTHHexEditorEx);
    procedure AddPositions(Editor: TTHHexEditorEx;
      const Offsets, Lengths: array of Int64);
    procedure OpenFiles(Files: TStrings);
    procedure OpenFile(const FileName: string);
    function SaveCurrent: Boolean;
    procedure SaveCurrentAs(const FileName: string);
    procedure RenameCurrent(const FileName: string);
    procedure ChooseEditors(const Title, Prompt: string; Names: TStrings);
    function AskOpenName(const Title, Filter: string; out Name: string;
      const Start: string = ''): Boolean;
    function AskSaveName(const Title, Filter, Ext: string; out Name: string): Boolean;
    procedure RunScript(const FileName, Params: string);
    procedure SetHighlighter(Owner: TObject; const Proc: THighlightProc);
    procedure ShowProgress(Sender: TObject; Progress: Byte; var Cancel: Boolean);
    procedure ShowEditorSettings(const Page: string);
  end;

  TTestModuleMenus = class(TModuleHostTest)
  protected
    procedure AddModules; override;
  published
    procedure HighlightsKept;
    procedure HighlightWithHalfByte;
    procedure MenuOrder;
    procedure CommandsDescribed;
    procedure OpenGroupWithName;
    procedure OpenGroupCancelled;
    procedure OpenGroupMissing;
    procedure SaveGroupAll;
    procedure SaveGroupChosen;
    procedure SaveGroupNothingChosen;
    procedure SaveGroupFailsKeepsFile;
    procedure SaveGroupAsksForAi;
    procedure MissingNeighbourIsLogged;
    procedure ExportViewScripts;
    procedure ExportWithScript;
    procedure ExportAsksForName;
    procedure ExportUnknown;
    procedure ExportNothingOpen;
    procedure WindowsKeepTheirPlace;
    procedure FinderActivates;
    procedure StatusOfTheSelection;
    procedure ManageStatusInfos;
    procedure ColumnsShareTheWidth;
    procedure HighlightsFromFile;
    procedure HighlightsNotDefined;
    procedure HighlightsUnchanged;
    procedure HighlightChoices;
    procedure HighlightPreview;
  end;

  // the menus that change while the program runs
  TTestChangingMenus = class(TModuleHostTest)
  private
    FScope: TConfigScope;
    procedure Execute(Index: Integer);
    procedure Load;
  protected
    procedure AddModules; override;
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure MenuOrder;
    procedure CommandsDescribed;
    procedure ToolsAsEntries;
    procedure ToolNumbers;
    procedure ToolParameters;
    procedure ToolParameterErrors;
    procedure RecentFilesInOrder;
    procedure RecentFilesAtMost16;
    procedure RecentFilesMerged;
    procedure RecentFilesOfTwo;
    procedure RecentFileOpened;
    procedure RecentFilesCleanup;
    procedure HiddenMenus;
    procedure ScriptOwnMenu;
    procedure ClearedLists;
    procedure CustomTableKept;
    procedure MenusInTheSettings;
    procedure ToolsInTheSettings;
    procedure ToolsWhileHidden;
    procedure TableInTheSettings;
    procedure ScriptAsksForAi;
  end;

  // import, statistics, properties, data streams
  TTestFileMenus = class(TModuleHostTest)
  private
    FFailed: string;
    // in the dialog of the file properties
    procedure ChangesAll(Data: PtrInt);
    procedure ClearsAttributes(Data: PtrInt);
  protected
    procedure AddModules; override;
  published
    procedure MenuOrder;
    procedure CommandsDescribed;
    procedure ImportWithScript;
    procedure ImportAsksForName;
    procedure ImportUnknown;
    procedure ImportNothingOpen;
    procedure StatisticsReport;
    procedure StatisticsTypes;
    procedure StatisticsLarge;
    procedure PropertiesApply;
  end;

  // scripts that run automatically on events
  TTestScriptEvents = class(TModuleHostTest)
  private
    FScope: TConfigScope;
    FTold, FLog: string;
    FDo: (doNothing, doMove, doWrite, doDll, doFile, doFail, doSwitchOff, doOpen);
    FScripts: TStringList;
    procedure Tell(Sender: TCustomPlugin; const Args: TPluginVars; var AVar: TPluginVar);
    // the messages for the user
    function Messages: Integer;
    procedure SetEvents(Plugin: TCustomPlugin);
    // a character for each of the first bytes: its background, upper case: bold
    function Colored(Editor: TTHHexEditorEx; Count: Integer): string;
    procedure AddScript(const Name, Text: string; Age: Integer = 0);
    // its window, as the user shows it in the menu
    function ShowWindow: TScriptWindow;
    // the scripts are switched on; then what has been told since
    procedure SwitchOn(const Names: string);
    function Told: string;
  protected
    procedure AddModules; override;
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EachEvent;
    procedure OnlySwitchedOn;
    procedure CursorOnceAtRest;
    procedure CursorMovedByScript;
    procedure OtherWindows;
    procedure WaitsWhileBusy;
    procedure NeverAsks;
    procedure NotForTheAi;
    procedure FailedStaysOff;
    procedure OneUndoStep;
    procedure ReadingKeepsRedo;
    procedure NotFromTheInternet;
    procedure NotInMacros;
    procedure FilesAreKept;
    procedure NewOneAtOnce;
    procedure DataChange;
    procedure Colors;
    procedure ColorsGo;
    procedure ColorsNotForOthers;
    procedure WindowFilledOnce;
    procedure WindowCallsScript;
    procedure WindowPlaceIsTheUsers;
    procedure WindowOfChangedScript;
    procedure WindowFails;
    procedure WindowOfEachScript;
    procedure WindowMenu;
    procedure ScriptsThatStay;
    procedure SwitchedOffByItself;
    procedure StartOfTheProgram;
    procedure StartOpensFiles;
    procedure EndAtOnce;
    procedure EndOfABrokenOne;
    procedure BackToTheFront;
  end;

  // the dialog that finds data streams, not modal
  TTestFindStreams = class(TModuleHostTest)
  private
    FDir: string;
    FDialog: TdlgFindADS;
    // the rows of the list without the folder, "file:stream=size "
    function Found: string;
  protected
    procedure AddModules; override;
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FindsStreams;
    procedure RowsHaveIcons;
    procedure OpensSelected;
    procedure SavesInOne;
    procedure FolderHasToExist;
  end;

  // the window "Strings"
  TTestStringsWindow = class(TModuleHostTest)
  private
    FMacro: string;
    function Shown: TdlgStrings;
    // calls the command with Args, as a script does
    procedure Call(const Args: array of string);
    // the rows of the list, as "position:length:text "
    function Rows: string;
    // the message of the exception
    function Failure(const Args: array of string): string;
  protected
    procedure AddModules; override;
  published
    procedure InTheMenu;
    procedure SearchByCommand;
    procedure SearchWithTheFields;
    procedure SelectsInTheEditor;
    procedure FilterAndSort;
    procedure GoesOn;
    procedure ListOfItsEditor;
    procedure WrongParameters;
    procedure RecordedInMacros;
    procedure SaveAndAddPositions;
    procedure LongTextWhole;
    procedure FilterWholeText;
    procedure NarrowWindow;
    procedure CancelKeepsFound;
    procedure KeysInTheFields;
    procedure MenuAndCopies;
    procedure OptionsAreKept;
  end;

  TTestColorLayers = class(TTestCase)
  published
    procedure SameAsPainting;
    procedure Names;
  end;

  TTestHighlights = class(TTestCase)
  private
    FItems: THighlights;
    FFile: string;
    procedure Add(const Pattern: string; Kind: THighlightPatternKind = hpkSequence;
      Pane: THighlightPane = hpBoth);
    // for each byte of Data the number of the item, - without
    function Found(const Data: string; HexPane: Boolean = True): string;
    procedure Refused(const Data: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Sequences;
    procedure AnyOfTheBytes;
    procedure Panes;
    procedure NotBehindTheEnd;
    procedure FileByteForByte;
    procedure DamagedFiles;
  end;

  TTestMathFuncs = class(TTestCase)
  private
    FScript: TScript;
    FList: TModules;
    function Eval(const Expr: string; const Before: string = ''): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure KindOfResult;
    procedure Mixed;
    procedure QWords;
    procedure TextRefused;
    procedure FloatErrors;
    procedure IbmNumbers;
    procedure RandomStart;
  end;

// the menu commands of all modules of the program, without CMD.
function ModuleCommandNames: TStringList;

type
  TTestMenuLines = class(TTestCase)
  published
    procedure OneLineBetweenItems;
  end;

implementation

uses
  Windows, fpjson, uSettings, uLog, THScriptFiles, uImports, uStatistics, uFileProps, fdlgFileProperties, uDataStreams,
  uCustomTable, uOptionalMenu, uToolsMenu, uRecentFiles, uScriptsMenu, fraMenuOptions,
  fraCustomTable, THPanels, ExtCtrls,
  uPersistence, uUtils, THHexEditor, THDataTypes, uStatReport,
  fdlgEditorFinder, fdlgStatusWindow, fdlgManageInfos, uInfoKinds, Graphics, StdCtrls, ComCtrls, Controls, uExports, uFileGroups, uMathFuncs, uPasteNew, uCmdCatalog, uCmdEffect, uPermit,
  uPermitGates, THClipGate, uExpression, uColorLayers, uScriptEvents, uScriptForms, uScriptFind, uPluginEditorFile, uRun, FileUtil, LCLType, Menus, uDataFile, THCharTables;

type
  TModLost = class(TModule)
    class function Name: string; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

class function TModLost.Name: string;
begin
  Result := 'lost';
end;

procedure TModLost.AddMenus(const Host: IModuleHost);
begin
  raise Exception.Create('no menu item');
end;

procedure WriteAll(const FileName, Data: string);
begin
  with TFileStream.Create(FileName, fmCreate) do
  try
    if Data <> '' then
      WriteBuffer(Data[1], Length(Data));
  finally
    Free;
  end;
end;

function ModuleCommandNames: TStringList;
var
  T: TModuleHostTest;
  Cmd: TModuleCommand;
begin
  Result := TStringList.Create;
  T := TTestModuleMenus.Create;
  try
    Modules.Start;
    Modules.AddMenus(T);
    for Cmd in T.FCmds do
      Result.Add(Cmd.Name);
    Modules.Stop;
  finally
    T.Free;
  end;
end;

{ TTestModuleMenus }

procedure TModuleHostTest.SetUp;
begin
  FFile := GetTempDir + 'th_group_test.thgroup';
  SysUtils.DeleteFile(FFile);
  FMenu := '';
  FAsked := '';
  FAnswer := '';
  FClosed := 0;
  FCancelAt := 0;
  FCmds := nil;
  FHighlighter := nil;
  FWindows := nil;
  FFront := -1;
  FCurrent := nil;
  FRan := '';
  FItems := nil;
  FShown := '';
  FArgs := TStringList.Create;
  FNames := TStringList.Create;
  FOpened := TStringList.Create;
  FForm := TForm.CreateNew(nil);
  FList := TModules.Create;
  AddModules;
  FList.Start;
  FList.AddMenus(Self);
end;

procedure TTestModuleMenus.AddModules;
begin
  FList.Add(TFileGroups);
  FList.Add(TPasteNew);
  FList.Add(TExports);
  FList.Add(TEditorFinder);
  FList.Add(TStatusWindow);
  FList.Add(TValueHighlights);
end;

procedure TModuleHostTest.TearDown;
var
  W: TToolWindow;
  F: TForm;
begin
  for W in FWindows do
    if W.IsForm() then
    begin
      W.GetForm(F);
      F.Free;
    end;
  FreeAndNil(FList);
  FreeAndNil(FForm);
  FreeAndNil(FOpened);
  FreeAndNil(FNames);
  FreeAndNil(FArgs);
  SysUtils.DeleteFile(FFile);
end;

procedure TModuleHostTest.Run(const Name: string; const Args: array of string);
var
  Cmd: TModuleCommand;
  Act: TAction;
  S: string;
begin
  FArgs.Clear;
  for S in Args do
    FArgs.Add(S);
  Act := TAction.Create(nil);
  try
    for Cmd in FCmds do
      if Cmd.Name = Name then
      begin
        Cmd.OnExecute(Act);
        Exit;
      end;
  finally
    Act.Free;
  end;
  Fail('no command ' + Name);
end;

function TModuleHostTest.AddEditor(const FileName: string): TTHHexEditorEx;
begin
  Result := TTHHexEditorEx.Create(FForm);
  Result.Parent := FForm;
  if FileName <> '' then
  begin
    WriteAll(FileName, 'data');
    Result.LoadFromFile(FileName);
    SysUtils.DeleteFile(FileName);
  end;
  FNames.AddObject(FileName, Result);
end;

function TModuleHostTest.Saved: string;
begin
  Result := '';
  if FileExists(FFile) then
    with TFileStream.Create(FFile, fmOpenRead) do
    try
      SetLength(Result, Size);
      if Result <> '' then
        ReadBuffer(Result[1], Size);
    finally
      Free;
    end;
end;

procedure TModuleHostTest.AddCommand(const Cmd: TModuleCommand);
begin
  SetLength(FCmds, Length(FCmds) + 1);
  FCmds[High(FCmds)] := Cmd;
  FMenu := FMenu + Format('%s:%d:%s ', [Cmd.Name, Ord(Cmd.Place), Cmd.Beside]);
end;

procedure TModuleHostTest.AddWindow(const Cmd: TModuleCommand;
  const Window: TToolWindow);
begin
  AddCommand(Cmd);
  SetLength(FWindows, Length(FWindows) + 1);
  FWindows[High(FWindows)] := Window;
end;

function TModuleHostTest.ShowEditor(Editor: TObject): Boolean;
begin
  Result := False;
end;

procedure TModuleHostTest.ActivateEditor(Index: Integer);
begin
  FFront := Index;
  FCurrent := EditorAt(Index);
end;

function TModuleHostTest.Win(Index: Integer): TForm;
begin
  AssertFalse('made without need', FWindows[Index].IsForm());
  FWindows[Index].GetForm(Result);
  Result.Position := poDesigned;
  Result.SetBounds(-3000, -3000, 300, 200);
  Result.Visible := True;
end;

procedure TModuleHostTest.Moved;
begin
  FList.Tell(meSelectionChanged, FCurrent);
end;

function TModuleHostTest.InfoLine(const Kind: string): string;
var
  F: TForm;
  It: TListItem;
begin
  FWindows[1].GetForm(F);
  Result := 'no line';
  for It in (F.FindComponent('lvData') as TTHListView).Items do
    if Pos(Kind, It.Caption) = 1 then
      Exit(It.SubItems[0]);
end;

procedure TModuleHostTest.AddMenu(const Name, Caption, Beside: string;
  Place: TMenuPlace);
begin
  FMenu := FMenu + Format('%s/:%d:%s ', [Name, Ord(Place), Beside]);
end;

procedure TModuleHostTest.ShowItem(const Name: string; Value: Boolean);
begin
  FShown := FShown + Name + '=' + IntToStr(Ord(Value)) + ' ';
end;

procedure TModuleHostTest.SetItems(const List, Beside: string;
  Place: TMenuPlace; const Items: array of TModuleItem);
var
  i: Integer;
begin
  // the scripts of the folder are on their own, most tests do not want them
  if List = 'scripts' then
  begin
    SetLength(FScripts, Length(Items));
    for i := 0 to High(Items) do
      FScripts[i] := Items[i];
    Exit;
  end;
  if Pos('scripts-', List) = 1 then
  begin
    FOwnEntries := FOwnEntries + Format('%s:%d:%s', [List, Ord(Place), Beside]) + ' ';
    for i := 0 to High(Items) do
      if (Items[i].Caption = '-') or (Pos('th_own', Items[i].Hint) > 0) then
        FOwnEntries := FOwnEntries + Format('%s,%d,%s,%d ', [Items[i].Caption,
          Ord(Items[i].Key <> ''), Items[i].Info.Name, Items[i].ShortCut]);
    Exit;
  end;
  FList2 := Format('%s:%d:%s', [List, Ord(Place), Beside]);
  SetLength(FItems, Length(Items));
  for i := 0 to High(Items) do
    FItems[i] := Items[i];
end;

function TModuleHostTest.Entries: string;
var
  It: TModuleItem;
begin
  Result := '';
  for It in FItems do
    Result := Result + Format('%s,%s,%s,%s ', [It.Caption, It.Key, It.Info.Name,
      Copy('m', 1, Ord(It.NoMacro))]);
end;

procedure TModuleHostTest.OpenFile(const FileName: string);
begin
  FOpened.Add(FileName);
end;

function TModuleHostTest.SaveCurrent: Boolean;
begin
  FAsked := FAsked + 'savecurrent ';
  Result := FCurrent <> nil;
end;

procedure TModuleHostTest.SaveCurrentAs(const FileName: string);
begin
  FAsked := FAsked + 'saveas ' + FileName + ' ';
end;

procedure TModuleHostTest.RenameCurrent(const FileName: string);
begin
  FCurrent._FileName := FileName;
end;

procedure TModuleHostTest.AddLine(const Beside: string; Place: TMenuPlace);
begin
  FMenu := FMenu + Format('-:%d:%s ', [Ord(Place), Beside]);
end;

function TModuleHostTest.NextArg(var S: string): Boolean;
begin
  Result := FArgs.Count > 0;
  if Result then
  begin
    S := FArgs[0];
    FArgs.Delete(0);
  end;
end;

function TModuleHostTest.NextFlag(const Default: Boolean): Boolean;
var
  S: string;
begin
  Result := Default;
  if NextArg(S) then
    Result := S = '1';
end;

function TModuleHostTest.CurrentEditor: TTHHexEditorEx;
begin
  Result := FCurrent;
end;

function TModuleHostTest.EditorCount: Integer;
begin
  Result := FNames.Count;
end;

function TModuleHostTest.EditorAt(Index: Integer): TTHHexEditorEx;
begin
  Result := FNames.Objects[Index] as TTHHexEditorEx;
end;

function TModuleHostTest.EditorName(Index: Integer): string;
begin
  Result := FNames[Index];
end;

function TModuleHostTest.NewEditor: TTHHexEditorEx;
begin
  Result := AddEditor('');
end;

procedure TModuleHostTest.CloseEditor(Editor: TTHHexEditorEx);
begin
  Inc(FClosed);
end;

procedure TModuleHostTest.AddPositions(Editor: TTHHexEditorEx;
  const Offsets, Lengths: array of Int64);
var
  i: Integer;
begin
  for i := 0 to High(Offsets) do
    FAsked := FAsked + Format('%d+%d ', [Offsets[i], Lengths[i]]);
end;

procedure TModuleHostTest.OpenFiles(Files: TStrings);
begin
  FOpened.Assign(Files);
end;

procedure TModuleHostTest.ChooseEditors(const Title, Prompt: string; Names: TStrings);
begin
  FAsked := FAsked + 'choose ' + Names.CommaText + ' ';
  Names.CommaText := FAnswer;
end;

function TModuleHostTest.AskOpenName(const Title, Filter: string;
  out Name: string; const Start: string): Boolean;
begin
  FAsked := FAsked + 'open ';
  Name := FFile;
  Result := FileExists(FFile);
end;

function TModuleHostTest.AskSaveName(const Title, Filter, Ext: string;
  out Name: string): Boolean;
begin
  FAsked := FAsked + 'save ' + Ext + ' ';
  Name := FFile;
  Result := True;
end;

procedure TModuleHostTest.RunScript(const FileName, Params: string);
begin
  FRan := FileName;
  FParams := Params;
  if ShownReport <> nil then
    FReport := ShownReport.Text;
end;

procedure TModuleHostTest.SetHighlighter(Owner: TObject; const Proc: THighlightProc);
begin
  FHighlighter := Proc;
end;

procedure TModuleHostTest.ShowProgress(Sender: TObject; Progress: Byte;
  var Cancel: Boolean);
begin
  Cancel := (FCancelAt > 0) and (Progress >= FCancelAt) and (Progress < 100);
end;

procedure TTestModuleMenus.MenuOrder;
begin
  AssertEquals('FileOpenGroup:1:FileReload FileSaveGroup:1:FileOpenGroup ' +
    '-:0:FileOpenGroup -:1:FileSaveGroup EditPasteToNew:1:EditPaste ' +
    'FileExport:1:FileSaveSelection FileExportView:0: ' +
    'EditFindEditor:1:EditFindStore ToolsStatusWindow:1:ToolsValueEditor ' +
    'ViewHighlightValues:1:ViewSynchronize -:0:ViewHighlightValues ' +
    '', FMenu);
end;

procedure TModuleHostTest.CheckDescribed;
var
  Cmd: TModuleCommand;
  Info: TCmdInfo;
begin
  for Cmd in FCmds do
  begin
    AssertTrue(Cmd.Name, CmdCatalog.Find(csMenu, Cmd.Name, Info));
  end;
end;

// the layout and the settings name them
procedure TTestModuleMenus.WindowsKeepTheirPlace;
begin
  AssertEquals(2, Length(FWindows));
  AssertEquals('TdlgEditorFinder', FWindows[0].Key);
  AssertEquals('Find editor', FWindows[0].Section);
  AssertEquals('TdlgStatusWindow', FWindows[1].Key);
  AssertEquals('Status window', FWindows[1].Section);
  AssertEquals('ToolVisible', FWindows[0].Shown + Copy(FWindows[1].Shown, 12, 9));
end;

procedure TTestModuleMenus.FinderActivates;
var
  F: TForm;
  L: TTHListView;
  Key: Word;
begin
  FNames.CommaText := 'C:\one.bin,C:\two.txt,C:\three.bin';
  F := Win(0);
  L := F.FindComponent('lvMatches') as TTHListView;
  (F as TdlgEditorFinder).edPattern.Text := '*.bin';
  (F as TdlgEditorFinder).tmUpdateTimer(nil);
  AssertEquals('bin files', 2, L.Items.Count);
  AssertEquals('2 of 3', (F as TdlgEditorFinder).lblCount.Caption);
  L.Items[1].Selected := True;
  L.OnDblClick(L);
  AssertEquals('the third editor', 2, FFront);
  // closed since the last tick: the list is brought up to date before
  FNames.Delete(0);
  Key := 13;
  (F as TdlgEditorFinder).edPattern.OnKeyDown(nil, Key, []);
  AssertEquals('the same one, now second', 1, FFront);
  (F as TdlgEditorFinder).cbRegex.Checked := True;
  (F as TdlgEditorFinder).edPattern.Text := '(';
  (F as TdlgEditorFinder).tmUpdateTimer(nil);
  AssertEquals('Invalid expression', (F as TdlgEditorFinder).lblCount.Caption);
  AssertEquals(0, L.Items.Count);
end;

function UsedInfos(D: TdlgManageInfos): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to D.lvAvail.Items.Count - 1 do
    if D.lvAvail.Items[i].SubItems[0] <> '' then
      Result := Result + UnpackInfo(PtrInt(D.lvAvail.Items[i].Data)).Kind.Id + ' ';
end;

procedure TModuleHostTest.InDialog(Data: PtrInt);
var
  i: Integer;
  D: TdlgManageInfos;
begin
  D := nil;
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i] is TdlgManageInfos then
      D := Screen.CustomForms[i] as TdlgManageInfos;
  if D = nil then
    Exit;
  try
    D.sbSaveClick(nil);
    FParams := IntToStr(D.lvCur.Items.Count);
    WriteAll(FFile, '{"TinyHexer":"list of infos","version":1,"infos":[{"id":"u8"},' +
      '{"id":"guid","bigEndian":true,"numberFormat":"dec"},{"id":"unknown"}]}');
    D.sbLoadClick(nil);
    // the left list marks what the right one has; the same kind twice
    FUsed := UsedInfos(D);
    D.lvAvail.Selected := D.lvAvail.Items[0];
    D.lvCur.Selected := nil;
    D.sbHinClick(nil);
    FUsed := FUsed + '|' + D.lvCur.Items[2].Caption + '|' + UsedInfos(D);
    D.sbWegClick(nil);
    D.lvCur.Selected := D.lvCur.Items[0];
    D.sbWegClick(nil);
    FUsed := FUsed + '|' + UsedInfos(D);
    D.sbLoadClick(nil);
  finally
    D.ModalResult := mrOk;
  end;
end;

procedure TTestModuleMenus.ManageStatusInfos;
var
  F: TForm;
begin
  F := Win(1);
  Application.QueueAsyncCall(InDialog, 0);
  (F as TdlgStatusWindow).Manageinfos1Click(nil);
  AssertEquals('16 lines at first', '16', FParams);
  AssertEquals('asked', 'save thinfos open open ', FAsked);
  AssertEquals('u8 guid |+ BYTE (8 bits), auto|u8 guid |guid ', FUsed);
  AssertEquals('the unknown one left out', 2, (F as TdlgStatusWindow).lvData.Items.Count);
  AssertEquals('n/a', InfoLine('+ BYTE'));
end;

// columns with AutoSize in the form
procedure TTestModuleMenus.ColumnsShareTheWidth;
var
  F: TForm;
  L: TTHListView;
begin
  F := Win(1);
  L := (F as TdlgStatusWindow).lvData;
  AssertEquals('all of it', L.ClientWidth, Integer(L.Columns[0].Width + L.Columns[1].Width));
  F.Width := F.Width + 61;
  Application.ProcessMessages;
  AssertEquals('wider', L.ClientWidth, Integer(L.Columns[0].Width + L.Columns[1].Width));
  AssertTrue('equal shares', Abs(L.Columns[0].Width - L.Columns[1].Width) <= 1);
end;

procedure TModuleHostTest.ShowEditorSettings(const Page: string);
var
  Dialog: TForm;
  Nav: TTHNavList;
  Parent: TPanel;
  Pages: TSettingsPages;
begin
  Dialog := TForm.CreateNew(nil);
  try
    Nav := TTHNavList.Create(Dialog);
    Nav.Parent := Dialog;
    Parent := TPanel.Create(Dialog);
    Parent.Parent := Dialog;
    Pages := TSettingsPages.Create(Dialog, Nav, Parent, EDITOR_SETTINGS);
    AssertTrue(Page, Pages.SelectPage(Page));
    Pages.ShowPage;
    FPage := Pages.Title + ' ' + Pages.HelpTopic;
    FHighlights := Pages.Current as THighlightSettings;
    if FInSettings(Dialog) then
      Pages.Apply;
  finally
    Dialog.Free;
  end;
end;

function TModuleHostTest.LoadsHighlights(Dialog: TForm): Boolean;
var
  D: THighlightSettings;
begin
  D := FHighlights;
  FParams := FParams + IntToStr(D.lvItems.Items.Count) + ' ';
  D.btnOpenClick(nil);
  FParams := FParams + D.lvItems.Items[0].Caption;
  FFile := FFile + '2';
  D.btnSaveClick(nil);
  Result := True;
end;

function TModuleHostTest.CancelsHighlights(Dialog: TForm): Boolean;
var
  D: THighlightSettings;
begin
  D := FHighlights;
  FParams := FParams + IntToStr(D.lvItems.Items.Count) + ' ';
  D.btnNewClick(nil);
  Result := False;
end;

function TModuleHostTest.OnlyOk(Dialog: TForm): Boolean;
begin
  Result := True;
end;

function TModuleHostTest.ClearsHighlights(Dialog: TForm): Boolean;
begin
  (FHighlights).btnClearClick(nil);
  Result := True;
end;

function TModuleHostTest.PicksAnyInChars(Dialog: TForm): Boolean;
var
  D: THighlightSettings;
begin
  D := FHighlights;
  AssertFalse('no value: locked', D.rbAny.Enabled or D.rbSequence.Enabled or
    D.lbHeadKind.Enabled);
  D.btnOpenClick(nil);
  D.lvItems.ItemIndex := 0;
  AssertTrue('free', D.rbAny.Enabled and D.rbSequence.Enabled and D.lbHeadKind.Enabled);
  AssertTrue('shown', D.rbSequence.Checked and D.rbHexPane.Checked);
  D.rbAny.Checked := True;
  D.rbCharPane.Checked := True;
  AssertFalse('only one of each', D.rbSequence.Checked or D.rbHexPane.Checked or
    D.rbBothPanes.Checked);
  Result := True;
end;

function TModuleHostTest.PicksSequenceInHex(Dialog: TForm): Boolean;
var
  D: THighlightSettings;
begin
  D := FHighlights;
  D.lvItems.ItemIndex := 0;
  AssertTrue('kept', D.rbAny.Checked and D.rbCharPane.Checked);
  D.rbSequence.Checked := True;
  D.rbHexPane.Checked := True;
  Result := True;
end;

function TModuleHostTest.PreviewHasEditorColors(Dialog: TForm): Boolean;
var
  D: THighlightSettings;
  Preview: TTHHexEditorEx;
begin
  D := FHighlights;
  Preview := D.pnHex.Controls[0] as TTHHexEditorEx;
  AssertEquals('grid', $112233, Integer(Preview.Colors.Grid));
  AssertEquals('offset', $445566, Integer(Preview.Colors.Offset));
  D.btnOpenClick(nil);
  D.lvItems.ItemIndex := 0;
  // the value has a text color, but no background
  AssertEquals('own fore', 5, Integer(Preview.Font.Color));
  AssertEquals('back of the editor', $778899, Integer(Preview.Colors.Background));
  D.cbFore.Selected := clNone;
  D.cbForeSelect(nil);
  AssertEquals('fore of the editor', $AABBCC, Integer(Preview.Font.Color));
  Result := False;
end;

function TModuleHostTest.Drawn(const Data: string; HexPane: Boolean): string;
var
  i: Integer;
  F, B: TColor;
  Bold: Boolean;
begin
  Result := '';
  for i := 0 to Length(Data) - 1 do
  begin
    F := 1;
    B := 2;
    Bold := False;
    FHighlighter(nil, F, B, Bold, PChar(Data), i, Length(Data), HexPane);
    Result := Result + Format('%d %d %d,', [F, B, Ord(Bold)]);
  end;
end;

const
  HLT_AB = '{'#13#10'  "TinyHexer": "list of highlighted values",'#13#10'  "version": 1,'#13#10 +
    '  "values": ['#13#10'    {'#13#10'      "bytes": "61 62",'#13#10'      "pane": "hex",'#13#10 +
    '      "textColor": "#050000",'#13#10'      "bold": true'#13#10'    }'#13#10'  ]'#13#10'}'#13#10;

procedure TTestModuleMenus.HighlightsFromFile;
var
  Data, First: string;
begin
  // ab: fore 5, no back, bold, only in the hex pane
  Data := HLT_AB;
  WriteAll(FFile, Data);
  First := FFile;
  FInSettings := LoadsHighlights;
  Run('ViewHighlightValues', []);
  try
    AssertEquals('Highlighted values TdlgSetHighlightValues', FPage);
    AssertEquals('empty before, then the file', '0 61 62 ', FParams);
    AssertEquals('asked', 'open save hlt ', FAsked);
    AssertEquals('the same file again', Data, Saved);
  finally
    SysUtils.DeleteFile(First);
  end;
  AssertTrue('on', Assigned(FHighlighter));
  AssertEquals('1 2 0,5 2 1,5 2 1,', Drawn('xab', True));
  AssertEquals('1 2 0,1 2 0,1 2 0,', Drawn('xab', False));
  // the values stay when it is switched off: no dialog
  Run('ViewHighlightValues', []);
  AssertFalse('off', Assigned(FHighlighter));
  Run('ViewHighlightValues', []);
  AssertTrue('on again', Assigned(FHighlighter));
  FList.Stop;
  AssertFalse('not without the module', Assigned(FHighlighter));
end;

procedure TTestModuleMenus.HighlightsNotDefined;
begin
  FInSettings := CancelsHighlights;
  Run('ViewHighlightValues', []);
  AssertEquals('dialog', '0 ', FParams);
  AssertFalse('cancelled', Assigned(FHighlighter));
  Run('ViewHighlightValues', []);
  AssertEquals('nothing kept', '0 0 ', FParams);
end;

// OK in the editor settings for something else must not switch them on
procedure TTestModuleMenus.HighlightsUnchanged;
begin
  WriteAll(FFile, HLT_AB);
  FInSettings := LoadsHighlights;
  ShowEditorSettings(PAGE_HIGHLIGHTS);
  AssertTrue('new ones are on', Assigned(FHighlighter));
  FInSettings := OnlyOk;
  ShowEditorSettings(PAGE_HIGHLIGHTS);
  AssertTrue('stay on', Assigned(FHighlighter));
  Run('ViewHighlightValues', []);
  ShowEditorSettings(PAGE_HIGHLIGHTS);
  AssertFalse('stay off', Assigned(FHighlighter));
  Run('ViewHighlightValues', []);
  FInSettings := ClearsHighlights;
  ShowEditorSettings(PAGE_HIGHLIGHTS);
  AssertFalse('nothing left', Assigned(FHighlighter));
end;

procedure TTestModuleMenus.HighlightChoices;
begin
  // ab: fore 5, no back, bold, only in the hex pane
  WriteAll(FFile, HLT_AB);
  FInSettings := PicksAnyInChars;
  ShowEditorSettings(PAGE_HIGHLIGHTS);
  AssertEquals('any, chars', '1 2 0,5 2 1,', Drawn('xb', False));
  AssertEquals('any, not hex', '1 2 0,1 2 0,', Drawn('xb', True));
  FInSettings := PicksSequenceInHex;
  ShowEditorSettings(PAGE_HIGHLIGHTS);
  AssertEquals('sequence, not chars', '1 2 0,1 2 0,', Drawn('ab', False));
  AssertEquals('sequence, hex', '5 2 1,5 2 1,', Drawn('ab', True));
  AssertEquals('one byte is too little', '1 2 0,1 2 0,', Drawn('xb', True));
end;

procedure TTestModuleMenus.HighlightPreview;
begin
  FCurrent := AddEditor(GetTempDir + 'th_a.bin');
  FCurrent.Colors.Grid := $112233;
  FCurrent.Colors.Offset := $445566;
  FCurrent.Colors.Background := $778899;
  FCurrent.Font.Color := $AABBCC;
  // ab: fore 5, no back
  WriteAll(FFile, HLT_AB);
  FInSettings := PreviewHasEditorColors;
  ShowEditorSettings(PAGE_HIGHLIGHTS);
end;

{ TTestChangingMenus }

procedure TTestChangingMenus.AddModules;
begin
  FList.Add(TCustomTable);
  FList.Add(TRecentFiles);
  FList.Add(TToolsMenu);
  FList.Add(TScriptsMenu);
end;

procedure TTestChangingMenus.SetUp;
begin
  inherited SetUp;
  // in memory only
  UseSettings(GetTempDir + 'th_menus_test.json', FScope);
end;

procedure TTestChangingMenus.TearDown;
begin
  EndSettings(FScope);
  inherited TearDown;
end;

procedure TTestChangingMenus.Load;
begin
  FShown := '';
  FList.LoadSettings;
end;

procedure TTestChangingMenus.Execute(Index: Integer);
var
  Act: TAction;
begin
  Act := TAction.Create(nil);
  try
    Act.Tag := FItems[Index].Tag;
    FItems[Index].OnExecute(Act);
  finally
    Act.Free;
  end;
end;

procedure SaveTool(Index: Integer; const Section, Caption, FileName, Params, Icon: string);
var
  N: string;
begin
  N := IntToStr(Index);
  SaveConfigString(nil, 'Count', IntToStr(Index + 1), Section);
  SaveConfigString(nil, 'C' + N, Caption, Section);
  SaveConfigString(nil, 'P' + N, FileName, Section);
  SaveConfigString(nil, 'A' + N, Params, Section);
  SaveConfigString(nil, 'I' + N, Icon, 'Tool icons');
end;

const
  TOOLS = 'Tools';
  RECENT = 'Recent files';

procedure TTestChangingMenus.MenuOrder;
begin
  AssertEquals('FileReopen/:1:FileOpen FileReopenCleanup:2:FileReopen -:1:FileReopenCleanup ' +
    'ToolsScripts/:1:Compare ' +
    '-:0:ToolsScripts ToolsScriptsRescan:2:ToolsScripts -:1:ToolsScriptsRescan ', FMenu);
end;

procedure TTestChangingMenus.CommandsDescribed;
begin
  CheckDescribed;
end;

procedure TTestModuleMenus.CommandsDescribed;
begin
  CheckDescribed;
end;

procedure TTestChangingMenus.ToolsAsEntries;
begin
  SaveTool(0, TOOLS, 'One', 'c:\one.exe', '', '');
  SaveTool(1, TOOLS, 'Two', 'c:\two.exe', 'x', 'c:\two.exe,1');
  SaveTool(2, TOOLS, 'Script', 'c:\a.ths', '$(script)', '');
  Load;
  AssertEquals('-,,, One,,, Two,Tool_' +
    IntToStr(262144 + TextCRC16('c:\two.exe')) + ',, Script,,,m ', Entries);
  AssertEquals('tools:1:ToolsExecuteScript', FList2);
  Execute(3);
  AssertEquals('c:\a.ths', FRan);
  // the same is read again
  FList.SaveSettings;
  Load;
  AssertEquals(4, Length(FItems));
  AssertEquals('c:\two.exe,1', FItems[2].Icon);
end;

procedure TTestChangingMenus.ToolNumbers;
var
  T: TTools;
begin
  // shortcuts are saved with the crc
  AssertEquals($4B37, TextCRC16('123456789'));
  AssertEquals($FFFF, TextCRC16(''));
  T := nil;
  SetLength(T, 3);
  T[0].FileName := 'a';
  T[1].FileName := 'a';
  T[2].FileName := 'a';
  NumberTools(T);
  AssertEquals(Word(T[0].Hash + 1), T[1].Hash);
  AssertEquals(Word(T[0].Hash + 2), T[2].Hash);
end;

procedure TTestChangingMenus.ToolParameters;
begin
  SaveTool(0, TOOLS, 'T', 'c:\a.ths',
    '$(SCRIPT)"$(FILE)" $(POSITION)/$(SELSTART)/$(SELCOUNT)/$(size) $x$(SAVE)', '');
  Load;
  FCurrent := AddEditor(FFile + '4');
  FCurrent.SelStart := 1;
  FCurrent.SelCount := 2;
  Execute(1);
  AssertEquals(Format('"%s" %d/1/2/4 $x', [FFile + '4', FCurrent.GetCursorPos]), FParams);
  AssertEquals('savecurrent ', FAsked);
end;

procedure TTestChangingMenus.ToolParameterErrors;

  function Error(const Params: string): string;
  begin
    SaveTool(0, TOOLS, 'T', 'c:\a.ths', Params, '');
    Load;
    Result := '';
    try
      Execute(1);
    except
      on E: Exception do
        Result := E.Message;
    end;
    AssertEquals('nothing started', '', FRan);
  end;

begin
  AssertEquals('Unknown parameter macro "NIX"', Error('$(SCRIPT)$(NIX)'));
  AssertEquals('No current filename', Error('$(SCRIPT)$(FILE)'));
  AssertEquals('Cannot save current file', Error('$(SCRIPT)$(SAVE)'));
end;

procedure SaveRecent(const Files: array of string);
var
  i: Integer;
begin
  SaveConfigString(nil, 'Count', IntToStr(Length(Files)), RECENT);
  for i := 0 to High(Files) do
    SaveConfigString(nil, 'Item' + IntToStr(i), Files[i], RECENT);
end;

procedure TTestChangingMenus.RecentFilesInOrder;
var
  E: TTHHexEditorEx;
begin
  SaveRecent(['c:\a&b', 'c:\two']);
  Load;
  RecentFiles.Show(False);
  RecentFiles.Show(True);
  AssertEquals('c:\a&&b,,,m c:\two,,,m ', Entries);
  AssertEquals('recentfiles:3:FileReopen', FList2);
  E := AddEditor(FFile + '1');
  // it does not exist any more: no entry
  FList.Tell(meLoadSave, E);
  AssertEquals(2, Length(FItems));
  WriteAll(FFile + '1', 'data');
  try
    FList.Tell(meLoadSave, E);
    AssertEquals(FFile + '1,,,m c:\a&&b,,,m c:\two,,,m ', Entries);
    FList.Tell(meLoadSave, E);
    AssertEquals('once only', 3, Length(FItems));
  finally
    SysUtils.DeleteFile(FFile + '1');
  end;
end;

procedure TTestChangingMenus.RecentFilesAtMost16;
var
  E: TTHHexEditorEx;
begin
  SaveRecent(['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12', '13',
    '14', '15', '16', '17']);
  RecentFiles.LoadSettings;
  AssertEquals(MAX_RECENT, Length(FItems));
  E := AddEditor(FFile + '1');
  WriteAll(FFile + '1', 'data');
  try
    FList.Tell(meLoadSave, E);
    AssertEquals(MAX_RECENT, Length(FItems));
    AssertEquals('15', FItems[15].Caption);
  finally
    SysUtils.DeleteFile(FFile + '1');
  end;
end;

// 'name=time' -> a section as in the settings file; '-': none
function RecentOf(const Text: string): TJSONObject;
var
  L: TStringList;
  i: Integer;
begin
  if Text = '-' then
    Exit(nil);
  L := TStringList.Create;
  try
    L.CommaText := Text;
    Result := TJSONObject.Create(['Count', IntToStr(L.Count)]);
    for i := 0 to L.Count - 1 do
    begin
      Result.Add('Item' + IntToStr(i), L.Names[i]);
      if L.ValueFromIndex[i] <> '0' then
        Result.Add('Time' + IntToStr(i), L.ValueFromIndex[i]);
    end;
  finally
    L.Free;
  end;
end;

procedure TTestChangingMenus.RecentFilesMerged;

  procedure Test(const Why, Base, Mine, Theirs, Want: string);
  var
    B, M, T, R: TJSONObject;
    i: Integer;
    S: string;
  begin
    B := RecentOf(Base);
    M := RecentOf(Mine);
    T := RecentOf(Theirs);
    R := MergeRecent(B, M, T);
    try
      S := '';
      for i := 0 to StrToInt(SectionText(R, 'Count')) - 1 do
        S := S + SectionText(R, 'Item' + IntToStr(i)) + '=' + SectionText(R, 'Time' + IntToStr(i)) + ',';
      SetLength(S, Length(S) - Ord(S <> ''));
      AssertEquals(Why, Want, S);
    finally
      B.Free;
      M.Free;
      T.Free;
      R.Free;
    end;
  end;

begin
  Test('both opened one', 'a=1', 'm=3,a=1', 't=4,a=1', 't=4,m=3,a=1');
  Test('the same one', 'a=1', 'X=3,a=1', 'x=2,a=1', 'X=3,a=1');
  Test('there later', 'a=1', 'x=3,a=1', 'x=5,y=4,a=1', 'x=5,y=4,a=1');
  Test('removed here', 'a=2,b=1', 'a=2', 't=4,a=2,b=1', 't=4,a=2');
  Test('removed here, opened there', 'a=2,b=1', 'a=2', 'b=4,a=2', 'b=4,a=2');
  Test('removed there', 'a=2,b=1', 'm=3,a=2,b=1', 'a=2', 'm=3,a=2');
  Test('cleared there', 'a=2,b=1', 'm=3,a=2,b=1', '', 'm=3');
  Test('cleared here', 'a=2,b=1', '', 't=4,a=2,b=1', 't=4');
  Test('without times', 'a=0,b=0', 'm=3,a=0,b=0', 'b=0,a=0', 'm=3,b=0,a=0');
  Test('no list yet', '-', 'm=0,n=0', 'a=0', 'm=0,n=0,a=0');
  Test('no file any more', 'a=1', 'm=3,a=1', '-', 'm=3');
  Test('full: the oldest go', 'a=1', 'q=30,a=1',
    's1=31,s2=29,s3=28,s4=27,s5=26,s6=25,s7=24,s8=23,s9=22,s10=21,s11=20,s12=19,s13=18,s14=17,s15=16,a=1',
    's1=31,q=30,s2=29,s3=28,s4=27,s5=26,s6=25,s7=24,s8=23,s9=22,s10=21,s11=20,s12=19,s13=18,s14=17,s15=16');
  Test('dropped out here is not removed',
    'b1=16,b2=15,b3=14,b4=13,b5=12,b6=11,b7=10,b8=9,b9=8,b10=7,b11=6,b12=5,b13=4,b14=3,b15=2,b16=1',
    'm=17,b1=16,b2=15,b3=14,b4=13,b5=12,b6=11,b7=10,b8=9,b9=8,b10=7,b11=6,b12=5,b13=4,b14=3,b15=2',
    'b1=16,b16=1', 'm=17,b1=16,b16=1');
end;

// with the settings file: another instance has saved meanwhile
procedure TTestChangingMenus.RecentFilesOfTwo;
var
  Other: TSettingsFile;
  E: TTHHexEditorEx;
begin
  SaveRecent(['c:\old']);
  RecentFiles.LoadSettings;
  FlushSettings;
  Other := TSettingsFile.Create(SettingsFile.FileName);
  try
    Other.Load;
    Other.SetValue(RECENT, 'Count', TJSONString.Create('2'));
    Other.SetValue(RECENT, 'Item0', TJSONString.Create('c:\other'));
    Other.SetValue(RECENT, 'Time0', TJSONString.Create('5'));
    Other.SetValue(RECENT, 'Item1', TJSONString.Create('c:\old'));
    Other.Save;
    E := AddEditor(FFile + '1');
    WriteAll(FFile + '1', 'data');
    FList.Tell(meLoadSave, E);
    RecentFiles.SaveSettings;
    FlushSettings;
    Other.Load;
    AssertEquals('3', Other.GetValue(RECENT, 'Count').AsString);
    AssertEquals(FFile + '1', Other.GetValue(RECENT, 'Item0').AsString);
    AssertEquals('c:\other', Other.GetValue(RECENT, 'Item1').AsString);
    AssertEquals('c:\old', Other.GetValue(RECENT, 'Item2').AsString);
  finally
    Other.Free;
    SysUtils.DeleteFile(FFile + '1');
    // the other tests start without a file
    SysUtils.DeleteFile(SettingsFile.FileName);
  end;
end;

procedure TTestChangingMenus.RecentFileOpened;
begin
  SaveRecent(['c:\one', 'c:\two']);
  RecentFiles.LoadSettings;
  Execute(1);
  AssertEquals('c:\two', FOpened.CommaText);
end;

procedure TTestChangingMenus.RecentFilesCleanup;
begin
  WriteAll(FFile, 'data');
  SaveRecent(['c:\does not exist', FFile, 'c:\neither']);
  RecentFiles.LoadSettings;
  Run('FileReopenCleanup', []);
  AssertEquals(FFile + ',,,m ', Entries);
end;

// a script names its menu and shortcut; not one from the internet
procedure TTestChangingMenus.ScriptOwnMenu;
var
  F1, F2, Below: string;
  It: TModuleItem;
begin
  ForceDirectories(ScriptsFolder);
  F1 := ScriptsFolder + 'th_own1.ths';
  F2 := ScriptsFolder + 'th_own2.ths';
  try
    WriteAll(F1, 'option title, "Own"'#13#10'option menu, "tools, context"'#13#10 +
      'option shortcut, "Ctrl+Alt+F9"'#13#10);
    WriteAll(F2, 'option title, "Web"'#13#10'option menu, "tools"'#13#10);
    WriteAll(F2 + ':Zone.Identifier', '[ZoneTransfer]'#13#10'ZoneId=3'#13#10);
    FOwnEntries := '';
    Load;
    AssertEquals('scripts-tools:1:ToolsScripts -,0,,0 Own,1,ToolsScripts_th_own1,' +
      IntToStr(scCtrl or scAlt or VK_F9) + ' scripts-context:3:*context -,0,,0 Own,0,,0 ', FOwnEntries);
    Below := '';
    for It in FScripts do
      if Pos('th_own', It.Hint) > 0 then
        Below := Below + It.Caption + IntToStr(It.ShortCut);
    AssertEquals('only this one in the submenu', 'Web0', Below);
  finally
    SysUtils.DeleteFile(F1);
    SysUtils.DeleteFile(F2);
  end;
end;

// what is hidden keeps its settings
procedure TTestChangingMenus.HiddenMenus;
begin
  SaveTool(0, TOOLS, 'One', 'c:\one.exe', '', '');
  SaveOptionInt(SECTION_MENUS, 'USE_Tools', 0);
  SaveOptionInt(SECTION_MENUS, 'USE_MRU', 0);
  SaveOptionInt(SECTION_MENUS, 'USE_Scripts', 0);
  Load;
  AssertEquals('FileReopenCleanup=0 FileReopen=0 ' +
    'ToolsScriptsRescan=0 ToolsScripts=0 ', FShown);
  AssertEquals('', Entries);
  AssertEquals('for the settings', 1, Length(ToolsMenu.GetTools));
  FList.SaveSettings;
  ToolsMenu.Show(True);
  AssertEquals('-,,, One,,, ', Entries);
  AssertEquals(1, LoadOptionInt(SECTION_MENUS, 'USE_Tools', 0));
end;

procedure TTestChangingMenus.ClearedLists;
begin
  SaveTool(0, TOOLS, 'One', 'c:\one.exe', '', '');
  SaveRecent(['c:\one']);
  Load;
  AssertTrue(RecentFiles.CanClear);
  ToolsMenu.TakeTools(nil);
  AssertEquals('', Entries);
  RecentFiles.Clear;
  AssertFalse(RecentFiles.CanClear);
  AssertEquals(0, LoadOptionInt(TOOLS, 'Count', -1));
  AssertEquals(0, LoadOptionInt(RECENT, 'Count', -1));
end;

procedure TTestChangingMenus.CustomTableKept;
var
  Before: TTHCharTable;
begin
  Before := THCustomChars;
  try
    THCustomChars[65] := $20AC;
    FList.SaveSettings;
    THCustomChars := Before;
    Load;
    AssertEquals($20AC, THCustomChars[65]);
  finally
    THCustomChars := Before;
  end;
end;

procedure TTestModuleMenus.HighlightsKept;
var
  Scope: TConfigScope;
  H: THighlights;
  i: Integer;
begin
  // a file may hold more than the 32 the page lets enter
  SetLength(H, 40);
  for i := 0 to High(H) do
  begin
    H[i].Pattern := 'x' + Chr(i);
    H[i].Fore := i;
    H[i].Back := Cardinal(clNone);
    H[i].Pane := hpChars;
  end;
  H[39].Fore := Cardinal(clNone);
  H[39].Bold := True;
  UseSettings(GetTempDir + 'th_highlights.json', Scope);
  try
    ValueHighlights.SetItems(H);
    FList.SaveSettings;
    ValueHighlights.SetItems(nil);
    FList.LoadSettings;
    AssertEquals(40, Length(ValueHighlights.Items));
    AssertEquals('x'#38, ValueHighlights.Items[38].Pattern);
    AssertEquals(38, ValueHighlights.Items[38].Fore);
    AssertTrue(ValueHighlights.Items[38].Pane = hpChars);
    AssertTrue('only bold', ValueHighlights.Items[39].Bold);
    // the number of an edited file is wrong
    SaveOptionInt('Highlighted values', 'Count', MaxInt);
    FList.LoadSettings;
    AssertEquals(40, Length(ValueHighlights.Items));
  finally
    EndSettings(Scope);
  end;
end;

// left out with a warning; the others stay
procedure TTestModuleMenus.HighlightWithHalfByte;
const
  SECTION = 'Highlighted values';
var
  Scope: TConfigScope;
  H: THighlights;
  Mem: TLogMemoryAppender;
  i: Integer;
begin
  SetLength(H, 3);
  for i := 0 to High(H) do
  begin
    H[i].Pattern := 'x' + Chr(Ord('a') + i);
    H[i].Fore := i;
    H[i].Back := Cardinal(clNone);
  end;
  Mem := TLogMemoryAppender.Create;
  LogAddAppender(Mem);
  UseSettings(GetTempDir + 'th_highlights.json', Scope);
  try
    ValueHighlights.SetItems(H);
    FList.SaveSettings;
    FList.LoadSettings;
    LogFlush;
    AssertEquals('nothing wrong', 0, Mem.Count);
    SettingsFile.SetValue(SECTION, 'Pattern1', TJSONObject.Create(['binary', '78626']));
    FList.LoadSettings;
    AssertEquals(2, Length(ValueHighlights.Items));
    AssertEquals('xa', ValueHighlights.Items[0].Pattern);
    AssertEquals('xc', ValueHighlights.Items[1].Pattern);
    AssertEquals('with its color', 2, ValueHighlights.Items[1].Fore);
    LogFlush;
    AssertEquals('one warning', 1, Mem.Count);
    AssertTrue(Mem.Entry(0).Level = llWarn);
    AssertEquals('Settings', Mem.Entry(0).Category);
    AssertTrue(Mem.Entry(0).Text, Pos('value 2 ', Mem.Entry(0).Text) > 0);
  finally
    EndSettings(Scope);
    LogRemoveAppender(Mem);
    Mem.Free;
  end;
end;

procedure TTestChangingMenus.MenusInTheSettings;
var
  P: TMenuSettings;
begin
  SaveTool(0, TOOLS, 'One', 'c:\one.exe', '', '');
  Load;
  P := TMenuSettings.Create(nil);
  try
    P.Fill;
    AssertTrue(P.cbUseToolsMenu.Checked and P.cbUseMRU.Checked and P.cbUseScripts.Checked);
    AssertTrue(P.btnClearTools.Enabled and not P.btnClearMRU.Enabled);
    P.cbUseToolsMenu.Checked := False;
    P.Apply;
    AssertTrue('the shortcuts page still needs the commands', ToolsMenu.Shown);
    P.Applied;
    AssertFalse('hidden', ToolsMenu.Shown);
    AssertTrue('the others stay', RecentFiles.Shown and ScriptsMenu.Shown);
  finally
    P.Free;
  end;
  AssertTrue(TMenuSettings.Available);
  FList.Stop;
  AssertFalse('modules gone', TMenuSettings.Available);
end;

procedure TTestChangingMenus.ToolsInTheSettings;
var
  P: TMenuSettings;
  F: TForm;
begin
  SaveTool(0, TOOLS, 'One', 'c:\one.exe', '', '');
  SaveTool(1, TOOLS, 'Two', 'c:\two.exe', '', '');
  SaveTool(2, TOOLS, 'Three', 'c:\three.exe', '', '');
  Load;
  F := TForm.CreateNew(nil);
  try
    P := TMenuSettings.Create(F);
    P.Parent := F;
    P.lvTools.HandleNeeded;
    P.Fill;
    AssertEquals(3, P.lvTools.Items.Count);
    AssertFalse('none selected', P.btnUp.Enabled or P.btnDown.Enabled or
      P.btnEdit.Enabled or P.btnDelete.Enabled);
    P.lvTools.ItemIndex := 0;
    AssertTrue('first', P.btnDown.Enabled and not P.btnUp.Enabled);
    P.btnDownClick(nil);
    AssertEquals('stays selected', 1, P.lvTools.ItemIndex);
    P.lvTools.ItemIndex := 2;
    P.btnDeleteClick(nil);
    AssertEquals('cancel changes nothing', '-,,, One,,, Two,,, Three,,, ', Entries);
    P.Apply;
    P.Applied;
    AssertEquals('-,,, Two,,, One,,, ', Entries);
    AssertEquals(2, LoadOptionInt(TOOLS, 'Count', -1));
  finally
    F.Free;
  end;
end;

procedure TTestChangingMenus.ToolsWhileHidden;
var
  P: TMenuSettings;
  F: TForm;
begin
  SaveTool(0, TOOLS, 'One', 'c:\one.exe', '', '');
  SaveTool(1, TOOLS, 'Two', 'c:\two.exe', '', '');
  SaveOptionInt(SECTION_MENUS, 'USE_Tools', 0);
  Load;
  F := TForm.CreateNew(nil);
  try
    P := TMenuSettings.Create(F);
    P.Parent := F;
    P.lvTools.HandleNeeded;
    P.Fill;
    P.lvTools.ItemIndex := 0;
    P.btnDeleteClick(nil);
    P.Applied;
  finally
    F.Free;
  end;
  AssertEquals('still hidden', '', Entries);
  ToolsMenu.Show(True);
  AssertEquals('-,,, Two,,, ', Entries);
end;

procedure TTestChangingMenus.TableInTheSettings;
var
  Before: TTHCharTable;
  P: TCustomTableSettings;
  F: TForm;
begin
  Load;
  Before := THCustomChars;
  F := TForm.CreateNew(nil);
  try
    P := TCustomTableSettings.Create(F);
    P.Parent := F;
    P.Fill;
    P.btnResetClick(nil);
    AssertEquals('no hint', '', P.lbTwice.Caption);
    P.edTable.Data[$42 * 2 + 1] := $41;
    P.edTableChange(nil);
    AssertEquals('Bytes 41 and 42 have the same character. Typing, searching and converting use 41.',
      P.lbTwice.Caption);
    AssertTrue('marked', P.edTable.ByteChanged[$42 * 2] and not P.edTable.ByteChanged[$41 * 2]);
    P.edTable.SelStart := $42 * 2;
    P.edTableSelectionChanged(nil);
    AssertEquals('Byte 42: U+0041', P.lbPos.Caption);
    AssertTrue('cancel changes nothing', CompareMem(@Before, @THCustomChars, SizeOf(Before)));
    P.Apply;
    AssertEquals($41, THCustomChars[$42]);
    P.edTable.Data[$42 * 2] := $D8;
    try
      P.Apply;
      Fail('half a character taken');
    except
      on E: Exception do
        AssertTrue(E.Message, Pos('Byte 42', E.Message) = 1);
    end;
    P.Macintoshtable1Click(nil);
    P.Apply;
    AssertEquals('not equal', $2260, THCustomChars[$AD]);
  finally
    F.Free;
    THCustomChars := Before;
  end;
end;

{ TTestHighlights }

procedure TTestHighlights.SetUp;
begin
  FItems := nil;
  FFile := GetTempDir + 'th_test.hlt';
end;

procedure TTestHighlights.TearDown;
begin
  SysUtils.DeleteFile(FFile);
end;

procedure TTestHighlights.Add(const Pattern: string; Kind: THighlightPatternKind;
  Pane: THighlightPane);
begin
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)].Pattern := Pattern;
  FItems[High(FItems)].Kind := Kind;
  FItems[High(FItems)].Pane := Pane;
  FItems[High(FItems)].Fore := 5;
  FItems[High(FItems)].Back := Cardinal(clNone);
end;

function TTestHighlights.Found(const Data: string; HexPane: Boolean): string;
var
  i, n: Integer;
begin
  Result := '';
  for i := 0 to Length(Data) - 1 do
  begin
    n := FindHighlight(FItems, PChar(Data), i, Length(Data), HexPane);
    if n < 0 then
      Result := Result + '-'
    else
      Result := Result + IntToStr(n);
  end;
end;

procedure TTestHighlights.Sequences;
begin
  Add('abc');
  Add('ab');
  Add('ca');
  Add('');
  AssertEquals('000', Found('abc'));
  AssertEquals('the first item goes before', '000-000', Found('abcxabc'));
  AssertEquals('one that begins goes before one that began', '002000-11', Found('abcabcxab'));
  AssertEquals('--', Found('ba'));
end;

procedure TTestHighlights.AnyOfTheBytes;
begin
  Add('abc');
  Add('xc', hpkAny);
  AssertEquals('a byte before the rest of a sequence', '001-1', Found('abc-x'));
end;

procedure TTestHighlights.Panes;
begin
  Add('a', hpkSequence, hpHex);
  Add('ab', hpkSequence, hpChars);
  Add('c', hpkAny);
  AssertEquals('hex', '0-2', Found('abc'));
  AssertEquals('text', '112', Found('abc', False));
end;

// the data end within the sequence, the memory does not
procedure TTestHighlights.NotBehindTheEnd;
const
  DATA: PChar = 'xabc';
begin
  Add('abc');
  AssertEquals('all of it', 0, FindHighlight(FItems, DATA, 2, 4, True));
  AssertEquals('one byte less', -1, FindHighlight(FItems, DATA, 2, 3, True));
  AssertEquals('its begin', -1, FindHighlight(FItems, DATA, 1, 3, True));
  AssertEquals('empty', -1, FindHighlight(FItems, nil, 0, 0, True));
end;

// the file that comes with the program
procedure TTestHighlights.FileByteForByte;

  function Read(const Name: string): string;
  begin
    with TFileStream.Create(Name, fmOpenRead or fmShareDenyWrite) do
    try
      SetLength(Result, Size);
      ReadBuffer(Result[1], Size);
    finally
      Free;
    end;
  end;

var
  Old: string;
begin
  Old := ExtractFilePath(ParamStr(0)) + '..\..\runtime\alphanumeric.hlt';
  FItems := LoadHighlights(Old);
  AssertEquals(2, Length(FItems));
  AssertEquals('0123456789', FItems[0].Pattern);
  AssertTrue(FItems[0].Kind = hpkAny);
  AssertTrue(FItems[0].Pane = hpChars);
  SaveHighlights(FItems, FFile);
  AssertEquals(Read(Old), Read(FFile));
end;

procedure TTestHighlights.Refused(const Data: string);
begin
  WriteAll(FFile, Data);
  try
    LoadHighlights(FFile);
  except
    on E: Exception do
    begin
      AssertTrue(E.Message, (E is EDataFile) and (Pos('"' + FFile + '"', E.Message) = 1));
      Exit;
    end;
  end;
  Fail('loaded');
end;

procedure TTestHighlights.DamagedFiles;
const
  HEAD = '{"TinyHexer":"list of highlighted values","version":1,"values":[';
begin
  Refused('');
  Refused('hlt1'#1#0#0#0);
  Refused(HEAD);
  Refused(HEAD + '{}]}');
  Refused(HEAD + '{"bytes":""}]}');
  Refused(HEAD + '{"bytes":"414"}]}');
  Refused(HEAD + '{"bytes":"4x"}]}');
  Refused(HEAD + '{"bytes":"41","pane":"left"}]}');
  Refused(HEAD + '{"bytes":"41","textColor":"#12345"}]}');
  Refused(HEAD + '{"bytes":"41","bold":1}]}');
  WriteAll(FFile, HEAD + '{"bytes":"41 6a","backColor":"clRed"}]}');
  FItems := LoadHighlights(FFile);
  AssertEquals('Aj', FItems[0].Pattern);
  AssertEquals(clRed, FItems[0].Back);
  AssertEquals('none', Int64(Cardinal(clNone)), FItems[0].Fore);
end;

procedure TTestModuleMenus.StatusOfTheSelection;
begin
  Win(1);
  AssertEquals('nothing open', 'n/a', InfoLine('+ WORD'));
  FCurrent := AddEditor(GetTempDir + 'th_a.bin'); // 'data'
  Moved;
  AssertEquals('0x6164', InfoLine('+ WORD'));
  AssertEquals('01100100 01100001 01110100 01100001 ', InfoLine('Binary'));
  FCurrent.SelStart := 2;
  Moved;
  AssertEquals('0x6174', InfoLine('+ WORD'));
  AssertEquals('n/a', InfoLine('+ Long WORD'));
  FCurrent := nil;
  Moved;
  AssertEquals('closed', 'n/a', InfoLine('+ WORD'));
end;

procedure TTestModuleMenus.OpenGroupWithName;
begin
  WriteAll(FFile, '{"TinyHexer":"file group","version":1,"files":["C:\\a.bin","sub\\b.bin",' +
    '"\\\\server\\c.bin","d:stream"]}');
  Run('FileOpenGroup', [FFile]);
  AssertEquals('C:\a.bin,' + GetTempDir + 'sub\b.bin,\\server\c.bin,' + GetTempDir + 'd:stream',
    FOpened.CommaText);
  AssertEquals('no question', '', FAsked);
end;

procedure TTestModuleMenus.OpenGroupCancelled;
begin
  Run('FileOpenGroup', []);
  AssertEquals('open ', FAsked);
  AssertEquals(0, FOpened.Count);
end;

procedure TTestModuleMenus.OpenGroupMissing;
begin
  try
    Run('FileOpenGroup', [FFile]);
  except
    on EFOpenError do
      Exit;
  end;
  Fail('missing file not reported');
end;

const
  GROUP_HEAD = '{'#13#10'  "TinyHexer": "file group",'#13#10'  "version": 1,'#13#10'  "files": ';

procedure TTestModuleMenus.SaveGroupAll;
begin
  AddEditor(GetTempDir + 'th_a.bin');
  AddEditor(''); // new, without a file
  AddEditor(GetTempDir + 'th_b.bin');
  Run('FileSaveGroup', [FFile, '1']);
  AssertEquals(GROUP_HEAD + '["th_a.bin", "th_b.bin"]'#13#10'}'#13#10, Saved);
  AssertEquals('no question', '', FAsked);
end;

procedure TTestModuleMenus.SaveGroupChosen;
begin
  AddEditor(GetTempDir + 'th_a.bin');
  FAnswer := 'C:\x.bin';
  Run('FileSaveGroup', []);
  AssertEquals(GROUP_HEAD + '["C:\\x.bin"]'#13#10'}'#13#10, Saved);
  AssertEquals('choose ' + GetTempDir + 'th_a.bin save thgroup ', FAsked);
end;

procedure TTestModuleMenus.SaveGroupNothingChosen;
begin
  AddEditor(GetTempDir + 'th_a.bin');
  Run('FileSaveGroup', []);
  AssertFalse(FileExists(FFile));
end;

procedure TTestModuleMenus.SaveGroupFailsKeepsFile;
begin
  AddEditor(GetTempDir + 'th_a.bin');
  try
    Run('FileSaveGroup', [GetTempDir + 'th_no_folder\x.txt', '1']);
  except
    on EFCreateError do
      Exit;
  end;
  Fail('missing folder not reported');
end;

var
  AskedFor: string;

function DenyAll(const Actor: TActor; const Text: string;
  const Calls: TCmdCalls; out Said: string): Boolean;
begin
  AskedFor := AskedFor + Text;
  Result := False;
end;

procedure TTestModuleMenus.SaveGroupAsksForAi;
var
  Old: TPermitAsk;
  Denied: Boolean;
begin
  // the command does not ask without a name, so the write has to
  AddEditor(GetTempDir + 'th_a.bin');
  FAnswer := 'x.bin';
  AskedFor := '';
  Denied := False;
  Old := PermitAsk;
  PermitAsk := DenyAll;
  PushActor(akAi);
  try
    try
      Run('FileSaveGroup', []);
    except
      on EPermitDenied do
        Denied := True;
    end;
  finally
    PopActor;
    PermitAsk := Old;
  end;
  AssertTrue('denied', Denied);
  AssertTrue('asked for the file: ' + AskedFor, Pos(ExtractFileName(FFile), AskedFor) > 0);
  AssertFalse('nothing written', FileExists(FFile));
end;

procedure TTestChangingMenus.ScriptAsksForAi;
var
  Old: TPermitAsk;
  Act: TAction;
  Name: string;
  i, Found: Integer;
  Denied: Boolean;
begin
  // the command does not ask by its name, so the start has to
  Name := ScriptsFolder + 'th_ask_test.ths';
  ForceDirectories(ScriptsFolder);
  WriteAll(Name, 'let a = 1');
  Act := TAction.Create(nil);
  Old := PermitAsk;
  try
    Load;
    Found := -1;
    for i := 0 to High(FScripts) do
      if FScripts[i].Info.Name = 'ToolsScripts_th_ask_test' then
        Found := i;
    AssertTrue('in the menu', Found >= 0);
    Act.Tag := FScripts[Found].Tag;
    AskedFor := '';
    Denied := False;
    PermitAsk := DenyAll;
    PushActor(akAi);
    try
      try
        FScripts[Found].OnExecute(Act);
      except
        on EPermitDenied do
          Denied := True;
      end;
    finally
      PopActor;
    end;
    AssertTrue('denied', Denied);
    AssertTrue('asked for the script: ' + AskedFor, Pos('th_ask_test.ths', AskedFor) > 0);
    AssertEquals('not started', '', FRan);
    // the user is not asked
    AskedFor := '';
    FScripts[Found].OnExecute(Act);
    AssertEquals('', AskedFor);
    AssertEquals(Name, FRan);
  finally
    PermitAsk := Old;
    Act.Free;
    SysUtils.DeleteFile(Name);
  end;
end;

procedure TTestFileMenus.AddModules;
begin
  FList.Add(TStatistics);
  FList.Add(TImports);
  FList.Add(TDataStreams);
  FList.Add(TFileProps);
end;

procedure TTestFileMenus.MenuOrder;
begin
  AssertEquals('FileStatistics:1:FilePrint -:1:FilePrint ' +
    '_FileImport/:1:FileSaveSelection -:1:FileSaveSelection ' +
    'FileImport:2:_FileImport FileImportCurrent:1:FileImport ' +
    'FileImportFromClipboard:1:FileImportCurrent ' +
    'FileImportCurrentFromClipboard:1:FileImportFromClipboard ' +
    'ToolsManageADS:0:ToolsStructureViewer FileProperties:1:FileStatistics ', FMenu);
end;

procedure TTestFileMenus.CommandsDescribed;
begin
  CheckDescribed;
end;

procedure TTestFileMenus.ImportWithScript;
begin
  // the script may be anywhere
  WriteAll(FFile, 'let a = 1');
  Run('FileImport', ['c:\a.hex', FFile]);
  AssertEquals(FFile, FRan);
  AssertEquals('"c:\a.hex" "::new"', FParams);
  // one more was lost
  Run('FileImport', ['c:\a.hex', FFile, 'x']);
  AssertEquals('"c:\a.hex" "::new","x"', FParams);
  FCurrent := AddEditor('');
  Run('FileImportCurrent', ['c:\a.hex', FFile, 'x', 'y']);
  AssertEquals('"c:\a.hex" "::current","x","y"', FParams);
end;

procedure TTestFileMenus.ImportAsksForName;
begin
  // FFile is not there: cancelled
  Run('FileImport', []);
  AssertEquals('open ', FAsked);
  AssertEquals('', FRan);
end;

procedure TTestFileMenus.ImportUnknown;
begin
  try
    Run('FileImport', ['c:\a.hex', 'nothing.ths']);
  except
    on E: Exception do
    begin
      AssertEquals('Unknown import format: nothing.ths', E.Message);
      Exit;
    end;
  end;
  Fail('unknown format not reported');
end;

procedure TTestFileMenus.ImportNothingOpen;
begin
  Run('FileImportCurrent', ['c:\a.hex', FFile]);
  Run('FileProperties', []);
  Run('FileStatistics', []);
  AssertEquals('', FRan + FAsked);
end;

procedure TTestFileMenus.StatisticsReport;
begin
  FCurrent := AddEditor(GetTempDir + 'th_a.bin');
  FCurrent.SelStart := 1;
  FCurrent.SelEnd := 2;
  // the window closes by itself
  Run('FileStatistics', [FFile, '1']);
  AssertEquals('ex-statistics.ths', ExtractFileName(FRan));
  AssertEquals('"' + FFile + '",1,2,"u8","Little endian","mean,stddev,entropy","0"', FParams);
  // the selected "at" of "data"
  AssertTrue('a', Pos('byte'#9'0x61 (97)'#9'1'#9'50.000%', FReport) > 0);
  AssertTrue('d', Pos('byte'#9'0x64 (100)'#9'0'#9, FReport) > 0);
end;

// the type is kept by its id, an unknown one is the first of the list
// the controls were asked for every byte: 1 MB took more than a minute
procedure TTestFileMenus.StatisticsLarge;
var
  M: TStringStream;
  Start: QWord;
begin
  FCurrent := AddEditor(GetTempDir + 'th_a.bin');
  M := TStringStream.Create(StringOfChar('a', 1000000));
  try
    FCurrent.LoadFromStream(M);
  finally
    M.Free;
  end;
  Start := GetTickCount64;
  Run('FileStatistics', [FFile, '1']);
  Start := GetTickCount64 - Start;
  AssertTrue('all bytes', Pos('byte'#9'0x61 (97)'#9'1000000'#9, FReport) > 0);
  AssertTrue(IntToStr(Start) + ' ms', Start < 15000);
end;

procedure TTestFileMenus.StatisticsTypes;
const
  SECTION = 'Statistics';

  // Data is the number 1 (big endian: the ibm types)
  procedure Check(const Stored, Id, Data: string; BigEndian: Boolean = False);
  begin
    SaveConfigString(nil, 'Type', Stored, SECTION);
    SaveConfigString(nil, 'Figures', 'sum,minimum', SECTION);
    SaveOptionInt(SECTION, 'BE', Ord(BigEndian));
    WriteAll(GetTempDir + 'th_a.bin', Data);
    FCurrent.LoadFromFile(GetTempDir + 'th_a.bin');
    SysUtils.DeleteFile(GetTempDir + 'th_a.bin');
    Run('FileStatistics', [FFile, '1']);
    AssertTrue(Stored + ' name', Pos('type'#9 + FindDataType(Id).Name, FReport) > 0);
    AssertTrue(Stored + ' minimum', Pos('figure'#9'Minimum'#9'1'#9'1', FReport) > 0);
    AssertTrue(Stored + ' sum', Pos('figure'#9'Sum'#9'1'#9'1', FReport) > 0);
    AssertEquals(Stored + ' only what is ticked', 0, Pos('Maximum', FReport) + Pos('Arithmetic mean', FReport));
    AssertEquals(Stored + ' kept', Id, LoadConfigString(nil, 'Type', '', SECTION));
  end;

var
  Scope: TConfigScope;
begin
  FCurrent := AddEditor(GetTempDir + 'th_a.bin');
  UseSettings(FFile + '.json', Scope);
  try
    Check('u8', 'u8', #1);
    Check('s16', 's16', #1#0);
    Check('float32', 'float32', #0#0#$80#$3F);
    Check('s64', 's64', #1#0#0#0#0#0#0#0);
    Check('float64', 'float64', #0#0#0#0#0#0#$F0#$3F);
    Check('float80', 'float80', #0#0#0#0#0#0#0#$80#$FF#$3F);
    Check('ibm32', 'ibm32', #$41#$10#0#0, True);
    Check('ibm64', 'ibm64', #$41#$10#0#0#0#0#0#0, True);
    Check('comp', 'u8', #1);
    // not in this list
    Check('guid', 'u8', #1);
  finally
    EndSettings(Scope);
    SysUtils.DeleteFile(FFile + '.json');
  end;
end;

function PropertiesDialog: TdlgFileProperties;
var
  i: Integer;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i] is TdlgFileProperties then
      Exit(TdlgFileProperties(Screen.CustomForms[i]));
  raise Exception.Create('no dialog');
end;

procedure TTestFileMenus.ChangesAll(Data: PtrInt);
var
  D: TdlgFileProperties;
begin
  D := PropertiesDialog;
  try
    try
      D.edFileName.Text := 'th_props2.bin';
      D.edFileSize.Text := '3';
      D.dtCreated.Text := DateTimeToStr(EncodeDate(2001, 2, 3) + EncodeTime(4, 5, 6, 0));
      D.dtModified.Text := DateTimeToStr(EncodeDate(2011, 12, 13) + EncodeTime(14, 15, 17, 0));
      D.cbHidden.Checked := True;
      D.cbReadOnly.Checked := True;
      D.btnApply.Click;
      FFailed := D.edFileSize.Text + '|' + D.edFileName.Text;
      if D.btnApply.Enabled then
        FFailed := FFailed + '|not applied';
    except
      on E: Exception do
        FFailed := E.Message;
    end;
  finally
    D.ModalResult := mrCancel;
  end;
end;

// all of them off, of a file that is read only
procedure TTestFileMenus.ClearsAttributes(Data: PtrInt);
var
  D: TdlgFileProperties;
begin
  D := PropertiesDialog;
  FFailed := BoolToStr(D.cbReadOnly.Checked and D.cbHidden.Checked, True);
  try
    try
      D.cbHidden.Checked := False;
      D.cbReadOnly.Checked := False;
      D.cbArchive.Checked := False;
      D.btnApply.Click;
    except
      on E: Exception do
        FFailed := E.Message;
    end;
  finally
    D.ModalResult := mrCancel;
  end;
end;

// what the user sees in the dialog is what the file has
procedure TTestFileMenus.PropertiesApply;
var
  Old, New: string;
  Data: TWin32FileAttributeData;

  function Local(const T: TFileTime): string;
  var
    L: TFileTime;
    ST: TSystemTime;
  begin
    FileTimeToLocalFileTime(T, L);
    FileTimeToSystemTime(L, ST);
    Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', SystemTimeToDateTime(ST));
  end;

  procedure Read;
  begin
    AssertTrue(New, GetFileAttributesEx(PChar(New), GetFileExInfoStandard, @Data));
  end;

begin
  Old := GetTempDir + 'th_props.bin';
  New := GetTempDir + 'th_props2.bin';
  SetFileAttributes(PChar(New), FILE_ATTRIBUTE_NORMAL);
  SysUtils.DeleteFile(New);
  FCurrent := AddEditor(Old);
  WriteAll(Old, 'data');
  try
    Application.QueueAsyncCall(ChangesAll, 0);
    Run('FileProperties', []);
    AssertEquals('3 bytes|th_props2.bin', FFailed);
    AssertFalse('old name', FileExists(Old));
    AssertEquals('the editor', New, FCurrent.FileName);
    AssertEquals('the data of the editor', 4, FCurrent.DataSize);
    Read;
    AssertEquals('size', 3, Data.nFileSizeLow);
    AssertEquals('created', '2001-02-03 04:05:06', Local(Data.ftCreationTime));
    AssertEquals('modified', '2011-12-13 14:15:17', Local(Data.ftLastWriteTime));
    AssertTrue('attributes', Data.dwFileAttributes and (FILE_ATTRIBUTE_HIDDEN or
      FILE_ATTRIBUTE_READONLY) = FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_READONLY);
    Application.QueueAsyncCall(ClearsAttributes, 0);
    Run('FileProperties', []);
    AssertEquals('True', FFailed);
    Read;
    AssertEquals('no attributes', 0, Data.dwFileAttributes and (FILE_ATTRIBUTE_HIDDEN or
      FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_ARCHIVE));
    AssertEquals('the time stays', '2011-12-13 14:15:17', Local(Data.ftLastWriteTime));
  finally
    SetFileAttributes(PChar(New), FILE_ATTRIBUTE_NORMAL);
    SysUtils.DeleteFile(New);
    SysUtils.DeleteFile(Old);
  end;
end;

procedure TTestModuleMenus.MissingNeighbourIsLogged;
var
  L: TModules;
begin
  // the other modules go on
  L := TModules.Create;
  try
    L.Add(TModLost);
    L.Add(TPasteNew);
    L.Start;
    FMenu := '';
    L.AddMenus(Self);
    AssertEquals('EditPasteToNew:1:EditPaste ', FMenu);
  finally
    L.Free;
  end;
end;

// the rows as shown are written by scripts, too
procedure TTestModuleMenus.ExportViewScripts;
var
  S: string;
  Made: Boolean;
begin
  S := ScriptsSubFolder(SCRIPTS_EXPORT) + 'ex-dumptext.ths';
  Made := not FileExists(S);
  ForceDirectories(ExtractFilePath(S));
  if Made then
    WriteAll(S, 'option opt1 "X|*.x"'#13#10'option opt2 "x"'#13#10'option target, export'#13#10'end'#13#10);
  try
    FCurrent := AddEditor(GetTempDir + 'th_a.bin');
    Run('FileExportView', ['Text', FFile, '0']);
    AssertEquals(S, FRan);
    AssertEquals('"' + FFile + '",0,4', FParams);
    FRan := '';
    try
      Run('FileExportView', ['rtf', FFile, '0']);
      Fail('unknown format not reported');
    except
      on E: Exception do
        AssertTrue(E.Message, Pos('rtf', E.Message) > 0);
    end;
    AssertEquals('', FRan);
  finally
    if Made then
      SysUtils.DeleteFile(S);
  end;
end;

procedure TTestModuleMenus.ExportWithScript;
var
  S: string;
begin
  S := GetTempDir + 'th_export.ths';
  WriteAll(S, 'end'#13#10);
  try
    FCurrent := AddEditor(GetTempDir + 'th_a.bin');
    FCurrent.SelStart := 1;
    FCurrent.SelEnd := 2;
    Run('FileExport', [S, FFile, '1', '0']);
    AssertEquals(S, FRan);
    AssertEquals('"' + FFile + '",1,2', FParams);
    // the name does not count for the clipboard; more parameters go to the script
    Run('FileExport', [S, '', '0', '1', 'x', 'y z']);
    AssertEquals('"::clipboard",0,4,"x","y z"', FParams);
    AssertEquals('no question', '', FAsked);
  finally
    SysUtils.DeleteFile(S);
  end;
end;

procedure TTestModuleMenus.ExportAsksForName;
var
  S: string;
begin
  S := GetTempDir + 'th_export.ths';
  WriteAll(S, 'option opt2 "abc"'#13#10'end'#13#10);
  try
    FCurrent := AddEditor(GetTempDir + 'th_a.bin');
    Run('FileExport', [S]);
    AssertEquals('asked', 1, Pos('save ', FAsked));
    AssertEquals('"' + FFile + '",0,4', FParams);
  finally
    SysUtils.DeleteFile(S);
  end;
end;

procedure TTestModuleMenus.ExportUnknown;
begin
  FCurrent := AddEditor(GetTempDir + 'th_a.bin');
  try
    Run('FileExport', ['rtf', FFile]);
  except
    on E: Exception do
    begin
      AssertEquals('Unknown export format: rtf', E.Message);
      Exit;
    end;
  end;
  Fail('unknown format not reported');
end;

procedure TTestModuleMenus.ExportNothingOpen;
begin
  Run('FileExport', ['html', FFile]);
  AssertFalse(FileExists(FFile));
end;

{ TTestMathFuncs }

procedure TTestMathFuncs.SetUp;
begin
  FScript := TScript.Create;
  FList := TModules.Create;
  FList.Add(TMathFuncs);
  FList.Start;
  FList.AddFunctions(FScript);
end;

procedure TTestMathFuncs.TearDown;
begin
  FreeAndNil(FScript);
  FreeAndNil(FList);
end;

// '!' and the message for an error
function TTestMathFuncs.Eval(const Expr: string; const Before: string): string;
begin
  FScript.LoadFromString('var r text'#10 + Before + #10'r = ' + Expr, 'unittest');
  try
    FScript.Run;
  except
    on E: Exception do
      Exit('!' + FScript.ErrorMessage);
  end;
  Result := FScript.TextVarValue(FScript.LastAssignment);
end;

procedure TTestMathFuncs.KindOfResult;
begin
  // integers stay integers
  AssertEquals('7', Eval('dec(abs(-7))'));
  AssertEquals('2.5', Eval('text(abs(-2.5))'));
  AssertEquals('-1', Eval('text(sign(-2.5))'));
  AssertEquals('2', Eval('dec(round(2.5))'));
  AssertEquals('-3', Eval('dec(floor(-2.1))'));
  AssertEquals('1', Eval('dec(odd(3))'));
end;

procedure TTestMathFuncs.Mixed;
begin
  AssertEquals('9', Eval('dec(max(3, 9))'));
  AssertEquals('2.5', Eval('text(max(1, 2.5))'));
  AssertEquals('-2.5', Eval('text(min(1, -2.5))'));
end;

procedure TTestMathFuncs.QWords;
begin
  AssertEquals('18446744073709551615', Eval('dec(max(qword(-1), 5))'));
  AssertEquals('-5', Eval('dec(min(qword(-1), -5))'));
  AssertEquals('18446744073709551615', Eval('dec(abs(qword(-1)))'));
  AssertEquals('1', Eval('dec(sign(qword(-1)))'));
  AssertEquals('18446744073709551615', Eval('dec(round(qword(-1)))'));
  AssertEquals('0', Eval('dec(sign(qword(0)))'));
  AssertEquals('16', Eval('dec(typeof(max(qword(1), 5)))'));
  AssertTrue(StrToFloat(Eval('text(sqrt(qword(-1)))')) > 4e9);
end;

procedure TTestMathFuncs.TextRefused;
begin
  AssertEquals('!Type mismatch', Eval('text(sin("1"))'));
  AssertEquals('!Type mismatch', Eval('text(max(1, "2"))'));
  // only for integers
  AssertEquals('!Type mismatch', Eval('text(odd(1.5))'));
  AssertEquals('!Type mismatch', Eval('text(ibm4tofloat(1.5))'));
end;

procedure TTestMathFuncs.FloatErrors;
begin
  AssertEquals('!', Copy(Eval('text(sqrt(-1))'), 1, 1));
  AssertEquals('!', Copy(Eval('text(logn(0))'), 1, 1));
  AssertEquals('!', Copy(Eval('text(trunc(1e300))'), 1, 1));
end;

procedure TTestMathFuncs.IbmNumbers;
begin
  AssertEquals('-118.625', Eval('text(ibm4tofloat(floattoibm4(-118.625)))'));
  AssertEquals('-118.625', Eval('text(ibm8tofloat(floattoibm8(-118.625)))'));
end;

procedure TTestMathFuncs.RandomStart;
var
  A: string;
begin
  A := Eval('text(frandom)', 'frandom = 5');
  AssertEquals('0.22199317', Copy(A, 1, 10));
  // a float once wrote behind its variable
  AssertTrue(Eval('text(frandom)', 'frandom = 2.5') <> A);
  AssertEquals('the same again', A, Eval('text(frandom)', 'frandom = 5'));
end;

{ TTestFindStreams }

procedure TTestFindStreams.AddModules;
begin
end;

procedure TTestFindStreams.SetUp;

  procedure Write(const Name, Data: string);
  var
    F: TFileStream;
  begin
    F := TFileStream.Create(FDir + Name, fmCreate);
    try
      F.WriteBuffer(Data[1], Length(Data));
    finally
      F.Free;
    end;
  end;

begin
  inherited SetUp;
  FDir := GetTempDir + 'th_streams_test\';
  ForceDirectories(FDir + 'sub');
  Write('plain.txt', 'x');
  Write('two.txt', 'x');
  Write('two.txt:first', '12345');
  Write('two.txt:zweiter', StringOfChar('a', 1234));
  Write('sub\deep.txt', 'x');
  Write('sub\deep.txt:in', '1');
  // folders have streams too
  Write('sub:folder', '12');
  FDialog := TdlgFindADS.Create(nil);
  FDialog.Host := Self;
  FDialog.Position := poDesigned;
  FDialog.SetBounds(-3000, -3000, FDialog.Width, FDialog.Height);
  FDialog.Show;
  FDialog.cbDir.Text := FDir;
  FDialog.cbDirChange(nil);
end;

procedure TTestFindStreams.TearDown;
begin
  FDialog.Free;
  SysUtils.DeleteFile(FDir + 'plain.txt');
  SysUtils.DeleteFile(FDir + 'two.txt');
  SysUtils.DeleteFile(FDir + 'sub\deep.txt');
  RemoveDir(FDir + 'sub');
  RemoveDir(FDir);
  inherited TearDown;
end;

function TTestFindStreams.Found: string;
var
  i: Integer;
  L: TStringList;
begin
  L := TStringList.Create;
  try
    for i := 0 to FDialog.lvStreams.Items.Count - 1 do
      with FDialog.lvStreams.Items[i] do
        L.Add(ExtractRelativePath(FDir, Caption) + ':' + SubItems[0] + '=' +
          StringReplace(SubItems[1], FormatSettings.ThousandSeparator, '', [rfReplaceAll]));
    L.Sort;
    Result := StringReplace(L.Text, #13#10, ' ', [rfReplaceAll]);
  finally
    L.Free;
  end;
end;

// an icon for each kind of file, drawn by the list itself
procedure TTestFindStreams.RowsHaveIcons;
var
  i: Integer;
begin
  FDialog.cbRecurse.Checked := True;
  FDialog.btnFind.Click;
  AssertTrue('rows', FDialog.lvStreams.Items.Count > 2);
  for i := 0 to FDialog.lvStreams.Items.Count - 1 do
    AssertTrue(IntToStr(i), (FDialog.lvStreams.Items[i].ImageIndex >= 0) and
      (FDialog.lvStreams.Items[i].ImageIndex < FDialog.lvStreams.Icons.Count));
  // text files and a folder
  AssertEquals('kinds', 2, FDialog.lvStreams.Icons.Count);
end;

procedure TTestFindStreams.FindsStreams;
begin
  AssertTrue(FDialog.btnFind.Enabled);
  FDialog.cbRecurse.Checked := False;
  FDialog.btnFind.Click;
  AssertEquals('sub:folder=2 two.txt:first=5 two.txt:zweiter=1234 ', Found);
  FDialog.cbRecurse.Checked := True;
  FDialog.btnFind.Click;
  AssertEquals('sub:folder=2 sub\deep.txt:in=1 two.txt:first=5 two.txt:zweiter=1234 ', Found);
  AssertFalse('the counter is gone', FDialog.lbFiles.Visible);
end;

procedure TTestFindStreams.OpensSelected;
var
  i: Integer;
begin
  FDialog.cbRecurse.Checked := False;
  FDialog.btnFind.Click;
  AssertFalse('nothing selected', FDialog.btnOpen.Enabled or FDialog.btnDelete.Enabled);
  for i := 0 to FDialog.lvStreams.Items.Count - 1 do
    FDialog.lvStreams.Items[i].Selected := Pos('two.txt', FDialog.lvStreams.Items[i].Caption) > 0;
  AssertTrue(FDialog.btnOpen.Enabled and FDialog.btnDelete.Enabled);
  AssertFalse('only one can be written', FDialog.btnSave.Enabled);
  FDialog.btnOpen.Click;
  AssertTrue(FOpened.Text, (Pos(FDir + 'two.txt:first', FOpened.Text) > 0) and
    (Pos(FDir + 'two.txt:zweiter', FOpened.Text) > 0));
end;

procedure TTestFindStreams.SavesInOne;
var
  M: TStringStream;
begin
  FDialog.cbRecurse.Checked := False;
  FDialog.btnFind.Click;
  FDialog.lvStreams.Items[0].Selected := True;
  AssertFalse('no editor', FDialog.btnSave.Enabled);
  M := TStringStream.Create('data');
  try
    FCurrent := AddEditor('');
    FCurrent.LoadFromStream(M);
  finally
    M.Free;
  end;
  FDialog.lvStreams.Items[0].Selected := False;
  FDialog.lvStreams.Items[0].Selected := True;
  AssertTrue(FDialog.btnSave.Enabled);
  FAsked := '';
  FDialog.btnSave.Click;
  AssertEquals('saveas ' + FDialog.lvStreams.Items[0].Caption + ':' +
    FDialog.lvStreams.Items[0].SubItems[0] + ' ', FAsked);
end;

procedure TTestFindStreams.FolderHasToExist;
begin
  FDialog.cbDir.Text := FDir + 'missing';
  FDialog.cbDirChange(nil);
  AssertFalse(FDialog.btnFind.Enabled or FDialog.cbRecurse.Enabled);
  FDialog.cbDir.Text := '';
  FDialog.cbDirChange(nil);
  AssertFalse(FDialog.btnFind.Enabled);
  FDialog.cbDir.Text := '  ' + FDir + '  ';
  FDialog.cbDirChange(nil);
  AssertTrue('blanks around it', FDialog.btnFind.Enabled);
end;

{ TTestStringsWindow }

procedure TTestStringsWindow.AddModules;
begin
  FList.Add(TStringsWindow);
end;

function TTestStringsWindow.Shown: TdlgStrings;
var
  F: TForm;
begin
  if not FWindows[0].IsForm() then
    Win(0).SetBounds(-3000, -3000, 600, 440);
  FWindows[0].GetForm(F);
  Result := F as TdlgStrings;
end;

procedure TTestStringsWindow.Call(const Args: array of string);
var
  Act: TAction;
  S: string;
begin
  FArgs.Clear;
  for S in Args do
    FArgs.Add(S);
  Shown;
  Act := TAction.Create(nil);
  try
    FWindows[0].OnExecute(Act);
    FMacro := Act.GetParameterLine;
  finally
    Act.Free;
  end;
end;

procedure FillEditor(E: TTHHexEditorEx; const Data: string);
var
  M: TStringStream;
begin
  M := TStringStream.Create(Data);
  try
    E.LoadFromStream(M);
  finally
    M.Free;
  end;
end;

function TTestStringsWindow.Rows: string;
var
  i: Integer;
  It: TListItem;
begin
  Result := '';
  for i := 0 to Shown.lvFound.Items.Count - 1 do
  begin
    It := Shown.lvFound.Items[i];
    Result := Result + Format('%s:%s:%s ', [It.Caption, It.SubItems[0], It.SubItems[2]]);
  end;
end;

function TTestStringsWindow.Failure(const Args: array of string): string;
begin
  Result := '';
  try
    Call(Args);
  except
    on E: Exception do
      Result := E.Message;
  end;
end;

procedure TTestStringsWindow.InTheMenu;
begin
  AssertEquals('EditExtractStrings:1:EditFindStore ', FMenu);
  CheckDescribed;
end;

procedure TTestStringsWindow.SearchByCommand;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'first'#0'w'#0'i'#0'd'#0'e'#0#0#0'more'#0'end');
  Call(['ascii+utf16']);
  AssertEquals('0x00:0x05:first 0x06:0x08:wide 0x10:0x04:more ', Rows);
  AssertEquals('3 found', Shown.lbCount.Caption);
  AssertEquals('UTF-16', Shown.lvFound.Items[1].SubItems[1]);
  AssertTrue('column', Shown.lvFound.Columns[2].Width > 0);
  Call(['ascii', '3', '', '', '6']);
  AssertEquals(2, Shown.lvFound.Items.Count);
  AssertEquals('only one character set', 0, Shown.lvFound.Columns[2].Width);
  AssertEquals('3', Shown.edMinLength.Text);
end;

procedure TTestStringsWindow.SearchWithTheFields;
var
  F: TdlgStrings;
begin
  F := Shown;
  F.btnSearch.Click;
  AssertEquals('No file is open.', F.ibNotice.Caption);
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'one1'#0'two2'#0'three'#0);
  F.btnSearch.Click;
  AssertFalse('no notice', F.ibNotice.Visible);
  AssertEquals(3, F.lvFound.Items.Count);
  F.cbRange.ItemIndex := 1;
  FCurrent.SelStart := 5;
  F.btnSearch.Click;
  AssertEquals('from the cursor', 2, F.lvFound.Items.Count);
  F.cbRange.ItemIndex := 2;
  F.btnSearch.Click;
  AssertEquals('Nothing is selected.', F.ibNotice.Caption);
  FCurrent.SelStart := 4;
  FCurrent.SelCount := 6;
  F.btnSearch.Click;
  AssertEquals('selection', 1, F.lvFound.Items.Count);
  F.edMinLength.Text := '0';
  F.btnSearch.Click;
  AssertEquals('The minimum length must be a number from 1 on.', F.ibNotice.Caption);
end;

procedure TTestStringsWindow.SelectsInTheEditor;
var
  First: TTHHexEditorEx;
begin
  First := AddEditor('');
  FCurrent := First;
  FillEditor(First, #0#0'text'#0'more');
  Call(['ansi']);
  Shown.lvFound.ItemIndex := 1;
  Shown.lvFound.OnClick(nil);
  AssertEquals(7, First.SelStart);
  AssertEquals(4, First.SelCount);
  AssertEquals('is in front already', -1, FFront);
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'other');
  Shown.lvFound.OnClick(nil);
  AssertEquals('its editor to the front', 0, FFront);
  First.SelStart := 0;
  First.SelCount := 8;
  First.DeleteSelection;
  Shown.lvFound.OnClick(nil);
  AssertEquals('This position is not in the data any more.', Shown.ibNotice.Caption);
end;

procedure TTestStringsWindow.FilterAndSort;
var
  F: TdlgStrings;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'beta.dll'#0'Alpha.DLL'#0'gamma'#0);
  Call(['ansi', '', '', '', '', '', '', '1']);
  F := Shown;
  AssertEquals('Alpha.DLL', F.lvFound.Items[0].SubItems[2]);
  F.edFilter.Text := '.dll';
  F.tmFilter.OnTimer(nil);
  AssertEquals(2, F.lvFound.Items.Count);
  AssertEquals('2 of 3', F.lbCount.Caption);
  F.lvFound.OnColumnClick(nil, F.lvFound.Columns[3]);
  AssertEquals('downwards', 'beta.dll', F.lvFound.Items[0].SubItems[2]);
  F.lvFound.OnColumnClick(nil, F.lvFound.Columns[1]);
  AssertEquals('by the length', 'beta.dll', F.lvFound.Items[0].SubItems[2]);
  F.lvFound.OnColumnClick(nil, F.lvFound.Columns[1]);
  AssertEquals('Alpha.DLL', F.lvFound.Items[0].SubItems[2]);
end;

procedure TTestStringsWindow.GoesOn;
var
  F: TdlgStrings;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'text1'#0'text2'#0'text3'#0'text4'#0'text5');
  Call(['ansi', '', '', '', '6', '22', '2']);
  F := Shown;
  AssertEquals(2, F.lvFound.Items.Count);
  AssertTrue('continue', F.btnContinue.Visible);
  AssertEquals('Stopped after 2 texts.', F.ibNotice.Caption);
  F.btnContinue.Click;
  AssertEquals('text2 to text4 and a part of text5', 4, F.lvFound.Items.Count);
  AssertEquals('text', F.lvFound.Items[3].SubItems[2]);
  F.btnContinue.Click;
  AssertEquals(4, F.lvFound.Items.Count);
  AssertFalse('at the end', F.ibNotice.Visible);
end;

procedure TTestStringsWindow.ListOfItsEditor;
var
  First: TTHHexEditorEx;
begin
  First := AddEditor('');
  FCurrent := First;
  FillEditor(First, 'text');
  Call(['ansi']);
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'other');
  FList.Tell(meEditorChanged, FCurrent);
  AssertFalse('another one', Shown.ibNotice.Visible);
  FList.Tell(meEditorChanged, First);
  AssertTrue('changed', Shown.ibNotice.Visible);
  FList.Tell(meEditorClose, FCurrent);
  AssertEquals(1, Shown.lvFound.Items.Count);
  FList.Tell(meEditorClose, First);
  AssertEquals('closed', 0, Shown.lvFound.Items.Count);
  AssertEquals('', Shown.lbCount.Caption);
  AssertFalse(Shown.ibNotice.Visible);
end;

procedure TTestStringsWindow.WrongParameters;
begin
  AssertEquals('No file is open.', Failure(['ansi']));
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'text');
  AssertEquals('Unknown character set: unicode', Failure(['unicode']));
  AssertEquals('Not a number: many', Failure(['ansi', 'many']));
  AssertEquals('Invalid escape: ?ZZ', Failure(['ansi', '', '?ZZ']));
  AssertEquals('', Failure(['ansi']));
end;

procedure TTestStringsWindow.RecordedInMacros;
var
  L: TStringList;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'text');
  Call(['ANSI', '3', 'abtex', 't', '0', '-1', '10', '1']);
  AssertEquals(' "ansi", 3, "abtex", "t", 0, -1, 10, 1', FMacro);
  L := TStringList.Create;
  try
    StartMacro;
    try
      Shown.btnSearch.Click;
    finally
      StopMacro(L);
    end;
    AssertTrue(L.Text, Pos('!CMD.EditExtractStrings "ansi", 3, "abtex", "t", 0, -1',
      L.Text) > 0);
  finally
    L.Free;
  end;
end;

procedure TTestStringsWindow.SaveAndAddPositions;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'text'#0'm'#$E4'hr'#0'more');
  Call(['ansi', '', 'abcdefghijklmnopqrstuvwxyzä']);
  Shown.miSave.Click;
  AssertEquals(#$EF#$BB#$BF'Position'#9'Length'#9'Text'#13#10 +
    '0x00'#9'0x04'#9'text'#13#10'0x05'#9'0x04'#9'mähr'#13#10'0x0A'#9'0x04'#9'more'#13#10, Saved);
  FAsked := '';
  Shown.lvFound.SelectAll;
  Shown.miAddPositions.Click;
  AssertEquals('0+4 5+4 10+4 ', FAsked);
end;

procedure TTestStringsWindow.LongTextWhole;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, StringOfChar('a', 5000));
  Call(['ansi']);
  Shown.miSave.Click;
  AssertTrue(Pos(StringOfChar('a', 5000), Saved) > 0);
end;

// at the side of the workspace all fields stay inside
// the list keeps only the begin of a long text
procedure TTestStringsWindow.FilterWholeText;
var
  F: TdlgStrings;

  function Filtered(const AText: string): Integer;
  begin
    F.edFilter.Text := AText;
    F.tmFilter.OnTimer(nil);
    Result := F.lvFound.Items.Count;
  end;

begin
  FCurrent := AddEditor('');
  // the second word goes over the end of the first part that is read, the third one is at the end
  FillEditor(FCurrent, 'early' + StringOfChar('x', 3000) + 'password' + StringOfChar('x', $10000 - 3013 - 3) + 'border' +
    StringOfChar('x', $10000) + 'Last'#0'other'#0);
  Call(['ascii']);
  F := Shown;
  AssertEquals('all', 2, F.lvFound.Items.Count);
  AssertEquals('at the begin', 1, Filtered('early'));
  AssertEquals('behind 1000 characters', 1, Filtered('PassWord'));
  AssertEquals('over two parts', 1, Filtered('xborderx'));
  AssertEquals('at the end', 1, Filtered('last'));
  AssertEquals('nowhere', 0, Filtered('lastother'));
  AssertEquals('the other one', 1, Filtered('other'));
  // the data behind are gone by now
  FCurrent.DataSize := 4000;
  AssertEquals('shorter data', 0, Filtered('border'));
  // two bytes for a character
  FillEditor(FCurrent, '');
  FCurrent := AddEditor('');
  FillEditor(FCurrent, StringReplace(StringOfChar('x', $8000 - 2) + 'border' + StringOfChar('x', 100), 'x', 'x'#0, [rfReplaceAll]).
    Replace('border', 'b'#0'o'#0'r'#0'd'#0'e'#0'r'#0));
  F.edFilter.Text := '';
  Call(['utf16']);
  F := Shown;
  AssertEquals('utf-16', 1, Filtered('BORDER'));
end;

procedure TTestStringsWindow.NarrowWindow;
var
  F: TdlgStrings;
  i: Integer;
begin
  F := Shown;
  F.btnMore.Click;
  F.SetBounds(-3000, -3000, 210, 600);
  Application.ProcessMessages;
  for i := 0 to F.ControlCount - 1 do
    if F.Controls[i].Visible then
      AssertTrue(Format('%s %d+%d %d', [F.Controls[i].Name, F.Controls[i].Left, F.Controls[i].Width, F.ClientWidth]), F.Controls[i].Left + F.Controls[i].Width <= F.ClientWidth);
  AssertTrue('one below the other', F.btnSearch.Top > F.cbRange.Top);
  AssertTrue(F.lvFound.Top + F.lvFound.Height <= F.ClientHeight);
end;

// what was found until then stays, and there is nothing to go on with
procedure TTestStringsWindow.CancelKeepsFound;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'start'#0 + StringOfChar(#0, 8000000) + 'at the end');
  FCancelAt := 20;
  Call(['ansi']);
  AssertEquals('start', Shown.lvFound.Items[0].SubItems[2]);
  AssertEquals(1, Shown.lvFound.Items.Count);
  AssertEquals('Cancelled. These are the texts found so far.', Shown.ibNotice.Caption);
  AssertFalse('no continue', Shown.btnContinue.Visible);
  FCancelAt := 0;
  Shown.btnSearch.Click;
  AssertEquals('the next search is complete', 2, Shown.lvFound.Items.Count);
  AssertFalse(Shown.ibNotice.Visible);
end;

procedure TTestStringsWindow.KeysInTheFields;
var
  F: TdlgStrings;
  Key: Word;
begin
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'alpha'#0'beta'#0'gamma'#0);
  F := Shown;
  F.Show;
  Key := VK_RETURN;
  F.edMinLength.OnKeyDown(F.edMinLength, Key, []);
  AssertEquals('Enter searches', 3, F.lvFound.Items.Count);
  AssertEquals('Enter is used up', 0, Key);
  F.edFilter.Text := 'm';
  AssertEquals('not on every key', 3, F.lvFound.Items.Count);
  Key := VK_DOWN;
  F.edFilter.OnKeyDown(F.edFilter, Key, []);
  AssertEquals('at once', 1, F.lvFound.Items.Count);
  AssertEquals('into the list', 0, F.lvFound.ItemIndex);
  AssertEquals('selected in the editor', 11, FCurrent.SelStart);
  F.edFilter.Text := 'no such text';
  Key := VK_RETURN;
  F.edFilter.OnKeyDown(F.edFilter, Key, []);
  AssertEquals(0, F.lvFound.Items.Count);
  F.edFilter.Text := '';
  F.tmFilter.OnTimer(nil);
  Key := Ord('A');
  F.lvFound.OnKeyDown(F.lvFound, Key, [ssCtrl]);
  AssertEquals('all', 3, F.lvFound.SelCount);
end;

procedure TTestStringsWindow.MenuAndCopies;
var
  F: TdlgStrings;
  Before: string;
begin
  F := Shown;
  F.pmFound.OnPopup(nil);
  AssertFalse('nothing to copy', F.miCopyText.Enabled or F.miCopyRows.Enabled or F.miAddPositions.Enabled);
  AssertFalse('nothing to save', F.miSave.Enabled);
  FCurrent := AddEditor('');
  FillEditor(FCurrent, 'alpha'#0 + StringOfChar('b', 3000));
  Call(['ansi']);
  F.pmFound.OnPopup(nil);
  AssertTrue('save without selection', F.miSave.Enabled and not F.miCopyText.Enabled);
  Before := ClipText;
  try
    F.lvFound.ItemIndex := 0;
    F.pmFound.OnPopup(nil);
    AssertTrue(F.miCopyText.Enabled and F.miCopyRows.Enabled and F.miAddPositions.Enabled);
    F.miCopyText.Click;
    AssertEquals('one without an end of line', 'alpha', ClipText);
    F.miCopyRows.Click;
    AssertEquals('0x00'#9'0x05'#9'alpha'#13#10, ClipText);
    F.lvFound.SelectAll;
    F.miCopyText.Click;
    AssertEquals('the whole texts', 'alpha'#13#10 + StringOfChar('b', 3000) + #13#10, ClipText);
  finally
    SetClipText(Before);
  end;
end;

procedure TTestStringsWindow.OptionsAreKept;
var
  Scope: TConfigScope;
  F: TdlgStrings;
begin
  // in memory only
  UseSettings(GetTempDir + 'th_strings_test.json', Scope);
  try
    F := Shown;
    F.cbCharset.ItemIndex := 5;
    F.edMinLength.Text := '9';
    F.cbRange.ItemIndex := 1;
    F.edChars.Text := 'a?X0041';
    F.edStartChars.Text := 'a';
    F.btnMore.Expanded := True;
    FList.SaveSettings;
    F.cbCharset.ItemIndex := 0;
    F.edMinLength.Text := '';
    F.cbRange.ItemIndex := 0;
    F.edChars.Text := '';
    F.edStartChars.Text := '';
    F.btnMore.Expanded := False;
    FList.LoadSettings;
    AssertEquals('DOS', F.cbCharset.Text);
    AssertEquals('9', F.edMinLength.Text);
    AssertEquals(1, F.cbRange.ItemIndex);
    AssertEquals('a?X0041', F.edChars.Text);
    AssertEquals('a', F.edStartChars.Text);
    AssertTrue('open again', F.btnMore.Expanded and F.edChars.Visible);
  finally
    EndSettings(Scope);
  end;
end;

{ TTestMenuLines }

procedure TTestMenuLines.OneLineBetweenItems;
var
  Root, Item: TMenuItem;
  Seed, Round, i, Count: Integer;
  Got, Want, All: string;
  Line, Any: Boolean;
begin
  Root := TMenuItem.Create(nil);
  try
    for Seed := 1 to 2000 do
    begin
      RandSeed := Seed;
      Root.Clear;
      Count := Random(9);
      for i := 1 to Count do
      begin
        Item := TMenuItem.Create(Root);
        if Random(2) = 0 then
          Item.Caption := cLineCaption
        else
          Item.Caption := 'x';
        Root.Add(Item);
      end;
      // the items are hidden and shown again, as before every menu opened
      for Round := 1 to 3 do
      begin
        All := '';
        Want := '';
        Line := False;
        Any := False;
        for i := 0 to Root.Count - 1 do
        begin
          Item := Root[i];
          if Item.IsLine then
          begin
            Line := True;
            All := All + '-';
            Continue;
          end;
          Item.Visible := Random(3) > 0;
          if not Item.Visible then
          begin
            All := All + 'h';
            Continue;
          end;
          All := All + 'x';
          if Line and Any then
            Want := Want + '-';
          Want := Want + 'x';
          Line := False;
          Any := True;
        end;
        Root.RethinkLines;
        Got := '';
        for i := 0 to Root.Count - 1 do
          if Root[i].Visible then
            if Root[i].IsLine then
              Got := Got + '-'
            else
              Got := Got + 'x';
        AssertEquals(Format('%d/%d %s', [Seed, Round, All]), Want, Got);
      end;
    end;
  finally
    Root.Free;
  end;
end;

{ TTestColorLayers }

// parts in any order give the same as painting them one after the other
procedure TTestColorLayers.SameAsPainting;
const
  SIZE = 60;
var
  L: TColorLayer;
  P: TColorPart;
  Paint: array[0..SIZE - 1] of TColor;
  Round, i, k: Integer;
  F, B: TColor;
  Bold: Boolean;
begin
  RandSeed := 25;
  for Round := 1 to 300 do
  begin
    L := TColorLayer.Create;
    try
      for i := 0 to SIZE - 1 do
        Paint[i] := 0;
      for i := 1 to 25 do
      begin
        P := Default(TColorPart);
        P.Start := Random(SIZE);
        P.Stop := P.Start + Random(SIZE - P.Start + 1);
        P.Back := ValueLayerColor(i);
        L.Add(P);
        for k := P.Start to P.Stop - 1 do
          Paint[k] := i;
        for k := 0 to SIZE - 1 do
        begin
          F := 0;
          B := 0;
          Bold := False;
          L.GetColors(k, F, B, Bold);
          if B <> Paint[k] then
            Fail(Format('round %d, part %d, byte %d: %d, not %d', [Round, i, k, B, Paint[k]]));
        end;
      end;
      L.Clear;
      B := 5;
      AssertFalse(L.GetColors(3, F, B, Bold));
    finally
      L.Free;
    end;
  end;
end;

// on both backgrounds the text has a contrast of 4.5, and no color is like another
procedure TTestColorLayers.Names;
const
  BACKS: array[0..1] of TColor = ($FFFFFF, $1E1E1E);
  TEXTS: array[0..1] of TColor = ($000000, $E6E6E6);

  function Lum(C: TColor): Double;

    function Part(V: Integer): Double;
    begin
      Result := (V and $FF) / 255;
      if Result <= 0.03928 then
        Result := Result / 12.92
      else
        Result := Exp(Ln((Result + 0.055) / 1.055) * 2.4);
    end;

  begin
    Result := 0.2126 * Part(C) + 0.7152 * Part(C shr 8) + 0.0722 * Part(C shr 16);
  end;

  function Contrast(A, B: TColor): Double;
  var
    X, Y: Double;
  begin
    X := Lum(A) + 0.05;
    Y := Lum(B) + 0.05;
    if X > Y then
      Result := X / Y
    else
      Result := Y / X;
  end;

var
  L: TColorLayer;
  P: TColorPart;
  Name: string;
  t: Integer;
  F, B: TColor;
  Bold: Boolean;
  Seen: TStringList;
begin
  Seen := TStringList.Create;
  L := TColorLayer.Create;
  try
    for Name in LAYER_COLOR_NAMES do
      for t := 0 to 1 do
      begin
        P := Default(TColorPart);
        P.Stop := 1;
        AssertTrue(NamedLayerColor(UpperCase(Name), P.Back));
        L.Add(P);
        F := TEXTS[t];
        B := BACKS[t];
        L.GetColors(0, F, B, Bold);
        AssertTrue(Format('%s %d: %.1f', [Name, t, Contrast(F, B)]), Contrast(F, B) >= 4.5);
        AssertTrue(Name, Seen.IndexOf(IntToStr(B)) < 0);
        Seen.Add(IntToStr(B));
        P.Back := Default(TLayerColor);
        AssertTrue(NamedLayerColor(Name, P.Fore));
        L.Add(P);
        F := TEXTS[t];
        B := BACKS[t];
        L.GetColors(0, F, B, Bold);
        AssertEquals(BACKS[t], B);
        AssertTrue(Format('text %s %d: %.1f', [Name, t, Contrast(F, B)]), Contrast(F, B) >= 4.5);
      end;
    AssertFalse(NamedLayerColor('pink', P.Back));
  finally
    L.Free;
    Seen.Free;
  end;
end;

{ TTestScriptEvents }

const
  ALL_EVENTS = 'option event, "open, selection, theme"'#13#10;
  TELL_IT = 'var x byte'#13#10'x = TELL(PARAMS(0))'#13#10;

procedure TTestScriptEvents.AddModules;
begin
  FList.Add(TScriptForms);
  FList.Add(TScriptEvents);
end;

procedure TTestScriptEvents.SetUp;
begin
  FScripts := TStringList.Create;
  inherited SetUp;
  UseSettings(GetTempDir + 'th_events_test.json', FScope);
  _SetScriptEvents := SetEvents;
  FLog := GetTempDir + 'th_events_test.log';
  SysUtils.DeleteFile(FLog);
  SCRIPT_LOG := FLog;
  FTold := '';
  FDo := doNothing;
  FCurrent := AddEditor('');
  FillEditor(FCurrent, StringOfChar('x', 100));
end;

procedure TTestScriptEvents.TearDown;
var
  S: string;
begin
  _SetScriptEvents := nil;
  SCRIPT_LOG := '';
  SysUtils.DeleteFile(FLog);
  EndSettings(FScope);
  inherited TearDown;
  for S in FScripts do
    SysUtils.DeleteFile(ScriptsFolder + S);
  FScripts.Free;
end;

// the function TELL of the scripts, does what FDo says
procedure TTestScriptEvents.Tell(Sender: TCustomPlugin; const Args: TPluginVars;
  var AVar: TPluginVar);
var
  Position: Int64;
  Done: Cardinal;
begin
  FTold := FTold + Sender.TextVarValue(Args[0]) + ' ';
  AVar.Kind := vkByte;
  case FDo of
    doMove:
      begin
        FCurrent.SelStart := FCurrent.SelStart + 1;
        FList.Tell(meSelectionChanged, FCurrent);
      end;
    doWrite:
      begin
        Position := 3;
        EditorFileWrite(Sender, FCurrent, Position, PChar('ab')^, 2, Done);
        EditorFileWrite(Sender, FCurrent, Position, PChar('cd')^, 2, Done);
      end;
    doDll:
      PermitCheck(ceLoadDll, 'x.dll');
    doFile:
      PermitCheck(ceFileWrite, 'c:\temp\x');
    doFail:
      raise Exception.Create('broken');
    doOpen:
      begin
        FList.Tell(meEditorOpened, FCurrent);
        FList.Tell(meTheme);
      end;
    doSwitchOff:
      ScriptEvents.Files := Default(TScriptFiles);
  end;
end;

function TTestScriptEvents.Messages: Integer;
var
  S: string;
begin
  Result := 0;
  if FileExists(FLog) then
    for S in ReadFileToString(FLog).Split([LineEnding]) do
      if Pos('ERROR: ', S) = 1 then
        Inc(Result);
end;

procedure TTestScriptEvents.SetEvents(Plugin: TCustomPlugin);
begin
  FList.AddFunctions(Plugin);
  Plugin.AddExtFunc('TELL', 1, 1, vkByte, Tell, nil, [ceCompute]);
end;

// Age: seconds in the past
procedure TTestScriptEvents.AddScript(const Name, Text: string; Age: Integer);
begin
  ForceDirectories(ScriptsFolder);
  if Pos(':', Name) = 0 then
    FScripts.Add(Name);
  WriteAll(ScriptsFolder + Name, Text);
  if Age > 0 then
    FileSetDate(ScriptsFolder + Name, DateTimeToFileDate(Now - Age / SecsPerDay));
end;

procedure TTestScriptEvents.SwitchOn(const Names: string);
var
  F: TScriptFiles;
begin
  F.Names := Names;
  ScriptEvents.Files := F;
  // a new one is told about the open window
  Told;
end;

function TTestScriptEvents.Told: string;
begin
  ScriptEvents.Tick(nil);
  Result := Trim(FTold);
  FTold := '';
end;

procedure TTestScriptEvents.EachEvent;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  AddScript('th_ev2.ths', 'option event, "theme"'#13#10'var x byte'#13#10'x = TELL(PARAMS(1))'#13#10);
  SwitchOn('th_ev1.ths|th_ev2.ths');
  FList.Tell(meEditorOpened, FCurrent);
  AssertEquals('not at once', '', FTold);
  AssertEquals('open', Told);
  AssertEquals('once', '', Told);
  FCurrent.SelStart := 5;
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('selection', Told);
  FList.Tell(meTheme);
  AssertEquals('theme light', Told);
  FList.Tell(meEditorChanged, FCurrent);
  AssertEquals('', Told);
end;

procedure TTestScriptEvents.StartOfTheProgram;
begin
  AddScript('th_ev1.ths', 'option event, "start, end"'#13#10 + TELL_IT);
  AddScript('th_ev2.ths', 'option event, "start"'#13#10'var x byte'#13#10'x = TELL("second")'#13#10);
  SwitchOn('th_ev1.ths|th_ev2.ths');
  AssertEquals('only at the start', '', Told);
  FList.Tell(meStarted);
  AssertEquals('like the others', '', FTold);
  AssertEquals('start second', Told);
end;

// they are for the event "open", other things a script does are not
procedure TTestScriptEvents.StartOpensFiles;
begin
  AddScript('th_ev1.ths', 'option event, "start, open, theme"'#13#10 + TELL_IT);
  SwitchOn('th_ev1.ths');
  Told;
  FDo := doOpen;
  FList.Tell(meStarted);
  AssertEquals('start open', Told);
  FList.Tell(meTheme);
  AssertEquals('not from another event', 'theme', Told);
end;

procedure TTestScriptEvents.EndAtOnce;
begin
  AddScript('th_ev1.ths', 'option event, "end"'#13#10 + TELL_IT);
  AddScript('th_ev2.ths', 'option event, "end, theme"'#13#10 + TELL_IT);
  SwitchOn('th_ev1.ths|th_ev2.ths');
  FList.Tell(meTheme);
  FList.Tell(meEnding);
  AssertEquals('end end ', FTold);
  FTold := '';
  AssertEquals('nothing after it', '', Told);
end;

// the user is told, the others run
procedure TTestScriptEvents.EndOfABrokenOne;
var
  Shown: Integer;
begin
  AddScript('th_ev1.ths', 'option event, "end"'#13#10'error 1, "boom"'#13#10);
  AddScript('th_ev2.ths', 'option event, "end"'#13#10 + TELL_IT);
  SwitchOn('th_ev1.ths|th_ev2.ths');
  Shown := Messages;
  FList.Tell(meEnding);
  AssertEquals('end ', FTold);
  AssertEquals(Shown + 1, Messages);
end;

procedure TTestScriptEvents.BackToTheFront;
var
  First, Second: TTHHexEditorEx;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  First := FCurrent;
  Second := AddEditor('');
  FCurrent := Second;
  FList.Tell(meEditorOpened, First);
  FList.Tell(meEditorOpened, Second);
  FCurrent := First;
  AssertEquals('open open', Told);
  AssertTrue(FCurrent = First);
end;

procedure TTestScriptEvents.OnlySwitchedOn;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  FList.Tell(meTheme);
  AssertEquals('off', '', Told);
  SwitchOn('gone.ths');
  FList.Tell(meTheme);
  AssertEquals('gone', '', Told);
  SwitchOn('gone.ths|th_ev1.ths');
  FList.Tell(meTheme);
  AssertEquals('on', 'theme', Told);
  SwitchOn('');
  FList.Tell(meTheme);
  AssertEquals('off again', '', Told);
end;

procedure TTestScriptEvents.CursorOnceAtRest;
var
  i: Integer;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  for i := 1 to 10 do
  begin
    FCurrent.SelStart := i;
    FList.Tell(meSelectionChanged, FCurrent);
  end;
  AssertEquals('selection', Told);
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('has not moved', '', Told);
end;

procedure TTestScriptEvents.CursorMovedByScript;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  FDo := doMove;
  FCurrent.SelStart := 5;
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('selection', Told);
  AssertEquals(6, FCurrent.SelStart);
  // the editor reports it later, from the message loop
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('', Told);
  FCurrent.SelStart := 9;
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('selection', Told);
end;

// an opened window comes to the front, a cursor counts only in the active one
procedure TTestScriptEvents.OtherWindows;
var
  First, Second: TTHHexEditorEx;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  First := FCurrent;
  Second := AddEditor('');
  FList.Tell(meSelectionChanged, Second);
  AssertEquals('', Told);
  FList.Tell(meEditorOpened, Second);
  AssertEquals('open', Told);
  AssertTrue(FCurrent = Second);
  FList.Tell(meEditorOpened, First);
  FList.Tell(meEditorClose, First);
  AssertEquals('closed before', '', Told);
  AssertTrue(FCurrent = Second);
end;

procedure TTestScriptEvents.WaitsWhileBusy;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  FList.Tell(meTheme);
  BusyBegin;
  try
    AssertEquals('', Told);
  finally
    BusyEnd;
  end;
  AssertEquals('theme', Told);
end;

// also a dll, that a script of the user has to ask for
procedure TTestScriptEvents.NeverAsks;
var
  Shown: Integer;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  Shown := Messages;
  FDo := doFile;
  FList.Tell(meTheme);
  AssertEquals('theme', Told);
  FList.Tell(meTheme);
  AssertEquals('may write a file', 'theme', Told);
  AssertEquals(Shown, Messages);
  FDo := doDll;
  FList.Tell(meTheme);
  AssertEquals('theme', Told);
  AssertEquals('only the message', Shown + 1, Messages);
  FDo := doNothing;
  FList.Tell(meTheme);
  AssertEquals('off now', '', Told);
end;

procedure TTestScriptEvents.NotForTheAi;
var
  Depth, Shown: Integer;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  Shown := Messages;
  FDo := doFile;
  Depth := RunBegin(akAi, 'select');
  try
    FCurrent.SelStart := 7;
    FList.Tell(meSelectionChanged, FCurrent);
  finally
    RunEnd(Depth);
  end;
  // the user is there as well: it stays with the stricter one
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('selection', Told);
  AssertEquals('no message', Shown, Messages);
  FCurrent.SelStart := 8;
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('still on for the user', 'selection', Told);
  AssertEquals(Shown, Messages);
end;

procedure TTestScriptEvents.FailedStaysOff;
var
  Shown: Integer;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT, 100);
  SwitchOn('th_ev1.ths');
  Shown := Messages;
  FDo := doFail;
  FList.Tell(meTheme);
  AssertEquals('theme', Told);
  AssertEquals('one message', Shown + 1, Messages);
  FList.Tell(meTheme);
  AssertEquals('', Told);
  AssertEquals('one message', Shown + 1, Messages);
  AssertFalse(ProgramBusy);
  // changed, and does not compile
  AddScript('th_ev1.ths', ALL_EVENTS + 'nonsense here'#13#10, 50);
  FList.Tell(meTheme);
  AssertEquals('', Told);
  AssertEquals(Shown + 2, Messages);
  FDo := doNothing;
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  FList.Tell(meTheme);
  AssertEquals('changed', 'theme', Told);
end;

procedure TTestScriptEvents.OneUndoStep;
var
  Before: string;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  Before := FCurrent.AsText;
  FDo := doWrite;
  FList.Tell(meEditorOpened, FCurrent);
  AssertEquals('open', Told);
  AssertEquals('abcd', Copy(FCurrent.AsText, 4, 4));
  AssertTrue(FCurrent.CanUndo);
  FCurrent.Undo;
  AssertEquals(Before, FCurrent.AsText);
  AssertFalse('one step', FCurrent.CanUndo);
end;

procedure TTestScriptEvents.ReadingKeepsRedo;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  FDo := doWrite;
  FList.Tell(meEditorOpened, FCurrent);
  Told;
  FCurrent.Undo;
  AssertTrue(FCurrent.CanRedo);
  FDo := doNothing;
  FCurrent.SelStart := 20;
  FList.Tell(meSelectionChanged, FCurrent);
  AssertEquals('selection', Told);
  AssertTrue(FCurrent.CanRedo);
end;

procedure TTestScriptEvents.NotFromTheInternet;
var
  Shown: Integer;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT, 100);
  SwitchOn('th_ev1.ths');
  Shown := Messages;
  FList.Tell(meTheme);
  AssertEquals('theme', Told);
  // also when it is compiled already
  AddScript('th_ev1.ths:Zone.Identifier', '[ZoneTransfer]'#13#10'ZoneId=3'#13#10);
  FileSetDate(ScriptsFolder + 'th_ev1.ths', DateTimeToFileDate(Now - 100 / SecsPerDay));
  FList.Tell(meTheme);
  AssertEquals('', Told);
  AssertEquals(Shown + 1, Messages);
end;

procedure TTestScriptEvents.NotInMacros;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  SwitchOn('th_ev1.ths');
  FList.Tell(meTheme);
  AssertEquals('theme', Told);
  AssertFalse(IsMacroPaused);
end;

procedure TTestScriptEvents.FilesAreKept;
begin
  SwitchOn('a.ths|sub\b.ths');
  FList.SaveSettings;
  SwitchOn('');
  FList.LoadSettings;
  AssertEquals('a.ths|sub\b.ths', ScriptEvents.Files.Names);
end;

procedure TTestScriptEvents.NewOneAtOnce;
var
  F: TScriptFiles;
begin
  AddScript('th_ev1.ths', ALL_EVENTS + TELL_IT);
  AddScript('th_ev2.ths', 'option event, "open"'#13#10'var x byte'#13#10'x = TELL("second")'#13#10);
  F.Names := 'th_ev1.ths';
  ScriptEvents.Files := F;
  AssertEquals('open', Told);
  F.Names := 'th_ev1.ths|th_ev2.ths';
  ScriptEvents.Files := F;
  AssertEquals('only the new one', 'second', Told);
  ScriptEvents.Files := F;
  AssertEquals('', Told);
end;

procedure TTestScriptEvents.DataChange;
begin
  AddScript('th_ev1.ths', 'option event, "change"'#13#10 + TELL_IT);
  SwitchOn('th_ev1.ths');
  FDo := doWrite;
  FList.Tell(meEditorChanged, FCurrent);
  FList.Tell(meEditorChanged, FCurrent);
  AssertEquals('change', Told);
  AssertEquals('its own changes', '', Told);
end;

function TTestScriptEvents.Colored(Editor: TTHHexEditorEx; Count: Integer): string;
var
  i: Integer;
  F, B: TColor;
  Bold: Boolean;
begin
  Result := '';
  for i := 0 to Count - 1 do
  begin
    F := clBlack;
    B := clWhite;
    Bold := False;
    FHighlighter(Editor, F, B, Bold, nil, i, 100, True);
    if B = clWhite then
      Result := Result + '.'
    else if B = TColor($010203) then
      Result := Result + 'n'
    // the names keep most of what is there
    else if (B and $FF > 150) and (B shr 8 and $FF > 150) and (B shr 16 and $FF > 150) then
      Result := Result + 'c'
    else
      Result := Result + '?';
    if Bold then
      Result[Length(Result)] := UpCase(Result[Length(Result)]);
    if F <> clBlack then
      Result := Result + '*';
  end;
end;

procedure TTestScriptEvents.Colors;
begin
  AddScript('th_ev1.ths', 'option event, "open"'#13#10'var x byte'#13#10 +
    'COLOR_ADD(1, 5, "red")'#13#10'x = COLOR_ADD(2, 2, 0x010203, "", 1)'#13#10 +
    'COLOR_ADD(7, 1, "", 0x0000FF)'#13#10'x = COLOR_ADD(98, 50, "blue")'#13#10 +
    'x = COLOR_ADD(100, 1, "blue") + COLOR_ADD(-1, 5, "blue") + COLOR_ADD(9, 0, "blue")'#13#10 +
    'x = TELL(dec(x))'#13#10);
  SwitchOn('th_ev1.ths');
  AssertEquals('.cNNcc..*..', Colored(FCurrent, 10));
  AssertEquals('cc', Copy(Colored(FCurrent, 100), 100, 2));
  AssertEquals('other window', '...', Colored(AddEditor(''), 3));
  FList.Tell(meEditorOpened, FCurrent);
  AssertEquals('nothing outside of the data', '0', Told);
end;

procedure TTestScriptEvents.ColorsGo;
const
  RED = 'option event, "open, change"'#13#10'var x byte'#13#10'if PARAMS(0) == "open"'#13#10 +
    'COLOR_ADD(0, 2, "red")'#13#10'else'#13#10'COLOR_CLEAR()'#13#10'endif'#13#10;
begin
  AddScript('th_ev1.ths', RED, 100);
  AddScript('th_ev2.ths', 'option event, "open"'#13#10'var x byte'#13#10'COLOR_ADD(3, 1, "green")'#13#10);
  SwitchOn('th_ev1.ths|th_ev2.ths');
  AssertEquals('cc.c', Colored(FCurrent, 4));
  FList.Tell(meEditorChanged, FCurrent);
  Told;
  AssertEquals('cleared, only its own', '...c', Colored(FCurrent, 4));
  FList.Tell(meEditorOpened, FCurrent);
  Told;
  AssertEquals('cc.c', Colored(FCurrent, 4));
  SwitchOn('th_ev1.ths');
  AssertEquals('one switched off', 'cc..', Colored(FCurrent, 4));
  AddScript('th_ev1.ths', RED + 'nonsense here'#13#10);
  FList.Tell(meEditorChanged, FCurrent);
  Told;
  AssertEquals('failed', '....', Colored(FCurrent, 4));
end;

procedure TTestScriptEvents.ColorsNotForOthers;
var
  P: TScript;
  Error: string;
begin
  Error := '';
  P := TScript.Create;
  try
    FList.AddFunctions(P);
    P.LoadFromString('var x byte'#13#10'COLOR_ADD(0, 1, "red")'#13#10, 'other');
    try
      P.Run;
    except
      on E: Exception do
        Error := E.Message;
    end;
  finally
    P.Free;
  end;
  AssertTrue(Error, Pos('OPTION EVENT', Error) > 0);
  AssertEquals('.', Colored(FCurrent, 1));
end;

const
  WINDOW_SCRIPT = 'option window, "My window"'#13#10'option event, "open"'#13#10 +
    'var x byte'#13#10'x = TELL(PARAMS(0) + dec(GUIEXISTS("window") != 0))'#13#10 +
    'if PARAMS(0) == "window"'#13#10 +
    'GUICREATE("BUTTON", "window.b", "CAPTION", "go", "ONCLICK", "clicked")'#13#10 +
    'endif'#13#10'end'#13#10'@@clicked'#13#10'x = TELL("click")'#13#10;

function TTestScriptEvents.ShowWindow: TScriptWindow;
var
  F: TForm;
begin
  AssertEquals('has a command', 1, Length(FItems));
  FItems[0].Window.GetForm(F);
  Result := F as TScriptWindow;
  Result.Position := poDesigned;
  Result.SetBounds(-3000, -3000, 300, 200);
  Result.Visible := True;
end;

procedure TTestScriptEvents.WindowFilledOnce;
var
  W: TScriptWindow;
begin
  AddScript('th_ev1.ths', WINDOW_SCRIPT);
  SwitchOn('th_ev1.ths');
  FList.Tell(meEditorOpened, FCurrent);
  AssertEquals('before it is there', 'open0', Told);
  W := ShowWindow;
  AssertEquals('My window', W.Caption);
  AssertEquals('not at once', '', FTold);
  AssertEquals('window1', Told);
  AssertEquals(1, W.Body.ControlCount);
  AssertTrue('visible', W.Body.Visible);
  FList.Tell(meEditorOpened, FCurrent);
  AssertEquals('open1', Told);
  W.Visible := False;
  W.Visible := True;
  AssertEquals('kept', '', Told);
  AssertEquals(1, W.Body.ControlCount);
end;

procedure TTestScriptEvents.WindowCallsScript;
var
  W: TScriptWindow;
begin
  AddScript('th_ev1.ths', WINDOW_SCRIPT);
  SwitchOn('th_ev1.ths');
  W := ShowWindow;
  Told;
  (W.Body.Controls[0] as TScriptButton).Click;
  AssertEquals('click', Told);
end;

// neither its place nor its end is up to the script
procedure TTestScriptEvents.WindowPlaceIsTheUsers;
const
  WRONG: array[0..4] of string = ('GUISETPROP("window", "LEFT", 5)',
    'GUISETPROP("window", "VISIBLE", 0)', 'GUISETPROP("window", "ALIGN", 0)',
    'GUIDESTROY("window")', 'x = GUISHOWMODAL("window")');
var
  W: TScriptWindow;
  S: string;
  Shown: Integer;
begin
  AddScript('th_ev1.ths', 'option window, "A"'#13#10 +
    'GUISETPROP("window", "CAPTION", "Other")'#13#10, 1000);
  SwitchOn('th_ev1.ths');
  W := ShowWindow;
  Told;
  AssertEquals('Other', W.Caption);
  AssertEquals(-3000, W.Left);
  for S in WRONG do
  begin
    Shown := Messages;
    AddScript('th_ev1.ths', 'option window, "A"'#13#10'var x sigqword'#13#10 + S + #13#10,
      900 - 100 * Length(S) div 10);
    FList.Tell(meTheme);
    W.Visible := False;
    W.Visible := True;
    Told;
    Told;
    AssertEquals(S, Shown + 1, Messages);
    AssertTrue(S, W.Body = nil);
    AssertEquals(S, -3000, W.Left);
  end;
end;

procedure TTestScriptEvents.WindowOfChangedScript;
var
  W: TScriptWindow;
begin
  AddScript('th_ev1.ths', WINDOW_SCRIPT, 100);
  SwitchOn('th_ev1.ths');
  W := ShowWindow;
  AssertEquals('window1', Told);
  AddScript('th_ev1.ths', StringReplace(WINDOW_SCRIPT, 'My window', 'New', []), 50);
  FList.Tell(meEditorOpened, FCurrent);
  // the old content is gone, then it is filled again
  AssertEquals('open0 window1', Told);
  AssertEquals('New', W.Caption);
  AssertEquals('New', FItems[0].Caption);
  AssertEquals(1, W.Body.ControlCount);
  AddScript('th_ev1.ths', 'option event, "open"'#13#10);
  FList.Tell(meEditorOpened, FCurrent);
  Told;
  AssertEquals('has none now', 0, Length(FItems));
end;

procedure TTestScriptEvents.WindowFails;
var
  W: TScriptWindow;
  Shown: Integer;
begin
  AddScript('th_ev1.ths', WINDOW_SCRIPT);
  SwitchOn('th_ev1.ths');
  Shown := Messages;
  FDo := doFail;
  W := ShowWindow;
  Told;
  AssertEquals(Shown + 1, Messages);
  AssertTrue('stays empty', W.Body = nil);
  W.Visible := False;
  W.Visible := True;
  AssertEquals('off', '', Told);
  // switched on again
  FDo := doNothing;
  SwitchOn('th_ev1.ths');
  W.Visible := False;
  W.Visible := True;
  AssertEquals('window1', Told);
end;

// "window" is for each script its own
procedure TTestScriptEvents.WindowOfEachScript;
var
  F: TForm;
begin
  AddScript('th_ev1.ths', WINDOW_SCRIPT);
  AddScript('th_ev2.ths', 'option window, "Second"'#13#10'option event, "open"'#13#10 +
    'var x byte'#13#10'x = TELL("second" + dec(GUIEXISTS("window.b") != 0))'#13#10);
  SwitchOn('th_ev1.ths|th_ev2.ths');
  AssertEquals(2, Length(FItems));
  AssertTrue(FItems[0].Key <> FItems[1].Key);
  FItems[0].Window.GetForm(F);
  F.Position := poDesigned;
  F.SetBounds(-3000, -3000, 300, 200);
  F.Visible := True;
  AssertEquals('window1', Told);
  AssertFalse(FItems[1].Window.IsForm());
  FList.Tell(meEditorOpened, FCurrent);
  AssertEquals('open1 second0', Told);
end;

procedure TTestScriptEvents.WindowMenu;
begin
  AddScript('th_ev1.ths', WINDOW_SCRIPT);
  AssertEquals(0, Length(FItems));
  SwitchOn('th_ev1.ths');
  AssertEquals('scriptevents:' + IntToStr(Ord(mpBelow)) + ':ToolsValueEditor', LowerCase(Copy(FList2, 1, 13)) +
    Copy(FList2, 14, MaxInt));
  AssertEquals('My window', FItems[0].Caption);
  AssertEquals('switched on by the user: shown', 1,
    LoadOptionInt(FItems[0].Window.Section, FItems[0].Window.Shown, 0));
  ShowWindow;
  Told;
  SwitchOn('');
  AssertEquals(0, Length(FItems));
end;

// the script opens the settings, and the user switches it off there
procedure TTestScriptEvents.SwitchedOffByItself;
var
  W: TScriptWindow;
begin
  AddScript('th_ev1.ths', WINDOW_SCRIPT);
  SwitchOn('th_ev1.ths');
  W := ShowWindow;
  Told;
  FDo := doSwitchOff;
  (W.Body.Controls[0] as TScriptButton).Click;
  AssertEquals('taken', '', ScriptEvents.Files.Names);
  AssertEquals('still there, it runs', 1, Length(FItems));
  AssertEquals('click', Told);
  AssertEquals('gone', 0, Length(FItems));
  // by an event
  FDo := doNothing;
  SwitchOn('th_ev1.ths');
  FDo := doSwitchOff;
  FList.Tell(meEditorOpened, FCurrent);
  AssertEquals('open0', Told);
  AssertEquals(1, Length(FItems));
  Told;
  AssertEquals(0, Length(FItems));
end;

// the settings are applied while a script has done something
procedure TTestScriptEvents.ScriptsThatStay;
begin
  AddScript('th_ev1.ths', 'option event, "open"'#13#10'COLOR_ADD(0, 2, "red")'#13#10);
  AddScript('th_ev2.ths', 'option event, "open"'#13#10'var x byte'#13#10);
  SwitchOn('th_ev1.ths');
  AssertEquals('cc.', Colored(FCurrent, 3));
  SwitchOn('th_ev1.ths|th_ev2.ths');
  FList.Tell(meTheme);
  Told;
  AssertEquals('cc.', Colored(FCurrent, 3));
end;

initialization
  RegisterTests([TTestModuleMenus, TTestChangingMenus, TTestScriptEvents, TTestFileMenus, TTestFindStreams, TTestStringsWindow, TTestColorLayers, TTestHighlights, TTestMathFuncs, TTestMenuLines]);

end.
