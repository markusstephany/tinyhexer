(*
  Tiny Hexer - functional test of the program
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

program testorig;

{ functional test of Tiny Hexer (src). The helpers come from uTestOrig, the program
  itself contains no test code.
  Run with /U3 and U3_APP_DATA_PATH: then the settings file settings.json is kept there
  (u3 mode of the program), the real settings file stays untouched. }

{$mode delphi}{$H+}

uses
  Interfaces, InterfaceBase, LCLProc, uTestStart, uToolsMenu, Windows, StrUtils, Classes, ActnList, SysUtils, Forms, Controls, uUtils, uPersistence, ffmChild, fdlgOpenDisk, fdlgOpenProcess, fdlgWriteProcess, fdlgFindADS,
  ffmTinyHexer1Main, uDialogNotice, uCmdNames, uCmdPermit, uCmdCatalog, uPermit, uVisibleFrame, THHexEditor, THCharsets, THHexEditorEx, uStrings, fdlgFindReplace, ffmEditValue, fdlgConvert, ffmPosList, ffmStructView, uMacro, uMcpGuard, uMcpTools, uScriptTools, uScriptFind, uScriptEvents, uScriptWindow, uRun, uCmdEffect, fpjson, fdlgCalc, fdlgExport, THTabBar, fdlgPalette, uAllModules, uFileMap, uFileMapView, ffmFileMap, uScriptControls, uHostFuncs, fraMenuOptions, fraSetToolbar, fraEditorLook, fraSetLayout, fraSetColors, fdlgSettings, uSettingsPages, uGlobalOptions, fraSetGeneral, fraSetFiles, fraSetEditing, fraSetShortcuts, fraSetKeyboard, fraSetAiTools, uSettings, uRecentFiles, uOptionalMenu, uMcpShared, uPermitRules, Process, fdlgTextBox, Grids, Menus, Math, uTestOrig, uHelp, uLog, uScript, THDocking, THDataTypes, fdlgStrings, fdlgStatusWindow, THClipGate, THThemeEngine, THThemeCore, THScriptFiles, THFields, THLists, Graphics, StdCtrls, ComCtrls, ExtCtrls, Dialogs, uVclDialogs;

const
  // the built program (tools\build.ps1)
  BIN_DIR = '..\..\bin\';

{$R *.res}
{$R ..\..\src\res\tinyhexer_ico.rc}

type
  THelpCatch = class
    Topic: string;
    procedure Catch(const ATopic: string);
  end;

  TConvertAnswer = class
    Swap: Boolean;
    Count: Integer;
    function Answer(ADialog: TForm): Boolean;
  end;

{ like a user: click options, then OK only if enabled }
procedure THelpCatch.Catch(const ATopic: string);
begin
  Topic := ATopic;
end;

function TConvertAnswer.Answer(ADialog: TForm): Boolean;
var
  D: TdlgConvert;
begin
  Inc(Count);
  D := ADialog as TdlgConvert;
  if Swap then
  begin
    D.rbSwap.Checked := True;
    D.rbSwapClick(nil);
    D.cbDataSize.ItemIndex := 0;
    D.cbFromChange(nil);
  end
  else
  begin
    D.cbTo.ItemIndex := D.cbTo.Items.Count - 2;  // Unicode (little endian)
    D.cbFromChange(nil);
  end;
  Result := D.btnOK.Enabled;
end;

type
  // test only: the column widths the hex editor sets (protected)
  TEditorAccess = class(TTHHexEditorEx);

  TGlobalOptionsAnswer = class
    Count, CommandCount: Integer;
    OpenFound: Boolean;
    NotifyShown: Boolean;
    FloatsShown: string;
    OnlyLastPage: Boolean;
    OpenKey: TShortCut;
    ExplorerEnabled: Boolean;
    MappingText: string;
    function Answer(ADialog: TForm): Boolean;
    function ExactAgain(ADialog: TForm): Boolean;
  end;

  // File/Export with the settings of a script
  TExportAnswer = class
    Text: string;            // the settings as they were shown
    Size: Integer;           // of the window with the format before
    KeptOpen, SameSize: Boolean;
    function Answer(ADialog: TForm): Boolean;
  end;

  // the parts of the modules in the settings dialogs
  TSettingsAnswer = class
    AsDefault: Boolean;
    Text: string;
    function Editor(ADialog: TForm): Boolean;
    function Menus(ADialog: TForm): Boolean;
    function AiPageShown(ADialog: TForm): Boolean;
    function AiToolsOff(ADialog: TForm): Boolean;
    function ToolBarNew(ADialog: TForm): Boolean;
    function ToolBarDefault(ADialog: TForm): Boolean;
  end;

  TTextBoxAnswer = class
    Caption, Text: string;
    CopyEnabled, SaveEnabled: Boolean;
    function Answer(ADialog: TForm): Boolean;
  end;

  TCalcAnswer = class
    Start, AfterEq: string;
    Result: Integer;
    function Answer(ADialog: TForm): Boolean;
  end;

function TCalcAnswer.Answer(ADialog: TForm): Boolean;
var
  D: TdlgCalc;

  procedure Keys(const S: string);
  var
    i: Integer;
    k: Char;
  begin
    for i := 1 to Length(S) do
    begin
      k := S[i];
      D.FormKeyPress(D, k);
    end;
  end;

begin
  D := ADialog as TdlgCalc;
  Start := D.edDisplay.Caption;
  D.csbCClick(nil);
  Keys('1a+5*(2+1)=');
  AfterEq := D.edDisplay.Caption;
  Self.Result := D.ModalResult;
  Result := True;
end;

var
  HelpCatch: THelpCatch;
  Failed: Integer = 0;
  ExeDir: string;
  M: TfmTinyHexer1Main;
  Dir, DataFile: string;
  Data, Saved: RawByteString;
  Found: string;
  SL: TStringList;
  OldDir: string;
  I, J: Integer;
  Res: LRESULT;
  C, C2: TfmChild;
  E: TTHHexEditorEx;
  BM: TTHBookMark;
  FD: TdlgFindReplace;
  VE: TfmEditValue;
  Key: Word;
  RB: TRect;
  ScriptDir, ScriptErr, OldIncludePath: string;
  ScriptFiles, ScriptOut: TStringList;
  ScriptOpts: TScriptOptions;
  ScriptErrors: Integer;
  EventFiles: TScriptFiles;
  CA: TConvertAnswer;
  PL: TfmPosList;
  Data2: string;
  W: Integer;
  CalcA: TCalcAnswer;
  CalcV: Int64;
  B: Boolean;
  GA: TGlobalOptionsAnswer;
  StatusForm: TForm;
  StatusShown: Boolean;
  EA: TExportAnswer;
  O2: TfmChild;
  TileR1, TileR2: TRect;
  TBA: TTextBoxAnswer;
  MI: TMenuItem;
  Keys: TStrings;
  MO: TMcpOptions;
  SA: TSettingsAnswer;
  DiskInfo: TOpenDiskInfo;
  DiskChild: TfmChild;
  ProcInfo: TMyProcessMemoryInfo;
  ProcBuf: Pointer;
  Wnd: HWND;
  TitleBuf: string;

procedure Check(const What: string; Ok: Boolean; const Detail: string = '');
begin
  if Ok then
    WriteLn('OK      ', What, ' ', Detail)
  else
  begin
    WriteLn('FEHLER  ', What, ' ', Detail);
    Inc(Failed);
  end;
end;

type
  TModuleCommandTest = record
    Name: string;
    Alone, WithFile: string; // the effects the user is asked for, without/with a file
  end;

const
  { what the modules say about their commands (they register them themselves), as
    the question of an ai tool. at least as strict as it was classified by hand }
  WR = 'write a file';
  RD = 'read a file';
  RC = 'read the clipboard';
  MODULE_COMMANDS: array[0..18] of TModuleCommandTest = (
    (Name: 'FileExport'; Alone: ''; WithFile: ''),
    (Name: 'FileImport'; Alone: ''; WithFile: RD + ' "C:\x"'),
    (Name: 'FileImportCurrent'; Alone: ''; WithFile: RD + ' "C:\x"'),
    (Name: 'FileImportCurrentFromClipboard'; Alone: RC; WithFile: RC),
    (Name: 'FileImportFromClipboard'; Alone: RC; WithFile: RC),
    (Name: 'FileOpenGroup'; Alone: ''; WithFile: RD + ' "C:\x"'),
    // a command of the program: the gate asks for the file chosen (tcModuleMenus)
    (Name: 'FileSaveGroup'; Alone: ''; WithFile: WR + ' "C:\x"'),
    (Name: 'FileStatistics'; Alone: ''; WithFile: WR + ' "C:\x"'),
    (Name: 'FileProperties'; Alone: ''; WithFile: ''),
    (Name: 'FileReopenCleanup'; Alone: ''; WithFile: ''),
    (Name: 'ViewHighlightValues'; Alone: 'change the settings'; WithFile: 'change the settings'),
    (Name: 'EditPasteToNew'; Alone: RC; WithFile: RC),
    (Name: 'ToolsManageADS'; Alone: ''; WithFile: ''),
    (Name: 'EditFindEditor'; Alone: ''; WithFile: ''),
    (Name: 'EditExtractStrings'; Alone: ''; WithFile: ''),
    (Name: 'ToolsStatusWindow'; Alone: ''; WithFile: ''),
    (Name: 'ToolsFileMap'; Alone: ''; WithFile: ''),
    (Name: 'ToolsScriptsRescan'; Alone: ''; WithFile: ''),
    // the start asks, with the name of the script (tcModuleMenus)
    (Name: 'ToolsScripts_probe01'; Alone: ''; WithFile: ''));

var
  AskedText: string;

function AskTest(const Actor: TActor; const Text: string; const Calls: TCmdCalls; out Said: string): Boolean;
begin
  AskedText := Text;
  Result := False;
end;

var
  AskedAll: string;
  AskedCount: Integer;

function AllowTest(const Actor: TActor; const Text: string; const Calls: TCmdCalls; out Said: string): Boolean;
begin
  AskedAll := AskedAll + Text + '; ';
  Inc(AskedCount);
  Result := True;
end;

// what an ai tool is asked for before the command runs
function CmdAiQuestion(const Name: string; const Args: array of string): string;
var
  Old: TPermitAsk;
begin
  AskedText := '';
  Old := PermitAsk;
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AskTest;
  PushActor(akAi);
  try
    try
      CmdPermit(Name, Args);
    except
      on EPermitDenied do ;
    end;
  finally
    PopActor;
    PermitAsk := Old;
  end;
  Result := AskedText;
end;

procedure CheckModuleCommands;
var
  C: TModuleCommandTest;

  procedure Ask(const Expected: string; const Args: array of string; const Kind: string);
  var
    S, Q: string;
  begin
    S := '';
    if Expected <> '' then
      S := 'Command CMD.' + C.Name + ': ' + Expected;
    Q := CmdAiQuestion('CMD.' + C.Name, Args);
    Check('Modulbefehl ' + C.Name + ' ' + Kind,
      (CmdResolve(C.Name).Kind <> crkUnknown) and (Q = S), Q);
  end;

begin
  for C in MODULE_COMMANDS do
  begin
    Ask(C.Alone, [], 'ohne Datei');
    Ask(C.WithFile, ['C:\x'], 'mit Datei');
  end;
  // its first parameter is the format
  C := MODULE_COMMANDS[0];
  Ask(WR + ' "C:\x"', ['html', 'C:\x'], 'mit Format und Datei');
end;

{ the form of a script is a top level window owned by the main window: as a
  child window it stayed behind other programs when the user came back over the
  task bar }
procedure CheckScriptForms;
var
  F: TScriptForm;
  B: TFormBorderStyle;
  Before, After: TRect;

  procedure Settle;
  var
    i: Integer;
  begin
    for i := 1 to 20 do
    begin
      Application.ProcessMessages;
      Sleep(10);
    end;
  end;

  // Upper is above Lower
  function IsAbove(Upper, Lower: HWND): Boolean;
  begin
    repeat
      Lower := GetWindow(Lower, GW_HWNDPREV);
    until (Lower = 0) or (Lower = Upper);
    Result := Lower <> 0;
  end;

begin
  // what the task bar sends
  F := TScriptForm.Create(nil);
  try
    F.BorderStyle := bsSizeable;
    F.SetBounds(200, 200, 300, 200);
    F.Show;
    VclAdjust(F);
    Settle;
    Check('Skriptfenster: über dem Hauptfenster', IsAbove(F.Handle, Application.MainForm.Handle));
    GetWindowRect(F.Handle, Before);
    SendMessage(F.Handle, WM_SYSCOMMAND, SC_MINIMIZE, 0);
    Settle;
    Check('Skriptfenster: minimiert, das Hauptfenster nicht', IsIconic(F.Handle) and
      not IsIconic(Application.MainForm.Handle));
    SendMessage(F.Handle, WM_SYSCOMMAND, SC_RESTORE, 0);
    Settle;
    GetWindowRect(F.Handle, After);
    Check('Skriptfenster: wieder da', not IsIconic(F.Handle) and IsWindowVisible(F.Handle) and
      EqualRect(Before, After) and IsAbove(F.Handle, Application.MainForm.Handle),
      Format('%d x %d', [After.Width, After.Height]));
    SendMessage(Application.MainForm.Handle, WM_SYSCOMMAND, SC_MINIMIZE, 0);
    Settle;
    Check('Skriptfenster: weg mit dem Hauptfenster', not IsWindowVisible(F.Handle));
    RestoreProgram;
    Settle;
    Check('Skriptfenster: mit dem Hauptfenster wieder da', IsWindowVisible(F.Handle) and
      not IsIconic(F.Handle) and IsAbove(F.Handle, Application.MainForm.Handle));
  finally
    F.Free;
  end;
  for B := Low(TFormBorderStyle) to High(TFormBorderStyle) do
  begin
    F := TScriptForm.Create(nil);
    try
      F.BorderStyle := B;
      F.HandleNeeded;
      VclAdjust(F);
      Check(Format('Skriptfenster, Rahmen %d: gehört dem Hauptfenster', [Ord(B)]),
        (GetWindow(F.Handle, GW_OWNER) = Application.MainForm.Handle) and
        (GetWindowLong(F.Handle, GWL_STYLE) and WS_CHILD = 0),
        IntToHex(GetWindowLong(F.Handle, GWL_STYLE), 8));
    finally
      F.Free;
    end;
  end;
end;

function ReadBytes(const FN: string): RawByteString;
var
  S: TFileStream;
begin
  S := TFileStream.Create(FN, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, S.Size);
    if S.Size > 0 then
      S.ReadBuffer(Result[1], S.Size);
  finally
    S.Free;
  end;
end;

{ processes messages until AN messages are counted, at most AMs milliseconds }
procedure WaitMessages(AN: Integer; AMs: Cardinal);
var
  t: QWord;
begin
  t := GetTickCount64 + AMs;
  repeat
    Application.ProcessMessages;
    Sleep(20);
  until (M.MessageCount >= AN) or (GetTickCount64 > t);
end;

{ runs the action; result = text of an exception or '' }
function Catch(AAction: TBasicAction): string;
begin
  Result := '';
  try
    AAction.Execute;
    Application.ProcessMessages;
  except
    on X: Exception do
      Result := X.Message;
  end;
end;

// the button of the find dialog; the data then, or the error
function ReplaceAllNow: string;
begin
  try
    FD.btnReplaceAllClick(nil);
    Application.ProcessMessages;
    SetLength(Data, E.DataSize);
    if Data <> '' then
      E.ReadBuffer(Data[1], 0, Length(Data));
  except
    on X: Exception do
      Data := X.Message;
  end;
  Result := Data;
end;

procedure TryFind;
begin
  try
    FD.btnFindClick(nil);
  except
    // not found
  end;
  Application.ProcessMessages;
end;

function Buttons: string;
begin
  Result := '--';
  if FD.btnReplace.Enabled then
    Result[1] := 'R';
  if FD.btnReplaceAll.Enabled then
    Result[2] := 'A';
end;

// the page with this name, shown
function PageOf(ADialog: TForm; const Name: string): TSettingsPage;
var
  D: TdlgSettings;
begin
  D := ADialog as TdlgSettings;
  if not D.Pages.SelectPage(Name) then
    raise Exception.Create('no page ' + Name);
  Result := D.Pages.Current;
end;

// layout for this file, a color on the other page keeps it
function TSettingsAnswer.Editor(ADialog: TForm): Boolean;
var
  D: TdlgSettings;
begin
  D := ADialog as TdlgSettings;
  Text := D.Caption + ': ' + StringReplace(Trim(D.lbNav.Items.Text), LineEnding, ', ', [rfReplaceAll]);
  (PageOf(D, 'layout') as TLayoutSettings).cbRulerBar.Checked := False;
  with PageOf(D, 'colors') as TColorSettings do
  begin
    if Hexer.ShowRuler then
      Text := Text + ' (ruler)';
    cbColors.ItemIndex := 5;
    cbColorsSelect(cbColors);
    cbFore.Selected := $123456;
    cbForeSelect(cbFore);
  end;
  (PageOf(D, 'colors') as TColorSettings).cbDefault.Checked := AsDefault;
  Result := True;
end;

function TSettingsAnswer.AiPageShown(ADialog: TForm): Boolean;
begin
  Text := (ADialog as TdlgSettings).lbTitle.Caption + ': ' +
    BoolToStr((ADialog as TdlgSettings).lbNav.Items.IndexOf('AI tools') >= 0, True);
  Result := False;
end;

function TSettingsAnswer.AiToolsOff(ADialog: TForm): Boolean;
begin
  (PageOf(ADialog, 'aitools') as TAiToolsSettings).cbEnabled.Checked := False;
  Result := True;
end;

// the first button (New) behind the second
function TSettingsAnswer.ToolBarNew(ADialog: TForm): Boolean;
begin
  with PageOf(ADialog, 'toolbar') as TToolbarSettings do
  begin
    lvCurrent.ItemIndex := 0;
    btnDownClick(nil);
  end;
  Result := True;
end;

function TSettingsAnswer.ToolBarDefault(ADialog: TForm): Boolean;
begin
  (PageOf(ADialog, 'toolbar') as TToolbarSettings).btnResetClick(nil);
  Result := True;
end;

function TSettingsAnswer.Menus(ADialog: TForm): Boolean;
begin
  Text := (ADialog as TdlgSettings).lbTitle.Caption;
  with PageOf(ADialog, 'menus') as TMenuSettings do
    cbUseToolsMenu.Checked := not cbUseToolsMenu.Checked;
  Result := True;
end;

// the format with settings is chosen in the list; the first number is wrong
function TExportAnswer.Answer(ADialog: TForm): Boolean;
var
  D: TdlgExport;
  Width, Skip, Url: TWinControl;
  i: Integer;
begin
  D := ADialog as TdlgExport;
  Size := D.Height;
  D.cbFormat.ItemIndex := D.cbFormat.Items.IndexOf('Test settings');
  D.cbFormatSelect(nil);
  Application.ProcessMessages;
  SameSize := D.Height = Size;
  Width := nil;
  Skip := nil;
  Url := nil;
  for i := 0 to D.ComponentCount - 1 do
    if (D.Components[i] is TWinControl) and (TWinControl(D.Components[i]).Parent is TPanel) and
      TWinControl(D.Components[i]).Parent.Visible then
      if D.Components[i] is TTHComboBox then
        Width := TWinControl(D.Components[i])
      else if D.Components[i] is TTHEdit then
        Skip := TWinControl(D.Components[i])
      else if D.Components[i] is TCheckBox then
        Url := TWinControl(D.Components[i]);
  Text := (Width as TTHComboBox).Text + '|' + (Skip as TTHEdit).Text + '|' + BoolToStr((Url as TCheckBox).Checked, 'yes', 'no');
  (Width as TTHComboBox).ItemIndex := 2;
  (Url as TCheckBox).Checked := False;
  (Skip as TTHEdit).Text := '999';
  D.cbClip.Checked := True;
  D.btnOK.Click;
  KeptOpen := D.ModalResult = mrNone;
  (Skip as TTHEdit).Text := '0x20';
  D.btnOK.Click;
  Result := D.ModalResult = mrOk;
end;

// only one setting, back to its default
function TGlobalOptionsAnswer.ExactAgain(ADialog: TForm): Boolean;
begin
  (PageOf(ADialog as TdlgSettings, 'general') as TGeneralSettings).cbFloats.ItemIndex := 0;
  Result := True;
end;

function RunScriptE(const AText: string): string; forward;

{ plays a recorded macro that may paste. an error is a failed check and does not end the
  run: EditPaste is "not available" while another program has the clipboard open }
procedure PlayMacro(const AText: string);
var
  S: string;
begin
  S := RunScriptE(AText);
  if S <> '' then
    Check('Makro läuft durch', False, S + ' ' + AText);
end;

type
  { the program asks for a format only if the clipboard holds data of others: another
    program has written into it during the test }
  TForeignClip = class
    function Answer(ADialog: TForm): Boolean;
  end;

var
  ForeignClip: TForeignClip;

function TForeignClip.Answer(ADialog: TForm): Boolean;
begin
  Check('Zwischenablage: eigene Daten noch da', False, 'ein anderes Programm hat hineingeschrieben');
  Result := False;
end;

{ the active window begins with a single and a double: value editor, the two in "interpret",
  a script with TEXT() and DATA2VALUE() }
function FloatTexts: string;
var
  Tools: TTHMcpTools;

  function Interpreted(Offset: Integer; const Name: string): string;
  var
    Args: TJSONObject;
    Failed: Boolean;
    L: TStringList;
    S: string;
  begin
    Result := '?';
    Args := TJSONObject.Create;
    L := TStringList.Create;
    try
      Args.Add('offset', Offset);
      L.Text := Tools.CallTool('interpret', Args, Failed);
      for S in L do
        if Pos(Name, S) = 1 then
          Result := Trim(Copy(S, Pos('LE:', S) + 3, Pos('BE:', S) - Pos('LE:', S) - 3));
    finally
      L.Free;
      Args.Free;
    end;
  end;

begin
  Tools := TTHMcpTools.Create;
  try
    Result := fmEditValue.edValue.Text + ' ' + Interpreted(0, 'float32') + ' ' + Interpreted(4, 'float64') + ' | ' +
      RunScriptE('var f single d double t text'#13#10'f = 2.8'#13#10'd = 0.1'#13#10't = text(d)'#13#10 +
      'msgbox text(f) + " " + t + " " + data2value(data2text(f), "float32")');
  finally
    Tools.Free;
  end;
end;

function FileText(const Name: string): string;
var
  St: TStringStream;
begin
  St := TStringStream.Create('');
  try
    St.LoadFromFile(Name);
    Result := St.DataString;
  finally
    St.Free;
  end;
end;

{ the first float32 of the status window, and what the structure script prints when it runs
  again }
function FloatsInWindows(const AScript: string): string;
var
  F: TForm;
  S: string;
  i: Integer;
begin
  Result := '?';
  TdlgStatusWindow.GetWindow(F);
  with (F as TdlgStatusWindow).lvData do
    for i := Items.Count - 1 downto 0 do
      if Pos('SINGLE Float', Items[i].Caption) > 0 then
        Result := Items[i].SubItems[0];
  fmStructView.LoadScript(AScript);
  if not fmStructView.Visible then
    fmStructView.UpdateStructure;
  Application.ProcessMessages;
  // below the title
  S := Trim(fmStructView.OutputText);
  Result := Result + ' | ' + Trim(Copy(S, Pos(#10, S) + 1, MaxInt));
end;

{ like a user: lower case, no backups, replacement character '#', undo 64 KB,
  keyboard remapping in the text field, change the shortcut of File/Open }
function TGlobalOptionsAnswer.Answer(ADialog: TForm): Boolean;
var
  D: TdlgSettings;
  G: TGeneralSettings;
  F: TFileSettings;
  E: TEditingSettings;
  S: TShortcutSettings;
  K: TKeyboardSettings;
  I: Integer;
begin
  Inc(Count);
  D := ADialog as TdlgSettings;
  G := PageOf(D, 'general') as TGeneralSettings;
  F := PageOf(D, 'files') as TFileSettings;
  E := PageOf(D, 'editing') as TEditingSettings;
  S := PageOf(D, 'shortcuts') as TShortcutSettings;
  K := PageOf(D, 'keyboard') as TKeyboardSettings;
  CommandCount := S.lvCommands.Items.Count;
  ExplorerEnabled := G.cbExplorerIntegration.Enabled;
  OnlyLastPage := K.Visible and not (G.Visible or F.Visible or E.Visible or S.Visible) and
    (D.lbTitle.Caption = 'Keyboard mapping');
  E.cbHexLowerCase.Checked := True;
  F.cbCreateBackups.Checked := False;
  F.cbCreateBackupsClick(F.cbCreateBackups);
  E.edRepl.Text := '#';
  E.edCMaxUndo.Text := '64';
  F.cbWatchFC.Checked := True;
  FloatsShown := G.cbFloats.Text;
  G.cbFloats.ItemIndex := 1;
  NotifyShown := G.cbNotify.Checked;
  G.cbNotify.Checked := False;
  K.sbKeyCharNewClick(nil);
  K.edKeyCharFrom.Text := 'a';
  K.edKeyCharTo.Text := '0x41';
  if K.lvKeyChar.Items.Count > 0 then
    MappingText := K.lvKeyChar.Items[0].Caption;
  // a character without a place in the ansi code page; a number not finished
  // changes nothing
  K.sbKeyCharNewClick(nil);
  K.edKeyCharFrom.Text := #$D0#$96;
  K.edKeyCharTo.Text := '0x20AC';
  K.edKeyCharTo.Text := '0xg';
  MappingText := MappingText + ', ' + K.lvKeyChar.Items[1].Caption;
  OpenFound := S.SelectCommand('File', 'Open...');
  if OpenFound then
  begin
    OpenKey := S.edShortcut.HotKey;
    S.edShortcut.TakeKey(Ord('K'), [ssCtrl, ssShift]);
  end;
  Result := True;
end;

function TTextBoxAnswer.Answer(ADialog: TForm): Boolean;
begin
  with ADialog as TdlgTextBox do
  begin
    Self.Caption := Caption;
    Self.Text := memText.Text;
    CopyEnabled := btnCopy.Enabled;
    SaveEnabled := btnSave.Enabled;
  end;
  Result := True;
end;

// all scripts (*.ths) below ADir (recursive), sorted
procedure ListScripts(const ADir: string; AList: TStrings);
var
  SR: TSearchRec;
begin
  if FindFirst(ADir + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then
        Continue;
      if (SR.Attr and faDirectory) <> 0 then
        ListScripts(ADir + SR.Name + '\', AList)
      else if SameText(ExtractFileExt(SR.Name), '.ths') then
        AList.Add(ADir + SR.Name);
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

procedure WriteBytes(const FN: string; const AData: RawByteString);
var
  S: TFileStream;
begin
  S := TFileStream.Create(FN, fmCreate);
  try
    if AData <> '' then
      S.WriteBuffer(AData[1], Length(AData));
  finally
    S.Free;
  end;
end;

{ the list of the structure viewer with "Only matching types": the types that fit,
  and a single one runs at once }
type
  TErrorCount = class
    Count: Integer;
    Last: string;
    procedure Catch(Sender: TObject; E: Exception);
  end;

procedure TErrorCount.Catch(Sender: TObject; E: Exception);
begin
  Inc(Count);
  Last := E.ClassName + ': ' + E.Message;
end;

{ an AI tool opens files while the main window is minimized and new windows are
  maximized: the second window was an endless correction of its size between lcl
  and windows, and the error message of that ended the program }
procedure MinimizedNextToMaximized;

  procedure Wait;
  var
    I: Integer;
  begin
    for I := 1 to 20 do
    begin
      Application.ProcessMessages;
      Sleep(10);
    end;
  end;

var
  Errors: TErrorCount;
  OldHandler, OldCircular: TExceptionEvent;
  OldMaximize: Boolean;
  First, Second: TfmChild;
  P: TWindowPlacement;
begin
  Errors := TErrorCount.Create;
  OldHandler := Application.OnException;
  OldCircular := Application.OnCircularException;
  OldMaximize := M.FGlobalOpts.MaximizeNewChildren;
  Application.OnException := Errors.Catch;
  Application.OnCircularException := Errors.Catch;
  M.FGlobalOpts.MaximizeNewChildren := True;
  try
    SendMessage(M.Handle, WM_SYSCOMMAND, SC_MINIMIZE, 0);
    Wait;
    First := M.NewEditorWindow('', True).Parent as TfmChild;
    Wait;
    Second := M.NewEditorWindow('', True).Parent as TfmChild;
    Wait;
    Check('Minimiert: zwei maximierte Editorfenster ohne Fehler', Errors.Count = 0,
      Format('%d, %s', [Errors.Count, Errors.Last]));
    RestoreProgram;
    Wait;
    Check('Minimiert: danach ist das zweite maximiert', IsZoomed(Second.Handle));
    P := Default(TWindowPlacement);
    P.length := SizeOf(P);
    GetWindowPlacement(Second.Handle, @P);
    Check('Minimiert: das zweite hat darunter eine normale Größe',
      (P.rcNormalPosition.Width > 200) and (P.rcNormalPosition.Height > 100),
      Format('%d x %d', [P.rcNormalPosition.Width, P.rcNormalPosition.Height]));
    M.FGlobalOpts.MaximizeNewChildren := False;
    SendMessage(GetParent(Second.Handle), WM_MDIRESTORE, Second.Handle, 0);
    Second.Close;
    First.Close;
    Wait;
  finally
    M.FGlobalOpts.MaximizeNewChildren := OldMaximize;
    Application.OnException := OldHandler;
    Application.OnCircularException := OldCircular;
    Errors.Free;
  end;
end;

procedure CheckMatchingTypes(M: TfmTinyHexer1Main; const ASamples: string);
const
  OUTPUT = 'var f file'#13#10'f = fileopen("::browser", "c")'#13#10'filewrite f "seen by %s ", params(0)'#13#10'fileclose f'#13#10;

  procedure Script(const Name, Detect, Group: string);
  begin
    WriteBytes(ScriptsFolder + 'Structure Viewer\' + Name + '.ths', 'option title, "' + Name + '"'#13#10 +
      'option target, structureviewer'#13#10'option detect, "' + Detect + '"'#13#10 + Group + Format(OUTPUT, [Name]));
  end;

  procedure Wait;
  var
    T: QWord;
  begin
    T := GetTickCount64;
    repeat
      Application.ProcessMessages;
      Sleep(10);
    until GetTickCount64 - T > 500;
  end;

  function List: string;
  begin
    Result := StringReplace(Trim(fmStructView.cbScripts.Items.Text), LineEnding, ',', [rfReplaceAll]);
  end;

var
  Box: TTHGroupComboBox;

  function Key(Code: Word): Integer;
  begin
    SendMessage(Box.Handle, WM_KEYDOWN, Code, 1);
    SendMessage(Box.Handle, WM_KEYUP, Code, 1);
    Application.ProcessMessages;
    Result := Box.ItemIndex;
  end;

  // in the open list
  function ClickRow(Row: Integer): Integer;
  var
    CI: TComboBoxInfo;
    Pos: LPARAM;
  begin
    SendMessage(Box.Handle, CB_SHOWDROPDOWN, 1, 0);
    CI := Default(TComboBoxInfo);
    CI.cbSize := SizeOf(CI);
    GetComboBoxInfo(Box.Handle, @CI);
    Pos := MAKELPARAM(20, Row * Box.ItemHeight + 5);
    SendMessage(CI.hwndList, WM_MOUSEMOVE, 0, Pos);
    SendMessage(CI.hwndList, WM_LBUTTONDOWN, MK_LBUTTON, Pos);
    SendMessage(CI.hwndList, WM_LBUTTONUP, 0, Pos);
    Application.ProcessMessages;
    Result := Box.ItemIndex;
  end;

var
  Child: TfmChild;
  Name: string;
begin
  ForceDirectories(ScriptsFolder + 'Structure Viewer');
  Script('all', '510: 55 AA', '');
  Script('fat', '0: EB; 510: 55 AA', 'option group, "Drives"'#13#10);
  Script('png', '0: 89 ''PNG''', 'option group, "Images"'#13#10);
  try
    fmStructView.ClearScript;
    fmStructView.acStructStartAtZero.Checked := True;
    fmStructView.acStructMatchingTypes.Checked := False;
    fmStructView.Show;
    fmStructView.UpdateScriptsCombo;
    Check('Typenliste: alle', List = 'Drives,fat,Images,png,Other,all', List);
    Child := M.OpenFile(ASamples + 'png.bin', True);
    fmStructView.acStructMatchingTypes.Execute;
    Wait;
    Check('Typenliste: nur einer passt', (List = 'png') and (fmStructView.cbScripts.ItemIndex = 0), List);
    Check('Typenliste: der eine läuft', Pos('seen by png', fmStructView.OutputText) > 0, fmStructView.OutputText);
    M.OpenFile(ASamples + 'fat.bin', True);
    Wait;
    Check('Typenliste: genauester zuerst', List = 'fat,all', List);
    Check('Typenliste: bei zweien läuft keiner', Pos('seen by', fmStructView.OutputText) = 0);
    M.OpenFile(ASamples + 'gif.bin', True);
    Wait;
    Check('Typenliste: keiner passt', List = 'No matching type', List);
    Check('Typenliste: Hinweis statt alter Ausgabe', Pos('No matching type', fmStructView.OutputText) > 0, fmStructView.OutputText);
    Child.BringToFront;
    Child.Show;
    Wait;
    Check('Typenliste: anderes Fenster', List = 'png', List);
    // not from offset 0 any more
    fmStructView.acStructStartAtZero.Checked := False;
    Child.Editor.SelStart := 4;
    fmStructView.ClearScript;
    fmStructView.DataChanged;
    Wait;
    Check('Typenliste: am Cursor nichts, dann ab 0', (List = 'png') and fmStructView.acStructStartAtZero.Checked and
      (Pos('seen by png 1', fmStructView.OutputText) > 0), List + ' ' + fmStructView.OutputText);
    fmStructView.acStructStartAtZero.Execute;
    Wait;
    Check('Typenliste: Schalter bleibt aus', (List = 'No matching type') and
      not fmStructView.acStructStartAtZero.Checked, List);
    Script('chunk', '0: ''IHDR''', '');
    fmStructView.UpdateScriptsCombo;
    Child.Editor.SelStart := 12;
    fmStructView.DataChanged;
    Wait;
    Check('Typenliste: der am Cursor geht vor', (List = 'chunk') and
      (Pos('seen by chunk 0', fmStructView.OutputText) > 0), List + ' ' + fmStructView.OutputText);
    SysUtils.DeleteFile(ScriptsFolder + 'Structure Viewer\chunk.ths');
    Script('ondisk', 'SOURCE=disk/image; 0: 89 ''PNG''', '');
    Script('onfile', 'SOURCE=file; 0: 89 ''PNG''', '');
    Child.Editor.SelStart := 0;
    fmStructView.UpdateScriptsCombo;
    Check('Typenliste: Herkunft zählt', List = 'onfile,png', List);
    SysUtils.DeleteFile(ScriptsFolder + 'Structure Viewer\ondisk.ths');
    SysUtils.DeleteFile(ScriptsFolder + 'Structure Viewer\onfile.ths');
    fmStructView.UpdateScriptsCombo;
    fmStructView.acStructMatchingTypes.Execute;
    Check('Typenliste: wieder alle', List = 'Drives,fat,Images,png,Other,all', List);
    // the headings cannot be chosen
    fmStructView.ClearScript;
    Box := fmStructView.cbScripts;
    // windows goes on from the last line, also after ItemIndex := -1
    Box.ItemIndex := 1;
    Name := IntToStr(Key(VK_DOWN));
    Name := Name + IntToStr(Key(VK_DOWN));
    Name := Name + IntToStr(Key(VK_UP));
    Check('Typenliste: Pfeil überspringt Überschrift', Name = '353', Name);
    Check('Typenliste: gewählter läuft', Pos('seen by png', fmStructView.OutputText) > 0, fmStructView.OutputText);
    Check('Typenliste: Pos1 und Ende', (Key(VK_END) = 5) and (Key(VK_HOME) = 1) and (Key(VK_UP) = 1),
      IntToStr(Box.ItemIndex));
    Check('Typenliste: Klick auf Überschrift', ClickRow(2) = 1, IntToStr(Box.ItemIndex));
    Check('Typenliste: Klick auf Eintrag', ClickRow(3) = 3, IntToStr(Box.ItemIndex));
    Check('Typenliste: Klick läuft', Pos('seen by png', fmStructView.OutputText) > 0, fmStructView.OutputText);
  finally
    fmStructView.acStructStartAtZero.Checked := True;
    fmStructView.acStructMatchingTypes.Checked := False;
    fmStructView.ClearScript;
    fmStructView.Hide;
    for Name in ['all', 'fat', 'png'] do
      SysUtils.DeleteFile(ScriptsFolder + 'Structure Viewer\' + Name + '.ths');
    fmStructView.UpdateScriptsCombo;
  end;
end;

{ the structure viewer scripts on the samples in tests\struct: <script>.bin or
  <script>.<what>.bin, the output as text in the .expected next to it. the output
  goes to struct\ in the work folder }
procedure CheckStructScripts(M: TfmTinyHexer1Main; const AScripts, ASamples, ADir: string);
var
  SR: TSearchRec;
  Child, Other: TfmChild;
  Info: TOpenDiskInfo;
  Got, Expected: TStringList;
  S, Name: string;
  Cancel, Failed: Boolean;
  Count: Integer;
  Tools: TTHMcpTools;
  Args: TJSONObject;
  Old: TPermitAsk;
begin
  ForceDirectories(ADir + 'struct');
  Got := TStringList.Create;
  Expected := TStringList.Create;
  try
    fmStructView.acStructStartAtZero.Checked := True;
    Count := 0;
    if FindFirst(ASamples + '*.bin', faAnyFile, SR) = 0 then
    try
      repeat
        Inc(Count);
        Child := M.OpenFile(ASamples + SR.Name, True);
        Name := Copy(SR.Name, 1, Pos('.', SR.Name) - 1);
        // a script that ends with an error shows it and aborts
        try
          fmStructView.LoadScript(AScripts + Name + '.ths');
          if not fmStructView.Visible then
            fmStructView.UpdateStructure;
        except
          on EAbort do ;
        end;
        Application.ProcessMessages;
        Got.Text := StringReplace(fmStructView.OutputText, ASamples, '', [rfReplaceAll]);
        Got.SaveToFile(ADir + 'struct\' + ChangeFileExt(SR.Name, '.expected'));
        Expected.Clear;
        if FileExists(ChangeFileExt(ASamples + SR.Name, '.expected')) then
          Expected.LoadFromFile(ChangeFileExt(ASamples + SR.Name, '.expected'));
        // only an expected error message may be that short
        Check('Struktur: ' + SR.Name, Got.Equals(Expected) and
          ((Got.Count > 5) or (Pos(#10'Error: ', Expected.Text) > 0)),
          'siehe ' + ADir + 'struct\');
        Child.Editor.Modified := False;
        Child.Close;
        Application.ProcessMessages;
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
    Check('Struktur: Beispiele gefunden', Count > 5, IntToStr(Count));

    // links in a drive window: the target is loaded, also from other sectors
    Info := Default(TOpenDiskInfo);
    Info.Caption := 'gpt';
    Info.Device := ASamples + 'gpt.bin';
    Info.BytesPerSector := 512;
    Info.LastSector := 39;
    Info.SectorsAtOnce := 4;
    Info.ReadOnly := True;
    Child := M.NewEditorWindow('', True).Parent as TfmChild;
    Child.OpenDiskImage(Info, 0);
    fmStructView.LoadScript(AScripts + 'gpt.ths');
    if not fmStructView.Visible then
      fmStructView.UpdateStructure;
    Application.ProcessMessages;
    S := fmStructView.OutputText;
    Check('Struktur, Laufwerk: Partition 1', Pos('EFI System', S) > 0, S);
    Cancel := False;
    fmStructView.ViewerBeforeNavigate2(nil, 'about:blank17408_512', Cancel);
    Check('Struktur, Laufwerk: Verweis lädt den Sektor', Cancel and
      (Child.AbsoluteOffset + Min(Child.Editor.SelStart, Child.Editor.SelEnd) = 17408) and
      (Child.Editor.SelCount = 512), IntToStr(Child.CurrentSector) + ' ' + IntToStr(Child.Editor.SelCount));
    // counts from the sectors the script has seen, not from those loaded now
    fmStructView.ViewerBeforeNavigate2(nil, 'about:blank1024_16', Cancel);
    Check('Struktur, Laufwerk: Verweis zurück',
      (Child.AbsoluteOffset + Min(Child.Editor.SelStart, Child.Editor.SelEnd) = 1024) and
      (Child.Editor.SelCount = 16), IntToStr(Child.CurrentSector));

    // the output is of a file behind another one: this file comes to the front
    Other := M.OpenFile(ASamples + 'bmp.true color.bin', True);
    fmStructView.LoadScript(AScripts + 'bmp.ths');
    if not fmStructView.Visible then
      fmStructView.UpdateStructure;
    Application.ProcessMessages;
    Child.BringToFront;
    Child.SetFocus;
    Child.Editor.SelStart := 1;
    Application.ProcessMessages;
    Check('Struktur, anderes Fenster vorn: Ausgabe bleibt', (CurrentHChild = Child) and
      (Pos('bmp.true color.bin', fmStructView.OutputText) > 0));
    fmStructView.ViewerBeforeNavigate2(nil, 'about:blank18_4', Cancel);
    Check('Struktur, anderes Fenster vorn: Verweis holt die Datei', (CurrentHChild = Other) and
      (Min(Other.Editor.SelStart, Other.Editor.SelEnd) = 18) and (Other.Editor.SelCount = 4) and
      (Child.Editor.SelCount = 0) and (Child.Editor.SelStart = 1),
      Format('%d %d, %d %d', [Other.Editor.SelStart, Other.Editor.SelCount, Child.Editor.SelStart, Child.Editor.SelCount]));
    fmStructView.ViewerStatusTextChange(nil, 'about:blank18_4');
    Check('Struktur: Hinweis am Verweis', fmStructView.Viewer.Hint <> '');
    Other.Close;
    Application.ProcessMessages;
    fmStructView.ViewerBeforeNavigate2(nil, 'about:blank18_4', Cancel);
    fmStructView.ViewerStatusTextChange(nil, 'about:blank18_4');
    Check('Struktur, Datei geschlossen: Verweis tut nichts', (CurrentHChild = Child) and
      (Child.Editor.SelCount = 0) and (Child.Editor.SelStart = 1) and (fmStructView.Viewer.Hint = ''), fmStructView.Viewer.Hint);

    // run_script: where to read from is a parameter, the button stays as it is
    Child.Close;
    Application.ProcessMessages;
    Child := M.OpenFile(ASamples + 'riff.wav.bin', True);
    fmTinyHexer1Main := M;
    fmStructView.acStructStartAtZero.Checked := False;
    Child.Editor.SelStart := 44;
    Old := PermitAsk;
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
    Tools := TTHMcpTools.Create;
    Args := TJSONObject.Create;
    try
      Args.Add('file', AScripts + 'riff.ths');
      S := Tools.CallTool('run_script', Args, Failed);
      Check('Struktur: am Cursor, mit Hinweis', (Pos('no RIFF file', S) > 0) and (Pos('from the cursor (0x2C)', S) > 0), S);
      Args.Add('params', '1');
      S := Tools.CallTool('run_script', Args, Failed);
      Check('Struktur: Parameter 1 liest ab 0', (Pos('no RIFF file', S) = 0) and (Pos('WAVE', S) > 0) and
        (Pos('from the cursor', S) = 0) and not fmStructView.acStructStartAtZero.Checked, S);
      Args.Delete('params');
      S := Tools.CallTool('run_script', Args, Failed);
      Check('Struktur: der Parameter gilt nur einmal', Pos('from the cursor (0x2C)', S) > 0, S);
    finally
      PermitAsk := Old;
      Args.Free;
      Tools.Free;
    end;
    fmStructView.acStructStartAtZero.Checked := True;

    // a recorded macro: a structure script is one call, an ai tool nothing
    Child.Close;
    Application.ProcessMessages;
    Child := M.OpenFile(ASamples + 'gpt.bin', True);
    fmTinyHexer1Main := M; // the ai tools use it
    StartMacro;
    M.ExecuteScript(AScripts + 'gpt.ths', '', akOwnScript);
    Tools := TTHMcpTools.Create;
    Args := TJSONObject.Create;
    try
      Args.Add('offset', 3);
      Tools.CallTool('select', Args, Failed);
      Check('Aufnahme: KI-Werkzeug läuft', not Failed and (Child.Editor.SelStart = 3));
      // the parts for INCLUDE are no scripts to run; a name without extension
      // is also found with the old one
      ForceDirectories(ScriptsFolder + 'inc');
      WriteBytes(ScriptsFolder + 'inc\teil.ths', 'var x word'#13#10);
      WriteBytes(ScriptsFolder + 'altname.ths', 'option title, "Alter Name"'#13#10'msgbox "alt gelaufen"'#13#10);
      try
        S := Tools.CallTool('list_scripts', Args, Failed);
        Check('KI: Skriptliste ohne inc', not Failed and (Pos('altname.ths'#9'script'#9'Alter Name', S) > 0) and
          (Pos('teil.ths', S) = 0), S);
        Args.Clear;
        Args.Add('file', 'altname');
        S := Tools.CallTool('run_script', Args, Failed);
        Check('KI: Skript mit alter Endung', not Failed and (Pos('alt gelaufen', S) > 0), S);
      finally
        DeleteFile(ScriptsFolder + 'inc\teil.ths');
        RemoveDir(ScriptsFolder + 'inc');
        DeleteFile(ScriptsFolder + 'altname.ths');
      end;
    finally
      Args.Free;
      Tools.Free;
    end;
    Check('Aufnahme: danach nicht angehalten', IsMacroRecording and not IsMacroPaused);
    StopMacro(Got);
    S := Got.Text;
    Check('Aufnahme: Strukturskript als ein Aufruf', (Pos('!CMD.ToolsExecuteScript "', S) > 0) and
      (Pos('gpt.ths"', S) > 0) and (Pos('!CMD.', S) = RPos('!CMD.', S)) and
      (Got.Count > 1) and (Pos('gpt.ths"', Got[Got.Count - 2]) > 0), S);

    Child.Close;
    Application.ProcessMessages;
    fmStructView.ClearScript;
  finally
    Expected.Free;
    Got.Free;
  end;
end;

{ content of an editor as bytes }
function StrToHexDump(const S: RawByteString): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    Result := Result + IntToHex(Ord(S[i]), 2);
end;

function EdText(E: TCustomTHHexEditor): RawByteString;
begin
  SetLength(Result, E.DataSize);
  if E.DataSize > 0 then
    E.ReadBuffer(Result[1], 0, E.DataSize);
end;

function FindItem(AMenu: TMenuItem; const ACaption: string): TMenuItem;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to AMenu.Count - 1 do
    if AMenu.Items[i].Caption = ACaption then
      Exit(AMenu.Items[i]);
end;

{ send a command line as a second instance does }
function SendParams(const ADir, ACmdLine: string): LRESULT;
var
  sData: string;
  cds: TCopyDataStruct;
begin
  sData := ADir + #0 + ACmdLine;
  cds.dwData := CD_SENDPARAMS;
  cds.cbData := Length(sData) + 1;
  cds.lpData := PChar(sData);
  Result := SendMessage(M.Handle, WM_COPYDATA, 0, LPARAM(@cds));
end;

{ folder of the scripts started with /S: below the scripts folder, so they run
  without a question }
function RunDir: string;
begin
  Result := ExeDir + 'scripts\lauf\';
end;

procedure ClearRunDir;
begin
  DeleteFile(RunDir + 'lauf.ths');
  DeleteFile(RunDir + 'param.ths');
  DeleteFile(RunDir + 'eigen.ths');
  DeleteFile(RunDir + 'netz.ths'); // with its streams
  DeleteFile(RunDir + 'mitfehler.ths');
  DeleteFile(RunDir + 'karte.ths');
  DeleteFile(RunDir + 'lauf2.ths');
  DeleteFile(RunDir + 'undo.ths');
  RemoveDir(RunDir);
end;

{ what the tests write into the scripts folder, by its names: a run that was
  stopped leaves some of it, and the later checks want the folder without }
procedure ClearScripts;
const
  FILES: array[0..22] of string = ('altname.ths', 'farben.ths', 'platz.ths', 'ereignis.ths', 'wechsel.ths',
    'fenster.ths', 'pruefen.ths', 'beimstart.ths', 'ende.ths', 'th_eigen.ths', 'th_eigen2.ths', 'th5d.txt',
    'Workspaces.ths', 'Workspace list.ths', 'inc\teil.ths', 'inc\def.ths', 'inc\gui.ths', 'inc\convert.ths',
    'inc\report.ths', 'export\ex-hextext.ths', 'export\ex-statistics.ths', 'export\test-settings.ths',
    'lauf\fenstermakro.ths');
  VIEWER: array[0..5] of string = ('all', 'fat', 'png', 'chunk', 'ondisk', 'onfile');
var
  Folder, Name: string;
  SR: TSearchRec;
begin
  Folder := ExeDir + 'scripts\';
  for Name in FILES do
    DeleteFile(Folder + Name);
  for Name in VIEWER do
    DeleteFile(Folder + 'Structure Viewer\' + Name + '.ths');
  // the copies of shipped scripts
  if FindFirst(RunDir + 'x3_*.ths', faAnyFile, SR) = 0 then
  begin
    repeat
      DeleteFile(RunDir + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  ClearRunDir;
  for Name in ['inc', 'export', 'Structure Viewer'] do
    RemoveDir(Folder + Name);
end;

{ run a script as with the command line /S, but an error comes here }
// the program keeps the options of a script name for a second: other options
// need another name
procedure RunScript(const AText: string; const AName: string = 'lauf.ths');
begin
  // a macro of the tests that has a gap
  if Pos('= not recorded', AText) > 0 then
    Check('Makro ohne Lücke', False, AText);
  ForceDirectories(RunDir);
  WriteBytes(RunDir + AName, AText + #13#10);
  M.ExecuteScript(RunDir + AName, '', akOwnScript);
  Application.ProcessMessages;
end;

{ macros with several windows: recorded, and played when the titles are others }
procedure CheckWindowMacros(M: TfmTinyHexer1Main);
var
  L: TStringList;
  Tools: TTHMcpTools;
  Args: TJSONObject;
  First, i: Integer;
  Failed: Boolean;
  S, Saved, Macro: string;

  procedure Load(AWindow: TfmChild; const AText: string);
  var
    D: TStringStream;
  begin
    D := TStringStream.Create(AText);
    try
      AWindow.Editor.LoadFromStream(D);
    finally
      D.Free;
    end;
    AWindow.Editor.Modified := False;
  end;

  // the content of all windows in the order they were opened, without the memory window
  function State: string;
  var
    k: Integer;
  begin
    Result := '';
    for k := 0 to M.EditorChildCount - 1 do
      if M.EditorChildren(k).SourceKind = 'process' then
        Result := Result + Format('[memory %d]', [M.EditorChildren(k).Editor.DataSize])
      else
        Result := Result + '[' + EdText(M.EditorChildren(k).Editor) + ']';
  end;

  procedure CloseAll;
  var
    k: Integer;
  begin
    for k := 0 to M.EditorChildCount - 1 do
      M.EditorChildren(k).Editor.Modified := False;
    M.CloseAllChildren;
    Application.ProcessMessages;
  end;

begin
  // not the folder of the settings, scripts must not write there
  Saved := GetTempDir + 'th_makro_gespeichert.bin';
  Macro := GetTempDir + 'th_makro_fenster.ths';
  DeleteFile(Saved);
  CloseAll;
  L := TStringList.Create;
  try
    // a process, two new windows, "Save as" in between
    M.NewEditorWindow('', True);
    Load(M.ActiveEditor.Parent as TfmChild, 'abcd');
    RunScript('var p longword n longword'#13#10 +
      '!CMD.MacroRecordRelative'#13#10 +
      '!CMD.ProcessReadMemory ''testorig.exe'', 0x7FFE0000, 16'#13#10 +
      'p = currentwindow'#13#10 +
      '!CMD.FileNew'#13#10 +
      'n = currentwindow'#13#10 +
      '!CMD.EditInsertNibble'#13#10 +
      'currentwindow = p'#13#10 +
      '!CMD.EditSelectAll'#13#10 +
      'currentwindow = n'#13#10 +
      '!CMD.FileSaveAs ''' + Saved + ''''#13#10 +
      '!CMD.EditInsertNibble'#13#10 +
      'currentwindow = windows(0)'#13#10 +
      '!CMD.EditInsertNibble'#13#10 +
      '!CMD.MacroRecordStop ''' + Macro + '''');
    S := State;
    Check('Fenstermakro: drei Fenster', (M.EditorChildCount = 3) and (Pos('[memory 16]', S) > 0), StrToHexDump(S));
    L.LoadFromFile(Macro);
    Check('Fenstermakro: ohne Titel', (Pos('CURRENTFILE', L.Text) = 0) and
      (Pos('= EXTERN("CMD.ProcessReadMemory"', L.Text) > 0), L.Text);
    CloseAll;
    DeleteFile(Saved);
    M.NewEditorWindow('', True);
    M.NewEditorWindow('', True);
    M.CloseAllChildren;
    M.NewEditorWindow('', True);
    Load(M.ActiveEditor.Parent as TfmChild, 'abcd');
    RunScript(L.Text, 'fenstermakro.ths');
    Check('Fenstermakro: abgespielt das Gleiche', State = S, StrToHexDump(State) + ' / ' + StrToHexDump(S) + L.Text);
    CloseAll;

    // exact: the window with the title; relative: the active one
    for i := 0 to 1 do
    begin
      M.NewEditorWindow('', True);
      M.NewEditorWindow('', True);
      Load(M.EditorChildren(0), 'eins');
      Load(M.EditorChildren(1), 'zwei');
      M.EditorChildren(0).BringToFront;
      if i = 0 then
        M.acMacroRecordStart.Execute
      else
        M.acMacroRecordRelative.Execute;
      M.acMacroRecordRelative.Update;
      Check('Fenstermakro: nimmt auf', IsMacroRecording and not M.acMacroRecordRelative.Enabled);
      M.acEditSelectAll.Execute;
      M.acEditDelete.Execute;
      StopMacro(L);
      Load(M.EditorChildren(0), 'eins');
      M.EditorChildren(1).BringToFront;
      RunScript(L.Text);
      if i = 0 then
        Check('Fenstermakro: „Record macro“ nimmt das Fenster mit dem Titel', State = '[][zwei]', State + L.Text)
      else
        Check('Fenstermakro: „relative“ nimmt das aktive', State = '[eins][]', State + L.Text);
      CloseAll;
    end;

    // typed in another window during a pause: afterwards the macro switches there
    M.NewEditorWindow('', True);
    M.NewEditorWindow('', True);
    Load(M.EditorChildren(0), 'eins');
    Load(M.EditorChildren(1), 'zwei');
    M.EditorChildren(0).BringToFront;
    M.acMacroRecordStart.Execute;
    M.acEditSelectAll.Execute;
    PauseMacro;
    M.EditorChildren(1).BringToFront;
    M.ActiveEditor.InCharField := True;
    SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord('x'), 0);
    Application.ProcessMessages;
    ResumeMacro;
    M.acEditSelectAll.Execute;
    StopMacro(L);
    Check('Fenstermakro: anderes Fenster in der Pause', Pos('CURRENTFILE=' + EscapeMacroParam(M.EditorChildren(1).Caption),
      L.Text) > 0, L.Text);
    CloseAll;

    // the ai gets the same numbers
    M.NewEditorWindow('', True);
    First := M.EditorChildren(0).Number;
    M.NewEditorWindow('', True);
    Tools := TTHMcpTools.Create;
    Args := TJSONObject.Create;
    try
      S := Tools.CallTool('list_editors', Args, Failed);
      Check('KI: gleiche Fensternummern', not Failed and (Pos(Format('"id" : %d', [First]), S) > 0) and
        (Pos(Format('"id" : %d', [First + 1]), S) > 0), S);
      // an array at the top is refused by some clients
      Check('KI: list_editors ist ein Objekt', Pos('{', S) = 1, S);
      Args.Add('editor', First);
      S := Tools.CallTool('get_selection', Args, Failed);
      Check('KI: Fenster über die Nummer', not Failed, S);
      M.EditorChildren(0).Close;
      Application.ProcessMessages;
      try
        S := Tools.CallTool('get_selection', Args, Failed);
      except
        on E: Exception do
        begin
          Failed := True;
          S := E.Message;
        end;
      end;
      Check('KI: geschlossenes Fenster', Failed and (Pos('No editor window', S) > 0), S);
    finally
      Args.Free;
      Tools.Free;
    end;
    CloseAll;
  finally
    L.Free;
    DeleteFile(RunDir + 'fenstermakro.ths');
    DeleteFile(Macro);
    DeleteFile(Saved);
  end;
end;

{ "Record macro": each way that opens a window while it is recorded gives a
  macro that finds the new window by its number, and does the same again }
// the recorded comparison names the other window as it is found again, also a read-only one
procedure CheckCompareRecording(M: TfmTinyHexer1Main; const Dir: string);
var
  Got: TStringList;
  Other, Win: TfmChild;
begin
  WriteBytes(Dir + 'rec-a.bin', 'ABCDEFGHIJ');
  WriteBytes(Dir + 'rec-b.bin', 'AXCDEFYZIJ');
  M.CloseAllChildren;
  Application.ProcessMessages;
  Got := TStringList.Create;
  try
    Other := M.OpenFile(Dir + 'rec-b.bin');
    Other.ReadOnlyView := True;
    Win := M.OpenFile(Dir + 'rec-a.bin');
    Application.ProcessMessages;
    StartMacro;
    M.acCompareCompareEditor.Execute;
    Application.ProcessMessages;
    StopMacro(Got);
    Check('Vergleich, Aufnahme: schreibgeschützt ohne Zusatz', (Pos('rec-b.bin', Got.Text) > 0) and
      (Pos('(readonly)', Got.Text) = 0), Got.Text);
    M.acCompareReset.Execute;
    PlayMacro(Got.Text);
    Application.ProcessMessages;
    Check('Vergleich, Aufnahme: abgespielt', Win.HasDiffBits and Win.DiffBits[1] and not Win.DiffBits[2], M.LastMessage);
    M.CloseAllChildren;
    Application.ProcessMessages;
  finally
    Got.Free;
  end;
end;

// the title of a docked tool window changes: its pane is drawn anew
procedure CheckDockTitle(M: TfmTinyHexer1Main);
var
  Old: string;
  Pane: TWinControl;
begin
  ToolDock.DockForm(fmStructView, ddEdgeRight, nil);
  ToolDock.ShowForm(fmStructView);
  Application.ProcessMessages;
  Pane := fmStructView.Parent;
  Old := fmStructView.Caption;
  Windows.UpdateWindow(Pane.Handle);
  Check('Andocken, Titel: nichts offen', not Windows.GetUpdateRect(Pane.Handle, nil, False));
  fmStructView.Caption := 'Neu';
  Check('Andocken, Titel: Kopf wird neu gezeichnet', Windows.GetUpdateRect(Pane.Handle, nil, False));
  fmStructView.Caption := Old;
  ToolDock.FloatForm(fmStructView, Rect(100, 100, 500, 500));
  fmStructView.Visible := False;
  Application.ProcessMessages;
end;

procedure CheckOpenRecording(M: TfmTinyHexer1Main);
type
  TWay = (owDialog, owTwoFiles, owCopy, owSwitch, owRecent, owGroup, owDrop, owDropOpen, owInstance, owModule,
    owNew, owImage, owProcess, owPasteNew, owScript);
const
  // what opens it in the macro
  NAMES: array[TWay] of string = ('FileOpen', 'FileOpen', 'FileOpen', 'FileOpen', 'FileOpen', 'FileOpenGroup',
    'FileOpen', 'FileOpen', 'FileOpen', 'FileOpen', 'FileNew', 'DiskOpenFileAsDrive', 'ProcessReadMemory', 'EditPasteToNew',
    'ToolsExecuteScript');
var
  L: TStringList;
  Way: TWay;
  Title, One, Two, Group, Tool, BaseName, S: string;
  Data: AnsiString;
  D: TCopyDataStruct;
  Empty: Boolean;
  Base, Win: TfmChild;

  procedure CloseAll;
  var
    k: Integer;
  begin
    for k := 0 to M.EditorChildCount - 1 do
      M.EditorChildren(k).Editor.Modified := False;
    M.CloseAllChildren;
    Application.ProcessMessages;
  end;

  function State: string;
  var
    k: Integer;
  begin
    Result := '';
    for k := 0 to M.EditorChildCount - 1 do
      with M.EditorChildren(k) do
        Result := Result + Format('[%s %d %d]', [SourceKind, Editor.DataSize, Editor.SelCount]);
  end;

  procedure RunCommand(const AName: string; const Args: array of string);
  var
    A: string;
  begin
    for A in Args do
      M.AddScriptArg(A);
    (M.FindComponent('ac' + AName) as uMacro.TAction).Execute;
    M.ClearScriptArgs;
  end;

  procedure Open;
  var
    k: Integer;
  begin
    case Way of
      owDialog, owCopy, owSwitch, owTwoFiles:
        begin
          if Way = owTwoFiles then
            M.AddScriptArg(One + #13#10 + Two)
          else
            M.AddScriptArg(One);
          if Way in [owCopy, owSwitch] then
          begin
            M.AddScriptArg('0');
            M.AddScriptArg(BoolToStr(Way = owCopy, 'copy', 'switch'));
          end;
          M.acFileOpen.Execute;
          M.ClearScriptArgs;
        end;
      owRecent:
        for k := 0 to M.ComponentCount - 1 do
          if (M.Components[k] is TModuleItemAction) and (TModuleItemAction(M.Components[k]).Caption = One) then
          begin
            TModuleItemAction(M.Components[k]).Execute;
            Break;
          end;
      owGroup: RunCommand('FileOpenGroup', [Group]);
      owDrop: M.FormDropFiles(nil, [Two, One]);
      owDropOpen:
        begin
          ConfirmResult := mrNo;
          M.FormDropFiles(nil, [One]);
          ConfirmResult := mrYes;
        end;
      owInstance:
        begin
          Data := GetTempDir + #0'"tinyhexer.exe" "' + One + '"'#0;
          D.dwData := 0;
          D.cbData := Length(Data);
          D.lpData := PChar(Data);
          M.ReceiveParams(@D);
        end;
      owModule: M.OpenFile(One);
      owNew: M.acFileNew.Execute;
      owImage: RunCommand('DiskOpenFileAsDrive', [One, '1', '0', '512', '1']);
      owProcess: RunCommand('ProcessReadMemory', ['testorig.exe', '0x7FFE0000', '16']);
      owPasteNew: RunCommand('EditPasteToNew', []);
      owScript: M.ExecuteScript(Tool, '', akOwnScript);
    end;
    WaitMessages(MaxInt, 50);
  end;

  procedure Prepare;
  begin
    if Way in [owCopy, owSwitch, owDropOpen] then
      M.OpenFile(One);
    if Empty then
      Exit;
    M.OpenFile(BaseName);
    Base := M.ActiveEditor.Parent as TfmChild;
  end;

begin
  One := GetTempDir + 'th_oeffnen_1.bin';
  Two := GetTempDir + 'th_oeffnen_2.bin';
  BaseName := GetTempDir + 'th_oeffnen_0.bin';
  WriteBytes(BaseName, 'base');
  Group := GetTempDir + 'th_oeffnen.thgroup';
  Tool := GetTempDir + 'th_oeffnen.ths';
  WriteBytes(One, StringOfChar('a', 1024));
  WriteBytes(Two, StringOfChar('b', 512));
  WriteBytes(Tool, '!CMD.FileOpen ''' + One + ''''#13#10);
  L := TStringList.Create;
  try
    CloseAll;
    M.OpenFile(One);
    RunScript('!CMD.FileSaveGroup ''' + Group + ''', 1');
    // for "Paste as new"
    M.acEditSelectAll.Execute;
    M.acEditCopy.Execute;
    CloseAll;
    for Empty := False to True do
      for Way := Low(TWay) to High(TWay) do
      begin
        // a copy: the window that is open already is the first one
        if Empty and (Way in [owCopy, owSwitch, owDropOpen]) then
          Continue;
        WriteStr(Title, Way);
        Title := 'Öffnen aufnehmen, ' + Title + BoolToStr(Empty, ' ohne Fenster', '') + ': ';
        Prepare;
        M.acMacroRecordStart.Execute;
        Open;
        M.acEditSelectAll.Execute;
        if not Empty then
        begin
          // there and back again: by the numbers
          Win := M.ActiveEditor.Parent as TfmChild;
          Base.BringToFront;
          M.acEditSelectAll.Execute;
          Win.BringToFront;
          M.acEditSelectAll.Execute;
        end;
        StopMacro(L);
        S := State;
        Check(Title + 'über die Nummer', (Pos(BoolToStr(Empty, NAMES[Way], 'EXTERN("CMD.' + NAMES[Way] + '"'), L.Text) > 0) and
          (Pos('CURRENTFILE="' , StringReplace(L.Text, 'CURRENTFILE=' + EscapeMacroParam(BaseName), '', [])) = 0), L.Text);
        CloseAll;
        Prepare;
        RunScript(L.Text);
        Check(Title + 'abgespielt das Gleiche', State = S, State + ' / ' + S + ' ' + L.Text);
        CloseAll;
      end;
  finally
    L.Free;
    DeleteFile(One);
    DeleteFile(Two);
    DeleteFile(BaseName);
    DeleteFile(Group);
    DeleteFile(Tool);
  end;
end;

procedure TypeKey(AKey: Word; ACtrl: Boolean = False; AShift: Boolean = False); forward;

type
  TDialogUser = class
    OK: Boolean;
    Asked: Integer;
    function Answer(ADialog: TForm): Boolean;
    // the dialogs of windows
    procedure CancelSystem(Sender: TObject);
  end;

function TDialogUser.Answer(ADialog: TForm): Boolean;
begin
  Inc(Asked);
  Result := OK;
end;

function CancelBox(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
  Name: array[0..15] of Char;
begin
  Result := True;
  Pid := 0;
  GetWindowThreadProcessId(Wnd, Pid);
  GetClassNameA(Wnd, Name, Length(Name));
  if (Pid = GetCurrentProcessId) and IsWindowVisible(Wnd) and (StrComp(Name, '#32770') = 0) then
  begin
    PostMessage(Wnd, WM_COMMAND, IDCANCEL, 0);
    Inc(TDialogUser(Param).Asked);
  end;
end;

procedure TDialogUser.CancelSystem(Sender: TObject);
begin
  EnumWindows(@CancelBox, LPARAM(Self));
end;

type
  // Ctrl+C in the question of an ai tool, then Allow
  TCopyUser = class
    Asked: Integer;
    Text: string;
    procedure Tick(Sender: TObject);
  end;

procedure TCopyUser.Tick(Sender: TObject);
var
  I: Integer;
  F: TCustomForm;
  Before, State: TKeyboardState;
begin
  for I := 0 to Screen.CustomFormCount - 1 do
  begin
    F := Screen.CustomForms[I];
    if not (F is TTHSimpleDialog) or not (fsModal in F.FormState) or (F.ModalResult <> mrNone) then
      Continue;
    Inc(Asked);
    Text := DialogMessage(F);
    GetKeyboardState(Before);
    State := Before;
    State[VK_CONTROL] := $80;
    State[VK_SHIFT] := 0;
    State[VK_MENU] := 0;
    SetKeyboardState(State);
    try
      SendMessage(F.ActiveControl.Handle, WM_KEYDOWN, VK_C, 1);
    finally
      SetKeyboardState(Before);
      F.ModalResult := mrYes;
    end;
    Exit;
  end;
end;

type
  // types into the command palette; and what the settings show after Ctrl+Enter
  TPaletteUser = class
    Search: string;
    Shortcut: Boolean;
    Asked: Integer;
    Before: string;   // the first row without words
    List: string;     // all rows without words
    First: string;    // the first one found
    Page, Command: string;
    function Answer(ADialog: TForm): Boolean;
    function Settings(ADialog: TForm): Boolean;
  end;

function TPaletteUser.Answer(ADialog: TForm): Boolean;
var
  Key: Word;
  Shift: TShiftState;
begin
  Inc(Asked);
  Shift := [];
  if Shortcut then
    Shift := [ssCtrl];
  with ADialog as TdlgPalette do
  begin
    List := lbItems.Items.Text;
    Before := lbItems.Items[0];
    edSearch.Text := Search;
    First := '';
    if lbItems.Items.Count > 0 then
      First := lbItems.Items[0];
    Key := VK_RETURN;
    OnKeyDown(ADialog, Key, Shift);
    Result := ModalResult = mrOK;
  end;
end;

function TPaletteUser.Settings(ADialog: TForm): Boolean;
begin
  with ADialog as TdlgSettings do
  begin
    Page := Caption + ': ' + lbTitle.Caption;
    if Pages.Current is TShortcutSettings then
      with (Pages.Current as TShortcutSettings).lvCommands do
        if Selected <> nil then
          Self.Command := Selected.Caption;
  end;
  Result := False;
end;

{ the command palette: what it lists, that it runs the command itself, and what it
  remembers for each workspace }
procedure CheckPalette(M: TfmTinyHexer1Main; const Dir: string);
var
  U: TPaletteUser;
  L: TStringList;
  FirstFile, SecondFile: string;

  procedure Use(const ASearch: string; AShortcut: Boolean = False);
  begin
    U.Search := ASearch;
    U.Shortcut := AShortcut;
    U.Page := '';
    U.Command := '';
    M.acToolsCommandPalette.Execute;
    Application.ProcessMessages;
  end;

  function Has(const Row: string): Boolean;
  begin
    Result := Pos(LineEnding + Row, LineEnding + U.List) > 0;
  end;

begin
  U := TPaletteUser.Create;
  L := TStringList.Create;
  SetDialogAnswer('TdlgPalette', U.Answer);
  SetDialogAnswer('TdlgSettings', U.Settings);
  try
    FirstFile := Dir + 'palette1.bin';
    SecondFile := Dir + 'palette2.bin';
    WriteBytes(FirstFile, '0123456789');
    WriteBytes(SecondFile, '0123456789');
    M.OpenFile(FirstFile);
    M.OpenFile(SecondFile);
    Check('Palette: Kürzel', M.acToolsCommandPalette.ShortCut = ShortCut(Ord('P'), [ssCtrl, ssShift]));
    M.acMacroRecordStart.Execute;
    Use('sel all');
    StopMacro(L);
    Check('Palette: führt den Befehl aus', M.ActiveEditor.SelCount = 10, U.First);
    Check('Palette: nur der Befehl wird aufgenommen', (Pos('CMD.EditSelectAll', L.Text) > 0) and
      (Pos('Palette', L.Text) = 0), L.Text);
    Check('Palette: Befehl mit Menüpfad', Has('Compare to file..., Tools/Compare') or
      (Pos(', Tools/Compare', U.List) > 0));
    Check('Palette: Befehl des Fensterreiters', Has('Copy full path, Window tab'));
    Check('Palette: Einstellungsseiten', Has('Settings: Shortcuts') and Has('Settings: Permissions') and
      Has('Editor settings: Layout'));
    Check('Palette: offene Dateien', Has('palette1.bin') and Has('palette2.bin'));
    Check('Palette: ohne sich selbst und ohne zuletzt geöffnete Dateien', not Has('Command palette') and
      not Has(Dir));
    Use('');
    Check('Palette: zuletzt benutzt steht oben', Pos('Select all', U.Before) = 1, U.Before);
    Check('Palette: gemerkt in den Einstellungen',
      Trim(LoadConfigString(nil, 'Recent', '', 'Command palette')) = 'EditSelectAll',
      LoadConfigString(nil, 'Recent', '', 'Command palette'));
    RunScript('instance_name = "Alpha"');
    Use('settings shortcuts');
    Check('Palette: je Workspace', Pos('Select all', U.Before) <> 1, U.Before);
    Check('Palette: öffnet die Seite', U.Page = 'Settings: Shortcuts', U.Page);
    Use('page not there');
    Check('Palette: Seite gemerkt', U.Before = 'Settings: Shortcuts', U.Before);
    Check('Palette: nichts gefunden, bleibt offen', U.First = '', U.First);
    Use('palette1');
    Check('Palette: springt zur Datei', SameText(M.ActiveEditor.FileName, FirstFile), M.ActiveEditor.FileName);
    RunScript('instance_name = ""');
    Use('file save copy', True);
    Check('Palette: Datei wird nicht gemerkt, Workspace zurück', Pos('Select all', U.Before) = 1, U.Before);
    Check('Palette: Strg+Enter öffnet das Kürzel', (U.Page = 'Settings: Shortcuts') and
      (Pos('Save copy', U.Command) = 1), U.Page + ' ' + U.Command);
    U.Asked := 0;
    M.ActiveEditor.SelStart := 0;
    U.Search := 'select all';
    U.Shortcut := False;
    RunScript('!CMD.ToolsCommandPalette 1');
    Check('Palette: aus einem Skript', (U.Asked = 1) and (M.ActiveEditor.SelCount = 10), IntToStr(U.Asked));
  finally
    SetDialogAnswer('TdlgPalette', nil);
    SetDialogAnswer('TdlgSettings', nil);
    L.Free;
    U.Free;
  end;
end;

type
  // types into the find dialog of the process window and searches once
  TProcessFindUser = class
    Asked: Integer;
    function Answer(ADialog: TForm): Boolean;
  end;

const
  PROCESS_TEXT = 'MPTH-Suche im Prozess';

function TProcessFindUser.Answer(ADialog: TForm): Boolean;
begin
  Inc(Asked);
  with ADialog as TdlgFindReplace do
  begin
    cbFindText.Checked := True;
    cbFind.Text := PROCESS_TEXT;
    btnFind.Enabled := True;
    btnFindClick(btnFind);
  end;
  Result := False;
end;

{ open process: the search begins in the chosen block and goes on in the next ones }
procedure CheckProcessSearch(M: TfmTinyHexer1Main);
var
  D: TdlgOpenProcess;
  U: TProcessFindUser;
  Block: PAnsiChar;
  i, First, Before: Integer;
  S: string;

  function Found: string;
  begin
    with D.THHexEditor1 do
    begin
      SetLength(Result, SelCount);
      if SelCount > 0 then
        ReadBuffer(Result[1], Min(SelStart, SelEnd), SelCount);
    end;
  end;

  function Choose(L: TListView; Value: Pointer): Integer;
  begin
    for Result := 0 to L.Items.Count - 1 do
      if L.Items[Result].Data = Value then
      begin
        L.ItemFocused := L.Items[Result];
        L.Selected := L.Items[Result];
        Application.ProcessMessages;
        Exit;
      end;
    Result := -1;
  end;

begin
  // two blocks of their own: the protection differs
  Block := VirtualAlloc(nil, 3 * 4096, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  VirtualProtect(Block + 4096, 4096, PAGE_NOACCESS, @i);
  StrPCopy(Block + 100, PROCESS_TEXT);
  StrPCopy(Block + 2 * 4096 + 200, PROCESS_TEXT);
  U := TProcessFindUser.Create;
  D := TdlgOpenProcess.Create(nil);
  SetDialogAnswer('TdlgFindOpenProcess', U.Answer);
  try
    D.Show;
    Application.ProcessMessages;
    Check('Prozessfenster: eigener Prozess in der Liste', Choose(D.lvProc, Pointer(PtrUInt(GetCurrentProcessId))) >= 0);
    First := Choose(D.lvMem, Block);
    Check('Prozessfenster: eigener Block in der Liste', (First >= 0) and D.btnFind.Enabled, IntToStr(First));
    Before := M.MessageCount;
    D.btnFind.Click;
    Application.ProcessMessages;
    S := Found;
    Check('Prozessfenster: Suche im gewählten Block', (U.Asked = 1) and (S = PROCESS_TEXT) and
      (D.lvMem.Selected.Index = First) and (Min(D.THHexEditor1.SelStart, D.THHexEditor1.SelEnd) = 100) and
      (M.MessageCount = Before), S + ' ' + IntToStr(D.THHexEditor1.SelStart));
    // behind the hit: asks, leaves out the page without access, finds it in the one after
    D.THHexEditor1.SelStart := 200;
    D.THHexEditor1.SelEnd := 200;
    D.btnFind.Click;
    Application.ProcessMessages;
    S := Found;
    Check('Prozessfenster: Suche geht im nächsten Block weiter', (U.Asked = 2) and (S = PROCESS_TEXT) and
      (D.lvMem.Selected.Data = Block + 2 * 4096) and
      (Min(D.THHexEditor1.SelStart, D.THHexEditor1.SelEnd) = 200) and (M.MessageCount = Before + 1),
      S + ' ' + IntToStr(D.lvMem.Selected.Index - First) + ' ' + IntToStr(M.MessageCount - Before) + ' ' + M.LastMessage);
  finally
    SetDialogAnswer('TdlgFindOpenProcess', nil);
    D.Free;
    U.Free;
    VirtualFree(Block, 0, MEM_RELEASE);
  end;
end;

{ open process, the last one of the list: "yes to all" goes through all its blocks }
procedure CheckProcessSearchLast(M: TfmTinyHexer1Main);
const
  BLOCK_SIZE = 4096;
var
  D: TdlgOpenProcess;
  U: TProcessFindUser;
  Block: PAnsiChar;
  i: Integer;
  Old: DWORD;

  procedure Choose(L: TListView; Value: Pointer);
  var
    k: Integer;
  begin
    for k := 0 to L.Items.Count - 1 do
      if L.Items[k].Data = Value then
      begin
        L.ItemFocused := L.Items[k];
        L.Selected := L.Items[k];
        Application.ProcessMessages;
        Exit;
      end;
  end;

  // the offset of the block where the search stopped
  function Search(AAnswer: Integer): PtrInt;
  begin
    Choose(D.lvMem, Block);
    D.THHexEditor1.SelStart := 0;
    D.THHexEditor1.SelEnd := 0;
    ConfirmResult := AAnswer;
    D.btnFind.Click;
    Application.ProcessMessages;
    Result := PAnsiChar(D.lvMem.Selected.Data) - Block;
  end;

var
  Stop: PtrInt;
begin
  // four readable blocks, the text is in the last one
  Block := VirtualAlloc(nil, 7 * BLOCK_SIZE, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  for i := 0 to 2 do
    VirtualProtect(Block + (2 * i + 1) * BLOCK_SIZE, BLOCK_SIZE, PAGE_NOACCESS, @Old);
  StrPCopy(Block + 6 * BLOCK_SIZE + 50, PROCESS_TEXT);
  U := TProcessFindUser.Create;
  D := TdlgOpenProcess.Create(nil);
  SetDialogAnswer('TdlgFindOpenProcess', U.Answer);
  try
    D.Show;
    Application.ProcessMessages;
    Choose(D.lvProc, Pointer(PtrUInt(GetCurrentProcessId)));
    Stop := Search(mrYes);
    Check('Prozessfenster: Suche mit Ja je Block', Stop = 6 * BLOCK_SIZE, IntToStr(Stop));
    while D.lvProc.Items.Count - 1 > D.lvProc.Selected.Index do
      D.lvProc.Items.Delete(D.lvProc.Items.Count - 1);
    Stop := Search(mrYesToAll);
    Check('Prozessfenster: letzter Prozess, Suche mit Ja für alle', Stop = 6 * BLOCK_SIZE, IntToStr(Stop) + ' ' + M.LastMessage);
    // not there: all blocks are searched, then the search ends. the blocks
    // behind leave the list, this program has the text elsewhere, too
    FillChar(Block[6 * BLOCK_SIZE], BLOCK_SIZE, 0);
    while D.lvMem.Items[D.lvMem.Items.Count - 1].Data <> Block + 6 * BLOCK_SIZE do
      D.lvMem.Items.Delete(D.lvMem.Items.Count - 1);
    M.LastMessage := '';
    Stop := Search(mrYesToAll);
    Check('Prozessfenster: letzter Prozess, nicht gefunden am Ende', (Stop = 6 * BLOCK_SIZE) and
      (M.LastMessage = STR_NOT_FOUND),
      IntToStr(Stop) + ' ' + M.LastMessage);
  finally
    ConfirmResult := mrYes;
    SetDialogAnswer('TdlgFindOpenProcess', nil);
    D.Free;
    U.Free;
    VirtualFree(Block, 0, MEM_RELEASE);
  end;
end;

type
  // says OK in the dialog to write process memory
  TProcessWriteUser = class
    Asked: Integer;
    SelectionOffered, SelectedOnly: Boolean;
    function Answer(ADialog: TForm): Boolean;
  end;

function TProcessWriteUser.Answer(ADialog: TForm): Boolean;
begin
  Inc(Asked);
  SelectionOffered := (ADialog as TdlgWriteProcess).cbSelectedOnly.Enabled;
  SelectedOnly := (ADialog as TdlgWriteProcess).SelectedOnly;
  Result := True;
end;

{ a block of this process in an editor window: writing it back }
procedure CheckProcessWrite(M: TfmTinyHexer1Main);
const
  BLOCK_SIZE = 4096;
var
  Block: PAnsiChar;
  C: TfmChild;
  U: TProcessWriteUser;
  S: string;
  n: Integer;

  procedure Open;
  var
    Info: TMyProcessMemoryInfo;
  begin
    StrPCopy(Block, '0123456789');
    Info := Default(TMyProcessMemoryInfo);
    Info.cPID := GetCurrentProcessId;
    Info.szProc := ExtractFileName(ParamStr(0));
    Info._BaseAddress := Block;
    Info._MaxBlockSize := BLOCK_SIZE;
    C := M.NewEditorWindow('', True).Parent as TfmChild;
    C.OpenProcessMemory(Info);
    U.Asked := 0;
  end;

  // two changes, the first one is selected
  procedure Change;
  begin
    C.Editor.WriteBuffer(PAnsiChar('X')^, 2, 1);
    C.Editor.WriteBuffer(PAnsiChar('Y')^, 7, 1);
    C.Editor.SelStart := 2;
    C.Editor.SelEnd := 2;
  end;

begin
  Block := VirtualAlloc(nil, BLOCK_SIZE, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  U := TProcessWriteUser.Create;
  SetDialogAnswer('TdlgWriteProcess', U.Answer);
  try
    Open;
    M.acProcessWriteMemory.Update;
    Check('Prozess schreiben: Befehl frei', M.acProcessWriteMemory.Enabled);
    // the process goes on meanwhile
    C.Editor.ReadOnlyView := True;
    StrPCopy(Block, 'neu456789A');
    M.acProcessWriteMemory.Update;
    Check('Prozess schreiben, Nur ansehen: Befehl gesperrt', not M.acProcessWriteMemory.Enabled);
    S := '';
    try
      C.WriteProcessMemory(C.VMemBaseAddress, False);
    except
      on E: Exception do
        S := E.Message;
    end;
    Check('Prozess schreiben, Nur ansehen: Meldung, nichts geschrieben', (Pos('read-only view', S) > 0) and
      (StrPas(Block) = 'neu456789A'), S + ' ' + StrPas(Block));
    S := RunScriptE('!CMD.ProcessWriteMemory');
    Check('Prozess schreiben, Nur ansehen: auch nicht aus Skripten', (S <> '') and (U.Asked = 0) and
      (StrPas(Block) = 'neu456789A'), S + ' ' + StrPas(Block));
    C.Editor.ReadOnlyView := False;
    M.acProcessWriteMemory.Update;
    Check('Prozess schreiben, Nur ansehen aus: Befehl wieder frei', M.acProcessWriteMemory.Enabled);
    C.Editor.Modified := False;
    M.CloseAllChildren;

    // the command offers the selection, the other change stays open
    Open;
    Change;
    M.acProcessWriteMemory.Execute;
    Application.ProcessMessages;
    Check('Prozess schreiben: Befehl schreibt die Auswahl', (U.Asked = 1) and U.SelectedOnly and C.Editor.Modified and
      (StrPas(Block) = '01X3456789'), StrPas(Block));
    C.Editor.Modified := False;
    M.CloseAllChildren;

    // closing and saving: all changes
    Open;
    Change;
    ConfirmResult := mrYes;
    n := M.ChildCount;
    C.Close;
    Application.ProcessMessages;
    Check('Prozess schreiben beim Schließen: alles, ohne Wahl der Auswahl', (U.Asked = 1) and not U.SelectionOffered and
      not U.SelectedOnly and (StrPas(Block) = '01X3456Y89') and (M.ChildCount = n - 1),
      Format('%s, %d von %d Fenstern', [StrPas(Block), M.ChildCount, n]));
  finally
    SetDialogAnswer('TdlgWriteProcess', nil);
    U.Free;
    VirtualFree(Block, 0, MEM_RELEASE);
  end;
end;

{ backwards, only in the selection, on at the other end: the find dialog, a script and
  the ai tool find the same }
procedure CheckSearchOrder(M: TfmTinyHexer1Main);
const
  DATA = 'ab.ab.ab.ab.ab';
var
  E: TTHHexEditorEx;
  D: TdlgFindReplace;
  Tools: TTHMcpTools;
  Way: Integer;
  Name, ByDialog, ByScript, ByTool, S, F: string;
  L: TStringList;

  procedure Fill(const S: string);
  begin
    E.DataSize := 0;
    E.InsertBuffer(PChar(S), Length(S), 0, 'Test');
  end;

  procedure Start;
  begin
    E.SelStart := 7;
    if Way and 2 <> 0 then
    begin
      E.SelStart := 2;
      E.SelEnd := 11;
    end;
  end;

  function Place: string;
  begin
    Result := IntToStr(Min(E.SelStart, E.SelEnd)) + ' ';
  end;

  // without a hit it stays at -
  function Find: string;
  begin
    try
      D.btnFindClick(nil);
      Result := Place;
    except
      on X: Exception do
        Result := '-';
    end;
    Application.ProcessMessages;
  end;

  function Three(ByScript: Boolean): string;
  var
    I: Integer;
    S: string;
  begin
    Start;
    Result := '';
    for I := 1 to 3 do
    begin
      if not ByScript then
        S := Find
      else if RunScriptE('!CMD.EditFindReplace "ab", 0, 1,,,,,,,,, ' + IntToStr(Way and 1) + ', ' +
        IntToStr(Way shr 1 and 1) + ', ' + IntToStr(Way shr 2)) = '' then
        S := Place
      else
        S := '-';
      Result := Result + S;
      if S = '-' then
        Exit;
    end;
  end;

  // the same from the list of the tool
  function ToolThree: string;
  var
    Args: TJSONObject;
    Failed: Boolean;
    S: string;
    N: Integer;
  begin
    Start;
    Args := TJSONObject.Create;
    try
      Args.Add('text', 'ab');
      Args.Add('maxResults', 3);
      Args.Add('backwards', Way and 1 <> 0);
      Args.Add('selection', Way and 2 <> 0);
      Args.Add('wrap', Way and 4 <> 0);
      if Way and 2 = 0 then
        Args.Add('from', 7);
      L.Text := Tools.CallTool('find', Args, Failed);
    finally
      Args.Free;
    end;
    Result := '';
    N := 0;
    for S in L do
      if Copy(S, 1, 2) = '0x' then
      begin
        Result := Result + Copy(S, Pos('(', S) + 1, Pos(')', S) - Pos('(', S) - 1) + ' ';
        Inc(N);
      end;
    if N < 3 then
      Result := Result + '-';
  end;

  procedure Mark(ABackwards, AInSelection, AWrap: Boolean);
  begin
    D.cbBackwards.Checked := ABackwards;
    D.cbInSelection.Checked := AInSelection;
    D.cbWrap.Checked := AWrap;
  end;

begin
  M.CloseAllChildren;
  M.NewEditorWindow('', True);
  E := M.ActiveEditor;
  Fill(DATA);
  D := dlgFindReplace;
  D.Show;
  D.cbFindText.Checked := True;
  D.cbNoCase.Checked := False;
  D.cbRegExp.Checked := False;
  D.cbUseWildcard.Checked := False;
  D.cbFind.Text := 'ab';
  D.cbFindChange(nil);
  Tools := TTHMcpTools.Create;
  L := TStringList.Create;
  try
    for Way := 0 to 7 do
    begin
      Mark(Way and 1 <> 0, Way and 2 <> 0, Way and 4 <> 0);
      Name := Format('Suchrichtung %s%s%s: ', [IfThen(Way and 1 <> 0, 'rückwärts ', 'vorwärts '),
        IfThen(Way and 2 <> 0, 'Auswahl ', ''), IfThen(Way and 4 <> 0, 'Umbruch', '')]);
      ByDialog := Three(False);
      ByScript := Three(True);
      ByTool := ToolThree;
      case Way of
        0: S := '9 12 -';
        1: S := '3 0 -';
        2: S := '3 6 9 ';
        3: S := '9 6 3 ';
        4: S := '9 12 0 ';
        5: S := '3 0 12 ';
        6: S := '3 6 9 ';
        7: S := '9 6 3 ';
      end;
      Check(Name + 'Dialog', ByDialog = S, ByDialog);
      Check(Name + 'Skript', ByScript = S, ByScript);
      Check(Name + 'MCP', ByTool = S, ByTool);
    end;
    // the range is kept and wraps
    Way := 2;
    Mark(False, True, True);
    Start;
    S := Find + Find + Find + Find;
    Check('Suchen in der Auswahl: bricht an ihrem Rand um', S = '3 6 9 3 ', S);
    Check('Suchen: Hinweis auf den Umbruch', Pos(STR_SEARCH_FROM_START, M.StatusBar1.Panels[9].Text) > 0,
      M.StatusBar1.Panels[9].Text);
    // a new selection is a new range
    E.SelStart := 5;
    E.SelEnd := 13;
    S := Find + Find + Find + Find;
    Check('Suchen in der Auswahl: neue Auswahl', S = '6 9 12 6 ', S);
    E.SelStart := 7;
    S := '';
    try
      D.btnFindClick(nil);
    except
      on X: Exception do
        S := X.Message;
    end;
    Check('Suchen in der Auswahl: ohne Auswahl gemeldet', S = STR_SEARCH_NO_SELECTION, S);
    // the text to find is not taken from it
    Start;
    M.acEditFindReplace.Execute;
    Check('Suchen in der Auswahl: Suchtext bleibt', D.cbFind.Text = 'ab', D.cbFind.Text);
    // replace: only in the selection, longer ones move its end
    D.btnReplaceShowClick(nil);
    D.cbReplaceText.Checked := True;
    D.cbReplace.Text := 'xyz';
    Start;
    S := Find;
    D.btnReplaceClick(nil);
    S := S + EdText(E) + ' ' + Find + Find + Find;
    Check('Ersetzen in der Auswahl: ihr Ende wandert mit', S = '3 ab.xyz.ab.ab.ab 7 10 7 ', S);
    Fill(DATA);
    Start;
    D.btnFind.Enabled := True;
    D.cbFindChange(nil);
    M.MessageCount := 0;
    D.btnReplaceAllClick(nil);
    Check('Alle ersetzen in der Auswahl', EdText(E) = 'ab.xyz.xyz.xyz.ab', EdText(E));
    // backwards: the selected hit, then the next one before it
    Fill(DATA);
    Mark(True, False, False);
    E.SelStart := 7;
    Find;
    D.btnReplaceClick(nil);
    Check('Ersetzen rückwärts: der gefundene', EdText(E) = 'ab.xyz.ab.ab.ab', EdText(E));
    Way := 1;
    S := RunScriptE('!CMD.EditFindReplace "ab", 0, 1,, "", 1, 0,,,,, 1');
    Check('Ersetzen rückwärts: der nächste davor', EdText(E) = '.xyz.ab.ab.ab', EdText(E) + ' ' + S);
    // the last one is removed: the one before it still ends at the end
    Fill('..abab');
    E.SelStart := 0;
    S := RunScriptE('!CMD.EditFindReplace "ab", 0, 1,, "", 1, 0,,,,, 1,, 1');
    S := S + RunScriptE('!CMD.EditFindReplace "ab", 0, 1,, "", 1, 0,,,,, 1');
    Check('Ersetzen rückwärts: am Ende entfernt', EdText(E) = '..', EdText(E) + ' ' + S);
    Mark(True, False, True);
    D.cbFindText.Checked := False;
    D.cbRegExp.Checked := True;
    D.cbFind.Text := 'a+';
    D.cbFindChange(nil);
    Fill('aaa.aa.a');
    E.SelStart := 7;
    S := '';
    for Way := 1 to 3 do
      S := S + Find + IntToStr(E.SelCount) + ' ';
    Check('Suchen rückwärts: regulärer Ausdruck, ganze Treffer', S = '4 2 0 3 7 1 ', S);
    D.cbRegExp.Checked := False;
    D.cbFindText.Checked := True;
    Fill(DATA);
    E.SelStart := 2;
    E.SelEnd := 11;
    S := RunScriptE('!CMD.EditFindStore "ab", 0, 1,, 0, 1,,, 1');
    Check('Alle Stellen in der Auswahl', fmPosList.lvPositions.Items.Count = 3,
      IntToStr(fmPosList.lvPositions.Items.Count) + ' ' + S);
    E.Modified := False;
    M.CloseAllChildren;
    // sectors
    F := GetTempDir(False) + 'th-richtung.bin';
    WriteBytes(F, 'xabxcccccccc');
    S := RunScriptE('!CMD.DiskOpenFileAsDrive ''' + F + ''', 1, 0, 4, 0'#13#10'!CMD.DiskLastSector'#13#10 +
      '!CMD.EditFindReplace "ab", 0, 1,,,,,,, 1,, 1');
    Check('Suchen rückwärts: in den vorigen Sektoren', (M.EditorChildCount = 1) and
      (M.ActiveEditor.AsText = 'xabx') and (M.ActiveEditor.SelCount = 2), S);
    S := RunScriptE('!CMD.EditFindReplace "ab", 0, 1,,,,,,, 1,, 1,, 1');
    Check('Suchen: kein Umbruch auf einem Laufwerk', Pos(STR_NOT_FOUND, S) > 0, S);
    M.ActiveEditor.SelStart := 0;
    M.ActiveEditor.SelEnd := 3;
    S := RunScriptE('!CMD.EditFindReplace "cc", 0, 1,,,,,,, 1,,, 1');
    Check('Suchen in der Auswahl: bleibt in den Sektoren', (Pos(STR_NOT_FOUND, S) > 0) and
      (M.ActiveEditor.AsText = 'xabx'), S);
    D.FormActivate(nil);
    Check('Suchen: Umbruch auf einem Laufwerk grau', not D.cbWrap.Enabled);
    M.CloseAllChildren;
    D.FormActivate(nil);
    Check('Suchen: Umbruch sonst frei', D.cbWrap.Enabled);
  finally
    Mark(False, False, False);
    D.cbReplace.Text := '';
    D.Close;
    L.Free;
    Tools.Free;
    DeleteFile(F);
  end;
end;

{ the ai tool find without the case: whole characters of utf-16, not their bytes }
procedure CheckUtf16Search(M: TfmTinyHexer1Main);
var
  Tools: TTHMcpTools;

  // the places found in Data
  function Find(const Data, Text, Encoding: string): string;
  var
    E: TTHHexEditorEx;
    Args: TJSONObject;
    Failed: Boolean;
    S, Line: string;
  begin
    E := M.ActiveEditor;
    E.DataSize := 0;
    E.InsertBuffer(PChar(Data), Length(Data), 0, 'Test');
    Args := TJSONObject.Create;
    try
      Args.Add('text', Text);
      Args.Add('encoding', Encoding);
      Args.Add('ignoreCase', True);
      Args.Add('from', 0);
      S := Tools.CallTool('find', Args, Failed);
    finally
      Args.Free;
    end;
    Result := '';
    if Failed then
      Exit(S);
    for Line in S.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
      if Copy(Line, 1, 2) = '0x' then
        Result := Result + Copy(Line, Pos('(', Line) + 1, Pos(')', Line) - Pos('(', Line) - 1) + ' ';
  end;

const
  // s with caron, a, A, L with stroke
  LE = #$61#$01#$61#$00#$41#$00#$41#$01;
  BE = #$01#$61#$00#$61#$00#$41#$01#$41;
var
  S: string;
begin
  M.CloseAllChildren;
  M.NewEditorWindow('', True);
  Tools := TTHMcpTools.Create;
  try
    S := Find(LE, 'A', 'utf16le') + '/ ' + Find(BE, 'A', 'utf16be');
    Check('KI-Suche UTF-16: Buchstaben groß und klein', S = '2 4 / 2 4 ', S);
    S := Find(LE, 'Ł', 'utf16le') + '/ ' + Find(BE, 'Ł', 'utf16be');
    Check('KI-Suche UTF-16: kein anderes Zeichen', S = '6 / 6 ', S);
    S := Find('xaAx', 'A', 'utf8');
    Check('KI-Suche UTF-8: wie bisher', S = '1 2 ', S);
  finally
    Tools.Free;
    M.ActiveEditor.Modified := False;
    M.CloseAllChildren;
  end;
end;

type
  // ends a search that asks again and again
  TSearchEnd = class
    M: TfmTinyHexer1Main;
    procedure Tick(Sender: TObject);
  end;

procedure TSearchEnd.Tick(Sender: TObject);
begin
  if M.MessageCount >= 5 then
  begin
    ConfirmResult := mrNo;
    RunCancelled := True;
  end;
end;

{ find all over the whole drive, from a short view at the end }
procedure CheckFindAllSectors(M: TfmTinyHexer1Main; const Dir: string);

  function Open(AFirst: Integer): TfmChild;
  var
    Info: TOpenDiskInfo;
  begin
    Info := Default(TOpenDiskInfo);
    Info.Caption := 'img';
    Info.Device := Dir + 'sektoren.img';
    Info.BytesPerSector := 4;
    Info.LastSector := 7;
    Info.SectorsAtOnce := 4;
    Result := M.NewEditorWindow('', True).Parent as TfmChild;
    Result.OpenDiskImage(Info, AFirst);
    M.MessageCount := 0;
  end;

  function Found(AFirst: Integer): string;
  var
    C: TfmChild;
  begin
    C := Open(AFirst);
    Result := RunScriptE('!CMD.EditFindStore "X", 0, 1, , , 1');
    Result := Format('%d %d %d ', [C.CurrentSector, M.MessageCount, fmPosList.lvPositions.Items.Count]) + Result;
    M.CloseAllChildren;
  end;

  // cancel at the question for changed sectors ends the search
  procedure CheckSectorCancelled(AFirst: Integer);
  var
    C: TfmChild;
    T: TTimer;
    U: TSearchEnd;
    S: string;
  begin
    C := Open(AFirst);
    C.ReadOnlyView := False;
    C.Editor.WriteBuffer(PChar('z')^, 2, 1);
    U := TSearchEnd.Create;
    U.M := M;
    T := TTimer.Create(nil);
    try
      T.Interval := 20;
      T.OnTimer := U.Tick;
      ConfirmResult := mrCancel;
      S := RunScriptE('!CMD.EditFindStore "X", 0, 1, , 1, 1');
      Check(Format('Alle suchen ab Sektor %d: Abbrechen bei geändertem Sektor, eine Frage', [AFirst]),
        (M.MessageCount = 1) and (C.CurrentSector = AFirst) and C.Editor.Modified, IntToStr(M.MessageCount) + ' ' + S);
    finally
      ConfirmResult := mrYes;
      RunCancelled := False;
      T.Free;
      U.Free;
      C.Editor.Modified := False;
      M.CloseAllChildren;
    end;
  end;

var
  S: string;
begin
  M.CloseAllChildren;
  WriteBytes(Dir + 'sektoren.img', 'X0..X1..X2..X3..X4..X5..X6..X7..');
  S := Found(0);
  Check('Alle suchen, ganzes Laufwerk vom Anfang: eine Frage, alle 8', Pos(' 1 8 ', S) > 0, S);
  S := Found(7);
  Check('Alle suchen, ganzes Laufwerk vom letzten Sektor: eine Frage, alle 8', Pos(' 1 8 ', S) > 0, S);
  CheckSectorCancelled(0);
  CheckSectorCancelled(3);
  DeleteFile(Dir + 'sektoren.img');
end;

{ the button Close of the find dialog does not cancel a later search of a script }
procedure CheckSearchAfterClose(M: TfmTinyHexer1Main);
var
  E: TTHHexEditorEx;
  S: string;
begin
  M.CloseAllChildren;
  M.NewEditorWindow('', True);
  E := M.ActiveEditor;
  S := '--X-X-X--';
  E.InsertBuffer(PChar(S), Length(S), 0, 'Test');
  E.SelStart := 0;
  dlgFindReplace.btnCloseClick(nil);
  S := RunScriptE('!CMD.EditFindReplace "X", 0, 1');
  Check('Suchen aus dem Skript nach Close: gefunden', (E.SelCount = 1) and (Min(E.SelStart, E.SelEnd) = 2),
    IntToStr(E.SelCount) + ' ' + S);
  E.SelStart := 0;
  dlgFindReplace.btnCloseClick(nil);
  S := RunScriptE('!CMD.EditFindReplace "X", 0, 1, "", "Y", 1, 1');
  Check('Alle ersetzen aus dem Skript nach Close: alle ersetzt', EdText(E) = '--Y-Y-Y--', EdText(E) + ' ' + S);
  E.Modified := False;
  M.CloseAllChildren;
end;

type
  // the order of two bytes, in the dialog Convert
  TConvertUser = class
    Asked: Integer;
    function Swap(ADialog: TForm): Boolean;
  end;

function TConvertUser.Swap(ADialog: TForm): Boolean;
var
  D: TdlgConvert;
begin
  Inc(Asked);
  D := ADialog as TdlgConvert;
  D.rbSwap.Checked := True;
  D.rbSwapClick(nil);
  D.cbDataSize.ItemIndex := 0;
  D.cbFromChange(nil);
  Result := D.btnOK.Enabled;
end;

{ convert tells of bytes left over: with the dialog, for a script with one character
  set, and not if the script knows it }
procedure CheckConvertLeftOver(M: TfmTinyHexer1Main);
const
  DATA = '0123456789';
var
  E: TTHHexEditorEx;
  U: TConvertUser;
  S: string;

  procedure Start;
  begin
    M.CloseAllChildren;
    M.NewEditorWindow('', True);
    E := M.ActiveEditor;
    E.InsertBuffer(PChar(DATA), Length(DATA), 0, 'Test');
    E.SelStart := 0;
    E.SelEnd := 4;
    M.MessageCount := 0;
  end;

begin
  U := TConvertUser.Create;
  SetDialogAnswer('TdlgConvert', U.Swap);
  ConfirmResult := mrNo;
  try
    Start;
    // No aborts
    Catch(M.acEditConvert);
    Application.ProcessMessages;
    Check('Umwandeln über den Dialog: übrige Bytes gemeldet, nach Nein unverändert', (U.Asked = 1) and
      (M.MessageCount = 1) and (EdText(E) = DATA), Format('%d %d ', [U.Asked, M.MessageCount]) + EdText(E));
    Start;
    S := RunScriptE('!CMD.EditConvert "SWAP", "WORD", 1');
    Check('Umwandeln im Skript: übrige Bytes gemeldet', (M.MessageCount = 1) and (EdText(E) = DATA), S);
    Start;
    S := RunScriptE('!CMD.EditConvert "SWAP", "WORD", 1, 1');
    Check('Umwandeln im Skript, das es weiß: ohne Meldung', (M.MessageCount = 0) and (EdText(E) = '1032456789'), S);
  finally
    ConfirmResult := mrYes;
    SetDialogAnswer('TdlgConvert', nil);
    U.Free;
    E.Modified := False;
    M.CloseAllChildren;
  end;
end;

{ a recorded macro is lost only if the user wants it }
procedure CheckMacroNotLost(M: TfmTinyHexer1Main; const Dir: string);
var
  T: TTimer;
  U: TDialogUser;
  L: TStringList;
  S: string;

  // '' without an error
  function Stop(const AName: string): string;
  begin
    Result := '';
    M.ClearScriptArgs;
    if AName <> '' then
      M.AddScriptArg(AName);
    try
      M.acMacroRecordStop.Execute;
    except
      on E: Exception do
        Result := E.Message;
    end;
    M.ClearScriptArgs;
  end;

  procedure Record_;
  begin
    M.ActiveEditor.SelStart := 0;
    M.acMacroRecordStart.Execute;
    for S in TStringArray.Create('X', '0', '1') do
      M.AddScriptArg(S);
    M.acEditFindReplace.Execute;
    M.ClearScriptArgs;
  end;

begin
  M.CloseAllChildren;
  WriteBytes(Dir + 'makro.bin', '--X--');
  M.OpenFile(Dir + 'makro.bin');
  U := TDialogUser.Create;
  T := TTimer.Create(nil);
  L := TStringList.Create;
  try
    Record_;
    // cannot be written
    S := Stop(Dir + 'gibtsnicht\makro.ths');
    Check('Makro: nach einem Fehler beim Speichern läuft die Aufnahme weiter', (S <> '') and IsMacroRecording and
      not IsMacroPaused, S);
    T.Interval := 300;
    T.OnTimer := U.CancelSystem;
    M.MessageCount := 0;
    ConfirmResult := mrNo;
    Stop('');
    Check('Makro: Speichern abgebrochen, nach Nein läuft die Aufnahme weiter', (U.Asked > 0) and (M.MessageCount = 1) and
      IsMacroRecording and not IsMacroPaused, Format('%d %d', [U.Asked, M.MessageCount]));
    T.Enabled := False;
    S := Stop(Dir + 'makro.ths');
    Check('Makro: danach gespeichert', not IsMacroRecording and FileExists(Dir + 'makro.ths'), S);
    L.LoadFromFile(Dir + 'makro.ths');
    S := L.Text;
    Check('Makro: einmal und ganz', (Pos('EditFindReplace', S) > 0) and (Pos('EditFindReplace', S) = RPos('EditFindReplace', S)) and
      (Pos('FILECLOSE ed_p', S) = RPos('FILECLOSE ed_p', S)), S);
    Record_;
    T.Enabled := True;
    ConfirmResult := mrYes;
    Stop('');
    T.Enabled := False;
    Check('Makro: nach Ja verworfen', not IsMacroRecording);
  finally
    ConfirmResult := mrYes;
    if IsMacroRecording then
      StopMacro(L);
    L.Free;
    T.Free;
    U.Free;
    M.CloseAllChildren;
    DeleteFile(Dir + 'makro.ths');
  end;
end;

{ a character that the data cannot have is no '?' in a regular expression }
procedure CheckRegExpCharacters(M: TfmTinyHexer1Main);
var
  E: TTHHexEditorEx;
  Said: string;

  procedure Data(const S: string; ACharset: TTHCharset);
  begin
    if E <> nil then
      E.Modified := False;
    M.CloseAllChildren;
    M.NewEditorWindow('', True);
    E := M.ActiveEditor;
    E.InsertBuffer(PChar(S), Length(S), 0, 'Test');
    E.Charset := ACharset;
  end;

  // place and size of what was found
  function Find(const APattern: string; IgnoreCase: Boolean = False): string;
  begin
    E.SelStart := 0;
    Said := RunScriptE(Format('!CMD.EditFindReplace "%s", %d, 2, , , , , %d', [APattern, Ord(IgnoreCase), E.Charset.Id]));
    if E.SelCount = 0 then
      Result := '-'
    else
      Result := Format('%d+%d', [Min(E.SelStart, E.SelEnd), E.SelCount]);
  end;

  procedure Expect(const AName, AGot, AWant: string);
  begin
    Check('Regulärer Ausdruck, ' + E.Charset.Name + ': ' + AName, AGot = AWant, AGot + ' ' + Said);
  end;

  // not started, and the message has the character
  procedure Refused(const APattern, AChar: string);
  begin
    Expect(APattern + ' sucht nicht', Find(APattern), '-');
    Check('Regulärer Ausdruck, ' + E.Charset.Name + ': ' + APattern + ' nennt das Zeichen', Pos('"' + AChar + '"', Said) > 0, Said);
  end;

var
  W: UnicodeString;
  S: string;
  Big: Boolean;
  i: Integer;
begin
  E := nil;
  Data('-ab-', csAnsi);
  Expect('a.?b', Find('a.?b'), '1+2');
  Refused('aЖb', 'Ж');
  Refused('a😀b', '😀');
  // windows would take L for it
  Refused('Ł', 'Ł');
  S := RunScriptE(Format('!CMD.EditFindReplace "aЖb", 0, 2, "", "Y", 1, 1, %d', [CHARSET_ANSI]));
  Check('Regulärer Ausdruck, alle ersetzen: nichts geändert, Meldung', (EdText(E) = '-ab-') and (Pos('Ж', S) > 0), EdText(E) + ' ' + S);
  // - a, big and small zhe, b, two of a pair, -
  W := '-a'#$0416#$0436'b'#$D83D#$DE00#$D83D#$DE00'-';
  for Big := False to True do
  begin
    S := '';
    for i := 1 to Length(W) do
      if Big then
        S := S + Chr(Hi(Word(W[i]))) + Chr(Lo(Word(W[i])))
      else
        S := S + Chr(Lo(Word(W[i]))) + Chr(Hi(Word(W[i])));
    if Big then
      Data(S, csUtf16BE)
    else
      Data(S, csUtf16LE);
    Expect('aЖb trifft nicht auf anderes', Find('aЖb'), '-');
    Expect('aЖ', Find('aЖ'), '2+4');
    Expect('ж genau', Find('ж'), '6+2');
    Expect('ж ohne Groß und klein', Find('ж', True), '4+2');
    Expect('ж+ ohne Groß und klein', Find('ж+', True), '4+4');
    Expect('x|ж', Find('x|ж'), '6+2');
    Expect('Zeichen aus zwei Hälften mit +', Find('😀+'), '10+8');
    Refused('[Ж]', 'Ж');
  end;
  E.Modified := False;
  M.CloseAllChildren;
end;

type
  // types a number into the input dialog of a script
  TNumberUser = class
    Value, Seen: string;
    OK: Boolean;
    function Answer(ADialog: TForm): Boolean;
  end;

function TNumberUser.Answer(ADialog: TForm): Boolean;
var
  i: Integer;
begin
  Seen := ADialog.Caption;
  for i := 0 to ADialog.ComponentCount - 1 do
    if ADialog.Components[i] is TCustomEdit then
    begin
      Seen := Seen + '|' + TCustomEdit(ADialog.Components[i]).Text;
      if Value <> '' then
        TCustomEdit(ADialog.Components[i]).Text := Value;
    end
    else if ADialog.Components[i] is TLabel then
      Seen := Seen + '|' + TLabel(ADialog.Components[i]).Caption;
  Result := OK;
end;

{ the script function INPUTNUMBER: suggestion, typed number, cancelled }
procedure CheckInputNumber;
var
  U: TNumberUser;
  F: string;

  function Ask(const AArgs, AValue: string; AOK: Boolean): string;
  begin
    U.Value := AValue;
    U.OK := AOK;
    U.Seen := '';
    DeleteFile(F);
    Result := RunScriptE('VAR o FILE n SIGQWORD'#13#10'n = INPUTNUMBER(' + AArgs + ')'#13#10 +
      'o = FILEOPEN("' + StringReplace(F, '\', '\\', [rfReplaceAll]) + '", "c")'#13#10 +
      'FILEWRITE o, DEC(n)+" "+DEC(TYPEOF(n))'#13#10'FILECLOSE o');
    if FileExists(F) then
      Result := ReadBytes(F) + Result;
    Result := Result + ' <' + U.Seen + '>';
  end;

  procedure Test(const AName, AGot, AWant: string);
  begin
    Check('INPUTNUMBER: ' + AName, AGot = AWant, AGot);
  end;

begin
  F := GetTempDir(False) + 'th_number.txt';
  U := TNumberUser.Create;
  SetDialogAnswer('TCalcInputDialog', U.Answer);
  try
    Test('Vorschlag', Ask('"Titel", "Frage", 255', '', True), '255 5 <Titel|0xFF|Frage>');
    Test('getippt', Ask('"Titel", "Frage", 255', '0x10', True), '16 5 <Titel|0xFF|Frage>');
    Test('negativ', Ask('"Titel", "Frage"', '-5', True), '-5 5 <Titel|0x00|Frage>');
    Test('nur die Frage', Ask('"Frage"', '7', True), '7 5 <Enter a number|0x00|Frage>');
    // ends the script
    Test('abgebrochen', Ask('"Frage"', '7', False), ' <Enter a number|0x00|Frage>');
  finally
    SetDialogAnswer('TCalcInputDialog', nil);
    U.Free;
    DeleteFile(F);
  end;
end;

type
  { the scripts of the package that no probe runs }
  TToolScripts = class
    Props, Item: string; // what the windows of "customprops" have shown
    Colors: array of string;
    function CustomProps(ADialog: TForm): Boolean;
    procedure GetColors(Editor: TCustomTHHexEditor; var Fore, Back: TColor; var Bold: Boolean;
      Data: PChar; Position, Size: Int64; HexPane: Boolean);
    function Runs: string;
  end;

// the control of the form with this name
function PartOf(AForm: TForm; const AName: string): TControl;
var
  i: Integer;
begin
  for i := 0 to AForm.ComponentCount - 1 do
    if (AForm.Components[i] is TControl) and SameText(AForm.Components[i].Name, AName) then
      Exit(TControl(AForm.Components[i]));
  raise Exception.Create('no control ' + AName + ' in ' + AForm.Caption);
end;

{ adds a text and a number, changes the text, removes the number }
function TToolScripts.CustomProps(ADialog: TForm): Boolean;

  procedure Press(const AName: string);
  begin
    TButton(PartOf(ADialog, AName)).Click;
  end;

  procedure Keep;
  begin
    Props := Props + StringReplace(Trim(TListBox(PartOf(ADialog, 'lbprops')).Items.Text), #13#10, ',', [rfReplaceAll]) + '|';
  end;

  procedure Mark(AIndex: Integer);
  var
    L: TListBox;
  begin
    L := TListBox(PartOf(ADialog, 'lbprops'));
    L.ItemIndex := AIndex;
    if Assigned(L.OnClick) then
      L.OnClick(L);
  end;

var
  P: Integer;
begin
  Result := True;
  if ADialog.Caption = 'Custom file properties' then
  begin
    Keep;
    Item := 'Author;Ann;0';
    Press('btnAdd');
    Keep;
    Item := 'Count;42;1';
    Press('btnAdd');
    Keep;
    Item := ';Bob;';
    Mark(0);
    Press('btnModify');
    Keep;
    Mark(1);
    Press('btnRemove');
    Keep;
    Exit;
  end;
  // name;value;number
  P := Pos(';', Item);
  if P > 1 then
    TEdit(PartOf(ADialog, 'edName')).Text := Copy(Item, 1, P - 1)
  else
    Props := Props + '(' + ADialog.Caption + ' ' + TEdit(PartOf(ADialog, 'edName')).Text + ' ' +
      TEdit(PartOf(ADialog, 'edValue')).Text + ')';
  Delete(Item, 1, P);
  P := Pos(';', Item);
  TEdit(PartOf(ADialog, 'edValue')).Text := Copy(Item, 1, P - 1);
  if Copy(Item, P + 1, 1) = '1' then
    TCheckBox(PartOf(ADialog, 'cbNumber')).Checked := True;
  Result := PartOf(ADialog, 'btnOK').Enabled;
end;

procedure TToolScripts.GetColors(Editor: TCustomTHHexEditor; var Fore, Back: TColor; var Bold: Boolean;
  Data: PChar; Position, Size: Int64; HexPane: Boolean);
begin
  if Length(Colors) < Size then
    SetLength(Colors, Size);
  if Position < Length(Colors) then
  begin
    Colors[Position] := IntToHex(ColorToRGB(Back), 6);
    if Bold then
      Colors[Position] := Colors[Position] + 'b';
  end;
end;

// each run of the same colours: a letter in the order of its first appearance, b for bold, its length
function TToolScripts.Runs: string;
var
  i, n, k: Integer;
  Names: TStringList;
  S: string;
begin
  Result := '';
  Names := TStringList.Create;
  try
    n := 0;
    for i := 0 to High(Colors) do
    begin
      Inc(n);
      if (i < High(Colors)) and (Colors[i + 1] = Colors[i]) then
        Continue;
      S := Copy(Colors[i], 1, 6);
      k := Names.IndexOf(S);
      if k < 0 then
        k := Names.Add(S);
      Result := Result + Chr(Ord('A') + k) + Copy(Colors[i], 7, 1) + IntToStr(n) + ' ';
      n := 0;
    end;
    Result := Trim(Result);
  finally
    Names.Free;
  end;
end;

procedure CheckToolScripts(M: TfmTinyHexer1Main; const AScripts, Dir: string);
const
  COLOR = 'farben.ths';
var
  T: TToolScripts;
  U: TNumberUser;
  B: TTextBoxAnswer;
  Files: TScriptFiles;
  S, F: string;

  // the error of the script, '' if it went through
  function Run(const AName: string): string;
  var
    Own: string;
  begin
    Own := 'x3_' + StringReplace(AName, ' ', '_', [rfReplaceAll]) + '.ths';
    M.LastMessage := '';
    Result := '';
    try
      RunScript(ReadBytes(AScripts + AName + '.ths'), Own);
    except
      on E: Exception do
        Result := E.Message;
    end;
    Result := Result + M.LastMessage;
    DeleteFile(RunDir + Own);
  end;

  procedure Colored(const AName, AData, AWant: string);
  begin
    T.Colors := nil;
    WriteBytes(Dir + 'farbe.bin', AData);
    M.OpenFile(Dir + 'farbe.bin');
    WaitMessages(MaxInt, 500);
    M.ActiveChild.WindowState := wsMaximized;
    M.ActiveEditor.Invalidate;
    M.ActiveEditor.Update;
    Application.ProcessMessages;
    Check('Skript Color file structure: ' + AName, T.Runs = AWant, T.Runs);
    M.CloseAllChildren;
  end;

begin
  M.CloseAllChildren;
  T := TToolScripts.Create;
  U := TNumberUser.Create;
  B := TTextBoxAnswer.Create;
  F := Dir + 'x3.bin';
  try
    // Enumerate Differences
    S := Run('Enumerate Differences');
    Check('Skript Enumerate Differences: ohne Vergleich', Pos('No differences!', S) > 0, S);
    WriteBytes(Dir + 'x3-b.bin', 'aXcdefgh01234567YYYYYYYYYYYYz');
    WriteBytes(F, 'abcdefgh0123456789ABCDEFGHIJz');
    M.OpenFile(Dir + 'x3-b.bin');
    M.OpenFile(F);
    M.acCompareCompareEditor.Execute;
    Application.ProcessMessages;
    SetDialogAnswer('TdlgTextBox', B.Answer);
    S := Run('Enumerate Differences');
    SetDialogAnswer('TdlgTextBox', nil);
    Check('Skript Enumerate Differences: Liste', (S = '') and (B.Caption = 'File comparison') and
      (Trim(StringReplace(B.Text, #13#10, '|', [rfReplaceAll])) =
      'Difference block 1:'#9'0x0000000000000001 - 0x0000000000000001 ( 1 Byte)|' +
      'Difference block 2:'#9'0x0000000000000010 - 0x000000000000001B (12 Bytes)|'), S + B.Text);
    M.CloseAllChildren;

    // Set Jump Offset, and the jump that uses it
    M.OpenFile(F);
    SetDialogAnswer('TCalcInputDialog', U.Answer);
    U.OK := True;
    U.Value := '7';
    S := Run('Set Jump Offset');
    Check('Skript Set Jump Offset: gesetzt', S = '', S);
    S := Run('Jump forward');
    Check('Skript Set Jump Offset: Jump forward nimmt ihn', (S = '') and (M.ActiveEditor.GetCursorPos = 7),
      S + ' ' + IntToStr(M.ActiveEditor.GetCursorPos));
    U.Value := '';
    S := Run('Set Jump Offset');
    Check('Skript Set Jump Offset: schlägt ihn vor', (S = '') and (Pos('|0x07|', U.Seen) > 0), S + U.Seen);
    SetDialogAnswer('TCalcInputDialog', nil);

    // the two that copy
    SetClipText('vorher');
    M.ActiveEditor.SelStart := 2;
    M.ActiveEditor.SelCount := 5;
    S := Run('copytexttoclipboard');
    Check('Skript copytexttoclipboard: Auswahl', (S = '') and (ClipText = 'cdefg'), S + ClipText);
    M.ActiveEditor.ResetSelection(True);
    S := Run('copytexttoclipboard');
    Check('Skript copytexttoclipboard: alles', (S = '') and (ClipText = ReadBytes(F)), S + ClipText);
    ForceDirectories(ScriptsFolder + 'export');
    WriteBytes(ScriptsFolder + 'export\ex-hextext.ths', ReadBytes(AScripts + 'export\ex-hextext.ths'));
    try
      M.ActiveEditor.SelStart := 2;
      M.ActiveEditor.SelCount := 5;
      S := Run('copyhextoclipboard');
      Check('Skript copyhextoclipboard: Auswahl', (S = '') and (Trim(ClipText) = '63 64 65 66 67'), S + ClipText);
      M.ActiveEditor.ResetSelection(True);
      S := Run('copyhextoclipboard');
      Check('Skript copyhextoclipboard: alles', (S = '') and (StringReplace(Trim(ClipText), #13#10, '|', [rfReplaceAll]) =
        '61 62 63 64 65 66 67 68 30 31 32 33 34 35 36 37 |38 39 41 42 43 44 45 46 47 48 49 4A 7A'), S + ClipText);
    finally
      DeleteFile(ScriptsFolder + 'export\ex-hextext.ths');
      RemoveDir(ScriptsFolder + 'export');
    end;

    // customprops
    SetDialogAnswer('TScriptForm', T.CustomProps);
    S := Run('customprops');
    SetDialogAnswer('TScriptForm', nil);
    Check('Skript customprops: hinzufügen, ändern, entfernen', (S = '') and (T.Props =
      '|AUTHOR=Ann|AUTHOR=Ann,COUNT=42|(Edit custom property AUTHOR Ann)AUTHOR=Bob,COUNT=42|AUTHOR=Bob|'), S + T.Props);
    M.ActiveEditor.Modified := False;
    M.CloseAllChildren;

    // events/Color file structure: a chunk of an odd length has one byte more
    M.SetHighlighter(T, T.GetColors);
    WriteBytes(ScriptsFolder + COLOR, ReadBytes(AScripts + 'events\Color file structure.ths'));
    Files.Names := COLOR;
    ScriptEvents.Files := Files;
    Colored('RIFF', 'RIFF'#32#0#0#0'WAVE' + 'fmt '#3#0#0#0'abc'#0 + 'data'#6#0#0#0'123456',
      'Ab12 Bb4 C4 D4 Bb4 C4 E6');
    Colored('EXE', 'MZ' + StringOfChar(#0, $3A) + #$50#0#0#0 + StringOfChar(#0, $10) + 'PE'#0#0 + StringOfChar(#1, 24),
      'Ab2 B58 A4 B16 Cb4 C20 B4');
    Colored('BMP', 'BM'#62#0#0#0#0#0#0#0#54#0#0#0 + #40#0#0#0#2#0#0#0#1#0#0#0#1#0#24#0 + StringOfChar(#0, 24) + '12345678',
      'Ab2 B4 A4 B8 Cb8 D28 E8');
    Colored('BMP, alter Kopf mit Farbtabelle', 'BM'#36#0#0#0#0#0#0#0#32#0#0#0 + #12#0#0#0#8#0#1#0#1#0#1#0 + 'rgbRGB' + 'wxyz',
      'Ab2 B4 A4 B8 Cb4 D4 E6 F4');
    Colored('sonst nichts', StringOfChar('x', 100), 'A100');
  finally
    Files.Names := '';
    ScriptEvents.Files := Files;
    M.SetHighlighter(T, nil);
    DeleteFile(ScriptsFolder + COLOR);
    M.CloseAllChildren;
    DeleteFile(F);
    DeleteFile(Dir + 'x3-b.bin');
    DeleteFile(Dir + 'farbe.bin');
    B.Free;
    U.Free;
    T.Free;
  end;
end;

{ a dialog cancelled while a macro is recorded leaves no command, which would ask again }
procedure CheckDialogRecording(M: TfmTinyHexer1Main);
const
  OWN: array[0..7] of array[0..1] of string = (
    ('EditGoto', 'TCalcInputDialog'), ('EditSelect', 'TdlgSelect'), ('FileNewAdvanced', 'TdlgNewFileAdvanced'),
    ('EditConvert', 'TdlgConvert'), ('DiskOpenFileAsDrive', 'TdlgOpenDiskImage'), ('ToolsSettings', 'TdlgSettings'),
    ('FileProperties', 'TdlgFileProperties'), ('FilePrint', 'TfmPrinting'));
  SYSTEMS: array[0..3] of string = ('FileOpen', 'FileSaveSelection', 'FileInsertFile', 'FileSaveAs');
  ANSWERS: array[0..2] of Integer = (mrNo, mrYes, mrCancel);
  WORDS: array[0..2] of string = ('"discard"', '"save"', '');
  MOVES: array[0..4] of string = ('DiskNextSector', 'DiskPreviousSector', 'DiskFirstSector', 'DiskLastSector',
    'DiskGotoSectorPosition');
var
  L: TStringList;
  U: TDialogUser;
  T: TTimer;
  Image, S, Last: string;
  i, k, n: Integer;
  Other: TfmChild;

  procedure Run(const AName: string; const AArg: string = '');
  begin
    if AArg <> '' then
      M.AddScriptArg(AArg);
    try
      with M.FindComponent('ac' + AName) as uMacro.TAction do
      begin
        Update;
        Execute;
      end;
    finally
      M.ClearScriptArgs;
    end;
  end;

  function Recorded(const AName: string): Boolean;
  begin
    StopMacro(L);
    Result := Pos('CMD.' + AName, L.Text) > 0;
  end;

  procedure CloseAll;
  var
    n: Integer;
  begin
    for n := 0 to M.EditorChildCount - 1 do
      M.EditorChildren(n).Editor.Modified := False;
    M.CloseAllChildren;
    Application.ProcessMessages;
  end;

  procedure OpenImage;
  begin
    WriteBytes(Image, 'AAAABBBBCCCCDDDDEEEE');
    M.AddScriptArg(Image);
    M.AddScriptArg('1');
    M.AddScriptArg('2');
    M.AddScriptArg('4');
    M.AddScriptArg('0');
    M.acDiskOpenFileAsDrive.Execute;
    M.ClearScriptArgs;
  end;

  procedure Change;
  begin
    M.ActiveEditor.Data[0] := Ord('z');
    M.ActiveEditor.Modified := True;
  end;

  function State: string;
  begin
    Result := EdText(M.ActiveEditor) + ' ' + ReadBytes(Image);
  end;

begin
  Image := GetTempDir + 'th_dialog.img';
  L := TStringList.Create;
  U := TDialogUser.Create;
  T := TTimer.Create(nil);
  try
    CloseAll;
    WriteBytes(Image, '0123456789');
    M.OpenFile(Image);
    M.ActiveEditor.SelStart := 2;
    M.ActiveEditor.SelEnd := 5;
    for i := Low(OWN) to High(OWN) do
    begin
      SetDialogAnswer(OWN[i][1], U.Answer);
      U.Asked := 0;
      U.OK := False;
      M.acMacroRecordStart.Execute;
      Run(OWN[i][0]);
      Check('Dialog aufnehmen, ' + OWN[i][0] + ': abgebrochen', (U.Asked = 1) and not Recorded(OWN[i][0]),
        IntToStr(U.Asked) + ' ' + L.Text);
      if i in [1, 5] then
      begin
        U.OK := True;
        M.acMacroRecordStart.Execute;
        Run(OWN[i][0]);
        Check('Dialog aufnehmen, ' + OWN[i][0] + ': bestätigt', Recorded(OWN[i][0]), L.Text);
      end;
      SetDialogAnswer(OWN[i][1], nil);
    end;

    T.Interval := 300;
    T.OnTimer := U.CancelSystem;
    for i := Low(SYSTEMS) to High(SYSTEMS) do
    begin
      U.Asked := 0;
      M.acMacroRecordStart.Execute;
      T.Enabled := True;
      Run(SYSTEMS[i]);
      T.Enabled := False;
      Check('Dialog aufnehmen, ' + SYSTEMS[i] + ': abgebrochen', (U.Asked > 0) and not Recorded(SYSTEMS[i]),
        IntToStr(U.Asked) + ' ' + L.Text);
    end;

    // questions
    M.ActiveEditor.Modified := True;
    ConfirmResult := mrCancel;
    M.acMacroRecordStart.Execute;
    Run('FileExit');
    Check('Beenden aufnehmen: abgebrochen', not Recorded('FileExit'), L.Text);
    ConfirmResult := mrNo;
    M.ActiveEditor.DeleteSelection;
    M.acMacroRecordStart.Execute;
    Run('EditUndoClearBuffer');
    Check('Frage aufnehmen: nein', not Recorded('EditUndoClearBuffer'), L.Text);
    ConfirmResult := mrYes;
    M.acMacroRecordStart.Execute;
    Run('EditUndoClearBuffer');
    Check('Frage aufnehmen: ja', Recorded('EditUndoClearBuffer 1'), L.Text);
    CloseAll;

    // nothing for what has a line, a comment for the rest
    WriteBytes(Image + '2', '0123456789');
    M.OpenFile(Image + '2');
    M.acMacroRecordStart.Execute;
    M.ActiveEditor.InCharField := True;
    M.ActiveEditor.InsertMode := True;
    TypeKey(Ord('A'));
    TypeKey(VK_BACK);
    TypeKey(VK_DELETE);
    for i := 1 to 2 do
    begin
      for S in TStringArray.Create(IntToStr(i + 3), '0', '1', '', 'zz', '1', '1') do
        M.AddScriptArg(S);
      M.acEditFindReplace.Execute;
      M.ClearScriptArgs;
    end;
    Run('EditUndo');
    M.acMacroRecordPause.Execute;
    M.ActiveEditor.Data[1] := 0;
    M.acMacroRecordPause.Execute;
    StopMacro(L);
    Check('Aufnehmen ohne Lücke', Pos('not recorded', L.Text) = 0, L.Text);
    M.acMacroRecordRelative.Execute;
    M.ActiveEditor.Replace('ab', 3, 2, 2);
    StopMacro(L);
    Check('Aufnehmen: Hinweis auf die Lücke', Pos('= not recorded: data changed at 0x3, 2 bytes'#13#10, L.Text) > 0, L.Text);
    CloseAll;

    // the sectors of a disk image
    for i := Low(MOVES) to High(MOVES) do
      for k := Low(ANSWERS) to High(ANSWERS) do
      begin
        OpenImage;
        M.acMacroRecordRelative.Execute;
        Change;
        ConfirmResult := ANSWERS[k];
        if MOVES[i] = 'DiskGotoSectorPosition' then
          S := '1'
        else
          S := '';
        Run(MOVES[i], S);
        Last := MOVES[i];
        if S <> '' then
          Last := Last + ' 1,';
        S := 'Sektor aufnehmen, ' + MOVES[i] + ' ' + IntToStr(k);
        if ANSWERS[k] = mrCancel then
        begin
          Check(S, not Recorded(MOVES[i]), L.Text);
          CloseAll;
          Continue;
        end;
        Check(S, Recorded(Last + ' ' + WORDS[k]), L.Text);
        Last := State;
        CloseAll;
        OpenImage;
        Change;
        // a question would be cancelled
        ConfirmResult := mrCancel;
        n := M.MessageCount;
        RunScript(L.Text);
        Check(S + ': abgespielt das Gleiche', (State = Last) and (M.MessageCount = n), State + ' / ' + Last + ' ' + L.Text);
        CloseAll;
      end;

    // pinned: the state, also by the pin of another tab
    ConfirmResult := mrYes;
    M.NewEditorWindow('', True);
    Other := M.ActiveEditor.Parent as TfmChild;
    M.NewEditorWindow('', True);
    M.acMacroRecordRelative.Execute;
    Run('WindowPinTab');
    M.tcWindowsPinTab(M.tcWindows, M.tcWindows.Tabs.IndexOfObject(Other));
    M.acEditGoto.Execute;
    StopMacro(L);
    S := L.Text;
    Check('Anpinnen aufnehmen: Zustand', (Pos('!CMD.WindowPinTab 1', S) > 0) and
      (Pos('CURRENTFILE=' + EscapeMacroParam(Other.Caption) + #13#10'!CMD.WindowPinTab 1', S) > 0), S);
    RunScript('!CMD.WindowPinTab 1');
    Check('Anpinnen: noch einmal bleibt es', M.ActiveChild.Pinned);
    RunScript('!CMD.WindowPinTab 0');
    Check('Anpinnen: lösen', not M.ActiveChild.Pinned);
    RunScript('!CMD.WindowPinTab');
    Check('Anpinnen: ohne Angabe umschalten', M.ActiveChild.Pinned);
    CloseAll;

    M.NewEditorWindow('', True);
    RunScript('!CMD.ViewHighlightValues 1');
    M.acMacroRecordStart.Execute;
    Run('ViewHighlightValues');
    Check('Hervorheben aufnehmen: Zustand', Recorded('ViewHighlightValues 0'), L.Text);
    CloseAll;
  finally
    ConfirmResult := mrYes;
    T.Free;
    U.Free;
    L.Free;
    DeleteFile(Image);
    DeleteFile(Image + '2');
  end;
end;

{ through the message loop, which makes the character of the key, as for the keyboard }
procedure TypeKey(AKey: Word; ACtrl: Boolean = False; AShift: Boolean = False);
var
  Before, State: TKeyboardState;
begin
  GetKeyboardState(Before);
  State := Before;
  State[VK_CONTROL] := Ord(ACtrl) * $80;
  State[VK_SHIFT] := Ord(AShift) * $80;
  State[VK_MENU] := 0;
  SetKeyboardState(State);
  // the editor begins a selection with the shift key itself
  if AShift then
    PostMessage(M.ActiveEditor.Handle, WM_KEYDOWN, VK_SHIFT, 1);
  PostMessage(M.ActiveEditor.Handle, WM_KEYDOWN, AKey, 1);
  WaitMessages(MaxInt, 20);
  PostMessage(M.ActiveEditor.Handle, WM_KEYUP, AKey, PtrInt($C0000001));
  if AShift then
    PostMessage(M.ActiveEditor.Handle, WM_KEYUP, VK_SHIFT, PtrInt($C0000001));
  WaitMessages(MaxInt, 5);
  SetKeyboardState(Before);
end;

{ a window closed while a macro is recorded: whichever way, with the answer, so nothing is asked again }
procedure CheckCloseRecording(M: TfmTinyHexer1Main);
type
  TWay = (cwCommand, cwNamed, cwKey, cwTab, cwOtherTab, cwFrame, cwSystem, cwModule, cwAll, cwButActive, cwLeft,
    cwRight, cwUnchanged);
const
  ANSWERS: array[0..3] of Integer = (mrNo, mrYes, mrCancel, mrNone);
var
  L: TStringList;
  Way: TWay;
  Kind, i, Asked, Closed: Integer;
  Names: array[0..2] of string;
  Title, S, Last: string;

  procedure Fill(AIndex: Integer; ANew: Boolean = False);
  begin
    if ANew then
    begin
      M.NewEditorWindow('', True);
      M.ActiveEditor.InCharField := True;
      M.ActiveEditor.InsertMode := True;
    end
    else
    begin
      WriteBytes(Names[AIndex], 'alt');
      M.OpenFile(Names[AIndex]);
      M.ActiveEditor.InCharField := True;
      M.ActiveEditor.InsertMode := False;
    end;
  end;

  // the windows and the files
  function State: string;
  var
    k: Integer;
  begin
    Result := '';
    for k := 0 to M.EditorChildCount - 1 do
      Result := Result + '[' + EdText(M.EditorChildren(k).Editor) + ']';
    for k := 0 to 2 do
      if FileExists(Names[k]) then
        Result := Result + ' ' + ReadBytes(Names[k])
      else
        Result := Result + ' -';
  end;

  procedure CloseAll;
  var
    k: Integer;
  begin
    for k := 0 to M.EditorChildCount - 1 do
      M.EditorChildren(k).Editor.Modified := False;
    M.CloseAllChildren;
    Application.ProcessMessages;
    for k := 0 to 2 do
      DeleteFile(Names[k]);
  end;

  procedure Prepare;
  var
    k: Integer;
  begin
    for k := 0 to 2 do
      Fill(k);
    M.EditorChildren(1).BringToFront;
    WaitMessages(MaxInt, 20);
  end;

  procedure Change;
  var
    k: Integer;
  begin
    for k := 0 to 2 do
    begin
      M.EditorChildren(k).BringToFront;
      SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord('x'), 0);
      WaitMessages(MaxInt, 5);
    end;
    M.EditorChildren(1).BringToFront;
    WaitMessages(MaxInt, 5);
  end;

  procedure CloseIt;
  var
    W: TfmChild;
  begin
    W := M.EditorChildren(1);
    case Way of
      cwCommand: M.acFileClose.Execute;
      cwNamed:
        begin
          M.AddScriptArg(M.EditorChildren(0).Caption);
          M.acFileClose.Execute;
          M.ClearScriptArgs;
        end;
      cwKey:
        TypeKey(VK_F4, True);
      cwTab: M.tcWindows.OnCloseTab(M.tcWindows, M.tcWindows.Tabs.IndexOfObject(W));
      cwOtherTab: M.tcWindows.OnCloseTab(M.tcWindows, M.tcWindows.Tabs.IndexOfObject(M.EditorChildren(2)));
      cwFrame: SendMessage(W.Handle, WM_SYSCOMMAND, SC_CLOSE, 0);
      cwSystem: SendMessage(W.Handle, WM_CLOSE, 0, 0);
      cwModule: M.CloseEditor(W.Editor);
      cwAll: M.acFileCloseAll.Execute;
      cwButActive: M.acFileCloseAllButActive.Execute;
      cwLeft: M.acFileCloseAllLeft.Execute;
      cwRight: M.acFileCloseAllRight.Execute;
      cwUnchanged: M.acFileCloseAllUnchanged.Execute;
    end;
    WaitMessages(MaxInt, 50);
  end;

begin
  for i := 0 to 2 do
    Names[i] := GetTempDir + Format('th_schliessen_%d.bin', [i]);
  L := TStringList.Create;
  try
    CloseAll;
    for Way := Low(TWay) to High(TWay) do
      for Kind := 0 to 3 do
      begin
        WriteStr(Title, Way);
        Title := 'Schließen aufnehmen, ' + Title + ' ' + IntToStr(ANSWERS[Kind]) + ': ';
        Prepare;
        M.acMacroRecordStart.Execute;
        // mrNone: nothing changed, nothing to ask
        if ANSWERS[Kind] <> mrNone then
          Change
        else
          M.acEditSelectAll.Execute;
        ConfirmResult := ANSWERS[Kind];
        Asked := M.MessageCount;
        CloseIt;
        Asked := M.MessageCount - Asked;
        Closed := 3 - M.EditorChildCount;
        ConfirmResult := mrYes;
        if M.EditorChildCount > 0 then
          M.acEditSelectAll.Execute;
        StopMacro(L);
        S := State;
        Last := Format('%d %d %s %s', [Asked, Closed, S, L.Text]);
        Check(Title + 'aufgezeichnet', (Pos('!CMD.FileClose', L.Text) > 0) = ((Closed > 0) or (Way = cwUnchanged)), Last);
        CloseAll;
        Prepare;
        // a question would be cancelled
        ConfirmResult := mrCancel;
        Asked := M.MessageCount;
        RunScript(L.Text);
        ConfirmResult := mrYes;
        Check(Title + 'abgespielt das Gleiche', (State = S) and (M.MessageCount = Asked), State + ' / ' + Last);
        CloseAll;
      end;

    // different answers: the windows one by one
    Prepare;
    M.acMacroRecordStart.Execute;
    Change;
    M.EditorChildren(2).Editor.Modified := False;
    M.EditorChildren(0).DiscardChanges := True;
    ConfirmResult := mrYes;
    M.acFileCloseAll.Execute;
    StopMacro(L);
    Check('Schließen aufnehmen: verschiedene Antworten einzeln', (Pos('FileCloseAll', L.Text) = 0) and
      (Pos('!CMD.FileClose , "save"', L.Text) > 0) and (Pos('!CMD.FileClose , "discard"', L.Text) > 0), L.Text);
    CloseAll;

    // a new window is saved with a name
    Fill(0, True);
    M.acMacroRecordRelative.Execute;
    SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord('x'), 0);
    WaitMessages(MaxInt, 20);
    M.AddScriptArg(Names[0]);
    M.tcWindows.OnCloseTab(M.tcWindows, 0);
    WaitMessages(MaxInt, 50);
    M.ClearScriptArgs;
    StopMacro(L);
    S := State;
    Check('Schließen aufnehmen: neues Fenster gespeichert', (S = ' x - -') and
      (Pos('!CMD.FileSaveAs ' + EscapeMacroParam(Names[0]) + LineEnding + '!CMD.FileClose' + LineEnding, L.Text) > 0),
      S + L.Text);
    CloseAll;
    Fill(0, True);
    Asked := M.MessageCount;
    PlayMacro(L.Text);
    Check('Schließen aufnehmen: neues Fenster abgespielt', (State = S) and (M.MessageCount = Asked), State + L.Text);
    CloseAll;
  finally
    ConfirmResult := mrYes;
    L.Free;
  end;
end;

{ keys with Ctrl while a macro is recorded: the command, and not its control character as well }
procedure CheckCtrlKeys(M: TfmTinyHexer1Main);
var
  L: TStringList;
  S: string;
  Hex: Boolean;

  // the content and what comes back with undo
  function Again: string;
  begin
    Result := EdText(M.ActiveEditor);
    while M.ActiveEditor.CanUndo do
      M.acEditUndo.Execute;
    Result := StrToHexDump(Result) + '|' + StrToHexDump(EdText(M.ActiveEditor));
  end;

  procedure Fill;
  var
    D: TStringStream;
  begin
    M.NewEditorWindow('', True);
    D := TStringStream.Create('0123456789');
    try
      M.ActiveEditor.LoadFromStream(D);
    finally
      D.Free;
    end;
    M.ActiveEditor.InCharField := not Hex;
    M.ActiveEditor.Modified := False;
  end;

var
  C: Char;
  i, Way: Integer;
  Bad: string;
begin
  L := TStringList.Create;
  try
    for Hex := False to True do
      for Way := 0 to 3 do
      begin
        Fill;
        M.acMacroRecordStart.Execute;
        for C in 'ABCD' do
          TypeKey(Ord(C));
        case Way of
          // more often than there is something to undo or redo
          0:
            begin
              for i := 1 to 9 do
                TypeKey(Ord('Z'), True);
              for i := 1 to 2 do
                TypeKey(Ord('Y'), True);
              TypeKey(Ord('E'));
            end;
          1:
            begin
              for i := 1 to 2 do
                TypeKey(Ord('Z'), True);
              for i := 1 to 5 do
                TypeKey(Ord('Y'), True);
              TypeKey(Ord('E'));
            end;
          2:
            for C in 'CXAXVZVACVXZYV' do
              TypeKey(Ord(C), True);
          // backspace, delete, return, tab: as pressed, no byte with the code of the key
          3:
            begin
              TypeKey(VK_BACK);
              TypeKey(VK_BACK);
              TypeKey(Ord('E'));
              TypeKey(VK_LEFT);
              TypeKey(VK_DELETE);
              TypeKey(VK_DELETE);
              TypeKey(VK_RETURN);
              TypeKey(Ord('F'));
              TypeKey(VK_BACK);
              TypeKey(VK_TAB);
              TypeKey(Ord('A'));
              TypeKey(Ord('Z'), True);
              TypeKey(Ord('B'));
            end;
        end;
        StopMacro(L);
        S := Again;
        WriteStr(Bad, 'Strg-Tasten aufnehmen, ', BoolToStr(Hex, 'hex', 'Text'), ' ', Way);
        Check(Bad + ': keine Steuerzeichen', Pos('\0x', StringReplace(L.Text, '\0x08', '', [rfReplaceAll])) +
          Pos('\r', L.Text) + Pos('\t', L.Text) = 0, L.Text);
        i := L.IndexOf('!CMD.EditUndo');
        Check(Bad + ': Undo ohne Position', (i > 0) and (Pos('SendCharacters', L[i - 1]) + Pos('!CMD', L[i - 1]) > 0), L.Text);
        M.ActiveEditor.Modified := False;
        M.CloseAllChildren;
        Fill;
        L.Text := StringReplace(L.Text, 'CURRENTFILE=', '= CURRENTFILE=', []);
        PlayMacro(L.Text);
        Bad := Bad + ': abgespielt das Gleiche';
        // a script is one step
        Check(Bad, StrToHexDump(EdText(M.ActiveEditor)) = Copy(S, 1, Pos('|', S) - 1), EdText(M.ActiveEditor) + ' ' + S);
        M.ActiveEditor.Modified := False;
        M.CloseAllChildren;
        Application.ProcessMessages;
      end;
    // selected with the keys: only the place at the next command
    Hex := False;
    Fill;
    M.acMacroRecordStart.Execute;
    TypeKey(VK_HOME);
    for i := 1 to 4 do
      TypeKey(VK_RIGHT, False, True);
    M.acEditCopy.Execute;
    StopMacro(L);
    S := L.Text;
    i := Pos('"SelCount"', S);
    Check('Auswahl mit Tasten: nur der Endstand', (M.ActiveEditor.SelCount = 4) and (i > 0) and
      (Pos('"SelCount"', S, i + 1) = 0), S);
    M.ActiveEditor.Modified := False;
    M.CloseAllChildren;
  finally
    L.Free;
  end;
end;

{ selected to the left with the keys, cut, undone, pasted, while a script runs
  on every selection: the macro has the last place only, and none after a
  command that sets it }
procedure CheckPlaceRecording(M: TfmTinyHexer1Main);
const
  NAME = 'platz.ths';
var
  L: TStringList;
  Files: TScriptFiles;
  Content, Place, FileName: string;
  i, Step: Integer;
  WithScript: Boolean;

  function State: string;
  begin
    with M.ActiveEditor do
      Result := Format('%d+%d, %d', [Min(SelStart, SelEnd), SelCount, CursorPosOrEnd]);
  end;

  procedure Left(Count: Integer);
  var
    k: Integer;
  begin
    for k := 1 to Count do
    begin
      TypeKey(VK_LEFT, False, True);
      WaitMessages(MaxInt, 250);
    end;
  end;

  function Lines(const What: string): Integer;
  var
    T: string;
  begin
    Result := 0;
    for T in L do
      if Pos(What, T) = 1 then
        Inc(Result);
  end;

  // a line with a place comes only before the command that needs it
  function Unused: string;
  var
    k: Integer;
  begin
    Result := '';
    for k := 1 to L.Count - 1 do
      if ((Pos('!CMD.', L[k - 1]) = 1) and (Pos('FILESETPROP ed_p "Sel', L[k]) = 1)) or
        ((Pos('FILESETPROP', L[k]) = 1) and (L[k] = L[k - 1])) then
        Result := Result + L[k - 1] + ' / ' + L[k] + '; ';
  end;

begin
  M.CloseAllChildren;
  L := TStringList.Create;
  FileName := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'platz.bin';
  WriteBytes(ScriptsFolder + NAME, 'option event, "selection, change"'#13#10'var n longword'#13#10'n = 1'#13#10);
  try
    for WithScript := False to True do
    begin
      Files := Default(TScriptFiles);
      if WithScript then
        Files.Names := NAME;
      ScriptEvents.Files := Files;
      WriteBytes(FileName, '0123456789ABCDEFGHIJ');
      M.OpenFile(FileName);
      M.ActiveEditor.InsertMode := True;
      M.ActiveEditor.InCharField := True;
      M.ActiveEditor.SelStart := 12;
      WaitMessages(MaxInt, 300);
      M.acMacroRecordStart.Execute;
      Left(4);
      TypeKey(Ord('X'), True);
      WaitMessages(MaxInt, 300);
      for Step := 1 to 3 do
      begin
        TypeKey(Ord('Z'), True);
        WaitMessages(MaxInt, 300);
      end;
      TypeKey(Ord('X'), True);
      WaitMessages(MaxInt, 300);
      TypeKey(Ord('V'), True);
      WaitMessages(MaxInt, 300);
      TypeKey(Ord('V'), True);
      WaitMessages(MaxInt, 300);
      // moved on purpose
      TypeKey(VK_LEFT);
      WaitMessages(MaxInt, 300);
      for i := 0 to 2 do
        TypeKey(Ord('A') + i);
      WaitMessages(MaxInt, 300);
      // the byte at the cursor: with a selection in the macro, none after it
      TypeKey(VK_DELETE);
      WaitMessages(MaxInt, 300);
      TypeKey(Ord('D'));
      WaitMessages(MaxInt, 300);
      StopMacro(L);
      Content := EdText(M.ActiveEditor);
      Place := State;
      FileName := BoolToStr(WithScript, 'mit Skript', 'ohne Skript');
      Check('Positionen im Makro, ' + FileName + ': nur die nötigen Auswahlen', Lines('FILESETPROP ed_p "SelCount"') = 2, L.Text);
      Check('Positionen im Makro, ' + FileName + ': keine überflüssigen', Unused = '!CMD.EditPaste / FILESETPROP ed_p "SelStart" 10; ', Unused);
      FileName := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'platz.bin';
      M.ActiveEditor.Modified := False;
      M.CloseAllChildren;
      M.OpenFile(FileName);
      PlayMacro(L.Text);
      Check('Positionen im Makro: abgespielt das Gleiche', (Content = EdText(M.ActiveEditor)) and (Place = State),
        Content + ' ' + Place + ' / ' + EdText(M.ActiveEditor) + ' ' + State + L.Text);
      M.ActiveEditor.Modified := False;
      M.CloseAllChildren;
    end;
  finally
    ScriptEvents.Files := Default(TScriptFiles);
    DeleteFile(ScriptsFolder + NAME);
    DeleteFile(FileName);
    L.Free;
  end;
end;

{ a script of the tools menu is one call in a recorded macro }
procedure CheckToolRecording(M: TfmTinyHexer1Main);
var
  I: Integer;
  Act: uMacro.TAction;
  L: TStringList;
  Ch: WideChar;
  Typed: string;

  // an empty editor has no character field
  procedure OneByte;
  var
    D: TStringStream;
  begin
    D := TStringStream.Create('x');
    try
      M.ActiveEditor.LoadFromStream(D);
    finally
      D.Free;
    end;
    M.ActiveEditor.InsertMode := True;
    M.ActiveEditor.InCharField := True;
  end;

begin
  Act := nil;
  for I := 0 to M.ComponentCount - 1 do
    if (M.Components[I] is TModuleItemAction) and
      (TModuleItemAction(M.Components[I]).Caption = 'Testwerkzeug') then
      Act := TModuleItemAction(M.Components[I]);
  Check('Werkzeugmenü: Eintrag da', Act <> nil);
  if Act = nil then
    Exit;
  L := TStringList.Create;
  try
    // typed letters beyond ascii, and the same data when the macro runs
    M.NewEditorWindow('', True);
    OneByte;
    StartMacro;
    for Ch in UnicodeString('c'#$E4#$20AC'd') do
      SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord(Ch), 0);
    StopMacro(L);
    Typed := EdText(M.ActiveEditor);
    OneByte;
    // the macro names this window
    RunScript(L.Text);
    Check('Aufnahme: getippte Umlaute', (Typed = 'c'#$E4#$80'dx') and
      (EdText(M.ActiveEditor) = Typed),
      Typed + ' / ' + EdText(M.ActiveEditor) + ' / ' + L.Text);
    M.ActiveEditor.Modified := False;
    M.NewEditorWindow('', True);
    StartMacro;
    Act.Execute;
    StopMacro(L);
    Check('Aufnahme: Skript im Werkzeugmenü als ein Aufruf',
      (L.Count > 1) and (Pos('!CMD.ToolsExecuteScript "', L[L.Count - 2]) = 1) and
      (Pos('werkzeug.ths"', L[L.Count - 2]) > 0) and
      (Pos('!CMD.', L.Text) = RPos('!CMD.', L.Text)), L.Text);
    M.CloseAllChildren;
  finally
    L.Free;
  end;
end;

{ a script that runs automatically on events, told by the program itself }
procedure CheckScriptEvents(M: TfmTinyHexer1Main; const Dir: string);
const
  NAME = 'ereignis.ths';
var
  Files: TScriptFiles;
  T: QWord;
  I: Integer;
begin
  M.CloseAllChildren;
  Application.ProcessMessages;
  ForceDirectories(ScriptsFolder);
  WriteBytes(ScriptsFolder + NAME, 'option event, "open, selection, theme"'#13#10 +
    'var t text'#13#10't = PARAMS(0) + " " + dec(FILE_COUNT)'#13#10'msgbox t'#13#10);
  WriteBytes(Dir + 'ereignis.bin', StringOfChar('x', 4096));
  try
    Files.Names := NAME;
    ScriptEvents.Files := Files;
    WaitMessages(MaxInt, 300);
    M.MessageCount := 0;
    M.LastMessage := '';
    M.OpenFile(Dir + 'ereignis.bin');
    WaitMessages(MaxInt, 500);
    Check('Ereignis: Datei geöffnet', (M.MessageCount in [1, 2]) and
      ((M.LastMessage = 'open 1') or (M.LastMessage = 'selection 1')), IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    M.MessageCount := 0;
    for I := 1 to 50 do
    begin
      M.ActiveEditor.SelStart := I;
      Application.ProcessMessages;
    end;
    WaitMessages(MaxInt, 500);
    Check('Ereignis: Auswahl einmal gemeldet', (M.MessageCount = 1) and (M.LastMessage = 'selection 1'),
      IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    M.MessageCount := 0;
    if THThemeDark then
      M.acViewThemeLight.Execute
    else
      M.acViewThemeDark.Execute;
    WaitMessages(MaxInt, 500);
    Check('Ereignis: Design gewechselt', (M.MessageCount = 1) and (M.LastMessage = 'theme 1'),
      IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    if THThemeDark then
      M.acViewThemeLight.Execute
    else
      M.acViewThemeDark.Execute;
    Files.Names := '';
    ScriptEvents.Files := Files;
    M.MessageCount := 0;
    WaitMessages(MaxInt, 300);
    Check('Ereignis: ausgeschaltet', M.MessageCount = 0, M.LastMessage);
    // the cost of each move of the cursor
    WriteBytes(ScriptsFolder + NAME, 'option event, "selection"'#13#10'var f file x qword'#13#10 +
      'f = FILEOPEN("::current")'#13#10'x = FILEGETPROP(f, "AbsolutePosition")'#13#10'FILECLOSE f'#13#10);
    Files.Names := NAME;
    ScriptEvents.Files := Files;
    T := GetTickCount64;
    for I := 1 to 200 do
    begin
      M.ActiveEditor.SelStart := I;
      Application.ProcessMessages;
      ScriptEvents.Tick(nil);
    end;
    T := GetTickCount64 - T;
    Check('Ereignis: schnell genug', T < 4000, IntToStr(T) + ' ms');
    WriteLn('200 Ereignisse: ', T, ' ms');
  finally
    Files.Names := '';
    ScriptEvents.Files := Files;
    DeleteFile(ScriptsFolder + NAME);
    M.CloseAllChildren;
    DeleteFile(Dir + 'ereignis.bin');
  end;
end;

{ the event "switch": once, when another window stays active }
procedure CheckSwitchEvent(M: TfmTinyHexer1Main; const Dir: string);
const
  NAME = 'wechsel.ths';
var
  Files: TScriptFiles;
  Names: array[0..2] of string;
  I: Integer;

  function Current: string;
  begin
    Result := '';
    if M.ActiveEditor <> nil then
      Result := ExtractFileName(M.ActiveEditor.FileName);
  end;

  // what the script has told since the last time
  procedure Told(const What, Want: string);
  var
    S: string;
    i: Integer;
  begin
    WaitMessages(MaxInt, 400);
    i := Pos('|', M.LastMessage);
    S := IntToStr(M.MessageCount) + ' ';
    if M.LastMessage <> '' then
      S := Format('%s%s [%s]', [S, Copy(M.LastMessage, 1, i - 1), ExtractFileName(Copy(M.LastMessage, i + 1, MaxInt))]);
    Check('Fensterwechsel: ' + What, S = Want, S);
    M.MessageCount := 0;
    M.LastMessage := '';
  end;

  // the text field of its tool window; SetTo is put into it
  function ScriptWindowText(const SetTo: string = ''): string;
  var
    k, j: Integer;
  begin
    Result := '';
    for k := 0 to Screen.FormCount - 1 do
      if (Screen.Forms[k] is TScriptWindow) and (TScriptWindow(Screen.Forms[k]).Body <> nil) then
        with TScriptWindow(Screen.Forms[k]).Body do
          for j := 0 to ControlCount - 1 do
            if Controls[j] is TCustomMemo then
            begin
              Result := Result + TCustomMemo(Controls[j]).Text;
              if SetTo <> '' then
                TCustomMemo(Controls[j]).Text := SetTo;
            end;
  end;

begin
  M.CloseAllChildren;
  Application.ProcessMessages;
  for I := 0 to 2 do
  begin
    Names[I] := Dir + Format('wechsel%d.bin', [I]);
    WriteBytes(Names[I], 'abc');
  end;
  try
    WriteBytes(ScriptsFolder + NAME, 'option event, "open, switch"'#13#10'var t text'#13#10 +
      't = PARAMS(0) + "|" + CURRENTFILE'#13#10'msgbox t'#13#10);
    Files.Names := NAME;
    ScriptEvents.Files := Files;
    WaitMessages(MaxInt, 300);
    M.MessageCount := 0;
    M.LastMessage := '';
    for I := 0 to 2 do
    begin
      M.OpenFile(Names[I]);
      Told('öffnen ist kein Wechsel', '1 open [' + ExtractFileName(Names[I]) + ']');
    end;
    M.tcWindows.TabIndex := 0;
    M.tcWindows.OnChange(M.tcWindows);
    Told('Reiter', '1 switch [' + Current + ']');
    TypeKey(VK_TAB, True);
    Told('Strg+Tab', '1 switch [' + Current + ']');
    // passing by does not count
    for I := 0 to 2 do
      M.EditorChildren(I).BringToFront;
    for I := 0 to 1 do
      M.EditorChildren(I).BringToFront;
    Told('mehrere schnell', '1 switch [' + Current + ']');
    M.EditorChildren(0).BringToFront;
    M.EditorChildren(1).BringToFront;
    Told('hin und zurück', '0 ');
    M.EditorChildren(0).Close;
    Told('ein anderes geschlossen', '0 ');
    M.acFileClose.Execute;
    Told('das aktive geschlossen', '1 switch [' + Current + ']');
    M.acFileClose.Execute;
    Told('das letzte geschlossen', '1 switch []');
    M.OpenFile(Names[2]);
    Told('wieder eines', '1 open [wechsel2.bin]');
    // as a workspace does it
    M.CloseAllChildren;
    M.OpenFile(Names[0]);
    M.OpenFile(Names[1]);
    Told('andere Dateien', '2 open [wechsel1.bin]');
    M.CloseAllChildren;
    Told('alle geschlossen', '1 switch []');
    // the one that comes with the program
    WriteBytes(ScriptsFolder + NAME, ReadBytes(ExtractFilePath(ParamStr(0)) + '..\..\runtime\scripts\Checksums.ths'));
    WriteBytes(Names[1], 'xyz');
    M.OpenFile(Names[0]);
    M.OpenFile(Names[1]);
    ScriptEvents.Files := Default(TScriptFiles);
    ScriptEvents.Files := Files;
    WaitMessages(MaxInt, 500);
    M.EditorChildren(0).BringToFront;
    WaitMessages(MaxInt, 500);
    Check('Fensterwechsel: Prüfsummen der aktiven Datei', Pos('900150983cd24fb0d6963f7d28e17f72', LowerCase(ScriptWindowText)) > 0,
      ScriptWindowText);
    // a mark in place of the sums shows whether they are calculated again
    ScriptWindowText('alt');
    M.ActiveEditor.SelStart := 1;
    WaitMessages(MaxInt, 500);
    Check('Prüfsummen: Cursor bewegt, nicht neu gerechnet', Trim(ScriptWindowText) = 'alt', ScriptWindowText);
    M.ActiveEditor.SelCount := 2;
    WaitMessages(MaxInt, 500);
    Check('Prüfsummen: Auswahl', Pos('Selection: 2 bytes', ScriptWindowText) = 1, ScriptWindowText);
    TypeKey(VK_LEFT);
    WaitMessages(MaxInt, 500);
    Check('Prüfsummen: wieder die ganze Datei', Pos('Whole file: 3 bytes', ScriptWindowText('alt')) = 1, ScriptWindowText);
    M.ActiveEditor.InsertMode := False;
    M.ActiveEditor.InCharField := True;
    TypeKey(Ord('X'));
    WaitMessages(MaxInt, 500);
    Check('Prüfsummen: Daten geändert', Pos('Whole file: 3 bytes', ScriptWindowText('alt')) = 1, ScriptWindowText);
    M.ActiveEditor.Modified := False;
    M.EditorChildren(1).BringToFront;
    WaitMessages(MaxInt, 500);
    Check('Prüfsummen: anderes Fenster', Pos('Whole file: 3 bytes', ScriptWindowText) = 1, ScriptWindowText);
    M.CloseAllChildren;
    WaitMessages(MaxInt, 500);
    Check('Fensterwechsel: keine Prüfsummen ohne Datei', Trim(ScriptWindowText) = 'No file is open.', ScriptWindowText);
  finally
    ScriptEvents.Files := Default(TScriptFiles);
    DeleteFile(ScriptsFolder + NAME);
    M.CloseAllChildren;
    for I := 0 to 2 do
      DeleteFile(Names[I]);
  end;
end;

{ the tool window of a script: its command, docking, the script changed or off }
{ check_script, and HOST_FUNCS has the functions of the main window }
procedure CheckScriptCheck;
var
  Tools: TTHMcpTools;
  Script: TScript;
  F: THostFunc;
  S, Missing: string;
  Failed, Found: Boolean;
  I: Integer;

  function Ask(const Key, Value: string): string;
  var
    Args: TJSONObject;
  begin
    Args := TJSONObject.Create;
    try
      Args.Add(Key, Value);
      Result := Tools.CallTool('check_script', Args, Failed);
    finally
      Args.Free;
    end;
  end;

begin
  Script := TScript.Create;
  try
    SetScriptEvents(Script);
    Missing := '';
    for F in HOST_FUNCS do
    begin
      Found := False;
      for I := 0 to High(HOST_FUNCS) do
        Found := Found or (Script.ExtFuncName(I) = F.Name);
      if not Found then
        Missing := Missing + ' ' + F.Name;
    end;
    Check('Skriptprüfung: Funktionen des Hauptfensters', Missing = '', Missing);
  finally
    Script.Free;
  end;
  Tools := TTHMcpTools.Create;
  ForceDirectories(ScriptsSubFolder(SCRIPTS_INC));
  WriteBytes(ScriptsSubFolder(SCRIPTS_INC) + 'teil.ths', 'var teil longword');
  WriteBytes(ScriptsFolder + 'pruefen.ths', 'include ''teil.ths'''#13#10'teil = 1');
  try
    S := Ask('script', 'error "ran"');
    Check('check_script: ohne Fehler, läuft nicht', not Failed and (Pos('No errors', S) = 1), S);
    S := Ask('script', 'msgbox 1'#13#10'!CMD.FileOpne "x"'#13#10'nonsense 1');
    Check('check_script: Zeilen', Failed and (Pos('Line 2: ', S) = 1) and (Pos('Line 3: ', S) > 0), S);
    S := Ask('script', 'include ''teil.ths'''#13#10'teil = nichts');
    Check('check_script: Einbinden aus inc', Failed and (Pos('nichts', S) > 0) and (Pos('Line 2: ', S) = 1), S);
    S := Ask('file', 'pruefen');
    Check('check_script: Datei aus list_scripts', not Failed, S);
  finally
    DeleteFile(ScriptsFolder + 'pruefen.ths');
    DeleteFile(ScriptsSubFolder(SCRIPTS_INC) + 'teil.ths');
    RemoveDir(ScriptsSubFolder(SCRIPTS_INC));
    Tools.Free;
  end;
end;

procedure CheckScriptWindow(M: TfmTinyHexer1Main; const Dir: string);
const
  NAME = 'fenster.ths';
  TEXT = 'option window, "%s"'#13#10'option event, "selection"'#13#10 +
    'if PARAMS(0) == "selection"'#13#10'var f file'#13#10'f = fileopen("::current")'#13#10 +
    'GUISETPROP("window.b", "CAPTION", dec(FILEGETPROP(f, "SelCount")))'#13#10'endif'#13#10 +
    'if PARAMS(0) == "window"'#13#10 +
    'GUICREATE("BUTTON", "window.b", "CAPTION", "go", "ALIGN", 1, "ONCLICK", "clicked")'#13#10 +
    'endif'#13#10'end'#13#10'@@clicked'#13#10'!CMD.EditSelectAll'#13#10'msgbox "clicked"'#13#10'return'#13#10;
var
  Files: TScriptFiles;
  W: TScriptWindow;
  S: string;

  // the answer of run_script
  function RunByAi: string;
  var
    Tools: TTHMcpTools;
    Args: TJSONObject;
    Failed: Boolean;
  begin
    Tools := TTHMcpTools.Create;
    Args := TJSONObject.Create;
    try
      Args.Add('file', NAME);
      Result := Tools.CallTool('run_script', Args, Failed);
    finally
      Args.Free;
      Tools.Free;
    end;
  end;

  function Window: TScriptWindow;
  var
    I: Integer;
  begin
    for I := 0 to Screen.CustomFormCount - 1 do
      if Screen.CustomForms[I] is TScriptWindow then
        Exit(TScriptWindow(Screen.CustomForms[I]));
    Result := nil;
  end;

  function Command(const Title: string): TAction;
  var
    I: Integer;
  begin
    for I := 0 to M.alMain.ActionCount - 1 do
      if TAction(M.alMain.Actions[I]).Caption = Title then
        Exit(TAction(M.alMain.Actions[I]));
    Result := nil;
  end;

begin
  ForceDirectories(ScriptsFolder);
  WriteBytes(ScriptsFolder + NAME, Format(TEXT, ['Fenster A']));
  try
    M.OpenFile(Dir + 'skript.bin');
    Check('Skriptfenster: ohne Schalter kein Befehl', Command('Fenster A') = nil);
    M.MessageCount := 0;
    M.ExecuteScript(ScriptsFolder + NAME, '', akOwnScript);
    WaitMessages(MaxInt, 200);
    Check('Skriptfenster: von Hand gestartet, Hinweis statt Lauf', (M.MessageCount = 1) and
      (Pos('window of its own and was not run', M.LastMessage) > 0) and (Window = nil), M.LastMessage);
    M.MessageCount := 0;
    S := RunByAi;
    Check('Skriptfenster: KI bekommt den Hinweis als Text', (Pos('Switch it on', S) > 0) and
      (M.MessageCount = 0) and (Window = nil), S);
    Files.Names := NAME;
    ScriptEvents.Files := Files;
    WaitMessages(MaxInt, 400);
    W := Window;
    Check('Skriptfenster: beim Einschalten sichtbar', (W <> nil) and W.Visible and Command('Fenster A').Checked);
    if W = nil then
      Exit;
    Check('Skriptfenster: gefüllt', (W.Body <> nil) and (W.Body.ControlCount = 1));
    M.MessageCount := 0;
    (W.Body.Controls[0] as TScriptButton).Click;
    Check('Skriptfenster: Knopf ruft das Skript', M.LastMessage = 'clicked', M.LastMessage);
    WaitMessages(MaxInt, 400);
    Check('Skriptfenster: Auswahl durch den Knopf ist ein Ereignis', TScriptButton(W.Body.Controls[0]).Caption = '10',
      TScriptButton(W.Body.Controls[0]).Caption);
    ToolDock.DockForm(W, ddEdgeRight, nil);
    WaitMessages(MaxInt, 200);
    Check('Skriptfenster: angedockt', ToolDock.IsDocked(W) and (Pos(W.Name, ToolDock.SaveLayout) > 0),
      ToolDock.SaveLayout);
    Check('Skriptfenster: füllt das Dock', W.Body.ClientWidth = W.ClientWidth);
    Command('Fenster A').Execute;
    WaitMessages(MaxInt, 200);
    Check('Skriptfenster: Befehl schließt', not W.Visible and not Command('Fenster A').Checked);
    M.MessageCount := 0;
    S := RunByAi;
    WaitMessages(MaxInt, 200);
    Check('Skriptfenster: KI öffnet es nicht', (Pos('was not run', S) > 0) and
      (M.MessageCount = 0) and not W.Visible, S);
    M.ExecuteScript(ScriptsFolder + NAME, '', akOwnScript);
    WaitMessages(MaxInt, 300);
    Check('Skriptfenster: von Hand gestartet öffnet es', W.Visible and Command('Fenster A').Checked and
      (M.MessageCount = 0), M.LastMessage);
    Command('Fenster A').Execute;
    Command('Fenster A').Execute;
    WaitMessages(MaxInt, 300);
    Check('Skriptfenster: Befehl öffnet, Inhalt bleibt', W.Visible and (W.Body <> nil) and (W.Body.ControlCount = 1));
    // the file is changed
    WriteBytes(ScriptsFolder + NAME, Format(TEXT, ['Fenster B']));
    FileSetDate(ScriptsFolder + NAME, DateTimeToFileDate(Now + 1));
    W.Visible := False;
    W.Body.Free;
    Command('Fenster A').Execute;
    WaitMessages(MaxInt, 500);
    Check('Skriptfenster: neuer Titel', (Window = W) and (W.Caption = 'Fenster B') and (Command('Fenster A') = nil) and
      (Command('Fenster B') <> nil) and Command('Fenster B').Checked);
    Check('Skriptfenster: neu gefüllt', (W.Body <> nil) and (W.Body.ControlCount = 1));
    Files.Names := '';
    ScriptEvents.Files := Files;
    WaitMessages(MaxInt, 300);
    Check('Skriptfenster: ausgeschaltet', (Window = nil) and (Command('Fenster B') = nil) and
      (Pos('ScriptWindow', ToolDock.SaveLayout) = 0), ToolDock.SaveLayout);
  finally
    Files.Names := '';
    ScriptEvents.Files := Files;
    DeleteFile(ScriptsFolder + NAME);
    M.CloseAllChildren;
  end;
end;

{ random keys and commands: the recorded macro gives the same data and place }
procedure CheckRandomRecording(M: TfmTinyHexer1Main; First, Last: Integer);
const
  CHARS: array[0..7] of WideChar = ('a', '1', 'F', '0', 'x', '9', #$E4, #$20AC);
  KEYS: array[0..11] of Word = (VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_HOME,
    VK_END, VK_BACK, VK_BACK, VK_DELETE, VK_INSERT, VK_TAB, VK_NEXT);
var
  Acts: array[0..9] of TAction;
  Ops: array[0..5] of Integer;
  Seed, i, Bad: Integer;
  L: TStringList;
  Direct, Played, Names, FirstBad: string;

  procedure Fresh;
  var
    D: TStringStream;
  begin
    D := TStringStream.Create('abcdefghijklmnopqrstuvwxyz');
    try
      M.ActiveEditor.LoadFromStream(D);
    finally
      D.Free;
    end;
    M.ActiveEditor.Charset := csAnsi;
    M.ActiveEditor.InsertMode := True;
    M.ActiveEditor.InCharField := False;
    M.ActiveEditor.SelStart := 3;
  end;

  function State: string;
  begin
    with M.ActiveEditor do
      Result := Format('%s|%d %d %d %d %d', [EdText(M.ActiveEditor),
        CursorPosOrEnd, Min(SelStart, SelEnd), SelCount, Ord(InsertMode),
        Ord(InCharField)]);
  end;

  // with shift or control held, as this thread sees it
  procedure WithKey(Hold: Word; Down: Boolean);
  var
    K: TKeyboardState;
  begin
    GetKeyboardState(K);
    K[Hold] := Ord(Down) * $80;
    SetKeyboardState(K);
    if Down then
      SendMessageW(M.ActiveEditor.Handle, WM_KEYDOWN, Hold, 1)
    else
      SendMessageW(M.ActiveEditor.Handle, WM_KEYUP, Hold, LPARAM($C0000001));
  end;

  procedure Run(Op: Integer);
  begin
    try
      case Op div 100 of
        3, 4:
        begin
          Names := Names + IfThen(Op < 400, ' shift+', ' ctrl+') +
            IntToStr(KEYS[Op mod 100]);
          WithKey(IfThen(Op < 400, VK_SHIFT, VK_CONTROL), True);
          try
            SendMessageW(M.ActiveEditor.Handle, WM_KEYDOWN, KEYS[Op mod 100], 1);
          finally
            WithKey(IfThen(Op < 400, VK_SHIFT, VK_CONTROL), False);
          end;
        end;
        0:
        begin
          Names := Names + ' ' + UTF8Encode(UnicodeString(CHARS[Op]));
          SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord(CHARS[Op]), 0);
        end;
        1:
        begin
          Names := Names + ' key' + IntToStr(KEYS[Op - 100]);
          SendMessageW(M.ActiveEditor.Handle, WM_KEYDOWN, KEYS[Op - 100], 1);
          // the character of the key, as TranslateMessage gives it
          if KEYS[Op - 100] = VK_BACK then
            SendMessageW(M.ActiveEditor.Handle, WM_CHAR, 8, 0);
        end;
      else
        Names := Names + ' ' + Acts[Op - 200].Name;
        Acts[Op - 200].Update;
        // not recorded: the second digit with a selection (nibble commands
        // use it), and a selection between two characters of a unicode view
        if Acts[Op - 200].Enabled and ((M.ActiveEditor.SelCount = 0) or
          (Op - 200 < 5)) then
          Acts[Op - 200].Execute
        else
          Names := Names + '-';
      end;
    except
      on E: Exception do
        Names := Names + '!';
    end;
    Application.ProcessMessages;
  end;

begin
  Acts[0] := M.acEditSelectAll;
  Acts[1] := M.acEditDelete;
  Acts[2] := M.acEditUndo;
  Acts[3] := M.acEditUndo;
  Acts[4] := M.acEditRedo;
  Acts[5] := M.acEditInsertNibble;
  Acts[6] := M.acEditDeleteNibble;
  Acts[7] := M.acViewToggleInsertMode;
  Acts[8] := M.acViewTranslationUTF16LE;
  Acts[9] := M.acViewTranslationUTF16BE;
  Bad := 0;
  FirstBad := '';
  L := TStringList.Create;
  try
    M.NewEditorWindow('', True);
    for Seed := First to Last do
    begin
      RandSeed := Seed;
      for i := 0 to High(Ops) do
        case Random(10) of
          0..3: Ops[i] := Random(Length(CHARS));
          4..5: Ops[i] := 100 + Random(Length(KEYS));
          6: Ops[i] := 300 + Random(Length(KEYS));
          7: Ops[i] := 400 + Random(Length(KEYS));
        else
          Ops[i] := 200 + Random(Length(Acts));
        end;
      Fresh;
      Names := '';
      StartMacro;
      for i := 0 to High(Ops) do
        Run(Ops[i]);
      MacroCheckCurrentEditor; // as the command that stops
      StopMacro(L);
      Direct := State;
      Fresh;
      Played := '';
      try
        RunScript(L.Text, IfThen(L[0][1] = 'O', 'lauf2.ths', 'lauf.ths'));
      except
        on E: Exception do
          Played := E.Message;
      end;
      Played := Played + State;
      if Direct <> Played then
      begin
        Inc(Bad);
        if Bad = 1 then
          FirstBad := Format('%d:%s'#13#10'%s'#13#10'%s'#13#10'%s',
            [Seed, Names, Direct, Played, L.Text]);
      end;
    end;
    Check(Format('Aufnahme: Tasten und Befehle, %d Folgen', [Last - First + 1]),
      Bad = 0, Format('%d anders, %s', [Bad, FirstBad]));
    M.ActiveEditor.Modified := False;
    M.CloseAllChildren;
  finally
    L.Free;
  end;
end;

{ auto hidden at the edge a window counts as visible: a command that shows it
  has to slide it out }
procedure CheckShownWindows;

  procedure Slides(const ACommand: string; AClass: TFormClass);
  var
    F: TForm;
    i: Integer;
    B: Boolean;
  begin
    RunScript('!CMD.' + ACommand);
    F := nil;
    for i := 0 to Screen.FormCount - 1 do
      if Screen.Forms[i] is AClass then
        F := Screen.Forms[i];
    if F = nil then
    begin
      Check('Eingeklappt: ' + ACommand, False, 'kein Fenster');
      Exit;
    end;
    ToolDock.DockForm(F, ddEdgeRight, nil);
    ToolDock.AutoHide(F);
    B := ToolDock.IsAutoHidden(F) and (ToolDock.FlyForm = nil);
    RunScript('!CMD.' + ACommand);
    Check('Eingeklappt: ' + ACommand + ' klappt auf', B and (ToolDock.FlyForm = F));
    ToolDock.FloatForm(F, Rect(100, 100, 500, 500));
    F.Visible := False;
  end;

begin
  RunScript('!CMD.FileNew');
  Slides('ToolsStatusWindow 1', TdlgStatusWindow);
  Slides('ToolsCalculator 1', TdlgCalc);
  Slides('EditExtractStrings "ascii", 4', TdlgStrings);
end;

function ToolFormOf(const AClass: string): TForm;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to Screen.FormCount - 1 do
    if Screen.Forms[i].ClassName = AClass then
      Exit(Screen.Forms[i]);
end;

{ a group of tabs between two other windows, auto hidden: it slides out over its
  place, is pinned back there, and an arrangement keeps the place }
procedure CheckAutoHidePlace(M: TfmTinyHexer1Main);
const
  DOCKED = 'B150:[TfmPosList*]|R300:V(250:[TdlgStatusWindow*];450:[TdlgStrings,TfmEditValue*];300:[TfmStructView*])' +
    '#TdlgStatusWindow;TdlgStrings;TfmEditValue;TfmStructView;TfmPosList';
var
  Before, Kept, Hidden: string;
  G: TDockItem;
  Place, R: TRect;

  // of the pane, in the main window
  function PaneRect(P: TControl): TRect;
  begin
    Result := P.BoundsRect;
    if P.Parent <> M then
      OffsetRect(Result, P.Parent.Left, P.Parent.Top);
  end;

  function Text(const A: TRect): string;
  begin
    Result := Format('(%d,%d,%d,%d)', [A.Left, A.Top, A.Right, A.Bottom]);
  end;

begin
  Before := ToolDock.SaveWindows;
  M.OpenFile(ParamStr(0));
  try
    ToolDock.LoadWindows(DOCKED);
    WaitMessages(MaxInt, 200);
    G := ToolDock.ItemOf(ToolFormOf('TfmEditValue'));
    Place := PaneRect(G.Leaf.Pane);
    Kept := ToolDock.SaveWindows;
    ToolDock.AutoHide(G.Form);
    WaitMessages(MaxInt, 200);
    ToolDock.ShowFly(G.Form, True);
    WaitMessages(MaxInt, 200);
    R := PaneRect(G.AutoPane);
    Check('Eingeklappt: klappt über seinem Platz aus', (Abs(R.Top - Place.Top) <= 1) and
      (Abs(R.Bottom - Place.Bottom) <= 1) and (R.Width = Place.Width), Text(Place) + ' ' + Text(R));
    ToolDock.HideFly;
    Hidden := ToolDock.SaveWindows;
    ToolDock.PinBack(G.Form);
    WaitMessages(MaxInt, 200);
    R := PaneRect(G.Leaf.Pane);
    Check('Eingeklappt: angeheftet am alten Platz', EqualRect(R, Place) and (ToolDock.SaveWindows = Kept),
      Text(Place) + ' ' + Text(R) + ToolDock.SaveWindows);
    ToolDock.LoadWindows(Hidden);
    WaitMessages(MaxInt, 200);
    Check('Eingeklappt: Anordnung geladen', ToolDock.IsAutoHidden(G.Form) and (ToolDock.SaveWindows = Hidden),
      ToolDock.SaveWindows);
    ToolDock.PinBack(G.Form);
    WaitMessages(MaxInt, 200);
    R := PaneRect(G.Leaf.Pane);
    Check('Eingeklappt: nach dem Laden angeheftet', (Abs(R.Top - Place.Top) <= 1) and (Abs(R.Bottom - Place.Bottom) <= 1) and
      (Abs(R.Left - Place.Left) <= 1), Text(Place) + ' ' + Text(R));
  finally
    ToolDock.LoadWindows(Before);
    M.CloseAllChildren;
  end;
end;

{ whatever is done with a docked tool window, its controls are laid out for the
  size it has: laying out once more changes nothing }
procedure CheckToolArrange(M: TfmTinyHexer1Main);
const
  CLASSES: array[0..5] of string = ('TdlgStrings', 'TfmFileMap', 'TfmEditValue', 'TfmPosList', 'TdlgStatusWindow',
    'TfmStructView');
var
  Before, Bad: string;
  F: array[0..5] of TForm;
  Places: array[0..5] of TRect;
  i: Integer;

  function BoundsText(C: TWinControl): string;
  var
    j: Integer;
  begin
    Result := '';
    for j := 0 to C.ControlCount - 1 do
      if C.Controls[j].Visible then
      begin
        with C.Controls[j].BoundsRect do
          Result := Result + Format('%s(%d,%d,%d,%d) ', [C.Controls[j].Name, Left, Top, Right, Bottom]);
        if C.Controls[j] is TWinControl then
          Result := Result + BoundsText(TWinControl(C.Controls[j]));
      end;
  end;

  procedure LayOut(C: TWinControl);
  var
    j: Integer;
  begin
    if Assigned(C.OnResize) then
      C.OnResize(C);
    for j := 0 to C.ControlCount - 1 do
      if C.Controls[j] is TWinControl then
        LayOut(TWinControl(C.Controls[j]));
  end;

  procedure Look(const AStep: string);
  var
    n: Integer;
    S, T: string;
    D: TdlgStrings;
  begin
    WaitMessages(MaxInt, 150);
    for n := 0 to High(F) do
      if ToolDock.IsShown(F[n]) then
      begin
        S := BoundsText(F[n]);
        LayOut(F[n]);
        T := BoundsText(F[n]);
        if (S <> T) and (Bad = '') then
          Bad := AStep + ', ' + F[n].ClassName + ': ' + S + ' / ' + T;
        if F[n] is TdlgStrings then
        begin
          D := TdlgStrings(F[n]);
          if (Bad = '') and ((D.lvFound.Top < D.edFilter.Top + D.edFilter.Height) or
            ((D.lvFound.Height > 80) and (D.lvFound.Top + D.lvFound.Height > D.ClientHeight))) then
            Bad := Format('%s: Liste %d, Filter bis %d, Höhe %d', [AStep, D.lvFound.Top,
              D.edFilter.Top + D.edFilter.Height, D.ClientHeight]);
        end;
      end;
  end;

  procedure Steps(AIndex: Integer);
  var
    A, Other: TForm;
    P: TTHDockPane;
    What: string;
  begin
    A := F[AIndex];
    Other := F[(AIndex + 1) mod Length(F)];
    What := CLASSES[AIndex] + ' ';
    ToolDock.LoadWindows('#' + CLASSES[AIndex] + ':100,100,700,540;' + Other.ClassName + ':150,150,600,500');
    Look(What + 'schwebt');
    ToolDock.DockForm(A, ddEdgeRight, nil);
    Look(What + 'angedockt');
    ToolDock.DockForm(Other, ddTab, ToolDock.ItemOf(A).Leaf);
    Look(What + 'hinter einem Reiter');
    ToolDock.ShowForm(A);
    Look(What + 'vorn');
    // sized while another tab is in front
    ToolDock.ShowForm(Other);
    P := ToolDock.ItemOf(A).Leaf.Pane;
    TTHDockZone(P.Parent).Size := 420;
    WaitMessages(MaxInt, 50);
    ToolDock.ShowForm(A);
    Look(What + 'nach Größe des Bereichs');
    ToolDock.AutoHide(A);
    Look(What + 'eingeklappt');
    TTHDockZone(P.Parent).Size := 300;
    ToolDock.ShowFly(A, True);
    Look(What + 'ausgeklappt');
    ToolDock.HideFly;
    ToolDock.PinBack(A);
    Look(What + 'angeheftet');
    ToolDock.AutoHideGroup(A);
    ToolDock.ShowFly(A, True);
    Look(What + 'Gruppe ausgeklappt');
    ToolDock.PinGroup(A);
    Look(What + 'Gruppe angeheftet');
    ToolDock.DockForm(A, ddEdgeBottom, nil);
    Look(What + 'unten');
    ToolDock.FloatForm(A, Rect(120, 120, 760, 560));
    Look(What + 'schwebt wieder');
    ToolDock.DockForm(A, ddTop, ToolDock.ItemOf(Other).Leaf);
    Look(What + 'über dem anderen');
    A.Visible := False;
    WaitMessages(MaxInt, 50);
    A.Visible := True;
    Look(What + 'zu und auf');
  end;

begin
  Before := ToolDock.SaveWindows;
  M.OpenFile(ParamStr(0));
  try
    Bad := '';
    // creates them
    ToolDock.LoadWindows('B200:[TdlgStrings*,TfmFileMap,TfmEditValue,TfmPosList,TdlgStatusWindow,TfmStructView]#' +
      'TdlgStrings;TfmFileMap;TfmEditValue;TfmPosList;TdlgStatusWindow;TfmStructView');
    for i := 0 to High(F) do
    begin
      F[i] := ToolFormOf(CLASSES[i]);
      Check('Anordnung: ' + CLASSES[i] + ' da', F[i] <> nil);
      if F[i] = nil then
        Exit;
      Places[i] := ToolDock.ItemOf(F[i]).FloatRect;
    end;
    for i := 0 to High(F) do
    begin
      Bad := '';
      Steps(i);
      Check('Anordnung: ' + CLASSES[i], Bad = '', Bad);
    end;
    for i := 0 to High(F) do
      ToolDock.FloatForm(F[i], Places[i]);
  finally
    ToolDock.LoadWindows(Before);
    M.CloseAllChildren;
  end;
end;

{ run a script; result = last message or text of an exception }
{ the file map: a click, dragging, the wheel, the commands }
type
  TWindowOf = record
    Pid: DWORD;
    Wnd: HWND;
  end;

function FindWindowOf(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  pid: DWORD;
begin
  GetWindowThreadProcessId(Wnd, @pid);
  Result := (pid <> TWindowOf(Pointer(Param)^).Pid) or (GetProp(Wnd, STR_GUID_MAINWND) = 0);
  if not Result then
    TWindowOf(Pointer(Param)^).Wnd := Wnd;
end;

{ a real second instance and the script Workspaces: what is open there is found
  here, and only the first instance opens the last workspace on its own }
procedure CheckWorkspaceInstances(M: TfmTinyHexer1Main; const Dir: string);
const
  SECTION = 'Scripts\Workspaces\_';
  TIMES: array[0..2] of Integer = (2000, 5000, 12000);
  KEPT: array[0..4] of string = ('set.ToolsFileMap.Order=1', 'set.ToolsFileMap.Type=u16',
    'set.ToolsStatusWindow.items\0\Id=u32', 'set.EditFindEditor.Pattern=a.b=c', 'filemap=64,1');
var
  P: TProcess;
  F: TSettingsFile;
  Folder, Events, Saved, Line: string;
  T: QWord;

  function Found(const Name: string): Boolean;
  begin
    RunScript('msgbox dec(instance_find("' + Name + '"))');
    Result := M.LastMessage = '1';
  end;

  procedure Start(const Args: array of string);
  var
    s: string;
  begin
    P.Parameters.Clear;
    P.Parameters.Add('/U3');
    P.Parameters.Add('/NEWINST');
    for s in Args do
      P.Parameters.Add(s);
    P.Execute;
  end;

  procedure Close;
  var
    Other: TWindowOf;
  begin
    Other.Pid := P.ProcessID;
    T := GetTickCount64;
    while P.Running and (GetTickCount64 - T < 20000) do
    begin
      // it does not close while it still starts
      Other.Wnd := 0;
      EnumWindows(@FindWindowOf, LPARAM(@Other));
      if Other.Wnd <> 0 then
        PostMessage(Other.Wnd, WM_CLOSE, 0, 0);
      Application.ProcessMessages;
      Sleep(200);
    end;
    if P.Running then
      P.Terminate(1);
  end;

  procedure SetValues(const Files: string; AutoOpen: Integer; AutoSave: Integer = 0);
  begin
    F := TSettingsFile.Create(Dir + 'settings.json');
    try
      F.Load;
      F.SetValue('ScriptEvents', 'Files', TJSONString.Create(Files));
      F.SetValue(SECTION, 'last', TJSONString.Create('Alpha'));
      F.SetValue(SECTION, 'autoopen', TJSONIntegerNumber.Create(AutoOpen));
      F.SetValue(SECTION, 'autosave', TJSONIntegerNumber.Create(AutoSave));
      F.Save;
    finally
      F.Free;
    end;
  end;

  function Value(const Name: string): string;
  begin
    Result := '';
    F := TSettingsFile.Create(Dir + 'settings.json');
    try
      F.Load;
      if F.GetValue(SECTION, Name) <> nil then
        Result := F.GetValue(SECTION, Name).AsString;
    finally
      F.Free;
    end;
  end;

  // closed too early the start script does not run: then once more, with more time
  procedure RunStartScript;
  var
    Wait: Integer;
  begin
    for Wait in TIMES do
      if Value('events') = Events then
      begin
        Start([]);
        Sleep(Wait);
        Close;
      end;
  end;

begin
  Folder := ExcludeTrailingPathDelimiter(Dir) + ' workspaces\';
  ForceDirectories(Folder);
  WriteBytes(Folder + 'Alpha.ini', '[workspace]'#13#10'set.ToolsFileMap.Order=1'#13#10'set.ToolsFileMap.Type=u16'#13#10 +
    'set.ToolsGone.X=1'#13#10'set.ToolsStatusWindow.items\Count=1'#13#10'set.ToolsStatusWindow.items\0\Id=u32'#13#10 +
    'set.EditFindEditor.Pattern=a.b=c'#13#10'[file]'#13#10'kind=file'#13#10'name=' + Dir + 'zuerst.bin'#13#10 +
    'filemap=64,1'#13#10);
  FlushSettings;
  P := TProcess.Create(nil);
  try
    P.Executable := ExpandFileName(ExeDir + BIN_DIR + 'tinyhexer.exe');
    Check('Workspaces: Alpha ist nirgends offen', not Found('Alpha'));
    SetValues('Workspaces.ths', 0, 1);
    Start(['/sp', 'open 416C706861', '/s', ExtractFilePath(P.Executable) + 'scripts\Workspaces.ths']);
    T := GetTickCount64;
    while (not Found('Alpha')) and (GetTickCount64 - T < 20000) do
    begin
      Application.ProcessMessages;
      Sleep(100);
    end;
    Check('Workspaces: in neuer Instanz geöffnet und von hier gefunden', Found('Alpha'));
    Check('Workspaces: Groß und klein ist gleich, nur ein Teil oder nichts zählt nicht',
      Found('aLPHA') and (not Found('Alph')) and (not Found('')));
    Close;
    Check('Workspaces: nach dem Ende nicht mehr gefunden', not Found('Alpha'));
    Check('Workspaces: war bis zuletzt offen', Value('last') = 'Alpha', Value('last'));
    // opened and saved again at the end
    Saved := #10 + ReadBytes(Folder + 'Alpha.ini');
    for Line in KEPT do
      Check('Workspaces: behält ' + Line, Pos(#10 + Line + #13, Saved) > 0, Saved);
    Events := Value('events');
    SetValues('Workspaces.ths', 1);
    // this one has it open as long as the other one runs
    RunScript('instance_name = "Alpha"');
    RunStartScript;
    RunScript('instance_name = ""');
    Check('Workspaces: noch hier offen, bleibt er der letzte', (Value('events') <> Events) and (Value('last') = 'Alpha'), Value('last'));
    Events := Value('events');
    RunStartScript;
    Check('Workspaces: Startskript der zweiten lief', (Value('events') <> '') and (Value('events') <> Events), Value('events'));
    Check('Workspaces: öffnet den letzten dort nicht', Value('run') <> Value('events'), Value('run'));
    Check('Workspaces: war zuletzt keiner offen, öffnet der nächste Start keinen', Value('last') = '', Value('last'));
    SetValues('', 0);
  finally
    P.Free;
    DeleteFile(Folder + 'Alpha.ini');
    RemoveDir(Folder);
  end;
end;

{ the shipped tool window with the workspaces: a click, Ctrl+click, the keys, and
  it is up to date after a dialog }
procedure CheckWorkspaceList(M: TfmTinyHexer1Main; const Dir: string);
const
  FILES: array[0..3] of string = ('Workspaces.ths', 'Workspace list.ths', 'inc\def.ths', 'inc\gui.ths');
  NAMES: array[0..2] of string = ('Alpha', 'Beta', 'Old');
var
  Folder, Name: string;
  Switched: TScriptFiles;
  L: TScriptListBox;
  I: Integer;

  function List: TScriptListBox;
  var
    A, B: Integer;
    W: TScriptWindow;
  begin
    Result := nil;
    for A := 0 to Screen.CustomFormCount - 1 do
      if Screen.CustomForms[A] is TScriptWindow then
      begin
        W := TScriptWindow(Screen.CustomForms[A]);
        if W.Visible and (W.Body <> nil) then
          for B := 0 to W.Body.ControlCount - 1 do
            if W.Body.Controls[B] is TScriptListBox then
              Exit(TScriptListBox(W.Body.Controls[B]));
      end;
  end;

  function State: string;
  begin
    L := List;
    if L = nil then
      Exit('no window');
    Result := StringReplace(Trim(L.Items.Text), LineEnding, ', ', [rfReplaceAll]) + ' ' + IntToStr(L.ItemIndex);
  end;

  procedure Click(Index: Integer; Ctrl: Boolean = False);
  var
    Before, Keys: TKeyboardState;
  begin
    L := List;
    GetKeyboardState(Before);
    Keys := Before;
    Keys[VK_CONTROL] := Ord(Ctrl) * $80;
    SetKeyboardState(Keys);
    L.ItemIndex := Index;
    L.Click;
    SetKeyboardState(Before);
    WaitMessages(MaxInt, 400);
  end;

  procedure Press(Key: Word);
  begin
    SendMessage(List.Handle, WM_KEYDOWN, Key, 1);
    WaitMessages(MaxInt, 400);
  end;

begin
  Folder := ExcludeTrailingPathDelimiter(Dir) + ' workspaces\';
  ForceDirectories(Folder);
  ForceDirectories(ScriptsFolder + 'inc');
  for Name in FILES do
    WriteBytes(ScriptsFolder + Name, ReadBytes(ExeDir + BIN_DIR + 'scripts\' + Name));
  for Name in NAMES do
    WriteBytes(Folder + Name + '.ini', '[workspace]'#13#10 + Copy('tools.#'#13#10, 1, Ord(Name = 'Old') * 9) +
      '[file]'#13#10'kind=file'#13#10'name=' + Dir + 'zuerst.bin'#13#10);
  try
    Switched.Names := 'Workspace list.ths';
    ScriptEvents.Files := Switched;
    WaitMessages(MaxInt, 500);
    Check('Workspace-Liste: gefüllt', State = 'Alpha, Beta, Old -1', State);
    if List = nil then
      Exit;
    M.MessageCount := 0;
    Click(0);
    Check('Workspace-Liste: Klick öffnet hier', (State = 'Alpha: open here, Beta, Old 0') and
      (Pos('Alpha - ', M.Caption) = 1) and (M.MessageCount = 0), State + ' ' + M.LastMessage);
    Press(VK_DOWN);
    Check('Workspace-Liste: Pfeil wandert nur', (State = 'Alpha: open here, Beta, Old 1'), State);
    Press(VK_RETURN);
    Check('Workspace-Liste: Enter öffnet', (State = 'Alpha, Beta: open here, Old 1') and
      (Pos('Beta - ', M.Caption) = 1), State);
    // its arrangement has no windows
    Click(2);
    Check('Workspace-Liste: bleibt offen', (State = 'Alpha, Beta, Old: open here 2') and
      (Pos('Old - ', M.Caption) = 1), State);
    L := List;
    L.ItemIndex := -1;
    DeleteFile(Folder + 'Beta.ini');
    MsgDlg(mdInfo, 'x', 0);
    WaitMessages(MaxInt, 500);
    Check('Workspace-Liste: nach einem Dialog aktuell', State = 'Alpha, Old: open here 1', State);
    for I := 0 to L.Parent.ControlCount - 1 do
      if (L.Parent.Controls[I] is TScriptButton) and (TScriptButton(L.Parent.Controls[I]).Caption = 'Close workspace') then
      begin
        TScriptButton(L.Parent.Controls[I]).Click;
        Break;
      end;
    WaitMessages(MaxInt, 400);
    Check('Workspace-Liste: Schließen', (State = 'Alpha, Old -1') and (M.EditorChildCount = 0) and
      (Pos('Old', M.Caption) = 0), State);
    // SHIFT in a click
    WriteBytes(ScriptsFolder + 'Workspace list.ths', 'option window, "Strg"'#13#10 +
      'if PARAMS(0) == "window"'#13#10'GUICREATE("LISTBOX", "window.l", "ITEMS", "a", "ONCLICK", "c")'#13#10'endif'#13#10 +
      'end'#13#10'@@c'#13#10'msgbox dec(GUIGETPROP("window.l", "SHIFT") and 4)'#13#10'return'#13#10);
    FileSetDate(ScriptsFolder + 'Workspace list.ths', DateTimeToFileDate(Now + 1));
    Switched.Names := '';
    ScriptEvents.Files := Switched;
    Switched.Names := 'Workspace list.ths';
    ScriptEvents.Files := Switched;
    WaitMessages(MaxInt, 500);
    Click(0);
    Check('Skriptfenster: SHIFT beim Klick', M.LastMessage = '0', M.LastMessage);
    Click(0, True);
    Check('Skriptfenster: SHIFT beim Strg+Klick', M.LastMessage = '4', M.LastMessage);
  finally
    Switched.Names := '';
    ScriptEvents.Files := Switched;
    M.CloseAllChildren;
    for Name in FILES do
      DeleteFile(ScriptsFolder + Name);
    RemoveDir(ScriptsFolder + 'inc');
    for Name in NAMES do
      DeleteFile(Folder + Name + '.ini');
    RemoveDir(Folder);
  end;
end;

{ two real instances and the bridge thmcp.exe: each has its own port, and the ai
  chooses one of them }
procedure CheckBridge(M: TfmTinyHexer1Main; const Dir: string);
var
  P: array[1..2] of TProcess;
  S: array[1..2] of TMcpInstance;
  B: TProcess;
  T: QWord;
  A: string;
  Port, i: Integer;

  procedure Pause;
  begin
    Application.ProcessMessages;
    Sleep(20);
  end;

  // the text of the answer
  function Call(const Tool: string; const Args: string = '{}'): string;
  var
    Q: string;
    C: Char;
  begin
    Q := Format('{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"%s","arguments":%s}}'#10,
      [Tool, Args]);
    B.Input.WriteBuffer(Q[1], Length(Q));
    Result := '';
    T := GetTickCount64;
    while (Pos(#10, Result) = 0) and (GetTickCount64 - T < 20000) do
      if B.Output.NumBytesAvailable > 0 then
      begin
        B.Output.ReadBuffer(C, 1);
        Result := Result + C;
      end
      else
        Pause;
    Result := StringReplace(Result, '\"', '"', [rfReplaceAll]);
  end;

  function Failed(const Answer: string): Boolean;
  begin
    Result := Pos('"isError" : true', Answer) > 0;
  end;

begin
  Port := 20000 + GetCurrentProcessId mod 20000;
  SaveConfigInt(M, 'McpEnabled', 1);
  SaveConfigInt(M, 'McpPort', Port);
  SaveConfigString(M, 'McpToken', 'two');
  FlushSettings;
  B := TProcess.Create(nil);
  for i := 1 to 2 do
    P[i] := TProcess.Create(nil);
  try
    for i := 1 to 2 do
    begin
      WriteBytes(Dir + Format('bruecke%d.bin', [i]), 'x');
      P[i].Executable := ExpandFileName(ExeDir + BIN_DIR + 'tinyhexer.exe');
      P[i].Parameters.Add('/U3');
      P[i].Parameters.Add('/NEWINST');
      P[i].Parameters.Add(Dir + Format('bruecke%d.bin', [i]));
      P[i].Execute;
      T := GetTickCount64;
      while not FileExists(Dir + McpStatusFile(P[i].ProcessID)) and (GetTickCount64 - T < 20000) do
        Pause;
      S[i] := Default(TMcpInstance);
      if FileExists(Dir + McpStatusFile(P[i].ProcessID)) then
        McpParseStatus(ReadBytes(Dir + McpStatusFile(P[i].ProcessID)), S[i]);
    end;
    Check('Brücke: die erste hat den eingestellten Port, die zweite einen freien',
      (S[1].Port = Port) and (S[2].Port <> 0) and (S[2].Port <> Port), Format('%d, %d', [S[1].Port, S[2].Port]));
    Check('Brücke: jede hat ihre Nummer', (S[1].Number > 0) and (S[2].Number > S[1].Number));
    B.Executable := ExpandFileName(ExeDir + BIN_DIR + 'thmcp.exe');
    B.Parameters.Add('--settings');
    B.Parameters.Add(Dir);
    B.Options := [poUsePipes, poNoConsole];
    B.Execute;
    A := Call('list_instances');
    Check('Brücke: Liste mit den Dateien beider', (Pos('bruecke1.bin', A) > 0) and (Pos('bruecke2.bin', A) > 0) and
      not Failed(A) and (Pos('two', A) = 0), A);
    A := Call('list_editors');
    Check('Brücke: ohne Wahl ein Fehler mit der Liste', Failed(A) and (Pos('several', A) > 0) and
      (Pos('bruecke2.bin', A) > 0), A);
    A := Call('use_instance', '{"number":999}');
    Check('Brücke: falsche Nummer', Failed(A), A);
    A := Call('use_instance', '{"number":1e300}');
    Check('Brücke: viel zu große Nummer', Failed(A) and B.Running, A);
    A := Call('use_instance', Format('{"number":%d}', [S[2].Number]));
    Check('Brücke: gewählt', not Failed(A), A);
    A := Call('list_editors');
    Check('Brücke: nur die Dateien der gewählten', (Pos('bruecke2.bin', A) > 0) and (Pos('bruecke1.bin', A) = 0), A);
    A := Call('run_script', '{"script":"instance_name = \"Beta\""}');
    Check('Brücke: Name gesetzt', not Failed(A), A);
    A := Call('list_instances');
    Check('Brücke: der Name steht in der Liste', Pos('"Beta"', A) > 0, A);
    A := Call('run_script', '{"script":"!CMD.ToolsCommandPalette"}');
    Check('Brücke: die Befehlspalette gilt als abgebrochen', Pos('Command palette', A) > 0, A);
    P[2].Terminate(1);
    P[2].WaitOnExit;
    A := Call('list_editors');
    Check('Brücke: die gewählte ist weg, keine andere von selbst', Failed(A) and (Pos('has ended', A) > 0) and
      (Pos('bruecke1.bin', A) > 0), A);
    Call('use_instance', Format('{"number":%d}', [S[1].Number]));
    A := Call('list_editors');
    Check('Brücke: die andere gewählt', Pos('bruecke1.bin', A) > 0, A);
  finally
    if B.Running then
      B.Terminate(0);
    B.Free;
    for i := 1 to 2 do
    begin
      if P[i].Running then
        P[i].Terminate(0);
      P[i].Free;
      SysUtils.DeleteFile(Dir + McpStatusFile(S[i].Pid));
    end;
    SaveConfigInt(M, 'McpEnabled', 0);
    FlushSettings;
  end;
end;

{ a second, real instance with the same settings: each saves only its own
  changes, and what OK in the settings dialog changes for the ai counts there at once }
procedure CheckTwoInstances(M: TfmTinyHexer1Main; const Dir: string);
var
  P: TProcess;
  F: TSettingsFile;
  A: TSettingsAnswer;
  Other: TWindowOf;
  Place, Placed: string;
  Status: TMcpInstance;
  T: QWord;
  Free: Integer;

  // in the list of the settings file
  function Recent: string;
  var
    i: Integer;
  begin
    Result := '';
    F := TSettingsFile.Create(Dir + 'settings.json');
    try
      F.Load;
      for i := 0 to MAX_RECENT - 1 do
        if F.GetValue('Recent files', 'Item' + IntToStr(i)) <> nil then
          Result := Result + ExtractFileName(F.GetValue('Recent files', 'Item' + IntToStr(i)).AsString) + ' ';
    finally
      F.Free;
    end;
  end;

  // the number the next instance would get
  function NextNumber: Integer;
  var
    H: THandle;
  begin
    Result := TakeInstanceNumber(STR_INSTANCE_MUTEX, H);
    CloseHandle(H);
  end;

  function Wait(There: Boolean): Boolean;
  var
    Name: string;
  begin
    Name := Dir + McpStatusFile(P.ProcessID);
    T := GetTickCount64;
    while (FileExists(Name) <> There) and (GetTickCount64 - T < 20000) do
    begin
      Application.ProcessMessages;
      Sleep(20);
    end;
    Result := FileExists(Name) = There;
  end;

  // of the file, not of this instance
  function Value(const Name: string; const Section: string = 'fmTinyHexer1Main'): string;
  begin
    Result := '';
    F := TSettingsFile.Create(Dir + 'settings.json');
    try
      F.Load;
      if F.GetValue(Section, Name) <> nil then
        Result := F.GetValue(Section, Name).AsJSON;
    finally
      F.Free;
    end;
  end;

begin
  Free := NextNumber;
  Check('Instanz: eigene Nummer', (INSTANCE_NUMBER > 0) and (Free <> INSTANCE_NUMBER) and
    (SubstituteEnvVars('%INSTANCE%') = IntToStr(INSTANCE_NUMBER)), Format('%d, frei %d', [INSTANCE_NUMBER, Free]));
  RunScript('instance_name = "Zwei"'#13#10'msgbox instance_name');
  Check('Instanz: Name im Titel', (M.LastMessage = 'Zwei') and (Pos('Zwei - ' + STR_CAPTION, M.Caption) = 1), M.Caption);
  RunScript('instance_name = ""');
  Check('Instanz: ohne Namen', Pos(STR_CAPTION, M.Caption) = 1, M.Caption);
  SaveConfigInt(M, 'McpEnabled', 1);
  SaveConfigInt(M, 'McpPort', 20000 + GetCurrentProcessId mod 20000);
  SaveConfigString(M, 'McpToken', 'two');
  FlushSettings;
  P := TProcess.Create(nil);
  A := TSettingsAnswer.Create;
  try
    P.Executable := ExpandFileName(ExeDir + BIN_DIR + 'tinyhexer.exe');
    P.Parameters.Add('/U3');
    P.Parameters.Add('/NEWINST');
    WriteBytes(Dir + 'zuerst.bin', '1');
    WriteBytes(Dir + 'danach.bin', '2');
    P.Parameters.Add(Dir + 'zuerst.bin');
    WriteBytes(Dir + McpStatusFile(4), '{"port":1,"token":"x","pid":4}');
    P.Execute;
    Check('Zwei Instanzen: die zweite startet mit KI-Server', Wait(True) and
      McpParseStatus(ReadBytes(Dir + McpStatusFile(P.ProcessID)), Status) and (Status.Pid = Cardinal(P.ProcessID)));
    Check('Zwei Instanzen: Rest einer abgestürzten weg', not FileExists(Dir + McpStatusFile(4)));
    Check('Zwei Instanzen: die zweite hat die kleinste freie Nummer', NextNumber > Free, IntToStr(NextNumber));
    Other.Pid := P.ProcessID;
    Other.Wnd := 0;
    EnumWindows(@FindWindowOf, LPARAM(@Other));
    // OK in the dialog of this one
    SetDialogAnswer('TdlgSettings', A.AiToolsOff);
    RunScript('!CMD.ToolsSettings "aitools"');
    Check('Zwei Instanzen: OK speichert sofort', Value('McpEnabled') = '0', Value('McpEnabled'));
    Check('Zwei Instanzen: KI-Server der zweiten aus', (Other.Wnd <> 0) and Wait(False));
    Placed := Value('Placement');
    ShowWindow(Other.Wnd, SW_SHOWNORMAL);
    SetWindowPos(Other.Wnd, 0, 137, 91, 803, 507, SWP_NOZORDER or SWP_NOACTIVATE);
    SaveConfigInt(M, 'TestOfTheFirst', 1);
    FlushSettings;
    PostMessage(Other.Wnd, WM_CLOSE, 0, 0);
    T := GetTickCount64;
    while P.Running and (GetTickCount64 - T < 20000) do
    begin
      Application.ProcessMessages;
      Sleep(20);
    end;
    Check('Zwei Instanzen: die zweite endet', not P.Running);
    Check('Zwei Instanzen: /NEWINST bleibt keine Einstellung', Value('DEF_FORCENEWINST', '_') <> '1',
      Value('DEF_FORCENEWINST', '_'));
    // windows may close the handles of an ended process a moment later
    T := GetTickCount64;
    while (NextNumber <> Free) and (GetTickCount64 - T < 2000) do
      Sleep(5);
    Check('Zwei Instanzen: ihre Nummer ist wieder frei', NextNumber = Free, Format('%d nach %d ms', [NextNumber, GetTickCount64 - T]));
    if P.Running then
      P.Terminate(1);
    Place := Value('Placement');
    Check('Zwei Instanzen: ihre Fensterlage gespeichert', (Place <> '') and (Place <> Placed));
    Check('Zwei Instanzen: Werte der ersten bleiben', (Value('TestOfTheFirst') = '1') and (Value('McpEnabled') = '0'));
    SaveConfigInt(M, 'TestOfTheFirst', 2);
    FlushSettings;
    M.OpenFile(Dir + 'danach.bin');
    RecentFiles.SaveSettings;
    FlushSettings;
    M.CloseAllChildren;
    Check('Zwei Instanzen: zuletzt geöffnet aus beiden', Pos('danach.bin zuerst.bin ', Recent) = 1, Recent);
    Check('Zwei Instanzen: und die der zweiten', (Value('TestOfTheFirst') = '2') and (Value('Placement') = Place));
    // the other way round: another one forbids something
    F := TSettingsFile.Create(Dir + 'settings.json');
    try
      F.Load;
      F.SetValue(M.Name, 'PermitOwnScripts', TJSONString.Create('dlls=deny'));
      F.Save;
    finally
      F.Free;
    end;
    SendMessage(M.Handle, UM_SETTINGSCHANGED, 0, 0);
    Check('Zwei Instanzen: Verbot gilt sofort', RowAnswer(akOwnScript, pwDlls) = paDeny);
    SaveConfigString(M, 'PermitOwnScripts', '');
    M.LoadPermits;
    Check('Zwei Instanzen: wieder frei', RowAnswer(akOwnScript, pwDlls) <> paDeny);
  finally
    A.Free;
    P.Free;
  end;
end;

{ what is set in the tool windows: read and set by a script, also of a closed one }
// the example for a tool of the ai that comes with the program
procedure CheckCountByteTool(M: TfmTinyHexer1Main; const Dir: string);
const
  NAME = 'Count Byte.ths';
var
  Tools: TTHMcpTools;
  Child: TfmChild;
  Old: string;

  procedure Ask(const What, AArgs, Expected: string; AFails: Boolean = False);
  var
    Args: TJSONObject;
    Failed: Boolean;
    S: string;
  begin
    Args := GetJSON(AArgs) as TJSONObject;
    try
      S := Tools.CallTool('user_count_byte', Args, Failed);
      Check('Count Byte: ' + What, (Failed = AFails) and (Pos(Expected, S) > 0), S);
    finally
      Args.Free;
    end;
  end;

begin
  Old := ToolsOn.Names;
  WriteBytes(ScriptsFolder + NAME, ReadBytes(ExtractFilePath(ParamStr(0)) + '..\..\runtime\scripts\' + NAME));
  Tools := TTHMcpTools.Create;
  try
    ToolsOn.Names := NAME;
    WriteBytes(Dir + 'zaehlen.bin', 'AABBBA'#0#255);
    WriteBytes(Dir + 'leer.bin', '');
    M.OpenFile(Dir + 'zaehlen.bin');
    fmTinyHexer1Main := M;
    Child := CurrentHChild;
    Ask('ganze Datei', '{"value":65}', 'Byte 65: 3 of 8 bytes');
    Ask('einstellig', '{"value":0}', 'Byte 0: 1 of 8 bytes');
    Ask('größtes Byte', '{"value":255,"selection":false}', 'Byte 255: 1 of 8 bytes');
    Ask('kommt nicht vor', '{"value":67}', 'Byte 67: 0 of 8 bytes');
    Child.Editor.SelStart := 1;
    Child.Editor.SelCount := 3;
    Ask('Auswahl', '{"value":66,"selection":true}', 'Byte 66: 2 of 3 bytes');
    Child.Editor.SelStart := 1;
    Ask('keine Auswahl', '{"value":66,"selection":true}', 'Byte 66: 0 of 0 bytes');
    Ask('zu groß', '{"value":256}', 'has to be 0 to 255', True);
    Ask('negativ', '{"value":-1}', 'has to be 0 to 255', True);
    M.OpenFile(Dir + 'leer.bin');
    Ask('leere Datei', '{"value":0}', 'Byte 0: 0 of 0 bytes');
  finally
    Tools.Free;
    ToolsOn.Names := Old;
    DeleteFile(ScriptsFolder + NAME);
    M.CloseAllChildren;
  end;
end;

procedure CheckWindowSettings(M: TfmTinyHexer1Main; const Dir: string);
const
  WINDOWS: array[0..6] of record
    Name, A, B: string;
  end = (
    (Name: 'ToolsStructureViewer'; A: 'StartAtZero=1|MatchingTypes=0|'; B: 'StartAtZero=0|MatchingTypes=0|'),
    (Name: 'ToolsCalculator'; A: 'Radix=1|Type=u16|'; B: 'Radix=0|Type=s64|'),
    (Name: 'ToolsValueEditor'; A: 'Type=u32|BE=1|Base=1|'; B: 'Type=u8|BE=0|Base=2|'),
    (Name: 'ToolsFileMap'; A: 'Order=1|Colors=2|BE=1|Type=u16|'; B: 'Order=0|Colors=0|BE=0|Type=u8|'),
    (Name: 'EditFindEditor'; A: 'Pattern=a=b*|Regex=1|'; B: 'Pattern=|Regex=0|'),
    (Name: 'EditExtractStrings'; A: 'Charset=dos|MinLength=9|Range=0|Chars=abc|StartChars=x|More=1|';
      B: 'Charset=ansi|MinLength=4|Range=0|Chars=a-z|StartChars=|More=0|'),
    (Name: 'ToolsStatusWindow'; A: 'items\Count=2|items\0\Id=u16|items\0\BigEndian=1|items\0\NumberFormat=0|' +
      'items\1\Id=u8|items\1\BigEndian=0|items\1\NumberFormat=1|';
      B: 'items\Count=1|items\0\Id=u32|items\0\BigEndian=0|items\0\NumberFormat=0|'));
var
  i, k: Integer;
  S, T: string;

  // with a value it is set
  function Settings(const Name: string; const Value: string = ''): string;
  begin
    if Value = '' then
      Result := RunScriptE('msgbox toolwindow("' + Name + '", "settings")')
    else
      Result := RunScriptE('msgbox toolwindow("' + Name + '", "settings", "' +
        StringReplace(StringReplace(Value, '\', '\\', [rfReplaceAll]), '|', '\n', [rfReplaceAll]) + '")');
    Result := StringReplace(Result, ' | ', '|', [rfReplaceAll]);
  end;

  // the order does not count
  function Sorted(const S: string): string;
  var
    L: TStringList;
  begin
    L := TStringList.Create;
    try
      L.Text := StringReplace(S, '|', #13#10, [rfReplaceAll]);
      L.Sort;
      Result := Trim(L.Text);
    finally
      L.Free;
    end;
  end;

begin
  for i := 0 to High(WINDOWS) do
    with WINDOWS[i] do
    begin
      RunScript('!CMD.' + Name + ' 0');
      S := Settings(Name, A);
      Check(Name + ': Einstellungen gesetzt, geschlossen', Sorted(S) = Sorted(A), S);
      RunScript('!CMD.' + Name + ' 1');
      Application.ProcessMessages;
      S := Settings(Name);
      Check(Name + ': danach geöffnet', Sorted(S) = Sorted(A), S);
      T := Settings(Name, B);
      S := Settings(Name);
      Check(Name + ': gesetzt, offen', (Sorted(S) = Sorted(B)) and (Sorted(T) = Sorted(B)), S);
      RunScript('!CMD.' + Name + ' 0');
      S := Settings(Name);
      Check(Name + ': danach geschlossen', Sorted(S) = Sorted(B), S);
      // nothing of a text with a wrong line
      T := Settings(Name, Copy(A, 1, Pos('|', A)) + 'Visible=1');
      S := Settings(Name);
      Check(Name + ': fremder Wert', (Pos('settings', LowerCase(T)) > 0) and (Sorted(S) = Sorted(B)), T);
    end;
  // wrong values as the help tells it, and its sample for a picture
  S := Settings('ToolsFileMap', 'Order=99|Type=nix|');
  Check('ToolsFileMap: falsche Werte, geschlossen', Pos('error', LowerCase(S)) = 0, S);
  RunScript('!CMD.ToolsFileMap 1');
  S := Settings('ToolsFileMap');
  Check('ToolsFileMap: falsche Werte, offen', Sorted(S) = Sorted('Order=1|Colors=0|BE=0|Type=u8|'), S);
  S := RunScriptE('VAR s TEXT'#13#10'VAR f FILE'#13#10'!CMD.FileNew'#13#10'!CMD.ToolsFileMap 1'#13#10 +
    's = TOOLWINDOW(''ToolsFileMap'', ''settings'', "Order=1\r\nColors=2\r\nType=u8")'#13#10 +
    'f = FILEOPEN(''::current'', ''w'')'#13#10'FILESETPROP f, ''FileMap'', ''1200,54'''#13#10'FILECLOSE f'#13#10 +
    'msgbox TOOLWINDOW(''ToolsFileMap'', ''settings'')');
  Check('ToolsFileMap: Beispiel der Hilfe', Sorted(StringReplace(S, ' | ', '|', [rfReplaceAll])) =
    Sorted('Order=1|Colors=2|BE=0|Type=u8|'), S);
  Settings('ToolsFileMap', 'Order=0|Colors=0|BE=0|Type=u8|');
  RunScript('!CMD.ToolsFileMap 0');
  S := RunScriptE('VAR f FILE'#13#10'!CMD.FileNew'#13#10'f = FILEOPEN("::current", "w")'#13#10'FILEWRITE f, BYTE(0xE4)'#13#10 +
    '!CMD.EditConvert "Windows", "UTF-8"'#13#10'msgbox DEC(FILESIZE(f))');
  Check('EditConvert: Namen der Hilfe', S = '2', S);
  RunScript('!CMD.FileClose , "discard"');
  Check('Einstellungen: keine in der Positionsliste', Settings('ToolsPosList') = '', Settings('ToolsPosList'));
  S := RunScriptE('msgbox toolwindow("ToolsCalculator", "state", "docked")');
  Check('Werkzeugfenster: nur die Einstellungen sind setzbar', Pos('state', LowerCase(S)) > 0, S);
  for k := 0 to 1 do
  begin
    S := RunScriptE('var f file'#13#10'!CMD.FileNew'#13#10'f = fileopen("::current", "r")'#13#10 +
      'filesetprop f, "FileMap", "640,16"'#13#10'msgbox filegetprop(f, "FileMap")');
    Check('Dateibild je Datei', S = '640,16', S);
    S := RunScriptE('var f file'#13#10'!CMD.FileNew'#13#10'f = fileopen("::current", "r")'#13#10 +
      'msgbox "x" + filegetprop(f, "FileMap")');
    Check('Dateibild je Datei: neu ist leer', S = 'x', S);
    S := RunScriptE('var f file'#13#10'f = fileopen("::current", "r")'#13#10'filesetprop f, "FileMap", "640"');
    Check('Dateibild je Datei: falscher Wert', Pos('filemap', LowerCase(S)) > 0, S);
    // the same with the window
    RunScript('!CMD.ToolsFileMap ' + IntToStr(1 - k));
  end;
  M.CloseAllChildren;
end;

procedure CheckFileMap(const Dir: string);
var
  F: TForm;
  Map: TfmFileMap;
  V: TFileMapView;

  // until the picture is ready
  procedure Wait;
  var
    T: QWord;
  begin
    T := GetTickCount64;
    repeat
      Application.ProcessMessages;
      Sleep(5);
    until (GetTickCount64 - T > 400) and not Map.tmWork.Enabled;
  end;

  function At(Pos: Int64): TPoint;
  begin
    Result := V.CellPoint(V.Calc.Layout.CellOf(Pos));
  end;

  procedure Mouse(Msg: UINT; Keys: WPARAM; const P: TPoint);
  begin
    SendMessage(V.Handle, Msg, Keys, MakeLParam(P.X, P.Y));
  end;

  function Ready: Boolean;
  begin
    Result := (V.Calc <> nil) and (V.Calc.Ready = V.Calc.Layout.Count);
  end;

  function KindAt(Pos: Int64): TByteKind;
  begin
    Result := V.Calc.Cells[V.Calc.Layout.CellOf(Pos)].Kind;
  end;

var
  Data, S: string;
  P, Q: TPoint;
  A, B: Int64;
  E: TTHHexEditorEx;
  L: TMapLayout;
begin
  M.CloseAllChildren;
  RunScript('!CMD.ToolsFileMap 1');
  Check('Dateibild: Fenster', TfmFileMap.IsMade);
  TfmFileMap.GetWindow(F);
  Map := F as TfmFileMap;
  V := Map.View;
  Wait;
  Check('Dateibild: ohne Datei', (V.Calc = nil) and Map.esEmpty.Visible and not V.Visible);
  S := RunScriptE('!CMD.FileMap.Recalc');
  Check('Dateibild: ohne Datei kein Befehl', Pos('is not available', S) > 0, S);
  Data := StringOfChar(#0, 100000) + StringOfChar('A', 100000) + StringOfChar(#255, 100000) +
    StringOfChar(#$90, 100000);
  WriteBytes(Dir + 'karte.bin', Data);
  M.OpenFile(Dir + 'karte.bin');
  Wait;
  E := M.ActiveEditor;
  Check('Dateibild: von selbst gezeichnet', Ready and V.Visible and (Map.Editor = E));
  if not Ready then
    Exit;
  Check('Dateibild: Arten', (KindAt(50000) = bkZero) and (KindAt(150000) = bkText) and
    (KindAt(250000) = bkFull) and (KindAt(350000) = bkOther));
  // a click goes there, dragging selects
  P := At(150000);
  Mouse(WM_LBUTTONDOWN, MK_LBUTTON, P);
  Mouse(WM_LBUTTONUP, 0, P);
  Check('Dateibild: Klick', (E.SelCount = 0) and
    (E.GetCursorPos = V.Calc.Layout.CellStart(V.Calc.Layout.CellOf(150000))), IntToStr(E.GetCursorPos));
  Q := At(250000);
  Mouse(WM_LBUTTONDOWN, MK_LBUTTON, Q);
  Mouse(WM_MOUSEMOVE, MK_LBUTTON, P);
  Mouse(WM_LBUTTONUP, 0, P);
  A := V.Calc.Layout.CellStart(V.Calc.Layout.CellOf(150000));
  B := V.Calc.Layout.CellStart(V.Calc.Layout.CellOf(250000) + 1) - 1;
  Check('Dateibild: Ziehen', (Min(E.SelStart, E.SelEnd) = A) and (Max(E.SelStart, E.SelEnd) = B),
    Format('%d-%d', [E.SelStart, E.SelEnd]));
  // changed data wait for the command
  E.SelStart := 0;
  M.ActiveEditor.InsertMode := True;
  RunScript('OPTION UNDO, 0'#13#10'var f file'#13#10'f = fileopen("::current", "w")'#13#10 +
    'fileseek f, 150000'#13#10'filewrite f, "\0xFF"*75000'#13#10'fileclose f', 'karte.ths');
  Wait;
  Check('Dateibild: geändert, Hinweis', Map.ibNotice.Visible and (KindAt(190000) = bkText),
    BoolToStr(Map.ibNotice.Visible, True));
  S := RunScriptE('!CMD.FileMap.Recalc');
  Wait;
  Check('Dateibild: neu berechnet', not Map.ibNotice.Visible and (KindAt(190000) = bkFull), S);
  // the wheel, until a cell is one byte
  P := At(150000);
  Mouse(WM_MOUSEWHEEL, WPARAM(120 shl 16), V.ClientToScreen(P));
  L := V.Calc.Layout;
  Check('Dateibild: Mausrad', (L.Length = E.DataSize div 2) and
    (Abs(L.CellOf(150000) - L.CellAt((P.X - (V.ClientWidth - L.Cols * L.Scale) div 2) div L.Scale,
    (P.Y - (V.ClientHeight - L.Rows * L.Scale) div 2) div L.Scale)) <= 2), IntToStr(L.Length));
  while not V.Calc.Layout.IsFinest do
    V.OnZoom(V, V.Calc.Layout.CellOf(150000), True);
  A := V.Calc.Layout.Length;
  V.OnZoom(V, 0, True);
  Check('Dateibild: höchstens ein Byte', A = V.Calc.Layout.Length);
  S := RunScriptE('!CMD.FileMap.ShowAll');
  Check('Dateibild: wieder alles', V.Calc.Layout.Length = E.DataSize, S);
  // saved before it is ready
  DeleteFile(Dir + 'karte.png');
  S := RunScriptE('!CMD.FileMap.Recalc'#13#10'!CMD.FileMap.SavePng ''' + Dir + 'karte.png''');
  Check('Dateibild: PNG', Copy(ReadBytes(Dir + 'karte.png'), 2, 3) = 'PNG', S);
  with TPortableNetworkGraphic.Create do
  try
    LoadFromFile(Dir + 'karte.png');
    Check('Dateibild: PNG, Größe', (Width = V.Calc.Layout.Cols * V.Calc.Layout.Scale) and
      (Height = V.Calc.Layout.Rows * V.Calc.Layout.Scale), Format('%dx%d', [Width, Height]));
    Check('Dateibild: PNG, Farbe', Canvas.Pixels[0, 0] = ColorToRGB(THTheme.MapZero),
      IntToHex(Canvas.Pixels[0, 0], 6));
  finally
    Free;
  end;
  S := RunScriptE('!CMD.FileMap.Copy');
  Check('Dateibild: kopiert', IsClipboardFormatAvailable(CF_DIB), S);
  Map.cbOrder.ItemIndex := 1;
  Map.cbOrder.OnChange(nil);
  Map.cbColors.ItemIndex := 1;
  Map.cbColors.OnChange(nil);
  Wait;
  Check('Dateibild: Zeilen, Entropie', Ready and (V.Calc.Layout.Order = moRows) and
    (V.Colors = mcEntropy) and (V.Calc.Cells[0].Entropy = 0));
  Map.cbColors.ItemIndex := 2;
  Map.cbColors.OnChange(nil);
  Map.cbType.ItemIndex := Map.cbType.Items.IndexOfObject(FindDataType('u16'));
  Map.cbType.OnChange(nil);
  Wait;
  Check('Dateibild: Werte', Ready and Map.pnType.Visible and V.HasRange and (KindAt(50000) = bkZero) and
    (V.Calc.Cells[V.Calc.Layout.CellOf(50000)].Value = 0) and (V.Lo = 0) and (V.Hi = $FFFF),
    Format('%g-%g', [V.Lo, V.Hi]));
  // a cell may be larger than a value
  Check('Dateibild: Wert im Hinweis', (Pos('Value: 0', V.CellText(V.Calc.Layout.CellOf(50000))) > 0) or
    (Pos('Mean: 0', V.CellText(V.Calc.Layout.CellOf(50000))) > 0),
    V.CellText(V.Calc.Layout.CellOf(50000)));
  Map.ckBigEndian.Checked := True;
  Wait;
  Check('Dateibild: Big Endian', Ready and V.Calc.BigEndian);
  Map.ckBigEndian.Checked := False;
  // rows of a fixed length: 200 x 1000 values, behind a head of 100 bytes
  Check('Dateibild: Feld für die Zeile', Map.pnPerRow.Visible and Map.pnStart.Visible and (Map.lbPerRow.Caption = 'Values per row') and
    (Map.pnBar.Height > 2 * Map.pnType.Height), Map.lbPerRow.Caption);
  A := Map.pnBar.Height;
  B := Map.Width;
  Map.Width := 1400;
  Check('Dateibild: breit in einer Zeile', (Map.pnBar.Height < A) and (Map.pnStart.Left > Map.pnType.Left) and
    (Abs(Map.pnStart.Top - Map.ToolBar1.Top) < 4) and
    (Map.pnBar.Height < 2 * Map.pnStart.Height), IntToStr(Map.pnBar.Height));
  Map.Width := B;
  Check('Dateibild: schmal wie vorher', Map.pnBar.Height = A, IntToStr(Map.pnBar.Height));
  Map.edStart.Text := '100';
  Map.edPerRow.Text := '200';
  Wait;
  L := V.Calc.Layout;
  Check('Dateibild: feste Zeilen', Ready and (L.Cols = 200) and (L.UnitSize = 2) and (L.First = 100) and
    (L.Scale = 1) and (L.Count = (E.DataSize - 100) div 2), Format('%d %d %d %d', [L.Cols, L.UnitSize,
    L.First, L.Count]));
  Check('Dateibild: Bildlaufleiste', (GetWindowLong(V.Handle, GWL_STYLE) and WS_VSCROLL <> 0) and
    (V.ClientWidth < V.Width));
  P := V.CellPoint(0);
  Mouse(WM_MOUSEWHEEL, WPARAM(-120) shl 16 and $FFFF0000, V.ClientToScreen(Point(5, 5)));
  Q := V.CellPoint(0);
  Check('Dateibild: Mausrad scrollt', (Q.Y < P.Y) and (Q.X = P.X) and (V.Calc.Layout.Length = L.Length),
    Format('%d %d', [P.Y, Q.Y]));
  SendMessage(V.Handle, WM_VSCROLL, SB_BOTTOM, 0);
  Check('Dateibild: bis zum Ende', V.CellAt(V.CellPoint(L.Count - 1).X, V.CellPoint(L.Count - 1).Y) =
    L.Count - 1);
  Check('Dateibild: Ende sichtbar', PtInRect(V.ClientRect, V.CellPoint(L.Count - 1)));
  // a click hits the value shown there
  P := V.CellPoint(L.Count - 205);
  Mouse(WM_LBUTTONDOWN, MK_LBUTTON, P);
  Mouse(WM_LBUTTONUP, 0, P);
  Check('Dateibild: Klick nach dem Scrollen', E.GetCursorPos = L.CellStart(L.Count - 205),
    IntToStr(E.GetCursorPos));
  // the cursor of the editor is followed
  E.SelStart := 100;
  Application.ProcessMessages;
  Check('Dateibild: folgt dem Cursor', PtInRect(V.ClientRect, V.CellPoint(0)));
  // enlarged with ctrl and the wheel
  Mouse(WM_MOUSEWHEEL, WPARAM(120 shl 16) or MK_CONTROL, V.ClientToScreen(V.CellPoint(0)));
  V.OnZoom(V, 0, True);
  Check('Dateibild: feste Zeilen, vergrößert', V.CellPoint(1).X - V.CellPoint(0).X >= 2);
  DeleteFile(Dir + 'karte.png');
  Map.edPerRow.Text := '1000';
  Wait;
  S := RunScriptE('!CMD.FileMap.SavePng ''' + Dir + 'karte.png''');
  with TPortableNetworkGraphic.Create do
  try
    LoadFromFile(Dir + 'karte.png');
    Check('Dateibild: PNG zeigt alles', (Width >= 1000) and (Width mod 1000 = 0) and
      (Height mod 200 = 0) and (Height > 0), Format('%dx%d %s', [Width, Height, S]));
  finally
    Free;
  end;
  E.SelStart := 7777;
  S := RunScriptE('!CMD.FileMap.StartAtCursor');
  Check('Dateibild: Start am Cursor', (Map.edStart.Value = 7777) and (V.Calc.Layout.First = 7777), S);
  Map.edStart.Text := '999999999';
  Wait;
  Check('Dateibild: Start hinter dem Ende', (V.Calc = nil) and Map.esEmpty.Visible, Map.esEmpty.Caption);
  S := RunScriptE('!CMD.FileMap.ShowAll');
  Check('Dateibild: wieder von vorn', (V.Calc <> nil) and (V.Calc.Layout.First = 0) and
    (Map.edStart.Value = 0), S);
  Map.edPerRow.Text := '70000';
  Wait;
  Check('Dateibild: Zeile zu lang', (V.Calc = nil) and Map.esEmpty.Visible, Map.esEmpty.Caption);
  Map.edPerRow.Text := '100';
  Wait;
  // the fields belong to the file
  M.OpenFile(Dir + 'karte.png');
  Wait;
  Check('Dateibild: andere Datei, eigene Felder', (Map.edPerRow.Text = '') and (V.Calc <> nil) and
    (V.Calc.Layout.PerRow = 0), Map.edPerRow.Text);
  RunScript('CURRENTFILE = ''' + Dir + 'karte.bin''');
  Wait;
  Check('Dateibild: Felder wieder da', (Map.edPerRow.Value = 100) and (V.Calc <> nil) and
    (V.Calc.Layout.PerRow = 100), Map.edPerRow.Text);
  Map.cbOrder.ItemIndex := 0;
  Map.cbColors.ItemIndex := 0;
  Map.cbOrder.OnChange(nil);
  Map.cbColors.OnChange(nil);
  M.CloseAllChildren;
  Wait;
  Check('Dateibild: Datei geschlossen', (V.Calc = nil) and (Map.Editor = nil));
  RunScript('!CMD.ToolsFileMap 0');
end;

{ run a script; result = last message or text of an exception }
function RunScriptE(const AText: string): string;
begin
  M.LastMessage := '';
  try
    RunScript(AText);
    Result := M.LastMessage;
  except
    on E: Exception do
      Result := E.Message;
  end;
  Result := StringReplace(Result, #13#10, ' | ', [rfReplaceAll]);
end;

{ a running script is not compiled again, and scripts that start each
  other do not go on for ever }
{ the frame of a field is ours at every moment, also between windows' painting
  of the frame and the painting of the content }
procedure CheckFieldFrames;
var
  F: TForm;

  procedure One(Ctl: TWinControl; const What: string);
  var
    DC: HDC;
    Now, After: COLORREF;

    function Edge: COLORREF;
    begin
      DC := GetWindowDC(Ctl.Handle);
      Result := GetPixel(DC, 0, Ctl.Height div 2);
      ReleaseDC(Ctl.Handle, DC);
    end;

  begin
    Ctl.Parent := F;
    Ctl.SetBounds(10, 10, 200, 100);
    F.Update;
    Application.ProcessMessages;
    // the frame at once, the content not yet
    RedrawWindow(Ctl.Handle, nil, 0, RDW_FRAME or RDW_INVALIDATE or RDW_ERASENOW);
    Now := Edge;
    RedrawWindow(Ctl.Handle, nil, 0, RDW_FRAME or RDW_INVALIDATE or RDW_UPDATENOW);
    After := Edge;
    Check('Feldrahmen ' + What + ': kein Rahmen von Windows', (Now = After) and
      (After = COLORREF(ColorToRGB(THTheme.BtnBorder))), Format('%x, danach %x', [Now, After]));
    Ctl.Free;
  end;

var
  Memo: TTHMemo;
begin
  F := TForm.CreateNew(nil);
  try
    F.SetBounds(50, 50, 300, 200);
    F.Show;
    One(TTHEdit.Create(F), 'Eingabefeld');
    Memo := TTHMemo.Create(F);
    Memo.ScrollBars := ssBoth;
    One(Memo, 'Memo');
    One(TTHListBox.Create(F), 'Auswahlliste');
    One(TTHListView.Create(F), 'Liste');
  finally
    F.Free;
  end;
end;

procedure ScriptRunsItself(M: TfmTinyHexer1Main; const ADir: string);

  procedure Write(const AName, ACalls: string);
  begin
    WriteBytes(ADir + AName, 'option target, structureviewer'#13#10'VAR b FILE'#13#10 +
      'b = FILEOPEN(''::browser'', ''c'')'#13#10'FILEWRITE b ''in ' + AName + ' '''#13#10 +
      ACalls + #13#10'FILEWRITE b ''went on'''#13#10);
  end;

  function Shown(const AName: string): string;
  begin
    Result := '';
    try
      fmStructView.LoadScript(ADir + AName);
      if not fmStructView.Visible then
        fmStructView.UpdateStructure;
      Application.ProcessMessages;
    except
      on E: Exception do
        Result := E.ClassName + ' ';
    end;
    Application.ProcessMessages;
    Result := Result + fmStructView.OutputText;
  end;

var
  S: string;
begin
  Write('selbst.ths', '!CMD.ToolsExecuteScript ''' + ADir + 'selbst.ths''');
  Write('eins.ths', '!CMD.ToolsExecuteScript ''' + ADir + 'zwei.ths''');
  Write('zwei.ths', '!CMD.ToolsExecuteScript ''' + ADir + 'eins.ths''');
  Write('start.ths', '!CMD.ToolsExecuteScript ''' + ADir + 'ziel.ths''');
  Write('ziel.ths', '');
  Write('fehler.ths', 'ERROR ''<boom>''');
  // raw: only before the first output
  WriteBytes(ADir + 'roh.ths', 'option target, structureviewer'#13#10'VAR b FILE'#13#10 +
    'b = FILEOPEN(''::browser'', ''c'')'#13#10'FILESETPROP b, ''raw'', 1'#13#10 +
    'FILESETPROP b, ''accepttags'', 1'#13#10 +
    'FILEWRITE b ''<html><body><p>roh</p></body></html>'''#13#10'ERROR ''<boom>'''#13#10);
  M.NewEditorWindow('', True);
  S := Shown('fehler.ths');
  Check('Strukturskript: Fehler unter der Ausgabe', (Pos('in fehler.ths', S) > 0) and
    (Pos('<boom>', S) > Pos('in fehler.ths', S)) and (Pos('went on', S) = 0), S);
  S := Shown('roh.ths');
  Check('Strukturskript: Fehler unter eigenem HTML', (Pos('roh', S) > 0) and
    (Pos('<boom>', S) > Pos('roh', S)) and (Pos('<p>', S) = 0), S);
  S := Shown('selbst.ths');
  Check('Strukturskript startet sich selbst', (Pos('in selbst.ths', S) > 0) and
    (Pos('has started itself', S) > 0) and (Pos('went on', S) = 0), S);
  S := Shown('eins.ths');
  Check('Strukturskripte starten sich im Kreis', (Pos('in zwei.ths', S) > 0) and
    (Pos('has started itself', S) > 0) and (Pos('went on', S) = 0), S);
  S := Shown('start.ths');
  Check('Strukturskript startet ein anderes', Pos('in ziel.ths went on', S) > 0, S);
  // the chain has ended
  S := Shown('start.ths');
  Check('Strukturskript startet ein anderes, zweimal', Pos('in ziel.ths went on', S) > 0, S);
  M.CloseAllChildren;
end;

{ the probes in tests\script\ask: they call dlls, that needs an answer and is
  refused in batch mode (run-probes.ps1). the output goes to ask\ in the work folder }
procedure CheckAskProbes(const AProbes, ADir: string);
var
  SR: TSearchRec;
  Got, Expected: TStringList;
  Name, S: string;
  Count: Integer;
  Old: TPermitAsk;
begin
  ForceDirectories(ADir + 'ask');
  Got := TStringList.Create;
  Expected := TStringList.Create;
  Old := PermitAsk;
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
  try
    Count := 0;
    if FindFirst(AProbes + '*.ths', faAnyFile, SR) = 0 then
    try
      repeat
        Inc(Count);
        Name := ChangeFileExt(SR.Name, '');
        SysUtils.DeleteFile(ADir + 'ask\' + Name + '.txt');
        Windows.SetEnvironmentVariable('TH_OUT', PChar(ADir + 'ask\' + Name + '.txt'));
        Expected.LoadFromFile(AProbes + SR.Name);
        AskedAll := '';
        S := RunScriptE(Expected.Text);
        Got.Clear;
        if FileExists(ADir + 'ask\' + Name + '.txt') then
          Got.LoadFromFile(ADir + 'ask\' + Name + '.txt');
        Expected.LoadFromFile(AProbes + Name + '.expected');
        Check('Probe mit Frage: ' + Name, (Got.Count > 5) and Got.Equals(Expected),
          S + ', siehe ' + ADir + 'ask\');
        Check('Probe mit Frage: ' + Name + ' hat gefragt', Pos('dll', AskedAll) > 0, AskedAll);
      until FindNext(SR) <> 0;
    finally
      SysUtils.FindClose(SR);
    end;
    Check('Proben mit Frage gefunden', Count > 0, IntToStr(Count));
  finally
    PermitAsk := Old;
    Windows.SetEnvironmentVariable('TH_OUT', nil);
    Expected.Free;
    Got.Free;
  end;
end;

var
  DeniedEffect: TCmdEffect;

// allows everything else
function DenyOne(const Actor: TActor; const Text: string; const Calls: TCmdCalls; out Said: string): Boolean;
var
  C: TCmdCall;
begin
  AskedText := AskedText + Text + '; ';
  Result := True;
  for C in Calls do
    if C.Effect = DeniedEffect then
      Result := False;
end;

// an ai tool reads the memory of a process: one question, none for a wrong name
procedure ProcessQuestions;
var
  Tools: TTHMcpTools;
  Old: TPermitAsk;
  Block: string;
  S: string;

  function Run(const Params: string): string;
  var
    Args: TJSONObject;
    Failed: Boolean;
  begin
    AskedAll := '';
    AskedCount := 0;
    Args := TJSONObject.Create;
    try
      Args.Add('script', '!CMD.ProcessReadMemory ' + Params);
      Result := Tools.CallTool('run_script', Args, Failed);
    finally
      Args.Free;
    end;
  end;

begin
  fmTinyHexer1Main := M;
  M.CloseAllChildren;
  Block := 'Speicher dieses Tests';
  UniqueString(Block);
  Old := PermitAsk;
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
  Tools := TTHMcpTools.Create;
  try
    S := Run(Format('%d, %d, %d', [GetCurrentProcessId, PtrUInt(PChar(Block)), Length(Block)]));
    Check('KI: Prozess lesen, Inhalt', (M.EditorChildCount > 0) and
      (M.ActiveEditor.AsText = Block), S);
    Check('KI: Prozess lesen, eine Frage', AskedCount = 1, AskedAll);
    Check('KI: Frage nennt Name und Nummer', Pos(LowerCase(ExtractFileName(ParamStr(0))) +
      ' (process ' + IntToStr(GetCurrentProcessId) + ')', LowerCase(AskedAll)) > 0, AskedAll);
    S := Run('''th-no-such-program.exe'', 65536');
    Check('KI: unbekannter Prozess, keine Frage', (AskedCount = 0) and
      (Pos('There is no process', S) > 0), S + AskedAll);
    S := Run('''svchost.exe'', 65536');
    Check('KI: mehrere Prozesse, keine Frage', (AskedCount = 0) and
      (Pos('several processes', S) > 0), S + AskedAll);
  finally
    PermitAsk := Old;
    Tools.Free;
  end;
  M.CloseAllChildren;
end;

// the real question: what the user copies from it is not an access of the ai tool
procedure CopyInQuestion;
var
  Tools: TTHMcpTools;
  Args: TJSONObject;
  U: TCopyUser;
  T: TTimer;
  F, S: string;
  Failed: Boolean;
  Old: TPermitAsk;
begin
  fmTinyHexer1Main := M;
  F := GetTempDir(False) + 'th-frage.bin';
  DeleteFile(F);
  M.CloseAllChildren;
  M.NewEditorWindow('', True);
  M.ActiveEditor.InsertBuffer('abcd', 4, 0, 'Test');
  SetClipText('vorher');
  U := TCopyUser.Create;
  T := TTimer.Create(nil);
  Tools := TTHMcpTools.Create;
  Args := TJSONObject.Create;
  Old := PermitAsk;
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}McpPermitAsk;
  M.QuietMessages := False;
  try
    T.Interval := 100;
    T.OnTimer := U.Tick;
    Args.Add('script', '!CMD.FileSaveAs ''' + F + '''');
    S := Tools.CallTool('run_script', Args, Failed);
    Check('KI: Strg+C in der Frage, eine Frage', U.Asked = 1, IntToStr(U.Asked) + ' ' + S);
    Check('KI: Strg+C in der Frage, der Schritt klappt', not Failed and (Pos('Not allowed', S) = 0) and
      (ReadBytes(F) = 'abcd'), S);
    S := ClipText;
    Check('KI: Strg+C in der Frage kopiert sie', (U.Text <> '') and (Pos('th-frage.bin', S) > 0), S);
  finally
    M.QuietMessages := True;
    PermitAsk := Old;
    M.ActiveEditor.Modified := False;
    Args.Free;
    Tools.Free;
    T.Free;
    U.Free;
  end;
  M.CloseAllChildren;
  DeleteFile(F);
end;

// the parameters that answer the question of a command
procedure AnswersOfCommands;
var
  F, S: string;
  Tools: TTHMcpTools;
  Old: TPermitAsk;

  procedure Change(const Quoted: string);
  begin
    if M.EditorChildCount = 0 then
      M.OpenEditor(F, False);
    M.ActiveEditor.InsertBuffer(PChar(Quoted), Length(Quoted), 0, 'Test');
  end;

  procedure OpenImage;
  begin
    WriteBytes(F, 'AAAABBBBCCCC');
    RunScript('!CMD.DiskOpenFileAsDrive ''' + F + ''', 1, 0, 4, 0');
    M.ActiveEditor.ReadOnlyView := False;
    M.ActiveEditor.Data[0] := Ord('x');
    M.ActiveEditor.Modified := True;
  end;

  function RunAsAi(const Text: string): string;
  var
    Args: TJSONObject;
    Failed: Boolean;
  begin
    AskedText := '';
    Args := TJSONObject.Create;
    try
      Args.Add('script', Text);
      Result := Tools.CallTool('run_script', Args, Failed);
    finally
      Args.Free;
    end;
  end;

begin
  fmTinyHexer1Main := M;
  // not in a folder of the program: scripts may write there
  F := GetTempDir(False) + 'th-antwort.bin';
  WriteBytes(F, 'abcd');
  M.CloseAllChildren;
  Change('1');
  S := RunScriptE('!CMD.FileCloseAll "vielleicht"');
  Check('Antwort: falsches Wort schließt nichts', (M.EditorChildCount = 1) and
    (Pos('Unknown answer "vielleicht"', S) > 0), S);
  S := RunScriptE('!CMD.FileCloseAll "discard"');
  Check('Antwort: verwerfen', (M.EditorChildCount = 0) and (ReadBytes(F) = 'abcd'), S);
  Change('1');
  S := RunScriptE('!CMD.FileCloseAll "SAVE"');
  Check('Antwort: speichern', (M.EditorChildCount = 0) and (ReadBytes(F) = '1abcd'), S);
  // the current window, or one by its name
  Change('4');
  S := RunScriptE('!CMD.FileClose , "vielleicht"');
  Check('Antwort: FileClose, falsches Wort', (M.EditorChildCount = 1) and
    (Pos('Unknown answer "vielleicht"', S) > 0), S);
  S := RunScriptE('!CMD.FileClose , "discard"');
  Check('Antwort: FileClose, verwerfen', (M.EditorChildCount = 0) and (ReadBytes(F) = '1abcd'), S);
  Change('4');
  M.NewEditorWindow('', True);
  S := RunScriptE('!CMD.FileClose ''' + F + ''', "save"');
  Check('Antwort: FileClose mit Namen, speichern', (M.EditorChildCount = 1) and
    (ReadBytes(F) = '41abcd') and not M.ActiveEditor.HasFile, S);
  S := RunScriptE('!CMD.FileClose');
  Check('Antwort: FileClose ohne Parameter', M.EditorChildCount = 0, S);
  WriteBytes(F, '1abcd');

  Change('2');
  M.NewEditorWindow('', True);
  S := RunScriptE('!CMD.FileCloseAllButActive "discard"');
  Check('Antwort: alle außer dem aktiven', (M.EditorChildCount = 1) and (ReadBytes(F) = '1abcd'), S);
  M.CloseAllChildren;

  M.OpenEditor(F, False);
  S := RunScriptE('!CMD.FileOpen ''' + F + ''', , "switch"');
  Check('Antwort: schon offen, hinwechseln', M.EditorChildCount = 1, S);
  S := RunScriptE('!CMD.FileOpen ''' + F + ''', , "copy"');
  Check('Antwort: schon offen, Kopie', (M.EditorChildCount = 2) and not M.ActiveEditor.HasFile, S);
  M.CloseAllChildren;

  Change('3');
  // without the option the whole script is one undo step
  // (a name of its own: the options of a script are kept for a second)
  RunScript('OPTION UNDO, 0'#13#10'!CMD.EditUndoClearBuffer 1', 'undo.ths');
  Check('Antwort: Undo leeren', not M.ActiveEditor.CanUndo);
  // 6 bytes, not dividable by 4
  S := RunScriptE('!CMD.EditConvert "SWAP", "DWORD", 0, 1');
  Check('Antwort: Rest beim Tauschen', M.ActiveEditor.AsText = 'ba13cd', S + M.ActiveEditor.AsText);
  M.ActiveEditor.Modified := False;
  M.CloseAllChildren;

  OpenImage;
  S := RunScriptE('!CMD.DiskNextSector "discard"');
  Check('Antwort: Sektor verwerfen', (M.ActiveEditor.AsText = 'BBBB') and
    (ReadBytes(F) = 'AAAABBBBCCCC'), S);
  M.CloseAllChildren;
  OpenImage;
  S := RunScriptE('!CMD.DiskGotoSectorPosition 2, "save"');
  Check('Antwort: Sektor speichern', (M.ActiveEditor.AsText = 'CCCC') and
    (ReadBytes(F) = 'xAAABBBBCCCC'), S + ReadBytes(F));
  S := RunScriptE('!CMD.DiskFirstSector'#13#10'!CMD.EditFindReplace "CC", 0, 1, , , , , , , 1');
  Check('Antwort: in den nächsten Sektoren suchen', M.ActiveEditor.AsText = 'CCCC', S + M.ActiveEditor.AsText);
  M.CloseAllChildren;

  // two positions
  WriteBytes(F, 'a--a');
  M.OpenEditor(F, False);
  S := RunScriptE('!CMD.EditFindStore "a", 0, 1, , 0, 1'#13#10'!CMD.PosList.PosListSave ''' + F + '.thpl''');
  Check('Antwort: Positionen gespeichert', fmPosList.lvPositions.Items.Count = 2, S);
  // other ones, a position is only once in the list
  S := RunScriptE('!CMD.EditFindStore "-", 0, 1, , 0, 1'#13#10'!CMD.PosList.PosListLoad ''' + F + '.thpl'', "append"');
  Check('Antwort: Positionsliste anhängen', fmPosList.lvPositions.Items.Count = 4, S +
    IntToStr(fmPosList.lvPositions.Items.Count));
  S := RunScriptE('!CMD.PosList.PosListLoad ''' + F + '.thpl'', "replace"');
  Check('Antwort: Positionsliste ersetzen', fmPosList.lvPositions.Items.Count = 2, S +
    IntToStr(fmPosList.lvPositions.Items.Count));
  SysUtils.DeleteFile(F + '.thpl');
  M.CloseAllChildren;

  Old := PermitAsk;
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}DenyOne;
  Tools := TTHMcpTools.Create;
  try
    DeniedEffect := ceEditorDiscard;
    OpenImage;
    S := RunAsAi('!CMD.DiskNextSector "discard"');
    Check('Antwort: KI fragt vor dem Verwerfen', (M.ActiveEditor.AsText = 'xAAA') and
      M.ActiveEditor.Modified and (Pos('Discard', AskedText) > 0), AskedText + S);
    M.ActiveEditor.Modified := False;
    M.CloseAllChildren;
    WriteBytes(F, 'abcd');
    Change('4');
    // the first question is about losing changes; then the file
    DeniedEffect := ceFileWrite;
    S := RunAsAi('!CMD.FileCloseAll "save"');
    Check('Antwort: KI speichert nicht ohne Erlaubnis', (M.EditorChildCount = 1) and
      (ReadBytes(F) = 'abcd') and (Pos('Write a file', AskedText) > 0), AskedText + S);
    M.ActiveEditor.Modified := False;
  finally
    PermitAsk := Old;
    Tools.Free;
  end;
  M.CloseAllChildren;
  SysUtils.DeleteFile(F);
  SysUtils.DeleteFile(F + '.bak');
end;

type
  // asks a tool while a message is open, then closes the message
  TBusyProbe = class(TComponent)
  public
    Form: TCustomForm;
    Answer, Check: string;
    procedure Tick(Sender: TObject);
  end;

procedure TBusyProbe.Tick(Sender: TObject);
var
  Tools: TTHMcpTools;
  Args: TJSONObject;
  Failed: Boolean;
begin
  TTimer(Sender).Enabled := False;
  Tools := TTHMcpTools.Create;
  Args := TJSONObject.Create;
  try
    Args.Add('script', 'PRINT 1');
    Answer := Tools.CallTool('run_script', Args, Failed);
    // may ask whether it can read a file
    Check := Tools.CallTool('check_script', Args, Failed);
  finally
    Args.Free;
    Tools.Free;
    Form.ModalResult := mrCancel;
  end;
end;

// an ai tool is told which message is open
procedure BusyMessage;
var
  P: TBusyProbe;
  T: TTimer;
  Old: TModalResult;
begin
  // uTestOrig leaves the message open, Tick closes it
  Old := ConfirmResult;
  ConfirmResult := mrNone;
  P := TBusyProbe.Create(nil);
  try
    P.Form := CreateMessageDialog('Speichern?', mtConfirmation, [mbYes, mbCancel]);
    try
      T := TTimer.Create(P);
      T.OnTimer := P.Tick;
      T.Interval := 200;
      P.Form.ShowModal;
    finally
      P.Form.Free;
    end;
    Check('KI: offene Meldung', P.Answer = 'Tiny Hexer is busy: a message is open, title: "Confirmation", ' +
      'text: "Speichern?", buttons: Yes, Cancel. Only the user can close it. Try again in a moment.', P.Answer);
    Check('KI: offene Meldung, auch kein Prüfen eines Skripts', P.Check = P.Answer, P.Check);
  finally
    ConfirmResult := Old;
    P.Free;
  end;
end;

procedure ReadOnlyInTools(const FileName, Other: string);
var
  Tools: TTHMcpTools;
  Args: TJSONObject;
  Failed: Boolean;
  S: string;
  Lock: TFileStream;
begin
  fmTinyHexer1Main := M;
  M.CloseAllChildren;
  M.NewEditorWindow('', True);
  Tools := TTHMcpTools.Create;
  Args := TJSONObject.Create;
  try
    S := Tools.CallTool('list_editors', Args, Failed);
    Check('KI: neues Fenster ist nicht nur lesen', Pos('"readOnly" : false', S) > 0, S);
    Check('KI: neues Fenster hat keinen Pfad', Pos('"path" : ""', S) > 0, S);
    // an image in sector mode has the file of the image as path
    RunScript('!CMD.DiskOpenFileAsDrive ''' + FileName + ''', 1, 0, 1, 1');
    S := Tools.CallTool('list_editors', Args, Failed);
    Check('KI: Pfad eines Abbilds', Pos('"path" : ' + '"' + StringToJSONString(FileName) + '"', S) > 0, S);
    M.ActiveChild.Close;
    Application.ProcessMessages;
    // in use by another program (as an attached vhd is by windows)
    Lock := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
    try
      M.OpenEditor(FileName, False);
      S := Tools.CallTool('list_editors', Args, Failed);
      Check('KI: gesperrte Datei ist nur lesen, wie im Titel', (Pos('"readOnly" : true', S) > 0) and
        (Pos('(readonly)', M.ActiveChild.TabCaption + TCustomForm(M.ActiveChild).Caption) > 0), S);
      M.ActiveChild.Close;
      Application.ProcessMessages;
    finally
      Lock.Free;
    end;
    M.OpenEditor(FileName, True);
    S := Tools.CallTool('list_editors', Args, Failed);
    Check('KI: list_editors meldet nur lesen', Pos('"readOnly" : true', S) > 0, S);
    Args.Add('path', Other);
    S := Tools.CallTool('open_file', Args, Failed);
    Check('KI: open_file meldet nur lesen', Pos(', read-only', S) > 0, S);
    Check('Original nur lesen heißt Ansicht', M.ActiveEditor.HasFile and
      M.ActiveEditor.ReadOnlyView, '');
    // open already: a copy without a file
    S := Tools.CallTool('open_file', Args, Failed);
    Check('KI: zweite Kopie nur lesen', (Pos(', read-only', S) > 0) and
      M.ActiveEditor.ReadOnlyView and not M.ActiveEditor.HasFile, S);
    Args.Add('readOnly', False);
    S := Tools.CallTool('open_file', Args, Failed);
    Check('KI: zweite Kopie beschreibbar', not Failed and (Pos(', read-only', S) = 0) and
      not M.ActiveEditor.ReadOnlyView, S);
    // 16 bytes: also the types with 128 bits
    M.NewEditorWindow('', True);
    S := #$FE + StringOfChar(#$FF, 15);
    M.ActiveEditor.InsertBuffer(PChar(S), 16, 0, 'Test');
    Args.Clear;
    Args.Add('offset', 0);
    S := Tools.CallTool('interpret', Args, Failed);
    Check('KI: interpret mit 128 Bit', (Pos('128 bit  LE: 340282366920938463463374607431768211454 / -2 (0xFF', S) > 0) and
      (Pos('float128 LE: NAN', S) > 0) and (Pos('decimal  LE: no valid value', S) > 0), S);
    M.ActiveEditor.Modified := False;
    M.ActiveChild.Close;
    Application.ProcessMessages;
  finally
    Args.Free;
    Tools.Free;
  end;
end;

{ "Save as" with "No editing": the data go to the new file, which cannot be
  edited either, the old file stays }
procedure SaveAsInReadOnlyView;
var
  Old, New: string;
begin
  M.CloseAllChildren;
  // not in the settings folder, scripts may not write there
  Old := IncludeTrailingPathDelimiter(GetTempDir) + 'noedit.bin';
  New := ChangeFileExt(Old, '2.bin');
  DeleteFile(New);
  WriteBytes(Old, 'ABCD');
  M.OpenEditor(Old, False);
  M.ActiveChild.ReadOnlyView := True;
  M.acFileSaveAs.Update;
  Check('No editing: Save as möglich', M.acFileSaveAs.Enabled, '');
  RunScriptE('!CMD.FileSaveAs ''' + New + '''');
  Check('No editing: Save as speichert', (ReadBytes(New) = 'ABCD') and (ReadBytes(Old) = 'ABCD'), '');
  Check('No editing: Fenster bei der neuen Datei', AnsiSameText(M.ActiveEditor.FileName, New) and
    M.ActiveEditor.HasFile and M.ActiveEditor.ReadOnlyView, M.ActiveEditor.FileName);
  M.CloseAllChildren;
  DeleteFile(Old);
  DeleteFile(New);
  M.NewEditorWindow('', True);
  Check('Name zum Speichern ohne Datei', (Pos('Untitled', M.ActiveChild.ProposedFileName) = 1) and
    (ExtractFileExt(M.ActiveChild.ProposedFileName) = '.bin'), M.ActiveChild.ProposedFileName);
  M.CloseAllChildren;
end;

const
  UNDO_TEXT = '0123456789abcdef';
  UNDO_OPEN = 'VAR f FILE, t TEXT'#13#10'f = FILEOPEN("::current", "rw")'#13#10;

{ a script changes the data: one step for all of it, with the data and the
  selection as they were; none if it only reads }
procedure UndoOfScripts;
var
  E: TTHHexEditorEx;
  F: string;

  procedure Open;
  begin
    if M.ActiveEditor <> nil then
      M.ActiveEditor.Modified := False;
    M.CloseAllChildren;
    WriteBytes(F, UNDO_TEXT);
    M.OpenFile(F);
    E := M.ActiveEditor;
    E.InsertMode := True;
    E.SelStart := 2;
    E.SelEnd := 4;
    Check('Undo Skript: Auswahl', E.SelCount = 3);
  end;

  procedure Changes(const AName, AScript, AWant: string);
  var
    S: string;
  begin
    Open;
    S := RunScriptE(AScript);
    Check('Undo Skript: ' + AName + ': geändert', EdText(E) = AWant, EdText(E) + ' ' + S);
    Check('Undo Skript: ' + AName + ': etwas zum Rückgängigmachen', E.CanUndo);
    E.Undo;
    Check('Undo Skript: ' + AName + ': ein Schritt, Stand davor', (EdText(E) = UNDO_TEXT) and not E.CanUndo, EdText(E) + ', noch ein Schritt: ' +
      BoolToStr(E.CanUndo, True));
    Check('Undo Skript: ' + AName + ': Auswahl wie davor', (Min(E.SelStart, E.SelEnd) = 2) and (E.SelCount = 3),
      Format('%d+%d', [Min(E.SelStart, E.SelEnd), E.SelCount]));
    Check('Undo Skript: ' + AName + ': nicht mehr geändert', not E.Modified);
    Check('Undo Skript: ' + AName + ': Wiederholen', E.CanRedo);
    E.Redo;
    Check('Undo Skript: ' + AName + ': Wiederholen', EdText(E) = AWant, EdText(E));
  end;

var
  S: string;
begin
  F := Dir + 'undo.bin';
  Changes('FILEWRITE', UNDO_OPEN + 'FILESEEK f, 1'#13#10'FILEWRITE f, "XY"', '0XY3456789abcdef');
  Changes('FILEWRITE zweimal', UNDO_OPEN + 'FILEWRITE f, "X"'#13#10'FILESEEK f, 5'#13#10'FILEWRITE f, "Y"', 'X1234Y6789abcdef');
  Changes('FILEWRITE über das Ende', UNDO_OPEN + 'FILESEEK f, 16'#13#10'FILEWRITE f, "XY"', UNDO_TEXT + 'XY');
  Changes('Größe kleiner', UNDO_OPEN + 'FILESETPROP f, "size", 4', '0123');
  Changes('Editorbefehl', '!CMD.EditFindReplace "5", 0, 1, "", "XYZ", 1, 1', '01234XYZ6789abcdef');
  Changes('Befehl und FILEWRITE', '!CMD.EditDelete'#13#10 + UNDO_OPEN + 'FILEWRITE f, "X"', 'X156789abcdef');
  // only reading
  Open;
  S := RunScriptE(UNDO_OPEN + 'FILEREAD f t 4'#13#10'MSGBOX t + DEC(FILEGETPROP(f, "SelStart"))');
  Check('Undo Skript: gelesen', Copy(S, 1, 4) = '0123', S);
  Check('Undo Skript: nur lesen: kein Schritt', not E.CanUndo and not E.Modified, BoolToStr(E.Modified, 'geändert', ''));
  Open;
  E.InsertBuffer(PChar('XY'), 2, 0, 'vorher', False);
  E.Undo;
  Check('Undo Skript: Wiederholen möglich', E.CanRedo and (EdText(E) = UNDO_TEXT));
  RunScriptE(UNDO_OPEN + 'FILEREAD f t 4'#13#10'MSGBOX t');
  Check('Undo Skript: nur lesen: Wiederholen bleibt', E.CanRedo);
  if E.CanRedo then
  begin
    E.Redo;
    Check('Undo Skript: nur lesen: und geht', EdText(E) = 'XY' + UNDO_TEXT, EdText(E));
  end;
  E.Modified := False;
  M.CloseAllChildren;
end;

{ a script saves, then types: undo leads to the saved data, and what differs from
  the file counts as changed }
procedure SaveInScript;
var
  F, S: string;
  Ed: TTHHexEditorEx;
  i: Integer;
  OnDisk: RawByteString;
begin
  // not in the settings folder, scripts may not write there
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'speichern.bin';
  WriteBytes(F, '0123456789');
  M.OpenFile(F);
  Ed := M.ActiveEditor;
  Ed.InsertMode := True;
  Ed.InsertBuffer(PChar('X'), 1, 0, 'vorher', False);
  Ed.ResetSelection(True);
  Ed.SelStart := 0;
  Ed.InCharField := True;
  S := RunScriptE('!CMD.FileSave'#13#10'VAR f FILE'#13#10'f = FILEOPEN(''::current'', ''rw'')'#13#10 +
    'FILESETPROP f, ''SendCharacters'', ''abc''');
  OnDisk := ReadBytes(F);
  Check('Speichern im Skript: gespeichert und getippt', (OnDisk = 'X0123456789') and (Pos('abc', EdText(Ed)) > 0),
    EdText(Ed) + ' ' + S);
  i := 0;
  while Ed.CanUndo and (i < 20) do
  begin
    Ed.Undo;
    Inc(i);
  end;
  Check('Speichern im Skript: Rückgängig bis zum gespeicherten Stand', EdText(Ed) = OnDisk, EdText(Ed));
  Check('Speichern im Skript: Abweichung gilt als geändert', Ed.Modified or (EdText(Ed) = OnDisk));
  Ed.Modified := False;
  M.CloseAllChildren;
  DeleteFile(F);
  DeleteFile(F + '.bak');
end;

type
  // makes the file while the message that it is deleted is open, then closes it
  TFileMaker = class
    Name: string;
    procedure Tick(Sender: TObject);
  end;

procedure TFileMaker.Tick(Sender: TObject);
begin
  if (M.MessageCount = 0) or (ConfirmResult <> mrNone) then
    Exit;
  WriteBytes(Name, 'in der Zwischenzeit');
  ConfirmResult := mrNo;
  Screen.ActiveCustomForm.ModalResult := mrOk;
end;

{ another program deletes the file and makes it again, or keeps it locked while
  it changes it: the change after that is told, too }
procedure FileChangesGoOn;
var
  F: string;
  S: TFileStream;
  Maker: TFileMaker;
  T: TTimer;
begin
  F := Dir + 'fremd1.bin';
  WriteBytes(F, 'meine Daten');
  M.OpenFile(F);
  M.MessageCount := 0;
  DeleteFile(F);
  WaitMessages(1, 8000);
  Check('Überwachung: Löschen gemeldet', M.MessageCount = 1, M.LastMessage);
  WriteBytes(F, 'fremde Daten, neu angelegt');
  WaitMessages(2, 8000);
  Check('Überwachung: neu angelegte Datei gemeldet', M.MessageCount = 2, IntToStr(M.MessageCount) + ' ' + M.LastMessage);
  M.ActiveEditor.Modified := False;
  M.CloseAllChildren;

  WriteBytes(F, 'meine Daten');
  M.OpenFile(F);
  M.MessageCount := 0;
  Maker := TFileMaker.Create;
  T := TTimer.Create(nil);
  try
    Maker.Name := F;
    ConfirmResult := mrNone;
    T.OnTimer := Maker.Tick;
    T.Interval := 200;
    DeleteFile(F);
    WaitMessages(2, 8000);
    Check('Überwachung: neu angelegt, während die Meldung offen ist', (M.MessageCount = 2) and
      (EdText(M.ActiveEditor) = 'meine Daten'), IntToStr(M.MessageCount) + ' ' + M.LastMessage);
  finally
    ConfirmResult := mrYes;
    T.Free;
    Maker.Free;
  end;
  M.ActiveEditor.Modified := False;
  M.CloseAllChildren;

  F := Dir + 'fremd2.bin';
  WriteBytes(F, 'meine Daten');
  M.OpenFile(F);
  M.MessageCount := 0;
  S := TFileStream.Create(F, fmOpenReadWrite or fmShareExclusive);
  try
    S.Size := 0;
    S.WriteBuffer(PChar('fremd, gesperrt')^, 15);
    FlushFileBuffers(S.Handle);
    // the question, then the error of the reload
    WaitMessages(2, 8000);
    Check('Überwachung: Neuladen einer gesperrten Datei scheitert', (M.MessageCount >= 2) and
      (EdText(M.ActiveEditor) = 'meine Daten'), M.LastMessage);
    Check('Überwachung: danach nicht schreibgeschützt', not M.ActiveEditor.ReadOnlyView and
      not M.ActiveEditor.ReadOnlyFile);
    Check('Überwachung: danach geändert, die Datei ist anders', M.ActiveEditor.Modified);
    // locked all the time: no question again and again
    M.MessageCount := 0;
    WaitMessages(1, 2500);
    Check('Überwachung: gesperrte Datei fragt nicht dauernd', M.MessageCount = 0, M.LastMessage);
  finally
    S.Free;
  end;
  M.MessageCount := 0;
  Sleep(1100);
  WriteBytes(F, 'noch einmal fremd');
  WaitMessages(1, 8000);
  Check('Überwachung: die nächste Änderung wird gemeldet', M.MessageCount >= 1);
  M.ActiveEditor.Modified := False;
  M.CloseAllChildren;
end;

{ Esc while a file is overwritten: the user is told how far it came }
procedure CancelPasteOverFile;
var
  F, S: string;
  N: Int64;
begin
  F := Dir + 'ziel.bin';
  WriteBytes(F, StringOfChar('a', 400000));
  WriteBytes(Dir + 'quelle.bin', StringOfChar('b', 400000));
  M.OpenFile(Dir + 'quelle.bin');
  M.ClearScriptArgs;
  M.AddScriptArg(F);
  M.AddScriptArg('0');
  M.AddScriptArg('0');
  S := '';
  // as with Esc
  RunCancelled := True;
  try
    try
      M.acFilePasteOverFile.Execute;
    except
      on X: Exception do
        S := X.ClassName + ' ' + X.Message;
    end;
  finally
    RunCancelled := False;
    M.ClearScriptArgs;
  end;
  N := Length(StringReplace(ReadBytes(F), 'a', '', [rfReplaceAll]));
  Check('Über Datei einfügen, Abbruch: gemeldet mit Stand', (N > 0) and (N < 400000) and
    (Pos('EAbort', S) = 0) and (Pos(IntToStr(N) + ' of 400000', S) > 0), IntToStr(N) + ' ' + S);
  M.CloseAllChildren;
end;

{ Save selection on the own file: refused, nothing is lost }
procedure SelectionOverOwnFile;
var
  F, S: string;
  Old: RawByteString;
begin
  // not in the settings folder, scripts may not write there
  F := IncludeTrailingPathDelimiter(GetTempDir) + 'auswahl.bin';
  Old := StringOfChar('x', 200) + 'AUSWAHL' + StringOfChar('y', 200);
  WriteBytes(F, Old);
  M.OpenFile(F);
  M.ActiveEditor.CreateBackup := True;
  M.ActiveEditor.SelStart := 200;
  M.ActiveEditor.SelCount := 7;
  S := RunScriptE('!CMD.FileSaveSelection ''' + F + '''');
  Check('Auswahl über die eigene Datei: abgelehnt', (ReadBytes(F) = Old) and (Pos('is the file of this window', S) > 0), S);
  WriteBytes(F + '2', 'andere');
  DeleteFile(F + '2.bak');
  S := RunScriptE('!CMD.FileSaveSelection ''' + F + '2''');
  Check('Auswahl über eine andere Datei: gespeichert, mit Sicherung', (ReadBytes(F + '2') = 'AUSWAHL') and
    FileExists(F + '2.bak') and (ReadBytes(F + '2.bak') = 'andere'), S);
  M.CloseAllChildren;
  DeleteFile(F);
  DeleteFile(F + '2');
  DeleteFile(F + '2.bak');
end;

{ new default settings of the editor: bookmarks and variables of files that are
  not open stay, their own look does not }
procedure DefaultsKeepBookmarks;
var
  F: string;
  Mark: TTHBookMark;
  Row: Integer;
begin
  F := Dir + 'merken.bin';
  WriteBytes(F, StringOfChar('z', 64));
  M.OpenFile(F);
  Row := M.ActiveEditor.BytesPerRow;
  Mark.mPosition := 17;
  Mark.mInCharField := False;
  M.ActiveEditor.Bookmark[3] := Mark;
  M.ActiveEditor.BytesPerRow := Row + 4;
  M.CloseAllChildren;
  M.OpenFile(F);
  Check('Standard setzen: vorher gemerkt', (M.ActiveEditor.Bookmark[3].mPosition = 17) and
    (M.ActiveEditor.BytesPerRow = Row + 4), IntToStr(M.ActiveEditor.BytesPerRow));
  M.CloseAllChildren;
  M.SetDefaultLook(M.FEditor_PropertiesAsString);
  M.OpenFile(F);
  Check('Standard setzen: Lesezeichen bleibt', M.ActiveEditor.Bookmark[3].mPosition = 17,
    IntToStr(M.ActiveEditor.Bookmark[3].mPosition));
  Check('Standard setzen: Aussehen gilt auch für diese Datei', M.ActiveEditor.BytesPerRow = Row,
    IntToStr(M.ActiveEditor.BytesPerRow));
  M.CloseAllChildren;
end;

{ replace all: a bookmark stays at its byte, and undo brings it back }
procedure ReplaceAllKeepsBookmarks;
var
  E: TTHHexEditorEx;
  No: Integer;

  function Marks: string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to 3 do
      Result := Result + IntToStr(E.Bookmark[i].mPosition) + ' ';
    Result := Trim(Result);
  end;

  procedure Replace(const AName, AText, AWith, AWant, AMarks: string; const AAt: array of Integer; AAll: Integer);
  var
    i: Integer;
    BM: TTHBookMark;
    S, Old, F: string;
  begin
    M.CloseAllChildren;
    // the program keeps the bookmarks of a name
    Inc(No);
    F := Dir + 'marken' + IntToStr(No) + '.bin';
    WriteBytes(F, AText);
    M.OpenFile(F);
    E := M.ActiveEditor;
    BM.mInCharField := False;
    for i := 0 to 3 do
    begin
      BM.mPosition := AAt[i];
      E.Bookmark[i] := BM;
    end;
    Old := Marks;
    Check('Alle ersetzen, ' + AName + ': Lesezeichen gesetzt', Old = Format('%d %d %d %d', [AAt[0], AAt[1], AAt[2], AAt[3]]), Old);
    S := RunScriptE('!CMD.EditGoto 0'#13#10'!CMD.EditFindReplace "X", 0, 1, "", "' + AWith + '", 1, ' + IntToStr(AAll));
    Check('Alle ersetzen, ' + AName + ': ersetzt', EdText(E) = AWant, EdText(E) + ' ' + S);
    Check('Alle ersetzen, ' + AName + ': Lesezeichen', Marks = AMarks, Marks + ' statt ' + AMarks);
    E.Undo;
    Check('Alle ersetzen, ' + AName + ': zurück', EdText(E) = AText, EdText(E));
    Check('Alle ersetzen, ' + AName + ': Lesezeichen nach Rückgängig', Marks = Old, Marks + ' statt ' + Old);
    E.Modified := False;
  end;

begin
  No := 0;
  // a b c d: the marks stand on the letters
  Replace('länger', 'aXbXXcXd', 'YY', 'aYYbYYYYcYYd', '0 3 8 11', [0, 2, 5, 7], 1);
  Replace('gleich lang', 'aXbXXcXd', 'Y', 'aYbYYcYd', '0 2 5 7', [0, 2, 5, 7], 1);
  Replace('gelöscht', 'aXbXXcXd', '', 'abcd', '0 1 2 3', [0, 2, 5, 7], 1);
  E.Modified := False;
  M.CloseAllChildren;
end;

{ fewer bytes in a row than in a unit: the ruler was too short, every painting failed }
procedure UnitLargerThanRow;
var
  F, S: string;
begin
  F := Dir + 'lineal.bin';
  WriteBytes(F, StringOfChar('A', 64));
  M.OpenFile(F);
  M.ActiveEditor.ShowRuler := True;
  M.ActiveEditor.BytesPerRow := 4;
  M.MessageCount := 0;
  S := RunScriptE('VAR f FILE'#13#10'f = FILEOPEN(''::current'', ''rw'')'#13#10'FILESETPROP f, ''BytesPerUnit'', 8');
  M.ActiveEditor.Invalidate;
  Application.ProcessMessages;
  Check('Lineal: Einheit länger als die Zeile', (M.ActiveEditor.BytesPerUnit = 8) and (M.MessageCount = 0), S + ' ' +
    M.LastMessage);
  M.ActiveEditor.Modified := False;
  M.CloseAllChildren;
end;

{ Enter does not answer a question with Yes that cannot be taken back }
procedure DefaultIsNo;
var
  D: TdlgFindADS;
begin
  WriteBytes(Dir + 'frage.bin', '0123456789');
  M.OpenFile(Dir + 'frage.bin');
  M.ActiveEditor.InsertBuffer(PChar('X'), 1, 0, 'x', False);
  ConfirmResult := mrNo;
  try
    M.MessageCount := 0;
    M.acEditUndoClearBuffer.Execute;
    Application.ProcessMessages;
    Check('Undo-Puffer leeren: Vorgabe Nein', (M.MessageCount = 1) and (LastDefault = 'No') and
      M.ActiveEditor.CanUndo, LastDefault);
    // nothing is selected in the list: only the question counts
    D := TdlgFindADS.Create(nil);
    try
      M.MessageCount := 0;
      D.btnDeleteClick(nil);
      Check('Datenströme löschen: Vorgabe Nein', (M.MessageCount = 1) and (LastDefault = 'No'), LastDefault);
    finally
      D.Free;
    end;
  finally
    ConfirmResult := mrYes;
  end;
  M.ActiveEditor.Modified := False;
  M.CloseAllChildren;
end;

{ an import into the current file replaces all of it, after a question }
procedure ImportReplacesAll(const AScripts: string);
var
  Src, S: string;

  function Import(const AScript, AText: string; const AMore: string = ''): string;
  begin
    WriteBytes(Src, AText);
    M.MessageCount := 0;
    Result := RunScriptE('!CMD.FileImportCurrent ''' + Src + ''', ''' + AScripts + 'import\' + AScript + '''' + AMore);
  end;

  procedure OneFormat(const AScript, AText, AEmpty: string);
  var
    Ed: TTHHexEditorEx;
    F: string;
  begin
    F := Dir + 'importziel.bin';
    WriteBytes(F, '0123456789');
    M.OpenFile(F);
    Ed := M.ActiveEditor;
    Ed.SelStart := 2;
    Ed.SelEnd := 4;
    ConfirmResult := mrNo;
    S := Import(AScript, AText);
    Check('Import ' + AScript + ': Frage, Nein lässt alles', (M.MessageCount = 1) and (EdText(Ed) = '0123456789') and
      not Ed.Modified and not Ed.CanUndo and (Min(Ed.SelStart, Ed.SelEnd) = 2) and (Ed.SelCount = 3), S);
    ConfirmResult := mrYes;
    S := Import(AScript, AText);
    Check('Import ' + AScript + ': Ja ersetzt alles', (M.MessageCount = 1) and (EdText(Ed) = 'ABC') and Ed.Modified,
      EdText(Ed) + ' ' + S);
    Ed.Undo;
    Check('Import ' + AScript + ': ein Schritt zurück', (EdText(Ed) = '0123456789') and not Ed.CanUndo, EdText(Ed));
    S := Import(AScript, AText, ', ''1''');
    Check('Import ' + AScript + ': mit Parameter ohne Frage', (M.MessageCount = 0) and (EdText(Ed) = 'ABC'), S);
    Ed.Undo;
    // as an ai tool runs it: nobody is asked, and it is told
    SCRIPT_LOG := Dir + 'import.log';
    try
      S := Import(AScript, AText);
    finally
      SCRIPT_LOG := '';
    end;
    Check('Import ' + AScript + ': Fehler, wenn niemand antworten kann', (M.MessageCount = 0) and
      (EdText(Ed) = '0123456789') and (Pos('Use "1" as the last parameter', S) > 0), S);
    S := Import(AScript, AEmpty);
    Check('Import ' + AScript + ': leere Quelle abgelehnt', (EdText(Ed) = '0123456789') and not Ed.CanUndo and
      (S <> '') and (Pos('Replace', S) = 0), S);
    Ed.Modified := False;
    M.CloseAllChildren;
    // nothing to lose
    M.NewEditorWindow('', True);
    S := Import(AScript, AText);
    Check('Import ' + AScript + ': leeres Fenster ohne Frage', (M.MessageCount = 0) and
      (EdText(M.ActiveEditor) = 'ABC'), S);
    M.ActiveEditor.Modified := False;
    M.CloseAllChildren;
  end;

var
  Buf: Pointer;
  Info: TMyProcessMemoryInfo;
  Win: TfmChild;
  Before: RawByteString;
begin
  Src := Dir + 'importquelle.txt';
  OneFormat('im-base64.ths', 'QUJD', '');
  OneFormat('im-base64.ths', 'QUJD', '-----BEGIN A-----'#13#10'-----END A-----'#13#10);
  OneFormat('im-hexdump.ths', '00000000  41 42 43  |ABC|'#13#10, '');
  OneFormat('im-hextext.ths', '41 42'#13#10'43', ' '#13#10);
  // a size that is fixed: all or nothing
  Buf := VirtualAlloc(nil, 4096, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  try
    StrPCopy(Buf, 'originale Daten');
    Info := Default(TMyProcessMemoryInfo);
    Info.cPID := GetCurrentProcessId;
    Info.szProc := ExtractFileName(ParamStr(0));
    Info._BaseAddress := Buf;
    Info._MaxBlockSize := 4096;
    Win := M.NewEditorWindow('', True).Parent as TfmChild;
    Win.OpenProcessMemory(Info);
    Application.ProcessMessages;
    Check('Import, feste Größe: Fenster', Win.Editor.NoSizeChange and (Win.Editor.DataSize = 4096));
    Before := EdText(Win.Editor);
    S := Import('im-base64.ths', 'QUJD');
    Check('Import, feste Größe: zu kurz abgelehnt', (EdText(Win.Editor) = Before) and not Win.Editor.Modified and
      (Pos('size of this window is fixed', S) > 0), S);
    S := Import('im-hextext.ths', StringOfChar('4', 2 * 5000));
    Check('Import, feste Größe: zu lang abgelehnt', (EdText(Win.Editor) = Before) and not Win.Editor.Modified and
      (Pos('size of this window is fixed', S) > 0), S);
    S := Import('im-hextext.ths', StringOfChar('4', 2 * 4096));
    Check('Import, feste Größe: passt, mit Frage', (M.MessageCount = 1) and (EdText(Win.Editor) = StringOfChar('D', 4096)), S);
    Win.Editor.Modified := False;
    M.CloseAllChildren;
  finally
    VirtualFree(Buf, 0, MEM_RELEASE);
  end;
  DeleteFile(Src);
end;

type
  TErrorTimer = class
    Count: Integer;
    procedure Tick(Sender: TObject);
  end;

procedure TErrorTimer.Tick(Sender: TObject);
begin
  Inc(Count);
  if Count = 1 then
    raise Exception.Create('the first error');
  TTimer(Sender).Enabled := False;
  if not M.QuietMessages then
    raise Exception.Create('the second error');
end;

{ in a process of its own (see SecondErrorEnds): one error whose message is
  closed, or a second one while it is open }
procedure ErrorChild(ATwo: Boolean);
var
  U: TErrorTimer;
  T: TTimer;
begin
  M.QuietMessages := not ATwo;
  U := TErrorTimer.Create;
  T := TTimer.Create(nil);
  T.Interval := 300;
  T.OnTimer := U.Tick;
  WaitMessages(MaxInt, 4000);
  // still there
  Halt(77);
end;

{ runs this test program once more, with a settings folder of its own; the exit code }
function RunAgain(const AParams: array of string; const AFolder: string = ''): Integer;
var
  P: TProcess;
  i: Integer;
  t: QWord;
begin
  ForceDirectories(Dir + 'fehler');
  P := TProcess.Create(nil);
  try
    P.Executable := ParamStr(0);
    P.Parameters.Add('/U3');
    for i := 0 to High(AParams) do
      P.Parameters.Add(AParams[i]);
    for i := 1 to GetEnvironmentVariableCount do
      if Pos('U3_APP_DATA_PATH=', UpperCase(GetEnvironmentString(i))) <> 1 then
        P.Environment.Add(GetEnvironmentString(i));
    P.Environment.Add('U3_APP_DATA_PATH=' + Dir + 'fehler');
    P.CurrentDirectory := AFolder;
    P.Options := [poNoConsole];
    P.Execute;
    t := GetTickCount64 + 30000;
    while P.Running and (GetTickCount64 < t) do
    begin
      Application.ProcessMessages;
      Sleep(50);
    end;
    if P.Running then
      P.Terminate(99);
    Result := P.ExitCode;
  finally
    P.Free;
  end;
  Application.ProcessMessages;
end;

const
  // exit codes of the second run
  CODE_OWN_WINDOW = 78; // /SECONDSTART: it did not hand over its command line
  CODE_START = 64;      // /STARTERROR: plus what the start left, see StartErrorChild
  LOCKED_NAME = 'gesperrt.bin';
  GOOD_NAME = 'offen.bin';
  START_SCRIPT = 'beimstart.ths';
  START_TEXT = 'script of the start';

{ the second run with a file it cannot open: what works after the start }
procedure StartErrorChild;
var
  Code, i: Integer;
  Status: string;
  Me: TMcpInstance;
begin
  Code := CODE_START;
  // the script that runs at the start tells it a moment later
  WaitMessages(MaxInt, 1500);
  if M.LastMessage = START_TEXT then
  begin
    Inc(Code, 8);
    M.MessageCount := M.MessageCount - 1;
  end;
  // the server for ai tools listens
  Status := SettingsDir + McpStatusFile(GetCurrentProcessId);
  if FileExists(Status) and McpParseStatus(ReadBytes(Status), Me) and (McpPortOwner(Me.Port) = GetCurrentProcessId) then
    Inc(Code, 16);
  if M.AllowDropFiles and Assigned(M.OnDropFiles) then
    Inc(Code, 1);
  for i := 0 to M.ChildCount - 1 do
    if SameText(ExtractFileName(M.ChildAt(i).Editor.FileName), GOOD_NAME) then
      Inc(Code, 2);
  if M.MessageCount = 1 then
    Inc(Code, 4);
  Halt(Code);
end;

// main windows of Tiny Hexer, also those of other programs
function CountMainWindows(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  if GetProp(Wnd, STR_GUID_MAINWND) <> 0 then
    Inc(PInteger(Param)^);
  Result := True;
end;

{ a real second start hands over its command line: names with any letters }
procedure SecondStartHandsOver;

  procedure Opens(const AName: string; ARelative: Boolean);
  var
    Folder, S: string;
    Code: Integer;
  begin
    Folder := Dir + 'Übergabe Ж';
    ForceDirectories(Folder);
    WriteBytes(Folder + '\' + AName, 'x');
    M.LastMessage := '';
    // the program takes files only with an active window, see "Instanz: bereit"
    M.SetFocusedControl(M);
    if ARelative then
      Code := RunAgain(['/SECONDSTART', AName], Folder)
    else
      Code := RunAgain(['/SECONDSTART', Folder + '\' + AName]);
    S := '';
    if M.ActiveChild <> nil then
      S := M.ActiveChild.Editor.FileName;
    Check('Zweiter Start übergibt: ' + AName, (Code = 0) and (M.ChildCount = 1) and SameText(S, Folder + '\' + AName),
      Format('Code %d, %d Fenster, %s %s', [Code, M.ChildCount, S, M.LastMessage]));
    M.CloseAllChildren;
  end;

var
  n, Code: Integer;
  OldNo, OldU3: Boolean;
begin
  n := 0;
  EnumWindows(@CountMainWindows, LPARAM(@n));
  if n <> 1 then
  begin
    WriteLn('OK      Zweiter Start übergibt: ausgelassen, ein anderes Tiny Hexer läuft');
    Exit;
  end;
  OldNo := DEF_FORCENOSETTINGS;
  OldU3 := DEF_U3;
  try
    DEF_U3 := False;
    Opens('normal.bin', False);
    Opens('Größe.bin', False);
    Opens('Жук 日本.bin', False);
    Opens('Größe.bin', True);
    Check('Zweiter Start mit /U3: die laufende Instanz behält ihre Einstellungen', not DEF_U3);
    DEF_FORCENOSETTINGS := False;
    Check('Instanz: /NOSETTINGS einer Übergabe gilt hier nicht', (SendParams('C:\', 'tinyhexer.exe /NOSETTINGS /U3') = ID_SENDPARAMS) and
      not DEF_FORCENOSETTINGS and not DEF_U3);
    Code := RunAgain(['/SECONDSTART', '/NOSETTINGS', DataFile]);
    Check('Zweiter Start mit /NOSETTINGS: eigenes Programmfenster', (Code = CODE_OWN_WINDOW) and (M.ChildCount = 0), IntToStr(Code));
  finally
    DEF_FORCENOSETTINGS := OldNo;
    DEF_U3 := OldU3;
  end;
end;

{ a file or script of the command line with an error: a message, and the rest goes on }
procedure CommandLineGoesOn;
var
  L: TFileStream;
  SL: TStringList;
  P: TProcess;
  Code: Integer;
  LogName: string;
begin
  WriteBytes(Dir + LOCKED_NAME, 'x');
  WriteBytes(Dir + GOOD_NAME, 'x');
  L := TFileStream.Create(Dir + LOCKED_NAME, fmOpenReadWrite or fmShareExclusive);
  SL := TStringList.Create;
  P := TProcess.Create(nil);
  try
    SL.Add(Dir + LOCKED_NAME);
    SL.Add(Dir + GOOD_NAME);
    M.MessageCount := 0;
    M.ProcessParams(SL);
    Check('Befehlszeile: gesperrte Datei gemeldet, die nächste geöffnet', (M.MessageCount = 1) and (M.ChildCount = 1) and
      SameText(M.ActiveChild.Editor.FileName, Dir + GOOD_NAME), Format('%d Meldungen, %d Fenster, %s',
      [M.MessageCount, M.ChildCount, M.LastMessage]));
    M.CloseAllChildren;
    ForceDirectories(RunDir);
    WriteBytes(RunDir + 'mitfehler.ths', 'VAR x BYTE'#13#10'x = 1 / 0'#13#10);
    SL.Clear;
    SL.Add('/S');
    SL.Add(RunDir + 'mitfehler.ths');
    SL.Add(Dir + GOOD_NAME);
    M.MessageCount := 0;
    M.ProcessParams(SL);
    Check('Befehlszeile: Skript mit Fehler gemeldet, die Datei danach geöffnet', (M.MessageCount = 1) and (M.ChildCount = 1) and
      (Pos('Division by zero', M.LastMessage) > 0), Format('%d Meldungen, %d Fenster, %s', [M.MessageCount, M.ChildCount, M.LastMessage]));
    M.CloseAllChildren;
    M.MessageCount := 0;
    SendParams('C:\', 'tinyhexer.exe /P "' + Dir + LOCKED_NAME + '"');
    Application.ProcessMessages;
    Check('Befehlszeile: gesperrte Datei drucken, kein leeres Fenster bleibt', (M.MessageCount = 1) and (M.ChildCount = 0),
      Format('%d Meldungen, %d Fenster, %s', [M.MessageCount, M.ChildCount, M.LastMessage]));
    ForceDirectories(Dir + 'fehler');
    WriteBytes(ScriptsFolder + START_SCRIPT, 'option event, "start"'#13#10'msgbox "' + START_TEXT + '"'#13#10);
    WriteBytes(Dir + 'fehler\settings.json', Format('{"ScriptEvents":{"Files":"%s"},"fmTinyHexer1Main":{"McpEnabled":1,"McpPort":%d}}',
      [START_SCRIPT, 20000 + (GetCurrentProcessId + 7) mod 20000]));
    try
      Code := RunAgain(['/NEWINST', '/STARTERROR', Dir + LOCKED_NAME, Dir + GOOD_NAME]);
    finally
      // not for the next ones that start with this folder
      SysUtils.DeleteFile(Dir + 'fehler\settings.json');
      SysUtils.DeleteFile(ScriptsFolder + START_SCRIPT);
    end;
    Check('Start mit gesperrter Datei: Drag and Drop, nächste Datei, eine Meldung', (Code >= CODE_START) and (Code < CODE_START + 32) and
      (Code and 7 = 7), IntToStr(Code));
    Check('Start mit gesperrter Datei: Skript beim Start läuft', (Code >= CODE_START) and (Code and 8 <> 0), IntToStr(Code));
    Check('Start mit gesperrter Datei: Server für KI-Werkzeuge läuft', (Code >= CODE_START) and (Code and 16 <> 0), IntToStr(Code));

    // a batch ends with its first error
    LogName := Dir + 'Ergebnis-äЖ.log';
    DeleteFile(LogName);
    P.Executable := ExpandFileName(ExeDir + BIN_DIR + 'tinyhexer.exe');
    P.Parameters.Add('/NOSETTINGS');
    P.Parameters.Add('/BATCH');
    P.Parameters.Add(LogName);
    P.Parameters.Add(Dir + LOCKED_NAME);
    P.Execute;
    if not P.WaitOnExit(30000) then
      P.Terminate(99);
    Check('Batch mit gesperrter Datei: Ende mit Code 1 und Protokoll', (P.ExitCode = 1) and FileExists(LogName) and
      (Pos('ERROR', ReadBytes(LogName)) > 0), IntToStr(P.ExitCode));
  finally
    P.Free;
    SL.Free;
    L.Free;
  end;
end;

{ an error while the message of another one is open ends the program: with an exit
  code, and with both in the log }
procedure SecondErrorEnds;

  function Run(const ASwitch: string; out ALog: string): Integer;
  begin
    DeleteFile(Dir + 'fehler\log\tinyhexer.log');
    Result := RunAgain(['/NEWINST', ASwitch]);
    ALog := '';
    if FileExists(Dir + 'fehler\log\tinyhexer.log') then
      ALog := ReadBytes(Dir + 'fehler\log\tinyhexer.log');
  end;

var
  Log: string;
  Code: Integer;
begin
  Code := Run('/ERRORONCE', Log);
  Check('Ein Fehler: das Programm läuft weiter', (Code = 77) and (Pos('the first error', Log) > 0), IntToStr(Code));
  Code := Run('/ERRORTWICE', Log);
  Check('Zweiter Fehler bei offener Meldung: Ende mit Code, beide im Protokoll', (Code = 3) and
    (Pos('the first error', Log) > 0) and (Pos('the second error', Log) > 0), IntToStr(Code));
end;

{ the tools of the ai server that save, close, read bytes, search
  texts and read the help and the log }
procedure FileToolsOfMcp;
var
  Tools: TTHMcpTools;
  Args: TJSONObject;
  Failed: Boolean;
  Folder, F, F2, S: string;
  C: TfmChild;
  Old: TPermitAsk;
  Count, i: Integer;

  // the answer, or what was raised
  function Call(const Name: string; const Params: array of const): string;
  var
    i: Integer;
  begin
    AskedAll := '';
    AskedText := '';
    Args.Clear;
    i := 0;
    while i < High(Params) do
    begin
      case Params[i + 1].VType of
        vtInteger: Args.Add(string(Params[i].VAnsiString), Params[i + 1].VInteger);
        vtInt64: Args.Add(string(Params[i].VAnsiString), Params[i + 1].VInt64^);
        vtBoolean: Args.Add(string(Params[i].VAnsiString), Params[i + 1].VBoolean);
        vtAnsiString: Args.Add(string(Params[i].VAnsiString), string(Params[i + 1].VAnsiString));
      else
        raise Exception.Create('type');
      end;
      Inc(i, 2);
    end;
    try
      Result := Tools.CallTool(Name, Args, Failed);
    except
      on E: Exception do
      begin
        Failed := True;
        Result := E.Message;
      end;
    end;
    Application.ProcessMessages;
  end;

  procedure Change(AValue: Byte);
  begin
    C.Editor.Data[0] := AValue;
    C.Editor.Modified := True;
  end;

  function Lines(const AText: string): Integer;
  var
    L: TStringList;
  begin
    L := TStringList.Create;
    try
      L.Text := AText;
      Result := L.Count;
    finally
      L.Free;
    end;
  end;

begin
  fmTinyHexer1Main := M;
  M.CloseAllChildren;
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'th-mcp-files\';
  ForceDirectories(Folder);
  F := Folder + 'a.bin';
  F2 := Folder + 'b.bin';
  DeleteFile(F2);
  WriteBytes(F, 'ABCD');
  Old := PermitAsk;
  Tools := TTHMcpTools.Create;
  Args := TJSONObject.Create;
  try
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
    // save
    M.NewEditorWindow('', True);
    C := M.ActiveChild;
    C.Editor.AsText := 'new';
    S := Call('save', []);
    Check('KI, save: Fenster ohne Datei', Failed and (Pos('use save_as', S) > 0), S);
    C.Editor.Modified := False;
    C.Close;
    Application.ProcessMessages;
    M.OpenEditor(F, False);
    C := M.ActiveChild;
    S := Call('save', []);
    Check('KI, save: nichts geändert', not Failed and (Pos('no changes to save', S) > 0) and (AskedAll = ''), S);
    Change(Ord('1'));
    C.ReadOnlyView := True;
    S := Call('save', []);
    Check('KI, save: nur lesen', Failed and (Pos('read-only', S) > 0) and (ReadBytes(F) = 'ABCD'), S);
    C.ReadOnlyView := False;
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AskTest;
    S := Call('save', []);
    Check('KI, save: abgelehnt', Failed and (Pos(F, AskedText) > 0) and (ReadBytes(F) = 'ABCD') and
      C.Editor.Modified, S + ' / ' + AskedText);
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
    S := Call('save', []);
    Check('KI, save: erlaubt', not Failed and (ReadBytes(F) = '1BCD') and not C.Editor.Modified and
      (Pos('(4 bytes)', S) > 0), S);

    // save_as
    S := Call('save_as', []);
    Check('KI, save_as: ohne Pfad', Failed and (Pos('path missing', S) > 0), S);
    S := Call('save_as', ['path', Folder + 'none\x.bin']);
    Check('KI, save_as: Ordner fehlt', Failed and (Pos('folder does not exist', S) > 0) and
      not DirectoryExists(Folder + 'none'), S);
    S := Call('save_as', ['path', ExcludeTrailingPathDelimiter(Folder)]);
    Check('KI, save_as: Pfad ist ein Ordner', Failed and (Pos('path is a folder', S) > 0), S);
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AskTest;
    S := Call('save_as', ['path', F2]);
    Check('KI, save_as: abgelehnt', Failed and not FileExists(F2) and AnsiSameText(C.Editor.FileName, F),
      S + ' / ' + AskedText);
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
    Count := AskedCount;
    S := Call('save_as', ['path', F2]);
    Check('KI, save_as: neue Datei', not Failed and (ReadBytes(F2) = '1BCD') and (Pos('overwritten', S) = 0) and
      AnsiSameText(C.Editor.FileName, F2) and (AskedCount = Count + 1), S + ' / ' + AskedAll);
    WriteBytes(F, 'WXYZ');
    SysUtils.DeleteFile(C.Editor.BackupName(F));
    Count := AskedCount;
    S := Call('save_as', ['path', F]);
    Check('KI, save_as: vorhandene Datei', not Failed and (ReadBytes(F) = '1BCD') and
      (Pos('the file existed and was overwritten', S) > 0) and (AskedCount = Count + 1), S + ' / ' + AskedAll);
    if C.Editor.BackupName(F) <> '' then
      Check('KI, save_as: Sicherung in Frage und Antwort', (ReadBytes(C.Editor.BackupName(F)) = 'WXYZ') and
        (Pos(C.Editor.BackupName(F), AskedAll) > 0) and (Pos(C.Editor.BackupName(F), S) > 0), S + ' / ' + AskedAll)
    else
      Check('KI, save_as: ohne Sicherung', Pos('backup', S) = 0, S);

    // close
    Change(Ord('2'));
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AskTest;
    S := Call('close', []);
    Check('KI, close: geändert, abgelehnt', Failed and (M.EditorChildCount = 1) and C.Editor.Modified and
      (Pos('unsaved changes', AskedText) > 0), S + ' / ' + AskedText);
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
    M.MessageCount := 0;
    S := Call('close', []);
    Check('KI, close: geändert, erlaubt, ohne zweite Frage', not Failed and (M.EditorChildCount = 0) and
      (M.MessageCount = 0) and (ReadBytes(F) = '1BCD'), S);
    M.OpenEditor(F, False);
    S := Call('close', []);
    Check('KI, close: ohne Änderung keine Frage', not Failed and (M.EditorChildCount = 0) and (AskedAll = ''),
      S + ' / ' + AskedAll);

    // read_bytes
    M.NewEditorWindow('', True);
    C := M.ActiveChild;
    SetLength(S, 70000);
    for i := 1 to Length(S) do
      S[i] := Chr(i and $FF);
    C.Editor.AsText := S;
    C.Editor.Modified := False;
    S := Call('read_bytes', ['offset', 1, 'length', 3, 'format', 'hex']);
    Check('KI, read_bytes: hex', not Failed and (S = '020304'), S);
    S := Call('read_bytes', ['offset', 69998, 'length', 5, 'format', 'hex']);
    Check('KI, read_bytes: über das Ende', not Failed and (Pos('6F70', S) = 1) and
      (Pos('(end of data, 2 bytes read)', S) > 0), S);
    S := Call('read_bytes', ['offset', 70000, 'format', 'hex']);
    Check('KI, read_bytes: am Ende', not Failed and (Pos('(end of data, 0 bytes read)', S) > 0), S);
    S := Call('read_bytes', ['offset', 70001]);
    Check('KI, read_bytes: hinter dem Ende', Failed and (Pos('beyond the end', S) > 0), S);
    S := Call('read_bytes', ['offset', -1]);
    Check('KI, read_bytes: negativ', Failed and (Pos('must not be negative', S) > 0), S);
    S := Call('read_bytes', ['length', 65537]);
    Check('KI, read_bytes: zu viel', Failed and (Pos('length must be', S) > 0), S);
    S := Call('read_bytes', ['length', -1]);
    Check('KI, read_bytes: negative Länge', Failed and (Pos('length must be', S) > 0), S);
    S := Call('read_bytes', ['length', 65536, 'format', 'hex']);
    Check('KI, read_bytes: das Meiste', not Failed and (Length(S) = 131072), IntToStr(Length(S)));
    S := Call('read_bytes', []);
    Check('KI, read_bytes: 256 Bytes als Zeilen', not Failed and (Lines(S) = 16), S);

    // extract_strings: 100 texts of 1000 characters are too much for one answer
    S := '';
    for i := 1 to 100 do
      S := S + StringOfChar(Chr(Ord('a') + i mod 26), 1000) + #0;
    C.Editor.AsText := S;
    C.Editor.Modified := False;
    S := Call('extract_strings', ['charset', 'ascii']);
    Check('KI, extract_strings: gekürzt', not Failed and (Pos('65 text(s) (stopped, go on with from = ' +
      IntToStr(65 * 1001 - 1), S) = 1) and (Lines(S) = 66), Copy(S, 1, 100));
    S := Call('extract_strings', ['charset', 'ascii', 'from', 65 * 1001 - 1]);
    Check('KI, extract_strings: der Rest', not Failed and (Pos('35 text(s):', S) = 1), Copy(S, 1, 100));
    S := Call('extract_strings', ['charset', 'ascii', 'maxResults', 2]);
    Check('KI, extract_strings: höchstens zwei', not Failed and (Pos('2 text(s) (stopped', S) = 1), Copy(S, 1, 100));
    S := Call('extract_strings', ['from', C.Editor.DataSize + 1]);
    Check('KI, extract_strings: hinter dem Ende', Failed and (Pos('is not in the data', S) > 0), S);
    S := Call('extract_strings', ['charset', 'klingon']);
    Check('KI, extract_strings: Zeichensatz', Failed and (Pos('Unknown character set', S) > 0), S);
    S := Call('extract_strings', ['charset', 'ascii', 'minLength', 2000]);
    Check('KI, extract_strings: nichts', not Failed and (S = 'Not found'), S);

    // script_help
    S := Call('script_help', []);
    Check('KI, script_help: Übersicht', not Failed and (Length(S) > 500), Copy(S, 1, 100));
    S := Call('script_help', ['topic', 'funcs', 'find', 'textreplace']);
    Check('KI, script_help: Wort', not Failed and (Pos('textreplace', LowerCase(S)) > 0) and (Length(S) < 5000),
      Copy(S, 1, 100));
    S := Call('script_help', ['topic', 'funcs', 'find', 'nosuchword']);
    Check('KI, script_help: kein Treffer', Pos('Nothing found for', S) > 0, Copy(S, 1, 100));
    S := Call('script_help', ['topic', 'nosuchtopic']);
    Check('KI, script_help: unbekannt', Failed and (Pos('Unknown topic', S) > 0), S);
    S := Call('script_help', ['topic', '..\version']);
    Check('KI, script_help: kein Pfad', Failed and (Pos('Unknown topic', S) > 0), S);

    // read_log
    S := Call('read_log', ['level', 'nosuchlevel']);
    Check('KI, read_log: unbekannte Stufe', Failed and (Pos('Unknown level', S) > 0), S);
    LogSetLevel('X2Test', llInfo); // from WARN on without it
    Log(llWarn, 'X2Test', 'entry 1');
    Log(llInfo, 'X2Test', 'entry 2');
    Log(llWarn, 'X2Test', 'entry 3');
    S := Call('read_log', ['category', 'X2Test']);
    Check('KI, read_log: Bereich', not Failed and (Lines(S) = 3), S);
    S := Call('read_log', ['category', 'X2Test', 'level', 'WARN']);
    Check('KI, read_log: Stufe', not Failed and (Lines(S) = 2) and (Pos('entry 2', S) = 0), S);
    S := Call('read_log', ['category', 'X2Test', 'count', 1]);
    Check('KI, read_log: Anzahl', not Failed and (Lines(S) = 1) and (Pos('entry 3', S) > 0), S);
    LogResetLevel('X2Test');
    S := Call('read_log', ['category', 'X2None']);
    Check('KI, read_log: nichts', not Failed and (S = 'No entries.'), S);
  finally
    PermitAsk := Old;
    Args.Free;
    Tools.Free;
  end;
  for i := 0 to M.ChildCount - 1 do
    M.ChildAt(i).Editor.Modified := False;
  M.CloseAllChildren;
end;

{ a script runs in a window whose data cannot be changed. it may show
  something and read, writing is refused }
procedure ScriptInReadOnlyView;
const
  READ = 'var f file, b byte'#13#10'let f = fileopen("::current", "r")'#13#10 +
    'fileread f, b'#13#10'msgbox ("first "+dec(b))';
  PUT = 'var f file, t text'#13#10'let f = fileopen("::current", "w")'#13#10 +
    'let t = "X"'#13#10'filewrite f, t'#13#10'msgbox "written"';
var
  S: string;
begin
  M.CloseAllChildren;
  M.NewEditorWindow('', False);
  M.ActiveEditor.AsText := 'ABC';
  M.ActiveEditor.ReadOnlyView := True;
  S := RunScriptE('msgbox "ran"');
  Check('Skript läuft bei nur lesen', S = 'ran', S);
  S := RunScriptE(READ);
  Check('Skript liest bei nur lesen', S = 'first 65', S);
  S := RunScriptE(PUT);
  Check('Skript schreibt nicht bei nur lesen', (S <> '') and (S <> 'written') and
    (M.ActiveEditor.AsText = 'ABC'), S);
  M.ActiveEditor.ReadOnlyView := False;
  S := RunScriptE(PUT);
  Check('sonst schreibt es', (S = 'written') and (M.ActiveEditor.AsText = 'XBC'), S);
  M.ActiveEditor.Modified := False;
end;

{ a script of /s that is really in the scripts folder is an own one }
procedure OwnScriptAndFolders;

  function Put(const AName: string): string;
  begin
    AskedAll := '';
    Result := RunScriptE('var f file, t text'#13#10'let f = fileopen("' +
      StringReplace(AName, '\', '\\', [rfReplaceAll]) + '", "c")'#13#10 +
      'let t = "X"'#13#10'filewrite f, t'#13#10'fileclose f'#13#10'msgbox "written"');
  end;

var
  S: string;
begin
  S := Put(ScriptsFolder + 'th5d.txt');
  Check('5d: eigenes Skript schreibt in den Skriptordner', (S = 'written') and
    (AskedAll = '') and FileExists(ScriptsFolder + 'th5d.txt'), S + AskedAll);
  DeleteFile(ScriptsFolder + 'th5d.txt');
  S := Put(ExeDir + 'th5d.txt');
  Check('5d: im Programmordner fragt es', (S = 'written') and
    (Pos('th5d.txt', AskedAll) > 0), S + AskedAll);
  DeleteFile(ExeDir + 'th5d.txt');
end;

{ a script of an ai tool runs in the editor that was named, also while no
  editor can get the focus. minimized: as if another program were in front }
procedure CurrentWithoutFocus;
const
  WHERE = 'var f file'#13#10'let f = fileopen("::current")'#13#10 +
    'msgbox ("at "+text(filegetprop(f, "selstart")))';
  PUT = 'var f file, t text'#13#10'let f = fileopen("::current", "w")'#13#10 +
    'let t = "X"'#13#10'filewrite f, t';
var
  Tools: TTHMcpTools;
  Failed: Boolean;
  E: array[1..3] of TTHHexEditorEx;
  C: TfmChild;
  i, k: Integer;
  S, Got, Want: string;

  function Run(AEditor: Integer; const AScript: string): string;
  var
    Args: TJSONObject;
  begin
    Args := TJSONObject.Create;
    try
      Args.Add('editor', TfmChild(E[AEditor].Owner).Number);
      Args.Add('script', AScript);
      Result := Tools.CallTool('run_script', Args, Failed);
      if Failed then
        Result := 'failed: ' + Result;
    finally
      Args.Free;
    end;
  end;

begin
  M.CloseAllChildren;
  Tools := TTHMcpTools.Create;
  try
    M.NewEditorWindow('', False);
    E[1] := M.ActiveEditor;
    ShowWindow(M.Handle, SW_SHOWMINNOACTIVE);
    for i := 2 to 3 do
    begin
      M.NewEditorWindow('', False);
      E[i] := M.ActiveEditor;
      Check('neues Fenster ist das aktuelle', (E[i] <> E[1]) and
        (M.tcWindows.Tabs.Objects[M.tcWindows.TabIndex] = CurrentHChild), IntToStr(i));
    end;
    Got := '';
    for i := 1 to 3 do
    begin
      E[i].AsText := '0123456789ABCDEF';
      E[i].SelStart := i;
      E[i].SelEnd := i;
    end;
    for k := 1 to 6 do
    begin
      i := k;
      if i > 3 then
        i := 7 - i;
      S := Run(i, WHERE);
      if Pos('at 0x' + IntToHex(i, 8), S) = 0 then
        Got := Got + IntToStr(i) + ': ' + S + '; ';
    end;
    Check('::current ist der genannte Editor', Got = '', Got);
    Got := '';
    Want := '';
    for i := 1 to 3 do
    begin
      S := Run(i, '!CMD.EditSelectAll');
      for k := 1 to 3 do
      begin
        Got := Got + IntToStr(E[k].SelCount) + ' ';
        if k <= i then
          Want := Want + '16 '
        else
          Want := Want + '1 ';
      end;
    end;
    Check('!CMD trifft den genannten Editor', Got = Want, Got + S);
    Got := '';
    for i := 1 to 3 do
    begin
      S := Run(i, PUT);
      for k := 1 to 3 do
        Got := Got + Copy(E[k].AsText, 1, 1);
    end;
    Check('Schreiben trifft den genannten Editor', Got = 'X00XX0XXX', Got + S);
    C := TfmChild(E[3].Owner);
    C.Editor.Modified := False;
    C.Close;
    Application.ProcessMessages;
    Check('nach dem Schließen ist ein anderes aktuell', HasCurrentHChild and
      (CurrentHChild = M.ActiveMDIChild), '');
  finally
    Tools.Free;
    ShowWindow(M.Handle, SW_SHOWNOACTIVATE);
    for i := 0 to M.EditorChildCount - 1 do
      M.EditorChildren(i).Editor.Modified := False;
    M.CloseAllChildren;
  end;
end;

{ "Goto" with a script argument; result = text of an exception or '' }
function GotoText(const AText: string): string;
begin
  M.AddScriptArg(AText);
  Result := Catch(M.acEditGoto);
end;

type
  TEditorHack = class(TTHHexEditorEx);

function CalcVisible: Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to Screen.FormCount - 1 do
    if (Screen.Forms[i] is TdlgCalc) and Screen.Forms[i].Visible then
      Exit(True);
end;

procedure SetType(AVE: TfmEditValue; const AName: string);
begin
  AVE.cbDataType.ItemIndex := AVE.cbDataType.Items.IndexOf(AName);
  AVE.cbDataTypeClick(nil);
  Application.ProcessMessages;
end;

{ values set in the value editor are part of a macro, whatever number type and byte order they had }
// the value editor: another number base keeps a changed value, << goes back at the end
procedure CheckValueSteps(M: TfmTinyHexer1Main; VE: TfmEditValue);
var
  Base: Integer;
  E: TTHHexEditorEx;
begin
  M.CloseAllChildren;
  M.NewEditorWindow('', True);
  E := M.ActiveEditor;
  E.InsertBuffer('0123456789', 10, 0, 'Test');
  Base := VE.cbBase.ItemIndex;
  E.SelStart := 0;
  VE.cbBase.ItemIndex := 1;
  SetType(VE, FindDataType('u8').Name);
  VE.UpdateData(True);
  VE.cbBaseClick(nil);
  Check('Werteditor: andere Basis, nichts zu übernehmen', not VE.btnApply.Enabled);
  VE.cbBase.ItemIndex := 1;
  VE.cbBaseClick(nil);
  VE.edValue.Text := '200';
  VE.cbBase.ItemIndex := 2;
  VE.cbBaseClick(nil);
  Check('Werteditor: andere Basis, der geänderte Wert lässt sich übernehmen', VE.btnApply.Enabled and
    (Pos('C8', UpperCase(VE.edValue.Text)) > 0), VE.edValue.Text);
  VE.btnApplyClick(nil);
  Check('Werteditor: übernommen', (E.Data[0] = 200) and (E.Data[1] = Ord('1')) and (E.DataSize = 10));
  SetType(VE, FindDataType('u32').Name);
  E.SelStart := 0;
  VE.UpdateData(True);
  VE.btnPlusClick(nil);
  VE.btnPlusClick(nil);
  Check('Werteditor: zwei Bytes vor dem Ende', (E.SelStart = 8) and not VE.edValue.Enabled, IntToStr(E.SelStart));
  VE.btnMinusClick(nil);
  Check('Werteditor: << geht auch am Ende zurück', E.SelStart = 4, IntToStr(E.SelStart));
  VE.cbBase.ItemIndex := Base;
  VE.cbBaseClick(nil);
  E.Modified := False;
  M.CloseAllChildren;
end;

// many tabs: the scroll arrows of windows are not over the buttons of a maximized window
procedure CheckBarButtons(M: TfmTinyHexer1Main; const Dir: string);
const
  COUNT = 40;
var
  i: Integer;
  R, Before: TRect;
  P: TPoint;
  W: HWND;
begin
  M.CloseAllChildren;
  WriteBytes(Dir + 'leiste.bin', 'x');
  M.OpenFile(Dir + 'leiste.bin');
  M.ActiveChild.WindowState := wsMaximized;
  WaitMessages(MaxInt, 300);
  Before := M.tcWindows.SysButtonRect(2);
  Windows.GetClientRect(M.tcWindows.TabsHandle, R);
  Check('Fensterleiste: Knöpfe ganz rechts', Before.Right = R.Right);
  for i := 1 to COUNT do
  begin
    WriteBytes(Dir + Format('leiste_%.2d.bin', [i]), 'x');
    M.OpenFile(Dir + Format('leiste_%.2d.bin', [i]));
  end;
  M.ActiveChild.WindowState := wsMaximized;
  WaitMessages(MaxInt, 300);
  W := FindWindowEx(M.tcWindows.TabsHandle, 0, 'msctls_updown32', nil);
  Check('Fensterleiste: Rollpfeile', (M.tcWindows.MaxChild <> 0) and (W <> 0) and IsWindowVisible(W));
  for i := 1 to 2 do
    if M.tcWindows.HasSysButton(i) then
    begin
      R := M.tcWindows.SysButtonRect(i);
      P := Point(R.Right - 1, (R.Top + R.Bottom) div 2);
      Check(Format('Fensterleiste: Knopf %d neben den Rollpfeilen', [i]), (R.Right < Before.Right) and
        (ChildWindowFromPoint(M.tcWindows.TabsHandle, P) = M.tcWindows.TabsHandle) and (M.tcWindows.SysButtonAt(P.X, P.Y) = i),
        Format('%d-%d', [R.Left, R.Right]));
    end;
  R := M.tcWindows.ButtonRect(SendMessage(M.tcWindows.TabsHandle, TCM_GETCURSEL, 0, 0), tbClose);
  Check('Fensterleiste: das Kreuz des letzten Reiters ist frei', (R.Left > 0) and (M.tcWindows.SysButtonAt(R.Right - 1, R.Top) = 0) and
    (M.tcWindows.ButtonAt(R.Left + 1, R.Top + 1, i) = tbClose), Format('%d-%d', [R.Left, R.Right]));
  SendMessage(M.tcWindows.TabsHandle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(P.X, P.Y));
  WaitMessages(MaxInt, 300);
  Check('Fensterleiste: Klick stellt das Fenster wieder her', M.ActiveChild.WindowState = wsNormal);
  M.ActiveChild.WindowState := wsMaximized;
  M.CloseAllChildren;
  M.OpenFile(Dir + 'leiste.bin');
  M.ActiveChild.WindowState := wsMaximized;
  WaitMessages(MaxInt, 300);
  R := M.tcWindows.SysButtonRect(2);
  Check('Fensterleiste: ohne Rollpfeile wieder ganz rechts', R.Right = Before.Right);
  M.ActiveChild.WindowState := wsNormal;
  M.CloseAllChildren;
  DeleteFile(Dir + 'leiste.bin');
  for i := 1 to COUNT do
    DeleteFile(Dir + Format('leiste_%.2d.bin', [i]));
end;

// the picture that is saved is the one of the file in front, also right after it came there
procedure CheckMapOfFront(M: TfmTinyHexer1Main; const Dir: string);
var
  S: string;
  Old: TPermitAsk;

  function Png: RawByteString;
  begin
    DeleteFile(Dir + 'vorn.png');
    Old := PermitAsk;
    PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
    try
      S := RunScriptE('!CMD.FileMap.SavePng ''' + Dir + 'vorn.png''');
    finally
      PermitAsk := Old;
    end;
    Result := '';
    if FileExists(Dir + 'vorn.png') then
      Result := ReadBytes(Dir + 'vorn.png');
  end;

var
  A, B, Early: RawByteString;
  F, ChildA: TForm;
  WasVisible: Boolean;
begin
  M.CloseAllChildren;
  WriteBytes(Dir + 'vorn_a.bin', StringOfChar(#0, 2500) + StringOfChar(#$FF, 2500));
  WriteBytes(Dir + 'vorn_b.bin', StringOfChar(#$FF, 2500) + StringOfChar(#0, 2500));
  M.OpenFile(Dir + 'vorn_a.bin');
  ChildA := M.ActiveChild;
  WasVisible := False;
  if TfmFileMap.IsMade then
  begin
    TfmFileMap.GetWindow(F);
    WasVisible := F.Visible;
  end;
  RunScript('!CMD.ToolsFileMap 1');
  TfmFileMap.GetWindow(F);
  WaitMessages(MaxInt, 800);
  A := Png;
  M.OpenFile(Dir + 'vorn_b.bin');
  Early := Png;
  WaitMessages(MaxInt, 800);
  B := Png;
  Check('Dateibild: zwei verschiedene Bilder', (A <> '') and (B <> '') and (A <> B),
    Format('%d %d ', [Length(A), Length(B)]) + S);
  Check('Dateibild: gleich nach dem Öffnen das der Datei vorn', Early = B);
  F.Hide;
  ChildA.BringToFront;
  WaitMessages(MaxInt, 800);
  Check('Dateibild: ausgeblendet das der Datei vorn', (M.ActiveChild = ChildA) and (Png = A));
  F.Visible := WasVisible;
  M.CloseAllChildren;
  for Early in TStringArray.Create('vorn_a.bin', 'vorn_b.bin', 'vorn.png') do
    DeleteFile(Dir + Early);
end;

procedure CheckValueRecording(M: TfmTinyHexer1Main; VE: TfmEditValue);
const
  START = '0123456789ABCDEF';
var
  L: TStringList;
  FileName, S, Last: string;
  Ins: Boolean;
  Undos: Integer;

  procedure Open;
  begin
    WriteBytes(FileName, START);
    M.OpenFile(FileName);
    M.ActiveEditor.InsertMode := Ins;
  end;

  procedure Close;
  begin
    M.ActiveEditor.Modified := False;
    M.CloseAllChildren;
    Application.ProcessMessages;
  end;

  // a value and a key of the edit field
  procedure Enter(APos: Int64; const AType, AValue: string; AKey: Word);
  begin
    if APos >= 0 then
      M.ActiveEditor.Seek(APos, soFromBeginning);
    SetType(VE, AType);
    VE.UpdateData(True);
    VE.edValue.Text := AValue;
    if AKey = 0 then
      VE.btnApplyClick(nil)
    else
      VE.edValueKeyDown(VE.edValue, AKey, []);
    Application.ProcessMessages;
  end;

  function State: string;
  var
    i: Integer;
  begin
    with M.ActiveEditor do
    begin
      Result := StrToHexDump(EdText(M.ActiveEditor)) + ' ' + IntToStr(GetCursorPos) + ' ';
      for i := 0 to DataSize - 1 do
        Result := Result + BoolToStr(ByteChanged[i], '1', '0');
    end;
  end;

begin
  FileName := GetTempDir + 'th_werte.bin';
  L := TStringList.Create;
  try
    M.CloseAllChildren;
    for Ins := False to True do
    begin
      Open;
      M.acMacroRecordRelative.Execute;
      Enter(2, '+ WORD (16 bits)', '102', VK_RETURN);
      Enter(4, '+ BYTE (8 bits)', 'C8', VK_DOWN);
      Enter(-1, '+ BYTE (8 bits)', '0', VK_DOWN);
      VE.cbBigEndian.Checked := True;
      VE.cbBigEndianClick(nil);
      Enter(8, '+ WORD (16 bits)', '102', 0);
      VE.cbBigEndian.Checked := False;
      VE.cbBigEndianClick(nil);
      M.ActiveEditor.Seek(1, soFromBeginning);
      SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord('x'), 0);
      WaitMessages(MaxInt, 20);
      StopMacro(L);
      S := State;
      Undos := 0;
      while M.ActiveEditor.CanUndo do
      begin
        M.ActiveEditor.Undo;
        Inc(Undos);
      end;
      Last := EdText(M.ActiveEditor);
      Close;
      Check('Werteditor aufnehmen: jeder Wert ein Schritt', (Last = START) and (Undos = 4), Last + ' ' + IntToStr(Undos));
      Check('Werteditor aufnehmen: vier Werte', Length(L.Text) - Length(StringReplace(L.Text, 'EditReplaceBytes', '',
        [rfReplaceAll])) = 4 * Length('EditReplaceBytes'), L.Text);
      Open;
      RunScript(L.Text);
      Check('Werteditor aufnehmen: abgespielt das Gleiche', State = S, State + ' / ' + S + ' ' + L.Text);
      Close;
    end;

    Ins := False;
    Open;
    Last := EdText(M.ActiveEditor);
    RunScript('!CMD.EditReplaceBytes 0x0E, ''41 00''');
    Check('EditReplaceBytes: bis ans Ende', EdText(M.ActiveEditor) = Copy(Last, 1, 14) + 'A'#0, EdText(M.ActiveEditor));
    Last := EdText(M.ActiveEditor);
    S := RunScriptE('!CMD.EditReplaceBytes 15, ''41 42''');
    Check('EditReplaceBytes: nicht über das Ende', (Pos('no 2 bytes', S) > 0) and (EdText(M.ActiveEditor) = Last), S);
    S := RunScriptE('!CMD.EditReplaceBytes 1, ''4''');
    Check('EditReplaceBytes: halbes Byte', (Pos('Hex bytes', S) > 0) and (EdText(M.ActiveEditor) = Last), S);
    S := RunScriptE('!CMD.EditReplaceBytes 1');
    Check('EditReplaceBytes: ohne Daten', (Pos('needs a position', S) > 0) and (EdText(M.ActiveEditor) = Last), S);
    M.ActiveEditor.ReadOnlyView := True;
    S := RunScriptE('!CMD.EditReplaceBytes 1, ''41''');
    Check('EditReplaceBytes: nicht bei „No editing“', (S <> '') and (EdText(M.ActiveEditor) = Last), S);
    M.ActiveEditor.ReadOnlyView := False;
    Close;
  finally
    L.Free;
    DeleteFile(FileName);
  end;
end;



begin
  // started by SecondStartHandsOver, but nothing was handed over
  if FindCmdLineSwitch('SECONDSTART') then
    Halt(CODE_OWN_WINDOW);
  Dir := GetEnvironmentVariable('U3_APP_DATA_PATH');
  if (Dir = '') or not FindCmdLineSwitch('U3', ['/'], True) then
  begin
    WriteLn('Aufruf: testorig /U3 mit U3_APP_DATA_PATH = Arbeitsordner');
    Halt(2);
  end;
  Dir := IncludeTrailingPathDelimiter(Dir);
  ForceDirectories(Dir);
  // that of a child with /STARTERROR is made by CommandLineGoesOn
  if not FindCmdLineSwitch('STARTERROR') then
    DeleteFile(Dir + 'settings.json');
  DeleteFile(Dir + 'settings.json.broken');
  DataFile := Dir + 'daten.bin';
  DeleteFile(DataFile + '.bak');
  SetLength(Data, 256);
  for I := 1 to 256 do
    Data[I] := AnsiChar(I - 1);
  WriteBytes(DataFile, Data);

  ExeDir := ExtractFilePath(ParamStr(0));
  // more than 16 scripts for the scripts menu
  ForceDirectories(ExeDir + 'scripts');
  // not in a child of the tests: the files are in use then
  if not FindCmdLineSwitch('ERRORONCE') and not FindCmdLineSwitch('ERRORTWICE') and
    not FindCmdLineSwitch('STARTERROR') then
    ClearScripts;
  for I := 1 to 20 do
    WriteBytes(ExeDir + 'scripts\probe' + Format('%.2d', [I]) + '.ths',
      '= probe script ' + Format('%.2d', [I]) + #13#10);

  InitStuff;
  Application.Initialize;
  Application.MainFormOnTaskBar := True;
  // as in the program: the parts windows draws itself follow the theme
  InstallThemeEngine;
  InstallModalHook;
  ForeignClip := TForeignClip.Create;
  SetDialogAnswer('TdlgPasteFormat', ForeignClip.Answer);
  Application.CreateForm(TfmTinyHexer1Main, M);
  M.Show;
  Application.ProcessMessages;
  if FindCmdLineSwitch('ERRORONCE') or FindCmdLineSwitch('ERRORTWICE') then
    ErrorChild(FindCmdLineSwitch('ERRORTWICE'));
  if FindCmdLineSwitch('STARTERROR') then
    StartErrorChild;
  // watching the files on disk on (default off, read from the settings at
  // start)
  DEF_WATCHFILECHANGES := True;

  // start: without files an empty window in insert mode
  Check('Start: leeres Fenster', (M.ChildCount = 1) and (M.ActiveChild <> nil) and
    M.ActiveChild.Editor.InsertMode, IntToStr(M.ChildCount));
  Check('Start: Werkzeugfenster aus', not M.acToolsValueEditor.Checked and
    not M.acToolsPosList.Checked);
  M.CloseAllChildren;
  Application.ProcessMessages;
  Check('Schließen: Fenster weg', (M.ChildCount = 0) and (Screen.FormCount = 1),
    Format('%d Kinder, %d Formulare, %d Reiter', [M.ChildCount, Screen.FormCount, M.tcWindows.Tabs.Count]) + ' Reiterleiste ' + BoolToStr(M.tcWindows.Visible, True) + ' AppClosing ' + BoolToStr(GlobalAppClosing, True));

  // command line
  SL := TStringList.Create;
  try
    SL.Add('/n');
    M.ProcessParams(SL);
    Check('Befehlszeile: /N ohne leeres Fenster', M.ChildCount = 0, IntToStr(M.ChildCount));
    SL.Clear;
    SL.Add(Dir + 'gibtsnicht.bin');
    SL.Add('/foo');
    M.ProcessParams(SL);
    Check('Befehlszeile: Unbekanntes still, leeres Fenster', M.ChildCount = 1, IntToStr(M.ChildCount));
    M.CloseAllChildren;
    SL.Clear;
    SL.Add(DataFile);
    M.ProcessParams(SL);
    Check('Befehlszeile: Datei geöffnet', (M.ChildCount = 1) and
      (M.ActiveChild.Editor.DataSize = 256), IntToStr(M.ChildCount));
    M.CloseAllChildren;
    ForceDirectories(RunDir);
    WriteBytes(RunDir + 'param.ths', 'VAR t TEXT'#13#10 +
      't = TEXT(PARAM_COUNT) + ''|'' + PARAMS(0) + ''|'' + PARAMS(1)'#13#10 + 'MSGBOX t'#13#10);
    SL.Clear;
    SL.Add('/SP');
    SL.Add('eins');
    SL.Add('/sp');
    SL.Add('''zwei drei''');
    SL.Add('/S');
    SL.Add(RunDir + 'param.ths');
    SL.Add('/S');
    SL.Add(Dir + 'gibtsnicht.ths');
    SL.Add('/N');
    M.MessageCount := 0;
    try
      M.ProcessParams(SL);
    except
      on Ex: Exception do
        Check('Befehlszeile: Skript ohne Ausnahme', False, Ex.ClassName + ': ' + Ex.Message);
    end;
    Check('Befehlszeile: Skript mit Parametern', (M.MessageCount = 1) and
      (M.LastMessage = '0x02|eins|zwei drei'), IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    SL.Clear;
    SL.Add('/newinst');
    SL.Add('/N');
    DEF_FORCENEWINST := False;
    M.ProcessParams(SL);
    Check('Befehlszeile: /NEWINST ändert die Einstellung nicht', not DEF_FORCENEWINST);

    // the start with a relative name: the list of recent files needs the folder
    WriteBytes(Dir + 'start_relativ.bin', 'relativ');
    SL.Clear;
    SL.Add('start_relativ.bin');
    OldDir := GetCurrentDir;
    SetCurrentDir(Dir);
    try
      M.ProcessParams(SL);
    finally
      SetCurrentDir(OldDir);
    end;
    Check('Befehlszeile: relativer Name mit Ordner', (M.ActiveChild <> nil) and
      SameText(M.ActiveChild.Editor.FileName, Dir + 'start_relativ.bin'), M.ActiveChild.Editor.FileName);
    M.CloseAllChildren;
    // also a stream of a file
    WriteBytes(Dir + 'start_relativ.bin:strom', 'im Strom');
    SL[0] := 'start_relativ.bin:strom';
    SetCurrentDir(Dir);
    try
      M.ProcessParams(SL);
    finally
      SetCurrentDir(OldDir);
    end;
    Check('Befehlszeile: relativer Name mit Datenstrom', (M.ActiveChild <> nil) and
      SameText(M.ActiveChild.Editor.FileName, Dir + 'start_relativ.bin:strom') and
      (M.ActiveChild.Editor.DataSize = 8), IntToStr(M.ChildCount));
    M.CloseAllChildren;

    // a script outside the scripts folder is only run after a question
    WriteBytes(Dir + 'fremd.ths', 'MSGBOX ''fremd lief'''#13#10);
    SL.Clear;
    SL.Add('/S');
    SL.Add(Dir + 'fremd.ths');
    SL.Add('/N');
    ConfirmResult := mrNo;
    M.MessageCount := 0;
    M.ProcessParams(SL);
    Application.ProcessMessages;
    Check('Skript von außen: Nein', (M.MessageCount = 1) and
      (Pos('not in the scripts folder', M.LastMessage) > 0) and
      (Pos(FullScriptPath(Dir + 'fremd.ths'), M.LastMessage) > 0),
      IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    ConfirmResult := mrYes;
    M.MessageCount := 0;
    M.ProcessParams(SL);
    Application.ProcessMessages;
    Check('Skript von außen: Ja', (M.MessageCount = 2) and (M.LastMessage = 'fremd lief'),
      IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    // the mark of the web asks even in the scripts folder
    ForceDirectories(RunDir);
    WriteBytes(RunDir + 'netz.ths', 'MSGBOX ''netz lief'''#13#10);
    WriteBytes(RunDir + 'netz.ths:Zone.Identifier', '[ZoneTransfer]'#13#10'ZoneId=3'#13#10);
    SL[1] := RunDir + 'netz.ths';
    ConfirmResult := mrNo;
    M.MessageCount := 0;
    M.ProcessParams(SL);
    Application.ProcessMessages;
    Check('Skript aus dem Internet: Nein', (M.MessageCount = 1) and
      (Pos('internet', M.LastMessage) > 0), IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    ConfirmResult := mrYes;
    // an own script runs at once
    WriteBytes(RunDir + 'eigen.ths', 'MSGBOX ''eigen lief'''#13#10);
    SL[1] := RunDir + 'eigen.ths';
    M.MessageCount := 0;
    M.ProcessParams(SL);
    Application.ProcessMessages;
    Check('Skript im Skriptordner: ohne Frage', (M.MessageCount = 1) and
      (M.LastMessage = 'eigen lief'), IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    // the same question for the command line of a second instance
    ConfirmResult := mrNo;
    M.MessageCount := 0;
    Res := SendParams(ExcludeTrailingPathDelimiter(Dir), '"C:\x y\tinyhexer.exe" /S fremd.ths');
    Application.ProcessMessages;
    Check('Instanz: Skript von außen', (Res = ID_SENDPARAMS) and (M.MessageCount = 1) and
      (Pos(FullScriptPath(Dir + 'fremd.ths'), M.LastMessage) > 0),
      IntToStr(Res) + ' ' + IntToStr(M.MessageCount) + ' ' + M.LastMessage);
    ConfirmResult := mrYes;
    M.CloseAllChildren;
  finally
    SL.Free;
  end;

  // second instance: request and command line through an atom
  DEF_FORCENEWINST := True;
  Res := SendMessage(M.Handle, UM_CHECKINSTANCE, GetMajorVersionInt, GetMinorVersionInt);
  Check('Instanz: mit „Allow multiple instances“ keine Antwort', Res = 0, IntToStr(Res));
  DEF_FORCENEWINST := False;
  Res := SendMessage(M.Handle, UM_CHECKINSTANCE, GetMajorVersionInt + 1, GetMinorVersionInt);
  Check('Instanz: andere Version keine Antwort', Res = 0, IntToStr(Res));
  // the request needs an active window (Screen.ActiveForm); the lcl sets it only
  // with the focus, which the test program never gets in the background
  M.SetFocusedControl(M);
  Res := SendMessage(M.Handle, UM_CHECKINSTANCE, GetMajorVersionInt, GetMinorVersionInt);
  Check('Instanz: bereit', Res = ID_CHECKINSTANCE, Format('%d ActiveForm %s', [Res, BoolToStr(Screen.ActiveForm <> nil, True)]));
  // the command line comes as WM_COPYDATA (current directory #0 command line)
  Res := SendParams('C:\', '"C:\x y\tinyhexer.exe" "' + DataFile + '" /N');
  Application.ProcessMessages;
  Check('Instanz: Befehlszeile übernommen', Res = ID_SENDPARAMS, IntToStr(Res));
  Check('Instanz: Datei geöffnet', (M.ChildCount = 1) and (M.ActiveChild.Editor.DataSize = 256),
    IntToStr(M.ChildCount));
  M.CloseAllChildren;
  // a relative name is resolved against the directory of the sender
  WriteBytes(Dir + 'relativ.bin', 'relativ');
  Res := SendParams(ExcludeTrailingPathDelimiter(Dir), '"C:\x y\tinyhexer.exe" relativ.bin');
  Application.ProcessMessages;
  Check('Instanz: relativer Name', (M.ChildCount = 1) and
    SameText(M.ActiveChild.Editor.FileName, Dir + 'relativ.bin'),
    IntToStr(M.ChildCount) + ' ' + BoolToStr(M.ActiveChild <> nil, True));
  M.CloseAllChildren;
  // no limit of 255 characters
  Res := SendParams('C:\', '"C:\x y\tinyhexer.exe"' + DupeString(' /N', 100) + ' "' + DataFile + '"');
  Application.ProcessMessages;
  Check('Instanz: lange Befehlszeile', (Res = ID_SENDPARAMS) and (M.ChildCount = 1), IntToStr(M.ChildCount));
  M.CloseAllChildren;
  // the line is marked as coming from another instance, no new empty window
  Res := SendParams('C:\', '"C:\x y\tinyhexer.exe"');
  Application.ProcessMessages;
  Check('Instanz: kein leeres Fenster', M.ChildCount = 0, IntToStr(M.ChildCount));
  M.CloseAllChildren;
  SecondStartHandsOver;
  CommandLineGoesOn;

  // open
  C := M.OpenFile(DataFile);
  Check('Öffnen: ein Kindfenster', (C <> nil) and (M.ChildCount = 1));
  Check('Öffnen: Größe', (C <> nil) and (C.Editor.DataSize = 256));
  Check('Öffnen: Titel ohne Datei', Pos('daten.bin', M.Caption) = 0, M.Caption);
  Check('Öffnen: MDI-Kind', (C.FormStyle = fsMDIChild) and (M.ClientHandle <> 0)
    and (Windows.GetParent(C.Handle) = M.ClientHandle));
  C.WindowState := wsMaximized;
  Application.ProcessMessages;
  SetLength(TitleBuf, 300);
  SetLength(TitleBuf, Windows.GetWindowText(M.Handle, PChar(TitleBuf), 300));
  Check('Öffnen: maximiert im Titel', Pos('daten.bin]', TitleBuf) > 0, TitleBuf);
  C.WindowState := wsNormal;
  Application.ProcessMessages;
  // the window bar is shown from the first window on
  Check('Öffnen: Reiter sichtbar bei einem Fenster', M.tcWindows.Visible and (M.tcWindows.Tabs.Count = 1), M.tcWindows.Tabs.Text);
  // hex numbers with an even number of digits (IntToRadixLen)
  Check('Öffnen: Statusleiste', M.StatusBar1.Panels[0].Text = 'Size: 0x0100', M.StatusBar1.Panels[0].Text);
  C.Editor.SelStart := 5;
  Application.ProcessMessages;
  Check('Cursorwechsel: Statusleiste', M.StatusBar1.Panels[1].Text = 'Pos: 0x05',
    M.StatusBar1.Panels[1].Text);
  M.acViewPositionFromEOF.Execute;
  C.Editor.SelStart := 250;
  Application.ProcessMessages;
  Check('Statusleiste: vom Ende', M.StatusBar1.Panels[1].Text = 'EOF Pos: 0x05', M.StatusBar1.Panels[1].Text);
  M.acFileNew.Execute;
  Application.ProcessMessages;
  M.UpdateStatusBar(True);
  Check('Statusleiste: vom Ende, leere Datei', M.StatusBar1.Panels[1].Text = 'EOF Pos: 0x00', M.StatusBar1.Panels[1].Text);
  M.acFileClose.Execute;
  Application.ProcessMessages;
  M.acViewPositionFromEOF.Execute;
  C.Editor.VarOffset := -16;
  C.Editor.SelStart := 5;
  M.UpdateStatusBar(True);
  Check('Statusleiste: virtuell vor 0', M.StatusBar1.Panels[1].Text = 'Pos: 0x05 (-0x0B)', M.StatusBar1.Panels[1].Text);
  C.Editor.VarOffset := 0;
  C.Editor.SelStart := 0;
  Application.ProcessMessages;

  // change and save
  C.Editor.InsertBuffer(PChar('AB'), 2, 0, 'Test');
  Application.ProcessMessages;
  Check('Ändern: geändert', C.Editor.Modified and C.Editor.CanUndo);
  M.acFileSave.Execute;
  Application.ProcessMessages;
  Data := ReadBytes(DataFile);
  Check('Speichern: Inhalt', (Length(Data) = 258) and (Copy(Data, 1, 3) = 'AB'#0), IntToStr(Length(Data)));
  Check('Speichern: Sicherungskopie', FileExists(DataFile + '.bak') and
    (Length(ReadBytes(DataFile + '.bak')) = 256), BoolToStr(C.Editor.CreateBackup, True) + ' ' +
    C.Editor.BackupExtension);
  Check('Speichern: nicht mehr geändert', not C.Editor.Modified);
  Check('Speichern: Rückgängig-Puffer geleert', not C.Editor.CanUndo);

  // change from outside: the directory watch asks whether to reload and watches on
  M.MessageCount := 0;
  WaitMessages(1, 1500);
  Check('Platte: eigenes Speichern meldet nichts', M.MessageCount = 0, IntToStr(M.MessageCount) + ' ' + M.LastMessage);
  WriteBytes(DataFile, ReadBytes(DataFile) + 'neu');
  FileSetDate(DataFile, DateTimeToFileDate(Now + 1 / 24));
  WaitMessages(1, 5000);
  // answered with yes: the data on disk are shown
  Check('Platte: Änderung erkannt', (M.MessageCount = 1) and
    (M.LastMessage = Format(STR_FILECHANGED_RELOAD, [C.Caption])), IntToStr(M.MessageCount) + ' ' + M.LastMessage);
  Check('Platte: neu geladen', (not C.Editor.Modified) and (C.Editor.DataSize = 261),
    IntToStr(C.Editor.DataSize));
  // answered with no: the data stay, the window counts as changed
  ConfirmResult := mrNo;
  try
    WriteBytes(DataFile, ReadBytes(DataFile) + 'x');
    FileSetDate(DataFile, DateTimeToFileDate(Now + 2 / 24));
    WaitMessages(2, 5000);
  finally
    ConfirmResult := mrYes;
  end;
  Check('Platte: wieder überwacht', M.MessageCount = 2, IntToStr(M.MessageCount));
  Check('Platte: Nein behält die Daten', C.Editor.Modified and (C.Editor.DataSize = 261),
    IntToStr(C.Editor.DataSize));
  C.Editor.Modified := False;

  // toolbar from the defaults
  Check('Symbolleiste', (M.ToolBar1.ButtonCount > 0) and (M.ToolBar1.Buttons[0].Action = M.acFileNew),
    IntToStr(M.ToolBar1.ButtonCount));

  // set bookmarks, close, open again
  BM.mPosition := 10;
  BM.mInCharField := False;
  C.Editor.Bookmark[1] := BM;
  C.Close;
  Application.ProcessMessages;
  Check('Schließen: kein Kindfenster', M.ChildCount = 0, IntToStr(M.ChildCount));
  C := M.OpenFile(DataFile);
  Check('Wieder öffnen: Lesezeichen', C.Editor.Bookmark[1].mPosition = 10,
    IntToStr(C.Editor.Bookmark[1].mPosition));
  Check('Fensterleiste: bei einem Fenster an', M.tcWindows.Visible);

  // new
  M.acFileNew.Execute;
  Application.ProcessMessages;
  Check('Neu: zwei Kindfenster', M.ChildCount = 2, IntToStr(M.ChildCount));
  Check('Neu: aktuelles Fenster', CurrentHChild = M.ActiveChild, BoolToStr(HasCurrentHChild, True));
  Check('Fensterleiste: bei zwei Fenstern an', M.tcWindows.Visible and (M.tcWindows.Tabs.Count = 2),
    M.tcWindows.Tabs.Text);
  // a new window can be edited, so it is not called readonly
  Check('Neu: unbenannt', (Pos('Untitled', M.ActiveChild.Caption) = 1) and
    (TForm(M.ActiveChild).Caption = M.ActiveChild.Caption), TForm(M.ActiveChild).Caption);
  Check('Neu: kein R in der Statuszeile', Pos('R', M.StatusBar1.Panels[4].Text) = 0);
  M.acViewReadOnlyView.Execute;
  Application.ProcessMessages;
  M.UpdateStatusBar(True);
  Check('Nicht bearbeiten: R und Titel', (Pos('R', M.StatusBar1.Panels[4].Text) > 0) and
    (TForm(M.ActiveChild).Caption = M.ActiveChild.Caption + ' (readonly)'), TForm(M.ActiveChild).Caption);
  M.acViewReadOnlyView.Execute;
  Application.ProcessMessages;
  M.UpdateStatusBar(True);
  Check('Bearbeiten: kein R mehr', (Pos('R', M.StatusBar1.Panels[4].Text) = 0) and
    (TForm(M.ActiveChild).Caption = M.ActiveChild.Caption), TForm(M.ActiveChild).Caption);
  Check('Neu: schreibgeschützte Datei', M.ActiveChild.Editor.ReadOnlyFile and
    not M.ActiveChild.Editor.ReadOnlyView);
  C2 := M.ActiveChild;
  C.BringToFront;
  Application.ProcessMessages;
  Check('Fensterleiste: Reiter folgt dem aktiven Fenster',
    M.tcWindows.Tabs.Objects[M.tcWindows.TabIndex] = C, IntToStr(M.tcWindows.TabIndex));
  C2.BringToFront;
  Application.ProcessMessages;
  Check('Fensterleiste: Reiter folgt zurück', M.tcWindows.Tabs.Objects[M.tcWindows.TabIndex] = C2,
    IntToStr(M.tcWindows.TabIndex));
  Check('Neu: Einfügemodus', C2.Editor.InsertMode);
  C2.Editor.InsertBuffer(PChar('XYZ'), 3, 0, 'Test');
  Check('Neu: beschreibbar', C2.Editor.DataSize = 3, IntToStr(C2.Editor.DataSize));
  C2.Editor.Modified := False;
  C2.Close;
  Application.ProcessMessages;
  Check('Neu: schließen', M.ChildCount = 1, IntToStr(M.ChildCount));
  Check('Neu: anderes Fenster aktiv', (M.ActiveChild = C) and (CurrentHChild = C),
    BoolToStr(HasCurrentHChild, True));

  // find and replace in a new file
  M.acFileNew.Execute;
  Application.ProcessMessages;
  E := M.ActiveEditor;
  Check('Suchen: aktuelles Fenster', CurrentHEditor = E, BoolToStr(HasCurrentHChild, True));
  Data := 'abc Tiny abc HEXER abc';
  E.InsertBuffer(PChar(Data), Length(Data), 0, 'Test');
  E.SelStart := 0;
  FD := dlgFindReplace;
  try
    FD.Show;
    Application.ProcessMessages;
  except
    on X: Exception do
    begin
      WriteLn('AUSNAHME ', X.ClassName, ': ', X.Message);
      DumpExceptionBacktrace(Output);
      raise;
    end;
  end;
  // without a search before: what the dialog shows counts, not the last search
  FD.cbFind.Text := 'NZP';
  FD.cbFindText.Checked := True;
  FD.cbUseWildcard.Checked := True;
  FD.cbFindChange(nil);
  FD.btnReplaceShowClick(nil);
  FD.cbReplace.Text := '';
  FD.cbReplaceText.Checked := False;
  Check('Ersetzen ohne Suche: nichts gefunden', ReplaceAllNow = STR_NOT_FOUND, Data);
  FD.cbUseWildcard.Checked := False;
  FD.cbFind.Text := 'Tiny ';
  Check('Ersetzen ohne Suche: der Text im Dialog', ReplaceAllNow = 'abc abc HEXER abc', Data);
  FD.cbFind.Text := 'HEXER';
  FD.btnFindClick(nil);
  FD.cbFind.Text := 'c';
  FD.cbReplace.Text := '41';
  Check('Ersetzen nach geändertem Text', ReplaceAllNow = 'abA abA HEXER abA', Data);
  Check('Ersetzen: danach alle frei', Buttons = '-A', Buttons);
  FD.cbFind.Text := '6';
  FD.cbFindText.Checked := False;
  M.MessageCount := 0;
  Check('Ersetzen: falsche Hexziffern gesucht', (ReplaceAllNow = 'abA abA HEXER abA') and (M.MessageCount = 1),
    Data + ' / ' + M.LastMessage);
  FD.btnReplaceClick(nil);
  Check('Ersetzen: auch bei einem gemeldet', M.MessageCount = 2, M.LastMessage);
  // a half byte is not dropped
  M.MessageCount := 0;
  FD.cbFind.Text := '614';
  Check('Ersetzen: halbes Byte gesucht', (ReplaceAllNow = 'abA abA HEXER abA') and (M.MessageCount = 1) and
    (M.LastMessage = Format(STR_ERR_INVALID_HEX, ['614'])), Data + ' / ' + M.LastMessage);
  FD.btnFindClick(nil);
  Check('Suchen: halbes Byte', (M.MessageCount = 2) and (M.LastMessage = Format(STR_ERR_INVALID_HEX, ['614'])),
    M.LastMessage);
  FD.cbFind.Text := '61';
  FD.cbReplace.Text := '41 4';
  Check('Ersetzen: halbes Byte als Ersatz', (ReplaceAllNow = 'abA abA HEXER abA') and (M.MessageCount = 3) and
    (M.LastMessage = Format(STR_ERR_INVALID_HEX, ['41 4'])), Data + ' / ' + M.LastMessage);
  M.MessageCount := 0;
  FD.cbReplace.Text := '';
  // the buttons are only for what has been found
  FD.cbFindText.Checked := True;
  FD.cbFind.Text := 'NZP';
  FD.cbFindChange(nil);
  Check('Ersetzen gesperrt: noch nichts gesucht, alle frei', Buttons = '-A', Buttons);
  TryFind;
  Check('Ersetzen gesperrt: nicht gefunden, alle frei', Buttons = '-A', Buttons);
  FD.cbFind.Text := '';
  FD.cbFindChange(nil);
  Check('Ersetzen gesperrt: kein Suchtext', Buttons = '--', Buttons);
  FD.cbFind.Text := 'HEXER';
  FD.cbFindChange(nil);
  E.SelStart := 0;
  TryFind;
  Check('Ersetzen frei: gefunden', Buttons = 'RA', Buttons);
  TryFind;
  Check('Ersetzen gesperrt: kein weiterer Treffer', Buttons = '-A', Buttons);
  E.SelStart := 0;
  M.acEditFindNext.Execute;
  Check('Ersetzen frei: weitergesucht', Buttons = 'RA', Buttons);
  M.acFileNew.Execute;
  Application.ProcessMessages;
  Check('Ersetzen gesperrt: andere Datei', Buttons = '-A', Buttons);
  M.ActiveChild.Close;
  Application.ProcessMessages;
  E.SelStart := 0;
  Application.ProcessMessages;
  Check('Ersetzen gesperrt: anderes markiert', Buttons = '-A', Buttons);
  TryFind;
  FD.cbNoCase.Checked := not FD.cbNoCase.Checked;
  Check('Ersetzen gesperrt: andere Suche', Buttons = '-A', Buttons);
  E.SelStart := 0;
  TryFind;
  FD.cbFind.Text := 'HEX';
  FD.cbFindChange(nil);
  Check('Ersetzen gesperrt: anderer Text', Buttons = '-A', Buttons);
  M.acViewReadOnlyView.Execute;
  Application.ProcessMessages;
  Check('Ersetzen gesperrt: nicht bearbeiten', Buttons = '--', Buttons);
  Data := '';
  SetLength(Data, E.DataSize);
  E.ReadBuffer(Data[1], 0, Length(Data));
  Saved := Data;
  Check('Ersetzen: nicht bearbeiten ändert nichts', ReplaceAllNow = Saved, Data);
  M.acViewReadOnlyView.Execute;
  Application.ProcessMessages;
  Check('Ersetzen frei: wieder bearbeiten', Buttons = '-A', Buttons);
  FD.cbNoCase.Checked := False;
  FD.NoReplace;
  E.DataSize := 0;
  Data := 'abc Tiny abc HEXER abc';
  E.InsertBuffer(PChar(Data), Length(Data), 0, 'Test');
  E.SelStart := 0;
  FD.cbFind.Text := '61 62 63';
  FD.cbFindText.Checked := False;
  FD.cbNoCase.Checked := False;
  FD.cbFindChange(nil);
  M.MessageCount := 0;
  FD.btnFindClick(nil);
  Application.ProcessMessages;
  Check('Suchen: Hex, erster Treffer', (Min(E.SelStart, E.SelEnd) = 0) and (E.SelCount = 3),
    Format('%d-%d', [E.SelStart, E.SelEnd]));
  Check('Suchen: Ersetzen-Knöpfe frei', FD.btnReplace.Enabled);
  M.acEditFindNext.Execute;
  Application.ProcessMessages;
  Check('Suchen: weitersuchen', Min(E.SelStart, E.SelEnd) = 9, IntToStr(E.SelStart));
  M.acEditFindNext.Execute;
  Application.ProcessMessages;
  Check('Suchen: dritter Treffer', Min(E.SelStart, E.SelEnd) = 19, IntToStr(E.SelStart));
  // no match: an exception that Application.OnException shows in the program
  Data := Catch(M.acEditFindNext);
  Check('Suchen: kein weiterer Treffer', Data = STR_NOT_FOUND, Data);
  FD.cbFind.Text := 'hexer';
  FD.cbFindText.Checked := True;
  FD.cbNoCase.Checked := True;
  E.SelStart := 0;
  FD.btnFindClick(nil);
  Application.ProcessMessages;
  Check('Suchen: Text ohne Groß/klein', Min(E.SelStart, E.SelEnd) = 13, IntToStr(E.SelStart));
  // a value: 25185 are the bytes 61 62
  FD.cbFind.Text := '25185';
  FD.cbFindText.Checked := False;
  FD.cbTypeFind.ItemIndex := FD.cbTypeFind.Items.IndexOfObject(FindDataType('u16'));
  FD.cbTypeFindChange(FD.cbTypeFind);
  E.SelStart := 5;
  FD.btnFindClick(nil);
  Application.ProcessMessages;
  Check('Suchen: Wert', (Min(E.SelStart, E.SelEnd) = 9) and (E.SelCount = 2), IntToStr(E.SelStart));
  M.acEditFindNext.Execute;
  Application.ProcessMessages;
  Check('Suchen: Wert, weitersuchen', Min(E.SelStart, E.SelEnd) = 19, IntToStr(E.SelStart));
  M.MessageCount := 0;
  FD.cbFind.Text := '70000';
  FD.btnFindClick(nil);
  Check('Suchen: zu großer Wert wird gemeldet', (M.MessageCount = 1) and not FD.btnFind.Enabled);
  M.MessageCount := 0;
  // copied bytes are pasted as hex
  E.SelStart := 4;
  E.SelEnd := 7;
  M.acEditCopy.Execute;
  SendMessage(GetWindow(FD.cbFind.Handle, GW_CHILD), WM_PASTE, 0, 0);
  Check('Suchen: kopierte Bytes einfügen', (FD.cbFind.Text = '54696E79') and
    (FD.cbTypeFind.ItemIndex = 0), FD.cbFind.Text);
  // hex text is meant as the editor shows it
  E.SwapNibbles := True;
  FD.DataToFind := 'HEX';
  E.SelStart := 0;
  FD.btnFindClick(nil);
  Application.ProcessMessages;
  Check('Suchen: getauschte Halbbytes', Min(E.SelStart, E.SelEnd) = 13,
    FD.cbFind.Text + ' ' + IntToStr(E.SelStart));
  E.SwapNibbles := False;
  FD.cbTypeFind.ItemIndex := 0;
  FD.cbFind.Text := 'abc';
  FD.cbFindText.Checked := True;
  FD.cbNoCase.Checked := False;
  E.SelStart := 19;
  E.SelCount := 0;
  FD.btnReplaceShowClick(nil);
  FD.cbReplace.Text := 'XY';
  FD.cbReplaceText.Checked := True;
  E.SelStart := 0;
  FD.btnFind.Enabled := True;
  FD.btnFindClick(nil);
  Application.ProcessMessages;
  Check('Ersetzen: erst suchen', (Min(E.SelStart, E.SelEnd) = 0) and (E.SelCount = 3), IntToStr(E.SelStart));
  FD.btnReplaceClick(nil);
  Application.ProcessMessages;
  SetLength(Data, E.DataSize);
  E.ReadBuffer(Data[1], 0, Length(Data));
  Check('Ersetzen: ersetzt', Copy(Data, 1, 8) = 'XY Tiny ', Data);
  M.MessageCount := 0;
  FD.btnReplaceAllClick(nil);
  Application.ProcessMessages;
  SetLength(Data, E.DataSize);
  E.ReadBuffer(Data[1], 0, Length(Data));
  Check('Alle ersetzen', Data = 'XY Tiny XY HEXER XY', Data + ' / ' + M.LastMessage);
  FD.Close;

  // goto and select (script arguments instead of the input dialog)
  GotoText('0x0A');
  Check('Gehe zu: hex', E.GetCursorPos = 10, IntToStr(E.GetCursorPos));
  GotoText('+3');
  Check('Gehe zu: relativ vorwärts', E.GetCursorPos = 13, IntToStr(E.GetCursorPos));
  GotoText('-o5');
  Check('Gehe zu: relativ rückwärts oktal', E.GetCursorPos = 8, IntToStr(E.GetCursorPos));
  GotoText('>1');
  Check('Gehe zu: vom Ende', E.GetCursorPos = E.DataSize - 2, IntToStr(E.GetCursorPos));
  Data := GotoText('1%0');
  Check('Gehe zu: ungültig', Pos('is an invalid integer', Data + M.LastMessage) > 0, Data + ' / ' + M.LastMessage);
  M.AddScriptArg('3');
  M.AddScriptArg('+4');
  M.acEditSelect.Execute;
  Check('Auswahl: Länge', (Min(E.SelStart, E.SelEnd) = 3) and (E.SelCount = 4),
    Format('%d/%d', [E.SelStart, E.SelCount]));
  M.AddScriptArg('2');
  M.AddScriptArg('>0');
  M.acEditSelect.Execute;
  Check('Auswahl: bis Dateiende', (Min(E.SelStart, E.SelEnd) = 2) and (Max(E.SelStart, E.SelEnd) = E.DataSize - 1),
    Format('%d-%d', [E.SelStart, E.SelEnd]));

  // value editor: follows the cursor, writes values, moves the position
  Data := #$34#$12#$FF#$00#$00#$80#$3F#$41;
  E.Replace(PChar(Data), 0, 8, 8, 'Test');
  E.SelStart := 0;
  M.acToolsValueEditor.Execute;
  Application.ProcessMessages;
  VE := fmEditValue;
  Check('Wert-Editor sichtbar', VE.Visible and M.acToolsValueEditor.Checked);
  SetType(VE, '+ WORD (16 bits)');
  Check('Wert-Editor: Word am Cursor', VE.edValue.Text = '1234', VE.edValue.Text + ' Basis ' + VE.cbBase.Text);
  VE.cbBigEndian.Checked := True;
  VE.cbBigEndianClick(nil);
  Check('Wert-Editor: big endian', VE.edValue.Text = '3412', VE.edValue.Text);
  VE.cbBigEndian.Checked := False;
  VE.cbBigEndianClick(nil);
  E.SelStart := 3;
  Application.ProcessMessages;
  VE.UpdateData(True);
  SetType(VE, 'SINGLE Float (IEEE, 32 bits)');
  Check('Wert-Editor: folgt dem Cursor (Single)', VE.edValue.Text = '1', VE.edValue.Text);
  VE.edValue.Text := '2' + FormatSettings.DecimalSeparator + '5';
  VE.btnApplyClick(nil);
  Application.ProcessMessages;
  SetLength(Data, 8);
  E.ReadBuffer(Data[1], 0, 8);
  Check('Wert-Editor: geschrieben', (Copy(Data, 4, 4) = #$00#$00#$20#$40) and (E.GetCursorPos = 3),
    VE.edValue.Text + ' ' + IntToStr(E.GetCursorPos));
  // a wide char outside of cp 1252 (omega in, zhe out) through the lcl edit
  Saved := Copy(Data, 7, 2);
  E.Replace(PChar(#$A9#$03), 6, 2, 2, 'Test');
  E.SelStart := 6;
  Application.ProcessMessages;
  VE.UpdateData(True);
  SetType(VE, 'Wide CHAR (16 bits)');
  Check('Wert-Editor: Wide CHAR außerhalb von CP 1252 lesen', VE.edValue.Text = #39#$CE#$A9#39, VE.edValue.Text);
  VE.edValue.Text := #39#$D0#$96#39;
  VE.btnApplyClick(nil);
  Application.ProcessMessages;
  E.ReadBuffer(Data[1], 0, 8);
  Check('Wert-Editor: Wide CHAR außerhalb von CP 1252 schreiben', Copy(Data, 7, 2) = #$16#$04,
    IntToHex(Ord(Data[7]), 2) + ' ' + IntToHex(Ord(Data[8]), 2));
  E.Replace(PChar(Saved), 6, 2, 2, 'Test');
  E.SelStart := 3;
  Application.ProcessMessages;
  VE.UpdateData(True);
  // "=expression" for the ibm types; 16 = $42100000,
  // 0.1 = $401999999999999A
  SetType(VE, 'SINGLE Float (IBM, 32 bits)');
  VE.edValue.Text := '=4*4';
  VE.btnApplyClick(nil);
  Application.ProcessMessages;
  E.ReadBuffer(Data[1], 0, 8);
  Check('Wert-Editor: =Ausdruck bei IBM single', Copy(Data, 4, 4) = #$00#$00#$10#$42,
    StrToHexDump(Copy(Data, 4, 4)));
  SetType(VE, 'DOUBLE Float (IBM, 64 bits)');
  VE.edValue.Text := '=0.1';
  VE.btnApplyClick(nil);
  Application.ProcessMessages;
  SetLength(Data, 12);
  E.ReadBuffer(Data[1], 0, 12);
  // the low bytes show double precision
  Check('Wert-Editor: =Ausdruck bei IBM double', Copy(Data, 4, 8) = #$9A#$99#$99#$99#$99#$99#$19#$40,
    StrToHexDump(Copy(Data, 4, 8)));
  SetLength(Data, 8);
  E.Undo; E.Undo;
  SetType(VE, 'SINGLE Float (IEEE, 32 bits)');
  VE.btnPlus1Click(nil);
  Check('Wert-Editor: > verschiebt um 1', E.GetCursorPos = 4, IntToStr(E.GetCursorPos));
  VE.btnMinusClick(nil);
  Check('Wert-Editor: << verschiebt um Typgröße', E.GetCursorPos = 0, IntToStr(E.GetCursorPos));
  M.acToolsValueEditor.Execute;
  Application.ProcessMessages;
  Check('Wert-Editor ausgeblendet', not VE.Visible and not M.acToolsValueEditor.Checked);

  // convert through the dialog (answered like a user)
  CA := TConvertAnswer.Create;
  SetDialogAnswer('TdlgConvert', CA.Answer);
  E.SelStart := 0;
  E.SelEnd := 3;
  SetLength(Data, 4);
  E.ReadBuffer(Data[1], 0, 4);
  CA.Swap := True;
  M.acEditConvert.Execute;
  SetLength(Data2, 4);
  E.ReadBuffer(Data2[1], 0, 4);
  Check('Konvertieren: Dialog beantwortet', CA.Count = 1, IntToStr(CA.Count));
  Check('Konvertieren: WORD in Auswahl getauscht',
    Data2 = Data[2] + Data[1] + Data[4] + Data[3], IntToStr(E.SelCount));
  E.Undo;
  E.SelStart := 0;
  I := E.DataSize;
  CA.Swap := False;
  M.acEditConvert.Execute;
  Check('Konvertieren: ANSI -> Unicode ganze Datei', (E.DataSize = 2 * I) and E.Charset.Wide,
    IntToStr(E.DataSize));
  E.Undo;
  E.Charset := csAnsi;
  Check('Konvertieren: rückgängig', E.DataSize = I, IntToStr(E.DataSize));
  SetDialogAnswer('TdlgConvert', nil);
  CA.Free;

  // position list: saving only with a visible list, jumping selects the length
  M.acEditAddToPosList.Update;
  Check('Positionsliste: Speichern ohne Fenster gesperrt', not M.acEditAddToPosList.Enabled);
  M.acToolsPosList.Execute;
  Application.ProcessMessages;
  PL := fmPosList;
  Check('Positionsliste sichtbar', PL.Visible and M.acToolsPosList.Checked);
  M.acEditAddToPosList.Update;
  Check('Positionsliste: Speichern möglich', M.acEditAddToPosList.Enabled);
  E.SelStart := 2;
  E.SelEnd := 5;
  M.acEditAddToPosList.Execute;
  E.SelStart := 9;
  M.acEditAddToPosList.Execute;
  Application.ProcessMessages;
  Check('Positionsliste: zwei Einträge', (PL.Count = 2) and (PL.Items[0].Value = 2) and
    (PL.Items[0].Tag = 4) and (PL.Items[1].Tag = 0),
    Format('%d: %d/%d', [PL.Count, PL.Items[0].Value, PL.Items[0].Tag]));
  Check('Positionsliste: Anzahl unter der Liste', PL.lbCount.Caption = '2 items', PL.lbCount.Caption);
  Check('Positionsliste: Zeilentext', PL.lvPositions.Items[0].Caption = '0x02 (0x04)', PL.lvPositions.Items[0].Caption);
  E.SelStart := 0;
  PL.lvPositions.ItemFocused := PL.lvPositions.Items[0];
  PL.lvPositionsDblClick(nil);
  Application.ProcessMessages;
  Check('Positionsliste: Anspringen markiert', (Min(E.SelStart, E.SelEnd) = 2) and
    (E.SelCount = 4), IntToStr(E.SelStart) + '/' + IntToStr(E.SelCount));
  PL.Selected[0] := False;
  PL.Selected[1] := True;
  PL.DeleteSelected;
  Check('Positionsliste: löschen', PL.Count = 1, IntToStr(PL.Count));
  PL.SaveToFile(Dir + 'liste.thpl');
  PL.Clear;
  PL.LoadFromFile(Dir + 'liste.thpl');
  Check('Positionsliste: speichern und laden', (PL.Count = 1) and (PL.Items[0].Value = 2), IntToStr(PL.Count));
  M.acToolsPosList.Execute;
  Application.ProcessMessages;
  Check('Positionsliste ausgeblendet', not PL.Visible and not M.acToolsPosList.Checked);

  // offset column: hexadecimal, switchable with View > Editor offset format
  Check('Offset hexadezimal', E.GetOffsetString(16) = '0x10', E.GetOffsetString(16));
  W := TEditorAccess(E).ColWidths[0];
  M.acViewEditorOffsetDec.Execute;
  Check('Offset dezimal', E.GetOffsetString(16) = '16', E.GetOffsetString(16));
  M.acViewEditorOffsetNone.Execute;
  Check('Offset keiner, Spalte schmaler', (E.GetOffsetString(16) = '') and (TEditorAccess(E).ColWidths[0] < W),
    IntToStr(TEditorAccess(E).ColWidths[0]) + '/' + IntToStr(W));
  M.acViewEditorOffsetHex.Execute;
  Check('Offset wieder hexadezimal', (E.GetOffsetString(16) = '0x10') and (TEditorAccess(E).ColWidths[0] = W),
    E.GetOffsetString(16));

  // calculator as input dialog: keys like a user
  CalcA := TCalcAnswer.Create;
  SetDialogAnswer('TdlgCalc', CalcA.Answer);
  CalcV := 7;
  B := Calculator(CalcV);
  Check('Rechner: OK liefert Wert', B and (CalcV = $29), BoolToStr(B, True) + ' ' + IntToStr(CalcV) +
    ' ' + IntToStr(CalcA.Result));
  Check('Rechner: Startwert angezeigt', CalcA.Start = '7', CalcA.Start);
  Check('Rechner: Punkt vor Strich, Klammern', CalcA.AfterEq = '29', CalcA.AfterEq);
  SetDialogAnswer('TdlgCalc', nil);
  CalcA.Free;
  M.acToolsCalculator.Execute;
  Application.ProcessMessages;
  Check('Rechner: Werkzeugfenster sichtbar', M.acToolsCalculator.Checked and CalcVisible);
  M.acToolsCalculator.Execute;
  Application.ProcessMessages;
  Check('Rechner: Werkzeugfenster ausgeblendet', not M.acToolsCalculator.Checked and not CalcVisible);

  // program options (the explorer integration stays untouched: no registry)
  if not fmEditValue.Visible then
    M.acToolsValueEditor.Execute;
  M.NewEditorWindow('', True);
  O2 := M.ActiveChild;
  Data := #$33#$33#$33#$40#$9A#$99#$99#$99#$99#$99#$B9#$3F;
  M.ActiveEditor.InsertBuffer(PChar(Data), Length(Data), 0, 'Test');
  M.ActiveEditor.SelStart := 0;
  Application.ProcessMessages;
  VE.cbBigEndian.Checked := False;
  SetType(VE, 'SINGLE Float (IEEE, 32 bits)');
  VE.UpdateData(True);
  Data := FloatTexts;
  Check('Fließkommazahlen: genau', Data = '2.79999995231628418 2.79999995231628418 0.100000000000000006 | ' +
    '2.79999995231628418 0.100000000000000006 2.79999995231628418', Data);
  // the status window changes with the setting, a structure script when it runs
  TdlgStatusWindow.GetWindow(StatusForm);
  StatusShown := StatusForm.Visible;
  StatusForm.Show;
  WriteBytes(Dir + 'floats.ths', 'option target, structureviewer'#13#10'var e file b file f single d double'#13#10 +
    'e = fileopen("::current", "r")'#13#10'fileread e f'#13#10'fileread e d'#13#10'fileclose e'#13#10 +
    'b = fileopen("::browser", "c")'#13#10'filewrite b text(f) + " " + text(d)'#13#10'fileclose b'#13#10);
  Data := FloatsInWindows(Dir + 'floats.ths');
  Check('Fließkommazahlen: Status- und Strukturfenster genau',
    Data = '2.79999995231628418 | 2.79999995231628418 0.100000000000000006', Data);
  GA := TGlobalOptionsAnswer.Create;
  SetDialogAnswer('TdlgSettings', GA.Answer);
  M.acToolsSettings.Execute;
  Application.ProcessMessages;
  SetDialogAnswer('TdlgSettings', nil);
  Check('Programmoptionen: Dialog beantwortet', GA.Count = 1, IntToStr(GA.Count));
  Check('Programmoptionen: Fließkommazahlen', (GA.FloatsShown = 'Exact (2.79999995231628418)') and ShortFloats and
    (LoadConfigInt(M, 'ShortFloats', 0) = 1), GA.FloatsShown);
  Data := FloatTexts;
  Check('Fließkommazahlen: kurz, sofort im Werteditor', Data = '2.8 2.8 0.1 | 2.8 0.1 2.8', Data);
  Data := FloatsInWindows(Dir + 'floats.ths');
  Check('Fließkommazahlen: Status- und Strukturfenster kurz', Data = '2.8 | 2.8 0.1', Data);
  SetDialogAnswer('TdlgSettings', GA.ExactAgain);
  M.acToolsSettings.Execute;
  Application.ProcessMessages;
  SetDialogAnswer('TdlgSettings', nil);
  Data := FloatTexts;
  Check('Fließkommazahlen: wieder genau', not ShortFloats and (Copy(Data, 1, 19) = '2.79999995231628418'), Data);
  Data := FloatsInWindows(Dir + 'floats.ths');
  Check('Fließkommazahlen: Statusfenster wieder genau', Pos('2.79999995231628418 | ', Data) = 1, Data);
  fmStructView.ClearScript;
  StatusForm.Visible := StatusShown;
  O2.Editor.Modified := False;
  O2.Close;
  Application.ProcessMessages;
  Check('Explorer: Kästchen ohne Adminrechte bedienbar', GA.ExplorerEnabled, BoolToStr(GA.ExplorerEnabled, True));
  Check('Programmoptionen: Befehlsliste', GA.CommandCount > 50, IntToStr(GA.CommandCount));
  Check('Programmoptionen: Seitenwahl', GA.OnlyLastPage);
  Check('Programmoptionen: Benachrichtigung abgeschaltet', GA.NotifyShown and not NotifyOfDialogs and
    (LoadConfigInt(M, 'NotifyOfDialogs', 1) = 0));
  Check('Programmoptionen: Kürzel von File/Open... angezeigt', GA.OpenFound and (GA.OpenKey = 16463),
    IntToStr(GA.OpenKey));
  Check('Programmoptionen: Kürzel übernommen', M.acFileOpen.ShortCut = ShortCut(Ord('K'), [ssCtrl, ssShift]),
    IntToStr(M.acFileOpen.ShortCut));
  Check('Programmoptionen: Umbelegung angezeigt', GA.MappingText =
    'a maps to A, '#$D0#$96' maps to '#$E2#$82#$AC, GA.MappingText);
  M.ActiveEditor.InsertMode := True;
  M.ActiveEditor.SelStart := 0;
  M.ActiveEditor.InCharField := True;
  SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord('a'), 0);
  SendMessageW(M.ActiveEditor.Handle, WM_CHAR, $416, 0);
  SendMessageW(M.ActiveEditor.Handle, WM_CHAR, Ord('b'), 0);
  Check('Umbelegung: beim Tippen', Copy(EdText(M.ActiveEditor), 1, 3) = 'A'#$80'b',
    Copy(EdText(M.ActiveEditor), 1, 3));
  Check('Programmoptionen: Editor übernommen', M.ActiveEditor.HexLowerCase and
    not M.ActiveEditor.CreateBackup and (M.ActiveEditor.MaskChar = '#') and
    (M.ActiveEditor.MaxUndo = 64 * 1024), M.ActiveEditor.MaskChar + ' ' + IntToStr(M.ActiveEditor.MaxUndo));
  M.ActiveEditor.CreateBackup := True;
  M.ActiveEditor.MaskChar := '.';
  M.ActiveEditor.HexLowerCase := False;
  GA.Free;
  E.Modified := False;

  // settings of an export script: dialog, macro, command
  Data := ScriptsSubFolder(SCRIPTS_EXPORT) + 'test-settings.ths';
  ForceDirectories(ExtractFilePath(Data));
  WriteBytes(Data, 'option title "Test settings"'#13#10'option opt1 "X|*.x"'#13#10'option opt2 "x"'#13#10 +
    'option group "Test"'#13#10'option setting, "width, choice 8|16|32, 16: Bits per value"'#13#10 +
    'option setting, "skip, number 0..255, (none), file: Leave out"'#13#10 +
    'option setting, "url, yesno, yes: Url"'#13#10'option target, export'#13#10 +
    'msgbox dec(param_count) + "|" + params(3) + "|" + params(4) + "|" + params(5)'#13#10);
  EA := TExportAnswer.Create;
  SL := TStringList.Create;
  try
    M.NewEditorWindow('', True);
    O2 := M.ActiveChild;
    M.ActiveEditor.InsertBuffer('abcd', 4, 0, 'Test');
    Application.ProcessMessages;
    SetDialogAnswer('TdlgExport', EA.Answer);
    M.acMacroRecordStart.Execute;
    (M.FindComponent('acFileExport') as uMacro.TAction).Execute;
    StopMacro(SL);
    Check('Export: Vorgaben im Dialog', EA.Text = '16||yes', EA.Text);
    Check('Export: Dialog bleibt gleich groß', EA.SameSize, IntToStr(EA.Size));
    Check('Export: falsche Zahl hält den Dialog offen', EA.KeptOpen);
    Check('Export: Skript bekommt die Werte', M.LastMessage = '6|32|32|0', M.LastMessage);
    Check('Export: Makro mit den Werten', (Pos('width=32', SL.Text) > 0) and (Pos('skip=32', SL.Text) > 0) and
      (Pos('url=0', SL.Text) > 0), SL.Text);
    (M.FindComponent('acFileExport') as uMacro.TAction).Execute;
    Check('Export: gemerkt, ohne den Wert der Datei', EA.Text = '32||no', EA.Text);
    SetDialogAnswer('TdlgExport', nil);
    Data2 := RunScriptE('!CMD.FileExport "test-settings.ths", "::clipboard", 0, 1, "URL=no", "width=8"');
    Check('Export: Befehl mit Namen', Data2 = '6|8||0', Data2);
    Data2 := RunScriptE('!CMD.FileExport "test-settings.ths", "::clipboard", 0, 1, "width=9"');
    Check('Export: Befehl mit falschem Wert', Pos('"9" is not one of 8, 16, 32', Data2) > 0, Data2);
  finally
    SetDialogAnswer('TdlgExport', nil);
    EA.Free;
    SL.Free;
    DeleteFile(Data);
    O2.Editor.Modified := False;
    O2.Close;
    Application.ProcessMessages;
  end;

  // compare: two editors, mark and jump to the differences
  WriteBytes(Dir + 'cmp-a.bin', 'ABCDEFGHIJ');
  WriteBytes(Dir + 'cmp-b.bin', 'AXCDEFYZIJ');
  while M.ChildCount > 0 do
  begin
    M.ActiveEditor.Modified := False;
    M.ActiveChild.Close;
    Application.ProcessMessages;
  end;
  O2 := M.OpenFile(Dir + 'cmp-b.bin');
  C := M.OpenFile(Dir + 'cmp-a.bin');
  Application.ProcessMessages;
  E := C.Editor;
  M.MessageCount := 0;
  M.acCompareCompareEditor.Update;
  Check('Vergleich: mit Editor möglich', M.acCompareCompareEditor.Enabled);
  M.acCompareCompareEditor.Execute;   // with two files the other one without asking
  Application.ProcessMessages;
  Check('Vergleich: keine Meldung bei gleicher Größe', M.MessageCount = 0, M.LastMessage);
  Check('Vergleich: Unterschiede markiert', C.DiffBits[1] and not C.DiffBits[2] and C.DiffBits[6]
    and C.DiffBits[7] and not C.DiffBits[8] and not C.DiffBits[0]);
  Check('Vergleich: auch im anderen Editor', O2.DiffBits[6]);
  Check('Vergleich: hervorgehoben', C.HighlightDifferences);
  Check('Vergleich: Fenster gekoppelt', (C.FSyncView = O2) and (O2.FSyncView = C));
  Check('Vergleich: eigenes Fenster bleibt aktiv', M.ActiveChild = C);
  Windows.GetWindowRect(C.Handle, TileR1);
  Windows.GetWindowRect(O2.Handle, TileR2);
  Check('Vergleich: nebeneinander gekachelt', (TileR1.Top = TileR2.Top)
    and (TileR1.Left <> TileR2.Left) and (TileR1.Bottom = TileR2.Bottom),
    Format('%d,%d %d,%d', [TileR1.Left, TileR1.Top, TileR2.Left, TileR2.Top]));
  M.acWindowCascade.Update;
  Check('Fenster: Kaskade möglich', M.acWindowCascade.Enabled);
  M.acWindowCascade.Execute;
  Application.ProcessMessages;
  Windows.GetWindowRect(C.Handle, TileR1);
  Windows.GetWindowRect(O2.Handle, TileR2);
  Check('Fenster: überlappend', (TileR1.Top <> TileR2.Top) and (TileR1.Left <> TileR2.Left));
  M.acWindowTileV.Execute;
  Application.ProcessMessages;
  Windows.GetWindowRect(C.Handle, TileR1);
  Windows.GetWindowRect(O2.Handle, TileR2);
  Check('Fenster: senkrecht gekachelt', (TileR1.Top = TileR2.Top) and (TileR1.Left <> TileR2.Left));
  M.acWindowTileH.Execute;
  Application.ProcessMessages;
  Windows.GetWindowRect(C.Handle, TileR1);
  Windows.GetWindowRect(O2.Handle, TileR2);
  Check('Fenster: waagerecht gekachelt', (TileR1.Left = TileR2.Left) and (TileR1.Top <> TileR2.Top));
  E.SelStart := 0;
  E.SelEnd := 0;
  M.acCompareNext.Execute;
  Check('Vergleich: Weiter zum ersten Block', (E.SelStart = 1) and (E.SelEnd = 1),
    IntToStr(E.SelStart) + '-' + IntToStr(E.SelEnd));
  M.acCompareNext.Execute;
  Check('Vergleich: Weiter zum zweiten Block', (Min(E.SelStart, E.SelEnd) = 6) and (Max(E.SelStart, E.SelEnd) = 7),
    IntToStr(E.SelStart) + '-' + IntToStr(E.SelEnd));
  Data := Catch(M.acCompareNext);
  Check('Vergleich: kein weiterer Block', Data = 'No more blocks of differences', Data);
  M.acComparePrevious.Execute;
  Check('Vergleich: Zurück zum ersten Block', (E.SelStart = 1) and (E.SelEnd = 1),
    IntToStr(E.SelStart) + '-' + IntToStr(E.SelEnd));
  M.acCompareReset.Execute;
  Check('Vergleich: zurückgesetzt', not C.HasDiffBits);
  M.acCompareCompareEditor.Execute;
  Application.ProcessMessages;
  E.InsertBuffer(PChar('Q'), 1, 0, '', False);
  Application.ProcessMessages;
  Check('Vergleich: Ergebnis verfällt bei Größenänderung', not C.HasDiffBits);
  E.Modified := False;

  // the position list as text and as a page like the reports
  PL := fmPosList;
  PL.Clear;
  PL.meDescription.Text := 'Eins <b> & zwei';
  PL.AddPosition(16, 0);
  PL.AddPosition(4096, 2);
  PL.SaveToFile(Dir + 'liste.txt');
  Data := StringReplace(FileText(Dir + 'liste.txt'), #13#10, '|', [rfReplaceAll]);
  Check('Positionsliste: als Text gespeichert', Data =
    'Tiny Hexer position list||Eins <b> & zwei||2 items||1.    0x10|2.  0x1000 (0x02)|', Data);
  // without the style, there is no report.ths in the folder of the test
  PL.SaveToFile(Dir + 'liste.html');
  Data := StringReplace(FileText(Dir + 'liste.html'), #13#10, '|', [rfReplaceAll]);
  Check('Positionsliste: als HTML gespeichert', (Pos('<h1>Tiny Hexer position list</h1>|<p>Eins &lt;b&gt; &amp; zwei</p>|<p class="muted">2 items</p>|', Data) > 0) and
    (Pos('<td class="n">2</td><td class="n mono">0x1000</td><td class="n mono">0x02</td>', Data) > 0),
    Copy(Data, Pos('<main>', Data), MaxInt));
  PL.Clear;
  PL.meDescription.Text := '';

  // text box (script command TEXTBOX): caption, buttons only with text
  TBA := TTextBoxAnswer.Create;
  SetDialogAnswer('TdlgTextBox', TBA.Answer);
  TextBox('Zeile 1'#13#10'Zeile 2', '  Ergebnis  ');
  Check('Textbox: Überschrift', TBA.Caption = 'Ergebnis', TBA.Caption);
  Check('Textbox: Text', Pos('Zeile 2', TBA.Text) > 0, TBA.Text);
  Check('Textbox: Knöpfe aktiv', TBA.CopyEnabled and TBA.SaveEnabled);
  TextBox('', '');
  Check('Textbox: ohne Text gesperrt', not TBA.CopyEnabled and not TBA.SaveEnabled);
  Check('Textbox: leere Überschrift lässt die des Formulars', TBA.Caption <> '', TBA.Caption);
  SetDialogAnswer('TdlgTextBox', nil);
  TBA.Free;

  // synchronize: two files coupled, distance 0x10
  WriteBytes(Dir + 'sync-a.bin', StringOfChar('a', 4096));
  WriteBytes(Dir + 'sync-b.bin', StringOfChar('b', 4096));
  while M.ChildCount > 0 do
  begin
    M.ActiveEditor.Modified := False;
    M.ActiveChild.Close;
    Application.ProcessMessages;
  end;
  C := M.OpenFile(Dir + 'sync-a.bin');
  C2 := M.OpenFile(Dir + 'sync-b.bin');
  Application.ProcessMessages;
  M.acViewSynchronize.Update;
  Check('Sync: mit zwei Dateien möglich', M.acViewSynchronize.Enabled and not M.acViewSynchronize.Checked);
  C2.EnableSyncView(C, 16);
  C.EnableSyncView(C2, -16);
  M.acViewSynchronize.Update;
  Check('Sync: gekoppelt angezeigt', M.acViewSynchronize.Checked and C.IsSyncView(C2) and C2.IsSyncView(C));
  // only the editor with the focus moves the other one, unless forced. another
  // program can take the focus at any time, so the test does not rely on it
  Windows.SetFocus(0);
  C2.Editor.SelStart := 100;
  C2.CheckSync;
  Application.ProcessMessages;
  Check('Sync: ohne Fokus folgt der Partner nicht', C.Editor.GetCursorPos = 0, IntToStr(C.Editor.GetCursorPos));
  C2.CheckSync(True);
  Application.ProcessMessages;
  Check('Sync: Partner folgt mit Abstand', C.Editor.GetCursorPos = 84, IntToStr(C.Editor.GetCursorPos));
  M.acViewSynchronize.Execute;
  Check('Sync: Lösen trifft beide', not C.IsSyncView(nil) and not C2.IsSyncView(nil));
  C2.EnableSyncView(C, 0);
  C.EnableSyncView(C2, 0);
  C2.Close;
  Application.ProcessMessages;
  Check('Sync: Schließen löst den Partner', not C.IsSyncView(nil));

  // modules: menu entries, images, tool windows
  MI := FindItem(M.mnTools, 'Scripts');
  if MI <> nil then
  begin
    J := 0;
    for I := 0 to MI.Count - 1 do
      if Pos('probe', LowerCase(MI.Items[I].Caption + MI.Items[I].Hint)) > 0 then
        Inc(J);
    Check('Skriptmenü: alle 20 Skripte', J = 20, IntToStr(J) + ' ' + IntToStr(MI.Count) + ' ' +
      MI.Items[0].Caption + '|' + MI.Items[MI.Count - 1].Caption);
  end
  else
    Check('Skriptmenü: alle 20 Skripte', False, 'kein Menü Scripts');
  CheckModuleCommands;
  CheckScriptForms;
  CheckShownWindows;
  CheckAutoHidePlace(M);
  CheckToolArrange(M);
  CheckFileMap(GetTempDir(False));
  CheckFieldFrames;
  // the entries of modules have registered themselves with their script names
  Found := '';
  for I := 0 to M.alMain.ActionCount - 1 do
    if not (M.alMain.Actions[I] is TModuleItemAction) and
      (CmdResolve(Copy(M.alMain.Actions[I].Name, 3, MaxInt)).Kind <> crkProgram) then
      Found := Found + M.alMain.Actions[I].Name + ' ';
  Check('Alle Befehle des Hauptfensters beschrieben', Found = '', Found);
  for I := 1 to 20 do
    DeleteFile(ExeDir + 'scripts\probe' + Format('%.2d', [I]) + '.ths');
  ClearRunDir;
  RemoveDir(ExeDir + 'scripts');
  // 101 with the probe scripts: their menu entries add the script image
  Check('Symbolbilder geladen', M.ilMain.Count = 101, IntToStr(M.ilMain.Count));
  Found := '';
  for I := 0 to M.mnSearchTools.Count - 1 do
    Found := Found + M.mnSearchTools.Items[I].Caption + ',';
  Check('Edit > Search tools', Found = 'Find all and store...,Extract strings,Find editor,', Found);
  MI := FindItem(M.mnEdit, 'Paste to new');
  Check('Paste to new: Menüpunkt', MI <> nil);
  if MI <> nil then
  begin
    Check('Paste to new: unter Paste', (MI.MenuIndex > 0) and
      (M.mnEdit.Items[MI.MenuIndex - 1].Action = M.acEditPaste), M.mnEdit.Items[MI.MenuIndex - 1].Caption);
    Check('Paste to new: Hinweis', MI.Hint = 'Insert clipboard contents into new editor window', MI.Hint);
    Check('Paste to new: Bild', (MI.ImageIndex >= 0) or not MI.Bitmap.Empty);
  end;
  // a script with a menu entry of its own, another with the shortcut of File/Open
  M.EnableMenuShortcuts(True);
  WriteBytes(ScriptsFolder + 'th_eigen.ths', 'option title, "Own entry"'#13#10 +
    'option menu, "tools, context"'#13#10'option shortcut, "Ctrl+Alt+Shift+F11"'#13#10 +
    'msgbox "eigen gelaufen"'#13#10);
  WriteBytes(ScriptsFolder + 'th_eigen2.ths', 'option title, "Taken key"'#13#10 +
    'option menu, "tools"'#13#10'option shortcut, "' + ShortCutToTextRaw(M.acFileOpen.ShortCut) + '"'#13#10);
  try
    // a tool window has the keyboard: the shortcuts rest, that of a new entry too.
    // without FormActivate: another program that gives the focus back would
    // switch them on in between
    M.OnActivate := nil;
    M.EnableMenuShortcuts(False);
    RunScript('!CMD.ToolsScriptsRescan');
    M.OnActivate := M.FormActivate;
    MI := FindItem(M.mnTools, 'Own entry');
    Check('Skript im Menü: Kürzel ruht mit den anderen', (MI <> nil) and
      ((MI.Action as TAction).ShortCut = 0));
    M.EnableMenuShortcuts(True);
    Check('Skript im Menü Tools', (MI <> nil) and (MI.Parent = M.mnTools));
    if MI <> nil then
    begin
      Check('Skript im Menü: Tastenkürzel', (MI.Action as TAction).ShortCut =
        scCtrl or scAlt or scShift or VK_F11, IntToStr((MI.Action as TAction).ShortCut));
      // chosen by the user: stays over a rescan, also none at all
      Keys := M.CreateHotKeyList;
      try
        for I := 0 to Keys.Count - 1 do
          if PHotKeyRec(Keys.Objects[I])^.a = MI.Action then
            PHotKeyRec(Keys.Objects[I])^.s := 0;
        M.TakeHotKeys(Keys);
      finally
        M.FreeHotKeyList(Keys);
      end;
      RunScript('!CMD.ToolsScriptsRescan');
      MI := FindItem(M.mnTools, 'Own entry');
      Check('Skript im Menü: gelöschtes Kürzel bleibt gelöscht',
        (MI <> nil) and ((MI.Action as TAction).ShortCut = 0));
    end;
    MI := FindItem(M.mnTools, 'Taken key');
    Check('Skript im Menü: vergebenes Kürzel bleibt beim Befehl', (MI <> nil) and
      ((MI.Action as TAction).ShortCut = 0) and (M.acFileOpen.ShortCut <> 0),
      IntToStr(M.acFileOpen.ShortCut));
    MI := FindItem(M.pmHexer.Items, 'Own entry');
    Check('Skript im Kontextmenü', (MI <> nil) and M.pmHexer.Items[MI.MenuIndex - 1].IsLine);
  finally
    DeleteFile(ScriptsFolder + 'th_eigen.ths');
    DeleteFile(ScriptsFolder + 'th_eigen2.ths');
  end;
  RunScript('!CMD.ToolsScriptsRescan');
  Check('Skript wieder aus den Menüs', (FindItem(M.mnTools, 'Own entry') = nil) and
    (FindItem(M.pmHexer.Items, 'Own entry') = nil));
  MI := FindItem(M.mnFile, 'Open group...');
  Check('Dateigruppe: Menüpunkt', MI <> nil);
  if MI <> nil then
  begin
    I := MI.MenuIndex;
    Check('Dateigruppe: Menüfolge', (M.mnFile.Items[I - 2].Action = M.acFileReload) and
      M.mnFile.Items[I - 1].IsLine and (M.mnFile.Items[I + 1].Caption = 'Save group...') and
      M.mnFile.Items[I + 2].IsLine, M.mnFile.Items[I - 2].Caption);
    Check('Dateigruppe: Hinweis', MI.Hint = 'Open a previously saved group of files', MI.Hint);
  end;
  M.CloseAllChildren;
  WriteBytes(Dir + 'gruppe1.bin', 'eins');
  WriteBytes(Dir + 'gruppe2.bin', 'zwei');
  M.OpenFile(Dir + 'gruppe1.bin');
  M.OpenFile(Dir + 'gruppe2.bin');
  DeleteFile(Dir + 'gruppe.thgroup');
  // parameters as in FileSaveGroup: target file, 1 = all without selection
  RunScript('!CMD.FileSaveGroup ''' + Dir + 'gruppe.thgroup'', 1');
  Data := ReadBytes(Dir + 'gruppe.thgroup');
  Check('Dateigruppe: gespeichert, Namen relativ', Pos('["gruppe1.bin", "gruppe2.bin"]', Data) > 0,
    Data);
  M.CloseAllChildren;
  RunScript('!CMD.FileOpenGroup ''' + Dir + 'gruppe.thgroup''');
  Check('Dateigruppe: geöffnet', M.ChildCount = 2, IntToStr(M.ChildCount));
  // a program command takes a variable reference as its value
  DeleteFile(Dir + 'gruppe_ref.thgroup');
  RunScript('VAR t TEXT'#13#10't = ''' + Dir + 'gruppe_ref.thgroup'''#13#10 +
    '!CMD.FileSaveGroup @t, 1');
  Data := ReadBytes(Dir + 'gruppe_ref.thgroup');
  Check('!CMD mit @Variable', Pos('"gruppe1.bin"', Data) > 0, Data);
  M.CloseAllChildren;
  // whole numbers reach a program command as decimal numbers (integer bias,
  // ibm type -1)
  WriteBytes(Dir + 'simx_a.bin', #10#0#0#0#20#0#0#0#30#0#0#0);
  WriteBytes(Dir + 'simx_b.bin', #11#0#0#0#25#0#0#0#30#0#0#0);
  WriteBytes(Dir + 'simi_a.bin', #0#0#0#0#0#0#$10#$41#0#0#0#0#0#0#$50#$41);
  WriteBytes(Dir + 'simi_b.bin', #0#0#0#0#0#0#$20#$41#0#0#0#0#0#0#$90#$41);
  DeleteFile(Dir + 'simx.txt');
  RunScript('VAR o FILE'#13#10'VAR r TEXT'#13#10 +
    '!CMD.FileOpen ''' + Dir + 'simx_b.bin'''#13#10 +
    '!CMD.FileOpen ''' + Dir + 'simx_a.bin'''#13#10 +
    '!CMD.CompareCompareSimilarity ''' + Dir + 'simx_b.bin'', 2, 1, 0, 0'#13#10 +
    'r = ''L n=''+dec(compare_count)+'' ''+dec(compare_start(0))+''-''+dec(compare_end(0))'#13#10 +
    '!CMD.FileOpen ''' + Dir + 'simi_b.bin'''#13#10 +
    '!CMD.FileOpen ''' + Dir + 'simi_a.bin'''#13#10 +
    '!CMD.CompareCompareSimilarity ''' + Dir + 'simi_b.bin'', -1, 1, 0, 0'#13#10 +
    'r = r+'' I n=''+dec(compare_count)+'' ''+dec(compare_start(0))+''-''+dec(compare_end(0))'#13#10 +
    'o = fileopen(''' + Dir + 'simx.txt'',''c'')'#13#10'fileWrite o, r'#13#10'fileclose o');
  if FileExists(Dir + 'simx.txt') then
    Data := ReadBytes(Dir + 'simx.txt')
  else
    Data := 'keine Ausgabe: ' + M.LastMessage;
  Check('Vergleich per Skript: ganze Zahl und IBM', (Pos('L n=1 4-', Data) = 1) and
    (Pos(' I n=1 8-15', Data) > 0), Data);
  M.CloseAllChildren;
  MI := FindItem(M.mnSearchTools, 'Find editor');
  Check('Editor finder: Menüpunkt', MI <> nil);
  if MI <> nil then
  begin
    Check('Editor finder: unter Extract strings',
      MI.Parent.Items[MI.MenuIndex - 1].Caption = 'Extract strings', MI.Parent.Items[MI.MenuIndex - 1].Caption);
    MI.Action.Update;  // in the program from the idle loop
    Check('Editor finder: freigegeben', MI.Enabled);
    MI.Click;
    Application.ProcessMessages;
    Wnd := FindWindow(nil, 'Editor finder');
    Check('Editor finder: Fenster sichtbar', (Wnd <> 0) and IsWindowVisible(Wnd), IntToStr(Wnd));
    if Wnd <> 0 then
      Check('Editor finder: Besitzer ist das Hauptfenster',
        HWND(GetWindowLongPtr(Wnd, GWLP_HWNDPARENT)) = M.Handle,
        IntToHex(GetWindowLongPtr(Wnd, GWLP_HWNDPARENT), 8));
    Check('Editor finder: Haken gesetzt', MI.Checked);
    MI.Click;
    Application.ProcessMessages;
    // kept, only hidden
    Check('Editor finder: Fenster weg', not IsWindowVisible(Wnd) and not MI.Checked);
  end;
  MI := FindItem(M.mnTools, 'Status window');
  Check('Statusfenster: Menüpunkt', MI <> nil);
  if MI <> nil then
  begin
    Check('Statusfenster: unter dem Wert-Editor',
      M.mnTools.Items[MI.MenuIndex - 1].Action = M.acToolsValueEditor);
    MI.Action.Update;
    MI.Click;
    Application.ProcessMessages;
    Wnd := FindWindow(nil, 'Status window');
    Check('Statusfenster: sichtbar', (Wnd <> 0) and IsWindowVisible(Wnd));
    if Wnd <> 0 then
    begin
      SendMessage(M.Handle, WM_SYSCOMMAND, SC_MINIMIZE, 0);
      for I := 1 to 20 do
      begin
        Application.ProcessMessages;
        Sleep(10);
      end;
      Check('Statusfenster: beim Minimieren versteckt', not IsWindowVisible(Wnd));
      Check('Taskleiste: das Hauptfenster selbst', IsIconic(M.Handle) and
        (GetWindow(M.Handle, GW_OWNER) = 0) and not IsWindowVisible(WidgetSet.AppHandle));
      // a window that is on no screen was an access violation in the lcl
      DiskChild := M.NewEditorWindow('', True).Parent as TfmChild;
      Check('Minimiert: neues Editorfenster', DiskChild <> nil);
      RestoreProgram;
      for I := 1 to 20 do
      begin
        Application.ProcessMessages;
        Sleep(10);
      end;
      Check('Statusfenster: beim Wiederherstellen wieder da', IsWindowVisible(Wnd));
      Check('Minimiert: neues Editorfenster hat eine normale Größe',
        (DiskChild.Width > 200) and (DiskChild.Height > 100),
        Format('%d x %d', [DiskChild.Width, DiskChild.Height]));
      DiskChild.Close;
      Application.ProcessMessages;
      MinimizedNextToMaximized;
      M.WindowState := wsMaximized;
      ShowProgram;
      Check('Hervorholen: bleibt maximiert', IsZoomed(M.Handle));
      SendMessage(M.Handle, WM_SYSCOMMAND, SC_MINIMIZE, 0);
      Application.ProcessMessages;
      ShowProgram;
      Application.ProcessMessages;
      Check('Hervorholen: aus minimiert wieder maximiert', IsZoomed(M.Handle));
      M.WindowState := wsNormal;
      Application.ProcessMessages;
      // in front of the main window only, not of other programs; also if the
      // window is made anew
      for I := 1 to 2 do
      begin
        Check('Statusfenster: nicht vor anderen Programmen, ' + IntToStr(I),
          GetWindowLongPtr(Wnd, GWL_EXSTYLE) and WS_EX_TOPMOST = 0);
        Check('Statusfenster: Besitzer ist das Hauptfenster, ' + IntToStr(I),
          HWND(GetWindowLongPtr(Wnd, GWLP_HWNDPARENT)) = M.Handle);
        if I = 1 then
        begin
          RecreateWnd(FindControl(Wnd));
          Application.ProcessMessages;
          Wnd := FindWindow(nil, 'Status window');
        end;
      end;
    end;
    MI.Click;
    Application.ProcessMessages;
  end;

  // highlight values: menu entries
  MI := nil;
  for I := 0 to M.mnView.Count - 1 do
    if M.mnView.Items[I].Caption = 'Highlight values' then
      MI := M.mnView.Items[I];
  Check('Highlighter: Menüpunkt unter View', MI <> nil);
  SA := TSettingsAnswer.Create;
  SetDialogAnswer('TdlgSettings', SA.Editor);
  RunScript('!CMD.FileNew');
  DiskChild := M.ActiveMDIChild as TfmChild;
  RunScript('!CMD.ToolsEditorSettings');
  Check('Editor-Einstellungen: Seiten',
    SA.Text = 'Editor settings: Layout, Colors, Highlighted values', SA.Text);
  Check('Editor-Einstellungen: beide Seiten in der Datei', not DiskChild.Editor.ShowRuler and
    (DiskChild.Editor.Colors.ChangedText = $123456), IntToHex(DiskChild.Editor.Colors.ChangedText, 6));
  // a new file has them only after "Also apply to: new files"
  RunScript('!CMD.FileNew');
  DiskChild := M.ActiveMDIChild as TfmChild;
  Check('Editor-Einstellungen: neue Datei ohne sie', DiskChild.Editor.ShowRuler);
  SA.AsDefault := True;
  RunScript('!CMD.ToolsEditorSettings "colors"');
  RunScript('!CMD.FileNew');
  DiskChild := M.ActiveMDIChild as TfmChild;
  Check('Editor-Einstellungen: als Standard für neue', not DiskChild.Editor.ShowRuler and
    (DiskChild.Editor.Colors.ChangedText = $123456), IntToHex(DiskChild.Editor.Colors.ChangedText, 6));
  // the tools menu is made anew while the dialog has given its commands shortcuts
  SetDialogAnswer('TdlgSettings', SA.Menus);
  RunScript('!CMD.ToolsSettings "menus"');
  Check('Einstellungen: Seite aus dem Skript', SA.Text = 'Menus and tools', SA.Text);
  Check('Menüs: Tools weg', not ToolsMenu.Shown);
  SA.Text := '';
  M.acToolsSettings.Execute;
  Check('Einstellungen: zuletzt gezeigte Seite', SA.Text = 'Menus and tools', SA.Text);
  Check('Menüs: Tools wieder da', ToolsMenu.Shown);
  // the scripts that are tools of the ai: kept, and taken over at once
  MO := M.McpOptions;
  MO.Scripts.Names := 'a.ths|b.ths';
  M.TakeMcp(MO);
  Check('AI tools: Skripte als Werkzeuge gemerkt', (M.McpOptions.Scripts.Names = 'a.ths|b.ths') and ToolsOn.Has('b.ths'));
  MO.Scripts.Names := '';
  M.TakeMcp(MO);
  Check('AI tools: keine Skripte mehr', (M.McpOptions.Scripts.Names = '') and not ToolsOn.Has('b.ths'));
  // the page of the ai tools: for the user only
  SetDialogAnswer('TdlgSettings', SA.AiPageShown);
  RunScript('!CMD.ToolsSettings "aitools"');
  Check('AI tools: Seite für den Nutzer', SA.Text = 'AI tools: True', SA.Text);
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
  PushActor(akAi);
  try
    SA.Text := '';
    RunScriptE('!CMD.ToolsSettings "aitools"');
    Check('AI tools: KI öffnet die Seite nicht', SA.Text = '', SA.Text);
    RunScriptE('!CMD.ToolsSettings');
    Check('AI tools: fehlt im Dialog einer KI', (SA.Text <> '') and
      (Copy(SA.Text, Length(SA.Text) - 6, 7) = ': False'), SA.Text);
  finally
    PopActor;
    PermitAsk := nil;
  end;
  SetDialogAnswer('TdlgSettings', SA.ToolBarNew);
  RunScript('!CMD.ToolsSettings "toolbar"');
  Check('Symbolleiste: Knopf verschoben', (M.ToolBar1.Buttons[0].Action = M.acFileOpen) and
    (M.ToolBar1.Buttons[1].Action = M.acFileNew));
  Check('Symbolleiste: gespeichert', Pos('acFileOpen', LoadConfigString(M, STR_INI_TB, '')) = 1);
  SetDialogAnswer('TdlgSettings', SA.ToolBarDefault);
  M.ToolBar1.OnDblClick(M.ToolBar1);
  Check('Symbolleiste: Doppelklick, Reset', (M.ToolBar1.Buttons[0].Action = M.acFileNew) and
    (M.ToolBar1.ButtonCount = 17), IntToStr(M.ToolBar1.ButtonCount));
  SetDialogAnswer('TdlgSettings', nil);
  SA.Free;

  // help as html pages in the folder help of the source tree
  HelpCatch := THelpCatch.Create;
  HelpHook := HelpCatch.Catch;
  HelpFolderOverride := ExpandFileName(ExeDir + '..\..\help');
  Help_Jump('TfmTinyHexer1Main');
  Check('Hilfe: Seite zum Fenster', SameText(HelpCatch.Topic, HelpFolderOverride + '\main_window.html')
    and FileExists(HelpCatch.Topic), HelpCatch.Topic);
  Help_Jump('gibtesnicht');
  Check('Hilfe: fehlende Seite zeigt den Index', SameText(HelpCatch.Topic, HelpFolderOverride + '\index.html'),
    HelpCatch.Topic);
  ShowHelpContext(2003);
  Check('Hilfe: Kontextnummer einer Meldung', SameText(HelpCatch.Topic, HelpFolderOverride + '\messages\compare_different_file_smaller.html')
    and FileExists(HelpCatch.Topic), HelpCatch.Topic);
  HelpHook := nil;
  HelpFolderOverride := '';
  HelpCatch.Free;

  // scripts: editor as file, properties, special variables, CMD commands
  M.CloseAllChildren;
  WriteBytes(Dir + 'skript.bin', '0123456789');
  M.OpenFile(Dir + 'skript.bin');
  M.ActiveEditor.SelStart := 2;
  M.ActiveEditor.SelEnd := 4;
  M.MessageCount := 0;
  RunScript('VAR f FILE, b BYTE, t TEXT'#13#10 +
    'f = FILEOPEN(''::current'', ''rw'')'#13#10 +
    'FILESETPROP f, ''position'', 1'#13#10 +
    'FILEREAD f b'#13#10 +
    'FILESETPROP f, ''position'', 1'#13#10 +
    'b = b + 16'#13#10 +
    'FILEWRITE f b'#13#10 +
    't = TEXT(FILEGETPROP(f, ''selstart''))+''/''+TEXT(FILEGETPROP(f, ''selcount''))+''/''+TEXT(FILEGETPROP(f, ''size''))'#13#10 +
    't = t + ''/'' + TEXT(FILE_COUNT)'#13#10 +
    'FILESETPROP f, ''!mein'', ''wert'''#13#10 +
    't = t + ''/'' + FILEGETPROP(f, ''!mein'')'#13#10 +
    'FILECLOSE f'#13#10 +
    '!CMD.EditGoto 7'#13#10 +
    'MSGBOX t');
  Data := EdText(M.ActiveEditor);
  Check('Skript: Byte im Editor geändert', Data = '0A23456789', Data + ' ' + M.LastMessage);
  Check('Skript: Eigenschaften und FILE_COUNT', M.LastMessage =
    Format('0x00000002/0x00000003/0x0000000A/0x%.8x/wert', [M.ChildCount]), M.LastMessage);
  Check('Skript: CMD.EditGoto', M.ActiveEditor.GetCursorPos = 7, IntToStr(M.ActiveEditor.GetCursorPos));
  M.ActiveEditor.Undo;
  Check('Skript: Änderung rückgängig', EdText(M.ActiveEditor) = '0123456789', EdText(M.ActiveEditor));
  M.MessageCount := 0;
  Data := '';
  try
    RunScript('VAR x BYTE'#13#10'x = 1 / 0');
  except
    on E: Exception do
      Data := StringReplace(E.Message, #13#10, ' | ', [rfReplaceAll]);
  end;
  // EScript goes to Application.OnException
  Check('Skript: Fehler gemeldet', Pos('Division by zero', Data) > 0, Data);
  I := M.ChildCount;
  RunScript('VAR f FILE'#13#10'f = FILEOPEN(''::new'', ''c'')'#13#10'FILEWRITE f ''abc'''#13#10'FILECLOSE f');
  Check('Skript: ::new', (M.ChildCount = I + 1) and (EdText(M.ActiveEditor) = 'abc'),
    EdText(M.ActiveEditor) + ' ' + IntToStr(M.ChildCount - I));
  RunScript('VAR g FILE, f FILE'#13#10 +
    'g = FILEOPEN(''::buffer'')'#13#10 +
    'FILEWRITE g ''buf'''#13#10 +
    'f = FILEOPEN(''::new'', ''c'')'#13#10 +
    'FILEWRITE f g'#13#10 +
    'FILECLOSE f'#13#10 +
    'FILECLOSE g');
  Check('Skript: ::buffer ganz geschrieben', EdText(M.ActiveEditor) = 'buf', EdText(M.ActiveEditor));
  // numbers that are not there, also those that an integer cannot hold
  RunScript('VAR f FILE, m TEXT'#13#10'm = FILES(-1)+''|''+FILES(longword(4294967295))+''|''+' +
    'TEXTLINE(''a'', sigqword(''4294967296''))'#13#10 +
    'f = FILEOPEN(''::current'', ''rw'')'#13#10'FILESETPROP f, ''size'', 0'#13#10'FILEWRITE f m');
  Check('Skript: Nummern außerhalb', EdText(M.ActiveEditor) = '||', EdText(M.ActiveEditor));
  RunScript('VAR f FILE, m TEXT'#13#10'm = TEXTREPLACE(''1 2  3'', '' '', '''')+''|''+' +
    'TEXTREPLACE(''aXaxa'', ''a'', ''aa'')+''|''+TEXTREPLACE('''', ''a'', ''b'')'#13#10 +
    'f = FILEOPEN(''::current'', ''rw'')'#13#10'FILESETPROP f, ''size'', 0'#13#10'FILEWRITE f m');
  Check('Skript: TEXTREPLACE', EdText(M.ActiveEditor) = '123|aaXaaxaa|', EdText(M.ActiveEditor));
  Data := RunScriptE('MSGBOX TEXTREPLACE(''a'', '''', ''b'')');
  Check('Skript: TEXTREPLACE ohne Suchtext', Pos('the text to replace is empty', Data) > 0, Data);
  // a buffer written into itself: its memory moves while it grows
  RunScript('VAR g FILE, f FILE, t TEXT, n DWORD'#13#10 +
    'g = FILEOPEN(''::buffer'')'#13#10'FILEWRITE g, (''abcdefghij''*500)'#13#10 +
    'FILEWRITE g g'#13#10'FILESEEK g, 0'#13#10'n = FILEREAD(g, @t, 20000)'#13#10 +
    'f = FILEOPEN(''::current'', ''rw'')'#13#10'FILESETPROP f, ''size'', 0'#13#10 +
    'FILEWRITE f, (t==(''abcdefghij''*1000))+48'#13#10'FILECLOSE g');
  Check('Skript: ::buffer in sich selbst geschrieben', Copy(EdText(M.ActiveEditor), 1, 1) = '1',
    EdText(M.ActiveEditor));
  // before the start: the position stays; behind the end: filled with zeros
  RunScript('VAR g FILE, f FILE, t TEXT'#13#10 +
    'g = FILEOPEN(''::buffer'')'#13#10 +
    'FILEWRITE g ''abcdef'''#13#10 +
    'FILESEEK g, 2'#13#10'FILESEEK g, -5'#13#10'FILEWRITE g ''X'''#13#10 +
    'FILESEEK g, 8'#13#10'FILESETPROP g, ''size'', 10'#13#10'FILESEEK g, 0'#13#10 +
    't = '''''#13#10'FILEREAD g, t, 10'#13#10 +
    'f = FILEOPEN(''::current'', ''rw'')'#13#10 +
    'FILESEEK f, 1'#13#10'FILESEEK f, -5'#13#10'FILEWRITE f ''Y'''#13#10 +
    'FILESETPROP f, ''size'', 0'#13#10'FILEWRITE f, BIN2HEX(t)+DEC(FILEPOS(g))'#13#10 +
    'FILECLOSE g');
  Check('Skript: Position vor dem Anfang, Auffüllen mit Nullen',
    EdText(M.ActiveEditor) = '6162586465660000000010', EdText(M.ActiveEditor));
  RunScript('VAR f FILE'#13#10'f = FILEOPEN(''::current'', ''rw'')'#13#10 +
    'FILESETPROP f, ''size'', 0'#13#10'FILEWRITE f ''buf''');
  RunScript('VAR e FILE, f FILE'#13#10 +
    'e = FILEOPEN(''::current'')'#13#10 +
    'f = FILEOPEN(''::new'', ''c'')'#13#10 +
    'FILEWRITE f e'#13#10 +
    'FILEWRITE f ''!''');
  Check('Skript: Editor ganz geschrieben', EdText(M.ActiveEditor) = 'buf!', EdText(M.ActiveEditor));
  for I := 0 to M.ChildCount - 1 do
    M.ChildAt(I).Editor.Modified := False;
  M.CloseAllChildren;

  // a script of an ai: the properties of the structure viewer are free, all others ask
  WriteBytes(Dir + 'eigen.bin', 'abc');
  WriteBytes(Dir + 'eigen2.bin', 'def');
  M.NewEditorWindow('', True);
  AskedAll := '';
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
  PushActor(akAi);
  try
    Data := RunScriptE('VAR b FILE'#13#10'b = FILEOPEN(''::browser'', ''w'')'#13#10 +
      'FILESETPROP b, ''raw'', 1'#13#10'FILESETPROP b, ''AcceptTags'', 1'#13#10 +
      'FILESETPROP b, ''left'', 11'#13#10'FILESETPROP b, ''top'', 12'#13#10 +
      'FILESETPROP b, ''height'', 210'#13#10'FILESETPROP b, ''width'', 220'#13#10 +
      'FILESETPROP b, ''visible'', 0'#13#10 +
      'MSGBOX TEXT(FILEGETPROP(b, ''accepttags''))'#13#10'FILECLOSE b');
    Check('KI: Strukturansicht ohne Frage', Pos('FILESETPROP', UpperCase(AskedAll)) +
      Pos('Set the property', AskedAll) = 0, AskedAll);
    Check('KI: Strukturansicht gesetzt', Data = '0x01', Data);
    AskedAll := '';
    Data := RunScriptE('VAR b FILE, e FILE, u FILE, c FILE'#13#10 +
      'b = FILEOPEN(''::browser'', ''w'')'#13#10'FILESETPROP b, ''clipboard'', 1'#13#10 +
      'e = FILEOPEN(''::current'', ''w'')'#13#10'FILESETPROP e, ''Left'', 1');
    Check('KI: Editor und andere Eigenschaften fragen', AskedAll =
      'Set the property clipboard of the structure viewer; Set the property Left of an editor; ',
      AskedAll);
    AskedAll := '';
    // the size of the editor or a buffer is data like FILEWRITE (an import into a new editor)
    Data := RunScriptE('VAR e FILE, u FILE'#13#10'e = FILEOPEN(''::current'', ''w'')'#13#10 +
      'FILESETPROP e, ''size'', 3'#13#10'FILESETPROP e, ''position'', 0'#13#10 +
      'u = FILEOPEN(''::buffer'')'#13#10'FILESETPROP u, ''size'', 2');
    Check('KI: Größe und Position fragen nicht', AskedAll = '', AskedAll + Data);
    M.ActiveEditor.Modified := False; // else closing it asks
    AskedAll := '';
    Data := RunScriptE('VAR u FILE'#13#10'u = FILEOPEN(''::buffer'')'#13#10 +
      'FILESETPROP u, ''visible'', 1');
    Check('KI: Puffer fragt', AskedAll = 'Set the property visible of a buffer; ', AskedAll);
    AskedAll := '';
    Data := RunScriptE('VAR c FILE'#13#10'c = FILEOPEN(''::clipboard'', ''r'')'#13#10 +
      'FILESETPROP c, ''raw'', 1');
    Check('KI: Zwischenablage fragt', Pos('Set the property raw of the clipboard; ', AskedAll) > 0,
      AskedAll);
    AskedAll := '';
    Data := RunScriptE('VAR f FILE'#13#10'f = FILEOPEN(''' + Dir + 'eigen.bin'', ''r'')'#13#10 +
      'FILESETPROP f, ''raw'', 1');
    Check('KI: Datei fragt', Pos('Set the property raw of a file; ', AskedAll) > 0, AskedAll);
    AskedAll := '';
    Data := RunScriptE('VAR b FILE'#13#10'b = FILEOPEN(''::browser'', ''w'')'#13#10 +
      'FILECLOSE b'#13#10'FILESETPROP b, ''raw'', 1');
    Check('KI: geschlossene Strukturansicht fragt', AskedAll =
      'Set the property raw of a file or editor; ', AskedAll + Data);
    ReadOnlyInTools(Dir + 'eigen.bin', Dir + 'eigen2.bin');
    CurrentWithoutFocus;
    M.CloseAllChildren;
  finally
    PopActor;
    PermitAsk := nil;
  end;
  AnswersOfCommands;
  BusyMessage;
  ScriptInReadOnlyView;
  SaveAsInReadOnlyView;
  UndoOfScripts;
  SaveInScript;
  FileChangesGoOn;
  CancelPasteOverFile;
  SelectionOverOwnFile;
  DefaultsKeepBookmarks;
  ReplaceAllKeepsBookmarks;
  UnitLargerThanRow;
  DefaultIsNo;
  SecondErrorEnds;
  FileToolsOfMcp;
  PermitAsk := {$IFDEF FPC_OBJFPC}@{$ENDIF}AllowTest;
  try
    OwnScriptAndFolders;
  finally
    PermitAsk := nil;
  end;
  M.CloseAllChildren;

  // drive mode with a file as image: 3 sectors of 4 bytes
  WriteBytes(Dir + 'disk.img', 'AAAABBBBCCCC');
  DiskInfo := Default(TOpenDiskInfo);
  DiskInfo.Caption := 'img';
  DiskInfo.Device := Dir + 'disk.img';
  DiskInfo.BytesPerSector := 4;
  DiskInfo.FirstSector := 0;
  DiskInfo.LastSector := 2;
  DiskInfo.SectorsAtOnce := 1;
  DiskInfo.ReadOnly := True;
  DiskChild := M.NewEditorWindow('', True).Parent as TfmChild;
  DiskChild.OpenDiskImage(DiskInfo, 1);
  Check('Abbild: Sektor 1 gelesen', EdText(DiskChild.Editor) = 'BBBB', EdText(DiskChild.Editor));
  Check('Abbild: Titel', DiskChild.Caption = '>Image img, sector 1/3', DiskChild.Caption);
  Check('Abbild: Schreibschutz, feste Größe', DiskChild.Editor.ReadOnlyView and
    DiskChild.Editor.NoSizeChange and not DiskChild.Editor.Modified, '');
  Check('Abbild: Name zum Speichern', DiskChild.ProposedFileName = 'img sector 1.bin', DiskChild.ProposedFileName);
  Check('Abbild: vorher und weiter möglich', DiskChild.HasPreviousSector and DiskChild.HasNextSector, '');
  DiskChild.NextSector;
  Check('Abbild: nächster Sektor', (EdText(DiskChild.Editor) = 'CCCC') and (DiskChild.CurrentSector = 2)
    and not DiskChild.HasNextSector, EdText(DiskChild.Editor));
  DiskChild.PreviousSector;
  DiskChild.PreviousSector;
  Check('Abbild: erster Sektor', (EdText(DiskChild.Editor) = 'AAAA') and not DiskChild.HasPreviousSector,
    EdText(DiskChild.Editor));
  DiskChild.GotoLastPossibleSector;
  Check('Abbild: letzter möglicher Sektor', DiskChild.CurrentSector = 2, IntToStr(DiskChild.CurrentSector));
  Check('Abbild: absolute Größe', DiskChild.AbsoluteSize = 12, IntToStr(DiskChild.AbsoluteSize));
  DiskChild.ReadOnlyView := False;
  DiskChild.Editor.WriteBuffer(PAnsiChar('z')^, 0, 1);
  DiskChild.WriteSector;
  Check('Abbild: Sektor schreiben', (ReadBytes(Dir + 'disk.img') = 'AAAABBBBzCCC') and
    not DiskChild.Editor.Modified, ReadBytes(Dir + 'disk.img'));
  // several sectors at once, cut at the end
  DiskInfo.SectorsAtOnce := 2;
  DiskChild.OpenDiskImage(DiskInfo, 2);
  Check('Abbild: am Ende gekürzt', (EdText(DiskChild.Editor) = 'zCCC') and
    (DiskChild.SectorsInView = 1), EdText(DiskChild.Editor) + ' ' + DiskChild.Caption);
  DiskChild.OpenDiskImage(DiskInfo, 0);
  Check('Abbild: zwei Sektoren', (EdText(DiskChild.Editor) = 'AAAABBBB') and
    (DiskChild.Caption = '>Image img, sectors 0-1/3'), DiskChild.Caption);
  // a short last read counts as a sector in the caption
  WriteBytes(Dir + 'disk2.img', 'AAAABBBBCC');
  DiskInfo.Device := Dir + 'disk2.img';
  DiskChild.OpenDiskImage(DiskInfo, 2);
  Check('Abbild: Titel bei kurzem Ende', (EdText(DiskChild.Editor) = 'CC') and
    (DiskChild.Caption = '>Image img, sector 2/3'), DiskChild.Caption);
  DiskChild.Editor.Modified := False;
  M.CloseAllChildren;
  // file as drive by script, the first sector is the start position only
  RunScript('!CMD.DiskOpenFileAsDrive ''' + Dir + 'disk.img'', 1, 1, 4');
  Check('Abbild per Skript: Sektor 1', (M.ActiveChild <> nil) and
    (EdText(M.ActiveChild.Editor) = 'BBBB'), BoolToStr(M.ActiveChild <> nil, True));
  if M.ActiveChild <> nil then
    M.ActiveChild.Editor.Modified := False;
  M.CloseAllChildren;

  // the euro sign typed into the character pane becomes 0x80
  DiskChild := M.NewEditorWindow('', True).Parent as TfmChild;
  DiskChild.Editor.InsertMode := True;
  SendMessageW(DiskChild.Editor.Handle, WM_CHAR, Ord('4'), 0);
  DiskChild.Editor.InsertMode := False;
  DiskChild.Editor.InCharField := True;
  DiskChild.Editor.SelStart := 0;
  SendMessageW(DiskChild.Editor.Handle, WM_CHAR, $20AC, 0);
  Check('Euro in der Zeichenspalte', (DiskChild.Editor.DataSize = 1) and
    DiskChild.Editor.InCharField and (DiskChild.Editor.Data[0] = $80),
    IntToStr(DiskChild.Editor.DataSize) + ' ' + IntToHex(DiskChild.Editor.Data[0], 2));
  DiskChild.Editor.Modified := False;
  M.CloseAllChildren;
  // and in UTF-16 mode it is stored as AC 20 (little endian)
  DiskChild := M.NewEditorWindow('', True).Parent as TfmChild;
  try
    DiskChild.Editor.InsertMode := True;
    SendMessageW(DiskChild.Editor.Handle, WM_CHAR, Ord('4'), 0);
    SendMessageW(DiskChild.Editor.Handle, WM_CHAR, Ord('1'), 0);
    SendMessageW(DiskChild.Editor.Handle, WM_CHAR, Ord('0'), 0);
    SendMessageW(DiskChild.Editor.Handle, WM_CHAR, Ord('0'), 0);
    DiskChild.Editor.Charset := csUtf16LE;
    DiskChild.Editor.InsertMode := False;
    DiskChild.Editor.InCharField := True;
    DiskChild.Editor.SelStart := 0;
    SendMessageW(DiskChild.Editor.Handle, WM_CHAR, $20AC, 0);
    Check('Euro im Unicode-Modus', StrToHexDump(EdText(DiskChild.Editor)) = 'AC20',
      StrToHexDump(EdText(DiskChild.Editor)));
  except
    on E: Exception do
      Check('Euro im Unicode-Modus', False, E.ClassName + ': ' + E.Message);
  end;
  DiskChild.Editor.Modified := False;
  M.CloseAllChildren;

  // ctrl+z is not built into the editor of a window any more, only the
  // (changeable) shortcut of "Undo" works
  DiskChild := M.NewEditorWindow('', True).Parent as TfmChild;
  DiskChild.Editor.InsertMode := True;
  SendMessageW(DiskChild.Editor.Handle, WM_CHAR, Ord('4'), 0);
  SendMessageW(DiskChild.Editor.Handle, WM_CHAR, Ord('1'), 0);
  Key := Ord('Z');
  TEditorHack(DiskChild.Editor).KeyDown(Key, [ssCtrl]);
  Check('Strg+Z nicht fest im Editor', not DiskChild.Editor.EditShortCuts and
    (EdText(DiskChild.Editor) = 'A'), StrToHexDump(EdText(DiskChild.Editor)));
  M.acEditUndo.Execute;
  Check('Rückgängig über die Aktion', EdText(DiskChild.Editor) <> 'A',
    StrToHexDump(EdText(DiskChild.Editor)));
  DiskChild.Editor.Modified := False;
  M.CloseAllChildren;

  // process memory: an own block with known content
  ProcBuf := VirtualAlloc(nil, 4096, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  StrPCopy(ProcBuf, 'MPTH-Prozess');
  ProcInfo := Default(TMyProcessMemoryInfo);
  ProcInfo.cPID := GetCurrentProcessId;
  ProcInfo.szProc := ExtractFileName(ParamStr(0));
  ProcInfo._BaseAddress := ProcBuf;
  ProcInfo._MaxBlockSize := 4096;
  DiskChild := M.NewEditorWindow('', True).Parent as TfmChild;
  DiskChild.OpenProcessMemory(ProcInfo);
  Check('Prozess: Inhalt und Größe', DiskChild.IsVirtual and (Copy(EdText(DiskChild.Editor), 1, 12) =
    'MPTH-Prozess') and (DiskChild.Editor.DataSize = 4096), Copy(EdText(DiskChild.Editor), 1, 12));
  Check('Prozess: Titel', Pos(Format('(PID %d)', [GetCurrentProcessId]), DiskChild.Caption) > 0, DiskChild.Caption);
  Check('Prozess: feste Größe, kein Einfügen', DiskChild.Editor.ReadOnlyFile and
    DiskChild.Editor.NoSizeChange and not DiskChild.Editor.AllowInsertMode, '');
  Check('Prozess: Basisadresse', DiskChild.VMemBaseAddress = Cardinal(PtrUInt(ProcBuf)), '');
  DiskChild.Editor.WriteBuffer(PAnsiChar('m')^, 0, 1);
  DiskChild.WriteProcessMemory(DiskChild.VMemBaseAddress, False);
  Check('Prozess: ganz zurückgeschrieben', (PAnsiChar(ProcBuf)[0] = 'm') and
    not DiskChild.Editor.Modified, PAnsiChar(ProcBuf));
  DiskChild.Editor.WriteBuffer(PAnsiChar('XY')^, 5, 2);
  DiskChild.Editor.SelStart := 5;
  DiskChild.Editor.SelEnd := 5;
  DiskChild.WriteProcessMemory(DiskChild.VMemBaseAddress, True);
  Check('Prozess: nur Auswahl zurückgeschrieben', Copy(StrPas(PAnsiChar(ProcBuf)), 1, 12) = 'mPTH-Xrozess',
    StrPas(PAnsiChar(ProcBuf)));
  DiskChild.Editor.Modified := False;
  M.CloseAllChildren;
  VirtualFree(ProcBuf, 0, MEM_RELEASE);
  CheckProcessSearch(M);
  CheckProcessSearchLast(M);
  CheckProcessWrite(M);

  // !CMD: unknown command, commands with parameters without dialog
  Data := RunScriptE('!CMD.GibtEsNicht');
  Check('CMD: unbekannter Befehl', Pos('Unknown command "GIBTESNICHT"', Data) > 0, Data);
  I := M.ChildCount;
  Data := RunScriptE('!CMD.FileNewAdvanced 16, 0xAA');
  Check('CMD: FileNewAdvanced ohne Dialog', (M.ChildCount = I + 1) and
    (EdText(M.ActiveEditor) = StringOfChar(#$AA, 16)), Data);
  Data := RunScriptE('!CMD.FileNewAdvanced 4, 0x41, 3'#13#10'!CMD.EditGoto 0'#13#10 +
    '!CMD.EditFindReplace ''AA'', 0, 1');
  Check('CMD: Suchen als Text', M.ActiveEditor.SelCount = 2, IntToStr(M.ActiveEditor.SelCount) + ' ' + Data);
  // recorded without a wildcard: the line ends with a comma. The argument
  // before it is not the wildcard
  WriteBytes(Dir + 'komma.bin', 'ABA1?');
  M.OpenFile(Dir + 'komma.bin');
  Data := RunScriptE('!CMD.EditGoto 0'#13#10'!CMD.EditFindReplace ''A1'', 0, 1,');
  Check('CMD: Suche mit Komma am Ende', (Min(M.ActiveEditor.SelStart, M.ActiveEditor.SelEnd) = 2) and
    (M.ActiveEditor.SelCount = 2), IntToStr(M.ActiveEditor.SelStart) + ' ' + Data);
  // an empty replacement only searches
  Data := RunScriptE('!CMD.EditGoto 0'#13#10'!CMD.EditFindReplace ''A1'', 0, 1, ''?'',');
  Check('CMD: Komma am Ende ersetzt nicht', EdText(M.ActiveEditor) = 'ABA1?',
    EdText(M.ActiveEditor) + ' ' + Data);
  // A U+0141 A b: a wildcard for a character or, without the last parameter, for a byte.
  // the lines as a macro records them
  WriteBytes(Dir + 'platzhalter.bin', 'A'#0'A'#1'A'#0'b'#0);
  M.OpenFile(Dir + 'platzhalter.bin');
  Data := RunScriptE('!CMD.EditGoto 0'#13#10'!CMD.EditFindReplace "A?", 0, 1, "''?",,,, 6');
  Check('CMD: Platzhalter für ein Byte', (Min(M.ActiveEditor.SelStart, M.ActiveEditor.SelEnd) = 4) and
    (M.ActiveEditor.SelCount = 4), IntToStr(M.ActiveEditor.SelStart) + ' ' + Data);
  Data := RunScriptE('!CMD.EditGoto 0'#13#10'!CMD.EditFindReplace "A?", 0, 1, "''?",,,, 6,,, 1');
  Check('CMD: Platzhalter für ein Zeichen', (Min(M.ActiveEditor.SelStart, M.ActiveEditor.SelEnd) = 0) and
    (M.ActiveEditor.SelCount = 4), IntToStr(M.ActiveEditor.SelStart) + ' ' + Data);
  Data := RunScriptE('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1, 6');
  Check('CMD: alle Stellen, Byte', fmPosList.lvPositions.Items.Count = 1,
    IntToStr(fmPosList.lvPositions.Items.Count) + ' ' + Data);
  Data := RunScriptE('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1, 6, 1');
  Check('CMD: alle Stellen, Zeichen', fmPosList.lvPositions.Items.Count = 2,
    IntToStr(fmPosList.lvPositions.Items.Count) + ' ' + Data);
  Data := RunScriptE('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1, "XYZ"');
  Check('CMD: alle Stellen, unbekannter Zeichensatz', Pos('XYZ', Data) > 0, Data);
  Data := RunScriptE('!CMD.EditGoto 0'#13#10'!CMD.EditFindReplace "A?", 0, 1, "''?", "x", 1, 1, 6, 6,, 1');
  Check('CMD: Zeichen ersetzen', EdText(M.ActiveEditor) = 'x'#0'x'#0, Data);
  Data := RunScriptE('!CMD.FileClose ''gibtesnicht.bin''');
  Check('CMD: FileClose mit unbekanntem Fenster', Pos('No child window named "gibtesnicht.bin"', Data) > 0, Data);
  for I := 0 to M.ChildCount - 1 do
    M.ChildAt(I).Editor.Modified := False;
  M.CloseAllChildren;
  // ::editor creates no window; without a window: "No current editor"
  Data := RunScriptE('VAR f FILE'#13#10'f = FILEOPEN(''::editor'', ''r'')'#13#10 +
    'MSGBOX TEXT(FILEGETPROP(f, ''size''))');
  Check('Skript: ::editor ohne Fenster', (M.ChildCount = 0) and (Pos('No current editor', Data) > 0),
    IntToStr(M.ChildCount) + ' ' + Data);
  WriteBytes(Dir + 'skript.bin', '0123456789');
  M.OpenFile(Dir + 'skript.bin');
  Data := RunScriptE('VAR f FILE'#13#10'f = FILEOPEN(''::editor'', ''r'')'#13#10 +
    'MSGBOX TEXT(FILEGETPROP(f, ''size''))');
  Check('Skript: ::editor nimmt das aktive', (M.ChildCount = 1) and (Data = '0x0000000A'),
    IntToStr(M.ChildCount) + ' ' + Data);
  // custom properties: text in upper case, integers as "=I", "!" returns all
  Data := RunScriptE('VAR f FILE, t TEXT'#13#10'f = FILEOPEN(''::current'', ''rw'')'#13#10 +
    'FILESETPROP f, ''!Autor'', ''Test'''#13#10 +
    'FILESETPROP f, ''!zahl'', 42'#13#10 +
    'FILESETPROP f, ''!offset'', 0x1000'#13#10 +
    't = FILEGETPROP(f, ''!'') + ''|'' + TEXT(FILEGETPROP(f, ''!ZAHL''))'#13#10 +
    'FILECLOSE f'#13#10'MSGBOX t');
  Check('Skript: eigene Eigenschaften als Text', Data =
    'MEIN=Awert | AUTOR=ATest | ZAHL=I42 | OFFSET=I4096|0x000000000000002A', Data);
  Data := RunScriptE('VAR f FILE'#13#10'f = FILEOPEN(''::current'')'#13#10 +
    'MSGBOX FILEGETPROP(f, ''!gibtesnicht'')');
  Check('Skript: unbekannte eigene Eigenschaft', Pos('Unknown editor property "!GIBTESNICHT"', Data) > 0, Data);
  M.ActiveEditor.Modified := False;
  M.CloseAllChildren;

  M.CloseAllChildren;
  // statistics report as html with the chart as svg; a space before "(",
  // the mean of 1..4 = 2.5
  WriteBytes(Dir + 'stat.bin', #1#2#3#4);
  // not in Dir: the folder of the settings is protected
  DeleteFile(GetTempDir + 'th_stat.html');
  M.OpenFile(Dir + 'stat.bin');
  // the script that writes the report, from the shipped ones
  for Data in TStringArray.Create(SCRIPTS_EXPORT + '\ex-statistics.ths', SCRIPTS_INC + '\convert.ths',
    SCRIPTS_INC + '\report.ths', SCRIPTS_INC + '\def.ths') do
  begin
    ForceDirectories(ExtractFilePath(ScriptsFolder + Data));
    WriteBytes(ScriptsFolder + Data, ReadBytes(ExtractFilePath(ParamStr(0)) + '..\..\runtime\scripts\' + Data));
  end;
  RunScript('!CMD.FileStatistics ''' + GetTempDir + 'th_stat.html'', 1');
  Application.ProcessMessages;
  if FileExists(GetTempDir + 'th_stat.html') then
    Data := ReadBytes(GetTempDir + 'th_stat.html')
  else
    Data := '';
  Check('Statistik: HTML-Bericht geschrieben', Pos('<!DOCTYPE html>', Data) = 1, M.LastMessage);
  Check('Statistik: Diagramm als SVG', (Pos('<svg ', Data) > 0) and (Pos('</svg>', Data) > 0) and
    (Pos('<line ', Data) > 0) and (Pos('>Pos</text>', Data) > 0));
  Check('Statistik: Leerzeichen vor (', Pos(': (+ BYTE', Data) + Pos(' (+ BYTE', Data) > 0);
  Check('Statistik: Mittelwert', Pos('<td>2' + FormatSettings.DecimalSeparator + '5</td>', Data) + Pos('<td>2.5</td>', Data) > 0);
  Check('Statistik: gewählte Kennzahlen im Bericht', (Pos('<td>Standard deviation</td><td>1.29099444873581</td>', Data) > 0) and
    (Pos('<td>Entropy (bits per byte)</td><td>2</td>', Data) > 0) and (Pos('Median', Data) = 0) and
    (Pos('<td>Sum</td>', Data) = 0));
  Check('Statistik: Linien im Diagramm', Pos('stroke-width="2" stroke-dasharray="10 4"', Data) > 0);
  Check('Statistik: Tabelle der Bytes', Pos('<td>0x04 (4)</td><td class="n">1</td>', Data) > 0);
  // the later checks want the folder as it was
  for Data in TStringArray.Create(SCRIPTS_EXPORT + '\ex-statistics.ths', SCRIPTS_INC + '\convert.ths',
    SCRIPTS_INC + '\report.ths', SCRIPTS_INC + '\def.ths') do
    DeleteFile(ScriptsFolder + Data);
  RemoveDir(ScriptsSubFolder(SCRIPTS_INC));
  M.CloseAllChildren;
  // snapping uses the visible frame; GetWindowRect of a sizeable window
  // includes an invisible border of about 7 pixels on windows 10/11
  GetInvisibleBorder(M.Handle, RB);
  Check('Einrasten: unsichtbarer Rand erkannt', (RB.Left > 0) and (RB.Left < 20) and
    (RB.Right = RB.Left) and (RB.Bottom = RB.Left) and (RB.Top >= 0),
    Format('%d %d %d %d', [RB.Left, RB.Top, RB.Right, RB.Bottom]));
  M.SaveShortCuts;
  Check('Tastenkürzel: alle gespeichert', (LoadConfigInt(M, 'FileNew', 0, 'Hotkeys') = M.acFileNew.ShortCut) and
    (LoadConfigInt(M, 'FileStatistics', -1, 'Hotkeys') = 0));
  // an entry of the tools menu that runs a script
  WriteBytes(Dir + 'werkzeug.ths', 'var x word'#13#10'x = 1'#13#10);
  SaveConfigString(nil, 'Count', '1', 'Tools');
  SaveConfigString(nil, 'C0', 'Testwerkzeug', 'Tools');
  SaveConfigString(nil, 'P0', Dir + 'werkzeug.ths', 'Tools');
  SaveConfigString(nil, 'A0', '$(SCRIPT)', 'Tools');
  ToolsMenu.LoadSettings;
  CheckToolRecording(M);
  CheckWindowMacros(M);
  CheckCtrlKeys(M);
  CheckPlaceRecording(M);
  CheckCloseRecording(M);
  CheckOpenRecording(M);
  CheckCompareRecording(M, Dir);
  CheckDockTitle(M);
  CheckDialogRecording(M);
  CheckInputNumber;
  CheckPalette(M, Dir);
  CheckSearchOrder(M);
  CheckUtf16Search(M);
  CheckFindAllSectors(M, Dir);
  CheckSearchAfterClose(M);
  CheckConvertLeftOver(M);
  CheckMacroNotLost(M, Dir);
  CheckRegExpCharacters(M);
  if not fmEditValue.Visible then
    M.acToolsValueEditor.Execute;
  CheckValueRecording(M, fmEditValue);
  CheckValueSteps(M, fmEditValue);
  CheckBarButtons(M, Dir);
  CheckMapOfFront(M, Dir);
  CheckWindowSettings(M, Dir);
  CheckCountByteTool(M, Dir);
  CheckScriptEvents(M, Dir);
  CheckSwitchEvent(M, Dir);
  CheckScriptCheck;
  CheckScriptWindow(M, Dir);
  CheckRandomRecording(M, 1, 60);
  // a selection with the cursor on the second digit, Undo of Ctrl+Del in overwrite mode
  CheckRandomRecording(M, 518, 518);
  CheckRandomRecording(M, 876, 876);
  // the included scripts compile (only compiled, nothing runs); their options
  // go to scripts.txt in the work folder. TH_SCRIPTDIR checks another folder
  ScriptDir := GetEnvironmentVariable('TH_SCRIPTDIR');
  if ScriptDir = '' then
    ScriptDir := ExeDir + BIN_DIR + 'scripts\';
  ScriptDir := IncludeTrailingPathDelimiter(ExpandFileName(ScriptDir));
  OldIncludePath := SCRIPT_INCLUDE_PATH;
  SCRIPT_INCLUDE_PATH := ScriptDir + 'inc\';
  ScriptFiles := TStringList.Create;
  ScriptOut := TStringList.Create;
  try
    ListScripts(ScriptDir, ScriptFiles);
    ScriptFiles.Sort;
    ScriptErrors := 0;
    for I := 0 to ScriptFiles.Count - 1 do
    begin
      if Pos('\inc\', ScriptFiles[I]) > 0 then
        Continue; // include files, compiled with the scripts that use them
      ScriptOpts := ScriptGetOptions(ScriptFiles[I], ScriptErr);
      if ScriptErr <> '' then
        Inc(ScriptErrors);
      ScriptOut.Add(Copy(ScriptFiles[I], Length(ScriptDir) + 1, MaxInt) + '|' + ScriptOpts.Title + '|' +
        IntToStr(ScriptOpts.Target) + '|' + ScriptOpts.Opt1 + '|' + ScriptOpts.Opt2 + '|' +
        ScriptOpts.Opt3 + '|' + ScriptOpts.Opt4 + '|' + ScriptOpts.Opt5 + '|' + ScriptErr);
    end;
    ScriptOut.SaveToFile(Dir + 'scripts.txt');
    Check('Mitgelieferte Skripte übersetzbar', (ScriptOut.Count > 20) and (ScriptErrors = 0),
      IntToStr(ScriptErrors) + ' von ' + IntToStr(ScriptOut.Count) + ', siehe ' + Dir + 'scripts.txt');
    CheckStructScripts(M, ScriptDir + 'Structure Viewer\', ExpandFileName(ExeDir + '..\struct\'), Dir);
    CheckMatchingTypes(M, ExpandFileName(ExeDir + '..\struct\'));
    ScriptRunsItself(M, Dir);
    ProcessQuestions;
    CopyInQuestion;
    CheckAskProbes(ExpandFileName(ExeDir + '..\script\ask\'), Dir);
    CheckToolScripts(M, ScriptDir, Dir);
    ImportReplacesAll(ScriptDir);
  finally
    ScriptOut.Free;
    ScriptFiles.Free;
    SCRIPT_INCLUDE_PATH := OldIncludePath;
  end;
  CheckTwoInstances(M, Dir);
  CheckWorkspaceInstances(M, Dir);
  CheckWorkspaceList(M, Dir);
  CheckBridge(M, Dir);
  // event "end": only in FormClose, while the files are still open
  ForceDirectories(ScriptsFolder);
  WriteBytes(ScriptsFolder + 'ende.ths', 'OPTION EVENT, "start, end"'#13#10'VAR t TEXT'#13#10't = TEXT(FILE_COUNT)'#13#10'MSGBOX t'#13#10'ERROR t, '' boom'''#13#10);
  EventFiles.Names := 'ende.ths';
  ScriptEvents.Files := EventFiles;
  M.FRunScripts := True;
  M.OpenFile(Dir + 'skript.bin');
  M.MessageCount := 0;
  Check('Endskript: nicht beim Nachfragen', M.CloseQuery and (M.MessageCount = 0), M.LastMessage);
  M.Close;
  Application.ProcessMessages;
  Check('Endskript: in FormClose mit offener Datei, Fehler gemeldet', (M.MessageCount = 2) and (Pos('0x00000001 boom', M.LastMessage) > 0),
    IntToStr(M.MessageCount) + ' ' + M.LastMessage);
  Check('Beenden: Einstellungen geschrieben', FileExists(Dir + 'settings.json'));
  ClearScripts;
  RemoveDir(ExeDir + 'scripts');
  WriteLn;
  WriteLn('Fehler: ', Failed);
  Halt(Failed);
end.
