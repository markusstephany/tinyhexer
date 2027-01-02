(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the expressions of the scripts (uExpression) and their values }
unit tcExpression;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, THFloat80, uExpression, uScript;

type
  TTestExpression = class(TTestCase)
  private
    procedure CheckParse(const AText, ASteps: string);
    procedure CheckParseError(const AText: string; const APart: string = 'position');
    procedure CheckScript(const AText, AResult: string);
    procedure CheckValue(const AExpression, AResult: string);
    procedure CheckScriptError(const AExpression, APrefix, APart: string);
  published
    procedure ParseValues;
    procedure ParseNames;
    procedure ParseOperators;
    procedure OperatorsInLines;
    procedure Floats;
    procedure Values;
    procedure ConstantNames;
    procedure MissingOperand;
  end;

implementation

{ steps as text: operators in <>, calls as name/count, other steps as they are written }
function StepsToText(const ASteps: TExprSteps): string;
const
  OPERATORS: array[xaPlus..xaGreaterEqual] of string = ('pos', 'neg', 'not', '**', '*', '/',
    '//', 'mod', '<<', '>>', 'and', '+', '-', 'or', 'xor', '==', '!=', '<', '<=', '>', '>=');
var
  LStep: TExprStep;
  S: string;
begin
  Result := '';
  for LStep in ASteps do
  begin
    case LStep.Action of
      xaText: S := '''' + LStep.Text + '''';
      xaInt: S := IntToStr(LStep.Int);
      xaFloat: S := 'float:' + ExprFloatToStr(LStep.Float);
      xaName, xaSize: S := LStep.Text;
      xaMember: S := 'member:' + LStep.Text;
      xaRef: S := '@' + LStep.Text;
      xaCall: S := LStep.Text + '/' + IntToStr(LStep.ParamCount);
    else
      S := '<' + OPERATORS[LStep.Action] + '>';
    end;
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + S;
  end;
end;

procedure TTestExpression.CheckParse(const AText, ASteps: string);
var
  S: string;
begin
  try
    S := StepsToText(ParseExpression(AText));
  except
    on E: EExpression do
      S := E.Message;
  end;
  AssertEquals(AText, ASteps, S);
end;

{ APart: part of the message }
procedure TTestExpression.CheckParseError(const AText, APart: string);
var
  S: string;
begin
  try
    S := 'accepted: ' + StepsToText(ParseExpression(AText));
  except
    on E: EExpression do
      S := 'error: ' + E.Message;
  end;
  AssertTrue(AText + ' -> ' + S, (Pos('error: ', S) = 1) and (Pos(APart, S) > 0));
end;

procedure TTestExpression.ParseValues;
begin
  CheckParse('', '');
  CheckParse(' '#9' ', '');
  CheckParse('224', '224');
  CheckParse('0755', '755');
  CheckParse('9223372036854775807', '9223372036854775807');
  CheckParse('0xFF', '255');
  CheckParse('0Xfe', '254');
  CheckParse('0xFFFFFFFFFFFFFFFF', '-1');
  CheckParse('%101', '5');
  CheckParse('%', '0');
  CheckParse('1 + % ', '1 0 <+>');
  CheckParse('17o', '15');
  CheckParse('17O', '15');
  CheckParse('1777777777777777777777o', '-1');
  CheckParse('1.5', 'float:1.5');
  CheckParse('1.', 'float:1');
  CheckParse('1.5e3', 'float:1500');
  CheckParse('1.5E3', 'float:1500');
  CheckParse('1e5', 'float:100000');
  CheckParse('1e+5', 'float:100000');
  CheckParse('1e-3', 'float:0.001');
  CheckParse('1.e2', 'float:100');
  CheckParse('5-3', '5 3 <->');
  CheckParse('5e-3-1', 'float:0.005 1 <->');
  CheckParseError('0x', '"0x"');
  CheckParseError('0xG', '"0x"');
  CheckParseError('0x12345678901234567', '"0x12345678901234567"');
  CheckParseError('%2', '"%2"');
  CheckParseError('%102', '"%102"');
  CheckParseError('% + 1');
  CheckParseError('18o', '"18o"');
  CheckParseError('9o', '"9o"');
  CheckParseError('2777777777777777777777o');
  CheckParseError('1e', '"1e"');
  CheckParseError('1e+', '"1e+"');
  CheckParseError('1e5000', '"1e5000"');
  CheckParseError('1.2.3', 'position 4');
  CheckParseError('.5', '"."');
  CheckParseError('1.5o', '"o"');
  CheckParseError('1x', '"x"');
  CheckParseError('9223372036854775808', '"9223372036854775808"');

  CheckParse('''a\tb''', '''a\tb''');
  CheckParse('''''', '''''');
  CheckParse('"a\tb\\c\q"', '''a'#9'b\cq''');
  CheckParse('"\r\n"', ''''#13#10'''');
  CheckParse('"\0x41B"', '''AB''');
  CheckParse('"\0X4a"', '''J''');
  CheckParse('"a\0xZZb"', '''a'#0'b''');
  CheckParse('"\0x4"', '''0x4''');
  CheckParse('"\0x"', '''0x''');
  CheckParse('"\0a"', '''0a''');
  CheckParse('"\"', '''''');
  CheckParse('"it''s"', '''it''s''');
  CheckParse('"äé"', '''äé''');
  CheckParseError('''it''''s''');
  CheckParseError('"a\"b"');
  CheckParseError('"abc', 'position 1');
  CheckParseError('1 + ''abc', 'position 5');
end;

procedure TTestExpression.ParseNames;
begin
  CheckParse('var1', 'var1');
  CheckParse('_Var_1', '_Var_1');
  CheckParse('#lab', '#lab');
  CheckParse('a~b', 'member:a~b');
  CheckParse('a~b~c', 'member:a~b~c');
  CheckParse('@var1', '@var1');
  CheckParse('!var1', '!var1');
  CheckParse('!a~b', '!a~b');
  CheckParse('!WORD', '!WORD');
  CheckParse('f(1,2)', '1 2 f/2');
  CheckParse('#lab(1)', '1 #lab/1');
  CheckParseError('a~~b');
  CheckParseError('~a');
  CheckParseError('a~');
  CheckParseError('@a~b');
  CheckParseError('@f(1)');
  CheckParseError('!f(1)');
  CheckParseError('a~f(1)');
  CheckParseError('!!a');
  CheckParseError('f()');
  CheckParseError('f(1,)');
  CheckParseError('f(,1)');
  CheckParseError('f (1)');
  CheckParseError('@');
  CheckParseError('!');
  CheckParseError('#');
end;

procedure TTestExpression.ParseOperators;
begin
  CheckParse('1 + 2 * 3', '1 2 3 <*> <+>');
  CheckParse('(1 + 2) * 3', '1 2 <+> 3 <*>');
  CheckParse('(1 + 2) * var1', '1 2 <+> var1 <*>');
  CheckParse('10 - 4 - 3', '10 4 <-> 3 <->');
  CheckParse('2 ** 3 ** 2', '2 3 <**> 2 <**>');
  CheckParse('-2 ** 2', '2 <neg> 2 <**>');
  CheckParse('2 ** -1', '2 1 <neg> <**>');
  CheckParse('not a == b', 'a <not> b <==>');
  CheckParse('a == b and c == d', 'a b c <and> <==> d <==>');
  CheckParse('1 << 2 + 1', '1 2 <<<> 1 <+>');
  CheckParse('7 mod 4 // 2 / 1', '7 4 <mod> 2 <//> 1 </>');
  CheckParse('a or b xor c', 'a b <or> c <xor>');
  CheckParse('a>>1>=b', 'a 1 <>>> b <>=>');
  CheckParse('a!=b', 'a b <!=>');
  CheckParse('a<=b', 'a b <<=>');
  CheckParse('a<b', 'a b <<>');
  CheckParse('a>b', 'a b <>>');
  CheckParse('a'#9'+b', 'a b <+>');
  CheckParse('f(1,2+3,g(4))', '1 2 3 <+> 4 g/1 f/3');
  CheckParse('f((1,2),3)', '1 2 3 f/2');
  CheckParse('1,2', '1 2');
  CheckParse('(1,2)', '1 2');
  CheckParse('1 +', '1 <+>');
  CheckParse('1and 2', '1 2 <and>');
  CheckParse('1or 2', '1 2 <or>');
  CheckParse('1 AND 2 Or 3', '1 2 <and> 3 <or>');
  CheckParse('a andy', 'a y <and>');
  CheckParse('a orb', 'a b <or>');
  // a name can begin like it
  CheckParse('notx', 'notx');
  CheckParse('not_x + not1', 'not_x not1 <+>');
  CheckParse('notes~a', 'member:notes~a');
  CheckParse('not notx', 'notx <not>');
  CheckParse('not(x)', 'x <not>');
  CheckParse('not"x"', '''x'' <not>');
  CheckParse('NOT x', 'x <not>');
  CheckParse('nota(1)', '1 nota/1');
  CheckParse('andy', 'andy');
  CheckParse('- -1', '1 <neg> <neg>');
  CheckParse('not not a', 'a <not> <not>');
  CheckParse('1 + - - 1', '1 1 <neg> <neg> <+>');
  CheckParse('- not + a', 'a <pos> <not> <neg>');
  CheckParseError('1 2', '"2"');
  CheckParseError('a b', '"b"');
  CheckParseError('a "x"');
  CheckParseError('* 2', '"*"');
  CheckParseError('a<>b', '">"');
  CheckParseError('a=b', '"="');
  CheckParseError('a $ b', '"$"');
  CheckParseError('a.b', '"."');
  CheckParseError('a + ä', '"ä"');
  CheckParseError('a + '#1, '#1');
  CheckParseError('1)', '")"');
  CheckParseError('()', '")"');
  CheckParseError('1,');
  CheckParseError('(1');
  CheckParseError('f(1,2');
  CheckParseError('(1 +)');
end;

// where an expression goes on after a blank
procedure TTestExpression.OperatorsInLines;
begin
  AssertTrue(AtOperator('a + b', 3));
  AssertTrue(AtOperator('a AND b', 3));
  AssertTrue(AtOperator('a or', 3));
  AssertFalse('begins like one', AtOperator('a order', 3));
  AssertFalse('only before a value', AtOperator('a not b', 3));
  AssertFalse(AtOperator('a , b', 3));
  AssertFalse(AtOperator('a (b)', 3));
  AssertFalse('behind the end', AtOperator('a', 2));
  AssertTrue(EndsWithOperator('a <<'));
  AssertTrue(EndsWithOperator('a mod'));
  AssertTrue(EndsWithOperator('not'));
  AssertTrue(EndsWithOperator('(a)or'));
  AssertFalse('ends like one', EndsWithOperator('band'));
  AssertFalse(EndsWithOperator('#or'));
  AssertFalse(EndsWithOperator('@not'));
  AssertFalse(EndsWithOperator('a)'));
  AssertFalse(EndsWithOperator(''));
end;

procedure TTestExpression.Floats;

  procedure CheckRead(const AText: string; const AValue: TFloat80);
  var
    V: TFloat80;
  begin
    V := ExprStrToFloat(AText);
    AssertTrue(AText + ' -> ' + ExprFloatToStr(V), V = AValue);
  end;

  procedure CheckReadError(const AText: string);
  var
    Raised: Boolean;
  begin
    Raised := False;
    try
      ExprStrToFloat(AText);
    except
      on EConvertError do
        Raised := True;
    end;
    AssertTrue(AText, Raised);
  end;

  procedure CheckAll;
  begin
    CheckRead('1.5', 1.5);
    CheckRead('1e3', 1000);
    CheckRead('-7', -7);
    CheckRead(' 5', 5);
    CheckRead('0x10', 16);
    CheckRead('$10', 16);
    CheckReadError('');
    CheckReadError('abc');
    CheckReadError('1,5');
    AssertEquals('1.5', ExprFloatToStr(1.5));
    AssertEquals('-1000', ExprFloatToStr(-1000));
    CheckParse('1.5', 'float:1.5');
  end;

var
  Saved: TFormatSettings;
begin
  Saved := DefaultFormatSettings;
  try
    DefaultFormatSettings.DecimalSeparator := '.';
    DefaultFormatSettings.ThousandSeparator := ',';
    CheckAll;
    DefaultFormatSettings.DecimalSeparator := ',';
    DefaultFormatSettings.ThousandSeparator := '.';
    CheckAll;
  finally
    DefaultFormatSettings := Saved;
  end;
end;

{ last assigned value, or the error message; numbers without the base of the script }
function RunScript(const AText: string): string;
var
  LScript: TScript;
begin
  LScript := TScript.Create;
  try
    try
      LScript.LoadFromString(AText, 'test');
    except
      on E: Exception do
        Exit('compile: ' + E.Message);
    end;
    try
      LScript.Run;
      LScript.RaiseScriptError;
      Result := LScript.TextVarValue(LScript.LastAssignment);
      if Copy(Result, 1, 2) = '0x' then
        Result := IntToStr(StrToInt64(Result));
    except
      on E: Exception do
        Result := 'run: ' + E.Message;
    end;
  finally
    LScript.Free;
  end;
end;

procedure TTestExpression.CheckScript(const AText, AResult: string);
begin
  AssertEquals(AText, AResult, RunScript(AText));
end;

{ AExpression is assigned to a text }
procedure TTestExpression.CheckValue(const AExpression, AResult: string);
begin
  CheckScript('var r text'#10'r = text(' + AExpression + ')', AResult);
end;

{ APrefix: compile or run }
procedure TTestExpression.CheckScriptError(const AExpression, APrefix, APart: string);
var
  S: string;
begin
  S := RunScript('var r text a dword'#10'r = ' + AExpression);
  AssertTrue(AExpression + ' -> ' + S, (Pos(APrefix + ': ', S) = 1) and (Pos(APart, S) > 0));
end;

procedure TTestExpression.Values;
const
  VARS = 'var r text a dword b dword t text'#10'a = 5'#10'b = 3'#10't = "x"'#10'r = text(';
begin
  // integers
  CheckValue('1 + 2 * 3', '7');
  CheckValue('10 - 4 - 3', '3');
  CheckValue('-7 / 2', '-3');
  CheckValue('-7 mod 2', '-1');
  CheckValue('8 // 5', '1.6');
  CheckValue('2 ** 3 ** 2', '64');
  CheckValue('-2 ** 2', '4');
  CheckValue('1 << 2 + 1', '5');
  CheckValue('256 >> 4', '16');
  CheckValue('%1100 and %0101', '4');
  CheckValue('%1100 or %0101', '13');
  CheckValue('%1100 xor %0101', '9');
  CheckValue('0xFFFFFFFFFFFFFFFF', '-1');
  // floating point numbers
  CheckValue('1.5 + 1', '2.5');
  CheckValue('1 + 1.5', '2.5');
  CheckValue('1.5 - 2', '-0.5');
  CheckValue('1.5 * 3', '4.5');
  CheckValue('1.5 // 2', '0.75');
  CheckValue('4 ** 0.5', '2');
  // texts
  CheckValue('"a" + ''b'' + "c"', 'abc');
  CheckValue('"ab" * 3', 'ababab');
  CheckValue('"ab" * 0', '');
  CheckValue('"A" + 1', '66');
  CheckValue('1 + "A"', '66');
  CheckScriptError('"ab" + 1', 'compile', 'mismatch');
  CheckScriptError('1 + "ab"', 'compile', 'mismatch');
  // comparisons
  CheckValue('1 == 1', '1');
  CheckValue('1 != 1', '0');
  CheckValue('1 < 2', '1');
  CheckValue('1 > 2', '0');
  CheckValue('2 <= 2', '1');
  CheckValue('1 >= 2', '0');
  CheckValue('1.5 > 1', '1');
  CheckValue('1 == 1.0', '1');
  CheckValue('1.5 <= 1', '0');
  CheckValue('"abc" < "abd"', '1');
  CheckValue('"A" == "a"', '0');
  CheckValue('"A" != "a"', '1');
  CheckValue('"b" >= "a"', '1');
  // unary operators
  CheckValue('not 0', '1');
  CheckValue('not 7', '0');
  CheckValue('not 1.5', '0');
  CheckValue('not not 7', '1');
  CheckValue('+5', '5');
  CheckValue('- -5', '5');
  CheckValue('1 + - - 1', '2');
  CheckValue('-1.5', '-1.5');
  CheckValue('-"A"', #191);
  CheckValue('not "A"', '0');
  CheckScriptError('-"ab"', 'compile', 'mismatch');
  // names that are replaced by literals
  CheckValue('!dword * 2', '8');
  CheckValue('pi > 3', '1');
  // with variables the same is calculated at run time
  CheckScript(VARS + '(a + b) * 2)', '16');
  CheckScript(VARS + 'a - b)', '2');
  CheckScript(VARS + 'a / b)', '1');
  CheckScript(VARS + 'a // 2)', '2.5');
  CheckScript(VARS + 'a ** b)', '125');
  CheckScript(VARS + 'a mod b)', '2');
  CheckScript(VARS + 'a << b)', '40');
  CheckScript(VARS + 'a >> 1)', '2');
  CheckScript(VARS + 'a and b)', '1');
  CheckScript(VARS + 'a or b)', '7');
  CheckScript(VARS + 'a xor b)', '6');
  CheckScript(VARS + '- -a)', '5');
  CheckScript(VARS + 'not not a)', '1');
  CheckScript(VARS + '+a)', '5');
  CheckScript(VARS + 't * a)', 'xxxxx');
  CheckScript(VARS + 'a == b)', '0');
  CheckScript(VARS + 'a != b)', '1');
  CheckScript(VARS + 'a < b)', '0');
  CheckScript(VARS + 'a > b)', '1');
  CheckScript(VARS + 'a <= b)', '0');
  CheckScript(VARS + 'a >= b)', '1');
  // a literal before a variable or function
  CheckScript(VARS + '5 == a)', '1');
  CheckScript(VARS + '3 < a)', '1');
  CheckScript(VARS + '"x" == t)', '1');
  CheckScript(VARS + 'a == dword(5))', '1');
  CheckScript(VARS + '1 == textlen("a"))', '1');
  CheckScript(VARS + 'textcopy("abc",2,1) == "b")', '1');
  // references, sizes, parts of structures, labels
  CheckScript(VARS + 'deref(@a))', '5');
  CheckScript('structure s x byte y word'#10'var v s r text'#10'v~y = 7'#10 +
    'r = text(v~y + !v * 100 + !v~y * 1000)', '2307');
  CheckScript('var r text n dword'#10'goto main'#10'@@twice'#10'pop n'#10'return (n * 2)'#10 +
    '@@main'#10'r = text(#twice(4) + 1)', '9');
  CheckScript('structure s x byte y word'#10'var r text'#10'r = text(!s + !byte * 10)', '13');
  CheckScriptError('!r', 'compile', 'type "R"');
  // missing values
  CheckScriptError('1 +', 'compile', 'yntax');
  CheckScriptError('a + a *', 'compile', 'yntax');
  CheckScriptError('a ==', 'compile', 'yntax');
  CheckScriptError('-', 'compile', 'yntax');
  CheckScriptError('nothere', 'compile', 'nothere');
  CheckScriptError('nofunction(1)', 'compile', 'nofunction');
  CheckScriptError('@nothere', 'compile', 'nothere');
  CheckScriptError('!nothere', 'compile', 'NOTHERE');
  CheckScriptError('a~b', 'compile', 'a~b');
  CheckScriptError('#nothere(1)', 'compile', 'NOTHERE');
  CheckScriptError('1 / 0', 'compile', 'zero');
end;

type
  TNames = class
    Found: string;
    procedure Add(const FileName: string; Line: Integer; const Func, Name: string);
  end;

procedure TNames.Add(const FileName: string; Line: Integer; const Func, Name: string);
begin
  Found := Found + Func + ':' + Name + ';';
end;

// constants as the first parameter are told before the script runs
procedure TTestExpression.ConstantNames;

  procedure CheckNames(const Expr, Expected: string);
  var
    S: TScript;
    N: TNames;
  begin
    S := TScript.Create;
    N := TNames.Create;
    try
      S.OnConstantName := N.Add;
      S.LoadFromString('var r text'#10'r = ' + Expr, 'unittest');
      AssertEquals(Expr, Expected, N.Found);
    finally
      N.Free;
      S.Free;
    end;
  end;

begin
  CheckNames('fileexists("x")', 'FILEEXISTS:x;');
  CheckNames('textcopy("abc", 2 + loop, 1)', 'TEXTCOPY:abc;');
  CheckNames('text(textcopy("abc", textlen("d"), 1))', 'TEXTLEN:d;TEXTCOPY:abc;');
  CheckNames('textcopy(r, 1, 1) + textupper("a" + "b")', 'TEXTUPPER:ab;');
  CheckNames('textcopy(r + "abc", 2, 1)', '');
  CheckNames('text(5)', '');
end;

// the tokenizer lets it pass, the script does not
procedure TTestExpression.MissingOperand;
const
  // typed: an array constructor cuts strings off at the length of the first one
  BAD: array[0..4] of string = ('1+', '*', '(1', '(1+2', '1+(2*3');
var
  S: TScript;
  Msg, X: string;
begin
  for X in BAD do
  begin
  Msg := '';
  S := TScript.Create;
  try
    try
      S.LoadFromString('var a byte'#13#10'a = ' + X + ''#13#10'end', 'unittest');
      S.Run;
    except
      on E: Exception do
        Msg := E.Message;
    end;
  finally
    S.Free;
  end;
  AssertTrue(X + ' -> ' + Msg, Pos('line 2,', LowerCase(Msg)) > 0);
  end;
end;

initialization
  RegisterTest(TTestExpression);
end.
