(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the script engine without the program: a script as text is compiled and
  run, the result is the value of its last assignment (as in the value editor) }
unit tcScript;

{$mode delphi}

interface

uses
  SysUtils, StrUtils, Classes, LCLType, fpcunit, testregistry, uScript, uToolSpec, uPlugins, uUtils,
  THFloat80, THDataTypes, uExpression, uCmdEffect, uLog,
  THScriptFiles, uPersistence, tcSettings;

type
  TTestScript = class(TTestCase)
  private
    FScript: TScript;
    FArgs: string;
    procedure Exec(const Lines: array of string);
    function Ordinal: Int64;
    function Text: string;
    function Outcome(const Lines: array of string): string;
    function DecOf(const AExpr: string): string;
    procedure Gives(const AName: string; const ALines: array of string; const AExpected: string);
    function Float: TFloat80;
    function ErrorOf(const Lines: array of string): Integer;
    function IsTestFunction(const S: string): Boolean;
    procedure TestProc(Sender: TCustomPlugin; const Func: string;
      const Args: TPluginVars);
    function ArgsOf(const Line: string): string;
    procedure OpensWindow(Sender: TCustomPlugin; const Func: string; const Args: TPluginVars);
    procedure TestAsk(Sender: TCustomPlugin; const Args: TPluginVars;
      var AVar: TPluginVar);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FloatTexts;
    procedure Arithmetic;
    procedure LiteralsAsVariables;
    procedure ArithmeticLimits;
    procedure LogWrite;
    procedure MsgBoxInLog;
    procedure TextBoxInLog;
    procedure TextsByBytes;
    procedure OneCharTexts;
    procedure NegativeOperands;
    procedure ScriptNoDialogLogs;
    procedure InputQueriesInLog;
    procedure DialogCancelInScript;
    procedure Shift;
    procedure QWordValues;
    procedure QWordUnsigned;
    procedure IntegerOperators;
    procedure MixedOperators;
    procedure RemovedTypes;
    procedure DataFromText;
    procedure HexWithLength;
    procedure NegativeHexWithLength;
    procedure DataOfOddLengths;
    procedure OneCharacterIsNoNumber;
    procedure HexNumbers;
    procedure IfGotoBigNumber;
    procedure IfGotoFirst;
    procedure NoTagOfData;
    procedure LongEnvironmentText;
    procedure Data2TextBigEndian;
    procedure FileBigEndian;
    procedure Literals64;
    procedure Texts;
    procedure HexToBin;
    procedure UnpackedText;
    procedure Floats;
    procedure IfElse;
    procedure WhileLoop;
    procedure CompareLiteralFirst;
    procedure CompareWithFunction;
    procedure RegWriteKinds;
    procedure LoopsWithFunction;
    procedure UserError;
    procedure ErrorNumbers;
    procedure CopyTagsParameters;
    procedure LargeCounts;
    procedure ReadPastEnd;
    procedure VarRefs;
    procedure VarRefEmpty;
    procedure UnknownCommand;
    procedure NulEndsScript;
    procedure MenuOptions;
    procedure EventOptions;
    procedure ToolOptions;
    procedure SettingsOfEachScript;
    procedure SettingsAreaNames;
    procedure CommandArguments;
    procedure ExternFunction;
    procedure ArgumentsWithOperators;
    procedure NulInFileGetOptions;
    procedure NulAtBlockBorder;
    procedure BinaryFailsAtLine1;
    procedure UnclosedHeredocFast;
    procedure HeredocStillWorks;
    procedure IncludeCutAtNul;
    procedure ArgumentEnds;
  end;

implementation

const
  NL = #13#10;
  // error numbers of uScript (implementation part there), also in the help
  SCRIPT_ERROR_USER = 36;  // ERROR command
  SCRIPT_ERROR_ABORT = 42; // aborted by user (cancel button etc)
  SCRIPT_ERR_C_CMD = 257;  // unknown command
  SCRIPT_ERR_C_PARAMCOUNT = 258;  // wrong number of arguments
  SCRIPT_ERR_C_HEREDOC = 281;  // here document without its closing line

function Join(const Lines: array of string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Lines) do
    Result := Result + Lines[i] + NL;
end;

// ascii text into a stream (byte for byte)
procedure PutText(M: TStream; const S: string);
begin
  if S <> '' then
    M.WriteBuffer(S[1], Length(S));
end;

// pseudo-random bytes in which some lines end in '<<' (a here document that
// is never closed, as in many binary files)
procedure PutGarbage(M: TStream; Count: Integer);
var
  i: Integer;
  Seed: Cardinal;
begin
  Seed := 12345;
  for i := 1 to Count do
  begin
    {$push}{$q-}{$r-}
    Seed := Seed * 1103515245 + 12345;
    {$pop}
    if i mod 997 = 0 then
      PutText(M, '<<'#13#10)
    else
      M.WriteByte(Byte(Seed shr 16));
  end;
end;

function TempScriptName(const Name: string): string;
begin
  Result := IncludeTrailingPathDelimiter(GetTempDir) + Name;
end;

procedure TTestScript.SetUp;
begin
  FScript := TScript.Create;
end;

procedure TTestScript.TearDown;
begin
  FreeAndNil(FScript);
end;

procedure TTestScript.Exec(const Lines: array of string);
begin
  FScript.LoadFromString(Join(Lines), 'unittest');
  try
    FScript.Run;
  except
    // as the program does: the error of the script with its number
    FScript.RaiseScriptError;
    raise;
  end;
end;

// TEXT() and what becomes text on its own follow the setting; the second parameter does not
procedure TTestScript.FloatTexts;
const
  LONG4 = '2.79999995231628418';
  LONG8 = '0.100000000000000006';
  LONG10 = '2.7999999523162841797';

  procedure Check(const Expr, Expected: string);
  begin
    AssertEquals(Expr, Expected, Outcome(['var f single d double e extended r text', 'f = 2.8', 'd = 0.1',
      'e = 0.1', 'r = ' + Expr]));
  end;

begin
  try
    Check('text(f)', LONG4);
    Check('text(d)', LONG8);
    Check('text(f, "short")', '2.8');
    Check('text(-f, "SHORT")', '-' + LONG10); // calculated: 80 bits
    Check('text(single(-f), "SHORT")', '-2.8');
    Check('text(d, "short")', '0.1');
    Check('text(e, "short")', '0.1');
    ShortFloats := True;
    Check('text(f)', '2.8');
    Check('text(d)', '0.1');
    Check('text(f, "Exact")', LONG4);
    Check('text(d, "exact")', LONG8);
    // calculated with 80 bits
    Check('text(f * 1)', LONG10);
    Check('text(single(f * 1))', '2.8');
    // no floating point number
    Check('text(5, "exact")', '0x05');
    Check('text("ab", "short")', 'ab');
    AssertTrue('another word', Pos('"long" is neither', Outcome(['var r text', 'r = text(1.5, "long")'])) > 0);
    AssertTrue('three', Pos('ERR', Outcome(['var r text', 'r = text(1.5, "short", 1)'])) = 1);
  finally
    ShortFloats := False;
  end;
end;

function TTestScript.Ordinal: Int64;
begin
  Result := FScript.OrdinalVarValue(FScript.LastAssignment);
end;

function TTestScript.Text: string;
begin
  Result := FScript.TextVarValue(FScript.LastAssignment);
end;

function TTestScript.Float: TFloat80;
begin
  Result := FScript.FloatVarValue(FScript.LastAssignment);
end;

function TTestScript.ErrorOf(const Lines: array of string): Integer;
begin
  Result := 0;
  try
    Exec(Lines);
  except
    on E: EPlugin do
      Result := E.ErrorNumber;
  end;
end;

// the result as text, 'ERR' and the message for an error
function TTestScript.Outcome(const Lines: array of string): string;
begin
  try
    Exec(Lines);
    Result := Text;
  except
    on E: Exception do
      Result := 'ERR ' + E.Message;
  end;
end;

{ an expression of literals is calculated when the script is read: it must give what the same
  values in variables give when it runs }
procedure TTestScript.LiteralsAsVariables;
const
  VALUES: array[0..10, 0..1] of string = (('0', 'sigqword'), ('1', 'sigqword'), ('7', 'sigqword'),
    ('-3', 'sigqword'), ('9223372036854775807', 'sigqword'), ('0x8000000000000000', 'sigqword'),
    ('2.5', 'extended'), ('8.0', 'extended'), ('0.0', 'extended'), ('''a''', 'char'), ('''ab''', 'text'));
  OPS: array[0..16] of string = ('+', '-', '*', '/', '//', 'mod', 'and', 'or', 'xor', '<<', '>>',
    '**', '==', '!=', '<', '>', '<=');
  UNARY: array[0..1] of string = ('-', 'not ');
var
  i, j: Integer;
  Op, Differ: string;

  procedure Compare(const ALiteral, AVariable: string);
  var
    a, b: string;
  begin
    a := Outcome(['var r text', 'r = text(' + ALiteral + ')']);
    b := Outcome(['var x ' + VALUES[i, 1] + ' y ' + VALUES[j, 1] + ' r text', 'x = ' + VALUES[i, 0],
      'y = ' + VALUES[j, 0], 'r = text(' + AVariable + ')']);
    // the message names another line
    if (Copy(a, 1, 3) = 'ERR') and (Copy(b, 1, 3) = 'ERR') then
      Exit;
    if a <> b then
      Differ := Differ + LineEnding + ALiteral + ': ' + a + ', variables: ' + b;
  end;

begin
  Differ := '';
  for i := 0 to High(VALUES) do
  begin
    j := i;
    for Op in UNARY do
      Compare(Op + '(' + VALUES[i, 0] + ')', Op + 'x');
    for j := 0 to High(VALUES) do
      for Op in OPS do
        // a character times a number: a literal is a text there, CHAR a number
        if (Op <> '*') or (VALUES[i, 1] <> 'char') or (VALUES[j, 1] <> 'sigqword') then
          Compare('(' + VALUES[i, 0] + ') ' + Op + ' (' + VALUES[j, 0] + ')', 'x ' + Op + ' y');
  end;
  AssertEquals('', Differ);
  AssertEquals('aaa', Outcome(['var r text', 'r = ''a'' * 3']));
  AssertEquals(75000, Length(Outcome(['var r text', 'r = "\0xFF" * 75000'])));
  AssertEquals('---', Outcome(['var n byte r text', 'n = 3', 'r = text(''-'') * n']));
  AssertEquals('291', Outcome(['var c char r text', 'c = ''a''', 'r = dec(c * 3)']));
end;

procedure TTestScript.ArithmeticLimits;

  procedure Check(const AExpected, AExpr: string);
  begin
    AssertEquals(AExpr, AExpected, Copy(Outcome(['var m sigqword t sigqword r text',
      'm = 0x8000000000000000', 't = 2', 'r = dec(' + AExpr + ')']), 1, Length(AExpected)));
  end;

begin
  Check('0', 'm mod -1');
  Check('0', '0x8000000000000000 mod -1');
  Check('ERR', 'm / -1');
  Check('4611686018427387904', 't ** 62');
  Check('ERR', 't ** 63');
  Check('ERR', '2 ** 63');
  Check('-9223372036854775808', '(-t) ** 63');
  Check('ERR', '(-t) ** 64');
  // an exponent above 32 bits
  Check('ERR', 't ** 4294967296');
  Check('0', '(t - 2) ** 4294967296');
  Check('1', '(t - 1) ** m');
  Check('-1', '(t - 3) ** 9223372036854775807');
  Check('0', 't ** -1');
  Check('ERR', '(t - 2) ** -1');
end;

procedure TTestScript.Arithmetic;
begin
  Exec(['var a dword', 'a = 1 + 2 * 3']);
  AssertEquals('precedence', 7, Ordinal);
  Exec(['var a dword', 'a = (1 + 2) * 3']);
  AssertEquals('parenthesis', 9, Ordinal);
  Exec(['var a siglongword', 'a = 5 - 8']);
  AssertEquals('negative', -3, Ordinal);
end;

procedure TTestScript.LogWrite;
var
  M: TLogMemoryAppender;
begin
  LogResetLevels;
  LogSetLevel('Script', llTrace);
  M := TLogMemoryAppender.Create;
  LogAddAppender(M);
  try
    Exec(['logwrite "info", "hello"', 'logwrite 4, "x"+"y"', 'logwrite " TRACE ", "t"']);
    LogFlush;
    AssertEquals('entries', 3, M.Count);
    AssertEquals('category', 'Script.unittest', M.Entry(0).Category);
    AssertTrue('level by name', M.Entry(0).Level = llInfo);
    AssertEquals('text', 'hello', M.Entry(0).Text);
    AssertTrue('level by number', M.Entry(1).Level = llError);
    AssertEquals('expression', 'xy', M.Entry(1).Text);
    AssertTrue('trimmed name', M.Entry(2).Level = llTrace);
    AssertEquals('unknown level', 46,
      ErrorOf(['logwrite "LOUD", "x"']));
    AssertEquals('off is no level', 46,
      ErrorOf(['logwrite 6, "x"']));
  finally
    LogRemoveAppender(M);
    M.Free;
    LogResetLevels;
  end;
end;

procedure TTestScript.MsgBoxInLog;
var
  Log, OldLog: string;
  OldExit, i: Integer;
  SL: TStringList;

  // the answer of the function form, without a window while SCRIPT_LOG is set
  procedure Answer(const Args: string; Expected: Integer);
  begin
    Exec(['var a siglongword', 'a = MSGBOX(' + Args + ')']);
    AssertEquals('MSGBOX(' + Args + ')', Expected, Ordinal);
  end;

begin
  Log := GetTempDir + 'th_msgbox_test.log';
  SysUtils.DeleteFile(Log);
  OldLog := SCRIPT_LOG;
  OldExit := ExitCode;
  // must be set before any MSGBOX line: otherwise a real box opens
  SCRIPT_LOG := Log;
  SL := TStringList.Create;
  try
    Answer('"a"', IDOK);
    Answer('"a", 1', IDCANCEL);
    Answer('"a", 2, "t"', IDABORT);
    Answer('"a", 4, ""', IDNO);
    Answer('"a", 3', IDCANCEL);
    Answer('"a", 5', IDCANCEL);
    Answer('"a", 6', IDCANCEL);
    Answer('"a", 0', IDOK);
    SL.LoadFromFile(Log);
    AssertEquals('one line per call', 8, SL.Count);
    for i := 0 to SL.Count - 1 do
      AssertEquals('function form', 'MSGBOX: a', SL[i]);
    SysUtils.DeleteFile(Log);
    ExitCode := 0;
    Exec(['MSGBOX "b"', 'MSGBOX "b", 4', 'MSGBOX "b", 0, ""']);
    AssertEquals('no error', 0, ExitCode);
    Exec(['MSGBOX "b", 16, "t"']);
    AssertEquals('error box', 1, ExitCode);
    SL.LoadFromFile(Log);
    AssertEquals('one line per call', 4, SL.Count);
    for i := 0 to SL.Count - 1 do
      AssertEquals('procedure form', 'MSGBOX: b', SL[i]);
    // the lines of a text stay, and none looks like a message of its own
    SysUtils.DeleteFile(Log);
    Exec(['MSGBOX "a\r\nERROR: b\nc\r\n"']);
    SL.LoadFromFile(Log);
    AssertEquals('lines', 'MSGBOX: a' + LineEnding + '  ERROR: b' + LineEnding + '  c' + LineEnding, SL.Text);
  finally
    SL.Free;
    SCRIPT_LOG := OldLog;
    ExitCode := OldExit;
    SysUtils.DeleteFile(Log);
  end;
end;

// == and TEXTPOS take the bytes as they are, as the help says
procedure TTestScript.TextsByBytes;

  procedure Gives(const Expr: string; Expected: Integer);
  begin
    Exec(['var a siglongword', 'a = ' + Expr]);
    AssertEquals(Expr, Expected, Ordinal);
  end;

begin
  // functions: two literals are compared by the compiler
  Gives('TEXTLOWER("AB") == "ab"', 1);
  Gives('TEXTLOWER("AB") == "AB"', 0);
  Gives('HEX2BIN("410042") == HEX2BIN("410042")', 1);
  Gives('HEX2BIN("410042") == HEX2BIN("410043")', 0);
  Gives('HEX2BIN("FF") == HEX2BIN("FE")', 0);
  Gives('TEXTPOS("b", "aBb")', 3);
  Gives('TEXTPOS(HEX2BIN("0043"), HEX2BIN("41004200FF0043"))', 6);
end;

// a text with one character is a text like any other: as CHAR it counted as its code
procedure TTestScript.OneCharTexts;

  procedure Gives(const Expr: string; Expected: Integer);
  begin
    Exec(['var a siglongword', 'a = ' + Expr]);
    AssertEquals(Expr, Expected, Ordinal);
  end;

begin
  Gives('SIGQWORD(DEC(12))', 12);
  Gives('SIGQWORD(DEC(5))', 5);
  Gives('SIGQWORD(TEXT(5))', 5);
  Gives('SIGQWORD(TEXTCOPY("5x", 1, 1))', 5);
  Gives('SIGQWORD(TEXTCHOP("5 "))', 5);
  Gives('SIGQWORD(HEX(5, 0, 1))', 5);
  Gives('SIGQWORD(EXTRACTNAME("5"))', 5);
  Gives('TYPEOF(TEXTCOPY("5x", 1, 1))', 6);
  Gives('TEXTCOPY("5x", 1, 1) == "5"', 1);
  // what is a CHAR still counts as its code
  Gives('BYTE("5")', 53);
  Gives('BYTE(CHAR(TEXTCOPY("5x", 1, 1)))', 53);
  Gives('TYPEOF("5")', 1);
end;

// as the help says: negative numbers
procedure TTestScript.NegativeOperands;

  procedure Gives(const Expr: string; Expected: Int64);
  begin
    Exec(['var a sigqword n sigqword', 'n = -7', 'a = ' + Expr]);
    AssertEquals(Expr, Expected, Ordinal);
  end;

begin
  Gives('n / 2', -3);
  Gives('n MOD 2', -1);
  Gives('n >> 1', 9223372036854775804);
  Gives('(n - 1) / 2', -4);
end;

procedure TTestScript.TextBoxInLog;
var
  Log, OldLog, Expected: string;
  SL: TStringList;
begin
  // the text of TEXT(6) as an expression gives it
  Exec(['var t text', 't = ''x''+TEXT(6)+''y''']);
  Expected := Text;
  Log := GetTempDir + 'th_textbox_test.log';
  SysUtils.DeleteFile(Log);
  OldLog := SCRIPT_LOG;
  // must be set before any TEXTBOX line: otherwise a real box opens
  SCRIPT_LOG := Log;
  SL := TStringList.Create;
  try
    Exec(['TEXTBOX "a"']);
    Exec(['TEXTBOX "b", "title"']);
    // a text at the start of an expression without blanks is not an
    // argument of its own (it was: "needs 1..2 arguments")
    Exec(['TEXTBOX ''x''+TEXT(6)+''y'', ''T''']);
    Exec(['TEXTBOX ''a,b''+"c"']);
    // with blanks the expression needs parentheses (blanks separate arguments)
    Exec(['TEXTBOX (''x'' + TEXT(6) + ''y''), ''T''']);
    SL.LoadFromFile(Log);
    AssertEquals('one line per call', 5, SL.Count);
    AssertEquals('text only', 'TEXTBOX: a', SL[0]);
    AssertEquals('title not logged', 'TEXTBOX: b', SL[1]);
    AssertEquals('expression after text', 'TEXTBOX: ' + Expected, SL[2]);
    AssertEquals('comma in text', 'TEXTBOX: a,bc', SL[3]);
    AssertEquals('in parentheses', 'TEXTBOX: ' + Expected, SL[4]);
  finally
    SL.Free;
    SCRIPT_LOG := OldLog;
    SysUtils.DeleteFile(Log);
  end;
end;

// the host pattern of INPUT, ASK... (ffmTinyHexer1Main): a dialog that is
// not shown under SCRIPT_LOG counts as Cancel, which is Abort
procedure TTestScript.TestAsk(Sender: TCustomPlugin; const Args: TPluginVars;
  var AVar: TPluginVar);
begin
  AVar.Kind := vkText;
  AVar.T_Value := 'answer';
  if ScriptNoDialog('TESTASK') then
    Abort;
end;

procedure TTestScript.ScriptNoDialogLogs;
var
  Log, OldLog, OldBatch: string;
  OldExit: Integer;
  SL: TStringList;
begin
  Log := GetTempDir + 'th_nodialog_test.log';
  SysUtils.DeleteFile(Log);
  OldLog := SCRIPT_LOG;
  OldBatch := DEF_BATCHLOG;
  OldExit := ExitCode;
  SL := TStringList.Create;
  try
    SCRIPT_LOG := '';
    DEF_BATCHLOG := '';
    ExitCode := 0;
    AssertFalse('dialogs allowed', ScriptNoDialog('X'));
    AssertFalse('no log written', FileExists(Log));
    SCRIPT_LOG := Log;
    AssertTrue('AI script', ScriptNoDialog('X'));
    SL.LoadFromFile(Log);
    AssertEquals('one line', 1, SL.Count);
    AssertEquals('text', 'DIALOG: X: answered with Cancel',
      Copy(SL[0], 1, Length('DIALOG: X: answered with Cancel')));
    AssertEquals('no error', 0, ExitCode);
    SysUtils.DeleteFile(Log);
    SCRIPT_LOG := '';
    DEF_BATCHLOG := Log;
    AssertTrue('batch', ScriptNoDialog('Y'));
    SL.LoadFromFile(Log);
    AssertEquals('one line in the batch log', 1, SL.Count);
    AssertEquals('batch text', 'DIALOG: Y: answered with Cancel',
      Copy(SL[0], 1, Length('DIALOG: Y: answered with Cancel')));
    AssertEquals('no error in batch', 0, ExitCode);
    // the running script command is named after the dialog (Plugin_Proc)
    SysUtils.DeleteFile(Log);
    SCRIPT_DIALOG_CMD := '!CMD.X';
    AssertTrue('with command', ScriptNoDialog('Z'));
    SL.LoadFromFile(Log);
    AssertEquals('one line with command', 1, SL.Count);
    AssertEquals('command text', 'DIALOG: Z (!CMD.X): answered with Cancel',
      Copy(SL[0], 1, Length('DIALOG: Z (!CMD.X): answered with Cancel')));
  finally
    SL.Free;
    SCRIPT_LOG := OldLog;
    DEF_BATCHLOG := OldBatch;
    SCRIPT_DIALOG_CMD := '';
    ExitCode := OldExit;
    SysUtils.DeleteFile(Log);
  end;
end;

// the arguments a command gets, each in brackets
procedure TTestScript.TestProc(Sender: TCustomPlugin; const Func: string;
  const Args: TPluginVars);
var
  i: Integer;
begin
  FArgs := '';
  for i := 0 to High(Args) do
    if Args[i].Kind = vkNone then
    begin
      AssertEquals('text of an omitted argument', '', Sender.ExternalArg(Func, Args[i]));
      FArgs := FArgs + '[-]';
    end
    else
      FArgs := FArgs + '[' + Sender.ExternalArg(Func, Args[i]) + ']';
end;

function TTestScript.ArgsOf(const Line: string): string;
begin
  FArgs := '-';
  FScript.OnProc := TestProc;
  try
    Exec([Line]);
  finally
    FScript.OnProc := nil;
  end;
  Result := FArgs;
end;

procedure TTestScript.OpensWindow(Sender: TCustomPlugin; const Func: string;
  const Args: TPluginVars);
begin
  TestProc(Sender, Func, Args);
  FArgs := Func + FArgs;
  if Func = 'CMD.OPEN' then
    Sender.CommandWindow := 7;
end;

// EXTERN as a function: the number of the window
procedure TTestScript.ExternFunction;

  function OrdinalOf(const Expr: string): Int64;
  begin
    Exec(['var a sigqword', 'a = ' + Expr]);
    Result := Ordinal;
  end;

begin
  FScript.OnProc := OpensWindow;
  try
    AssertEquals(7, OrdinalOf('EXTERN("CMD.Open", "a", 2)'));
    AssertEquals('arguments', 'CMD.OPEN[a][2]', FArgs);
    AssertEquals('no window', 0, OrdinalOf('EXTERN("CMD.Other")'));
    AssertEquals('no arguments', 'CMD.OTHER', FArgs);
    AssertEquals('in an expression', 15, OrdinalOf('EXTERN("CMD.Open", 1 + 2 * 3) * 2 + EXTERN("CMD.Other") + 1'));
    Exec(['EXTERN "CMD.Open", "a"']);
    AssertEquals('the command as before', 'CMD.OPEN[a]', FArgs);
  finally
    FScript.OnProc := nil;
  end;
end;

// an omitted argument has no value, for the command it is an empty text
procedure TTestScript.CommandArguments;
begin
  AssertEquals('all given', '[1][a]', ArgsOf('!CMD.X 1, "a"'));
  AssertEquals('empty text', '[1][][2]', ArgsOf('!CMD.X 1, "", 2'));
  AssertEquals('omitted', '[1][-][2]', ArgsOf('!CMD.X 1,,2'));
  AssertEquals('omitted, blanks', '[1][-][-][2]', ArgsOf('!CMD.X 1, , ,2'));
  // a comma at the end as well, it does not repeat the argument before
  AssertEquals('comma at the end', '[1][-]', ArgsOf('!CMD.X 1,'));
  AssertEquals('comma and blanks at the end', '[1][-]', ArgsOf('!CMD.X 1,  '));
  AssertEquals('two commas at the end', '[a][-][-]', ArgsOf('!CMD.X "a",,'));
  // a comma after the name: the first one is omitted
  AssertEquals('only a comma', '[-][-]', ArgsOf('!CMD.X ,'));
  AssertEquals('the first omitted', '[-][a]', ArgsOf('!CMD.X , "a"'));
  AssertEquals('no blank', '[-][a]', ArgsOf('!CMD.X,"a"'));
  AssertEquals('two omitted', '[-][-][a]', ArgsOf('!CMD.X , , "a"'));
  AssertEquals('blank before the name', '[-][a]', ArgsOf('! CMD.X , "a"'));
  AssertEquals('blank, given', '[1][a]', ArgsOf('! CMD.X 1, "a"'));
  AssertEquals('an expression', '[ab][2]', ArgsOf('!CMD.X "a" + "b", 2'));
  AssertEquals('negative', '[-1]', ArgsOf('!CMD.X -1'));
  // there the name is a parameter itself
  AssertEquals('extern', '[1][2]', ArgsOf('extern "CMD.X", 1, 2'));
  AssertEquals('extern, omitted', '[-][2]', ArgsOf('extern "CMD.X", , 2'));
  // a command with a fixed number of arguments has one too many then
  AssertEquals('option', SCRIPT_ERR_C_PARAMCOUNT, ErrorOf(['option title, "x",']));
  AssertEquals('goto', SCRIPT_ERR_C_PARAMCOUNT, ErrorOf(['goto x,', '@@x']));
  AssertEquals('var', SCRIPT_ERR_C_PARAMCOUNT, ErrorOf(['var a byte,']));
  AssertEquals('search only', '[a][1][1][-][-][-][-][DOS]',
    ArgsOf('!CMD.EditFindReplace "a", 1, 1, , , , , "DOS"'));
end;

procedure TTestScript.InputQueriesInLog;
var
  Log, OldLog, S: string;
  SL: TStringList;
begin
  Log := GetTempDir + 'th_inputquery_test.log';
  SysUtils.DeleteFile(Log);
  OldLog := SCRIPT_LOG;
  // must be set before the calls: otherwise a real input box opens
  SCRIPT_LOG := Log;
  SL := TStringList.Create;
  try
    // a broken predicate must fail here, before a window could open
    AssertTrue('no dialogs', ScriptNoDialog('probe'));
    SysUtils.DeleteFile(Log);
    S := 'old';
    AssertFalse('TextInputQuery', TextInputQuery('Cap', 'Prompt', S));
    AssertEquals('text unchanged', 'old', S);
    AssertFalse('CalcInputQuery', CalcInputQuery('Num', 'Value', '', S));
    AssertEquals('text unchanged (calc)', 'old', S);
    SL.LoadFromFile(Log);
    AssertEquals('one line each', 2, SL.Count);
    AssertEquals('input', 'DIALOG: Cap - Prompt: answered with Cancel',
      Copy(SL[0], 1, Length('DIALOG: Cap - Prompt: answered with Cancel')));
    AssertEquals('number', 'DIALOG: Num - Value: answered with Cancel',
      Copy(SL[1], 1, Length('DIALOG: Num - Value: answered with Cancel')));
  finally
    SL.Free;
    SCRIPT_LOG := OldLog;
    SysUtils.DeleteFile(Log);
  end;
end;

procedure TTestScript.DialogCancelInScript;
var
  Log, OldLog: string;
  SL: TStringList;
begin
  FScript.AddExtFunc('TESTASK', 1, 1, vkText, TestAsk, nil, [ceCompute]);
  // without SCRIPT_LOG the function answers (no window in this test)
  Exec(['var x text', 'x = TESTASK("q")']);
  AssertEquals('answered', 'answer', Text);
  Log := GetTempDir + 'th_dialogcancel_test.log';
  SysUtils.DeleteFile(Log);
  OldLog := SCRIPT_LOG;
  SCRIPT_LOG := Log;
  SL := TStringList.Create;
  try
    // Cancel ends the script silently, like END
    Exec(['var a dword', 'var x text', 'a = 1', 'x = TESTASK("q")', 'a = 2']);
    AssertEquals('script ended', 1, Ordinal);
    // with ERRORHANDLER the handler gets the abort
    Exec(['var a dword', 'var x text', 'errorhandler e', 'a = 1',
      'x = TESTASK("q")', 'a = 2', 'goto n', '@@e', 'a = errornumber', '@@n']);
    AssertEquals('handler', SCRIPT_ERROR_ABORT, Ordinal);
    SL.LoadFromFile(Log);
    AssertEquals('one line per dialog', 2, SL.Count);
    AssertEquals('log', 'DIALOG: TESTASK: answered with Cancel',
      Copy(SL[0], 1, Length('DIALOG: TESTASK: answered with Cancel')));
  finally
    SL.Free;
    SCRIPT_LOG := OldLog;
    SysUtils.DeleteFile(Log);
  end;
end;

procedure TTestScript.Literals64;
begin
  // binary and octal literals and numbers in text over 32 bit
  Exec(['var a qword', 'a = %100000000000000000000000000000000']);
  AssertEquals('binary', Int64(1) shl 32, Ordinal);
  Exec(['var a qword', 'a = 100000000000o']);
  AssertEquals('octal', Int64(1) shl 33, Ordinal);
  Exec(['var a qword', 'a = qword(''5000000000'')']);
  AssertEquals('text', 5000000000, Ordinal);
  Exec(['var a qword', 'a = qword(''0x123456789'')']);
  AssertEquals('hex text', $123456789, Ordinal);
end;

procedure TTestScript.HexWithLength;
begin
  Exec(['var t text', 't = hex(255, 0, 4)']);
  AssertEquals('32 bit', '00FF', Text);
  Exec(['var t text', 't = hex(0x123456789, 0, 2)']);
  AssertEquals('over 32 bit', '123456789', Text);
end;

{ the result of an expression in decimals }
function TTestScript.DecOf(const AExpr: string): string;
begin
  Result := Outcome(['var r text', 'r = dec(' + AExpr + ')', 'r = r + ""']);
end;

procedure TTestScript.Gives(const AName: string; const ALines: array of string; const AExpected: string);
begin
  AssertEquals(AName, AExpected, Outcome(ALines));
end;

procedure TTestScript.LongEnvironmentText;
var
  S: string;
begin
  S := StringOfChar('x', 4000);
  AssertTrue('4000', SubstituteEnvVars(S) = S);
  S := StringOfChar('x', 5000);
  AssertEquals('length', 5000, Length(SubstituteEnvVars(S)));
  AssertTrue('only what was given', SubstituteEnvVars(S) = S);
  S := StringOfChar('x', 5000) + #$E2#$82#$AC;
  AssertTrue('a variable in it', SubstituteEnvVars(S + '%apppath%' + S) = S + ExtractFilePath(ParamStr(0)) + S);
  AssertEquals('', SubstituteEnvVars(''));
end;

procedure TTestScript.NegativeHexWithLength;
begin
  Gives('positive', ['var r text', 'r = hex(sigqword(255), 0, 4)'], '00FF');
  Gives('-1, no length', ['var r text', 'r = hex(sigqword(-1))'], 'FFFFFFFFFFFFFFFF');
  Gives('-1', ['var r text', 'r = hex(sigqword(-1), 0, 4)'], 'FFFFFFFFFFFFFFFF');
  Gives('-5', ['var r text', 'r = hex(sigqword(-5), 0, 2)'], 'FFFFFFFFFFFFFFFB');
  Gives('32 bit', ['var r text', 'r = hex(siglongword(-1), 0, 4)'], 'FFFFFFFFFFFFFFFF');
  Gives('32 bit, its type', ['var r text', 'r = hex(siglongword(-1), 1, 4)'], 'FFFFFFFF');
end;

// the first byte is the lowest one
procedure TTestScript.DataOfOddLengths;
begin
  AssertEquals('4 bytes', '67305985', DecOf('text2data(hex2bin("01020304"))'));
  AssertEquals('big endian', '66051', DecOf('text2databe(hex2bin("010203"))'));
  AssertEquals('3 bytes', '197121', DecOf('text2data(hex2bin("010203"))'));
  AssertEquals('5 bytes', '1', DecOf('text2data(hex2bin("0100000000"))'));
  AssertEquals('6 bytes', '2', DecOf('text2data(hex2bin("020000000000"))'));
  AssertEquals('7 bytes', '71776119061217281', DecOf('text2data(hex2bin("010000000000FF"))'));
end;

procedure TTestScript.OneCharacterIsNoNumber;
var
  F: string;
begin
  for F in TStringArray.Create('isnumber', 'isfloat') do
  begin
    AssertEquals(F + ' digit', '1', DecOf(F + '("7")'));
    AssertEquals(F + ' letter', '0', DecOf(F + '("x")'));
    AssertEquals(F + ' two letters', '0', DecOf(F + '("xy")'));
    AssertEquals(F + ' copied', '0', DecOf(F + '(textcopy("abc", 1, 1))'));
    AssertEquals(F + ' number', '1', DecOf(F + '(7)'));
    Gives(F + ' text', ['var t text r text', 't = "x"', 'r = dec(' + F + '(t))'], '0');
    Gives(F + ' char', ['var t char r text', 't = "x"', 'r = dec(' + F + '(t))'], '0');
    Gives(F + ' char with a digit', ['var t char r text', 't = "5"', 'r = dec(' + F + '(t))'], '1');
  end;
  AssertEquals('converted: still the code', '53', DecOf('longword("5")'));
end;

// 1: HEX2NUM can convert it
procedure TTestScript.HexNumbers;
const
  GOOD: array[0..7] of string = ('A', '0xA', '$A', '0xAB', 'ff', '1111222233334444', '0xFFFFFFFFFFFFFFFF',
    '00001111222233334444');
  BAD: array[0..7] of string = ('', '0x', '$', '0xG', 'x', '-1', '11112222333344445', '0x10000000000000000');
var
  S: string;
begin
  for S in GOOD do
  begin
    AssertEquals(S, '1', DecOf('ishex("' + S + '")'));
    AssertFalse(S + ' converted', StartsStr('ERR', DecOf('hex2num("' + S + '")')));
  end;
  for S in BAD do
    AssertEquals(S, '0', DecOf('ishex("' + S + '")'));
end;

procedure TTestScript.IfGotoBigNumber;

  function Jumps(const AValue: string): string;
  begin
    Result := Outcome(['var q qword r text', 'q = 0xFFFFFFFFFFFFFFFF', 'r = "no"', 'ifgoto q, ' + AValue + ', yes',
      'goto done', '@@yes', 'r = "yes"', '@@done', 'r = r + ""']);
  end;

begin
  AssertEquals('equal', 'yes', Jumps('q'));
  AssertEquals('another one', 'no', Jumps('1'));
  AssertEquals('not -1, as with ==', 'no', Jumps('-1'));
end;

procedure TTestScript.IfGotoFirst;

  function Target(const AParams: string): string;
  begin
    Result := Outcome(['var r text', 'r = "none"', 'ifgoto ' + AParams, 'goto done', '@@a', 'r = "a"', 'goto done', '@@b',
      'r = "b"', '@@done', 'r = r + ""']);
  end;

begin
  AssertEquals('a', Target('1, 1, a, 1, b'));
  AssertEquals('b', Target('1, 2, a, 1, b, 1, a'));
  AssertEquals('texts', 'a', Target('"x", "x", a, "x", b'));
  AssertEquals('none', Target('3, 1, a, 2, b'));
end;

// leaves something behind on the stack
procedure Dirty;
var
  A: array[0..16383] of Byte;
begin
  FillChar(A, SizeOf(A), $5A);
  if A[GetTickCount and 1023] = 0 then
    Abort;
end;

{ a value without a tag: -1. it is what the stack had, so several tries }
procedure TTestScript.NoTagOfData;
var
  i: Integer;
  S: string;
begin
  for i := 1 to 5 do
    for S in TStringArray.Create('text2data', 'text2databe') do
    begin
      Dirty;
      Gives(S, ['var v longword t text r text', 't = "abcd"', 'v = ' + S + '(t, 0, -typeof(v))',
        'r = dec(tag_pos(@v)) + "/" + dec(tag_len(@v))'], '-1/-1');
    end;
end;

procedure TTestScript.Data2TextBigEndian;
begin
  // a siglongword is 4 bytes big endian
  Exec(['var t text', 'var l siglongword', 'l = 1', 't = bin2hex(data2textbe(l))']);
  AssertEquals('siglongword', '00000001', Text);
  Exec(['var t text', 'var w word', 'w = 0x1234', 't = bin2hex(data2textbe(w))']);
  AssertEquals('word', '1234', Text);
  Exec(['var t text', 'var q sigqword', 'q = 0x0102030405060708', 't = bin2hex(data2textbe(q))']);
  AssertEquals('sigqword', '0102030405060708', Text);
end;

procedure TTestScript.FileBigEndian;
var
  F: string;
  fs: TFileStream;
  B: array[0..13] of Byte;
  i: Integer;
  Hex: string;
begin
  // write big endian, read it back big endian
  F := GetTempDir + 'th_be_test.bin';
  SysUtils.DeleteFile(F);
  try
    Exec(['var f file', 'var w word', 'var l longword', 'var q sigqword', 'var t text',
      'var w2 word', 'var l2 longword', 'var q2 sigqword',
      'w = 0x1234', 'l = 0x11223344', 'q = 0x0102030405060708',
      'f = fileopen(''' + F + ''', ''c'')',
      'filewritebe(f, w)', 'filewritebe(f, l)', 'filewritebe(f, q)', 'fileclose f',
      'f = fileopen(''' + F + ''', ''r'')',
      'filereadbe(f, @w2)', 'filereadbe(f, @l2)', 'filereadbe(f, @q2)', 'fileclose f',
      't = hex(w2) + '' '' + hex(l2) + '' '' + hex(q2)']);
    AssertEquals('read back', '1234 11223344 0102030405060708', Text);
    fs := TFileStream.Create(F, fmOpenRead);
    try
      AssertEquals('size', 14, fs.Size);
      fs.ReadBuffer(B, 14);
    finally
      fs.Free;
    end;
    Hex := '';
    for i := 0 to 13 do
      Hex := Hex + IntToHex(B[i], 2);
    AssertEquals('bytes on disk', '1234112233440102030405060708', Hex);
  finally
    SysUtils.DeleteFile(F);
  end;
end;

procedure TTestScript.Shift;
begin
  Exec(['var a dword', 'a = 1 << 10']);
  AssertEquals('shift', 1024, Ordinal);
end;

procedure TTestScript.QWordValues;
begin
  Exec(['var q qword', 'q = 0x100000000 * 2']);
  AssertEquals('over 4 GB', Int64(8589934592), Ordinal);
end;

procedure TTestScript.QWordUnsigned;
const
  // expression, its text
  E: array[0..30, 0..1] of string = (
    ('qword(0xffffffffffffffff)', '18446744073709551615'),
    ('qword(-1)', '18446744073709551615'),
    ('qword(sigbyte(-1))', '18446744073709551615'),
    ('qword("18446744073709551615")', '18446744073709551615'),
    ('qword("0xffffffffffffffff")', '18446744073709551615'),
    ('qword("-1")', '18446744073709551615'),
    ('qword(1.5e19)', '15000000000000000000'),
    ('sigqword(qword(-1))', '-1'),
    ('longword(qword(-1))', '4294967295'),
    ('dword(-1)', '4294967295'),
    // with a QWORD the result is a QWORD, below 0 a signed type
    ('qword(-1) / 2', '9223372036854775807'),
    ('qword(-1) mod 10', '5'),
    ('qword(5) - 7', '-2'),
    ('7 - qword(5)', '2'),
    ('-qword(5)', '-5'),
    ('qword(5) * -3', '-15'),
    ('qword(-1) + 1', '0'),
    ('qword(0x7fffffffffffffff) + 1', '9223372036854775808'),
    ('0x7fffffffffffffff + sigqword(1)', '-9223372036854775808'),
    ('qword(1) << 63', '9223372036854775808'),
    ('qword(-1) >> 1', '9223372036854775807'),
    ('qword(-1) xor 1', '18446744073709551614'),
    ('qword(1) or -2', '18446744073709551615'),
    ('qword(2) ** 63', '9223372036854775808'),
    ('qword(-1) > 0', '1'),
    ('qword(-1) > -1', '1'),
    ('qword(-1) == -1', '0'),
    ('sigqword(-1) < qword(1)', '1'),
    ('sigqword(-1) > 0', '0'),
    ('typeof(qword(1))', '16'),
    ('typeof(sigqword(1))', '5'));

  procedure Check(const Name: string; const Lines: array of string; const Expected: string);
  var
    T: string;
  begin
    try
      Exec(Lines);
      T := Text;
    except
      on X: Exception do
        Fail(Name + ': ' + X.Message);
    end;
    AssertEquals(Name, Expected, T);
  end;

var
  i: Integer;
  F: string;
begin
  F := GetTempDir + 'th_qword_test.bin';
  for i := 0 to High(E) do
    Check(E[i, 0], ['var t text', 't = dec(' + E[i, 0] + ')'], E[i, 1]);
  Check('hex', ['var t text', 't = hex(qword(-1), 0, 4)'], 'FFFFFFFFFFFFFFFF');
  Check('text', ['number_radix = 10 : number_prefix = "" : number_suffix = ""', 'var t text',
    't = text(qword(-1))'], '18446744073709551615');
  Check('variable', ['var t text q qword', 'q = -1 : inc q, -1', 't = dec(q)'], '18446744073709551614');
  Check('inc', ['var t text q qword', 'q = 5 : inc q', 't = dec(q)'], '6');
  Check('member', ['structure two a qword b byte', 'var x two t text', 'x~a = -1 : t = dec(x~a)'],
    '18446744073709551615');
  Check('file', ['var f file a qword b qword t text', 'f = fileopen(''' + F + ''', "c")',
    'filewrite f, qword(-2)', 'fileclose f', 'f = fileopen(''' + F + ''', "r")', 'fileread f, a', 'fileseek f, 0',
    'filereadbe f, b', 'fileclose f', 't = dec(a) + " " + hex(b)'], '18446744073709551614 FEFFFFFFFFFFFFFF');
  SysUtils.DeleteFile(F);
  Exec(['var d double', 'd = 1.0 * qword(-1)']);
  AssertTrue('as a float', Float > 1.8e19);
end;

// value and type at the limits of the types, all pairs of them
procedure TTestScript.IntegerOperators;
const
  V: array[0..25, 0..1] of string = (
    ('byte', '0'), ('byte', '1'), ('byte', '127'), ('byte', '128'), ('byte', '255'),
    ('sigbyte', '-128'), ('sigbyte', '-1'), ('sigbyte', '127'),
    ('word', '256'), ('word', '32768'), ('word', '65535'),
    ('sigword', '-32768'), ('sigword', '-129'), ('sigword', '32767'),
    ('longword', '65536'), ('longword', '2147483648'), ('longword', '4294967295'),
    ('siglongword', '-2147483648'), ('siglongword', '-32769'), ('siglongword', '2147483647'),
    ('sigqword', '4294967296'), ('sigqword', '-2147483649'), ('sigqword', '-1'), ('sigqword', '3037000500'),
    ('sigqword', '9223372036854775807'), ('sigqword', '-9223372036854775808'));
  OPS: array[0..8] of string = ('+', '-', '*', '<', '>', '<=', '>=', '==', '!=');

  // what the operators should give; an overflow drops the upper bits
  function Value(Op: Integer; a, b: Int64): Int64;
  begin
    case Op of
      0: Result := Int64(QWord(a) + QWord(b));
      1: Result := Int64(QWord(a) - QWord(b));
      2: Result := Int64(QWord(a) * QWord(b));
      3: Result := Ord(a < b);
      4: Result := Ord(a > b);
      5: Result := Ord(a <= b);
      6: Result := Ord(a >= b);
      7: Result := Ord(a = b);
    else
      Result := Ord(a <> b);
    end;
  end;

  // the smallest type that has the value
  function Kind(N: Int64): Integer;
  begin
    if (N >= 0) and (N <= 255) then
      Result := BYTE_DATA_TYPE
    else if (N >= -128) and (N < 0) then
      Result := SIGNED_BYTE_DATA_TYPE
    else if (N >= 0) and (N <= 65535) then
      Result := WORD_DATA_TYPE
    else if (N >= -32768) and (N < 0) then
      Result := SIGNED_WORD_DATA_TYPE
    else if (N >= 0) and (N <= 4294967295) then
      Result := LONGWORD_DATA_TYPE
    else if (N >= -2147483648) and (N < 0) then
      Result := SIGNED_LONGWORD_DATA_TYPE
    else
      Result := SIGNED_QWORD_DATA_TYPE;
  end;

var
  Lines, Got, Expected: TStringList;
  i, j, k: Integer;
  n: Int64;
begin
  Lines := TStringList.Create;
  Got := TStringList.Create;
  Expected := TStringList.Create;
  try
    Lines.Add('var t text');
    for i := 0 to High(V) do
      Lines.Add(Format('var v%d %s', [i, V[i, 0]]));
    for i := 0 to High(V) do
      if StrToInt64(V[i, 1]) = Low(Int64) then
        Lines.Add(Format('v%d = sigqword("%s")', [i, V[i, 1]]))
      else
        Lines.Add(Format('v%d = %s', [i, V[i, 1]]));
    for i := 0 to High(V) do
      for j := 0 to High(V) do
      begin
        Lines.Add('t = t');
        for k := 0 to High(OPS) do
        begin
          Lines[Lines.Count - 1] := Lines[Lines.Count - 1] +
            Format(' + dec(v%d %s v%d) + " " + dec(typeof(v%0:d %1:s v%2:d)) + "\n"', [i, OPS[k], j]);
          n := Value(k, StrToInt64(V[i, 1]), StrToInt64(V[j, 1]));
          Expected.Add(Format('%s %s %s: %d %d', [V[i, 1], OPS[k], V[j, 1], n, Kind(n)]));
        end;
      end;
    FScript.LoadFromString(Lines.Text, 'unittest');
    FScript.Run;
    Got.Text := Text;
    AssertEquals(Expected.Count, Got.Count);
    for i := 0 to Expected.Count - 1 do
      AssertEquals(Expected[i], Copy(Expected[i], 1, Pos(': ', Expected[i]) + 1) + Got[i]);
  finally
    Expected.Free;
    Got.Free;
    Lines.Free;
  end;
end;

// anything else than two integers up to 64 bits signed
procedure TTestScript.MixedOperators;
const
  // expression, its text and type
  E: array[0..24, 0..1] of string = (
    ('c + c', 'aa 6'), ('c + 1', '98 2'), ('1 + c', '98 2'), ('c - 1', '96 2'), ('c * 2', '194 2'),
    ('c < 98', '1 2'), ('c == 97', '1 2'), ('c == "a"', '1 2'), ('c != "ab"', '1 2'),
    ('"x" + 1', '121 2'), ('t2 + 5', 'error 7'), ('5 + t2', 'error 7'), ('t2 * 3', 'ababab 6'), ('t2 < "b"', '1 2'),
    ('q + 1', '8 16'), ('1 - q', '-6 13'), ('q * 2', '14 16'), ('q > -1', '1 2'), ('q == 7', '1 2'),
    ('d + 1', '2.5 11'), ('1 - d', '-0.5 11'), ('d * 2', '3 11'), ('d > 1', '1 2'), ('d == 1.5', '1 2'), ('q < d', '0 2'));
var
  i: Integer;
  R, S: string;
begin
  S := '';
  for i := 0 to High(E) do
  begin
    try
      Exec(['var c char t2 text q qword d double r text', 'number_radix = 10 : number_prefix = ""',
        'c = "a" : t2 = "ab" : q = 7 : d = 1.5',
        'r = text(' + E[i, 0] + ') + " " + dec(typeof(' + E[i, 0] + '))']);
      R := Text;
    except
      on X: EPlugin do
        R := 'error ' + IntToStr(X.ErrorNumber);
    end;
    if R <> E[i, 1] then
      S := S + LineEnding + E[i, 0] + ' -> ' + R;
  end;
  AssertEquals('', S);
end;

procedure TTestScript.RemovedTypes;
begin
  AssertTrue('comp', ErrorOf(['var a comp', 'a = 1']) <> 0);
  AssertTrue('comp()', ErrorOf(['var a double', 'a = comp(1)']) <> 0);
  AssertTrue('sigdword', ErrorOf(['var a sigdword', 'a = 1']) <> 0);
  AssertTrue('sigdword()', ErrorOf(['var a byte', 'a = sigdword(1)']) <> 0);
end;

// the third parameter is a negated data type, no number of bytes
procedure TTestScript.DataFromText;
begin
  Exec(['var a longword', 'a = text2data("ABCD", 1, -3)']);
  AssertEquals('second word', $4443, Ordinal);
  Exec(['var t text', 't = dec(text2data(data2text(qword(-1)), 0, -16))']);
  AssertEquals('unsigned', '18446744073709551615', Text);
  Exec(['var t text', 't = dec(text2databe(data2textbe(qword(-2)), 0, -16))']);
  AssertEquals('unsigned, big endian', '18446744073709551614', Text);
  Exec(['var t text', 't = dec(text2data(data2text(qword(-1)), 0, -5))']);
  AssertEquals('signed', '-1', Text);
  AssertEquals(PLUGIN_ERROR_TYPE, ErrorOf(['var a longword', 'a = text2data("ABCD", 1, 2)']));
  AssertEquals(PLUGIN_ERROR_TYPE, ErrorOf(['var a longword', 'a = text2databe("ABCD", 1, 2)']));
end;

procedure TTestScript.Texts;
begin
  Exec(['var t text', 't = "ab" + ''cd''']);
  AssertEquals('concat', 'abcd', Text);
  Exec(['var t text', 't = dec(255)']);
  AssertEquals('dec', '255', Text);
end;

procedure TTestScript.HexToBin;
begin
  Exec(['var t text', 't = hex2bin("41-4 2 43")']);
  AssertEquals('other characters are skipped', 'ABC', Text);
  Exec(['var t text', 't = hex2bin("14 24", 1)']);
  AssertEquals('swapped', 'AB', Text);
  Exec(['var t text', 't = hex2bin("xyz")']);
  AssertEquals('no digits', '', Text);
  AssertTrue('half byte', ErrorOf(['var t text', 't = hex2bin("41 42 4")']) <> 0);
  AssertTrue('half byte swapped', ErrorOf(['var t text', 't = hex2bin("414", 1)']) <> 0);
  AssertTrue('one digit', ErrorOf(['var t text s text', 's = "4"', 't = hex2bin(s)']) <> 0);
end;

procedure TTestScript.UnpackedText;
const
  ZLIB = '78da0bc9ccab54f048ad482d5208196e4c0084eb4d81';
  DEFLATE = '0bc9ccab54f048ad482d5208196e4c00';

  function Unpack(const Packed_, Args: string): string;
  begin
    Exec(['var t text', 't = textunpack(hex2bin("' + Packed_ + '"), ' + Args + ')']);
    Result := Text;
  end;

var
  S: string;
begin
  S := DupeString('Tiny Hexer ', 20);
  AssertEquals('zlib', S, Unpack(ZLIB, '1, 1000'));
  AssertEquals('deflate', S, Unpack(DEFLATE, '2, 1000'));
  AssertEquals('exact limit', S, Unpack(ZLIB, '1, 220'));
  AssertEquals('limit', 'Tiny', Unpack(ZLIB, '1, 4'));
  AssertEquals('limit 0', '', Unpack(ZLIB, '1, 0'));
  AssertEquals('nothing', '', Unpack('', '1, 100'));
  AssertEquals('other data', '', Unpack('41424344', '1, 100'));
  AssertEquals('cut off', 'Tiny Hexer ', Copy(Unpack(Copy(ZLIB, 1, 36), '1, 1000'), 1, 11));
  AssertTrue('unknown kind', ErrorOf(['var t text', 't = textunpack("abc", 9, 10)']) <> 0);
end;

procedure TTestScript.Floats;
begin
  // / is the integral quotient, // the floating point quotient (help)
  Exec(['var e extended', 'e = 1 // 4']);
  AssertEquals('quarter', '0.25', ExprFloatToStr(Float));
  Exec(['var a dword', 'a = 8 / 3']);
  AssertEquals('integral quotient', 2, Ordinal);
  Exec(['var a dword', 'a = 8 MOD 3']);
  AssertEquals('mod', 2, Ordinal);
end;

procedure TTestScript.IfElse;
begin
  Exec(['var a dword', 'IF 2 > 1', 'a = 10', 'ELSE', 'a = 20', 'ENDIF']);
  AssertEquals('then', 10, Ordinal);
  Exec(['var a dword', 'IF 2 < 1', 'a = 10', 'ELSE', 'a = 20', 'ENDIF']);
  AssertEquals('else', 20, Ordinal);
end;

procedure TTestScript.WhileLoop;
begin
  Exec(['var s dword i dword', 's = 0', 'i = 1',
    'WHILE i <= 100', 's = s + i', 'i = i + 1', 'ENDWHILE', 's = s']);
  AssertEquals('sum 1..100', 5050, Ordinal);
end;

// a comparison is only calculated by the compiler if both sides are literals
procedure TTestScript.CompareLiteralFirst;

  procedure Check(const Expr: string; Expected: Integer);
  begin
    Exec(['var n dword r dword s text', 'n = 9', 's = ''b''', 'r = ' + Expr]);
    AssertEquals(Expr, Expected, Ordinal);
  end;

begin
  Check('3 < n', 1);
  Check('10 < n', 0);
  Check('10 <= n', 0);
  Check('9 == n', 1);
  Check('9 != n', 0);
  Check('10 > n', 1);
  Check('10 >= n', 1);
  Check('9.5 < n', 0);
  Check('9.0 == n', 1);
  Check('''a'' < s', 1);
  Check('''c'' < s', 0);
  // two literals
  Check('10 < 9', 0);
  Check('9 == 9.0', 1);
  Check('''a'' < ''b''', 1);
end;

procedure TTestScript.CompareWithFunction;

  procedure Check(const Expr: string; Expected: Integer);
  begin
    Exec(['var n dword r dword', 'n = 9', 'r = ' + Expr]);
    AssertEquals(Expr, Expected, Ordinal);
  end;

begin
  Check('n <= dword(3)', 0);
  Check('n > dword(3)', 1);
  Check('n == dword(9)', 1);
  Check('3 == dword(3)', 1);
  Check('dword(3) == 3', 1);
  Check('(n > dword(3)) + (n < dword(3))', 1);
end;

// no turn leaves a value on the stack
procedure TTestScript.LoopsWithFunction;
begin
  Exec(['var n dword', 'n = 1', 'WHILE n <= dword(3)', 'n = n + 1', 'ENDWHILE', 'n = n']);
  AssertEquals('while', 4, Ordinal);
  Exec(['var n dword', 'n = 1', 'REPEAT', 'n = n + 1', 'UNTIL n > dword(3)', 'n = n']);
  AssertEquals('until', 4, Ordinal);
  Exec(['var n dword', 'n = 0', 'WHILE n < dword(5000)', 'n = n + 1', 'ENDWHILE', 'n = n']);
  AssertEquals('many turns', 5000, Ordinal);
end;

// an error that does not come from the script engine kept the number before
procedure TTestScript.CopyTagsParameters;
const
  BAD: array[0..2] of string = ('copytags', 'copytags a', 'copytags a, b, b');
var
  S, M: string;
begin
  for S in BAD do
  begin
    M := '';
    try
      Exec(['var a text b text', S]);
    except
      on E: Exception do
        M := E.Message;
    end;
    AssertTrue(S + ': ' + M, Pos('COPYTAGS', M) > 0);
  end;
end;

procedure TTestScript.LargeCounts;

  procedure Check(const Expr, Expected: string);
  begin
    Exec(['var s text t text', 's = ''hallo welt''', 't = ' + Expr]);
    AssertEquals(Expr, Expected, Text);
  end;

begin
  // more than an integer holds is behind the end, not a small number
  Check('textcopy(s, 2, longword(4294967295))', 'allo welt');
  Check('textcopy(s, 2, qword(''18446744073709551615''))', 'allo welt');
  Check('textcopy(s, sigqword(''4294967298''), 3)', '');
  Check('textcopy(s, sigqword(''9223372036854775806''), 3)', '');
  Check('textcut(@s, 2, longword(4294967295))', 'allo welt');
  Check('params(-1)', '');
  Check('''ab'' * 3', 'ababab');
  Check('''ab'' * 0', '');
  Check(''''' * longword(4294967295)', '');
  try
    Exec(['var t text', 't = ''ab'' * longword(4294967295)']);
    Fail('4 GB of text');
  except
    on E: Exception do
      AssertTrue(E.Message, Pos('too long', E.Message) > 0);
  end;
  Check('dec(random(longword(3000000000)) < longword(3000000000))', '1');
  // the type of the number and a minimum length together
  Check('hex(sigbyte(-1), 1, 5)', '000FF');
  Check('hex(sigword(-2), 1, 2)', 'FFFE');
  Check('hex(byte(7), 1, 5)', '00007');
end;

procedure TTestScript.ReadPastEnd;
var
  FN: string;
  F: TFileStream;

  procedure Check(const Count, Expected: string);
  var
    M: string;
  begin
    M := '';
    try
      Exec(['var f file n dword t text', 't = ''ABCDEFGHIJKLMNOPQRST''', 'f = fileopen(''' + FN + ''')',
        'n = fileread(f, @t, ' + Count + ')', 'fileclose f', 't = dec(n) + '':'' + t']);
      M := Text;
    except
      on E: Exception do
        M := 'error';
    end;
    AssertEquals(Count, Expected, M);
  end;

begin
  FN := GetTempDir + 'th_readpastend_test.bin';
  F := TFileStream.Create(FN, fmCreate);
  try
    F.WriteBuffer('0123456789', 10);
  finally
    F.Free;
  end;
  try
    // the text is as long as what was read, without old contents behind it
    Check('3', '3:012');
    Check('100', '10:0123456789');
    Check('longword(4294967295)', '10:0123456789');
    Check('-5', 'error');
  finally
    SysUtils.DeleteFile(FN);
  end;
end;

procedure TTestScript.ErrorNumbers;
begin
  Exec(['var n longword m longword t text r varref', 'errorhandler e1', 'n = deref(r)', 'end',
    '@@e1', 'm = errornumber', 'errorhandler e2', 'n = hex2num("xyz")', 'end',
    '@@e2', 'n = m * 100 + errornumber']);
  AssertEquals('type mismatch, then unknown', PLUGIN_ERROR_TYPE * 100 + PLUGIN_ERROR_UNKNOWN, Ordinal);
end;

// a VARREF is compatible with itself only
procedure TTestScript.VarRefs;
const
  VARS = 'var r varref q varref n qword t text c char d double f file : n = 5 : t = "abc" : r = @n';
  BAD: array[0..15] of string = ('n = r', 't = r', 'c = r', 'd = r', 'f = r', 'r = n', 'r = t', 'r = f',
    'n = r + 1', 't = "a" + r', 'n = (r == q)', 'push n : pop r', 'push r : pop n', 'n = deref(n)', 'n = deref(f)',
    'n = fileread(f, @f)');
var
  i: Integer;
begin
  for i := 0 to High(BAD) do
    AssertEquals(BAD[i], PLUGIN_ERROR_TYPE, ErrorOf([VARS, BAD[i]]));
  Exec([VARS, 'push r : pop q : n = 7 : n = deref(q)']);
  AssertEquals('the variable, not its value', 7, Ordinal);
  Exec([VARS, 'n = call("s", @n)', 'end', '@@s', 'pop r', 'n = 6', 'return deref(r)']);
  AssertEquals('into a function', 6, Ordinal);
  Exec(['option globalvars, 1', VARS, 'call s', 'n = deref(r)', 'end', '@@s', 'var y qword : y = 99 : r = @y', 'return']);
  AssertEquals('variable of a subroutine', 99, Ordinal);
end;

// nothing assigned yet: an error of the script, not an access violation
procedure TTestScript.VarRefEmpty;
const
  BAD: array[0..11] of string = ('n = deref(z)', 'n = tag_pos(z)', 'n = tag_len(z)', 't = textcut(z, 1)', 't = textcut(z, 1, 1)',
    'n = fileread(f, z)', 'n = fileread(f, z, 1)', 'n = filereadbe(f, z)',
    'n = regread("HKCU\\Environment", "TEMP", z)', 'n = shell("cmd /c exit", "", 0, "", z)', 'r = z : n = deref(r)',
    'r = @z : n = deref(deref(r))');
var
  i: Integer;
begin
  for i := 0 to High(BAD) do
  begin
    AssertEquals(BAD[i], PLUGIN_ERROR_TYPE, ErrorOf(['var r varref z varref n qword t text f file', BAD[i]]));
    AssertEquals('tags, ' + BAD[i], PLUGIN_ERROR_TYPE,
      ErrorOf(['option readtags, 1', 'var r varref z varref n qword t text f file', BAD[i]]));
  end;
end;

procedure TTestScript.UserError;
begin
  AssertEquals('ERROR command', SCRIPT_ERROR_USER, ErrorOf(['ERROR "boom"']));
end;

procedure TTestScript.UnknownCommand;
begin
  AssertEquals('unknown command', SCRIPT_ERR_C_CMD, ErrorOf(['frobnicate 1']));
end;

// the text of a script ends at the first #0: the tail with its unknown
// command and open heredoc is ignored
procedure TTestScript.NulEndsScript;
begin
  FScript.LoadFromString('option title, "t"' + NL + 'option undo, 0' + NL + #0 +
    'frobnicate <<' + NL + 'x', 'unittest');
  AssertEquals('title', 't', FScript.Title);
  AssertFalse('undo', FScript.CanBeUndone);
end;

var
  OptionFiles: Integer = 0;

// a new name each time: the options of the last file are kept for a second
function OptionsOf(const Script: string; out Err: string): TScriptOptions;
var
  Name: string;
begin
  Inc(OptionFiles);
  Name := TempScriptName('th_menu_' + IntToStr(OptionFiles) + '.ths');
  with TStringList.Create do
  try
    Add(Script);
    SaveToFile(Name);
  finally
    Free;
  end;
  Result := ScriptGetOptions(Name, Err);
  DeleteFile(Name);
end;

procedure TTestScript.MenuOptions;
const
  BAD: array[0..9] of string = ('settings, ""', 'settings, "a\b"', 'menu, "file"', 'menu, ""', 'menu, "tools,"', 'shortcut, ""',
    'shortcut, "A"', 'shortcut, "Shift+BkSp"', 'shortcut, "Ctrl+Nothing"', 'shortcut, "Ctrl+"');
var
  O: TScriptOptions;
  Err, S: string;
begin
  O := OptionsOf('option menu, "Context, tools"' + NL + 'option shortcut "Shift+F24"', Err);
  AssertEquals('', Err);
  AssertTrue('menus ' + IntToStr(Byte(O.Menus)) + ' key ' + IntToStr(O.ShortCut), O.Menus = [smTools, smContext]);
  AssertEquals(scShift or $87, O.ShortCut);
  O := OptionsOf('option shortcut, "Ctrl+Alt+K"', Err);
  AssertTrue('no menu', O.Menus = []);
  AssertEquals(scCtrl or scAlt or Ord('K'), O.ShortCut);
  for S in BAD do
  begin
    O := OptionsOf('option ' + S, Err);
    AssertTrue('taken: ' + S, Err <> '');
    AssertTrue('left: ' + S, (O.Menus = []) and (O.ShortCut = 0));
  end;
end;

procedure TTestScript.EventOptions;
const
  BAD: array[0..4] of string = ('""', '"window"', '"close"', '"open,"', '"open; theme"');
var
  O: TScriptOptions;
  Err, S: string;
begin
  O := OptionsOf('option event, "Theme, open"', Err);
  AssertEquals('', Err);
  AssertTrue(O.Events = [seOpen, seTheme]);
  O := OptionsOf('option event, "activate"', Err);
  AssertTrue('activate', O.Events = [seActivate]);
  O := OptionsOf('option event, "switch"', Err);
  AssertTrue('switch', O.Events = [seSwitch]);
  O := OptionsOf('option title, "x"', Err);
  AssertTrue('none', O.Events = []);
  // a window is told, whatever comes first
  O := OptionsOf('option window, "My window"'#13#10'option event, "open"', Err);
  AssertEquals('', Err);
  AssertEquals('My window', O.Window);
  AssertTrue(O.Events = [seOpen, seWindow]);
  O := OptionsOf('option event, "open"'#13#10'option window, "My window"', Err);
  AssertTrue(O.Events = [seOpen, seWindow]);
  O := OptionsOf('option window, ""', Err);
  AssertTrue('without a title', Err <> '');
  for S in BAD do
  begin
    O := OptionsOf('option event, ' + S, Err);
    AssertTrue('taken: ' + S, Err <> '');
    AssertTrue('left: ' + S, O.Events = []);
  end;
end;

// what a script keeps in HKEY_SETTINGS is its own, HKEY_SHARED_SETTINGS is for all
procedure TTestScript.SettingsOfEachScript;
var
  Scope: TConfigScope;

  // the value the script finds; then it writes its own
  function Run(const Name, Shared, Value: string): string;
  var
    F, Key: string;
    S: TScript;
  begin
    F := TempScriptName(Name);
    Key := '"HKEY_SETTINGS"';
    if Shared <> '' then
      Key := '''HKEY_SHARED_SETTINGS\' + Shared + '''';
    with TStringList.Create do
    try
      Add('var a text');
      Add('if not regread(' + Key + ', "v", @a)');
      Add('a = "none"');
      Add('endif');
      Add('regwrite ' + Key + ', "v", "' + Value + '"');
      Add('a = a');
      SaveToFile(F);
    finally
      Free;
    end;
    S := TScript.Create;
    try
      S.LoadFromFile(F);
      S.Run;
      Result := S.TextVarValue(S.LastAssignment);
    finally
      S.Free;
      DeleteFile(F);
    end;
  end;

begin
  UseSettings(TempScriptName('th_area.json'), Scope);
  try
    AssertEquals('none', Run('th_area1.ths', '', 'one'));
    AssertEquals('another script', 'none', Run('th_area2.ths', '', 'two'));
    AssertEquals('kept', 'one', Run('th_area1.ths', '', 'one'));
    AssertEquals('kept', 'two', Run('th_area2.ths', '', 'two'));
    AssertEquals('shared', 'none', Run('th_area1.ths', 'Both', 'three'));
    AssertEquals('shared', 'three', Run('th_area2.ths', 'both', 'four'));
    AssertEquals('another name', 'none', Run('th_area2.ths', 'Both2', 'x'));
    AssertEquals('the name of a script', 'none', Run('th_area2.ths', 'th_area1', 'x'));
    AssertTrue('the option is gone', ErrorOf(['option settings, "Both"', 'var a text']) <> 0);
    AssertEquals('its own again', 'one', Run('th_area1.ths', '', 'one'));
    AssertEquals('texts of ai tools', 'none', Run('mcp~th1.ths', '', 'five'));
    AssertEquals('texts of ai tools share', 'five', Run('mcp~th2.ths', '', 'six'));
  finally
    EndSettings(Scope);
    DeleteFile(TempScriptName('th_area.json'));
  end;
end;

function TTestScript.IsTestFunction(const S: string): Boolean;
begin
  Result := SameText(S, 'text') or SameText(S, 'len');
end;

// where the arguments of a command end
procedure TTestScript.ArgumentEnds;

  procedure Check(const Line, Expected: string);
  var
    L: TStringList;
    S, Found: string;
  begin
    L := TStringList.Create;
    try
      SplitCmdLine(Line, L, 1, IsTestFunction);
      Found := '';
      for S in L do
        Found := Found + '[' + S + ']';
      AssertEquals(Line, Expected, Found);
    finally
      L.Free;
    end;
  end;

  procedure CheckComma(const Line: string);
  var
    L: TStringList;
    M: string;
  begin
    M := '';
    L := TStringList.Create;
    try
      try
        SplitCmdLine(Line, L, 1, IsTestFunction);
      except
        on E: Exception do
          M := E.Message;
      end;
    finally
      L.Free;
    end;
    AssertTrue(Line + ': ' + M, Pos('comma is missing', M) > 0);
  end;

const
  BINARY: array[0..18] of string = ('+', '-', '*', '**', '/', '//', 'mod', 'and', 'or', 'xor', '<<', '>>',
    '==', '!=', '<=', '>=', '<', '>', 'MOD');
var
  Op: string;
begin
  // no operator: a blank separates
  Check('cmd a b', '[cmd][a][b]');
  Check('cmd a  "x y"', '[cmd][a]["x y"]');
  Check('cmd "x" "y", z', '[cmd]["x"]["y"][z]');
  Check('cmd a, b', '[cmd][a][b]');
  Check('cmd a , b', '[cmd][a][b]');
  Check('cmd a not b', '[cmd][a][not b]');
  Check('cmd a @b #c', '[cmd][a][@b][#c]');
  Check('cmd nand b', '[cmd][nand][b]');
  Check('cmd a order', '[cmd][a][order]');
  Check('cmd #mod b', '[cmd][#mod][b]');
  // an operator: one argument
  for Op in BINARY do
  begin
    Check('cmd a ' + Op + ' b, c', '[cmd][a ' + Op + ' b][c]');
    Check('cmd "a" ' + Op + ' (b) c', '[cmd]["a" ' + Op + ' (b)][c]');
  end;
  Check('cmd a+ b', '[cmd][a+ b]');
  Check('cmd a +b', '[cmd][a +b]');
  Check('cmd a -1', '[cmd][a -1]');
  Check('cmd a, -1', '[cmd][a][-1]');
  Check('cmd "it, ""is""" + b, c', '[cmd]["it, ""is""" + b][c]');
  Check('cmd (a + b) c', '[cmd][(a + b)][c]');
  // the command itself ends at the blank
  Check('cmd (a) b', '[cmd][(a)][b]');
  Check('cmd -1', '[cmd][-1]');
  // functions
  Check('cmd text (a) b', '[cmd][text (a)][b]');
  Check('cmd a + len (b)', '[cmd][a + len (b)]');
  Check('cmd #sub (b) c', '[cmd][#sub (b)][c]');
  Check('cmd "x" (b)', '[cmd]["x"][(b)]');
  Check('cmd a, (b)', '[cmd][a][(b)]');
  // empty arguments
  Check('cmd a,,b', '[cmd][a][][b]');
  Check('cmd a,', '[cmd][a][]');
  Check(', a', '[][a]');
  Check('!x , 1', '[!x][][1]');
  Check('! x , 1', '[!][x][][1]');
  Check('', '');
  // without a closing quote the text goes to the end of the line
  Check('cmd "abc, 1', '[cmd]["abc, 1"]');
  Check('cmd ''abc', '[cmd][''abc'']');
  Check('cmd "it"" is" b', '[cmd]["it" is"][b]');
  CheckComma('cmd a (b)');
  CheckComma('cmd c, a (b + 1)');
end;

// the same in a script
procedure TTestScript.ArgumentsWithOperators;
begin
  Exec(['var n qword a qword', 'a = 5', 'n = 1', 'inc n a + 2', 'n = n']);
  AssertEquals('inc n a + 2', 8, Ordinal);
  Exec(['var n qword', 'n = 7', 'inc n, -3', 'n = n']);
  AssertEquals('inc n, -3', 4, Ordinal);
  AssertEquals('a comma is missing', 289, ErrorOf(['var n qword a qword', 'inc n (a + 1)']));
end;

procedure TTestScript.SettingsAreaNames;
begin
  AssertEquals('Jump', ScriptSettingsArea(ScriptsFolder + 'Jump.ths'));
  AssertEquals('export|ex', ScriptSettingsArea(ScriptsFolder + 'export\ex.ths'));
  AssertEquals('the way there does not matter', 'Jump',
    ScriptSettingsArea(ScriptsFolder + 'export\..\Jump.ths'));
  AssertEquals('X:|scripts|Jump', ScriptSettingsArea('X:\scripts\Jump.ths'));
end;

procedure TTestScript.ToolOptions;
const
  T = 'option tool, "Count_2"' + NL;
  BAD: array[0..15] of string = ('tool, ""', 'tool, "2a"', 'tool, "a-b"', 'tool, "a b"',
    'tool, "aaaaaaaaaabbbbbbbbbbccccccccccddd"', 'toolparam, ""', 'toolparam, "a"', 'toolparam, "a, text"',
    'toolparam, "a, text:"', 'toolparam, "a, float: x"', 'toolparam, "a, text, maybe: x"',
    'toolparam, "a, text, optional, x: x"', 'toolparam, "1a, text: x"', 'toolparam, ": x"',
    'toolparam, "editor, number: x"', 'toolparam, "text: x"');
var
  Err, S: string;
  O: TToolSpec;

  function Spec(const Script: string): TToolSpec;
  begin
    Result := OptionsOf(Script, Err).Tool;
  end;

begin
  O := Spec(T + 'option tooltext "Counts, and: more"' + NL + 'option toolparam "Which, text: a, b: c"' + NL +
    'option toolparam "n, NUMBER, Optional: how many"' + NL + 'option toolparam, "all, yesno: every one"');
  AssertEquals('', Err);
  AssertEquals('count_2', O.Name);
  AssertEquals('Counts, and: more', O.Text);
  AssertEquals(3, Length(O.Params));
  AssertEquals('which', O.Params[0].Name);
  AssertEquals('a, b: c', O.Params[0].Text);
  AssertTrue((O.Params[0].Kind = tpText) and not O.Params[0].Optional);
  AssertTrue((O.Params[1].Kind = tpNumber) and O.Params[1].Optional);
  AssertTrue((O.Params[2].Kind = tpYesNo) and not O.Params[2].Optional);
  for S in BAD do
  begin
    O := Spec('option ' + S);
    AssertTrue('taken: ' + S, Err <> '');
    AssertTrue('left: ' + S, (O.Name = '') and (O.Params = nil));
  end;
  O := Spec(T + 'option toolparam, "a, text: x"' + NL + 'option toolparam, "A, number: y"');
  AssertTrue('twice', Err <> '');
  O := Spec('var x word');
  AssertEquals('none', '', O.Name);
end;

// a file with a text head and binary data after a #0: only the head counts
procedure TTestScript.NulInFileGetOptions;
var
  Name, Err: string;
  M: TMemoryStream;
  Opts: TScriptOptions;
begin
  Name := TempScriptName('th_nul_in_file.ths');
  M := TMemoryStream.Create;
  try
    PutText(M, 'option title, "t"' + NL + 'option undo, 0' + NL);
    M.WriteByte(0);
    PutGarbage(M, 2 * 1024 * 1024);
    M.SaveToFile(Name);
  finally
    M.Free;
  end;
  try
    Opts := ScriptGetOptions(Name, Err);
    AssertEquals('no error', '', Err);
    AssertEquals('title', 't', Opts.Title);
    AssertFalse('undo', Opts.Undo);
  finally
    DeleteFile(Name);
  end;
end;

// the file is read in blocks of 64 KB: a #0 as the last byte of the first
// block and as the first byte of the second one
procedure TTestScript.NulAtBlockBorder;
const
  BLOCK = 65536;

  procedure Check(const Name: string; NulAt: Integer);
  var
    Err: string;
    M: TMemoryStream;
    Opts: TScriptOptions;
  begin
    M := TMemoryStream.Create;
    try
      PutText(M, 'option title, "b' + IntToStr(NulAt) + '"' + NL + 'option undo, 0' + NL);
      while M.Size < NulAt - 1 do
        PutText(M, NL);
      while M.Size < NulAt do
        PutText(M, ' ');
      M.WriteByte(0);
      PutText(M, 'frobnicate <<' + NL);
      PutGarbage(M, BLOCK);
      M.SaveToFile(Name);
    finally
      M.Free;
    end;
    try
      Opts := ScriptGetOptions(Name, Err);
      AssertEquals('no error ' + IntToStr(NulAt), '', Err);
      AssertEquals('title', 'b' + IntToStr(NulAt), Opts.Title);
      AssertFalse('undo', Opts.Undo);
    finally
      DeleteFile(Name);
    end;
  end;

begin
  Check(TempScriptName('th_nul_block_end.ths'), BLOCK - 1);
  Check(TempScriptName('th_nul_block_start.ths'), BLOCK);
end;

// a binary file ('MZ'#$90#0...) fails at once at its first line
procedure TTestScript.BinaryFailsAtLine1;
var
  Name, Err: string;
  M: TMemoryStream;
  Opts: TScriptOptions;
begin
  Name := TempScriptName('th_binary_script.ths');
  M := TMemoryStream.Create;
  try
    PutText(M, 'MZ');
    M.WriteByte($90);
    M.WriteByte(0);
    PutGarbage(M, 2 * 1024 * 1024);
    M.SaveToFile(Name);
  finally
    M.Free;
  end;
  try
    Opts := ScriptGetOptions(Name, Err);
    AssertTrue('error', Err <> '');
    AssertEquals('target', SCRIPT_TYPE_UNKNOWN, Opts.Target);
    AssertTrue('line 1: ' + Err, Pos('line 1,', LowerCase(Err)) > 0);
  finally
    DeleteFile(Name);
  end;
end;

// a here document without its closing line fails at once with the line of
// its start, without collecting the rest of the file first
procedure TTestScript.UnclosedHeredocFast;
var
  SL: TStringList;
  i, Err: Integer;
  Msg: string;
begin
  SL := TStringList.Create;
  try
    SL.Add('var a dword');
    SL.Add('a = 1');
    SL.Add('a = 2');
    SL.Add('msgbox <<');
    for i := 1 to 200000 do
      SL.Add(StringOfChar('A', 100));
    Err := 0;
    Msg := '';
    try
      FScript.LoadFromString(SL.Text, 'unittest');
    except
      on E: EPlugin do
      begin
        Err := E.ErrorNumber;
        Msg := E.Message;
      end;
    end;
    AssertEquals('heredoc error', SCRIPT_ERR_C_HEREDOC, Err);
    AssertTrue('line 4: ' + Msg, Pos('line 4,', LowerCase(Msg)) > 0);
  finally
    SL.Free;
  end;
end;

// a closed here document gives the same text as before; '>> ' with a
// trailing space does not close it
procedure TTestScript.HeredocStillWorks;
begin
  Exec(['var t text', 't = <<', 'a"b!c'#9'd', '>> ', '>>']);
  AssertEquals('heredoc text', 'a"b!c'#9'd'#13#10'>> ', Text);
  Exec(['var t text', 't = <<', '>>', 't = t + "x"']);
  AssertEquals('empty', 'x', Text);
  // a backslash works as in a literal, one at the end of a line is dropped
  Exec(['var t text', 't = <<', 'a\', 'b\\', '\t\"!', '>>']);
  AssertEquals('backslash', 'a'#13#10'b\'#13#10#9'"!', Text);
end;

// an include is cut at its first #0 as well
procedure TTestScript.IncludeCutAtNul;
var
  Dir, OldPath: string;
  M: TMemoryStream;
begin
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'th_include_nul_test' + PathDelim;
  ForceDirectories(Dir);
  OldPath := SCRIPT_INCLUDE_PATH;
  SCRIPT_INCLUDE_PATH := Dir;
  try
    M := TMemoryStream.Create;
    try
      PutText(M, 'option title, "inc"');
      M.WriteByte(0);
      PutText(M, 'garbage <<');
      M.SaveToFile(Dir + 'incnul.ths');
    finally
      M.Free;
    end;
    FScript.LoadFromString(Join(['require ''incnul.ths''']), 'unittest');
    AssertEquals('title from the include', 'inc', FScript.Title);
  finally
    SCRIPT_INCLUDE_PATH := OldPath;
    DeleteFile(Dir + 'incnul.ths');
    RemoveDir(Dir);
  end;
end;

procedure TTestScript.RegWriteKinds;
const
  Cases: array[0..7] of record Kind, Value, Want: string; end = (
    (Kind: 'byte'; Value: '200'; Want: '200'),
    (Kind: 'longword'; Value: '4294967295'; Want: '4294967295'),
    (Kind: 'sigbyte'; Value: '-1'; Want: '-1'),
    (Kind: 'siglongword'; Value: '-70000'; Want: '-70000'),
    (Kind: 'sigqword'; Value: '4294967312'; Want: '4294967312'),
    (Kind: 'qword'; Value: 'qword(-1)'; Want: '18446744073709551615'),
    (Kind: 'double'; Value: '-2.5'; Want: '-2.5'),
    (Kind: 'text'; Value: '''a b'''; Want: 'a b'));
var
  Scope: TConfigScope;
  i: Integer;
  OldSep: Char;
begin
  // as with german settings: the text must not depend on them
  OldSep := DefaultFormatSettings.DecimalSeparator;
  DefaultFormatSettings.DecimalSeparator := ',';
  UseSettings(TempScriptName('th_regwrite.json'), Scope);
  try
    for i := 0 to High(Cases) do
    begin
      Exec(['var a ' + Cases[i].Kind + ' b ' + Cases[i].Kind + ' c text',
        'number_radix = 16', 'a = ' + Cases[i].Value,
        'regwrite ''HKEY_SETTINGS\unittest'', ''v'', a',
        'number_radix = 10', 'number_prefix = ''''', 'number_suffix = ''''',
        'if not regread(''HKEY_SETTINGS\unittest'', ''v'', @b)', 'error ''missing''', 'endif',
        'c = '''' + text(b)']);
      AssertEquals(Cases[i].Kind, Cases[i].Want, Text);
    end;
  finally
    DefaultFormatSettings.DecimalSeparator := OldSep;
    EndSettings(Scope);
    DeleteFile(TempScriptName('th_regwrite.json'));
  end;
end;

initialization
  RegisterTest(TTestScript);
end.
