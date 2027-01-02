(*
  Tiny Hexer - modules: parts of the program that register themselves
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a module is a class that adds something to the program: script functions,
  menu commands, tool windows. its unit registers it in the initialization part, the
  main window starts, stops and tells all of them and does not know which ones
  there are. the units are linked by uAllModules.

  an error in a module ends here and is logged: the others and the caller (the
  main window saves a file, closes a window ...) go on. only a script function
  gives its error to the script that called it.
*)
unit uModules;

{$mode delphi}
{$interfaces corba}

interface

uses
  Classes, Graphics, uPlugins, uCmdCatalog, THDocking, THHexEditor, THHexEditorEx;

const
  MENU_CONTEXT = '*context';

type
  // where a menu item goes: next to another one, or into its submenu
  TMenuPlace = (mpAbove, mpBelow, mpSubTop, mpSubBottom);

  { a menu command of a module. what it does (its effects) is in the command
    catalog, see CmdAddMenu. the image is the resource <Name>_PNG }
  TModuleCommand = record
    Name: string;            // CMD.<Name>
    Caption, Hint: string;
    Beside: string;          // the command it is placed at, without CMD.; '': no menu item
    Place: TMenuPlace;
    OnExecute, OnUpdate: TNotifyEvent;
    NoMacro: Boolean;        // not recorded in macros
  end;

  TIsFormFunc = function: Boolean of object;

  // the colors of the byte Data[Position] of Editor
  THighlightProc = procedure(Editor: TCustomTHHexEditor; var Fore, Back: TColor; var Bold: Boolean;
    Data: PChar; Position, Size: Int64; HexPane: Boolean) of object;

  { a tool window: it floats or docks at the edges of the workspace. the main
    window makes it when it is needed, shows and hides it with its command and
    remembers whether it was shown }
  TToolWindow = record
    Key: string;             // in the stored layout, the class name
    Section, Shown: string;  // where the settings say whether it is shown
    { what is set in it, for scripts (a workspace keeps it): the names of the values in
      ValueSection, see ConfigText. the form is a TMTHForm that saves and loads them with
      SaveValues and LoadValues. '': nothing }
    ValueSection, Values: string;
    IsForm: TIsFormFunc;     // made already
    GetForm: TDockGetForm;
    { its command was called with other parameters than 1 (show) and 0 (hide):
      the window is shown and NextArg gives them. nil: it has none }
    OnExecute: TNotifyEvent;
  end;

  { an entry of a list that changes while the program runs (recent files,
    scripts ...). the caption '-' is a line }
  TModuleItem = record
    Caption, Hint: string;
    Key: string;             // for its shortcut and tool button; '': it has none
    Image: string;           // the resource <Image>_PNG
    Icon: string;            // or the icon of a program: "file,index"
    ShortCut: TShortCut;     // if the user has not chosen one and it is free
    Tag: Integer;            // of the action that OnExecute gets
    OnExecute: TNotifyEvent;
    NoMacro: Boolean;
    IsContent: Boolean;      // as a recent file: not in the command palette
    Info: TCmdInfo;          // CmdDescribe; without a name scripts cannot call it
    { with a key: the entry shows and hides this tool window, without OnExecute.
      if the settings say so it is shown at once }
    Window: TToolWindow;
  end;

  // the main window as a module sees it
  IModuleHost = interface
    // raise an exception if there is no command Beside
    procedure AddCommand(const Cmd: TModuleCommand);
    procedure AddLine(const Beside: string; Place: TMenuPlace);
    // a submenu; other items name it as Beside
    procedure AddMenu(const Name, Caption, Beside: string; Place: TMenuPlace);
    // a command or submenu; a hidden command can neither be called in another way
    procedure ShowItem(const Name: string; Value: Boolean);
    // Beside MENU_CONTEXT: in the context menu of the editor (mpSubTop, mpSubBottom).
    // in place of those given for this List before, also within OnExecute of one
    procedure SetItems(const List, Beside: string; Place: TMenuPlace;
      const Items: array of TModuleItem);
    // Cmd shows and hides the window, without OnExecute and OnUpdate
    procedure AddWindow(const Cmd: TModuleCommand; const Window: TToolWindow);
    // the next parameter the command was called with, False without
    function NextArg(var S: string): Boolean;
    function NextFlag(const Default: Boolean): Boolean;
    function CurrentEditor: TTHHexEditorEx;       // nil without
    function EditorCount: Integer;
    function EditorAt(Index: Integer): TTHHexEditorEx;
    function EditorName(Index: Integer): string;
    procedure ActivateEditor(Index: Integer);     // to the front, with the focus
    // the same; False: no open file has this editor, which is only compared
    function ShowEditor(Editor: TObject): Boolean;
    function NewEditor: TTHHexEditorEx;           // empty
    procedure CloseEditor(Editor: TTHHexEditorEx);
    // to the position list, which is shown
    procedure AddPositions(Editor: TTHHexEditorEx;
      const Offsets, Lengths: array of Int64);
    procedure OpenFiles(Files: TStrings);
    // recorded in macros; more than one: one in each line
    procedure OpenFile(const FileName: string);
    function SaveCurrent: Boolean;                // False: none, or not saved
    procedure SaveCurrentAs(const FileName: string); // recorded in macros
    // its file has got this name already
    procedure RenameCurrent(const FileName: string);
    // the names chosen among the editors Names, all are preselected
    procedure ChooseEditors(const Title, Prompt: string; Names: TStrings);
    // Start: a file or a folder with the path delimiter
    function AskOpenName(const Title, Filter: string; out Name: string;
      const Start: string = ''): Boolean;
    function AskSaveName(const Title, Filter, Ext: string; out Name: string): Boolean;
    procedure RunScript(const FileName, Params: string);
    { asked for each byte that is drawn, one for each Owner; nil: none. the one
      set last has the last word }
    procedure SetHighlighter(Owner: TObject; const Proc: THighlightProc);
    // 100 or cancelled by the user: the display ends
    procedure ShowProgress(Sender: TObject; Progress: Byte; var Cancel: Boolean);
    // the settings of the editor; Page: its name, '' the one shown last
    procedure ShowEditorSettings(const Page: string);
  end;

  TModuleEvent = (
    meEditorOpened,       // a file has been opened or created
    meSelectionChanged,   // the cursor has been moved
    meEditorClose,        // a file is about to be closed
    meLoadSave,           // a file has been loaded or saved
    meEditorActivated,    // another file has got the focus
    // the program has started, is about to end while the files are still open:
    // both not in a batch and not when the scripts are switched off
    meStarted, meEnding,
    meClosing,            // the program is about to end
    meEditorChanged,      // data have been changed
    // the state of the program, without an editor
    meMinimized, meRestored, meActivated, meDeactivated, meNumberFormat,
    meModalBegin, meModalEnd, meTheme);

  TModule = class
  public
    // short and unique, for the log and the settings
    class function Name: string; virtual; abstract;
    procedure Start; virtual;
    procedure Stop; virtual;
    procedure LoadSettings; virtual;
    procedure SaveSettings; virtual;
    // Editor is nil if the event has none
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); virtual;
    // adds the menu commands of the module; Host lives longer than the module
    procedure AddMenus(const Host: IModuleHost); virtual;
    // adds the functions of the module to a new script (AddExtFunc)
    procedure AddFunctions(Script: TCustomPlugin); virtual;
    // the key of the tool window this script fills; '': none
    function ScriptWindowKey(const FileName: string): string; virtual;
    { a property that the module adds to the open files (FILEGETPROP); it only changes what
      is seen. '': the default }
    function HasFileProp(const PropName: string): Boolean; virtual;
    function FileProp(const PropName: string; Editor: TCustomTHHexEditor): string; virtual;
    // False: Value is invalid
    function SetFileProp(const PropName: string; Editor: TCustomTHHexEditor;
      const Value: string): Boolean; virtual;
  end;

  TModuleClass = class of TModule;

  TModuleStep = (msStart, msStop, msLoad, msSave, msEvent, msMenus, msFunctions);

  TModules = class
  private
    FClasses: array of TModuleClass;
    FRunning: array of TModule;
    FHost: IModuleHost;
    function Run(M: TModule; Step: TModuleStep; AEvent: TModuleEvent;
      Editor: TCustomTHHexEditor; Script: TCustomPlugin): Boolean;
    procedure RunAll(Step: TModuleStep; AEvent: TModuleEvent = meEditorOpened;
      Editor: TCustomTHHexEditor = nil; Script: TCustomPlugin = nil);
  public
    destructor Destroy; override;
    procedure Add(AClass: TModuleClass);
    // a module that fails here is not used
    procedure Start;
    procedure Stop;
    procedure AddMenus(const Host: IModuleHost);
    procedure LoadSettings;
    procedure SaveSettings;
    procedure Tell(AEvent: TModuleEvent; Editor: TCustomTHHexEditor = nil);
    procedure AddFunctions(Script: TCustomPlugin);
    function ScriptWindowKey(const FileName: string): string;
    // nil: no module has this property. its errors are those of the script
    function WithFileProp(const PropName: string): TModule;
    // the names of the running ones, in the order of their registration
    function Names: string;
  end;

// the current editor as its window shows it: the file or a name; '' without
function CurrentEditorName(const Host: IModuleHost): string;
// all modules of the program
function Modules: TModules;
procedure RegisterModule(AClass: TModuleClass);

implementation

uses
  SysUtils, uCmdEffect, uPermit, uLog;

var
  FModules: TModules = nil;

function CurrentEditorName(const Host: IModuleHost): string;
var
  i: Integer;
begin
  for i := 0 to Host.EditorCount - 1 do
    if Host.EditorAt(i) = Host.CurrentEditor then
      Exit(Host.EditorName(i));
  Result := '';
end;

function Modules: TModules;
begin
  if FModules = nil then
    FModules := TModules.Create;
  Result := FModules;
end;

procedure RegisterModule(AClass: TModuleClass);
begin
  Modules.Add(AClass);
end;

{ TModule }

procedure TModule.Start;
begin
end;

procedure TModule.Stop;
begin
end;

procedure TModule.LoadSettings;
begin
end;

procedure TModule.SaveSettings;
begin
end;

procedure TModule.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
end;

procedure TModule.AddMenus(const Host: IModuleHost);
begin
end;

procedure TModule.AddFunctions(Script: TCustomPlugin);
begin
end;

function TModule.ScriptWindowKey(const FileName: string): string;
begin
  Result := '';
end;

function TModule.HasFileProp(const PropName: string): Boolean;
begin
  Result := False;
end;

function TModule.FileProp(const PropName: string; Editor: TCustomTHHexEditor): string;
begin
  Result := '';
end;

function TModule.SetFileProp(const PropName: string; Editor: TCustomTHHexEditor;
  const Value: string): Boolean;
begin
  Result := False;
end;

{ TModules }

destructor TModules.Destroy;
begin
  Stop;
  inherited;
end;

procedure TModules.Add(AClass: TModuleClass);
var
  C: TModuleClass;
begin
  for C in FClasses do
    if SameText(C.Name, AClass.Name) then
      raise Exception.CreateFmt('module %s is registered twice', [AClass.Name]);
  SetLength(FClasses, Length(FClasses) + 1);
  FClasses[High(FClasses)] := AClass;
end;

function TModules.Run(M: TModule; Step: TModuleStep; AEvent: TModuleEvent;
  Editor: TCustomTHHexEditor; Script: TCustomPlugin): Boolean;
var
  Depth: Integer;
  Flags: TRunFlags;
begin
  Result := False;
  // nobody expects a question for what a module does on its own
  if Step = msEvent then
    Flags := [rfEvent]
  else
    Flags := [];
  Depth := ActorDepth;
  PushActor(akModule, Flags, M.Name);
  try
    try
      case Step of
        msStart: M.Start;
        msStop: M.Stop;
        msLoad: M.LoadSettings;
        msSave: M.SaveSettings;
        msEvent: M.Event(AEvent, Editor);
        msMenus: M.AddMenus(FHost);
        msFunctions: M.AddFunctions(Script);
      end;
      Result := True;
    except
      on EAbort do;
      on E: Exception do
        Log(llError, 'Module', M.Name + ': ' + E.Message);
    end;
  finally
    PopActors(Depth);
  end;
end;

procedure TModules.RunAll(Step: TModuleStep; AEvent: TModuleEvent;
  Editor: TCustomTHHexEditor; Script: TCustomPlugin);
var
  M: TModule;
begin
  for M in FRunning do
    Run(M, Step, AEvent, Editor, Script);
end;

function TModules.ScriptWindowKey(const FileName: string): string;
var
  M: TModule;
begin
  Result := '';
  for M in FRunning do
  begin
    Result := M.ScriptWindowKey(FileName);
    if Result <> '' then
      Exit;
  end;
end;

procedure TModules.Start;
var
  C: TModuleClass;
  M: TModule;
begin
  if FRunning <> nil then
    Exit;
  for C in FClasses do
  begin
    M := C.Create;
    if Run(M, msStart, meEditorOpened, nil, nil) then
    begin
      SetLength(FRunning, Length(FRunning) + 1);
      FRunning[High(FRunning)] := M;
    end
    else
      M.Free;
  end;
end;

procedure TModules.Stop;
var
  M: TModule;
begin
  // the last one first; none is told anything while it goes
  while FRunning <> nil do
  begin
    M := FRunning[High(FRunning)];
    SetLength(FRunning, Length(FRunning) - 1);
    Run(M, msStop, meEditorOpened, nil, nil);
    M.Free;
  end;
end;

procedure TModules.AddMenus(const Host: IModuleHost);
begin
  FHost := Host;
  RunAll(msMenus);
end;

procedure TModules.LoadSettings;
begin
  RunAll(msLoad);
end;

procedure TModules.SaveSettings;
begin
  RunAll(msSave);
end;

procedure TModules.Tell(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  RunAll(msEvent, AEvent, Editor);
end;

procedure TModules.AddFunctions(Script: TCustomPlugin);
begin
  RunAll(msFunctions, meEditorOpened, nil, Script);
end;

function TModules.WithFileProp(const PropName: string): TModule;
var
  M: TModule;
begin
  for M in FRunning do
    if M.HasFileProp(PropName) then
      Exit(M);
  Result := nil;
end;

function TModules.Names: string;
var
  M: TModule;
begin
  Result := '';
  for M in FRunning do
  begin
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + M.Name;
  end;
end;

finalization
  FModules.Free;

end.
