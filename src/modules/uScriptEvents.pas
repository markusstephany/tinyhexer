(*
  Tiny Hexer - module: scripts that run automatically on events (OPTION EVENT)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the user switches each script on in the settings. it runs a moment after the
  event, when the program is not busy: a script may close the window it is told
  about, and a moving cursor tells once when it rests. only the end of the
  program does not wait: the scripts have run before it closes the files.

  it acts as a script of the user behind the one who caused the event, and
  nobody is asked: what would need a question is denied and logged. a script
  that fails is told nothing more until its file changes or the program starts
  again, else it would fail with each move of the cursor.

  only these scripts can color the data in the editors (COLOR_ADD): the colors
  stay as long as the script is switched on, and it can keep them right.

  a script with OPTION WINDOW has a tool window and a command in Tools for it.
  the event "window" fills it, each time it is made new.
*)
unit uScriptEvents;

{$mode delphi}

interface

uses
  Classes, ExtCtrls, Graphics, uPlugins, uColorLayers, uModules, uScript, uScriptFind, uCmdEffect, uPermit,
  uScriptControls, uScriptWindow, THHexEditor, THHexEditorEx, Forms;

type
  // a script that is switched on
  TEventScript = class
  private
    FWindow: TScriptWindow;
    FShown: TNotifyEvent;
    procedure WindowGone(Sender: TObject);
  public
    FileName: string;  // full
    Age: Int64;        // of the file when it was compiled, 0: not yet
    Script: TScript;
    Events: uScript.TScriptEvents;
    Failed: Boolean;
    Title: string;     // of its window, '': it has none
    destructor Destroy; override;
    // its name in the settings, the menu and the stored layout
    function WindowKey: string;
    // TToolWindow
    function IsMade: Boolean;
    procedure GetWindow(var F: TForm);
    procedure DropWindow;
    property Window: TScriptWindow read FWindow;
  end;

  TScriptEvents = class(TModule)
  private
    FHost: IModuleHost;
    FTimer: TTimer;
    FFiles: TScriptFiles;
    FScripts: array of TEventScript;
    FInMenu: Boolean; // windows of scripts
    FTakeLater: Boolean; // Files has been set while one of the scripts ran
    FWaiting: array of record
      Event: TScriptEvent;
      Editor: TCustomTHHexEditor; // nil: none
      Actors: TActors;            // who caused it
      Only: string;               // for this script; '': for all
    end;
    FColors: TColorLayers;
    FRunning: Boolean;
    FEvent: TScriptEvent; // that runs
    // of the last run: a script that moves the cursor does not tell itself
    FSeen: TCustomTHHexEditor;
    FSeenStart, FSeenCount, FSeenCursor: Int64;
    // the scripts know of this active window; FLastGone: it has been closed
    FLast: TCustomTHHexEditor;
    FLastGone: Boolean;
    FChanged: TTHHexEditorEx; // with an undo step begun for the script
    procedure SetFiles(const Value: TScriptFiles);
    // ByUser: a new window is shown at once
    procedure TakeFiles(const Value: TScriptFiles; ByUser: Boolean);
    procedure WindowShown(Sender: TObject);
    // the commands of the windows
    procedure UpdateMenu;
    procedure Wait(AEvent: TScriptEvent; Editor: TCustomTHHexEditor; const Only: string = '');
    procedure DropColors(const FileName: string);
    procedure Forget(Editor: TCustomTHHexEditor);
    procedure RunEnding;
    function ToFront(Editor: TCustomTHHexEditor): Boolean;
    function SameSelection: Boolean;
    procedure KeepSelection;
    procedure KeepLast;
    // True: anew, what it has left behind is gone
    function Compile(S: TEventScript): Boolean;
    procedure RunOne(S: TEventScript; AEvent: TScriptEvent; const Actors: TActors);
    procedure BeforeWrite(Ed: TCustomTHHexEditor);
    procedure GetColors(Editor: TCustomTHHexEditor; var Fore, Back: TColor;
      var Bold: Boolean; Data: PChar; Position, Size: Int64; HexPane: Boolean);
    // the colors of the calling script in the active window
    function LayerOf(Sender: TCustomPlugin): TColorLayer;
    procedure ColorAdd(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure ColorClear(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
  public
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure LoadSettings; override;
    procedure SaveSettings; override;
    procedure AddMenus(const Host: IModuleHost); override;
    procedure AddFunctions(Script: TCustomPlugin); override;
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
    function ScriptWindowKey(const FileName: string): string; override;
    // runs what waits, if the program is free
    procedure Tick(Sender: TObject);
    // switched on by the user
    property Files: TScriptFiles read FFiles write SetFiles;
    // the inside of the tool window of Script, nil: none, or not filled yet
    function WindowOf(Script: TCustomPlugin): TScriptForm;
  end;

var
  ScriptEvents: TScriptEvents = nil;

implementation

uses
  Windows, SysUtils, uRun, uLog, uMacro, uPersistence, uUtils, uStrings,
  uCmdSpec, uCmdCatalog, uCmdNames, uPluginEditorFile, uExpression, THScriptFiles, THThemeCore;

const
  SECTION = 'ScriptEvents';
  KEY_FILES = 'Files';
  LOG_CATEGORY = 'Script';
  WINDOW_PREFIX = 'ScriptWindow_';
  DELAY = 100; // ms
  // the windows are in the menu below this command
  MENU_BESIDE = 'ToolsValueEditor';

resourcestring
  STR_COLOR_ONLY_ON = 'Only a script that runs automatically on events (OPTION EVENT) and is switched on in the settings can color the data.';
  STR_COLOR_UNKNOWN = 'Unknown color: %s';
  STR_WINDOW_HINT = 'Show/hide the window of the script %s';
  STR_EVENT_FAILED = 'The script "%s" runs automatically on events (Tools/Settings, Scripts) and failed. ' +
    'It does not run again until you change it or restart Tiny Hexer.';

{ TEventScript }

destructor TEventScript.Destroy;
begin
  DropWindow;
  Script.Free;
  inherited;
end;

// letters and digits, the number keeps names apart that differ in others
function TEventScript.WindowKey: string;
var
  S: string;
  i: Integer;
begin
  S := Copy(FileName, Length(ScriptsFolder) + 1, MaxInt);
  Result := ChangeFileExt(ExtractFileName(S), '');
  for i := 1 to Length(Result) do
    if not (Result[i] in ['A'..'Z', 'a'..'z', '0'..'9']) then
      Result[i] := '_';
  Result := WINDOW_PREFIX + Result + '_' + IntToHex(TextCRC16(AnsiUpperCase(S)), 4);
end;

function TEventScript.IsMade: Boolean;
begin
  Result := FWindow <> nil;
end;

procedure TEventScript.GetWindow(var F: TForm);
begin
  if FWindow = nil then
  begin
    FWindow := TScriptWindow.CreateWindow(WindowKey, Title);
    FWindow.OnShown := FShown;
    FWindow.OnGone := WindowGone;
  end;
  F := FWindow;
end;

procedure TEventScript.WindowGone(Sender: TObject);
begin
  FWindow := nil;
end;

procedure TEventScript.DropWindow;
begin
  FWindow.Free;
end;

{ TScriptEvents }

class function TScriptEvents.Name: string;
begin
  Result := 'scriptevents';
end;

procedure TScriptEvents.Start;
begin
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := DELAY;
  FTimer.OnTimer := Tick;
  FColors := TColorLayers.Create;
  ScriptEvents := Self;
end;

procedure TScriptEvents.Stop;
var
  S: TEventScript;
begin
  ScriptEvents := nil;
  if FHost <> nil then
    FHost.SetHighlighter(Self, nil);
  FreeAndNil(FTimer);
  FWaiting := nil;
  for S in FScripts do
    S.Free;
  FScripts := nil;
  FreeAndNil(FColors);
end;

procedure TScriptEvents.LoadSettings;
var
  F: TScriptFiles;
begin
  F.Names := LoadConfigString(nil, KEY_FILES, '', SECTION);
  TakeFiles(F, False);
end;

procedure TScriptEvents.SaveSettings;
begin
  SaveConfigString(nil, KEY_FILES, FFiles.Names, SECTION);
end;

procedure TScriptEvents.AddMenus(const Host: IModuleHost);
begin
  FHost := Host;
  // always: without colors it costs nothing
  FHost.SetHighlighter(Self, GetColors);
end;

procedure TScriptEvents.SetFiles(const Value: TScriptFiles);
begin
  TakeFiles(Value, True);
end;

procedure TScriptEvents.TakeFiles(const Value: TScriptFiles; ByUser: Boolean);
var
  S, Error: string;
  Before, New: array of TEventScript;
  E: TEventScript;
  i: Integer;
  Options: TScriptOptions;
begin
  FFiles := Value;
  // a script opened the settings: its own object must not go now
  FTakeLater := FRunning;
  for E in FScripts do
    if (E.Script <> nil) and E.Script.IsRunning then
      FTakeLater := True;
  if FTakeLater then
  begin
    FTimer.Enabled := True;
    Exit;
  end;
  Before := FScripts;
  New := nil;
  FScripts := nil;
  for S in FFiles.ToArray do
  begin
    E := nil;
    for i := 0 to High(Before) do
      if SameText(Before[i].FileName, ScriptsFolder + S) then
      begin
        E := Before[i];
        Delete(Before, i, 1);
        Break;
      end;
    if E = nil then
    begin
      E := TEventScript.Create;
      E.FileName := ScriptsFolder + S;
      E.FShown := WindowShown;
      if FileExists(E.FileName) and (OriginProblem(E.FileName) = '') then
      begin
        Options := ScriptGetOptions(E.FileName, Error);
        if Error = '' then
          E.Title := Options.Window;
      end;
      if ByUser and (E.Title <> '') then
        SaveOptionInt(SECTION, E.WindowKey, 1);
      Insert(E, New, Length(New));
    end;
    E.Failed := False;
    Insert(E, FScripts, Length(FScripts));
  end;
  // they shall not have to wait for the next file
  if ByUser and (FHost <> nil) and (FHost.CurrentEditor <> nil) then
    for E in New do
      Wait(seOpen, FHost.CurrentEditor, E.FileName);
  for E in Before do
  begin
    DropColors(E.FileName);
    E.DropWindow;
  end;
  UpdateMenu;
  for E in Before do
    E.Free;
end;

procedure TScriptEvents.UpdateMenu;
var
  S: TEventScript;
  It: TModuleItem;
  Items: array of TModuleItem;
begin
  if FHost = nil then
    Exit;
  Items := nil;
  for S in FScripts do
    if S.Title <> '' then
    begin
      It := Default(TModuleItem);
      It.Caption := S.Title;
      It.Hint := Format(STR_WINDOW_HINT, [ExtractFileName(S.FileName)]);
      It.Key := S.WindowKey;
      It.Image := 'ToolsScripts';
      It.Info := CmdDescribe(csMenu, It.Key, 'tools', 'Shows or hides the window of a script.', 'ui');
      It.Window.Key := It.Key;
      It.Window.Section := SECTION;
      It.Window.Shown := It.Key;
      It.Window.IsForm := S.IsMade;
      It.Window.GetForm := S.GetWindow;
      Insert(It, Items, Length(Items));
    end;
  if (Items <> nil) or FInMenu then
    FHost.SetItems(Name, MENU_BESIDE, mpBelow, Items);
  FInMenu := Items <> nil;
end;

// only an empty one: it stays as it is while it is closed
procedure TScriptEvents.WindowShown(Sender: TObject);
var
  S: TEventScript;
begin
  for S in FScripts do
    if (S.Window = Sender) and (S.Window.Body = nil) then
      Wait(seWindow, nil, S.FileName);
end;

function TScriptEvents.WindowOf(Script: TCustomPlugin): TScriptForm;
var
  S: TEventScript;
begin
  for S in FScripts do
    if (S.Script = Script) and (S.Window <> nil) then
      Exit(S.Window.Body);
  Result := nil;
end;

function TScriptEvents.ScriptWindowKey(const FileName: string): string;
var
  S: TEventScript;
begin
  for S in FScripts do
    if (S.Title <> '') and SameText(S.FileName, FileName) then
      Exit(S.WindowKey);
  Result := '';
end;

procedure TScriptEvents.DropColors(const FileName: string);
var
  i: Integer;
begin
  if not FColors.HasOwner(FileName) then
    Exit;
  FColors.RemoveOwner(FileName);
  for i := 0 to FHost.EditorCount - 1 do
    FHost.EditorAt(i).Invalidate;
end;

procedure TScriptEvents.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  case AEvent of
    meEditorOpened: Wait(seOpen, Editor);
    meSelectionChanged: Wait(seSelection, Editor);
    meEditorChanged: Wait(seChange, Editor);
    meTheme: Wait(seTheme, nil);
    // other instances, or a dialog, may have changed something
    meActivated, meModalEnd: Wait(seActivate, nil);
    meEditorActivated: Wait(seSwitch, nil);
    meEditorClose:
      begin
        Forget(Editor);
        // the last window: no other one becomes active
        Wait(seSwitch, nil);
      end;
    meStarted: Wait(seStart, nil);
    meEnding: RunEnding;
    meClosing: FWaiting := nil;
  end;
end;

procedure TScriptEvents.Wait(AEvent: TScriptEvent; Editor: TCustomTHHexEditor;
  const Only: string);
var
  i: Integer;
begin
  if FScripts = nil then
    Exit;
  // a script does not start others, but the files it opens at the start of the
  // program are like those of the command line. in a batch nobody works with
  // the program
  if FRunning then
  begin
    if (AEvent <> seWindow) and not ((FEvent = seStart) and (AEvent = seOpen)) then
      Exit;
  end
  else if RunNoUser then
    Exit;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
  for i := 0 to High(FWaiting) do
    if (FWaiting[i].Event = AEvent) and (FWaiting[i].Editor = Editor) and
      (FWaiting[i].Only = Only) then
    begin
      // an ai tool among those who caused it stays: the stricter rules
      if not HasActor(FWaiting[i].Actors, akAi) then
        FWaiting[i].Actors := CurrentActors;
      Exit;
    end;
  SetLength(FWaiting, Length(FWaiting) + 1);
  FWaiting[High(FWaiting)].Event := AEvent;
  FWaiting[High(FWaiting)].Editor := Editor;
  FWaiting[High(FWaiting)].Actors := CurrentActors;
  FWaiting[High(FWaiting)].Only := Only;
end;

// at once: nothing runs any more after it
procedure TScriptEvents.RunEnding;
var
  i: Integer;
begin
  FTimer.Enabled := False;
  FWaiting := nil;
  i := 0;
  while i <= High(FScripts) do
  begin
    // one that closes the program itself still runs
    if (FScripts[i].Script = nil) or not FScripts[i].Script.IsRunning then
      RunOne(FScripts[i], seEnd, CurrentActors);
    Inc(i);
  end;
end;

procedure TScriptEvents.Forget(Editor: TCustomTHHexEditor);
var
  i: Integer;
begin
  for i := High(FWaiting) downto 0 do
    if FWaiting[i].Editor = Editor then
      Delete(FWaiting, i, 1);
  FColors.RemoveEditor(Editor);
  if FSeen = Editor then
    FSeen := nil;
  if FLast = Editor then
  begin
    FLast := nil;
    FLastGone := True;
  end;
  if FChanged = Editor then
    FChanged := nil;
end;

function TScriptEvents.ToFront(Editor: TCustomTHHexEditor): Boolean;
var
  i: Integer;
begin
  if FHost.CurrentEditor <> Editor then
    for i := 0 to FHost.EditorCount - 1 do
      if FHost.EditorAt(i) = Editor then
        FHost.ActivateEditor(i);
  Result := FHost.CurrentEditor = Editor;
end;

function TScriptEvents.SameSelection: Boolean;
var
  E: TTHHexEditorEx;
begin
  E := FHost.CurrentEditor;
  Result := (E <> nil) and (E = FSeen) and (E.SelStart = FSeenStart) and
    (E.SelCount = FSeenCount) and (E.GetCursorPos = FSeenCursor);
end;

procedure TScriptEvents.KeepSelection;
begin
  FSeen := FHost.CurrentEditor;
  if FSeen <> nil then
  begin
    FSeenStart := FSeen.SelStart;
    FSeenCount := FSeen.SelCount;
    FSeenCursor := FSeen.GetCursorPos;
  end;
end;

procedure TScriptEvents.KeepLast;
begin
  FLast := FHost.CurrentEditor;
  FLastGone := False;
end;

procedure TScriptEvents.Tick(Sender: TObject);
var
  Event: TScriptEvent;
  Editor, Front, Current: TCustomTHHexEditor;
  Actors, Switched: TActors;
  Only: string;
  i: Integer;
  Switch: Boolean;

  function WaitsForOpen(E: TCustomTHHexEditor): Boolean;
  var
    j: Integer;
  begin
    for j := 0 to High(FWaiting) do
      if (FWaiting[j].Event = seOpen) and (FWaiting[j].Editor = E) then
        Exit(True);
    Result := False;
  end;

  procedure RunAll;
  begin
    Current := FHost.CurrentEditor;
    i := 0;
    while i <= High(FScripts) do
    begin
      if (Only = '') or (Only = FScripts[i].FileName) then
        RunOne(FScripts[i], Event, Actors);
      // the script before has closed it
      if (Editor <> nil) and (Editor <> FHost.CurrentEditor) then
        Break;
      Inc(i);
    end;
    KeepSelection;
    // what a script does is not told
    if FHost.CurrentEditor <> Current then
      KeepLast;
  end;

begin
  // a menu is open, the mouse still selects, a dialog, another script ...
  if FRunning or ProgramBusy or (Application.ModalLevel > 0) or (GetCapture <> 0) then
    Exit;
  FTimer.Enabled := False;
  if FTakeLater then
    TakeFiles(FFiles, True);
  Front := nil;
  Switch := False;
  while FWaiting <> nil do
  begin
    Event := FWaiting[0].Event;
    Editor := FWaiting[0].Editor;
    Actors := FWaiting[0].Actors;
    Only := FWaiting[0].Only;
    Delete(FWaiting, 0, 1);
    case Event of
      seOpen:
        begin
          if (Front = nil) and ((Editor = FHost.CurrentEditor) or WaitsForOpen(FHost.CurrentEditor)) then
            Front := FHost.CurrentEditor;
          if not ToFront(Editor) then
            Continue;
          KeepLast;
        end;
      seSwitch:
        begin
          // after the others: only then it is clear which window stays active
          Switch := True;
          Switched := Actors;
          Continue;
        end;
      seSelection:
        if (Editor <> FHost.CurrentEditor) or SameSelection then
          Continue;
      seChange:
        if Editor <> FHost.CurrentEditor then
          Continue;
    end;
    RunAll;
    // it may have opened others
    if Event = seStart then
      Front := nil;
  end;
  // several files were opened: the active one of them again
  if (Front <> nil) and ToFront(Front) then
    KeepSelection;
  if not Switch or (not FLastGone and (FHost.CurrentEditor = FLast)) then
    Exit;
  Event := seSwitch;
  Editor := FHost.CurrentEditor;
  Actors := Switched;
  Only := '';
  KeepLast;
  RunAll;
end;

// a script that writes: all of it is one undo step. not for each run, the step
// keeps the data of the editor
procedure TScriptEvents.BeforeWrite(Ed: TCustomTHHexEditor);
begin
  if (FChanged <> nil) or (Ed <> FHost.CurrentEditor) then
    Exit;
  FChanged := FHost.CurrentEditor;
  FChanged.UndoBeginUpdate(STR_UNDO_SCRIPT);
end;

// again when the file has been changed
function TScriptEvents.Compile(S: TEventScript): Boolean;
var
  Now: Int64;
  Problem: string;
begin
  Now := SysUtils.FileAge(S.FileName);
  // each time, the mark leaves the time of the file as it is
  Problem := OriginProblem(S.FileName);
  Result := (S.Script = nil) or (Now <> S.Age) or (Problem <> '');
  if not Result then
    Exit;
  FreeAndNil(S.Script);
  DropColors(S.FileName);
  if S.Window <> nil then
    S.Window.DropBody;
  S.Age := Now;
  if Problem <> '' then
    raise Exception.Create(Problem);
  S.Script := TScript.Create;
  if Assigned(_SetScriptEvents) then
    _SetScriptEvents(S.Script);
  S.Script.LoadFromFile(S.FileName);
  S.Events := S.Script.Options.Events;
  if S.Title = S.Script.Options.Window then
    Exit;
  S.Title := S.Script.Options.Window;
  if S.Title = '' then
    S.DropWindow
  else if S.Window <> nil then
    S.Window.Caption := S.Title;
  UpdateMenu;
end;

procedure TScriptEvents.RunOne(S: TEventScript; AEvent: TScriptEvent; const Actors: TActors);
const
  THEMES: array[Boolean] of string = ('light', 'dark');
var
  Depth: Integer;
  Name, Params, Error: string;
  Macro, NoAi, Anew, Outer: Boolean;
begin
  if not FileExists(S.FileName) or ((SysUtils.FileAge(S.FileName) = S.Age) and
    (S.Failed or ((S.Script <> nil) and not (AEvent in S.Events)))) then
    Exit;
  // closed again, it is told when it is shown the next time
  if (AEvent = seWindow) and ((S.Window = nil) or not S.Window.Visible) then
    Exit;
  S.Failed := False;
  Error := '';
  Name := ExtractFileName(S.FileName);
  Params := SCRIPT_EVENT_NAMES[AEvent];
  if AEvent = seTheme then
    Params := Params + ',' + THEMES[THThemeDark];
  NoAi := not HasActor(Actors, akAi);
  Outer := FRunning;
  FRunning := True;
  FEvent := AEvent;
  Macro := BeginMacroScriptRun(False);
  Depth := RunAgainBegin(Actors);
  try
    PushActor(akOwnScript, [rfNoUser], Name);
    OnEditorWrite := BeforeWrite;
    try
      Anew := Compile(S);
      if AEvent in S.Events then
      begin
        if AEvent = seWindow then
          S.Window.NewBody;
        try
          S.Script.Run(Params);
        except
          S.Script.RaiseScriptError;
          raise;
        end;
        if AEvent = seWindow then
          S.Window.ShowBody;
      end;
      // its window is empty now
      if Anew and (S.Window <> nil) and S.Window.Visible then
        WindowShown(S.Window);
      if RunInterrupted then
      begin
        S.Failed := True;
        Log(llWarn, LOG_CATEGORY, Name + ': cancelled, does not run automatically on events any more');
      end;
    except
      on E: Exception do
      begin
        Error := E.Message;
        LogException(LOG_CATEGORY, E, Name, llWarn);
        // the rights of an ai tool say nothing about the script
        S.Failed := NoAi;
        if NoAi then
          DropColors(S.FileName);
        if (S.Window <> nil) and (NoAi or (AEvent = seWindow)) then
          S.Window.DropBody;
      end;
    end;
  finally
    OnEditorWrite := nil;
    if FChanged <> nil then
    begin
      FChanged.UndoEndUpdate;
      FChanged.Invalidate;
      FChanged := nil;
    end;
    RunEnd(Depth);
    EndMacroScriptRun(Macro, False, '', '');
    FRunning := Outer;
  end;
  if (Error <> '') and NoAi then
    MsgDlg(mdError, Format(STR_EVENT_FAILED, [Name]) + LineEnding + LineEnding + Error, 0);
end;

procedure TScriptEvents.GetColors(Editor: TCustomTHHexEditor; var Fore, Back: TColor;
  var Bold: Boolean; Data: PChar; Position, Size: Int64; HexPane: Boolean);
begin
  FColors.GetColors(Editor, Position, Fore, Back, Bold);
end;

procedure TScriptEvents.AddFunctions(Script: TCustomPlugin);
begin
  Script.AddExtFunc('COLOR_ADD', 3, 5, vkLongWord, ColorAdd, nil, [ceCompute]);
  Script.AddExtFunc('COLOR_CLEAR', 0, 0, vkLongWord, ColorClear, nil, [ceCompute]);
end;

function TScriptEvents.LayerOf(Sender: TCustomPlugin): TColorLayer;
var
  i: Integer;
begin
  for i := 0 to High(FScripts) do
    if FScripts[i].Script = Sender then
    begin
      if FHost.CurrentEditor = nil then
        Exit(nil);
      FHost.CurrentEditor.Invalidate;
      Exit(FColors.Layer(FScripts[i].FileName, FHost.CurrentEditor));
    end;
  Sender.Error(STR_COLOR_ONLY_ON, PLUGIN_ERROR_UNKNOWN);
  Result := nil;
end;

// position, count, back [, fore [, bold]]
procedure TScriptEvents.ColorAdd(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  L: TColorLayer;
  P: TColorPart;
  Size: Int64;

  // an RGB value, a name, or '': as it is
  function ColorArg(Index: Integer): TLayerColor;
  var
    S: string;
  begin
    Result.Kind := lcNone;
    Result.Value := 0;
    if Index > High(Args) then
      Exit;
    if not (Args[Index].Kind in [vkText, vkChar]) then
      Exit(ValueLayerColor(TColor(Sender.OrdinalVarValue(Args[Index]) and $FFFFFF)));
    S := Sender.TextVarValue(Args[Index]);
    if (S <> '') and not NamedLayerColor(S, Result) then
      Sender.Error(STR_COLOR_UNKNOWN, S, PLUGIN_ERROR_PARAMS);
  end;

begin
  Res.Kind := vkLongWord;
  Res.L_Value := 0;
  P := Default(TColorPart);
  P.Start := Sender.OrdinalVarValue(Args[0]);
  P.Stop := Sender.OrdinalVarValue(Args[1]);
  P.Back := ColorArg(2);
  P.Fore := ColorArg(3);
  P.Bold := (High(Args) >= 4) and (Sender.OrdinalVarValue(Args[4]) <> 0);
  L := LayerOf(Sender);
  if L = nil then
    Exit;
  // the part of it that is in the data
  Size := FHost.CurrentEditor.DataSize;
  if (P.Start < 0) or (P.Stop <= 0) or (P.Start >= Size) then
    Exit;
  if P.Stop > Size - P.Start then
    P.Stop := Size
  else
    P.Stop := P.Start + P.Stop;
  L.Add(P);
  Res.L_Value := 1;
end;

procedure TScriptEvents.ColorClear(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  L: TColorLayer;
begin
  Res.Kind := vkLongWord;
  Res.L_Value := 1;
  L := LayerOf(Sender);
  if L <> nil then
    L.Clear;
end;

initialization
  CmdItemNames.AddPrefix(WINDOW_PREFIX);
  RegisterModule(TScriptEvents);

end.
