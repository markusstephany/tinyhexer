(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the common list of data types: the types from before the list give the same
  texts, bytes and comparisons as the old code (uOldDataTypes), the new ones
  known values }
unit tcDataTypes;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, THDataTypes, THWideTypes, THFloat80;

type
  TTestDataTypes = class(TTestCase)
  private
    procedure Both(const Id, Hex, Text: string);
    procedure NoText(const Id, Hex: string);
    procedure NoBytes(const Id, Text: string);
    procedure CheckFloat(T: TDataType; const B: TDataBytes);
    function SingleBits(const Text: string): LongWord;
  protected
    procedure TearDown; override;
  published
    procedure FloatText;
    procedure FloatSpecial;
    procedure FloatBytes;
    procedure List;
    procedure TextAsBefore;
    procedure BytesAsBefore;
    procedure SimilarAsBefore;
    procedure Unsigned64;
    procedure Half;
    procedure HalfAll;
    procedure UnixTime;
    procedure FileTime;
    procedure DosTime;
    procedure OleDate;
    procedure Guid;
    procedure GuidOrder;
    procedure TimeTexts;
    procedure Integer128;
    procedure Decimal;
    procedure DecimalOrder;
    procedure Bcd;
    procedure Quad;
    procedure QuadExact;
    procedure RoundTrip;
  end;

implementation

uses
  uOldDataTypes;

const
  OLD_IDS: array[vkByte..vkDoubleIBM] of string = ('u8', 's8', 'char', 'wchar', 'u16', 's16',
    'u32', 's32', 'float32', 's64', 'float64', 'float80', 'ibm32', 'ibm64');

function HexToBytes(const Hex: string): TDataBytes;
var
  i: Integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  for i := 0 to Length(Hex) div 2 - 1 do
    Result[i] := StrToInt('$' + Copy(Hex, 2 * i + 1, 2));
end;

function BytesToHex(const B: TDataBytes; Size: Integer): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to Size - 1 do
    Result := Result + IntToHex(B[i], 2);
end;

// random bytes, often with special exponents and small numbers
function RandomBytes: TDataBytes;
var
  i, n: Integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  n := SizeOf(Result);
  if Random(3) = 0 then
    n := 1 + Random(4);
  for i := 0 to n - 1 do
    Result[i] := Random(256);
  if Random(4) = 0 then
    for i := Random(8) to Random(12) do
      Result[i] := $FF * Random(2);
end;

procedure TTestDataTypes.Both(const Id, Hex, Text: string);
var
  T: TDataType;
  B, W: TDataBytes;
begin
  T := FindDataType(Id);
  AssertNotNull(Id, T);
  B := HexToBytes(Hex);
  AssertTrue(Id + ' valid ' + Hex, T.Valid(B));
  AssertEquals(Id + ' text of ' + Hex, Text, T.ToText(B, dbDec));
  FillChar(W, SizeOf(W), 0);
  T.FromText(Text, dbDec, W);
  AssertEquals(Id + ' bytes of ' + Text, Hex, BytesToHex(W, T.Size));
end;

procedure TTestDataTypes.NoText(const Id, Hex: string);
var
  B: TDataBytes;
begin
  B := HexToBytes(Hex);
  AssertFalse(Id + ' ' + Hex, FindDataType(Id).Valid(B));
  try
    FindDataType(Id).ToText(B, dbDec);
  except
    on EDataValue do
      Exit;
  end;
  Fail(Id + ' has a text for ' + Hex);
end;

procedure TTestDataTypes.NoBytes(const Id, Text: string);
var
  B: TDataBytes;
begin
  FillChar(B, SizeOf(B), $55);
  try
    FindDataType(Id).FromText(Text, dbDec, B);
  except
    on E: Exception do
    begin
      AssertEquals(Id + ' untouched', $55, B[0]);
      Exit;
    end;
  end;
  Fail(Id + ' accepts ' + Text);
end;

procedure TTestDataTypes.List;
var
  i, j: Integer;
begin
  AssertEquals('count', 32, DataTypeCount);
  for i := 0 to DataTypeCount - 1 do
    with DataTypes(i) do
    begin
      AssertTrue(Id, (Id <> '') and (Name <> '') and (Size in [1..MAX_DATA_SIZE]));
      AssertTrue(Id + ' found', FindDataType(Id) = DataTypes(i));
      for j := 0 to i - 1 do
        AssertTrue(Name, DataTypes(j).Name <> Name);
    end;
  AssertNull('unknown', FindDataType('nothing'));
end;

function IsMinusZero(const V: TFloat80): Boolean;
begin
  Result := (PQWord(@V)^ = 0) and (PWord(PByte(@V) + 8)^ = $8000);
end;

procedure TTestDataTypes.TextAsBefore;
var
  Old: string;
  K: TValueKind;
  T: TDataType;
  B: TDataBytes;
  i: Integer;
begin
  RandSeed := 1;
  for K := Low(OLD_IDS) to High(OLD_IDS) do
  begin
    T := FindDataType(OLD_IDS[K]);
    AssertEquals(T.Id + ' size', _Digits[K], T.Size);
    for i := 1 to 3000 do
    begin
      B := RandomBytes;
      _Value.Kind := K;
      Move(B, _Value.Bytes, SizeOf(_Value.Bytes));
      OldBase := i mod 3;
      try
        Old := OldGetDataText;
      except
        // a signaling nan was an error message
        on EInvalidOp do
          Old := 'NAN';
      end;
      // -0 was 0
      if (T is TFloatType) and (Old = '0') and IsMinusZero(TFloatType(T).AsFloat(B)) then
        Old := '-0';
      // no number, the text was something like -?.?<E-1649
      if not T.Valid(B) then
      begin
        NoText(T.Id, BytesToHex(B, T.Size));
        Continue;
      end;
      AssertEquals(T.Id + ' ' + BytesToHex(B, T.Size) + ' base ' + IntToStr(OldBase),
        Old, T.ToText(B, TDataBase(OldBase)));
    end;
  end;
end;

procedure TTestDataTypes.BytesAsBefore;
const
  TEXTS: array[0..46] of string = ('', '-', '0', '1', '-1', '--1', '127', '128', '-128', '-129',
    '255', '256', '32767', '32768', '-32768', '-32769', '65535', '65536', '2147483648',
    '-2147483648', '-2147483649', '4294967295', '4294967296', '9223372036854775807',
    '-9223372036854775807', 'FF', 'ff', 'FFFF', 'FFFFFFFF', 'FFFFFFFFFFFFFFFF', '777', '$10',
    ' 5', '5 ', '''A''', '"A', '''', '''''', 'A', #$C3#$A4, '''' + #$C3#$A4 + '''',
    '''' + #$D0#$96, '1.5', '1,5', '1E400', '-1E-400', 'x');
var
  K: TValueKind;
  T: TDataType;
  B: TDataBytes;
  i, Base: Integer;
  OldOk, Ok: Boolean;
begin
  for K := Low(OLD_IDS) to High(OLD_IDS) do
  begin
    T := FindDataType(OLD_IDS[K]);
    for i := Low(TEXTS) to High(TEXTS) do
      for Base := 0 to 2 do
      begin
        FillChar(_Value, SizeOf(_Value), 0);
        _Value.Kind := K;
        OldBase := Base;
        OldOk := OldSetDataText(TEXTS[i]);
        FillChar(B, SizeOf(B), 0);
        Ok := True;
        try
          T.FromText(TEXTS[i], TDataBase(Base), B);
        except
          Ok := False;
        end;
        AssertEquals(T.Id + ' accepts "' + TEXTS[i] + '" base ' + IntToStr(Base), OldOk, Ok);
        if Ok then
          AssertTrue(T.Id + ' bytes of "' + TEXTS[i] + '" base ' + IntToStr(Base) + ': ' +
            BytesToHex(B, T.Size), CompareMem(@B, @_Value.Bytes, T.Size));
      end;
  end;
end;

procedure TTestDataTypes.SimilarAsBefore;
var
  K: TValueKind;
  T: TNumberType;
  A, B: TDataBytes;
  i: Integer;
  BigEndian, Old: Boolean;
  Bias: TFloat80;
begin
  RandSeed := 2;
  for K := Low(OLD_IDS) to High(OLD_IDS) do
    if Assigned(OldCompare(K, False)) then
    begin
      T := FindDataType(OLD_IDS[K]) as TNumberType;
      for i := 1 to 3000 do
      begin
        A := RandomBytes;
        B := RandomBytes;
        if i mod 2 = 0 then
        begin
          B := A;
          B[Random(T.Size)] := Random(256);
        end;
        Bias := Int64(Random(300));
        BigEndian := Odd(i div 2);
        try
          Old := OldCompare(K, BigEndian)(@A, @B, Bias);
        except
          // a signaling nan ended the comparison
          on EInvalidOp do
            Old := False;
        end;
        AssertEquals(T.Id + ' ' + BytesToHex(A, T.Size) + ' ' + BytesToHex(B, T.Size),
          Old, T.Similar(@A, @B, BigEndian, Bias));
      end;
    end
    else
      AssertFalse(OLD_IDS[K], FindDataType(OLD_IDS[K]) is TNumberType);
end;

procedure TTestDataTypes.Unsigned64;
var
  T: TNumberType;
  A, B: TDataBytes;
begin
  Both('u64', '0000000000000000', '0');
  Both('u64', 'FFFFFFFFFFFFFFFF', '18446744073709551615');
  Both('u64', '0000000000000080', '9223372036854775808');
  Both('s64', 'FFFFFFFFFFFFFFFF', '-1');
  NoBytes('u64', '18446744073709551616');
  NoBytes('s64', '9223372036854775808');
  T := FindDataType('u64') as TNumberType;
  AssertEquals('hex', 'FFFFFFFFFFFFFFFF', T.ToText(HexToBytes('FFFFFFFFFFFFFFFF'), dbHex));
  AssertEquals('octal', '001777777777777777777777', T.ToText(HexToBytes('FFFFFFFFFFFFFFFF'), dbOct));
  // 0 and the largest number are 1 apart only with sign
  A := HexToBytes('0000000000000000');
  B := HexToBytes('FFFFFFFFFFFFFFFF');
  AssertFalse('u64', T.Similar(@A, @B, False, Int64(1)));
  AssertTrue('s64', TNumberType(FindDataType('s64')).Similar(@A, @B, False, Int64(1)));
end;

// both kinds of text give the same bytes when they are read
procedure TTestDataTypes.CheckFloat(T: TDataType; const B: TDataBytes);
var
  Short: Boolean;
  W: TDataBytes;
  S: string;
begin
  for Short := False to True do
  begin
    ShortFloats := Short;
    S := T.ToText(B, dbDec);
    FillChar(W, SizeOf(W), 0);
    T.FromText(S, dbDec, W);
    if not CompareMem(@W, @B, T.Size) then
      Fail(T.Id + ' ' + BytesToHex(B, T.Size) + ': ' + S + ' gives ' + BytesToHex(W, T.Size));
  end;
end;

procedure TTestDataTypes.TearDown;
begin
  ShortFloats := False;
  inherited TearDown;
end;

procedure TTestDataTypes.FloatText;

  procedure Check(const Id, Hex, Exact, Short: string);
  begin
    ShortFloats := False;
    Both(Id, Hex, Exact);
    ShortFloats := True;
    Both(Id, Hex, Short);
  end;

begin
  Check('float32', '33333340', '2.79999995231628418', '2.8');
  Check('float32', '333333C0', '-2.79999995231628418', '-2.8');
  Check('float64', '6666666666660640', '2.79999999999999982', '2.8');
  Check('float64', '9A9999999999B93F', '0.100000000000000006', '0.1');
  Check('float16', '9A41', '2.80078125', '2.8');
  Check('float64', '000000000000F03F', '1', '1');
  Check('float64', '000000000000F83F', '1.5', '1.5');
  // the limits
  Check('float32', 'FFFF7F7F', '3.4028234663852886E38', '3.4028235E38');
  Check('float32', '01000000', '1.40129846432481707E-45', '1E-45');
  Check('float64', 'FFFFFFFFFFFFEF7F', '1.79769313486231571E308', '1.7976931348623157E308');
  Check('float64', '0100000000000000', '4.94065645841246544E-324', '5E-324');
  Check('float64', '408CB5781DAF1544', '1E20', '1E20');
end;

procedure TTestDataTypes.FloatSpecial;
const
  IDS: array[0..5] of string = ('float16', 'float32', 'float64', 'float80', 'ibm32', 'ibm64');
var
  i: Integer;
  Short: Boolean;
begin
  for Short := False to True do
  begin
    ShortFloats := Short;
    for i := 0 to High(IDS) do
    begin
      Both(IDS[i], StringOfChar('0', FindDataType(IDS[i]).Size * 2), '0');
      Both(IDS[i], StringOfChar('0', FindDataType(IDS[i]).Size * 2 - 2) + '80', '-0');
    end;
    Both('float16', '007C', 'INF');
    Both('float16', '00FC', '-INF');
    Both('float16', '007E', 'NAN');
    Both('float32', '0000807F', 'INF');
    Both('float32', '000080FF', '-INF');
    Both('float32', '0000C07F', 'NAN');
    Both('float64', '000000000000F07F', 'INF');
    Both('float64', '000000000000F0FF', '-INF');
    Both('float64', '000000000000F87F', 'NAN');
    Both('float80', '0000000000000080FF7F', 'INF');
    Both('float80', '00000000000000C0FF7F', 'NAN');
  end;
  // typed in another way
  AssertEquals('7F800000', IntToHex(SingleBits(' inf '), 8));
  // not in ibm numbers
  for i := 4 to 5 do
  begin
    NoBytes(IDS[i], 'INF');
    NoBytes(IDS[i], '-INF');
    NoBytes(IDS[i], 'NAN');
  end;
end;

function TTestDataTypes.SingleBits(const Text: string): LongWord;
begin
  FindDataType('float32').FromText(Text, dbDec, Result);
end;

procedure TTestDataTypes.FloatBytes;
var
  B: TDataBytes;
  D: LongWord;
  Q: QWord;
  T4, T8: TDataType;
  i, E: Integer;
begin
  RandSeed := 47;
  T4 := FindDataType('float32');
  T8 := FindDataType('float64');
  FillChar(B, SizeOf(B), 0);
  // each exponent with the borders of its range and some between
  for E := 0 to $1FF do
    if E and $FF <> $FF then
      for i := 0 to 23 do
      begin
        case i of
          0: D := 0;
          1: D := 1;
          2: D := $7FFFFF;
          3: D := $7FFFFE;
          4: D := $400000;
        else
          D := Random($800000);
        end;
        D := D or (LongWord(E) shl 23);
        Move(D, B, 4);
        CheckFloat(T4, B);
      end;
  FillChar(B, SizeOf(B), 0);
  for E := 0 to $FFF do
    if E and $7FF <> $7FF then
      for i := 0 to 5 do
      begin
        case i of
          0: Q := 0;
          1: Q := 1;
          2: Q := QWord($FFFFFFFFFFFFF);
        else
          Q := (QWord(Random($4000000)) shl 26) or QWord(Random($4000000));
        end;
        Q := Q or (QWord(E) shl 52);
        Move(Q, B, 8);
        CheckFloat(T8, B);
      end;
  // numbers a person would type
  for i := 1 to 5000 do
  begin
    T8.FromText(IntToStr(Random(100000)) + '.' + IntToStr(Random(1000)), dbDec, B);
    CheckFloat(T8, B);
  end;
end;

procedure TTestDataTypes.Half;
begin
  Both('float16', '0000', '0');
  Both('float16', '003C', '1');
  Both('float16', '00C0', '-2');
  Both('float16', '0038', '0.5');
  Both('float16', 'FF7B', '65504');
  AssertEquals('inf', 'INF', FindDataType('float16').ToText(HexToBytes('007C'), dbDec));
  AssertEquals('-inf', '-INF', FindDataType('float16').ToText(HexToBytes('00FC'), dbDec));
  AssertEquals('nan', 'NAN', FindDataType('float16').ToText(HexToBytes('017E'), dbDec));
end;

procedure TTestDataTypes.HalfAll;

  procedure Rounds(const Text, Hex: string);
  var
    B: TDataBytes;
  begin
    FindDataType('float16').FromText(Text, dbDec, B);
    AssertEquals(Text, Hex, BytesToHex(B, 2));
  end;

var
  T: TFloatType;
  W, V: Word;
begin
  T := FindDataType('float16') as TFloatType;
  for W := 0 to $FFFF do
    if (W and $7C00 <> $7C00) or (W and $3FF = 0) then
    begin
      T.SetFloat(T.AsFloat(W), V);
      AssertEquals('every value', W, V);
    end;
  Rounds('65519', 'FF7B');
  Rounds('65520', '007C');
  Rounds('-1E300', '00FC');
  // half way: to the even one
  Rounds('1.00048828125', '003C');
  Rounds('1.00146484375', '023C');
  Rounds('0.000000029', '0000');
  Rounds('0.00000005', '0100');
  // the largest value that is not normalized rounds up to the smallest normal
  Rounds('0.00006102', '0004');
end;

procedure TTestDataTypes.UnixTime;
begin
  Both('unix32', '00000000', '1970-01-01 00:00:00 UTC');
  Both('unix32', '00CA9A3B', '2001-09-09 01:46:40 UTC');
  Both('unix32', 'FFFFFFFF', '1969-12-31 23:59:59 UTC');
  Both('unix32', 'FFFFFF7F', '2038-01-19 03:14:07 UTC');
  Both('unix64', '0000008000000000', '2038-01-19 03:14:08 UTC');
  Both('unix64', '7F41F4FF3A000000', '9999-12-31 23:59:59 UTC');
  Both('unix64', '00096E88F1FFFFFF', '0001-01-01 00:00:00 UTC');
  NoText('unix64', '8041F4FF3A000000');
  NoText('unix64', 'FF086E88F1FFFFFF');
  NoBytes('unix32', '2038-01-19 03:14:08 UTC');
  NoBytes('unix32', '2001-09-09 01:46:40.5 UTC');
end;

procedure TTestDataTypes.FileTime;
begin
  Both('filetime', '0000000000000000', '1601-01-01 00:00:00 UTC');
  Both('filetime', '00803ED5DEB19D01', '1970-01-01 00:00:00 UTC');
  Both('filetime', '01803ED5DEB19D01', '1970-01-01 00:00:00.0000001 UTC');
  Both('filetime', '10A73ED5DEB19D01', '1970-01-01 00:00:00.001 UTC');
  NoText('filetime', 'FFFFFFFFFFFFFFFF');
  NoBytes('filetime', '1600-12-31 23:59:59 UTC');
end;

procedure TTestDataTypes.DosTime;
begin
  Both('dostime', '00002100', '1980-01-01 00:00:00');
  // 2026-12-29 is 5D9D, 23:59:58 is BF7D
  Both('dostime', '7DBF9D5D', '2026-12-29 23:59:58');
  Both('dostime', '7DBF9FFF', '2107-12-31 23:59:58');
  NoText('dostime', '00000000');
  NoText('dostime', 'FFFFFFFF');
  NoText('dostime', '00005E5C'); // 2026-02-30
  NoBytes('dostime', '2026-12-29 23:59:59');
  NoBytes('dostime', '1979-12-31 00:00:00');
end;

procedure TTestDataTypes.OleDate;
begin
  Both('oledate', '0000000000000000', '1899-12-30 00:00:00');
  Both('oledate', '000000000000F03F', '1899-12-31 00:00:00');
  Both('oledate', '000000000000F4BF', '1899-12-29 06:00:00'); // -1.25
  Both('oledate', '000000008087C340', '1927-05-17 00:00:00'); // 9999
  NoText('oledate', '000000000000F07F');
  NoText('oledate', '000000000000F87F');
  NoText('oledate', '0000000041924641');
  NoBytes('oledate', '0099-12-31 00:00:00');
end;

procedure TTestDataTypes.Guid;
begin
  Both('guid', '33221100554477668899AABBCCDDEEFF', '{00112233-4455-6677-8899-AABBCCDDEEFF}');
  NoBytes('guid', '{00112233-4455-6677-8899-AABBCCDDEEF}');
  NoBytes('guid', '{00112233-4455-6677-8899-AABBCCDDEEFG}');
end;

procedure TTestDataTypes.GuidOrder;
var
  B: TDataBytes;
begin
  // big endian: the bytes as they are written
  B := HexToBytes('00112233445566778899AABBCCDDEEFF');
  FindDataType('guid').ChangeOrder(B);
  AssertEquals('{00112233-4455-6677-8899-AABBCCDDEEFF}', FindDataType('guid').ToText(B, dbDec));
  // without braces, in lower case
  FindDataType('guid').FromText('00112233-4455-6677-8899-aabbccddeeff', dbDec, B);
  AssertEquals('33221100554477668899AABBCCDDEEFF', BytesToHex(B, 16));
end;

procedure TTestDataTypes.TimeTexts;

  procedure Same(const Id, Text, Full: string);
  var
    B: TDataBytes;
  begin
    FindDataType(Id).FromText(Text, dbDec, B);
    AssertEquals(Text, Full, FindDataType(Id).ToText(B, dbDec));
  end;

begin
  Same('unix32', '2026-12-29', '2026-12-29 00:00:00 UTC');
  Same('unix32', '2026-12-29 10:11', '2026-12-29 10:11:00 UTC');
  Same('unix32', '2026-12-29T10:11:12Z', '2026-12-29 10:11:12 UTC');
  Same('unix32', ' 2026-12-29 10:11:12 utc ', '2026-12-29 10:11:12 UTC');
  Same('filetime', '2026-12-29 10:11:12.25', '2026-12-29 10:11:12.250 UTC');
  Same('oledate', '2026-12-29 10:11:12.345', '2026-12-29 10:11:12.345');
  NoBytes('unix32', '');
  NoBytes('unix32', '2026-02-29');
  NoBytes('unix32', '2026-13-01');
  NoBytes('unix32', '2026-12-29 24:00');
  NoBytes('unix32', '2026-12-29 10');
  NoBytes('unix32', '2026-12-29 10:11:12 MEZ');
  NoBytes('filetime', '2026-12-29 10:11:12.');
  NoBytes('filetime', '2026-12-29 10:11:12.12345678');
  // these have no zone
  NoBytes('dostime', '2026-12-29 10:11:12 UTC');
end;

procedure TTestDataTypes.Integer128;
const
  ONES = 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF';
  LOWEST = '00000000000000000000000000000080';
  HIGHEST = 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF7F';
var
  T: TDataType;
  B: TDataBytes;
begin
  Both('u128', '00000000000000000000000000000000', '0');
  Both('u128', '00000000000000000100000000000000', '18446744073709551616');
  Both('u128', ONES, '340282366920938463463374607431768211455');
  Both('u128', LOWEST, '170141183460469231731687303715884105728');
  Both('s128', ONES, '-1');
  Both('s128', LOWEST, '-170141183460469231731687303715884105728');
  Both('s128', HIGHEST, '170141183460469231731687303715884105727');
  NoBytes('u128', '340282366920938463463374607431768211456');
  NoBytes('s128', '170141183460469231731687303715884105728');
  NoBytes('s128', '-170141183460469231731687303715884105729');
  NoBytes('u128', '');
  NoBytes('u128', '-');
  NoBytes('u128', '--1');
  NoBytes('u128', '12A');
  T := FindDataType('s128');
  AssertEquals('hex', 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFE', T.ToText(HexToBytes('FE' + Copy(ONES, 3, 30)), dbHex));
  AssertEquals('octal', StringOfChar('0', 42) + '7', T.ToText(HexToBytes('07' + StringOfChar('0', 30)), dbOct));
  T.FromText('ffffffffffffffffffffffffffffffff', dbHex, B);
  AssertEquals(ONES, BytesToHex(B, 16));
  T.FromText('$1F', dbDec, B);
  AssertEquals('1F' + StringOfChar('0', 30), BytesToHex(B, 16));
  T.FromText('17', dbOct, B);
  AssertEquals('0F' + StringOfChar('0', 30), BytesToHex(B, 16));
  FindDataType('u128').FromText('-1', dbDec, B);
  AssertEquals('as the smaller types', ONES, BytesToHex(B, 16));
end;

// the parts are low, middle, high, flags
procedure TTestDataTypes.Decimal;
var
  B: TDataBytes;
begin
  Both('decimal', '01000000000000000000000000000000', '1');
  Both('decimal', '96000000000000000000000000000200', '1.50');
  Both('decimal', '0F000000000000000000000000000180', '-1.5');
  Both('decimal', '00000000000000000000000000000200', '0.00');
  Both('decimal', '05000000000000000000000000001C00', '0.0000000000000000000000000005');
  Both('decimal', 'FFFFFFFFFFFFFFFFFFFFFFFF00000000', '79228162514264337593543950335');
  Both('decimal', 'FFFFFFFFFFFFFFFFFFFFFFFF00001C80', '-7.9228162514264337593543950335');
  Both('oledecimal', '00000280030000000100000002000000', '-553402322297185894.41');
  NoText('decimal', '010000000000000000000000' + '00001D00');
  NoText('decimal', '010000000000000000000000' + '01000000');
  NoBytes('decimal', '79228162514264337593543950336');
  NoBytes('decimal', '0.00000000000000000000000000005');
  NoBytes('decimal', '1E29');
  NoBytes('decimal', '');
  NoBytes('decimal', '1.5x');
  FindDataType('decimal').FromText('1E3', dbDec, B);
  AssertEquals('1000', FindDataType('decimal').ToText(B, dbDec));
  FindDataType('decimal').FromText('15E-1', dbDec, B);
  AssertEquals('1.5', FindDataType('decimal').ToText(B, dbDec));
end;

procedure TTestDataTypes.DecimalOrder;
var
  B: TDataBytes;
begin
  B := HexToBytes('00000096000000000000000000020000');
  FindDataType('decimal').ChangeOrder(B);
  AssertEquals('1.50', FindDataType('decimal').ToText(B, dbDec));
  B := HexToBytes('00020000000000000000000000000096');
  FindDataType('oledecimal').ChangeOrder(B);
  AssertEquals('1.50', FindDataType('oledecimal').ToText(B, dbDec));
end;

procedure TTestDataTypes.Bcd;
var
  A, B: TDataBytes;
begin
  Both('bcd8', '59', '59');
  Both('bcd8', '07', '7');
  Both('bcd16', '2620', '2026');
  Both('bcd32', '78563412', '12345678');
  Both('bcd64', '9999999999999999', '9999999999999999');
  Both('bcd80', '21436587092143658700', '87654321' + '0987654321');
  Both('bcd80', '01000000000000000080', '-1');
  Both('bcd80', '00000000000000000080', '-0');
  NoText('bcd8', '1A');
  NoText('bcd8', 'A1');
  // what the processor stores for a value that does not fit
  NoText('bcd80', '000000000000000C0FFF');
  NoBytes('bcd8', '100');
  NoBytes('bcd8', '-1');
  NoBytes('bcd8', '$10');
  NoBytes('bcd80', '1000000000000000000');
  NoBytes('bcd80', '');
  A := HexToBytes('1000');
  B := HexToBytes('0900');
  AssertTrue('similar as numbers', TNumberType(FindDataType('bcd16')).Similar(@A, @B, False, Int64(1)));
  B := HexToBytes('0800');
  AssertFalse(TNumberType(FindDataType('bcd16')).Similar(@A, @B, False, Int64(1)));
end;

procedure TTestDataTypes.Quad;
begin
  Both('float128', '00000000000000000000000000000000', '0');
  Both('float128', '00000000000000000000000000000080', '-0');
  Both('float128', '0000000000000000000000000000FF3F', '1');
  Both('float128', '00000000000000000000000000000040', '2');
  Both('float128', '0000000000000000000000000000FFBF', '-1');
  Both('float128', '9A99999999999999999999999999FB3F', '0.1');
  Both('float128', '0000000000000000000000000000FF7F', 'INF');
  Both('float128', '0000000000000000000000000000FFFF', '-INF');
  Both('float128', '0000000000000000000000000080FF7F', 'NAN');
  NoBytes('float128', '');
  NoBytes('float128', '1.5x');
  NoBytes('float128', '1E');
end;

// the bytes were computed with fractions in another program
procedure TTestDataTypes.QuadExact;
const
  VALUES: array[0..75, 0..1] of string = (
    ('1', '0000000000000000000000000000FF3F'),
    ('-2', '000000000000000000000000000000C0'),
    ('0.1', '9A99999999999999999999999999FB3F'),
    ('3.1415926535897932384626433832795028841971', 'B80117C58C896984D14244B51F920040'),
    ('1E4932', '754BD0E337D099EDFDB8526559AEFE7F'),
    ('1.189731495357231765085759326628007016E4932', 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFE7F'),
    ('1.2E4932', '0000000000000000000000000000FF7F'),
    ('3.3621031431120935062626778173217526E-4932', '00000000000000000000000000000100'),
    ('6.4751751194380251109244389582276466E-4966', '01000000000000000000000000000000'),
    ('3E-4966', '00000000000000000000000000000000'),
    ('1E-4966', '00000000000000000000000000000000'),
    ('9.99999999999999999999999999999999999E3', '00000000000000000000000080380C40'),
    ('5192296858534827628530496329220097', '01000000000000000000000000006F40'),
    ('10384593717069655257060992658440193', '00000000000000000000000000007040'),
    ('10384593717069655257060992658440195', '02000000000000000000000000007040'),
    ('123456789012345678901234567890.5', '0080D20A3F4EEEE073C3F60FE98E5F40'),
    ('-3.11208962012932158672577616E-3423', '7A9C8472F3973E9127EE3A7395999593'),
    ('9.12094788948184E15', '000000000000008043BD57A13B033440'),
    ('-9.4421703276944032509908319267E40', '16E522C3AD6A5221F5F892FE7A1587C0'),
    ('7.3622E-35', 'BD3CA6F4B98346F05E06DC1271878D3F'),
    ('-3.93088678617608013050107048743117248E-17', 'F860840BE069C5E3A921A6708F6AC8BF'),
    ('-9.73972E-1591', '24BDDA0325AA55FA193F0FEEAA115DAB'),
    ('7.357158154645985813552E-9', '646E62A91F7C97B1F448B97E94F9E33F'),
    ('-5.7574952602773908136670720002355718E17', '28C5D379217857F2E79E2E495EFF39C0'),
    ('-7.46201568511E3046', '02793089EED9E2287CE4770B2C6888E7'),
    ('-2.465466935965202590931055791133802956E3172', 'CDAEBA0A15491B4BFC2A05C4985F29E9'),
    ('-2.803634785944502825E-3971', 'B67BBB5BDD5E5EC66B73B32E7114798C'),
    ('8.7116595950230235986E-4596', '4B04811C358B0B6F5876939B95745E04'),
    ('-2.46647025246299752446144147858176E-909', '945DDDC86D82ECE37EA4CECC429734B4'),
    ('-8.174447E1615', 'A91ECA138FC7A400DF6AF0AFD8ECF6D4'),
    ('7.505693228200081016915523272432971072E-11', 'A36DE7D72E14E831260ED3971A4ADD3F'),
    ('-4.6569093617525713319311583309662664733223402E-661', '38E00BFFA668ED19A4CB26DCAC576DB7'),
    ('-7.52938480814468249406168800015378157E-24', '692827DC1DED9296F1C0576A4723B2BF'),
    ('-9.60987119983344850731263011E2924', 'B4B0E3861483A443AB93B178487FF3E5'),
    ('-2.22842528558129E-26', '17421784A563148C2C46069662B9A9BF'),
    ('-3.34552104769518780613935259625929210E38', '75004308D0DA187956C986C860F77EC0'),
    ('6.498850363725861301027467227642798933796E21', '9C153B9C77232B1F7A6C95AA4D604740'),
    ('-6.23265754915447286E26', '000000000EE40DDB034C23D4C60158C0'),
    ('9.656661478291936639434347E3687', 'CE94F937456940EDE81FE6B1412ADA6F'),
    ('2.760141202288251699151640696080504932828136518E3271', '6EDE444E2D0F0AA3D308BB07EC67726A'),
    ('4.7218091192632471E-1690', '1B315B16E1FB4B579D5497EA3022132A'),
    ('-1.35E20', '00000000000000006F512F1660D441C0'),
    ('6.77209031104592442811655790287E-30', '196FC6C9EE44884E12171068B5129E3F'),
    ('-4.9038939798308903110763E4', '9A71A9DB9EFD6126733E2DE11D7F0EC0'),
    ('4.8036423500138359058343335967166E-3544', '2B52F925D47AB6F0ED63983B81460412'),
    ('-2.545625652E4714', '1CA54025BDEA36B7F45D1B3165E32BFD'),
    ('3.7307345004324633896518423766556942414038E4', 'E7085C66D03FF38F2668A4B076230E40'),
    ('-2.4504924353140345787997869001604117E-16', '062702B8D78B8727795059C5851ACBBF'),
    ('-5.423204078328011149822079184141644E3953', '3F20400CD08D179F9EEB7B86BC034DF3'),
    ('1.75813870753604069999826E-24', 'BA3649C4625580C20101B40C0F10B03F'),
    ('1.48214666258991522791830395794E-21', 'F05087599560E4BD5FD5298BF3BFB93F'),
    ('-2.689003649500709319405174254860186058E4135', '3F973E7B87C2DF62B7938D61F483A8F5'),
    ('2.368085897697366676684910133607394452E-3364', '57D757FCBF11D7637F9309C651365914'),
    ('2.95026512033317930510226020032E2446', '1F566291D14C93071CFDB786ECFEBD5F'),
    ('4.594644163423504803847185790523779050077214591E1463', '1F89C5E130996B95418B82972B22FD52'),
    ('-4.2423389089560091974734905004E-21', 'B938289EA305BFAC454FC8C48A40BBBF'),
    ('-3.154693314430871064179589441637E10', 'DDEA0BC3319C47EAC113E6FF15D621C0'),
    ('4.58868211393E1651', 'BC8C961F3E79D108A995E94944A06D55'),
    ('-6.437596445288179566366E572', 'EF6A2999E800813F1B537955E5C66DC7'),
    ('-1.4420887440460510554093729E-3588', 'C930C6F8263FB2CFCB34B676BE5D7091'),
    ('-3.149367390864052834E-728', '6F826B2CBC46D922402E0E3F4D398EB6'),
    ('-9.951325373679505178950289219504760093E-5', 'F645B9A51116DFC0D27DE68A63A1F1BF'),
    ('-2.19405658410954694E-29', '3A9D2CA0F23DD1CA1EFE5BEE01BD9FBF'),
    ('4.34662E-25', 'A5660F1D74E4A7E8B93F72F10A0DAE3F'),
    ('-9.331594316477299623590507176E39', '9796A06B1100B6C4CAA613FBC4B683C0'),
    ('4.21669330E-7', 'AE6BED59DFFE92F1A4D83595C3C4E93F'),
    ('-5.50431844760897912135762772717496993895793E17', 'E37F355756B0085E52022DB6E1E839C0'),
    ('-1.2211607668425536E-38', 'FABE5FDADC320F8F2D76DEFCF10981BF'),
    ('4.54488514379863505360385354677E-11', '4A8378A6A49C2955595D17B7C58FDC3F'),
    ('3.20088464395747196792498211E-3807', 'AC00F78DC86207471F168ED108129A0E'),
    ('-1.697541E3324', 'B8CB08636E07A618A316DF2638CE21EB'),
    ('5.470E-2384', 'F19FC7F25740B2CF28B988EC30F71121'),
    ('-5.391136406317426903557545E-4401', 'DE4ACC8C98D84EC784C8EC65D18AE586'),
    ('-3.5E-3591', '0534D0A5E3076D868FC052489BB26791'),
    ('-4.1636635964108843E-7', 'B75970C5529C12245184D8E911BFE9BF'),
    ('-1.47079564391486792933715263E40', '5BD8E468FEFFFC61DE44FB4AC85984C0'));
var
  T: TDataType;
  A, B: TDataBytes;
  i: Integer;
begin
  T := FindDataType('float128');
  for i := 0 to High(VALUES) do
  begin
    T.FromText(VALUES[i, 0], dbDec, B);
    AssertEquals(VALUES[i, 0], VALUES[i, 1], BytesToHex(B, 16));
    // its own text gives the same bytes
    T.FromText(T.ToText(B, dbDec), dbDec, A);
    AssertEquals(VALUES[i, 0] + ' -> ' + T.ToText(B, dbDec), VALUES[i, 1], BytesToHex(A, 16));
  end;
end;

procedure TTestDataTypes.RoundTrip;
var
  T: TDataType;
  A, B: TDataBytes;
  i, j: Integer;
begin
  RandSeed := 3;
  for i := 0 to DataTypeCount - 1 do
  begin
    T := DataTypes(i);
    for j := 1 to 1000 do
    begin
      // numbers with thousands of digits take their time
      if (T.Id = 'float128') and (j > 100) then
        Break;
      A := RandomBytes;
      // twice changed is unchanged
      B := A;
      T.ChangeOrder(B);
      T.ChangeOrder(B);
      AssertEquals(T.Id + ' order', BytesToHex(A, T.Size), BytesToHex(B, T.Size));
      // a double and the character sets hold more than the text shows
      if (T is TTimeType) and (T.Id <> 'oledate') or (T is TIntegerType) or (T is TWideIntType) or
        (T.Id = 'guid') or (T.Id = 'float128') and (T.ToText(A, dbDec) <> 'NAN') or
        (Pos('bcd', T.Id) = 1) and (T.Size < 10) or (Pos('decimal', T.Id) > 0) then
        if T.Valid(A) then
        begin
          T.FromText(T.ToText(A, dbDec), dbDec, B);
          AssertEquals(T.Id + ' ' + T.ToText(A, dbDec), BytesToHex(A, T.Size), BytesToHex(B, T.Size));
        end;
    end;
  end;
end;

initialization
  RegisterTest(TTestDataTypes);

end.
