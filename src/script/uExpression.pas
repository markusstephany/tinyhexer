(*
  Tiny Hexer - script engine: expressions
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

(* expressions of the script language *)

unit uExpression;

{$mode delphi}{$H+}

interface

uses
  SysUtils, THFloat80;

type
  TPluginVarKind = (vkNone = 0, vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
    vkFile, vkVarRef, vkDouble, vkSingle, vkExtended, vkSigByte, vkSigWord,
    vkSigLongWord, vkQWord, vk_Unknown, vk_Ordinal, vk_Float, vk_Number);

const
  CHAR_DATA_TYPE = 1;
  BYTE_DATA_TYPE = 2;
  WORD_DATA_TYPE = 3;
  LONGWORD_DATA_TYPE = 4;
  SIGNED_QWORD_DATA_TYPE = 5;
  TEXT_DATA_TYPE = 6;
  FILE_DATA_TYPE = 7;
  VARREF_DATA_TYPE = 8;
  SINGLE_DATA_TYPE = 9;
  DOUBLE_DATA_TYPE = 10;
  EXTENDED_DATA_TYPE = 11;
  SIGNED_BYTE_DATA_TYPE = 13;
  SIGNED_WORD_DATA_TYPE = 14;
  SIGNED_LONGWORD_DATA_TYPE = 15;
  QWORD_DATA_TYPE = 16; // 12 is not used

type
  TPluginVarKinds = set of TPluginVarKind;

  { what a step of an expression does }
  TExprAction = (xaText, xaInt, xaFloat, // pushes a literal
    xaName,                              // variable, function without parameters or #label
    xaMember,                            // part of a structure: a~b
    xaRef,                               // reference to a variable, the text is without the @
    xaSize,                              // size of something, the text begins with !
    xaCall,                              // call with parameters
    xaPlus, xaNegate, xaNot,             // replaces the last value
    xaPower, xaMultiply, xaIntDivide, xaFloatDivide, xaModulo, xaShiftLeft, xaShiftRight, xaAnd,
    xaAdd, xaSubtract, xaOr, xaXor,      // replaces the last two values
    xaEqual, xaNotEqual, xaLess, xaLessEqual, xaGreater, xaGreaterEqual);

  { one step of an expression in postfix order }
  TExprStep = record
    Action: TExprAction;
    Text: string;
    Int: Int64;
    Float: TFloat80;
    ParamCount: Integer;                 // of a call
  end;

  TExprSteps = array of TExprStep;

  EExpression = class(Exception);

{ translates an expression to postfix order; nil if it is empty.
  a missing last value ("1 +") is not reported here, the operator then finds
  too few values. all other mistakes raise EExpression }
function ParseExpression(const AText: string): TExprSteps;

{ True: an operator between two values begins at APos in S }
function AtOperator(const S: string; APos: Integer): Boolean;
{ S ends with an operator: the expression goes on after it }
function EndsWithOperator(const S: string): Boolean;

{ number <-> text, always with a point as decimal separator }
function ExprStrToFloat(const S: string): TFloat80;
function ExprFloatToStr(const E: TFloat80): string;

implementation

uses
  uStrings;

const
  BLANKS = [' ', #9];
  DIGITS = ['0'..'9'];
  HEX_DIGITS = ['0'..'9', 'A'..'F', 'a'..'f'];
  LETTERS = ['A'..'Z', 'a'..'z'];
  NAME_CHARS = LETTERS + ['_', '0'..'9', '~'];
  NAME_START = LETTERS + ['_', '#'];

  { the higher the rank the later an operator is applied }
  LAST_RANK = 4;

type
  TBinaryOperator = record
    Text: string;
    Rank: Integer;
    Action: TExprAction;
  end;

const
  { an operator stands before those it begins with }
  BINARY_OPERATORS: array[0..17] of TBinaryOperator = (
    (Text: '**'; Rank: 1; Action: xaPower),
    (Text: '*'; Rank: 2; Action: xaMultiply),
    (Text: '//'; Rank: 2; Action: xaFloatDivide),
    (Text: '/'; Rank: 2; Action: xaIntDivide),
    (Text: '<<'; Rank: 2; Action: xaShiftLeft),
    (Text: '>>'; Rank: 2; Action: xaShiftRight),
    (Text: 'and'; Rank: 2; Action: xaAnd),
    (Text: 'mod'; Rank: 2; Action: xaModulo),
    (Text: '+'; Rank: 3; Action: xaAdd),
    (Text: '-'; Rank: 3; Action: xaSubtract),
    (Text: 'or'; Rank: 3; Action: xaOr),
    (Text: 'xor'; Rank: 3; Action: xaXor),
    (Text: '=='; Rank: 4; Action: xaEqual),
    (Text: '!='; Rank: 4; Action: xaNotEqual),
    (Text: '<='; Rank: 4; Action: xaLessEqual),
    (Text: '>='; Rank: 4; Action: xaGreaterEqual),
    (Text: '<'; Rank: 4; Action: xaLess),
    (Text: '>'; Rank: 4; Action: xaGreater));

  { before a value }
  UNARY_OPERATORS: array[0..2] of string = ('+', '-', 'not');

type
  PExprStep = ^TExprStep;

  { reads an expression from left to right and writes its steps }
  TExprReader = class
  private
    FText: string;
    FPos: Integer;
    FSteps: TExprSteps;
    FCount: Integer;
    procedure Fail(const AMessage: string; APos: Integer);
    procedure Unexpected(const AWanted: string);
    function Peek(AOffset: Integer = 0): Char;
    function AtEnd: Boolean;
    function LooksAt(const AWord: string): Boolean;
    function FindOperator(AMaxRank: Integer): Integer;
    function Add(AAction: TExprAction; const AText: string = ''): PExprStep;
    procedure AddInt(AValue: Int64);
    function TakeWhile(const AChars: TSysCharSet): string;
    function TakeName: string;
    function BitsToInt(const ADigits: string; ABitsPerDigit, APos: Integer): Int64;
    procedure ReadBinary;
    procedure ReadNumber;
    procedure ReadText;
    procedure ReadName;
    procedure ReadPrefixedName;
    procedure ReadValue;
    procedure ReadOperand(AAfterOperator: Boolean);
    procedure ReadChain(AMaxRank: Integer; AAfterOperator: Boolean);
    function ReadList: Integer;
    function ReadParentheses: Integer;
  public
    constructor Create(const AText: string);
    function Run: TExprSteps;
  end;

function PointFormat: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
  Result.ThousandSeparator := ',';
end;

{ the characters of a text in double quotes }
function Unescape(const S: string): string;
var
  i, LCode: Integer;
begin
  Result := '';
  i := 1;
  while i <= Length(S) do
  begin
    if (S[i] = '\') and (i < Length(S)) then
    begin
      Inc(i);
      case S[i] of
        't': Result := Result + #9;
        'n': Result := Result + #10;
        'r': Result := Result + #13;
        '\': Result := Result + '\';
        '0':
          if (i + 3 <= Length(S)) and (S[i + 1] in ['x', 'X']) then
          begin
            LCode := 0;
            if (S[i + 2] in HEX_DIGITS) and (S[i + 3] in HEX_DIGITS) then
              LCode := StrToInt('$' + Copy(S, i + 2, 2));
            Result := Result + Chr(LCode);
            Inc(i, 3);
          end
          else
            Result := Result + '0';
      else
        Result := Result + S[i];
      end;
    end
    else if S[i] <> '\' then
      Result := Result + S[i];
    Inc(i);
  end;
end;

{ TExprReader }

constructor TExprReader.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FPos := 1;
end;

procedure TExprReader.Fail(const AMessage: string; APos: Integer);
begin
  raise EExpression.CreateFmt(STR_EXPR_POSITION, [AMessage, APos]);
end;

{ the text at the current position is not what may stand there }
procedure TExprReader.Unexpected(const AWanted: string);
var
  LFound: string;
  LEnd: Integer;
begin
  if AtEnd then
    LFound := STR_EXPR_END
  else if FText[FPos] in [' '..'~'] then
    LFound := '"' + FText[FPos] + '"'
  else
  begin
    // the whole character of an utf-8 text
    LEnd := FPos + 1;
    while (LEnd <= Length(FText)) and (FText[FPos] >= #$C0) and (FText[LEnd] in [#$80..#$BF]) do
      Inc(LEnd);
    if FText[FPos] < ' ' then
      LFound := '#' + IntToStr(Ord(FText[FPos]))
    else
      LFound := '"' + Copy(FText, FPos, LEnd - FPos) + '"';
  end;
  Fail(Format(STR_EXPR_UNEXPECTED, [AWanted, LFound]), FPos);
end;

{ #0 behind the end }
function TExprReader.Peek(AOffset: Integer): Char;
begin
  if FPos + AOffset <= Length(FText) then
    Result := FText[FPos + AOffset]
  else
    Result := #0;
end;

{ skips blanks }
function TExprReader.AtEnd: Boolean;
begin
  while Peek in BLANKS do
    Inc(FPos);
  Result := FPos > Length(FText);
end;

function TExprReader.LooksAt(const AWord: string): Boolean;
begin
  Result := SameText(Copy(FText, FPos, Length(AWord)), AWord);
end;

{ index of the operator at the current position, -1: none up to this rank }
function TExprReader.FindOperator(AMaxRank: Integer): Integer;
var
  i: Integer;
begin
  Result := -1;
  if not AtEnd then
    for i := Low(BINARY_OPERATORS) to High(BINARY_OPERATORS) do
      if LooksAt(BINARY_OPERATORS[i].Text) then
      begin
        if BINARY_OPERATORS[i].Rank <= AMaxRank then
          Result := i;
        Break;
      end;
end;

function TExprReader.Add(AAction: TExprAction; const AText: string): PExprStep;
begin
  if FCount = Length(FSteps) then
    SetLength(FSteps, FCount * 2 + 8);
  Result := @FSteps[FCount];
  Inc(FCount);
  Result^.Action := AAction;
  Result^.Text := AText;
end;

procedure TExprReader.AddInt(AValue: Int64);
begin
  Add(xaInt)^.Int := AValue;
end;

function TExprReader.TakeWhile(const AChars: TSysCharSet): string;
var
  LStart: Integer;
begin
  LStart := FPos;
  while (FPos <= Length(FText)) and (FText[FPos] in AChars) do
    Inc(FPos);
  Result := Copy(FText, LStart, FPos - LStart);
end;

function TExprReader.TakeName: string;
var
  LStart: Integer;
begin
  LStart := FPos;
  if not (Peek in NAME_START) then
    Unexpected(STR_EXPR_WANT_NAME);
  Inc(FPos);
  Result := FText[LStart] + TakeWhile(NAME_CHARS);
  if (Result = '#') or (Pos('~~', Result) > 0) or (Result[Length(Result)] = '~') then
    Fail(Format(STR_EXPR_NAME, [Result]), LStart);
end;

{ value of binary, octal or hexadecimal digits; APos: start of the number }
function TExprReader.BitsToInt(const ADigits: string; ABitsPerDigit, APos: Integer): Int64;
var
  LValue: QWord;
  LDigit: Integer;
  c: Char;
begin
  LValue := 0;
  for c in ADigits do
  begin
    LDigit := Pos(UpCase(c), '0123456789ABCDEF') - 1;
    if (LDigit shr ABitsPerDigit <> 0) or (LValue shr (64 - ABitsPerDigit) <> 0) then
      Fail(Format(STR_EXPR_NUMBER, [Copy(FText, APos, FPos - APos)]), APos);
    LValue := (LValue shl ABitsPerDigit) or QWord(LDigit);
  end;
  Result := Int64(LValue);
end;

{ %101; a single % at the end is 0 }
procedure TExprReader.ReadBinary;
var
  LStart: Integer;
  LDigits: string;
begin
  LStart := FPos;
  Inc(FPos);
  LDigits := TakeWhile(DIGITS);
  if (LDigits = '') and not AtEnd then
    Unexpected(STR_EXPR_WANT_BINARY);
  AddInt(BitsToInt(LDigits, 1, LStart));
end;

procedure TExprReader.ReadNumber;
var
  LStart: Integer;
  LDigits: string;
  LInt: Int64;
  LFloat: TFloat80;

  procedure Invalid;
  begin
    Fail(Format(STR_EXPR_NUMBER, [Copy(FText, LStart, FPos - LStart)]), LStart);
  end;

begin
  LStart := FPos;
  if LooksAt('0x') then
  begin
    Inc(FPos, 2);
    LDigits := TakeWhile(HEX_DIGITS);
    if (LDigits = '') or (Length(LDigits) > 16) then
      Invalid;
    AddInt(BitsToInt(LDigits, 4, LStart));
    Exit;
  end;

  LDigits := TakeWhile(DIGITS);
  // 1or 2 is an operation, not an octal number
  if (Peek in ['o', 'O']) and not LooksAt('or') then
  begin
    Inc(FPos);
    AddInt(BitsToInt(LDigits, 3, LStart));
  end
  else if Peek in ['.', 'e', 'E'] then
  begin
    if Peek = '.' then
    begin
      Inc(FPos);
      TakeWhile(DIGITS);
    end;
    if Peek in ['e', 'E'] then
    begin
      Inc(FPos);
      if Peek in ['+', '-'] then
        Inc(FPos);
      if TakeWhile(DIGITS) = '' then
        Invalid;
    end;
    if not TryStrToFloat80(Copy(FText, LStart, FPos - LStart), LFloat, PointFormat) or
      F80IsInfinite(LFloat) then
      Invalid;
    Add(xaFloat)^.Float := LFloat;
  end
  else
  begin
    if not TryStrToInt64(LDigits, LInt) then
      Invalid;
    AddInt(LInt);
  end;
end;

{ a text ends at the next quote of its kind, also behind a backslash }
procedure TExprReader.ReadText;
var
  LStart: Integer;
  LQuote: Char;
  LText: string;
begin
  LStart := FPos;
  LQuote := FText[FPos];
  Inc(FPos);
  LText := TakeWhile([#0..#255] - [LQuote]);
  if FPos > Length(FText) then
    Fail(STR_EXPR_UNCLOSED_TEXT, LStart);
  Inc(FPos);
  if LQuote = '"' then
    LText := Unescape(LText);
  Add(xaText, LText);
end;

{ name, part of a structure or call; the parenthesis of a call follows directly }
procedure TExprReader.ReadName;
var
  LName: string;
  LParams: Integer;
begin
  LName := TakeName;
  if Pos('~', LName) > 0 then
    Add(xaMember, LName)
  else if Peek = '(' then
  begin
    LParams := ReadParentheses;
    Add(xaCall, LName)^.ParamCount := LParams;
  end
  else
    Add(xaName, LName);
end;

{ @name, !name }
procedure TExprReader.ReadPrefixedName;
var
  LStart: Integer;
  LName: string;
begin
  LStart := FPos;
  Inc(FPos);
  LName := TakeName;
  if FText[LStart] = '!' then
    Add(xaSize, '!' + LName)
  else if Pos('~', LName) > 0 then
    Fail(Format(STR_EXPR_NAME, ['@' + LName]), LStart)
  else
    Add(xaRef, LName);
end;

procedure TExprReader.ReadValue;
begin
  case FText[FPos] of
    '0'..'9': ReadNumber;
    '%': ReadBinary;
    '''', '"': ReadText;
    '@', '!': ReadPrefixedName;
    '(': ReadParentheses;
    'A'..'Z', 'a'..'z', '_', '#': ReadName;
  else
    Unexpected(STR_EXPR_WANT_VALUE);
  end;
end;

{ a value and the unary operators before it, the nearest is applied first }
procedure TExprReader.ReadOperand(AAfterOperator: Boolean);
var
  LSigns: string;
  i: Integer;
begin
  LSigns := '';
  while not AtEnd do
    if Peek in ['+', '-'] then
    begin
      LSigns := LSigns + Peek;
      Inc(FPos);
    end
    // a name can begin like it
    else if LooksAt('not') and not (Peek(3) in NAME_CHARS) then
    begin
      LSigns := LSigns + 'n';
      Inc(FPos, 3);
    end
    else
      Break;
  if not AtEnd then
    ReadValue
  else if (LSigns = '') and not AAfterOperator then
    Unexpected(STR_EXPR_WANT_VALUE);
  for i := Length(LSigns) downto 1 do
    case LSigns[i] of
      '+': Add(xaPlus);
      '-': Add(xaNegate);
      'n': Add(xaNot);
    end;
end;

{ values joined by operators up to a rank. the right side of an operator takes
  only what is applied earlier, so equal ranks go from left to right }
procedure TExprReader.ReadChain(AMaxRank: Integer; AAfterOperator: Boolean);
var
  LOperator: Integer;
begin
  ReadOperand(AAfterOperator);
  LOperator := FindOperator(AMaxRank);
  while LOperator >= 0 do
  begin
    Inc(FPos, Length(BINARY_OPERATORS[LOperator].Text));
    ReadChain(BINARY_OPERATORS[LOperator].Rank - 1, True);
    Add(BINARY_OPERATORS[LOperator].Action);
    LOperator := FindOperator(AMaxRank);
  end;
end;

{ expressions with commas between them; returns their number }
function TExprReader.ReadList: Integer;
begin
  Result := 1;
  ReadChain(LAST_RANK, False);
  while not AtEnd and (Peek = ',') do
  begin
    Inc(FPos);
    ReadChain(LAST_RANK, False);
    Inc(Result);
  end;
end;

function TExprReader.ReadParentheses: Integer;
var
  LStart: Integer;
begin
  LStart := FPos;
  Inc(FPos);
  Result := ReadList;
  if AtEnd then
    Fail(STR_EXPR_UNCLOSED_PARENTHESIS, LStart);
  if Peek <> ')' then
    Unexpected(STR_EXPR_WANT_OPERATOR);
  Inc(FPos);
end;

function TExprReader.Run: TExprSteps;
begin
  if not AtEnd then
  begin
    ReadList;
    if not AtEnd then
      Unexpected(STR_EXPR_WANT_OPERATOR);
  end;
  SetLength(FSteps, FCount);
  Result := FSteps;
end;

function ParseExpression(const AText: string): TExprSteps;
var
  LReader: TExprReader;
begin
  LReader := TExprReader.Create(AText);
  try
    Result := LReader.Run;
  finally
    LReader.Free;
  end;
end;

function AtOperator(const S: string; APos: Integer): Boolean;
var
  LOperator: TBinaryOperator;
  LEnd: Integer;
begin
  for LOperator in BINARY_OPERATORS do
  begin
    LEnd := APos + Length(LOperator.Text);
    // a name can begin like an operator
    if SameText(Copy(S, APos, LEnd - APos), LOperator.Text) and
      not ((LOperator.Text[1] in LETTERS) and (LEnd <= Length(S)) and (S[LEnd] in NAME_CHARS)) then
      Exit(True);
  end;
  Result := False;
end;

function EndsWithOperator(const S: string): Boolean;

  function EndsWith(const AText: string): Boolean;
  var
    LBefore: Integer;
  begin
    LBefore := Length(S) - Length(AText);
    // a name can end like an operator
    Result := (LBefore >= 0) and SameText(Copy(S, LBefore + 1, MaxInt), AText) and
      not ((AText[1] in LETTERS) and (LBefore > 0) and
        (S[LBefore] in NAME_CHARS + ['@', '#', '!']));
  end;

var
  LOperator: TBinaryOperator;
  LText: string;
begin
  for LOperator in BINARY_OPERATORS do
    if EndsWith(LOperator.Text) then
      Exit(True);
  for LText in UNARY_OPERATORS do
    if EndsWith(LText) then
      Exit(True);
  Result := False;
end;

function ExprStrToFloat(const S: string): TFloat80;
var
  LInt: Int64;
begin
  if TryStrToFloat80(S, Result, PointFormat) then
    Exit;
  // other notations of integers, e.g. hexadecimal
  if TryStrToInt64(S, LInt) then
    Result := LInt
  else
    Result := StrToFloat80(S, PointFormat);
end;

function ExprFloatToStr(const E: TFloat80): string;
begin
  Result := F80ToText(E, '.');
end;

end.
