(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ macros: recording with uMacro, saving and loading the script, and
  playing it with the script engine. The test stands in for the program as the
  owner of the file "::editor" and applies the properties to a hex editor
  without a window, as the main form does (SetEditorProperty). The lines that
  uMacro takes from the active window (CURRENTFILE, cursor, view) need the
  program and are not covered.
  Typed keys go as WM_CHAR through the real way of the lcl to
  the editor, recorded as the main form does (OnTypedChar), and the macro
  plays back the same bytes. The literal values assume the ansi code page 1252
  as the other tests do }
unit tcMacro;

{$mode delphi}

interface

uses
  THAnsiText, Windows, SysUtils, Classes, Forms, fpcunit, testregistry, uMacro, uScript,
  uPlugins, uUtils, uStrings, THHexEditor, THCharsets, THHexEditorEx, ffmChild, fdlgFindReplace, Contnrs, Controls;

type
  // the views of the character pane for the typing tests
  TTypeMode = (tmAnsi, tmOem, tmUtf16);

  // editor, script and helpers of the macro tests
  TMacroCase = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    FScript: TScript;
    FOpened, FClosed: Integer;
    FSent: string;
    FFile: string;
    // refused keys (OnInvalidKey), keys seen by OnKeyPress, one key mapped
    FInvalid: Integer;
    FKeysSeen: string;
    FMapFrom, FMapTo: Char;
    FMapCharFrom, FMapCharTo: WideChar;
    // backspaces seen by OnKeyDown (RecordKeyDown)
    FBackDown: Integer;
    procedure ActionRuns(Sender: TObject);
    procedure SelfRecordingRuns(Sender: TObject);
    procedure RecordKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure InvalidKey(Sender: TObject);
    procedure KeyPressed(Sender: TObject; var Key: Char);
    procedure CharMapped(Sender: TObject; var AChar: WideChar);
    procedure TypedChar(Sender: TObject; const CharCode: Word);
    procedure ResetEditor(const Mode: TTypeMode; const InChar: Boolean);
    procedure TypeKeys(const Keys: UnicodeString);
    procedure RoundTrip(const Mode: TTypeMode; const InChar: Boolean;
      const Keys: UnicodeString; out Typed, Played, Macro: string);
    procedure OpenFile(Sender: TCustomPlugin; const FName: string;
      const Disp: TPluginFileModes; var Handle: THandle);
    procedure CloseFile(Sender: TCustomPlugin; const Handle: THandle);
    procedure SetFileProp(Sender: TCustomPlugin; const Handle: THandle;
      const PropName: string; const Data: TPluginVar);
    function Content: string;
    function Stop: string;
    procedure RunText(const Text: string);
    function ErrorOfFile(const Text: string): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  TTestMacro = class(TMacroCase)
  published
    procedure RecordFrame;
    procedure RecordPause;
    procedure StartClearsTheOldMacro;
    procedure KeysAreCollected;
    procedure LongKeyRunsAreSplit;
    procedure ActionIsRecorded;
    procedure SelfRecordingAction;
    procedure UnrecordedChange;
    procedure SearchKeepsCharset;
    procedure EscapedTextComesBack;
    procedure SaveLoadAndPlay;
    procedure PlayHexInput;
    procedure DamagedMacroFiles;
    procedure PlayNonAsciiCharacter;
    procedure PlayEuroCharacter;
    procedure PlayRawBytes;
    procedure PlayMixedText;
    procedure PlayUnicodeMode;
    procedure PlayCharWithoutAnsiForm;
    procedure PlayNonAsciiInHexField;
    procedure KeyAboveAsciiIsUtf8;
  end;

  // typing, recording and playing back gives the same
  TTestMacroTyping = class(TMacroCase)
  published
    procedure AnsiRoundTrip;
    procedure OemRoundTrip;
    procedure UnicodeRoundTrip;
    procedure RefusedKeysRoundTrip;
    procedure OemOnlyCharacters;
    procedure SurrogatePair;
    procedure SurrogatePairRefused;
    procedure HexFieldRoundTrip;
    procedure KeyPressSeesNonAscii;
    procedure KeyPressMapsNonAscii;
    procedure KeyPressSwallowsNonAscii;
    procedure UnicodeModeMappedKey;
    procedure AsciiKeyMappedHighAnsi;
    procedure AsciiKeyMappedHighUnicode;
    procedure AsciiKeyMappedHighOem;
    procedure AsciiKeyMappedHighHexField;
    procedure CharacterMapped;
    procedure CharacterMappedHexField;
    procedure CharacterDropped;
  end;

  // backspace in macros and scripts run while recording
  TTestMacroBackspace = class(TMacroCase)
  private
    procedure PlayKeys(const InsertMode: Boolean; const AKeys: string);
  published
    procedure PlayedBackspaceIsNotRecorded;
    procedure PlayBackspaceInsertMode;
    procedure PlayBackspaceAtStart;
    procedure BackspaceRoundTrip;
    procedure ScriptRunWhileRecording;
    procedure ScriptRunWhilePaused;
    procedure ScriptRunFailed;
    procedure ScriptRunNotRecording;
  end;

  // the numbers of the windows; the recorder with active windows is checked by testorig
  TTestMacroWindows = class(TTestCase)
  private
    FWindows: TObjectList;
    FOldLink: function(const Kind: TLinkNotify; const Value): Integer of object;
    function Link(const Kind: TLinkNotify; const Value): Integer;
    procedure OpensWindow(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Numbers;
    procedure OfACommand;
    procedure RecordUnused;
  end;

implementation

const
  DATA = '0123456789ABCDEF';
  KEYS = 'FILESETPROP ed_p "SendCharacters" ';
  // error numbers of uScript, also in the help
  SCRIPT_ERR_C_CMD = 257;
  SCRIPT_ERR_C_PARAMCOUNT = 258;

procedure TMacroCase.SetUp;
var
  m: TStringStream;
  L: TStringList;
begin
  // a recording left by another test ends here
  L := TStringList.Create;
  try
    StopMacro(L);
  finally
    L.Free;
  end;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-3000, -3000, 600, 400);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.HandleNeeded;
  m := TStringStream.Create(DATA);
  try
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
  FScript := TScript.Create;
  FScript.OnOpenFile := OpenFile;
  FScript.OnCloseFile := CloseFile;
  FScript.OnSetFileProp := SetFileProp;
  FOpened := 0;
  FClosed := 0;
  FSent := '';
  FInvalid := 0;
  FKeysSeen := '';
  FMapFrom := #0;
  FMapTo := #0;
  FBackDown := 0;
  FEditor.OnInvalidKey := InvalidKey;
  FFile := IncludeTrailingPathDelimiter(GetTempDir) +
    Format('th_macro_%d_%d.ths', [GetProcessID, Random(MaxInt)]);
end;

procedure TMacroCase.TearDown;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    StopMacro(L);
  finally
    L.Free;
  end;
  SysUtils.DeleteFile(FFile);
  FreeAndNil(FScript);
  FEditor := nil;
  FreeAndNil(FForm);
end;

procedure TMacroCase.OpenFile(Sender: TCustomPlugin; const FName: string;
  const Disp: TPluginFileModes; var Handle: THandle);
begin
  AssertEquals('the recorded file', '::EDITOR', UpperCase(FName));
  Inc(FOpened);
  Handle := 1;
end;

procedure TMacroCase.CloseFile(Sender: TCustomPlugin; const Handle: THandle);
begin
  Inc(FClosed);
end;

procedure TMacroCase.SetFileProp(Sender: TCustomPlugin; const Handle: THandle;
  const PropName: string; const Data: TPluginVar);
begin
  if SameText(PropName, 'SendCharacters') then
    FSent := FSent + Sender.TextVarValue(Data);
  SetEditorProperty(Sender, FEditor, PropName, Data);
end;

function TMacroCase.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

function TMacroCase.Stop: string;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    StopMacro(L);
    Result := L.Text;
  finally
    L.Free;
  end;
end;

procedure TMacroCase.RunText(const Text: string);
begin
  FScript.LoadFromString(Text, 'macro');
  try
    FScript.Run;
  except
    FScript.RaiseScriptError;
    raise;
  end;
end;

// keys as utf-16 units (a literal with #$E4 alone would be an ansi string)
function W(const Codes: array of Word): UnicodeString;
var
  i: Integer;
begin
  SetLength(Result, Length(Codes));
  for i := 0 to High(Codes) do
    Result[i + 1] := WideChar(Codes[i]);
end;

procedure TMacroCase.InvalidKey(Sender: TObject);
begin
  Inc(FInvalid);
end;

// OnKeyPress, as the key map of the main form: one key can be mapped
procedure TMacroCase.KeyPressed(Sender: TObject; var Key: Char);
begin
  FKeysSeen := FKeysSeen + Key;
  if (FMapFrom <> #0) and (Key = FMapFrom) then
    Key := FMapTo;
end;

procedure TMacroCase.CharMapped(Sender: TObject; var AChar: WideChar);
begin
  if AChar = FMapCharFrom then
    AChar := FMapCharTo;
end;

// as find and replace: decides while it runs that it records by itself
procedure TMacroCase.SelfRecordingRuns(Sender: TObject);
begin
  (Sender as uMacro.TAction).NoMacroAction := True;
  ForceAddMacroLine('by itself');
end;

procedure TMacroCase.ActionRuns(Sender: TObject);
begin
  with Sender as uMacro.TAction do
  begin
    AddParameter('a"b');
    AddParameter(Int64(5000000000));
    AddParameter(True);
    // what the action does itself is not recorded a second time
    AddMacroLine('inside');
  end;
end;

// records a backspace as the main form does (EditorKeyDown)
procedure TMacroCase.RecordKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_BACK) and (Shift = []) then
  begin
    Inc(FBackDown);
    AddEditorMacroKey(Key);
  end;
end;

// records as the main form does (EditorTypedChar)
procedure TMacroCase.TypedChar(Sender: TObject; const CharCode: Word);
begin
  if CharCode <> 8 then
    AddEditorMacroKey(CharCode);
end;

// DATA again, overwrite mode, cursor at 0 in the given pane and view
procedure TMacroCase.ResetEditor(const Mode: TTypeMode; const InChar: Boolean);
var
  m: TStringStream;
begin
  m := TStringStream.Create(DATA);
  try
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
  if Mode = tmUtf16 then
    FEditor.Charset := csUtf16LE
  else if Mode = tmOem then
    FEditor.Charset := csDos
  else
    FEditor.Charset := csAnsi;
  FEditor.InsertMode := False;
  FEditor.SelStart := 0;
  FEditor.InCharField := InChar;
end;

// the keys as windows sends them when typed (one WM_CHAR per utf-16 unit)
procedure TMacroCase.TypeKeys(const Keys: UnicodeString);
var
  i: Integer;
begin
  for i := 1 to Length(Keys) do
    Windows.SendMessageW(FEditor.Handle, WM_CHAR, Ord(Keys[i]), 0);
end;

// type the keys while recording, then play the macro on DATA again
procedure TMacroCase.RoundTrip(const Mode: TTypeMode; const InChar: Boolean;
  const Keys: UnicodeString; out Typed, Played, Macro: string);
var
  n: Integer;
begin
  ResetEditor(Mode, InChar);
  FEditor.OnTypedChar := TypedChar;
  FInvalid := 0;
  StartMacro;
  try
    TypeKeys(Keys);
  finally
    FEditor.OnTypedChar := nil;
  end;
  Macro := Stop;
  Typed := Content;
  n := FInvalid;
  ResetEditor(Mode, InChar);
  FInvalid := 0;
  RunText(Macro);
  Played := Content;
  AssertEquals('refused when typed and when played', n, FInvalid);
end;

// error number of loading and running a macro file with this content
function TMacroCase.ErrorOfFile(const Text: string): Integer;
var
  fs: TFileStream;
  n: Integer;
begin
  // a virus scanner or the indexer may still look at the file written just
  // before: try again for a short while instead of failing at once
  n := 0;
  repeat
    try
      fs := TFileStream.Create(FFile, fmCreate);
      Break;
    except
      on EFCreateError do
      begin
        Inc(n);
        if n >= 40 then
          raise;
        Sleep(50);
      end;
    end;
  until False;
  try
    if Text <> '' then
      fs.WriteBuffer(Text[1], Length(Text));
  finally
    fs.Free;
  end;
  Result := 0;
  try
    FScript.LoadFromFile(FFile);
    try
      FScript.Run;
    except
      FScript.RaiseScriptError;
      raise;
    end;
  except
    on E: EPlugin do
      Result := E.ErrorNumber;
  end;
end;

procedure TTestMacro.RecordFrame;
var
  L: TStringList;
begin
  AssertFalse('not recording', IsMacroRecording);
  AddMacroLine('x');
  ForceAddMacroLine('x');
  AddEditorMacroKey('x');
  L := TStringList.Create;
  try
    L.Add('old');
    StopMacro(L);
    AssertEquals('nothing recorded', 0, L.Count);
    StartMacro;
    AssertTrue('recording', IsMacroRecording);
    AssertFalse('not paused', IsMacroPaused);
    AddMacroLine('!CMD.EditCopy');
    StopMacro(L);
    AssertFalse('stopped', IsMacroRecording);
    AssertEquals('lines', 4, L.Count);
    AssertEquals('VAR ed_p FILE', L[0]);
    AssertEquals('ed_p = FILEOPEN("::editor", "w")', L[1]);
    AssertEquals('!CMD.EditCopy', L[2]);
    AssertEquals('FILECLOSE ed_p', L[3]);
  finally
    L.Free;
  end;
  AssertEquals('', RecordStr(False, True));
  AssertEquals(STR_REC_REC, RecordStr(True, False));
  AssertEquals(STR_REC_PAUSE, RecordStr(True, True));
end;

procedure TTestMacro.RecordPause;
var
  S: string;
begin
  StartMacro;
  PauseMacro;
  AssertTrue('paused', IsMacroPaused);
  AddMacroLine('dropped');
  AddEditorMacroKey('d');
  // find and replace record their line also while the action pauses recording
  ForceAddMacroLine('forced');
  ResumeMacro;
  AssertFalse('resumed', IsMacroPaused);
  AddMacroLine('kept');
  S := Stop;
  AssertEquals('dropped', 0, Pos('dropped', S));
  AssertEquals('no key', 0, Pos('SendCharacters', S));
  AssertTrue('forced', Pos('forced', S) > 0);
  AssertTrue('kept', Pos('kept', S) > 0);
  AssertFalse('stop ends the pause', IsMacroPaused);
end;

procedure TTestMacro.StartClearsTheOldMacro;
var
  S: string;
begin
  StartMacro;
  AddMacroLine('first');
  PauseMacro;
  StartMacro;
  AssertFalse('not paused', IsMacroPaused);
  AddMacroLine('second');
  S := Stop;
  AssertEquals('old lines gone', 0, Pos('first', S));
  AssertTrue('new line', Pos('second', S) > 0);
end;

procedure TTestMacro.KeysAreCollected;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    StartMacro;
    AddEditorMacroKey('x');
    AddEditorMacroKey(' ');
    AddEditorMacroKey('"');
    AddEditorMacroKey('\');
    AddEditorMacroKey(#9);  // tab only switches the field
    AddEditorMacroKey(^T);
    AddEditorMacroKey(#8);
    AddMacroLine('!CMD.EditCopy');
    AddEditorMacroKey('z');
    StopMacro(L);
    AssertEquals(6, L.Count);
    AssertEquals(KEYS + '"x \0x22\\\0x08"', L[2]);
    AssertEquals('!CMD.EditCopy', L[3]);
    AssertEquals('a new line after another command', KEYS + '"z"', L[4]);
  finally
    L.Free;
  end;
end;

procedure TTestMacro.LongKeyRunsAreSplit;
var
  L: TStringList;
  i: Integer;
begin
  L := TStringList.Create;
  try
    StartMacro;
    for i := 0 to 199 do
      AddEditorMacroKey(Chr(Ord('a') + i mod 26));
    StopMacro(L);
    AssertTrue('several lines', L.Count > 4);
    for i := 2 to L.Count - 2 do
      AssertTrue('short line: ' + L[i], Length(L[i]) <= 85);
    // playing gives all of them in order
    // the editor itself need not change
    FEditor.ReadOnlyView := True;
    RunText(L.Text);
    AssertEquals('all keys', 200, Length(FSent));
    for i := 0 to 199 do
      AssertEquals(Chr(Ord('a') + i mod 26), FSent[i + 1]);
  finally
    L.Free;
  end;
end;

procedure TTestMacro.ActionIsRecorded;
var
  A: uMacro.TAction;
  L: TStringList;
begin
  A := uMacro.TAction.Create(nil);
  L := TStringList.Create;
  try
    A.Name := 'acTestCommand';
    A.OnExecute := ActionRuns;
    StartMacro;
    AssertTrue(A.Execute);
    PauseMacro;
    A.Execute;
    AssertTrue('still paused', IsMacroPaused);
    ResumeMacro;
    A.NoMacroAction := True;
    A.Execute;
    StopMacro(L);
    // frame, the command once, the line of the not recorded action
    AssertEquals(5, L.Count);
    AssertEquals('!CMD.TestCommand "a\0x22b", 5000000000, 1', L[2]);
    AssertEquals('inside', L[3]);
  finally
    L.Free;
    A.Free;
  end;
end;

{ the first run left the recording paused }
procedure TTestMacro.SelfRecordingAction;
var
  A: uMacro.TAction;
  L: TStringList;
begin
  A := uMacro.TAction.Create(nil);
  L := TStringList.Create;
  try
    A.Name := 'acTestCommand';
    A.OnExecute := SelfRecordingRuns;
    StartMacro;
    AssertTrue(A.Execute);
    AssertFalse('goes on', IsMacroPaused);
    AddMacroLine('next');
    StopMacro(L);
    AssertEquals(5, L.Count);
    AssertEquals('by itself', L[2]);
    AssertEquals('next', L[3]);
  finally
    L.Free;
    A.Free;
  end;
end;

{ data that changes without a line of its own: a comment, one for a run of changes }
procedure TTestMacro.UnrecordedChange;
var
  L: TStringList;

  function Lines: string;
  begin
    StopMacro(L);
    // without the frame
    L.Delete(L.Count - 1);
    L.Delete(0);
    L.Delete(0);
    Result := StringReplace(TrimRight(L.Text), #13#10, '|', [rfReplaceAll]);
  end;

begin
  L := TStringList.Create;
  try
    MacroDataChanged(0, 'x', 1, 1);
    AssertFalse(IsMacroRecording);
    AssertFalse(DataDragLocked());
    StartMacro;
    AssertTrue('dragging', DataDragLocked());
    MacroDataChanged(0, 'x', $1A0, 4);
    AssertEquals('= not recorded: data changed at 0x1A0, 4 bytes', Lines);
    StartMacro;
    MacroDataChanged(0, 'x', $1A0, 4);
    MacroDataChanged(0, 'x', $1A8, 1);
    MacroDataChanged(0, 'x', $100, 2);
    AddMacroLine('next');
    MacroDataChanged(0, 'x', 5, 0);
    MacroDataChanged(0, 'x', 5, 1);
    MacroDataChanged(7, 'a"b', 6, 1);
    AssertEquals('= not recorded: data changed at 0x100, 169 bytes|next|= not recorded: data changed at 0x5, 1 bytes|' +
      '= not recorded: data changed at 0x6, 1 bytes in "a\0x22b"', Lines);
    // recorded, paused
    StartMacro;
    MacroChangeBegin;
    MacroDataChanged(0, 'x', 1, 1);
    MacroChangeEnd;
    PauseMacro;
    MacroDataChanged(0, 'x', 1, 1);
    AssertFalse('dragging, paused', DataDragLocked());
    ResumeMacro;
    AssertEquals('', Lines);
  finally
    L.Free;
  end;
end;

procedure TTestMacro.EscapedTextComesBack;
const
  TEXTS: array[0..6] of string = ('', 'plain', 'say "no", ''yes''',
    'C:\temp\new\0x41', 'a'#9'b'#13#10'c'#1#31'd', 'a;b // c, (d <<',
    #$C3#$A4#$E2#$82#$AC);
var
  i: Integer;
begin
  for i := Low(TEXTS) to High(TEXTS) do
  begin
    RunText('var s text'#13#10's = ' + EscapeMacroParam(TEXTS[i]));
    AssertEquals(TEXTS[i], FScript.TextVarValue(FScript.LastAssignment));
  end;
end;

procedure TTestMacro.SaveLoadAndPlay;
var
  L: TStringList;
  c: Char;
begin
  L := TStringList.Create;
  try
    StartMacro;
    // what the program records for the state of the window
    AddMacroLine('FILESETPROP ed_p "InsertMode" 0');
    AddMacroLine('FILESETPROP ed_p "SelStart" 4');
    AddMacroLine('FILESETPROP ed_p "InCharField" 1');
    for c in AnsiString('x"\z') do
      AddEditorMacroKey(c);
    StopMacro(L);
    L.SaveToFile(FFile);
  finally
    L.Free;
  end;
  FScript.LoadFromFile(FFile);
  FScript.Run;
  AssertEquals('opened', 1, FOpened);
  AssertEquals('closed', 1, FClosed);
  AssertEquals('keys', 'x"\z', FSent);
  AssertEquals('typed over', '0123x"\z89ABCDEF', Content);
  AssertTrue('can undo', FEditor.CanUndo);
end;

// as parameters, so that playing compares characters as the search did
procedure TTestMacro.SearchKeepsCharset;
var
  R: TFindReplaceRec;

  function Lines(Store, Replace: Boolean): string;
  var
    L: TStringList;
  begin
    L := TStringList.Create;
    try
      StartMacro;
      if Store then
        AddFindAllMacro(FEditor, R, False, True)
      else
        AddFindReplaceMacro(FEditor, R, Replace, True);
      StopMacro(L);
      Result := L[2];
    finally
      L.Free;
    end;
  end;

begin
  R := Default(TFindReplaceRec);
  R.StrTextToFind := 'A?';
  R.StrTextToReplace := 'x';
  R.BoolFindText := True;
  R.BoolReplaceText := True;
  R.BoolUseWildcard := True;
  R.StrWildcard := '''?';
  R.FindCharset := csAnsi;
  R.ReplaceCharset := csAnsi;
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?"', Lines(False, False));
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?", "x", 1, 1', Lines(False, True));
  AssertEquals('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1', Lines(True, False));
  R.FindCharset := csUtf16LE;
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?",,,, 6', Lines(False, False));
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?", "x", 1, 1, 6', Lines(False, True));
  AssertEquals('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1, 6', Lines(True, False));
  R.ReplaceCharset := csUtf16BE;
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?", "x", 1, 1, 6, 7', Lines(False, True));
  R.BoolWildcardIsChar := True;
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?",,,, 6,,, 1', Lines(False, False));
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?", "x", 1, 1, 6, 7,, 1', Lines(False, True));
  AssertEquals('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1, 6, 1', Lines(True, False));
  R.BoolInSelection := True;
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?",,,, 6,,, 1,, 1', Lines(False, False));
  AssertEquals('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1, 6, 1, 1', Lines(True, False));
  R.BoolWildcardIsChar := False;
  R.FindCharset := csAnsi;
  R.ReplaceCharset := csAnsi;
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?", "x", 1, 1,,,,,, 1', Lines(False, True));
  AssertEquals('!CMD.EditFindStore "A?", 0, 1, "''?", 0, 1,,, 1', Lines(True, False));
  R.BoolBackwards := True;
  R.BoolWrap := True;
  AssertEquals('!CMD.EditFindReplace "A?", 0, 1, "''?",,,,,,,, 1, 1, 1', Lines(False, False));
end;

procedure TTestMacro.PlayHexInput;
var
  c: Char;
  S: string;
begin
  StartMacro;
  AddMacroLine('FILESETPROP ed_p "InsertMode" 0');
  AddMacroLine('FILESETPROP ed_p "SelStart" 0');
  AddMacroLine('FILESETPROP ed_p "InCharField" 0');
  for c in AnsiString('ABCD') do
    AddEditorMacroKey(c);
  S := Stop;
  RunText(S);
  AssertEquals(#$AB#$CD'23456789ABCDEF', Content);
end;

const
  PLAY_HEAD = 'VAR ed_p FILE'#13#10'ed_p = FILEOPEN("::editor", "w")'#13#10 +
    'FILESETPROP ed_p "InsertMode" 0'#13#10'FILESETPROP ed_p "SelStart" 0'#13#10;
  PLAY_TAIL = #13#10'FILECLOSE ed_p';

// a character beyond ascii in the (utf-8) script is typed as one character,
// as UTF8KeyPress does
procedure TTestMacro.PlayNonAsciiCharacter;
begin
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    KEYS + '"'#$C3#$A4'"' + PLAY_TAIL);
  AssertEquals(#$E4'123456789ABCDEF', Content);
end;

procedure TTestMacro.PlayEuroCharacter;
begin
  if GetACP <> 1252 then
    Exit;
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    KEYS + '"'#$E2#$82#$AC'"' + PLAY_TAIL);
  AssertEquals(#$80'123456789ABCDEF', Content);
end;

// \0xhh that is no utf-8 stays one raw byte
procedure TTestMacro.PlayRawBytes;
begin
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    KEYS + '"\0xE4\0x80\0xFF"' + PLAY_TAIL);
  AssertEquals(#$E4#$80#$FF'3456789ABCDEF', Content);
end;

procedure TTestMacro.PlayMixedText;
begin
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    KEYS + '"a\0xFF'#$C3#$A4'"' + PLAY_TAIL);
  AssertEquals('a'#$FF#$E4'3456789ABCDEF', Content);
  // escapes that together are utf-8 give one character (documented)
  ResetEditor(tmAnsi, True);
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    KEYS + '"\0xC3\0xA4"' + PLAY_TAIL);
  AssertEquals(#$E4'123456789ABCDEF', Content);
end;

procedure TTestMacro.PlayUnicodeMode;
begin
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    'FILESETPROP ed_p "CharacterMode" 6'#13#10 +
    KEYS + '"'#$C3#$A4#$E2#$82#$AC'"' + PLAY_TAIL);
  AssertEquals(#$E4#$00#$AC#$20'456789ABCDEF', Content);
end;

// a character without a byte in the ansi code page is refused, as when typed
procedure TTestMacro.PlayCharWithoutAnsiForm;
begin
  if GetACP <> 1252 then
    Exit;
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    KEYS + '"'#$D0#$96'"' + PLAY_TAIL);
  AssertEquals(DATA, Content);
  AssertEquals('refused', 1, FInvalid);
end;

procedure TTestMacro.PlayNonAsciiInHexField;
begin
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 0'#13#10 +
    KEYS + '"'#$C3#$A4'"' + PLAY_TAIL);
  AssertEquals(DATA, Content);
  AssertEquals('refused', 1, FInvalid);
end;

// a character code from $80 on is recorded as utf-8, a surrogate pair as one
// character
procedure TTestMacro.KeyAboveAsciiIsUtf8;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    StartMacro;
    AddEditorMacroKey(Word($E4));
    AddMacroLine('!CMD.EditCopy');
    AddEditorMacroKey('x');
    AddEditorMacroKey(Word($20AC));
    AddEditorMacroKey(Word($80));
    AddEditorMacroKey(Word($D83D));
    AddEditorMacroKey(Word($DE00));
    // a second half without the first is dropped
    AddEditorMacroKey(Word($DE00));
    AddEditorMacroKey(#$E4);
    StopMacro(L);
    AssertEquals(KEYS + '"'#$C3#$A4'"', L[2]);
    AssertEquals(KEYS + '"x'#$E2#$82#$AC#$C2#$80#$F0#$9F#$98#$80#$C3#$A4'"', L[4]);
  finally
    L.Free;
  end;
end;

procedure TTestMacroTyping.AnsiRoundTrip;
var
  Typed, Played, Macro: string;
begin
  if GetACP <> 1252 then
    Exit;
  RoundTrip(tmAnsi, True, W([$61, $E4, $20AC, $FC, $100]), Typed, Played, Macro);
  AssertEquals('typed', 'a'#$E4#$80#$FC, Copy(Typed, 1, 4));
  // best fit of the ansi code page, as OnKeyPress saw it
  AssertEquals('A with macron', 'A', Copy(Typed, 5, 1));
  AssertEquals('rest', Copy(DATA, 6, MaxInt), Copy(Typed, 6, MaxInt));
  AssertEquals('played', Typed, Played);
  AssertTrue('utf-8 in the macro', Pos(KEYS + '"a'#$C3#$A4#$E2#$82#$AC#$C3#$BC,
    Macro) > 0);
  AssertEquals('nothing refused', 0, FInvalid);
end;

procedure TTestMacroTyping.OemRoundTrip;
var
  Typed, Played, Macro: string;
begin
  if GetACP <> 1252 then
    Exit;
  // U+2500 is in the oem code page, but not in the ansi one
  RoundTrip(tmOem, True, W([$E4, $61, $FC, $2500]), Typed, Played, Macro);
  AssertEquals('typed', csDos.TextToBytes(UnicodeString(AnsiByteToWide(#$E4))) + 'a' +
    csDos.TextToBytes(UnicodeString(AnsiByteToWide(#$FC))) + #$C4 + Copy(DATA, 5, MaxInt), Typed);
  AssertEquals('played', Typed, Played);
  AssertEquals('refused', 0, FInvalid);
end;

procedure TTestMacroTyping.UnicodeRoundTrip;
var
  Typed, Played, Macro: string;
begin
  // ä, euro, a cjk character and one beyond U+FFFF (two surrogates)
  RoundTrip(tmUtf16, True, W([$E4, $20AC, $4E2D, $D83D, $DE00]), Typed,
    Played, Macro);
  AssertEquals('typed', #$E4#$00#$AC#$20#$2D#$4E#$3D#$D8#$00#$DE + Copy(DATA, 11, MaxInt), Typed);
  AssertEquals('played', Typed, Played);
  AssertTrue('utf-8 in the macro', Pos(KEYS + '"'#$C3#$A4#$E2#$82#$AC +
    #$E4#$B8#$AD#$F0#$9F#$98#$80'"', Macro) > 0);
end;

procedure TTestMacroTyping.RefusedKeysRoundTrip;
var
  Typed, Played, Macro: string;
begin
  if GetACP <> 1252 then
    Exit;
  // no byte in the ansi code page: refused when typed and when played
  RoundTrip(tmAnsi, True, W([$416, $4E2D, $62]), Typed, Played, Macro);
  AssertEquals('typed', 'b' + Copy(DATA, 2, MaxInt), Typed);
  AssertEquals('played', Typed, Played);
  AssertEquals('refused', 2, FInvalid);
end;

// characters the oem code page has and the ansi one has not
procedure TTestMacroTyping.OemOnlyCharacters;
var
  Typed, Played, Macro: string;
begin
  if (GetACP <> 1252) or not ((GetOEMCP = 437) or (GetOEMCP = 850)) then
    Exit;
  RoundTrip(tmOem, True, #$2500#$2551#$2588, Typed, Played, Macro);
  AssertEquals(#$C4#$BA#$DB'3456789ABCDEF', Typed);
  AssertEquals(Typed, Played);
  AssertEquals(0, FInvalid);
end;

// a character beyond U+FFFF comes as two messages
procedure TTestMacroTyping.SurrogatePair;
var
  Typed, Played, Macro: string;
begin
  RoundTrip(tmUtf16, True, #$D83D#$DE00'a', Typed, Played, Macro);
  AssertEquals(#$3D#$D8#$00#$DE'a'#0'6789ABCDEF', Typed);
  AssertEquals(Typed, Played);
  // a half alone is nothing
  ResetEditor(tmUtf16, True);
  TypeKeys(#$DE00#$D83D'a'#$DE00);
  AssertEquals('a'#0'23456789ABCDEF', Content);
  // overwriting: not half of it at the end
  ResetEditor(tmUtf16, True);
  FEditor.SelStart := 14;
  FInvalid := 0;
  TypeKeys(#$D83D#$DE00);
  AssertEquals(DATA, Content);
  AssertEquals(1, FInvalid);
end;

// no byte for it: refused once, when typed and when played
procedure TTestMacroTyping.SurrogatePairRefused;
const
  MODES: array[0..1] of TTypeMode = (tmAnsi, tmOem);
var
  Typed, Played, Macro: string;
  i: Integer;
begin
  for i := 0 to High(MODES) do
  begin
    ResetEditor(MODES[i], True);
    FInvalid := 0;
    TypeKeys(#$D83D#$DE00);
    AssertEquals('refused once', 1, FInvalid);
    RoundTrip(MODES[i], True, 'a'#$D83D#$DE00'b', Typed, Played, Macro);
    AssertEquals('ab23456789ABCDEF', Typed);
    AssertEquals(Typed, Played);
  end;
end;

procedure TTestMacroTyping.HexFieldRoundTrip;
var
  Typed, Played, Macro: string;
begin
  RoundTrip(tmAnsi, False, W([$41, $E4, $42]), Typed, Played, Macro);
  AssertEquals('typed', #$AB + Copy(DATA, 2, MaxInt), Typed);
  AssertEquals('played', Typed, Played);
  AssertEquals('refused', 1, FInvalid);
end;

// OnKeyPress (key map, macro of old) gets a key beyond ascii as ansi byte
procedure TTestMacroTyping.KeyPressSeesNonAscii;
begin
  if GetACP <> 1252 then
    Exit;
  FEditor.OnKeyPress := KeyPressed;
  ResetEditor(tmAnsi, True);
  TypeKeys(W([$61, $E4, $20AC, $4E2D]));
  AssertEquals('seen', 'a'#$E4#$80, FKeysSeen);
  AssertEquals('typed', 'a'#$E4#$80'3456789ABCDEF', Content);
end;

procedure TTestMacroTyping.KeyPressMapsNonAscii;
var
  Typed, Played, Macro: string;
begin
  FEditor.OnKeyPress := KeyPressed;
  FMapFrom := #$E4;
  FMapTo := 'x';
  RoundTrip(tmAnsi, True, W([$E4]), Typed, Played, Macro);
  AssertEquals('typed', 'x' + Copy(DATA, 2, MaxInt), Typed);
  AssertEquals('played', Typed, Played);
  AssertTrue('recorded', Pos(KEYS + '"x"', Macro) > 0);
  // in the hex pane the mapped key is a digit
  FMapTo := 'A';
  RoundTrip(tmAnsi, False, W([$E4]), Typed, Played, Macro);
  AssertEquals('hex', #$A0 + Copy(DATA, 2, MaxInt), Typed);
  AssertEquals('hex played', Typed, Played);
end;

procedure TTestMacroTyping.KeyPressSwallowsNonAscii;
var
  Typed, Played, Macro: string;
begin
  FEditor.OnKeyPress := KeyPressed;
  FMapFrom := #$E4;
  FMapTo := #0;
  RoundTrip(tmAnsi, True, W([$E4]), Typed, Played, Macro);
  AssertEquals('typed', DATA, Typed);
  AssertEquals('played', DATA, Played);
  AssertEquals('nothing recorded', 0, Pos('SendCharacters', Macro));
  AssertFalse('no undo', FEditor.CanUndo);
end;

// UTF-16 mode: an unchanged key keeps its character, a mapped key gives the
// character of the mapped ansi byte
procedure TTestMacroTyping.UnicodeModeMappedKey;
var
  Typed, Played, Macro: string;
begin
  if GetACP <> 1252 then
    Exit;
  FEditor.OnKeyPress := KeyPressed;
  FMapFrom := #$E4;
  FMapTo := #$80;
  RoundTrip(tmUtf16, True, W([$E4, $100]), Typed, Played, Macro);
  AssertEquals('typed', #$AC#$20#$00#$01 + Copy(DATA, 5, MaxInt), Typed);
  AssertEquals('played', Typed, Played);
end;

// an ascii key mapped to a byte from $80 on gets the same character code as a
// key beyond ascii
procedure TTestMacroTyping.AsciiKeyMappedHighAnsi;
var
  Typed, Played, Macro: string;
begin
  if GetACP <> 1252 then
    Exit;
  FEditor.OnKeyPress := KeyPressed;
  FMapFrom := 'a';
  FMapTo := #$80;
  RoundTrip(tmAnsi, True, W([$61]), Typed, Played, Macro);
  AssertEquals('typed', #$80'123456789ABCDEF', Typed);
  AssertEquals('played', Typed, Played);
  AssertTrue('euro in the macro', Pos(KEYS + '"'#$E2#$82#$AC, Macro) > 0);
  AssertEquals('nothing refused', 0, FInvalid);
end;

procedure TTestMacroTyping.AsciiKeyMappedHighUnicode;
var
  Typed, Played, Macro, Typed2, Macro2: string;
begin
  if GetACP <> 1252 then
    Exit;
  FEditor.OnKeyPress := KeyPressed;
  FMapFrom := 'a';
  FMapTo := #$80;
  RoundTrip(tmUtf16, True, W([$61]), Typed, Played, Macro);
  AssertEquals('typed', #$AC#$20'23456789ABCDEF', Typed);
  AssertEquals('played', Typed, Played);
  AssertTrue('euro in the macro', Pos(KEYS + '"'#$E2#$82#$AC, Macro) > 0);
  // a key beyond ascii mapped to the same byte gives the same
  FMapFrom := #$E4;
  RoundTrip(tmUtf16, True, W([$E4]), Typed2, Played, Macro2);
  AssertEquals('same data', Typed, Typed2);
  AssertEquals('same macro', Macro, Macro2);
  AssertEquals('played again', Typed2, Played);
end;

procedure TTestMacroTyping.AsciiKeyMappedHighOem;
var
  Typed, Played, Macro: string;
begin
  if GetACP <> 1252 then
    Exit;
  FEditor.OnKeyPress := KeyPressed;
  FMapFrom := 'a';
  FMapTo := #$80;
  RoundTrip(tmOem, True, W([$61]), Typed, Played, Macro);
  // the dos code page has no euro sign
  AssertEquals('typed', DATA, Typed);
  AssertEquals('played', DATA, Played);
  AssertEquals('refused', 1, FInvalid);
end;

procedure TTestMacroTyping.AsciiKeyMappedHighHexField;
var
  Typed, Played, Macro: string;
begin
  if GetACP <> 1252 then
    Exit;
  FEditor.OnKeyPress := KeyPressed;
  FMapFrom := 'a';
  FMapTo := #$80;
  RoundTrip(tmAnsi, False, W([$61]), Typed, Played, Macro);
  AssertEquals('typed', DATA, Typed);
  AssertEquals('played', DATA, Played);
  AssertEquals('refused', 1, FInvalid);
end;

// the key map takes characters, also those the ansi code page does not have
procedure TTestMacroTyping.CharacterMapped;

  procedure Check(const Name: string; const Mode: TTypeMode; const KeyFrom, KeyTo: Word;
    const Want: string);
  var
    Typed, Played, Macro: string;
  begin
    FMapCharFrom := WideChar(KeyFrom);
    FMapCharTo := WideChar(KeyTo);
    RoundTrip(Mode, True, W([KeyFrom]), Typed, Played, Macro);
    AssertEquals(Name, Want + Copy(DATA, Length(Want) + 1, MaxInt), Typed);
    AssertEquals(Name + ' played', Typed, Played);
    AssertEquals(Name + ' refused', 0, FInvalid);
  end;

begin
  if (GetACP <> 1252) or (GetOEMCP <> 850) then
    Exit;
  FEditor.OnMapChar := CharMapped;
  Check('ascii to ascii', tmAnsi, $61, $62, 'b');
  Check('ascii to euro', tmAnsi, $61, $20AC, #$80);
  Check('zhe to ascii', tmAnsi, $416, $62, 'b');
  Check('zhe to euro', tmAnsi, $416, $20AC, #$80);
  Check('euro to a umlaut', tmAnsi, $20AC, $E4, #$E4);
  Check('unicode, ascii to euro', tmUtf16, $61, $20AC, #$AC#$20);
  Check('unicode, ascii to zhong', tmUtf16, $61, $4E2D, #$2D#$4E);
  Check('unicode, zhe to ascii', tmUtf16, $416, $62, 'b'#0);
  Check('oem, ascii to a umlaut', tmOem, $61, $E4, #$84);
  Check('oem, ascii to a line', tmOem, $61, $2500, #$C4);
  Check('oem, zhe to a line', tmOem, $416, $2500, #$C4);
end;

procedure TTestMacroTyping.CharacterMappedHexField;
var
  Typed, Played, Macro: string;
begin
  FEditor.OnMapChar := CharMapped;
  FMapCharFrom := WideChar($416);
  FMapCharTo := 'f';
  RoundTrip(tmAnsi, False, W([$416, $416]), Typed, Played, Macro);
  AssertEquals('typed', #$FF + Copy(DATA, 2, MaxInt), Typed);
  AssertEquals('played', Typed, Played);
end;

procedure TTestMacroTyping.CharacterDropped;
var
  Typed, Played, Macro: string;
begin
  FEditor.OnMapChar := CharMapped;
  FMapCharTo := #0;
  FMapCharFrom := 'a';
  RoundTrip(tmAnsi, True, W([$61]), Typed, Played, Macro);
  AssertEquals('ascii', DATA, Typed);
  FMapCharFrom := WideChar($E4);
  RoundTrip(tmAnsi, True, W([$E4]), Typed, Played, Macro);
  AssertEquals('a umlaut', DATA, Typed);
  AssertEquals('nothing recorded', 0, Pos('SendCharacters', Macro));
end;

procedure TTestMacro.DamagedMacroFiles;
const
  HEAD = 'VAR ed_p FILE'#13#10'ed_p = FILEOPEN("::editor", "w")'#13#10;
begin
  // nothing in it: nothing happens
  AssertEquals('empty file', 0, ErrorOfFile(''));
  // cut off inside a command name and before the last parameter: found while
  // compiling, nothing of the macro runs
  AssertEquals('cut command', SCRIPT_ERR_C_CMD,
    ErrorOfFile(HEAD + KEYS + '"a"'#13#10'FILESETP ed_p'));
  AssertEquals('cut parameters', SCRIPT_ERR_C_PARAMCOUNT,
    ErrorOfFile(HEAD + KEYS + '"a"'#13#10'FILESETPROP ed_p "SelStart"'));
  AssertTrue('binary', ErrorOfFile(#1#2#3#255#254' <<'#13#10#4#5) <> 0);
  AssertEquals('no file opened', 0, FOpened);
  AssertEquals('unchanged', DATA, Content);
  // a property the editor does not have: the error reaches the caller
  AssertTrue('unknown property',
    ErrorOfFile(HEAD + 'FILESETPROP ed_p "NoSuchProperty" 1') <> 0);
  AssertEquals('still unchanged', DATA, Content);
end;

{ TTestMacroBackspace }

// plays SendCharacters with Keys on DATA, cursor at 0 in the character pane
procedure TTestMacroBackspace.PlayKeys(const InsertMode: Boolean;
  const AKeys: string);
begin
  ResetEditor(tmAnsi, True);
  FEditor.InsertMode := InsertMode;
  RunText('VAR ed_p FILE'#13#10'ed_p = FILEOPEN("::editor", "w")'#13#10 +
    KEYS + '"' + AKeys + '"' + PLAY_TAIL);
end;

// a macro played while recording does not record its backspace again
procedure TTestMacroBackspace.PlayedBackspaceIsNotRecorded;
var
  S: string;
begin
  ResetEditor(tmAnsi, True);
  FEditor.OnKeyDown := RecordKeyDown;
  FEditor.OnTypedChar := TypedChar;
  StartMacro;
  RunText(PLAY_HEAD + 'FILESETPROP ed_p "InCharField" 1'#13#10 +
    KEYS + '"ab\0x08c"' + PLAY_TAIL);
  S := Stop;
  AssertEquals('OnKeyDown not fired', 0, FBackDown);
  AssertEquals('nothing recorded', 0, Pos('SendCharacters', S));
  AssertEquals('ac23456789ABCDEF', Content);
end;

procedure TTestMacroBackspace.PlayBackspaceInsertMode;
begin
  PlayKeys(True, 'ab\0x08c');
  AssertEquals('ac' + DATA, Content);
end;

procedure TTestMacroBackspace.PlayBackspaceAtStart;
var
  Ins: Boolean;
begin
  for Ins := False to True do
  begin
    PlayKeys(Ins, '\0x08');
    AssertEquals(DATA, Content);
    AssertEquals(0, FEditor.SelStart);
  end;
end;

procedure TTestMacroBackspace.BackspaceRoundTrip;
var
  Ins, InChar: Boolean;
  Macro, Typed, Msg: string;
  n: Integer;
begin
  for Ins := False to True do
    for InChar := False to True do
    begin
      Msg := Format('insert %d, character pane %d', [Ord(Ins), Ord(InChar)]);
      ResetEditor(tmAnsi, InChar);
      FEditor.InsertMode := Ins;
      FEditor.OnKeyDown := RecordKeyDown;
      FEditor.OnTypedChar := TypedChar;
      FInvalid := 0;
      StartMacro;
      try
        TypeKeys('ab');
        // as windows: the key, then its character (the editor drops it)
        Windows.SendMessage(FEditor.Handle, WM_KEYDOWN, VK_BACK, 0);
        Windows.SendMessageW(FEditor.Handle, WM_CHAR, VK_BACK, 0);
        TypeKeys('c');
      finally
        FEditor.OnKeyDown := nil;
        FEditor.OnTypedChar := nil;
      end;
      Macro := Stop;
      Typed := Content;
      n := FInvalid;
      AssertEquals(Msg + ': recorded once', Length(Macro) - Length('\0x08'),
        Length(StringReplace(Macro, '\0x08', '', [rfReplaceAll])));
      ResetEditor(tmAnsi, InChar);
      FEditor.InsertMode := Ins;
      FInvalid := 0;
      RunText(Macro);
      AssertEquals(Msg, Typed, Content);
      AssertEquals(Msg + ': refused', n, FInvalid);
    end;
end;

procedure TTestMacroBackspace.ScriptRunWhileRecording;
var
  A: uMacro.TAction;
  L: TStringList;
  b: Boolean;
begin
  A := uMacro.TAction.Create(nil);
  L := TStringList.Create;
  try
    A.Name := 'acTestCommand';
    A.OnExecute := ActionRuns;
    StartMacro;
    AddEditorMacroKey('x');
    b := BeginMacroScriptRun;
    AssertTrue('started', b);
    AssertTrue('paused', IsMacroPaused);
    FEditor.OnKeyDown := RecordKeyDown;
    // what the script does
    RunText(PLAY_HEAD + KEYS + '"y\0x08"' + PLAY_TAIL);
    A.Execute;
    EndMacroScriptRun(b, True, 'C:\s\m.ths', '"a",5');
    AssertFalse('resumed', IsMacroPaused);
    StopMacro(L);
    AssertEquals(5, L.Count);
    AssertEquals('VAR ed_p FILE', L[0]);
    AssertEquals('ed_p = FILEOPEN("::editor", "w")', L[1]);
    AssertEquals(KEYS + '"x"', L[2]);
    AssertEquals('!CMD.ToolsExecuteScript "C:\\s\\m.ths", "\0x22a\0x22,5"',
      L[3]);
    AssertEquals('FILECLOSE ed_p', L[4]);
  finally
    L.Free;
    A.Free;
  end;
end;

procedure TTestMacroBackspace.ScriptRunWhilePaused;
var
  b: Boolean;
begin
  StartMacro;
  PauseMacro;
  b := BeginMacroScriptRun;
  AssertFalse('not started', b);
  EndMacroScriptRun(b, True, 'C:\s\m.ths', '');
  AssertTrue('still paused', IsMacroPaused);
  AssertEquals(0, Pos('ToolsExecuteScript', Stop));
end;

procedure TTestMacroBackspace.ScriptRunFailed;
var
  b: Boolean;
begin
  StartMacro;
  b := BeginMacroScriptRun;
  AssertTrue('started', b);
  EndMacroScriptRun(b, False, 'C:\s\m.ths', '');
  AssertFalse('resumed', IsMacroPaused);
  AssertEquals(0, Pos('ToolsExecuteScript', Stop));
end;

procedure TTestMacroBackspace.ScriptRunNotRecording;
var
  b: Boolean;
begin
  b := BeginMacroScriptRun;
  AssertFalse('not started', b);
  EndMacroScriptRun(b, True, 'C:\s\m.ths', '');
  AssertFalse('not recording', IsMacroRecording);
end;

{ TTestMacroWindows }

// never shown, so none is the active one
function NewWindow: TfmChild;
begin
  Result := TfmChild.Create(nil);
  Result.FormStyle := fsNormal;
  Result.Position := poDesigned;
  Result.ShowInTaskBar := stNever;
  Result.SetBounds(-3000, -3000, 400, 200);
end;

function TTestMacroWindows.Link(const Kind: TLinkNotify; const Value): Integer;
begin
  Result := 0;
end;

procedure TTestMacroWindows.SetUp;
begin
  FOldLink := NotifyLink;
  NotifyLink := Link;
end;

procedure TTestMacroWindows.TearDown;
begin
  NotifyLink := FOldLink;
end;

procedure TTestMacroWindows.Numbers;
var
  A, B, C: TfmChild;
  Old: Integer;
begin
  B := nil;
  C := nil;
  A := NewWindow;
  try
    B := NewWindow;
    AssertEquals('the next one', A.Number + 1, B.Number);
    AssertTrue('found', WindowByNumber(B.Number) = B);
    Old := B.Number;
    FreeAndNil(B);
    AssertTrue('closed', WindowByNumber(Old) = nil);
    C := NewWindow;
    AssertEquals('not used again', Old + 1, C.Number);
    AssertTrue('none', WindowByNumber(0) = nil);
    AssertTrue('too big', WindowByNumber(Int64(A.Number) + Int64($100000000)) = nil);
  finally
    A.Free;
    B.Free;
    C.Free;
  end;
end;

procedure TTestMacroWindows.OfACommand;
var
  A, B: TfmChild;
  Outer, Inner: Integer;
begin
  B := nil;
  A := NewWindow;
  try
    Outer := CommandWindowBegin;
    AssertEquals('opens none', 0, CommandWindowEnd(CommandWindowBegin));
    B := NewWindow;
    CommandShowsWindow(A);
    // a command inside that opens nothing changes nothing
    Inner := CommandWindowBegin;
    AssertEquals('inner', 0, CommandWindowEnd(Inner));
    AssertEquals('the last one', A.Number, CommandWindowEnd(Outer));
    // one that opens a window: so does the outer one
    Outer := CommandWindowBegin;
    Inner := CommandWindowBegin;
    CommandShowsWindow(B);
    AssertEquals('inner opens', B.Number, CommandWindowEnd(Inner));
    AssertEquals('outer, too', B.Number, CommandWindowEnd(Outer));
    // closed again at once
    Outer := CommandWindowBegin;
    CommandShowsWindow(B);
    FreeAndNil(B);
    AssertEquals('closed', 0, CommandWindowEnd(Outer));
  finally
    A.Free;
    B.Free;
  end;
end;

procedure TTestMacroWindows.OpensWindow(Sender: TObject);
begin
  FWindows.Add(NewWindow);
end;

// nothing goes back to the window: the line is as without numbers
procedure TTestMacroWindows.RecordUnused;
var
  A: uMacro.TAction;
  L: TStringList;
begin
  FWindows := TObjectList.Create;
  A := uMacro.TAction.Create(nil);
  L := TStringList.Create;
  try
    A.Name := 'acTestOpen';
    A.OnExecute := OpensWindow;
    StartMacro(True);
    A.Execute;
    A.Execute;
    StopMacro(L);
    AssertEquals('VAR ed_p FILE'#13#10'ed_p = FILEOPEN("::editor", "w")'#13#10 +
      '!CMD.TestOpen'#13#10'!CMD.TestOpen'#13#10'FILECLOSE ed_p'#13#10, L.Text);
  finally
    L.Free;
    A.Free;
    FreeAndNil(FWindows);
  end;
end;

initialization
  RegisterTest(TTestMacroWindows);
  RegisterTest(TTestMacro);
  RegisterTest(TTestMacroTyping);
  RegisterTest(TTestMacroBackspace);
end.
