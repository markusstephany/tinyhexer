(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ numbers and sizes as typed by the user: radix prefixes and suffixes,
  KB/MB/GB sizes, hex strings }
unit tcNumbers;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpcunit, testregistry;

type
  TTestNumbers = class(TTestCase)
  published
    procedure RadixPrefixes;
    procedure RadixLimits;
    procedure IntToRadix;
    procedure Radix32Wrappers;
    procedure ByteOrder;
    procedure StreamParts;
    procedure NumberTexts;
    procedure CalcParse;
    procedure ByteSizes;
    procedure ByteSizesInvalid;
    procedure IconNames;
    procedure FileIcons;
    procedure FilePositions;
    procedure FileParts;
    procedure HexStrings;
    procedure HexStringsInvalid;
  end;

implementation

uses
  Graphics, THHexEditor, uDataConv, THBytes, THStreamIO, uUtils, uStrings;

procedure TTestNumbers.RadixPrefixes;
begin
  AssertEquals('0x', 16, CheckRadixToInt64('0x10'));
  AssertEquals('$', 255, CheckRadixToInt64('$FF'));
  AssertEquals('h', 16, CheckRadixToInt64('10h'));
  AssertEquals('o suffix', 15, CheckRadixToInt64('17o'));
  AssertEquals('o prefix', 15, CheckRadixToInt64('o17'));
  AssertEquals('% suffix', 5, CheckRadixToInt64('101%'));
  AssertEquals('% prefix', 5, CheckRadixToInt64('%101'));
  AssertEquals('decimal', 123, CheckRadixToInt64('123'));
  AssertEquals('negative', -5, CheckRadixToInt64('-5'));
end;

procedure TTestNumbers.RadixLimits;
begin
  AssertEquals('4 GB', Int64(4294967296), CheckRadixToInt64('0x100000000'));
  AssertEquals('max', High(Int64), CheckRadixToInt64('0x7FFFFFFFFFFFFFFF'));
  AssertEquals('32 bit', 2147483647, CheckRadixToInt('0x7FFFFFFF'));
end;

procedure TTestNumbers.IntToRadix;
begin
  AssertEquals('hex', 'FF', UpperCase(IntToRadix64(255, 16)));
  AssertEquals('hex 64', '100000000', IntToRadix64(Int64(4294967296), 16));
  AssertEquals('binary', '101', IntToRadix64(5, 2));
  AssertEquals('length', '00FF', UpperCase(IntToRadixLen64(255, 16, 4)));
end;

procedure TTestNumbers.Radix32Wrappers;
var
  Raised: Boolean;
begin
  // the 32 bit functions wrap the 64 bit ones
  AssertEquals('minus one', 'FFFFFFFF', THHexEditor.IntToRadix(-1, 16));
  AssertEquals('binary', '11111111', THHexEditor.IntToRadix(255, 2));
  AssertEquals('length', '000A', IntToRadixLen(10, 16, 4));
  AssertEquals('wrap', -1, RadixToInt('FFFFFFFF', 16));
  AssertEquals('octal', 493, RadixToInt('755', 8));
  AssertEquals('hex wrap', -1, CheckRadixToInt('$FFFFFFFF'));
  AssertEquals('0x', 16, CheckRadixToInt('0x10'));
  AssertEquals('suffix', 5, CheckRadixToInt('101%'));
  AssertEquals('negative', -5, CheckRadixToInt('-5'));
  // a radix keeps the lower 32 bits
  AssertEquals('long hex', $7FFFFFFF, CheckRadixToInt('$FFFFFFFF7FFFFFFF'));
  // a decimal number goes through StrToInt
  AssertEquals('decimal as StrToInt', StrToInt('3000000000'), CheckRadixToInt('3000000000'));
  Raised := False;
  try
    CheckRadixToInt('12x');
  except
    on EConvertError do
      Raised := True;
  end;
  AssertTrue('invalid decimal', Raised);
end;

procedure TTestNumbers.ByteOrder;
var
  A: array[0..4] of Byte;
  B: array[0..4] of Byte;
  W: Word;
  D: Cardinal;
  Q: QWord;
begin
  // one place for the byte order: in place, even and odd length, and a copy
  A[0] := 1; A[1] := 2; A[2] := 3; A[3] := 4; A[4] := 5;
  ReverseBytes(A, A, 4);
  AssertEquals('in place', '4,3,2,1,5', Format('%d,%d,%d,%d,%d', [A[0], A[1], A[2], A[3], A[4]]));
  ReverseBytes(A, A, 5);
  AssertEquals('odd', '5,1,2,3,4', Format('%d,%d,%d,%d,%d', [A[0], A[1], A[2], A[3], A[4]]));
  ReverseBytes(A, B, 3);
  AssertEquals('copy', '2,1,5', Format('%d,%d,%d', [B[0], B[1], B[2]]));
  AssertEquals('source kept', 5, A[0]);
  W := $1234;
  Swap2(W, W);
  AssertEquals('word', $3412, W);
  D := $11223344;
  Swap4(D, D);
  AssertEquals('dword', $44332211, D);
  Q := QWord($0102030405060708);
  Swap8(Q, Q);
  AssertTrue('qword', Q = QWord($0807060504030201));
end;

type
  // records the counts it is asked for, without touching the buffer
  TCountingStream = class(TStream)
  public
    Counts: string;
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
  end;

function TCountingStream.Read(var Buffer; Count: Longint): Longint;
begin
  Counts := Counts + IntToStr(Count) + ' ';
  Result := Count;
end;

function TCountingStream.Write(const Buffer; Count: Longint): Longint;
begin
  Counts := Counts + IntToStr(Count) + ' ';
  Result := Count;
end;

procedure TTestNumbers.StreamParts;
var
  S: TCountingStream;
  Dummy: Byte;
begin
  // blocks above 2 GB in parts of 1 GB, one implementation for all
  S := TCountingStream.Create;
  try
    StreamWriteBuffer(S, Dummy, Int64(3) shl 30 + 5);
    AssertEquals('write', '1073741824 1073741824 1073741824 5 ', S.Counts);
    S.Counts := '';
    StreamReadBuffer(S, Dummy, 7);
    AssertEquals('read small', '7 ', S.Counts);
    S.Counts := '';
    StreamReadBuffer(S, Dummy, 0);
    AssertEquals('nothing', '', S.Counts);
  finally
    S.Free;
  end;
end;

procedure TTestNumbers.NumberTexts;
var
  Old: TNumberFormat;
begin
  // one rule for numbers as text
  AssertEquals('hex 0', '0x00', Offset2String(nfHex, 0));
  AssertEquals('hex 15', '0x0F', Offset2String(nfHex, 15));
  AssertEquals('hex 256', '0x0100', Offset2String(nfHex, 256));
  AssertEquals('hex $123', '0x0123', Offset2String(nfHex, $123));
  AssertEquals('hex -1', '0xFFFFFFFFFFFFFFFF', Offset2String(nfHex, -1));
  AssertEquals('hex max', '0x7FFFFFFFFFFFFFFF', Offset2String(nfHex, High(Int64)));
  AssertEquals('oct 0', '0', Offset2String(nfOct, 0));
  AssertEquals('oct 8', 'o10', Offset2String(nfOct, 8));
  AssertEquals('oct -1', 'o1777777777777777777777', Offset2String(nfOct, -1));
  AssertEquals('dec -1', '-1', Offset2String(nfDec, -1));
  AssertEquals('dec min', '-9223372036854775808', Offset2String(nfDec, Low(Int64)));
  AssertEquals('none', '', Offset2String(nfNone, 5));
  // positions before the start have a sign
  AssertEquals('position hex -1', '-0x01', Position2String(nfHex, -1));
  AssertEquals('position hex 256', '0x0100', Position2String(nfHex, 256));
  AssertEquals('position oct -8', '-o10', Position2String(nfOct, -8));
  AssertEquals('position dec -1', '-1', Position2String(nfDec, -1));
  AssertEquals('position none', '', Position2String(nfNone, -1));
  AssertEquals('width', '  0x0F', Offset2String(nfHex, 15, 6));
  Old := Number_Format;
  try
    Number_Format := nfHex;
    AssertEquals('number hex', '0x0100', Number2String(256));
    Number_Format := nfDec;
    AssertEquals('number dec', '-256', Number2String(-256));
    Number_Format := nfOct;
    AssertEquals('number oct', 'o10', Number2String(8));
    Number_Format := nfNone;
    AssertEquals('number none is hex', '0x05', Number2String(5));
  finally
    Number_Format := Old;
  end;
end;

procedure TTestNumbers.CalcParse;
var
  V: Int64;
begin
  // the calculator's parser
  V := 7;
  AssertFalse('empty', AToU64('', 10, V));
  AssertFalse('minus only', AToU64('-', 10, V));
  AssertTrue('trim', AToU64(' 12 ', 10, V));
  AssertEquals('trim value', 12, V);
  AssertTrue('max hex', AToU64('FFFFFFFFFFFFFFFF', 16, V));
  AssertEquals('max hex value', -1, V);
  AssertFalse('above max hex', AToU64('10000000000000000', 16, V));
  AssertTrue('max dec', AToU64('18446744073709551615', 10, V));
  AssertEquals('max dec value', -1, V);
  AssertFalse('above max dec', AToU64('18446744073709551616', 10, V));
  AssertTrue('64 ones', AToU64(StringOfChar('1', 64), 2, V));
  AssertEquals('64 ones value', -1, V);
  AssertFalse('65 bits', AToU64('1' + StringOfChar('0', 64), 2, V));
  AssertFalse('bad digit', AToU64('G', 16, V));
  AssertTrue('radix 36', AToU64('z', 36, V));
  AssertEquals('radix 36 value', 35, V);
  AssertTrue('negative', AToU64('-5', 10, V));
  AssertEquals('negative value', -5, V);
  AssertFalse('plus', AToU64('+5', 10, V));
  AssertTrue('4 GB', AToU64('100000000', 16, V));
  AssertEquals('4 GB value', Int64(4294967296), V);
  AssertTrue('carry', AToU64('4294967296', 10, V));
  AssertEquals('carry value', Int64(4294967296), V);
end;

procedure TTestNumbers.ByteSizes;
begin
  AssertEquals('plain', 1024, ParseByteString('1024'));
  AssertEquals('K', 2048, ParseByteString('2K'));
  AssertEquals('MB', 2097152, ParseByteString('2 MB'));
  // New advanced made -2 of 4 GB with 32-bit parsing
  AssertEquals('4G', Int64(4294967296), ParseByteString('4G'));
  AssertEquals('5 GB', Int64(5368709120), ParseByteString('5 GB'));
  AssertEquals('hex', 4096, ParseByteString('0x1000'));
  // these were 0, KB was cut out of KBYTE and KI out of KILO
  AssertEquals('KByte', 1024, ParseByteString('1 KByte'));
  AssertEquals('MBytes', 3145728, ParseByteString('3 MBytes'));
  AssertEquals('Gbyte', 1073741824, ParseByteString('1 Gbyte'));
  AssertEquals('kilobytes', 2048, ParseByteString('2 kilobytes'));
  AssertEquals('KiB', 1024, ParseByteString('1 KiB'));
  AssertEquals('MiB', 1048576, ParseByteString('1MiB'));
  AssertEquals('megabyte', 8388608, ParseByteString('8 MEGABYTE'));
  AssertEquals('meg', 1048576, ParseByteString('1 meg'));
  AssertEquals('gig', 1073741824, ParseByteString('1 gig'));
  AssertEquals('bytes', 512, ParseByteString('512 bytes'));
  AssertEquals('hex bytes', 27, ParseByteString('0x1B bytes'));
  AssertEquals('hex K', 27648, ParseByteString('0x1B KB'));
  AssertEquals('fraction', 1536, ParseByteString('1' + FormatSettings.DecimalSeparator + '5 KByte'));
end;

procedure TTestNumbers.FilePositions;

  function Position(const S: string): string;
  begin
    try
      Result := IntToStr(FilePosition(S, 10));
    except
      Result := 'error';
    end;
  end;

begin
  AssertEquals('4', Position('4'));
  AssertEquals('16', Position('0x10'));
  AssertEquals('from the end', '8', Position('>2'));
  AssertEquals('the beginning', '0', Position('>10'));
  // these wrote over the beginning of the file
  AssertEquals('before it', 'error', Position('>11'));
  AssertEquals('error', Position('-3'));
  AssertEquals('error', Position('x'));
end;

procedure TTestNumbers.FileParts;

  function Part(const AStart, AEnd: string): string;
  var
    Start, Count: Int64;
  begin
    try
      FilePart(AStart, AEnd, 10, Start, Count);
      Result := Format('%d %d', [Start, Count]);
    except
      Result := 'error';
    end;
  end;

begin
  AssertEquals('last byte included', '4 3', Part('4', '6'));
  AssertEquals('number of bytes', '4 3', Part('4', '+3'));
  AssertEquals('end from the end', '0 8', Part('0', '>2'));
  AssertEquals('both from the end', '7 3', Part('>3', '>0'));
  AssertEquals('all', '0 10', Part('0', '+10'));
  // no bytes: the whole file was inserted
  AssertEquals('error', Part('4', '+0'));
  AssertEquals('error', Part('4', '3'));
  AssertEquals('end before start', 'error', Part('4', '2'));
  AssertEquals('too many', 'error', Part('4', '+7'));
  AssertEquals('too many', 'error', Part('4', '+9223372036854775807'));
  AssertEquals('start before the file', 'error', Part('>11', '+1'));
end;

procedure TTestNumbers.ByteSizesInvalid;
var
  v: Int64;
begin
  AssertFalse('text', TryParseByteString('abc', v));
  AssertTrue('valid', TryParseByteString('1K', v));
  AssertEquals('valid value', 1024, v);
  AssertFalse('only a unit', TryParseByteString('KB', v));
  AssertFalse('nothing', TryParseByteString('', v));
  AssertFalse('too large', TryParseByteString('9999999999999 GB', v));
  AssertEquals('stays', 1024, v);
end;

procedure TTestNumbers.HexStrings;
var
  s: string;
begin
  AssertEquals('count', 2, StrHex2Bin_Check('41 42', s, False, False));
  AssertEquals('bytes', 'AB', s);
  AssertEquals('to hex', '4142', StrBin2Hex('AB', False));
  AssertEquals('swapped', '1424', StrBin2Hex('AB', True));
end;

procedure TTestNumbers.HexStringsInvalid;
var
  s, Odds: string;
  Raised, Empty: Boolean;
begin
  Raised := False;
  try
    StrHex2Bin_Check('4G', s, False, False);
  except
    Raised := True;
  end;
  AssertTrue('invalid character', Raised);
  for Odds in TStringArray.Create('010', '4', '41 42 4', '4 1 4') do
    for Empty := False to True do
      try
        StrHex2Bin_Check(Odds, s, False, Empty);
        Fail('odd number of digits accepted: ' + Odds);
      except
        on E: Exception do
          if E is EAssertionFailedError then
            raise
          else
            AssertEquals(Format(STR_ERR_INVALID_HEX, [Odds]), E.Message);
      end;
  AssertEquals('digits in pairs or not', 2, StrHex2Bin_Check('4 14 2', s, False, False));
  AssertEquals('AB', s);
  Raised := False;
  try
    StrHex2Bin_Check('', s, False, False);
  except
    Raised := True;
  end;
  AssertTrue('empty', Raised);
  AssertEquals('empty allowed', 0, StrHex2Bin_Check('', s, False, True));
end;

procedure TTestNumbers.IconNames;

  procedure Check(const S, FileName: string; Index: Integer);
  var
    F: string;
    i: Integer;
  begin
    SplitIconName(S, F, i);
    AssertEquals(S, FileName, F);
    AssertEquals(S, Index, i);
  end;

begin
  Check('', '', 0);
  Check('c:\x.exe', 'c:\x.exe', 0);
  Check('c:\x.exe,3', 'c:\x.exe', 3);
  Check('c:\x.dll,-5', 'c:\x.dll', -5);
  Check('c:\a, b\x.exe,3', 'c:\a, b\x.exe', 3);
  Check('c:\a, b\x.exe', 'c:\a, b\x.exe', 0);
  Check('internal,30', 'internal', 30);
end;

procedure TTestNumbers.FileIcons;
var
  Bmp: TBitmap;
  Dir: string;
  M: TMemoryStream;
begin
  Bmp := TBitmap.Create;
  M := TMemoryStream.Create;
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'th a, b\';
  try
    AssertTrue('shell32', LoadFileIcon('shell32.dll,3', Bmp) and (Bmp.Width > 0));
    AssertFalse('no such icon', LoadFileIcon('shell32.dll,99999', Bmp));
    AssertEquals('empty', 0, Bmp.Width);
    AssertFalse('no file', LoadFileIcon('c:\th_none\x.exe', Bmp) or LoadFileIcon('', Bmp));
    ForceDirectories(Dir);
    M.LoadFromFile(ParamStr(0));
    M.SaveToFile(Dir + 'x.exe');
    AssertEquals('comma in the path', LoadFileIcon(ParamStr(0) + ',0', Bmp), LoadFileIcon(Dir + 'x.exe,0', Bmp));
    AssertTrue('thunit has an icon', Bmp.Width > 0);
  finally
    M.Free;
    Bmp.Free;
    DeleteFile(Dir + 'x.exe');
    RemoveDir(Dir);
  end;
end;

initialization
  RegisterTest(TTestNumbers);
end.
