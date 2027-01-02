(*
  Tiny Hexer - unit tests: lines of the status window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcInfoKinds;

{$mode delphi}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, uInfoKinds, uDataConv, THDataTypes, THWideTypes;

type
  TTestInfoKinds = class(TTestCase)
  published
    procedure Files;
    procedure InList;
    procedure Properties;
    procedure Captions;
    procedure WideNumbers;
    procedure Numbers;
  end;

implementation

procedure TTestInfoKinds.Files;
var
  Infos, Back: TInfoRecords;
  F: string;
  i: Integer;
begin
  F := GetTempDir + 'th_infos.thinfos';
  SetLength(Infos, InfoKindCount);
  for i := 0 to High(Infos) do
    Infos[i] := InfoRecord(InfoKinds(i), Odd(i), TInfoFormat(i mod 4));
  try
    SaveInfoRecords(Infos, F);
    Back := LoadInfoRecords(F);
    AssertEquals(Length(Infos), Length(Back));
    for i := 0 to High(Infos) do
      AssertTrue(InfoKinds(i).Id, (Back[i].Kind = Infos[i].Kind) and
        (Back[i].BigEndian = Infos[i].BigEndian) and (Back[i].NumberFormat = Infos[i].NumberFormat));
  finally
    DeleteFile(F);
  end;
end;

procedure TTestInfoKinds.InList;
var
  Info: TInfoRecord;
  i: Integer;
begin
  for i := 0 to InfoKindCount - 1 do
  begin
    Info := UnpackInfo(PackInfo(InfoRecord(InfoKinds(i), Odd(i), ifOct)));
    AssertTrue(InfoKinds(i).Id, (Info.Kind = InfoKinds(i)) and (Info.BigEndian = Odd(i)) and
      (Info.NumberFormat = ifOct));
  end;
end;

procedure TTestInfoKinds.Properties;
begin
  AssertFalse('one byte', FindInfoKind('u8').HasOrder);
  AssertTrue(FindInfoKind('guid').HasOrder);
  AssertTrue(FindInfoKind('binary').HasOrder);
  AssertFalse(FindInfoKind('filename').HasOrder);
  AssertTrue(FindInfoKind('u64').IsNumber);
  AssertTrue(FindInfoKind('filesize').IsNumber);
  AssertFalse(FindInfoKind('filename').IsNumber);
  AssertFalse(FindInfoKind('unix32').IsNumber);
  AssertTrue(FindInfoKind('s128').IsNumber);
  AssertFalse('only on request', FindInfoKind('s128').Common);
  AssertTrue(FindInfoKind('ibm32').UsuallyBigEndian);
  AssertFalse(FindInfoKind('guid').Common);
end;

procedure TTestInfoKinds.Captions;
begin
  AssertEquals('+ Long WORD (32 bits), BE, hex', InfoCaption(InfoRecord(FindInfoKind('u32'), True, ifHex)));
  AssertEquals('+ Long WORD (32 bits), LE, auto', InfoCaption(InfoRecord(FindInfoKind('u32'), False, ifAuto)));
  AssertEquals('one byte', FindInfoKind('u8').Caption + ', oct', InfoCaption(InfoRecord(FindInfoKind('u8'), True, ifOct)));
  AssertEquals('no number', 'Binary, LE', InfoCaption(InfoRecord(FindInfoKind('binary'), False, ifHex)));
  AssertEquals('Filename', InfoCaption(InfoRecord(FindInfoKind('filename'), True, ifHex)));
end;

procedure TTestInfoKinds.WideNumbers;

  procedure Check(const Id: string; Lowest, Highest: Byte; const Hex, Dec, Oct: string);
  var
    B: TDataBytes;
    T: TWideIntType;
  begin
    FillChar(B, SizeOf(B), Highest);
    B[0] := Lowest;
    T := FindDataType(Id) as TWideIntType;
    AssertEquals(Hex, InfoWideNumber(B, T, ifHex));
    AssertEquals(Dec, InfoWideNumber(B, T, ifDec));
    AssertEquals(Oct, InfoWideNumber(B, T, ifOct));
  end;

begin
  Check('u128', 0, 0, '0x00', '0', '0');
  Check('u128', 10, 0, '0x0A', '10', 'o12');
  Check('s128', $FE, $FF, '0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFE', '-2', 'o3' + StringOfChar('7', 41) + '6');
end;

// as older versions wrote them
procedure TTestInfoKinds.Numbers;
var
  Old: TNumberFormat;
begin
  AssertEquals('-5', InfoNumber(-5, ifDec, 1));
  AssertEquals('0xFB', InfoNumber(-5, ifHex, 1));
  AssertEquals('0xFFFB', InfoNumber(-5, ifHex, 2));
  AssertEquals('o37777777773', InfoNumber(-5, ifOct, 4));
  AssertEquals('0xFFFFFFFFFFFFFFFB', InfoNumber(-5, ifHex));
  AssertEquals('18446744073709551611', InfoNumber(-5, ifDec, 8, False));
  AssertEquals('4000000000', InfoNumber(4000000000, ifDec, 4, False));
  Old := Number_Format;
  try
    Number_Format := nfDec;
    AssertEquals('26', InfoNumber(26, ifAuto));
    Number_Format := nfOct;
    AssertEquals('o32', InfoNumber(26, ifAuto));
    // no offsets in the editor, but numbers here
    Number_Format := nfNone;
    AssertEquals('0x1A', InfoNumber(26, ifAuto));
  finally
    Number_Format := Old;
  end;
end;

initialization
  RegisterTest(TTestInfoKinds);

end.
