(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ what a script of an ai tool may do: commands ask by what they are registered
  with (uCmdPermit), everything else at the gates (uPermitGates). what the
  tables in uOldCmdRisk ask for must ask here, too }
unit tcAiRisk;

{$mode delphi}

interface

uses
  SysUtils, Classes, TypInfo, RegExpr, fpcunit, testregistry, uScript, uPlugins, uExpression,
  THFileGate, THClipGate, uLog, uCmdCatalog, uCmdPermit, uOldCmdRisk, uCmdEffect, uPermit, uPermitGates,
  uPersistence, uUtils, tcModuleMenus;

type
  TTestAiRisk = class(TTestCase)
  private
    FScript: TScript;
    FEffects: TCmdEffects;
    FHandle: THandle;
    FSeen: string;
    procedure Exec(const Lines: array of string);
    procedure OpenSpecial(Sender: TCustomPlugin; const FName: string;
      const Disp: TPluginFileModes; var Handle: THandle);
    procedure CloseSpecial(Sender: TCustomPlugin; const Handle: THandle);
    procedure PropEffect(Sender: TCustomPlugin; const Handle: THandle;
      const PropName: string; out Effects: TCmdEffects; out Target: string);
    procedure SetProp(Sender: TCustomPlugin; const Handle: THandle;
      const PropName: string; const Data: TPluginVar);
    procedure GetValue(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure SetValue(Plugin: TCustomPlugin; const Value: TPluginVar);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure OldStepsStillAsk;
    procedure ModuleWayAsks;
    procedure FolderInQuestion;
    procedure NetworkLookDenied;
    procedure SwallowedDenialEndsScript;
    procedure ScriptAsksForEveryStep;
    procedure ClipWriterAsksFirst;
    procedure MenuCommandsAllListed;
    procedure NotWeakerThanBefore;
    procedure MenuCommandQuestion;
    procedure UnknownCommandAsks;
    procedure NetworkPathInList;
    procedure ScriptParametersInQuestion;
    procedure SafeScriptDoesNotAsk;
    procedure SettingHasItsOwnEffects;
    procedure DeniedWriteStopsScript;
    procedure DeniedDeleteStopsScript;
    procedure SpecialFileDoesNotAsk;
    procedure PropertyEffectOfTarget;
    procedure PropertyOfClosedHandleAsks;
    procedure DenialCannotBeCaught;
    procedure DenialIsLoggedOnce;
    procedure LocalPaths;
    procedure NetworkPathDenied;
  end;

implementation

const
  NL = #13#10;

var
  Asked: TStringList;
  Answer: Boolean;

function TestGuard(const Actor: TActor; const Text: string;
  const Calls: TCmdCalls; out Said: string): Boolean;
begin
  Asked.Add(Text);
  Result := Answer;
end;

// what CMD.<name> asks for before it runs, '' without a question
function CmdAiQuestion(const Name: string; const Args: array of string): string;
begin
  Asked.Clear;
  try
    CmdPermit(Name, Args);
  except
    on EPermitDenied do ;
  end;
  Result := TrimRight(Asked.Text);
  Asked.Clear;
end;

// why it is refused, without a question
function CmdDenied(const Name: string; const Args: array of string): string;
begin
  Result := '';
  Asked.Clear;
  try
    CmdPermit(Name, Args);
  except
    on E: EPermitDenied do
      Result := E.Message;
  end;
  if Asked.Count > 0 then
    Result := 'asked: ' + Asked[0];
end;

procedure TTestAiRisk.SetUp;
begin
  FScript := TScript.Create;
  Asked := TStringList.Create;
  Answer := False;
  PermitAsk := TestGuard;
  PushActor(akAi);
end;

procedure TTestAiRisk.TearDown;
begin
  PopActor;
  PermitAsk := nil;
  FreeAndNil(Asked);
  FreeAndNil(FScript);
end;

procedure TTestAiRisk.Exec(const Lines: array of string);
var
  S: string;
  i: Integer;
begin
  S := '';
  for i := 0 to High(Lines) do
    S := S + Lines[i] + NL;
  FScript.LoadFromString(S, 'unittest');
  FScript.Run;
end;

{ one script for every command that had a risk of its own. denied, nothing may
  happen and the script may not go on }
procedure TTestAiRisk.OldStepsStillAsk;
const
  STEPS: array[0..11] of record S, Q: string; end = (
    (S: '!CMD.NoSuchCommand 1'; Q: 'Command CMD.NoSuchCommand'),
    (S: 'filedelete ''%f'''; Q: 'Delete a file "%f"'),
    (S: 'filesetprop f, "Modified", 0'; Q: 'Set the property Modified of a file or editor'),
    (S: 'shell "th_none.exe", "a b", 1, "", 0'; Q: 'Start a program "th_none.exe a b"'),
    (S: 'a = shell("th_none.exe", "a b", 1)'; Q: 'Start a program "th_none.exe a b"'),
    (S: 'regwrite ''HKCU\Software\th_none'', "n", "v"'; Q: 'Write to the registry "HKCU\Software\th_none"'),
    (S: 'regwrite ''HKCU\Software\th_none'', "n", 5'; Q: 'Write to the registry "HKCU\Software\th_none"'),
    (S: 'regwrite ''HKCU\Software\th_none'', "n"'; Q: 'Write to the registry "HKCU\Software\th_none"'),
    (S: 'regwrite ''HKCU\Software\th_none'''; Q: 'Write to the registry "HKCU\Software\th_none (delete the whole key)"'),
    (S: 'regwrite ''HKS\th_none'', "n", "v"'; Q: 'Change or delete values that scripts keep for themselves ' +
      '(asked once in this run) "HKS\th_none"'),
    (S: 'f = fileopen(''%f'', "w")'; Q: 'Write a file "%f"'),
    (S: 'f = fileopen(''%f'', "c")'; Q: 'Write a file "%f"')
  );
var
  i: Integer;
  F, Q, Before, S: string;
begin
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'th_airisk_test.ini';
  Before := '[s]'#13#10'n=1'#13#10;
  WriteFileAtomic(F, Before);
  try
    for i := 0 to High(STEPS) do
    begin
      Asked.Clear;
      Q := StringReplace(STEPS[i].Q, '%f', F, [rfReplaceAll]);
      try
        Exec(['var f file, a qword', StringReplace(STEPS[i].S, '%f', F, [rfReplaceAll]),
          'a = shell("th_went_on.exe", "", 1)']);
        Fail(Q + ': the script went on');
      except
        on E: EAssertionFailedError do
          raise;
        on E: Exception do
          AssertEquals(STEPS[i].S + ' (' + E.Message + ')', Q, TrimRight(Asked.Text));
      end;
      with TStringList.Create do
      try
        LoadFromFile(F);
        S := Text;
      finally
        Free;
      end;
      AssertEquals(Q, Before, S);
    end;
  finally
    SysUtils.DeleteFile(F);
  end;
end;

type
  // DoOpenFile is protected
  TOpenPlugin = class(TCustomPlugin);

// functions of modules open files without the script command
procedure TTestAiRisk.ModuleWayAsks;
var
  F: string;
  Raised: Boolean;
begin
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'th_airisk_test.bin';
  Raised := False;
  try
    TOpenPlugin(TCustomPlugin(FScript)).DoOpenFile(F, [pfmCreate]);
  except
    on EPermitDenied do
      Raised := True;
  end;
  AssertTrue('denied', Raised);
  AssertEquals('Write a file "' + F + '"', TrimRight(Asked.Text));
  AssertFalse('made', FileExists(F));
end;

// a folder is called a folder, with and without the backslash at the end
procedure TTestAiRisk.FolderInQuestion;
var
  D: string;

  procedure Denied(Create: Boolean; const Name, Q: string);
  begin
    Asked.Clear;
    try
      if Create then
        GateFolder(Name)
      else
        GateList(Name).Free;
      Fail('not asked');
    except
      on EPermitDenied do
        AssertEquals(Q + ' "' + D + '"', TrimRight(Asked.Text));
    end;
  end;

begin
  D := IncludeTrailingPathDelimiter(GetTempDir) + 'th_airisk_folder\';
  Denied(True, D, 'Create a folder');
  Denied(True, ExcludeTrailingPathDelimiter(D), 'Create a folder');
  AssertFalse('made', DirectoryExists(D));
  Denied(False, D + '*.bin', 'Read a folder');
end;

// whoever passes the error on writes nothing: neither the caller of the script
// nor the batch log
procedure TTestAiRisk.DenialIsLoggedOnce;
const
  STEPS: array[0..1] of string = ('filedelete "C:\th_none.x"', 'a = 1 mod 0');
var
  Mem: TLogMemoryAppender;
  i: Integer;
  Old: TLogLevel;
begin
  Old := LogLevelOf('');
  Mem := TLogMemoryAppender.Create(20);
  LogAddAppender(Mem);
  try
    LogSetLevel('', llInfo);
    for i := 0 to 1 do
    begin
      Mem.Clear;
      try
        Exec(['var a qword', STEPS[i]]);
      except
        on E: Exception do
        begin
          LogException('Script', E, 'x', llWarn);
          AssertEquals('known', i = 0, LogKnows(E));
        end;
      end;
      LogFlush;
      AssertEquals(STEPS[i], 1, Mem.Count);
      if i = 0 then
      begin
        AssertEquals('Permit', Mem.Entry(0).Category);
        AssertTrue('no warning', Mem.Entry(0).Level = llInfo);
        AssertEquals('no stack', '', Mem.Entry(0).Stack);
      end
      else
        AssertEquals('Script', Mem.Entry(0).Category);
    end;
  finally
    LogSetLevel('', Old);
    LogRemoveAppender(Mem);
    Mem.Free;
  end;
end;

// already to look there sends the windows logon away
procedure TTestAiRisk.NetworkLookDenied;
const
  STEPS: array[0..2] of string = (
    'a = fileexists(''\\th-no-such-host\s\x.ini'')',
    'include ''\\th-no-such-host\s\x.ini''',
    'require ''\\th-no-such-host\s\x.ini''');
var
  i: Integer;
  T0: QWord;
begin
  for i := 0 to High(STEPS) do
  begin
    Asked.Clear;
    T0 := GetTickCount64;
    try
      Exec(['var a qword, t text', STEPS[i], 'a = shell("th_went_on.exe", "", 1)']);
    except
    end;
    AssertEquals(STEPS[i], '', TrimRight(Asked.Text));
    AssertTrue('looked there', GetTickCount64 - T0 < 1000);
  end;
end;

type
  TSwallow = class
    procedure Proc(Sender: TCustomPlugin; const Name: string; const Args: TPluginVars);
  end;

// a command that catches everything, and one that says something else
procedure TSwallow.Proc(Sender: TCustomPlugin; const Name: string; const Args: TPluginVars);
begin
  try
    GateDelete('C:\th_none.bin');
  except
    if Length(Args) > 0 then
      raise Exception.Create('something else');
  end;
end;

procedure TTestAiRisk.SwallowedDenialEndsScript;
const
  CMDS: array[0..1] of string = ('!CMD.FileOpen', '!CMD.FileOpen ''C:\x''');
  // with a name the command itself is asked for
  ASKS: array[0..1] of string = ('Delete a file "C:\th_none.bin"',
    'Command CMD.FileOpen: read a file "C:\x"');
var
  Sw: TSwallow;
  i: Integer;
  Raised: Boolean;
begin
  Sw := TSwallow.Create;
  FScript.OnProc := Sw.Proc;
  try
    for i := 0 to 1 do
    begin
      Asked.Clear;
      Raised := False;
      try
        Exec(['errorhandler again', CMDS[i], '@@again', 'filedelete ''C:\th_none2.bin''']);
      except
        Raised := True;
      end;
      AssertTrue(CMDS[i], Raised);
      AssertEquals(CMDS[i], ASKS[i], TrimRight(Asked.Text));
    end;
  finally
    FScript.OnProc := nil;
    Sw.Free;
  end;
end;

// what is allowed for one step is not allowed for the next one
procedure TTestAiRisk.ScriptAsksForEveryStep;
var
  F: string;
begin
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'th_airisk_test.ini';
  Answer := True;
  try
    Exec(['var f file', 'f = fileopen(''' + F + ''', "c")', 'fileclose f', 'f = fileopen(''' + F + ''', "w")',
      'fileclose f', 'filedelete ''' + F + '''']);
    AssertEquals(Asked.Text, 3, Asked.Count);
    AssertFalse('deleted', FileExists(F));
  finally
    SysUtils.DeleteFile(F);
  end;
end;

// ::clipboard is asked for when it is opened, not at the end of the script
procedure TTestAiRisk.ClipWriterAsksFirst;
var
  Raised: Boolean;
begin
  Raised := False;
  try
    TClipWriter.Create.Free;
  except
    on EPermitDenied do
      Raised := True;
  end;
  AssertTrue('denied', Raised);
  AssertEquals('Write to the clipboard', TrimRight(Asked.Text));
end;

// every action of the main window is in the catalog, and nothing else as one
procedure TTestAiRisk.MenuCommandsAllListed;
var
  Lfm, Names, InModules: TStringList;
  R: TRegExpr;
  Info: TCmdInfo;
  i, n: Integer;
begin
  Lfm := TStringList.Create;
  Names := TStringList.Create;
  InModules := ModuleCommandNames;
  R := TRegExpr.Create('^\s*object ac(\w+): T\w*Action\b');
  try
    Lfm.LoadFromFile(ExtractFilePath(ParamStr(0)) + '..\..\src\forms\ffmTinyHexer1Main.lfm');
    for i := 0 to Pred(Lfm.Count) do
      if R.Exec(Lfm[i]) then
        Names.Add(R.Match[1]);
    AssertTrue('no actions found', Names.Count > 100);
    AssertTrue('no commands of modules', InModules.Count > 0);
    Names.AddStrings(InModules);
    for i := 0 to Pred(Names.Count) do
    begin
      AssertTrue('the menu command ' + Names[i] + ' is missing in uCmdMenu',
        CmdCatalog.Find(csMenu, Names[i], Info));
    end;
    n := 0;
    for i := 0 to Pred(CmdCatalog.Count) do
    begin
      Info := CmdCatalog.Item(i);
      // with a dot: of another window, see tcCmdSpec
      if (Info.Space <> csMenu) or (Pos('.', Info.Name) > 0) then
        Continue;
      if Names.IndexOf(Info.Name) < 0 then
      begin
        // the character sets of THHexEditor get their actions at run time
        AssertTrue(Info.Name + ' is no action of the main window',
          Pos('ViewTranslation', Info.Name) = 1);
        Inc(n);
      end;
    end;
    AssertEquals('actions made at run time', 7, n);
  finally
    R.Free;
    InModules.Free;
    Names.Free;
    Lfm.Free;
  end;
end;

{ the risk from the catalog is never lower than the one classified by hand
  (uOldCmdRisk); where it is higher, that was decided }
procedure TTestAiRisk.NotWeakerThanBefore;

  function AtGate(const Info: TCmdInfo): Boolean;
  var
    E: TCmdEffect;
  begin
    for E in Info.Always * GATED_EFFECTS do
      if PermitRule(akAi, [], E, '') = paAsk then
        Exit(True);
    Result := False;
  end;

const
  LOCAL_FILE = 'C:\x\y.bin';
var
  i: Integer;
  Cmd: string;
  AskNone, AskLocal: Boolean;
  Always, WithFile: string;
  Info: TCmdInfo;
begin
  Always := '';
  WithFile := '';
  for i := Low(OLD_CMD_RISKS) to High(OLD_CMD_RISKS) do
  begin
    AssertTrue(OLD_CMD_RISKS[i].Name + ' is not in the catalog',
      CmdCatalog.Find(csMenu, OLD_CMD_RISKS[i].Name, Info));
    Cmd := 'CMD.' + OLD_CMD_RISKS[i].Name;
    AskNone := CmdAiQuestion(Cmd, []) <> '';
    AskLocal := CmdAiQuestion(Cmd, [LOCAL_FILE]) <> '';
    if OLD_CMD_RISKS[i].Risk <> airSafe then
      // before it runs, or where it happens
      AssertTrue(Cmd + ' asked before', (AskNone and AskLocal) or
        AtGate(Info))
    else if AskNone then
      Always := Always + OLD_CMD_RISKS[i].Name + ' '
    else if AskLocal then
      WithFile := WithFile + OLD_CMD_RISKS[i].Name + ' ';
  end;
  AssertEquals('new questions', 'FileCopyPath FileCopyName EditCut EditCopy EditPaste ', Always);
  AssertEquals('new questions with a file', 'FileOpen FileInsertFile FileInsertPartialFile ' +
    'ToolsExecuteScript CompareCompareFile CompareCompareSelFile DiskOpenDrive ' +
    'DiskOpenFileAsDrive MacroRecordStop ', WithFile);
end;

procedure TTestAiRisk.MenuCommandQuestion;
begin
  AssertEquals('safe', '', CmdAiQuestion('CMD.EditUndo', []));
  AssertEquals('the gate knows the file', '', CmdAiQuestion('CMD.FILESAVE', []));
  AssertEquals('nothing asks later', 'Command CMD.EditCopy: write to the clipboard',
    CmdAiQuestion('CMD.EditCopy', []));
  AssertEquals('target', 'Command CMD.FileSaveAs: write a file "C:\x.bin"',
    CmdAiQuestion('CMD.FileSaveAs', ['C:\x.bin']));
  AssertEquals('macro', 'Command cmd.macrorecordstop: write a file "C:\x.thm"',
    CmdAiQuestion('cmd.macrorecordstop', ['C:\x.thm', '1']));
  AssertEquals('macro without a file', '', CmdAiQuestion('CMD.MacroRecordStop', []));
  AssertEquals('dialog only', '', CmdAiQuestion('CMD.ToolsSettings', []));
end;

// what is not in the catalog always asks
procedure TTestAiRisk.UnknownCommandAsks;
begin
  AssertEquals('Command CMD.NoSuchCommand', CmdAiQuestion('CMD.NoSuchCommand', []));
  AssertEquals('Command CMD.PosList.Clear', CmdAiQuestion('CMD.PosList.Clear', []));
  AssertEquals('Command CMD.EditUndo', CmdAiQuestion(' CMD.EditUndo', []));
  AssertEquals('Command', CmdAiQuestion('', []));
end;

// one network path among several files is enough
procedure TTestAiRisk.NetworkPathInList;
begin
  AssertEquals('Command CMD.FileOpen: read a file "C:\a", read a file "C:\b"',
    CmdAiQuestion('CMD.FileOpen', ['C:\a'#13#10'C:\b']));
  AssertEquals('Not allowed by the settings (Tools/Settings, Permissions): Command CMD.FileOpen: ' +
    'read a network path or device "\\server\b"',
    CmdDenied('CMD.FileOpen', ['C:\a'#13#10'\\server\b']));
  AssertEquals('Not allowed by the settings (Tools/Settings, Permissions): Command CMD.FileOpen: ' +
    'read a network path or device "\\server\b"',
    CmdDenied('CMD.FileOpen', ['C:\a'#10'  \\server\b']));
end;

// the parameters reach the question as the command gets them
procedure TTestAiRisk.ScriptParametersInQuestion;
begin
    try
      Exec(['var s text', 's = ''C:\x.htm''', '!CMD.MacroRecordStop s, 1']);
    except
    end;
    AssertEquals('asked', 1, Asked.Count);
    AssertEquals('Command CMD.MacroRecordStop: write a file "C:\x.htm"', Asked[0]);
    // without a file no question; the command itself fails here, there is no program
    Asked.Clear;
    try
      Exec(['!CMD.MacroRecordStop']);
    except
    end;
    AssertEquals('not asked', 0, Asked.Count);
end;

procedure TTestAiRisk.SafeScriptDoesNotAsk;
begin
  Exec(['var a qword', 'a = 6 * 7', 'a = a + 1']);
  AssertEquals(43, FScript.OrdinalVarValue(FScript.LastAssignment));
  AssertEquals(0, Asked.Count);
end;

procedure TTestAiRisk.GetValue(Plugin: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res.T_Value := FSeen;
end;

procedure TTestAiRisk.SetValue(Plugin: TCustomPlugin; const Value: TPluginVar);
begin
  FSeen := Plugin.TextVarValue(Value);
end;

// reading such a variable is free, setting it is asked for
procedure TTestAiRisk.SettingHasItsOwnEffects;
var
  Raised: Boolean;
begin
  FSeen := 'old';
  FScript.AddExtFunc('TESTVALUE', 0, 0, vkText, GetValue, SetValue, [ceCompute], [ceSettings]);
  Exec(['var t text', 't = testvalue']);
  AssertEquals('read', 'old', FScript.TextVarValue(FScript.LastAssignment));
  AssertEquals(Asked.Text, 0, Asked.Count);
  Raised := False;
  try
    Exec(['testvalue = ''new''']);
  except
    Raised := True;
  end;
  AssertTrue('denied', Raised);
  AssertEquals('Set TESTVALUE: change the settings', TrimRight(Asked.Text));
  AssertEquals('not set', 'old', FSeen);
end;

procedure TTestAiRisk.DeniedWriteStopsScript;
var
  F: string;
  Raised: Boolean;
begin
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'th_airisk_test.bin';
  SysUtils.DeleteFile(F);
  Raised := False;
  try
    Exec(['var f file', 'f = fileopen(''' + F + ''', ''c'')', 'fileclose f']);
  except
    Raised := True;
  end;
  AssertTrue('the script went on', Raised);
  AssertEquals(1, Asked.Count);
  AssertTrue(Asked[0], Pos('Write a file "', Asked[0]) = 1);
  AssertFalse('the file was made', FileExists(F));
end;

procedure TTestAiRisk.DeniedDeleteStopsScript;
var
  F: string;
  Raised: Boolean;
begin
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'th_airisk_test.txt';
  with TStringList.Create do
  try
    Text := 'keep';
    SaveToFile(F);
  finally
    Free;
  end;
  Raised := False;
  try
    Exec(['filedelete ''' + F + '''']);
  except
    Raised := True;
  end;
  try
    AssertTrue('the script went on', Raised);
    AssertTrue(Asked.Text, (Asked.Count = 1) and (Pos('Delete a file "', Asked[0]) = 1));
    AssertTrue('the file was deleted', FileExists(F));
  finally
    SysUtils.DeleteFile(F);
  end;
end;

procedure TTestAiRisk.SpecialFileDoesNotAsk;
begin
  // ::browser and the like stay inside the program: no question (the open
  // itself fails here, there is no program)
  try
    Exec(['var f file', 'f = fileopen(''::nosuchfile'', ''w'')']);
  except
  end;
  AssertEquals(Asked.Text, 0, Asked.Count);
end;

procedure TTestAiRisk.OpenSpecial(Sender: TCustomPlugin; const FName: string;
  const Disp: TPluginFileModes; var Handle: THandle);
begin
  Inc(FHandle);
  Handle := FHandle;
end;

procedure TTestAiRisk.CloseSpecial(Sender: TCustomPlugin; const Handle: THandle);
begin
end;

// only the first handle has a known effect
procedure TTestAiRisk.PropEffect(Sender: TCustomPlugin; const Handle: THandle;
  const PropName: string; out Effects: TCmdEffects; out Target: string);
begin
  FSeen := FSeen + 'effect ' + IntToStr(Handle) + ' ' + PropName + '; ';
  Target := 'target ' + IntToStr(Handle);
  Effects := [];
  if Handle = 1 then
    Effects := FEffects;
end;

procedure TTestAiRisk.SetProp(Sender: TCustomPlugin; const Handle: THandle;
  const PropName: string; const Data: TPluginVar);
begin
  FSeen := FSeen + 'set ' + IntToStr(Handle) + ' ' + PropName + '; ';
end;

procedure TTestAiRisk.PropertyEffectOfTarget;
begin
  FScript.OnOpenFile := OpenSpecial;
  FScript.OnCloseFile := CloseSpecial;
  FScript.OnFilePropEffect := PropEffect;
  FScript.OnSetFileProp := SetProp;
  FHandle := 0;
  FSeen := '';
  Answer := True;
  FEffects := [ceUiControl];
  Exec(['var f file, g file', 'f = fileopen(''::a'')', 'g = fileopen(''::b'')',
    'filesetprop f, "raw", 1', 'filesetprop g, "raw", 1']);
  AssertEquals('only the unknown one', 'Set the property raw of target 2', TrimRight(Asked.Text));
  AssertEquals('the handle that is set', 'effect 1 RAW; set 1 RAW; effect 2 RAW; set 2 RAW; ', FSeen);
  // a known effect goes by the rules of the gate
  Asked.Clear;
  FHandle := 0;
  FEffects := [ceUiControl, ceEditorDiscard];
  Exec(['var f file', 'f = fileopen(''::a'')', 'filesetprop f, "raw", 1']);
  AssertEquals('asked once', 1, Asked.Count);
  // nobody says what it does
  Asked.Clear;
  FHandle := 0;
  FScript.OnFilePropEffect := nil;
  Exec(['var f file', 'f = fileopen(''::a'')', 'filesetprop f, "raw", 1']);
  AssertEquals('Set the property raw of a file or editor', TrimRight(Asked.Text));
  // the position is a seek: nobody is asked
  Asked.Clear;
  FHandle := 0;
  // the test has no seek of its own: only the question counts here
  try
    Exec(['var f file', 'f = fileopen(''::a'')', 'filesetprop f, "position", 0']);
  except
  end;
  AssertEquals('position', '', TrimRight(Asked.Text));
end;

// also after another file was opened
procedure TTestAiRisk.PropertyOfClosedHandleAsks;
begin
  FScript.OnOpenFile := OpenSpecial;
  FScript.OnCloseFile := CloseSpecial;
  FScript.OnFilePropEffect := PropEffect;
  FScript.OnSetFileProp := SetProp;
  FHandle := 0;
  FSeen := '';
  FEffects := [ceUiControl];
  try
    Exec(['var f file, g file', 'f = fileopen(''::a'')', 'fileclose f', 'g = fileopen(''::b'')',
      'filesetprop f, "raw", 1']);
    Fail('went on');
  except
    on EAssertionFailedError do
      raise;
    on Exception do ;
  end;
  AssertEquals('Set the property raw of a file or editor', TrimRight(Asked.Text));
  AssertEquals('', FSeen);
end;

procedure TTestAiRisk.DenialCannotBeCaught;
var
  F: string;
  Raised: Boolean;
begin
  // the script tries to catch the denial and ask again
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'th_airisk_test.txt';
  with TStringList.Create do
  try
    Text := 'keep';
    SaveToFile(F);
  finally
    Free;
  end;
  Raised := False;
  try
    Exec(['var n qword', 'n = 0', 'errorhandler again',
      '@@again', 'n = n + 1', 'if n > 3:end:endif',
      'errorhandler again', 'filedelete ''' + F + '''']);
  except
    Raised := True;
  end;
  try
    AssertTrue('the script went on', Raised);
    AssertEquals('asked more than once', 1, Asked.Count);
    AssertTrue('the file was deleted', FileExists(F));
  finally
    SysUtils.DeleteFile(F);
  end;
end;

procedure TTestAiRisk.LocalPaths;
begin
  AssertTrue(IsLocalPath('C:\x\y.bin'));
  AssertTrue(IsLocalPath('relative\y.bin'));
  AssertTrue(IsLocalPath('\\?\C:\long\path.bin'));
  AssertFalse(IsLocalPath('\\server\share\x.bin'));
  AssertFalse(IsLocalPath('//server/share/x.bin'));
  AssertFalse(IsLocalPath('\\?\UNC\server\share\x.bin'));
  AssertFalse(IsLocalPath('\\.\PhysicalDrive0'));
  AssertFalse(IsLocalPath('\??\UNC\server\share\x.bin'));
end;

procedure TTestAiRisk.NetworkPathDenied;
var
  Raised: Boolean;
begin
  // denied without a question: the path is never touched
  Raised := False;
  try
    Exec(['var f file', 'f = fileopen(''\\th-no-such-host\share\x.bin'', ''r'')']);
  except
    Raised := True;
  end;
  AssertTrue('the script went on', Raised);
  AssertEquals('', Asked.Text);
end;

initialization
  RegisterTest(TTestAiRisk);
end.
