(*
  Tiny Hexer - macro recording
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uMacro;

{$MODE DELPHI}

interface
uses
  THFloat80,
  Classes, ActnList, fDlgFindReplace, uStrings, THHexEditor, THCharsets;

// after the search; MacroCheckCurrentEditor before it, for the place it starts at
procedure AddFindReplaceMacro(Editor: TCustomTHHexEditor; const Rec: TFindReplaceRec; const DoReplace, DoAll: boolean);
procedure AddFindAllMacro(Editor: TCustomTHHexEditor; const Rec: TFindReplaceRec; const DoAll, DoOverwrite: boolean);
procedure MacroCheckCurrentEditor;
// Relative: begins in the window that is active when the macro is played, else in the one with the
// title of the active window. from then on windows go by their number
procedure StartMacro(Relative: Boolean = False);
// AParams: as after the name of a command, AWindow: that it has opened or switched to, or 0
procedure AddMacroCommand(const AName, AParams: string; AWindow: Integer);
// a window closes, whichever way. AAnswer: to the question whether to save it, '' without one;
// ASavedAs: the name it was given for that
procedure MacroWindowCloses(AWindow: Integer; const ACaption, AAnswer, ASavedAs: string);
// a line for a window that may be another than the current one, e.g. a click on its tab
procedure AddMacroWindowLine(AWindow: Integer; const ACaption, ALine: string);
// what changes data in between writes its line itself
procedure MacroChangeBegin;
procedure MacroChangeEnd;
// the data of a window change; a comment if nothing is recorded for it, so a gap is seen
procedure MacroDataChanged(AWindow: Integer; const ACaption: string; APosition, ACount: Int64);
// a command that closes several windows stands for them if all of AExpected closed with the same answer
procedure MacroCloseBegin;
procedure MacroCloseEnd(const AName: string; AExpected: Integer);
procedure AddMacroLine(const Line: string);
procedure ForceAddMacroLine(const Line: string);
// the macro as it is now
procedure GetMacro(Lines: TStrings);
procedure StopMacro(Lines: TStrings);
function IsMacroRecording: boolean;
function IsMacroPaused: boolean;
function EscapeMacroParam(sIn: string): string;
// a typed character as SendCharacters: the character code that the editor got
// (OnTypedChar), written as utf-8, so that playing gives the same code again
procedure AddEditorMacroKey(const CharCode: Word); overload;
// the same for the character code Ord(Key)
procedure AddEditorMacroKey(const Key: Char); overload;
// the delete key, before the editor takes it: the byte or the selection and
// Edit/Delete; True: UpdateKeyMacroPosition has to follow
function AddEditorDeleteKey(const Shift: TShiftState): Boolean;
procedure PauseMacro;
procedure ResumeMacro;
// a script run while recording: the run itself is not recorded inline
// (pauses), afterwards one call of Tools/Execute script is recorded
function BeginMacroScriptRun(AByUser: Boolean = True): Boolean;
// Started is the result of BeginMacroScriptRun; a failed run records nothing;
// ScriptName is the full name, expanded before the run
procedure EndMacroScriptRun(const Started, Succeeded: Boolean;
  const ScriptName, ScriptParams: string);
// after a key; APlace: the macro knows the place it leads to
procedure UpdateKeyMacroPosition(APlace: Boolean = True);
procedure NoMacros(List: TActionList);

type
  TAction = class(ActnList.TAction)
  private
    Parameters: array of string;
    procedure AddParameter(c: char; s: string); overload;
  protected
    function GetMacroName: string; virtual;
    procedure Loaded; override;
  public
    NoMacroAction: boolean;
    NoShortcut: boolean;     // neither a shortcut nor a tool button
    NothingDone: Boolean;    // set by OnExecute: not recorded this time
    DefaultShortCut: TShortCut; // before that of the settings
    DefaultKnown: Boolean;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function Execute: boolean; override;
    procedure ClearParameters;
    procedure AddParameter(s: string); overload;
    procedure AddParameter(i: int64); overload;
    procedure AddParameter(b: boolean); overload;
    procedure AddParameter(e: TFloat80); overload;
    function GetParameterLine: string;
  end;

// a dialog that does not end in TTHThemedForm.ShowModal (of windows)
procedure MacroDialogEnded(ADeclined: Boolean);
function RecordStr(IsRec, IsPause: boolean): string;


implementation
uses
  SysUtils, StrUtils, THHexEditorEx, ffmChild, uDataConv, uUtils, uExpression, uRun, THThemedForm;

const BoolStr: array[Boolean] of char = ('0', '1');


function RecordStr(IsRec, IsPause: boolean): string;
begin
  if not IsRec then
    Result := ''
  else
    if IsPause then
      Result := STR_REC_PAUSE
    else
      Result := STR_REC_REC;
end;

// the character set as a parameter of a command, '' for that without one
function CharsetParam(Editor: TCustomTHHexEditor; Charset: TTHCharset): string;
var
  i: Integer;
begin
  Result := '';
  i := ScriptCharset(Editor, Charset);
  if i <> TEXTCONVERT_ANSI then
    Result := IntToStr(i);
end;

// the parameters that are not always there: only as many as needed
function LastParams(const Values: array of string): string;
var
  i, n: Integer;
begin
  Result := '';
  n := High(Values);
  while (n >= 0) and (Values[n] = '') do
    Dec(n);
  for i := 0 to n do
    if Values[i] = '' then
      Result := Result + ','
    else
      Result := Result + ', ' + Values[i];
end;

function OneIf(Value: Boolean): string;
begin
  Result := '';
  if Value then
    Result := '1';
end;

procedure AddFindReplaceMacro(Editor: TCustomTHHexEditor; const Rec: TFindReplaceRec; const DoReplace, DoAll: boolean);
var
  s, New, IsText, All, NewSet: string;
begin
  s := '!CMD.EditFindReplace '+EscapeMacroParam(Rec.StrTextToFind)+
    ', '+BoolStr[rec.BoolIgnoreCase];
  if rec.BoolFindText then
    s := s+', 1'
  else
    if rec.BoolRegExp then
      s := s+', 2'
    else
      s := s+', 0';
  if rec.BoolUseWildcard then
    s := s+', '+EscapeMacroParam(Rec.StrWildcard)
  else
    s := s+',';
  New := '';
  IsText := '';
  All := '';
  NewSet := '';
  if DoReplace then
  begin
    New := EscapeMacroParam(Rec.StrTextToReplace);
    IsText := BoolStr[Rec.BoolReplaceText];
    All := BoolStr[DoAll];
    NewSet := CharsetParam(Editor, Rec.ReplaceCharset);
  end;
  s := s + LastParams([New, IsText, All, CharsetParam(Editor, Rec.FindCharset), NewSet, '',
    OneIf(Rec.BoolWildcardIsChar), OneIf(Rec.BoolBackwards), OneIf(Rec.BoolInSelection), OneIf(Rec.BoolWrap)]);
  ForceAddMacroLine(s);
end;

procedure AddFindAllMacro(Editor: TCustomTHHexEditor; const Rec: TFindReplaceRec; const DoAll, DoOverwrite: boolean);
var
  s: string;
begin
  s := '!CMD.EditFindStore '+EscapeMacroParam(Rec.StrTextToFind)+
    ', '+BoolStr[rec.BoolIgnoreCase];

  if rec.BoolFindText then
    s := s+', 1'
  else
    if rec.BoolRegExp then
      s := s+', 2'
    else
      s := s+', 0';
  if rec.BoolUseWildcard then
    s := s+', '+EscapeMacroParam(Rec.StrWildcard)
  else
    s := s+',';
  s := s+', '+BoolStr[DoAll]+', '+BoolStr[DoOverwrite] + LastParams([CharsetParam(Editor, Rec.FindCharset),
    OneIf(Rec.BoolWildcardIsChar), OneIf(Rec.BoolInSelection)]);
  ForceAddMacroLine(s);
end;


{ TAction }

procedure TAction.AddParameter(s: string);
begin
  AddParameter('s',s);
end;

procedure TAction.AddParameter(c: char; s: string);
begin
  SetLength(Parameters,Length(Parameters)+1);
  Parameters[Pred(Length(Parameters))] := c+s;
end;

procedure TAction.AddParameter(i: int64);
begin
  AddParameter('i',IntToStr(i));
end;

procedure TAction.AddParameter(e: TFloat80);
begin
  try
    AddParameter('e',ExprFloatToStr(e));
  except
    AddParameter('e','0');
  end;
end;

procedure TAction.AddParameter(b: boolean);
begin
  if b then
    AddParameter(1)
  else
    AddParameter(0);
end;

procedure TAction.ClearParameters;
begin
  Finalize(Parameters);
  Parameters := nil;
end;

constructor TAction.Create(AOwner: TComponent);
begin
  inherited;
  Parameters := nil;
  NoMacroAction := False;
end;

destructor TAction.Destroy;
begin
  ClearParameters;
  inherited;
end;

type
  TMacroWindows = array of record
    Number: Integer;
    Used: Boolean;
    Line: Integer;   // that sets the variable
    Plain: string;   // instead of it if the variable is not used
  end;

var
  __Macro: TStrings = nil;
  __Paused: boolean = False;
  // the first half of a typed surrogate pair, until the second comes
  __HighSurrogate: Word = 0;
  __Active: Integer = 0; // the number of the window
  __Force: Boolean = False; // all properties are written again
  __OldCommandWindow: Integer = 0; // of BeginMacroScriptRun
  // the last dialog of the running action: cancelled, or a question answered with no
  __Declined: Boolean = False;
  // MacroChangeBegin
  __Changing: Integer = 0;
  // the line of a key is written, its change follows
  __KeyChange: Boolean = False;
  // the last comment of MacroDataChanged
  __Lost: record
    Line, Window: Integer;
    First, Last: Int64;
  end;
  // the windows of the macro, w1 is the first
  __Windows: TMacroWindows = nil;
  // MacroCloseBegin
  __Closed: record
    Count, Lines, Active: Integer;
    Windows: TMacroWindows;
    Answer: string;
    Mixed: Boolean;
  end;
  __ACurPos: Int64 = -1;
  __ASelStart: Int64 = -1;
  __ASelCount: Int64 = -1;

  __ACharacterMode: integer = -1;
  __AInsertMode: integer = 2;
  __AInCharField: integer = 2;
  __ASecondDigit: Boolean = False;
  // the delete key is recorded with a selection, undo brings that back
  __KeyDeleted: Boolean = False;
  __ABytesPerRow: integer = -1;
  __ABytesPerColumn: integer = -1;

function WindowVar(AIndex: Integer): string;
begin
  Result := 'w' + IntToStr(AIndex + 1);
end;

// -1: not named yet
function MacroWindow(ANumber: Integer): Integer;
begin
  Result := High(__Windows);
  while (Result >= 0) and (__Windows[Result].Number <> ANumber) do
    Dec(Result);
end;

// the variable for a window: the next line sets it to AValue; APlain is the line without variable
procedure NewMacroWindow(ANumber: Integer; const AValue, APlain: string);
var
  i: Integer;
begin
  i := Length(__Windows);
  SetLength(__Windows, i + 1);
  __Windows[i].Number := ANumber;
  __Windows[i].Used := False;
  __Windows[i].Line := __Macro.Count;
  __Windows[i].Plain := APlain;
  __Macro.Add(WindowVar(i) + ' = ' + AValue);
end;

procedure AddMacroCommand(const AName, AParams: string; AWindow: Integer);
var
  Plain, Args: string;
begin
  if __Paused or (not Assigned(__Macro)) then
    Exit;
  Plain := '!CMD.' + AName + AParams;
  if (AWindow = 0) or (MacroWindow(AWindow) >= 0) then
    __Macro.Add(Plain)
  else
  begin
    Args := EscapeMacroParam('CMD.' + AName);
    if AParams <> '' then
      Args := Args + ',' + AParams;
    NewMacroWindow(AWindow, 'EXTERN(' + Args + ')', Plain);
  end;
  // the command switches there when it is played, too
  if (AWindow <> 0) and HasCurrentHChild and (CurrentHChild.Number = AWindow) and (__Active <> AWindow) then
  begin
    __Active := AWindow;
    __Force := True;
  end;
end;

procedure SwitchMacroWindow(AWindow: Integer; const ACaption: string);
var
  i: Integer;
begin
  if __Active = AWindow then
    Exit;
  i := MacroWindow(AWindow);
  if i < 0 then
    __Macro.Add('CURRENTFILE=' + EscapeMacroParam(ACaption))
  else
  begin
    __Windows[i].Used := True;
    __Macro.Add('CURRENTWINDOW = ' + WindowVar(i));
  end;
  __Active := AWindow;
  __Force := True;
end;

procedure AddMacroWindowLine(AWindow: Integer; const ACaption, ALine: string);
begin
  if __Paused or (not Assigned(__Macro)) then
    Exit;
  SwitchMacroWindow(AWindow, ACaption);
  __Macro.Add(ALine);
end;

procedure MacroChangeBegin;
begin
  Inc(__Changing);
end;

procedure MacroChangeEnd;
begin
  Dec(__Changing);
end;

procedure MacroDataChanged(AWindow: Integer; const ACaption: string; APosition, ACount: Int64);
var
  S: string;
begin
  if __Paused or (not Assigned(__Macro)) or (__Changing > 0) or __KeyChange or (ACount <= 0) then
    Exit;
  // more of the same: one line
  if (__Lost.Line > 0) and (__Lost.Line = __Macro.Count - 1) and (__Lost.Window = AWindow) then
  begin
    __Lost.First := Min(__Lost.First, APosition);
    __Lost.Last := Max(__Lost.Last, APosition + ACount - 1);
    __Macro.Delete(__Lost.Line);
  end
  else
  begin
    __Lost.Window := AWindow;
    __Lost.First := APosition;
    __Lost.Last := APosition + ACount - 1;
  end;
  S := Format('= not recorded: data changed at 0x%x, %d bytes', [__Lost.First, __Lost.Last - __Lost.First + 1]);
  if AWindow <> __Active then
    S := S + ' in ' + EscapeMacroParam(ACaption);
  __Lost.Line := __Macro.Add(S);
end;

procedure MacroWindowCloses(AWindow: Integer; const ACaption, AAnswer, ASavedAs: string);
var
  S: string;
begin
  Inc(__Closed.Count);
  if ASavedAs <> '' then
    __Closed.Mixed := True;
  if AAnswer <> '' then
  begin
    if (__Closed.Answer <> '') and (__Closed.Answer <> AAnswer) then
      __Closed.Mixed := True;
    __Closed.Answer := AAnswer;
  end;
  if __Paused or (not Assigned(__Macro)) then
    Exit;
  SwitchMacroWindow(AWindow, ACaption);
  if ASavedAs <> '' then
    __Macro.Add('!CMD.FileSaveAs ' + EscapeMacroParam(ASavedAs));
  S := '!CMD.FileClose';
  // after "Save as" there is nothing to ask
  if (AAnswer <> '') and (ASavedAs = '') then
    S := S + ' , ' + EscapeMacroParam(AAnswer);
  __Macro.Add(S);
  __Active := 0;
end;

procedure MacroCloseBegin;
begin
  __Closed.Count := 0;
  __Closed.Answer := '';
  __Closed.Mixed := False;
  __Closed.Active := __Active;
  __Closed.Windows := Copy(__Windows);
  if Assigned(__Macro) then
    __Closed.Lines := __Macro.Count;
end;

procedure MacroCloseEnd(const AName: string; AExpected: Integer);
var
  S: string;
begin
  if __Paused or (not Assigned(__Macro)) or __Closed.Mixed or (__Closed.Count <> AExpected) then
    Exit;
  while __Macro.Count > __Closed.Lines do
    __Macro.Delete(__Macro.Count - 1);
  __Windows := __Closed.Windows;
  __Active := __Closed.Active;
  S := '';
  if __Closed.Answer <> '' then
    S := ' ' + EscapeMacroParam(__Closed.Answer);
  AddMacroCommand(AName, S, 0);
end;

procedure StartMacro(Relative: Boolean);
begin
  if Assigned(__Macro) then
    __Macro.Clear
  else
    __Macro := TStringList.Create;
  __Paused := False;
  __HighSurrogate := 0;
  __Active := 0;
  __Force := False;
  __Windows := nil;
  __ACurPos:=-1;
  __ASelStart:= -1;
  __ASelCount:=-1;
  __ACharacterMode:= -1;
  __AInsertMode:= 2;
  __ABytesPerRow:= -1;
  __ABytesPerColumn:= -1;
  __AInCharField:= 2;
  __ASecondDigit := False;
  __KeyDeleted := False;
  __KeyChange := False;
  __Lost.Line := 0;
  __Macro.Add('VAR ed_p FILE');
  __Macro.Add('ed_p = FILEOPEN("::editor", "w")');
  if Relative and HasCurrentHChild then
  begin
    __Active := CurrentHChild.Number;
    __Force := True;
    NewMacroWindow(__Active, 'CURRENTWINDOW', '');
  end;
end;

procedure MacroDialogEnded(ADeclined: Boolean);
begin
  // those of a script, e.g. one that runs on an event, say nothing about the action
  if not RunActive then
    __Declined := ADeclined;
end;

// dragged data would not be in the macro
function DragLocked: Boolean;
begin
  Result := IsMacroRecording and not __Paused;
end;

procedure PauseMacro;
begin
  __Paused := True;
end;

procedure ResumeMacro;
begin
  __Paused := False;
end;

procedure TakePlace(Editor: TCustomTHHexEditor);
begin
  with Editor do
  begin
    __ACurPos := CursorPosOrEnd;
    __ASelStart := Min(SelStart, SelEnd);
    __ASelCount := SelCount;
    __ASecondDigit := OnSecondDigit;
  end;
end;

// a place at the end of the macro that nothing has used: the next one replaces it
procedure DropPlace;
const
  PLACES: array[0..4] of string = ('SelStart', 'SelCount', 'CursorPos', 'SecondDigit', 'GOTOEOF');
var
  S: string;
  Found: Boolean;
begin
  repeat
    Found := False;
    if __Macro.Count > 0 then
      for S in PLACES do
        Found := Found or AnsiStartsStr('FILESETPROP ed_p "' + S + '" ', __Macro[__Macro.Count - 1]);
    if Found then
      __Macro.Delete(__Macro.Count - 1);
  until not Found;
end;

// a recorded command changed them, playing it does the same
procedure TakeEditorState;
begin
  if HasCurrentHChild and (__Active = CurrentHChild.Number) then
    with CurrentHEditor do
    begin
      __ACharacterMode := CurrentHEditor.CharsetId;
      __AInsertMode := Integer(InsertMode);
      __ABytesPerRow := BytesPerRow;
      __ABytesPerColumn := BytesPerColumn;
      TakePlace(CurrentHEditor);
    end;
end;

procedure CheckEditor(APlace: Boolean);
var
  bForce, bField, bPlace: boolean;
  nSelStart: Int64;
  iMode, i: integer;
begin
  if __Paused or (not Assigned(__Macro)) then
    Exit;
  if HasCurrentHChild then
    with CurrentHEditor do
    begin
      bForce := __Force;
      __Force := False;
      if __Active <> CurrentHChild.Number then
      begin
        __Active := CurrentHChild.Number;
        i := MacroWindow(__Active);
        if i < 0 then
        begin
          __Macro.Add('CURRENTFILE='+EscapeMacroParam(CurrentHChild.Caption));
          NewMacroWindow(__Active, 'CURRENTWINDOW', '');
        end
        else
        begin
          __Windows[i].Used := True;
          __Macro.Add('CURRENTWINDOW = ' + WindowVar(i));
        end;
        bForce := True;
      end;
      iMode := CurrentHEditor.CharsetId;

      if bForce or (iMode <> __ACharacterMode) then
      begin
        __ACharacterMode := iMode;
        __Macro.Add('FILESETPROP ed_p "CharacterMode" '+IntToStr(__ACharacterMode));
      end;

      if bForce or (Integer(InsertMode) <> __AInsertMode) then
      begin
        __AInsertMode := Integer(InsertMode);
        __Macro.Add('FILESETPROP ed_p "InsertMode" '+IntToStr(__AInsertMode));
      end;

      if bForce or (BytesPerRow <> __ABytesPerRow) then
      begin
        __ABytesPerRow := BytesPerRow;
        __Macro.Add('FILESETPROP ed_p "BytesPerRow" '+IntToStr(__ABytesPerRow));
      end;

      if bForce or (BytesPerColumn <> __ABytesPerColumn) then
      begin
        __ABytesPerColumn := BytesPerColumn;
        __Macro.Add('FILESETPROP ed_p "BytesPerColumn" '+IntToStr(__ABytesPerColumn));
      end;

      nSelStart := Min(SelStart, SelEnd);

      // before the place: changing the field ends a selection
      bField := bForce or (Integer(InCharField) <> __AInCharField);
      if APlace and (bField or (CursorPosOrEnd <> __ACurPos) or (nSelStart <> __ASelStart) or
        (SelCount <> __ASelCount) or (OnSecondDigit <> __ASecondDigit)) then
        DropPlace;
      if bField then
      begin
        __AInCharField := Integer(InCharField);
        __Macro.Add('FILESETPROP ed_p "InCharField" '+IntToStr(__AInCharField));
      end;

      bPlace := bField or (CursorPosOrEnd <> __ACurPos) or (nSelStart <> __ASelStart) or
        (SelCount <> __ASelCount) or (OnSecondDigit <> __ASecondDigit);
      if not APlace then
      begin
        // the next line that needs it, if the command does nothing
        if bField then
          __ACurPos := -1;
        bPlace := False;
      end;
      if bPlace then
      begin
        TakePlace(CurrentHEditor);
        if (DataSize > 0) and (__ASelStart = DataSize) and (__ASelCount = 0) then
          __Macro.Add('FILESETPROP ed_p "GOTOEOF" 1')
        else
        begin
          __Macro.Add('FILESETPROP ed_p "SelStart" '+IntToStr(__ASelStart));
          if __ASelCount <> 0 then
          begin
            __Macro.Add('FILESETPROP ed_p "SelCount" '+IntToStr(__ASelCount));
            // these leave the cursor at the start; after a search or with
            // the mouse it is at the end
            if __ACurPos <> __ASelStart then
              __Macro.Add('FILESETPROP ed_p "CursorPos" '+IntToStr(__ACurPos));
          end;
        end;
      end;

      // the lines above leave the cursor on the first digit
      if bPlace and __ASecondDigit then
        __Macro.Add('FILESETPROP ed_p "SecondDigit" 1');
    end;
end;

procedure MacroCheckCurrentEditor;
begin
  CheckEditor(True);
end;

procedure AddEditorMacroKey(const CharCode: Word);
var
  s, k: string;
begin
  if __Paused or (not Assigned(__Macro)) then
    Exit;
  MacroCheckCurrentEditor;
  __KeyChange := True;
  // tab only switches the field
  if (CharCode = 9) or (CharCode = Ord(^T)) then
    Exit;
  // a character code from $80 on is written as utf-8 (SendCharacters gives
  // the code back), not as raw byte (no valid utf-8 in the file) and not as
  // \0xhh (two of them may form a utf-8 character). a surrogate pair is one
  // character, a half without its partner cannot be written
  case CharCode of
    0..$7F: k := Char(CharCode);
    $D800..$DBFF:
    begin
      __HighSurrogate := CharCode;
      Exit;
    end;
    $DC00..$DFFF:
    begin
      if __HighSurrogate = 0 then
        Exit;
      k := UTF8Encode(UnicodeString(WideChar(__HighSurrogate)) +
        WideChar(CharCode));
    end;
  else
    k := UTF8Encode(UnicodeString(WideChar(CharCode)));
  end;
  __HighSurrogate := 0;
  k := EscapeMacroParam(k);
  if (__Macro.Count > 0) then
  begin
    s := __Macro[Pred(__Macro.Count)];
    if (Pos('FILESETPROP ed_p "SendCharacters" "', s) = 1) and (Length(s) < 80) then
    begin
      s := TrimRight(s);
      Delete(s,Length(s),1);
      __Macro[Pred(__Macro.Count)] := s+Copy(k,2,MaxInt);
      Exit;
    end;
  end;
  __Macro.Add('FILESETPROP ed_p "SendCharacters" '+k);
end;

function AddEditorDeleteKey(const Shift: TShiftState): Boolean;
var
  Start, Count: Int64;
  Overwrite: Boolean;
begin
  Result := False;
  if __Paused or (not Assigned(__Macro)) or not HasCurrentHChild then
    Exit;
  with CurrentHEditor do
  begin
    // as TCustomTHHexEditor.KeyDown
    if ReadOnlyView or NoSizeChange or (DataSize = 0) or
      not (InsertMode or (Shift = [ssCtrl])) then
      Exit;
    MacroCheckCurrentEditor;
    Overwrite := not InsertMode;
    if Overwrite then
    begin
      DropPlace;
      __Macro.Add('FILESETPROP ed_p "InsertMode" 1');
    end;
    if Overwrite or (SelCount = 0) then
    begin
      __KeyDeleted := True;
      DropPlace;
      Start := Min(SelStart, SelEnd);
      Count := SelCount;
      if Count = 0 then
      begin
        Start := GetCursorPos div BytesPerUnit * BytesPerUnit;
        Count := Min(BytesPerUnit, DataSize - Start);
      end;
      __Macro.Add('FILESETPROP ed_p "SelStart" ' + IntToStr(Start));
      __Macro.Add('FILESETPROP ed_p "SelCount" ' + IntToStr(Count));
    end;
    __Macro.Add('!CMD.EditDelete');
    __KeyChange := True;
    if Overwrite then
      __Macro.Add('FILESETPROP ed_p "InsertMode" 0');
    // written again unless UpdateKeyMacroPosition comes first: within a byte
    // or character the key leaves the cursor there, the command does not
    __ACurPos := -1;
    Result := (SelCount > 0) or ((GetCursorPos mod BytesPerUnit = 0) and not OnSecondDigit);
  end;
end;

procedure AddEditorMacroKey(const Key: Char);
begin
  AddEditorMacroKey(Word(Ord(Key)));
end;

procedure AddMacroLine(const Line: string);
begin
  if __Paused or (not Assigned(__Macro)) then
    Exit;
  __Macro.Add(Line);
end;

procedure ForceAddMacroLine(const Line: string);
begin
  if (not Assigned(__Macro)) then
    Exit;
  __Macro.Add(Line);
end;

function IsUndoLine(const Line: string): Boolean;
begin
  Result := AnsiStartsStr('!CMD.EditUndo', Line) or
    AnsiStartsStr('!CMD.EditRedo', Line);
end;

procedure GetMacro(Lines: TStrings);
var
  i: Integer;
begin
  Lines.Clear;
  if Assigned(__Macro) then
  begin
    Lines.Assign(__Macro);
    for i := High(__Windows) downto 0 do
      with __Windows[i] do
        if Used then
          Continue
        else if Plain <> '' then
          Lines[Line] := Plain
        else
          Lines.Delete(Line);
    for i := High(__Windows) downto 0 do
      if __Windows[i].Used then
        Lines.Insert(1, 'VAR ' + WindowVar(i) + ' LONGWORD');
    // a script is one undo step (OPTION UNDO): as long as it runs, there is
    // nothing to undo
    for i := 0 to Lines.Count - 1 do
      if IsUndoLine(Lines[i]) then
      begin
        Lines.Insert(0, 'OPTION UNDO, 0');
        Break;
      end;
    Lines.Add('FILECLOSE ed_p');
  end;
end;

procedure StopMacro(Lines: TStrings);
begin
  GetMacro(Lines);
  FreeAndNil(__Macro);
  __Windows := nil;
  __Paused := False;
end;

function IsMacroRecording: boolean;
begin
  Result := Assigned(__Macro);
end;

function IsMacroPaused: boolean;
begin
  Result := Assigned(__Macro) and __Paused;
end;


function BeginMacroScriptRun(AByUser: Boolean = True): Boolean;
begin
  Result := IsMacroRecording and not __Paused;
  if Result then
  begin
    // a script that runs on an event is no step of the macro
    if AByUser then
      MacroCheckCurrentEditor;
    __Paused := True;
    __OldCommandWindow := CommandWindowBegin;
  end;
end;

procedure EndMacroScriptRun(const Started, Succeeded: Boolean;
  const ScriptName, ScriptParams: string);
var
  s: string;
  Win: Integer;
begin
  if not Started then
    Exit;
  Win := CommandWindowEnd(__OldCommandWindow);
  __Paused := False;
  if not Succeeded then
    Exit;
  // the same parameters as acToolsExecuteScript records; the caller passes
  // the name expanded before the run
  s := ' ' + EscapeMacroParam(ScriptName);
  if ScriptParams <> '' then
    s := s + ', ' + EscapeMacroParam(ScriptParams);
  AddMacroCommand('ToolsExecuteScript', s, Win);
end;

function TAction.Execute: boolean;
var
  p, Pausing: boolean;
  OldWindow, Win: Integer;
begin
  // undo and redo bring their own place and selection
  CheckEditor(not IsUndoLine('!CMD.' + GetMacroName));
  ClearParameters;
  NothingDone := False;
  __Declined := False;
  p := __Paused;
  // OnExecute may set NoMacroAction (it records by itself)
  Pausing := not NoMacroAction;
  if Pausing then
    __Paused := True;
  OldWindow := CommandWindowBegin;
  Win := 0;
  try
    Result := inherited Execute;
  finally
    Win := CommandWindowEnd(OldWindow);
    if Pausing then
      __Paused := p;
  end;
  if Result and (not NoMacroAction) then
    if IsMacroRecording and (not __Paused) then
    begin
      if NoShortcut or (GetMacroName = '') then
        Exit;
      if not Assigned(OnExecute) then
        Exit;
      // played, it would ask again
      if NothingDone or (__Declined and (Parameters = nil)) then
        Exit;
      AddMacroCommand(GetMacroName, GetParameterLine, Win);
      TakeEditorState;
      if __KeyDeleted and IsUndoLine('!CMD.' + GetMacroName) then
      begin
        // played, it brings back the state before a key that is several lines here
        __ACurPos := -1;
        __AInsertMode := 2;
      end;
    end;
  ClearParameters;
end;



function TAction.GetMacroName: string;
begin
  Result := Copy(Name,3,MaxInt);
end;

function EscapeMacroParam(sIn: string): string;
var
  i: integer;
begin
  Result := '"';
  if Length(sIn)>0 then
    for i := 1 to Length(sIn) do
      case sIn[i] of
        #9: Result := Result+'\t';
        #10: Result := Result+'\n';
        #13: Result := Result+'\r';
        '\': Result := Result+'\\';
        #0..#8,#11,#12,#14..#31,'"': Result := Result+'\0x'+IntToHex(Ord(sIn[i]),2);
      else
        Result := Result+sIn[i];
      end;
  Result := Result+'"';
end;


function TAction.GetParameterLine: string;
var
  i: integer;
  s: string;
begin
  Result := '';
  for i := 0 to High(Parameters) do
  begin
    s := Parameters[i];
    if i > 0 then
      Result := Result + ',';
    if SameText(Copy(s, 1, 1), 'S') then
      Result := Result + ' ' + EscapeMacroParam(Copy(s, 2, MaxInt))
    else
      Result := Result + ' ' + Copy(s, 2, MaxInt);
  end;
end;

procedure UpdateKeyMacroPosition(APlace: Boolean);
begin
  __KeyChange := False;
  if not APlace then
    Exit;
  // another window gets its line first
  if HasCurrentHChild and (__Active = CurrentHChild.Number) then
    TakePlace(CurrentHEditor);
end;

procedure TAction.Loaded;
begin
  inherited;
  HelpKeyWord := Name;
  HelpType := htKeyWord;
end;

procedure NoMacros(List: TActionList);
var
  i: integer;
begin
  with List do
    for i := 0 to Pred(ActionCount) do
      if Actions[i] is TAction then
        TAction(Actions[i]).NoMacroAction := True;
end;

initialization
  DialogEnded := MacroDialogEnded;
  DataDragLocked := DragLocked;

finalization
  if Assigned(__Macro) then
    FreeAndNil(__Macro);


end.
