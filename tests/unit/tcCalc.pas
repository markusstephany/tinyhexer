(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the calculator: its integer types, the keys and the stored type }
unit tcCalc;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, fpcunit, testregistry, fdlgCalc, THDataTypes,
  uCalcExpr, THFieldCalc, uScript, uSettings, uPersistence, uUtils, uMTHForm;

type
  TTestCalc = class(TTestCase)
  private
    C: TdlgCalc;
    FOldNoSettings: Boolean;
    procedure Use(const TypeId: string; Radix: Integer);
    function Keys(const S: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AllIntegerTypes;
    procedure LimitsOfTypes;
    procedure SignedDecimal;
    procedure Unsigned64;
    procedure ChangeOfType;
    procedure SignMark;
    procedure SignMarkAfterEqual;
    procedure MemoryAfterOperator;
    procedure MemoryAfterBrace;
    procedure SignAfterOperator;
    procedure DivisionByZero;
    procedure FieldSmallestByMinusOne;
    procedure PasteNegative;
    procedure SameAsScript;
    procedure StoredType;
  end;

implementation

procedure TTestCalc.SetUp;
begin
  FOldNoSettings := DEF_FORCENOSETTINGS;
  DEF_FORCENOSETTINGS := True;
  C := TdlgCalc.Create(nil);
  C.FormShow(nil);
end;

procedure TTestCalc.TearDown;
begin
  C.Free;
  DEF_FORCENOSETTINGS := FOldNoSettings;
end;

procedure TTestCalc.Use(const TypeId: string; Radix: Integer);
begin
  C.cbDataSize.ItemIndex := C.cbDataSize.Items.IndexOfObject(FindDataType(TypeId));
  C.cbDataSizeChange(nil);
  C.cbRadix.ItemIndex := Radix;
  C.cbRadixChange(nil);
end;

// types the keys after "C", 'n' is the button +/-; the text of the display
function TTestCalc.Keys(const S: string): string;
var
  i: Integer;
  K: Char;
begin
  C.csbCClick(nil);
  for i := 1 to Length(S) do
    case S[i] of
      'n': C.csbSignClick(nil);
      'm': C.csbMRClick(nil);
      'i': C.csbInvClick(nil);
      'x': C.csbCEClick(nil);
    else
      K := S[i];
      C.FormKeyPress(C, K);
    end;
  Result := C.edDisplay.Caption;
end;

procedure TTestCalc.AllIntegerTypes;
var
  i, N: Integer;
begin
  N := 0;
  for i := 0 to DataTypeCount - 1 do
    if DataTypes(i) is TIntegerType then
    begin
      AssertEquals(DataTypes(i).Name, C.cbDataSize.Items[N]);
      Inc(N);
    end;
  AssertEquals(N, C.cbDataSize.Items.Count);
  AssertEquals(8, N);
  AssertEquals('u32 at first', FindDataType('u32').Name, C.cbDataSize.Text);
end;

procedure TTestCalc.LimitsOfTypes;

  // the last digit is refused if the value does not fit
  procedure Check(const Id, Fits, TooBig: string);
  begin
    Use(Id, 1);
    AssertEquals(Id, Fits, Keys(Fits));
    AssertEquals(Id + ' too big', Copy(TooBig, 1, Length(TooBig) - 1), Keys(TooBig));
  end;

begin
  Check('u8', '255', '256');
  Check('s8', '127', '128');
  Check('u16', '65535', '65536');
  Check('s16', '32767', '32768');
  Check('u32', '4294967295', '4294967296');
  Check('s32', '2147483647', '2147483648');
  Check('u64', '18446744073709551615', '18446744073709551616');
  Check('s64', '9223372036854775807', '9223372036854775808');
  // the other bases take all bits
  Use('s8', 0);
  AssertEquals('FF', Keys('FF'));
  AssertEquals('10', Keys('100'));
end;

procedure TTestCalc.SignedDecimal;
begin
  Use('s8', 1);
  AssertEquals('-5', Keys('5n'));
  AssertEquals('wraps', '-128', Keys('127+1='));
  AssertEquals('-3', Keys('7n/2='));
  Use('u8', 1);
  AssertEquals('251', Keys('5n'));
  AssertEquals('0', Keys('255+1='));
  AssertEquals('255', Keys('0-1='));
end;

procedure TTestCalc.Unsigned64;
begin
  Use('u64', 1);
  AssertEquals('18446744073709551615', Keys('0-1='));
  AssertEquals('9223372036854775807', Keys('18446744073709551615/2='));
  AssertEquals('9223372036854775808', Keys('9223372036854775807+1='));
  Use('s64', 1);
  AssertEquals('-1', Keys('0-1='));
  AssertEquals('0', Keys('1n/2='));
  AssertEquals('-9223372036854775808', Keys('9223372036854775807+1='));
end;

procedure TTestCalc.ChangeOfType;
begin
  Use('s8', 1);
  Keys('1n');
  Use('u8', 1);
  AssertEquals('s8 -> u8', '255', C.edDisplay.Caption);
  Use('s8', 1);
  AssertEquals('-1', C.edDisplay.Caption);
  // the value stays when there is room for it
  Use('s32', 1);
  AssertEquals('s8 -> s32', '-1', C.edDisplay.Caption);
  Use('u64', 0);
  AssertEquals('FFFFFFFFFFFFFFFF', C.edDisplay.Caption);
  Use('u16', 0);
  AssertEquals('FFFF', C.edDisplay.Caption);
end;

{ (-) only where the digits do not show the sign }
procedure TTestCalc.SignMark;
begin
  Use('s8', 0);
  Keys('FF');
  AssertTrue('s8 hex', C.lbSign.Visible);
  Use('s8', 1);
  AssertFalse('s8 dec', C.lbSign.Visible);
  Use('u8', 0);
  AssertFalse('u8 hex', C.lbSign.Visible);
  Use('u64', 0);
  Keys('FFFFFFFFFFFFFFFF');
  AssertFalse('u64 hex', C.lbSign.Visible);
end;

procedure TTestCalc.MemoryAfterOperator;
begin
  Use('s32', 1);
  Keys('10');
  C.csbMSClick(nil);
  try
    AssertEquals('typed', '16', Keys('5+10+1='));
    AssertEquals('MR and =', '15', Keys('5+m='));
    AssertEquals('MR and the next operator', '16', Keys('5+m+1='));
  finally
    C.csbMCClick(nil);
  end;
end;

procedure TTestCalc.MemoryAfterBrace;
var
  S: string;
begin
  Use('s32', 1);
  Keys('10');
  C.csbMSClick(nil);
  try
    AssertEquals('typed', '55', Keys('5*(10+1)='));
    try
      S := Keys('5*(m+1)=');
    except
      on E: EAbort do
        S := 'refused';
    end;
    AssertEquals('MR', '55', S);
  finally
    C.csbMCClick(nil);
  end;
end;

procedure TTestCalc.SignAfterOperator;
begin
  Use('s32', 1);
  AssertEquals('and =', '0', Keys('5+n='));
  AssertEquals('5 + -5 + 1', '1', Keys('5+n+1='));
  AssertEquals('not 5', '0', Keys('5+i+1='));
  // the other operator, no value between them
  AssertEquals('two operators', '10', Keys('5+*2='));
  AssertEquals('CE', '3', Keys('5*x+3='));
  AssertEquals('CE and digits', '12', Keys('5+9x7='));
  // not in place of a brace
  AssertEquals('after a brace', '9', Keys('(5+3)n+1='));
  AssertEquals('CE after a brace', '9', Keys('(5+3)x+1='));
  AssertEquals('cleared, then a brace', '8', Keys('(5+3)='));
end;

procedure TTestCalc.SignMarkAfterEqual;
begin
  Use('s32', 0);
  Keys('FFFFFFFF');
  AssertTrue('typed', C.lbSign.Visible);
  AssertEquals('FFFFFFFF', Keys('1-2='));
  AssertTrue('result', C.lbSign.Visible);
end;

procedure TTestCalc.DivisionByZero;
begin
  Use('s64', 1);
  try
    Keys('1/0=');
    Fail('no error');
  except
    on EAbort do ;
  end;
  AssertEquals('E', C.lbSign.Caption);
  AssertEquals('7', Keys('7'));
  // the one signed division without a result in 64 bits
  AssertTrue(CalcInteger('0X8000000000000000 / 0XFFFFFFFFFFFFFFFF', False) = Low(Int64));
  AssertTrue(CalcInteger('0X8000000000000000 MOD 0XFFFFFFFFFFFFFFFF', False) = 0);
end;

procedure TTestCalc.FieldSmallestByMinusOne;
var
  S, Got: string;
  V: Int64;
begin
  AssertFalse('by 0', EvalFieldExpr('1/0', V));
  AssertTrue(EvalFieldExpr('$8000000000000000/1', V));
  AssertEquals(Low(Int64), V);
  Got := '';
  for S in TStringArray.Create('$8000000000000000/-1', '$8000000000000000 div -1', '$8000000000000000 mod -1') do
  try
    if EvalFieldExpr(S, V) then
      Got := Got + S + ' = ' + IntToStr(V) + ' ';
  except
    on E: Exception do
      Got := Got + S + ': ' + E.ClassName + ' ';
  end;
  AssertEquals('not possible', '', Got);
end;

procedure TTestCalc.PasteNegative;
begin
  Use('s8', 1);
  C.ValueText := '-128';
  AssertEquals('-128', C.edDisplay.Caption);
  Keys('5');
  C.ValueText := '-129';
  AssertEquals('does not fit', '5', C.edDisplay.Caption);
  C.ValueText := '-12';
  C.btnBackClick(nil);
  C.ValueText := '42';
  AssertEquals('42', C.edDisplay.Caption);
end;

{ the scripts have calculated for the calculator before }
procedure TTestCalc.SameAsScript;
const
  OPS: array[0..9] of string = ('+', '-', '*', '/', 'MOD', '<<', '>>', 'AND', 'OR', 'XOR');
var
  i, j: Integer;
  E, X: string;
  S: TScript;

  function Num: string;
  begin
    Result := '0X' + IntToHex((Int64(Random(MaxInt)) shl Random(33)) xor Random(1000) + 1, 1);
  end;

begin
  RandSeed := 1;
  for i := 1 to 300 do
  begin
    E := Num;
    for j := 0 to Random(4) do
    begin
      X := OPS[Random(Length(OPS))];
      if (X = '<<') or (X = '>>') then
        E := '( ' + E + ' ) ' + X + ' 0X' + IntToHex(Random(64), 1)
      else if (X = '/') or (X = 'MOD') then
        E := '( ' + E + ' ) ' + X + ' ' + Num
      else
        E := E + ' ' + X + ' ' + Num;
    end;
    S := TScript.Create;
    try
      S.LoadFromString('var a sigqword:a = ' + E, 'Calculator');
      S.Run;
      AssertEquals(E, IntToStr(S.OrdinalVarValue(S.LastAssignment)), IntToStr(CalcInteger(E, False)));
    finally
      S.Free;
    end;
  end;
end;

procedure TTestCalc.StoredType;
var
  Old: TSettingsFile;
  sFile: string;

  function Loaded: string;
  var
    D: TdlgCalc;
  begin
    D := TdlgCalc.Create(nil);
    try
      D.FormShow(nil);
      D.Perform(UM_LOADSTATE, 0, 0);
      Result := TDataType(D.cbDataSize.Items.Objects[D.cbDataSize.ItemIndex]).Id;
    finally
      D.Free;
    end;
  end;

begin
  sFile := GetTempDir(False) + 'thunit_calctype_' + IntToStr(GetProcessID) + '.json';
  DeleteFile(sFile);
  Old := SettingsFile;
  SettingsFile := TSettingsFile.Create(sFile);
  try
    DEF_FORCENOSETTINGS := False;
    AssertEquals('nothing stored', 'u32', Loaded);
    Use('s16', 1);
    C.Perform(UM_SAVESTATE, 0, 0);
    AssertEquals('s16', Loaded);
    SaveConfigString(nil, 'Type', 'guid', 'dlgCalc');
    AssertEquals('no integer', 'u32', Loaded);
  finally
    SettingsFile.Free;
    SettingsFile := Old;
    DEF_FORCENOSETTINGS := True;
    DeleteFile(sFile);
  end;
end;

initialization
  RegisterTest(TTestCalc);
end.
