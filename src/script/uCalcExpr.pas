(*
  Tiny Hexer - integer expressions of the calculator
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uCalcExpr;

{$mode delphi}

interface

uses
  SysUtils;

type
  ECalcError = class(Exception);

{ calculates with 64 bits; operators and their precedence are those of the
  scripts, >> fills with zeros. Unsigned: / and mod take the operands as
  unsigned, the result are the bits of a QWord. Raises an exception if it cannot be calculated }
function CalcInteger(const Expr: string; Unsigned: Boolean): Int64;

implementation

uses
  uExpression;

{$PUSH}{$Q-}{$R-}
function Binary(Op: TExprAction; A, B: Int64; Unsigned: Boolean): Int64;
begin
  case Op of
    xaAdd: Result := A + B;
    xaSubtract: Result := A - B;
    xaMultiply: Result := A * B;
    xaAnd: Result := A and B;
    xaOr: Result := A or B;
    xaXor: Result := A xor B;
    xaShiftLeft: Result := A shl B;
    xaShiftRight: Result := A shr B;
    xaIntDivide, xaModulo:
      begin
        if B = 0 then
          raise ECalcError.Create('Division by zero');
        // -2^63 / -1 is no Int64, the processor would raise an exception
        if not Unsigned and (B = -1) then
          if Op = xaModulo then
            Result := 0
          else
            Result := -A
        else if Unsigned and (Op = xaModulo) then
          Result := Int64(QWord(A) mod QWord(B))
        else if Unsigned then
          Result := Int64(QWord(A) div QWord(B))
        else if Op = xaModulo then
          Result := A mod B
        else
          Result := A div B;
      end;
  else
    raise ECalcError.Create('Unknown operator');
  end;
end;

function CalcInteger(const Expr: string; Unsigned: Boolean): Int64;
var
  Steps: TExprSteps;
  Step: TExprStep;
  Stack: array of Int64;
  N: Integer;
begin
  Steps := ParseExpression(Expr);
  Stack := nil;
  SetLength(Stack, Length(Steps));
  N := 0;
  for Step in Steps do
    case Step.Action of
      xaInt:
        begin
          Stack[N] := Step.Int;
          Inc(N);
        end;
      xaText, xaFloat..xaCall:
        raise ECalcError.Create('No integer');
    else
      if N < 2 then
        raise ECalcError.Create('Operand missing');
      Dec(N);
      Stack[N - 1] := Binary(Step.Action, Stack[N - 1], Stack[N], Unsigned);
    end;
  if N <> 1 then
    raise ECalcError.Create('Operator missing');
  Result := Stack[0];
end;
{$POP}

end.
