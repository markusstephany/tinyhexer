(*
  Tiny Hexer - unit tests: the whole numbers of scripts, commands with several values
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcScriptInt;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, uScriptInt, uScript;

type
  { numbers from -2^63 to 2^64-1. the expected values (the lower 64 bits, -1/0/1 for
    the comparison) are computed with the integers of python }
  TTestScriptInt = class(TTestCase)
  published
    procedure Operations;
    procedure NoNegativeZero;
  end;

  { commands that take several values from the stack at once: each value in its place }
  TTestScriptStack = class(TTestCase)
  private
    FScript: TScript;
    FFile, FProgress: string;
    // the variable t at the end
    function Run(const AText: string): string;
    procedure TakeProgress(Sender: TObject; AProgress: Byte; var Cancel: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FileSeek;
    procedure FileSeekFrom;
    procedure TextLineToWhitespace;
    procedure TextLineWithTag;
    procedure Progress;
  end;

implementation

type
  TSample = record
    Op: Char;
    A, B, Want: string;
  end;

const
  SAMPLES: array[0..260] of TSample = (
    (Op: '+'; A: '9223372036854775808'; B: '-1'; Want: '7FFFFFFFFFFFFFFF'),
    (Op: '+'; A: '-9223372036854775808'; B: '-1'; Want: '7FFFFFFFFFFFFFFF'),
    (Op: '+'; A: '18446744073709551615'; B: '1'; Want: '0000000000000000'),
    (Op: '+'; A: '-9223372036854775808'; B: '18446744073709551615'; Want: '7FFFFFFFFFFFFFFF'),
    (Op: '+'; A: '-7'; B: '2'; Want: 'FFFFFFFFFFFFFFFB'),
    (Op: '+'; A: '7'; B: '-2'; Want: '0000000000000005'),
    (Op: '+'; A: '-7'; B: '-2'; Want: 'FFFFFFFFFFFFFFF7'),
    (Op: '+'; A: '1'; B: '7'; Want: '0000000000000008'),
    (Op: '+'; A: '4294967296'; B: '2147483648'; Want: '0000000180000000'),
    (Op: '+'; A: '-4294967296'; B: '9223372036854775808'; Want: '7FFFFFFF00000000'),
    (Op: '+'; A: '-7'; B: '7'; Want: '0000000000000000'),
    (Op: '+'; A: '-4294967296'; B: '-7'; Want: 'FFFFFFFEFFFFFFF9'),
    (Op: '+'; A: '10'; B: '2'; Want: '000000000000000C'),
    (Op: '+'; A: '9223372036854775807'; B: '10'; Want: '8000000000000009'),
    (Op: '+'; A: '9223372036854775808'; B: '-9223372036854775808'; Want: '0000000000000000'),
    (Op: '+'; A: '4294967296'; B: '-9223372036854775808'; Want: '8000000100000000'),
    (Op: '+'; A: '9223372036854775807'; B: '-7'; Want: '7FFFFFFFFFFFFFF8'),
    (Op: '+'; A: '-1'; B: '2147483648'; Want: '000000007FFFFFFF'),
    (Op: '+'; A: '4294967296'; B: '-4294967296'; Want: '0000000000000000'),
    (Op: '+'; A: '0'; B: '2'; Want: '0000000000000002'),
    (Op: '+'; A: '-9223372036854775808'; B: '-2'; Want: '7FFFFFFFFFFFFFFE'),
    (Op: '+'; A: '2147483648'; B: '10'; Want: '000000008000000A'),
    (Op: '+'; A: '1'; B: '0'; Want: '0000000000000001'),
    (Op: '+'; A: '0'; B: '-4294967296'; Want: 'FFFFFFFF00000000'),
    (Op: '+'; A: '0'; B: '4294967296'; Want: '0000000100000000'),
    (Op: '+'; A: '2'; B: '0'; Want: '0000000000000002'),
    (Op: '+'; A: '-9223372036854775807'; B: '1'; Want: '8000000000000002'),
    (Op: '+'; A: '2'; B: '-9223372036854775808'; Want: '8000000000000002'),
    (Op: '+'; A: '4294967296'; B: '4294967296'; Want: '0000000200000000'),
    (Op: '+'; A: '0'; B: '10'; Want: '000000000000000A'),
    (Op: '+'; A: '18446744073709551615'; B: '10'; Want: '0000000000000009'),
    (Op: '+'; A: '10'; B: '-7'; Want: '0000000000000003'),
    (Op: '+'; A: '7'; B: '2'; Want: '0000000000000009'),
    (Op: '+'; A: '-9223372036854775807'; B: '-3626606606854918714'; Want: '4DABB4817253EDC7'),
    (Op: '+'; A: '-7'; B: '1611965628600829264'; Want: '165EDA32DAE44549'),
    (Op: '+'; A: '10'; B: '129722'; Want: '000000000001FAC4'),
    (Op: '+'; A: '4294967296'; B: '17558207245877303233'; Want: 'F3AB48777734D7C1'),
    (Op: '+'; A: '0'; B: '697947'; Want: '00000000000AA65B'),
    (Op: '+'; A: '-1'; B: '-4294967296'; Want: 'FFFFFFFEFFFFFFFF'),
    (Op: '+'; A: '-809851'; B: '4294967296'; Want: '00000000FFF3A485'),
    (Op: '+'; A: '-9223372036854775808'; B: '-5789073693455906733'; Want: '2FA91425CB008853'),
    (Op: '-'; A: '9223372036854775808'; B: '-1'; Want: '8000000000000001'),
    (Op: '-'; A: '-9223372036854775808'; B: '-1'; Want: '8000000000000001'),
    (Op: '-'; A: '18446744073709551615'; B: '1'; Want: 'FFFFFFFFFFFFFFFE'),
    (Op: '-'; A: '-9223372036854775808'; B: '18446744073709551615'; Want: '8000000000000001'),
    (Op: '-'; A: '-7'; B: '2'; Want: 'FFFFFFFFFFFFFFF7'),
    (Op: '-'; A: '7'; B: '-2'; Want: '0000000000000009'),
    (Op: '-'; A: '-7'; B: '-2'; Want: 'FFFFFFFFFFFFFFFB'),
    (Op: '-'; A: '-1'; B: '9223372036854775807'; Want: '8000000000000000'),
    (Op: '-'; A: '9223372036854775808'; B: '7'; Want: '7FFFFFFFFFFFFFF9'),
    (Op: '-'; A: '-2'; B: '1'; Want: 'FFFFFFFFFFFFFFFD'),
    (Op: '-'; A: '7'; B: '0'; Want: '0000000000000007'),
    (Op: '-'; A: '18446744073709551615'; B: '-1'; Want: '0000000000000000'),
    (Op: '-'; A: '2'; B: '9223372036854775807'; Want: '8000000000000003'),
    (Op: '-'; A: '2147483648'; B: '2'; Want: '000000007FFFFFFE'),
    (Op: '-'; A: '-2'; B: '4294967296'; Want: 'FFFFFFFEFFFFFFFE'),
    (Op: '-'; A: '0'; B: '10'; Want: 'FFFFFFFFFFFFFFF6'),
    (Op: '-'; A: '1'; B: '1'; Want: '0000000000000000'),
    (Op: '-'; A: '4294967296'; B: '0'; Want: '0000000100000000'),
    (Op: '-'; A: '18446744073709551615'; B: '-2'; Want: '0000000000000001'),
    (Op: '-'; A: '1'; B: '9223372036854775808'; Want: '8000000000000001'),
    (Op: '-'; A: '-7'; B: '-7'; Want: '0000000000000000'),
    (Op: '-'; A: '-4294967296'; B: '2'; Want: 'FFFFFFFEFFFFFFFE'),
    (Op: '-'; A: '-9223372036854775808'; B: '2147483648'; Want: '7FFFFFFF80000000'),
    (Op: '-'; A: '-2'; B: '9223372036854775807'; Want: '7FFFFFFFFFFFFFFF'),
    (Op: '-'; A: '-7'; B: '-1'; Want: 'FFFFFFFFFFFFFFFA'),
    (Op: '-'; A: '-4294967296'; B: '-7'; Want: 'FFFFFFFF00000007'),
    (Op: '-'; A: '0'; B: '-2'; Want: '0000000000000002'),
    (Op: '-'; A: '-4294967296'; B: '0'; Want: 'FFFFFFFF00000000'),
    (Op: '-'; A: '9223372036854775807'; B: '-4294967296'; Want: '80000000FFFFFFFF'),
    (Op: '-'; A: '0'; B: '0'; Want: '0000000000000000'),
    (Op: '-'; A: '2'; B: '-7'; Want: '0000000000000009'),
    (Op: '-'; A: '2'; B: '7'; Want: 'FFFFFFFFFFFFFFFB'),
    (Op: '-'; A: '0'; B: '-9223372036854775808'; Want: '8000000000000000'),
    (Op: '-'; A: '-4294967296'; B: '-9223372036854775808'; Want: '7FFFFFFF00000000'),
    (Op: '-'; A: '697947'; B: '-9223372036854775808'; Want: '80000000000AA65B'),
    (Op: '-'; A: '-9223372036854775808'; B: '2'; Want: '7FFFFFFFFFFFFFFE'),
    (Op: '-'; A: '-5789073693455906733'; B: '129722'; Want: 'AFA91425CAFE8D99'),
    (Op: '-'; A: '-7'; B: '697947'; Want: 'FFFFFFFFFFF5599E'),
    (Op: '-'; A: '2147483648'; B: '9223372036854775808'; Want: '8000000080000000'),
    (Op: '-'; A: '-1'; B: '9223372036854775807'; Want: '8000000000000000'),
    (Op: '-'; A: '9223372036854775807'; B: '1'; Want: '7FFFFFFFFFFFFFFE'),
    (Op: '*'; A: '9223372036854775808'; B: '-1'; Want: '8000000000000000'),
    (Op: '*'; A: '-9223372036854775808'; B: '-1'; Want: '8000000000000000'),
    (Op: '*'; A: '18446744073709551615'; B: '1'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '*'; A: '-9223372036854775808'; B: '18446744073709551615'; Want: '8000000000000000'),
    (Op: '*'; A: '-7'; B: '2'; Want: 'FFFFFFFFFFFFFFF2'),
    (Op: '*'; A: '7'; B: '-2'; Want: 'FFFFFFFFFFFFFFF2'),
    (Op: '*'; A: '-7'; B: '-2'; Want: '000000000000000E'),
    (Op: '*'; A: '-9223372036854775808'; B: '1'; Want: '8000000000000000'),
    (Op: '*'; A: '18446744073709551615'; B: '-1'; Want: '0000000000000001'),
    (Op: '*'; A: '-9223372036854775807'; B: '18446744073709551615'; Want: '7FFFFFFFFFFFFFFF'),
    (Op: '*'; A: '1'; B: '-9223372036854775807'; Want: '8000000000000001'),
    (Op: '*'; A: '-1'; B: '-1'; Want: '0000000000000001'),
    (Op: '*'; A: '2'; B: '-4294967296'; Want: 'FFFFFFFE00000000'),
    (Op: '*'; A: '9223372036854775808'; B: '-2'; Want: '0000000000000000'),
    (Op: '*'; A: '1'; B: '4294967296'; Want: '0000000100000000'),
    (Op: '*'; A: '0'; B: '-1'; Want: '0000000000000000'),
    (Op: '*'; A: '0'; B: '-4294967296'; Want: '0000000000000000'),
    (Op: '*'; A: '10'; B: '10'; Want: '0000000000000064'),
    (Op: '*'; A: '18446744073709551615'; B: '18446744073709551615'; Want: '0000000000000001'),
    (Op: '*'; A: '10'; B: '18446744073709551615'; Want: 'FFFFFFFFFFFFFFF6'),
    (Op: '*'; A: '-1'; B: '-9223372036854775808'; Want: '8000000000000000'),
    (Op: '*'; A: '9223372036854775807'; B: '-9223372036854775807'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '*'; A: '2147483648'; B: '-4294967296'; Want: '8000000000000000'),
    (Op: '*'; A: '2'; B: '0'; Want: '0000000000000000'),
    (Op: '*'; A: '10'; B: '-1'; Want: 'FFFFFFFFFFFFFFF6'),
    (Op: '*'; A: '2147483648'; B: '-1'; Want: 'FFFFFFFF80000000'),
    (Op: '*'; A: '-9223372036854775807'; B: '-4294967296'; Want: 'FFFFFFFF00000000'),
    (Op: '*'; A: '9223372036854775808'; B: '9223372036854775808'; Want: '0000000000000000'),
    (Op: '*'; A: '18446744073709551615'; B: '-2'; Want: '0000000000000002'),
    (Op: '*'; A: '-1'; B: '1'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '*'; A: '-7'; B: '9223372036854775808'; Want: '8000000000000000'),
    (Op: '*'; A: '9223372036854775807'; B: '-2'; Want: '0000000000000002'),
    (Op: '*'; A: '-7'; B: '-1'; Want: '0000000000000007'),
    (Op: '*'; A: '2'; B: '-9223372036854775808'; Want: '0000000000000000'),
    (Op: '*'; A: '-9223372036854775808'; B: '10'; Want: '0000000000000000'),
    (Op: '*'; A: '0'; B: '4294967296'; Want: '0000000000000000'),
    (Op: '*'; A: '-5789073693455906733'; B: '9223372036854775807'; Want: 'D056EBDA34FF77AD'),
    (Op: '*'; A: '0'; B: '10'; Want: '0000000000000000'),
    (Op: '*'; A: '7'; B: '-9223372036854775808'; Want: '8000000000000000'),
    (Op: '*'; A: '-3626606606854918714'; B: '129722'; Want: 'D1890206F4F41DDC'),
    (Op: '*'; A: '-5789073693455906733'; B: '-2'; Want: 'A0ADD7B469FEEF5A'),
    (Op: '/'; A: '9223372036854775808'; B: '-1'; Want: '8000000000000000'),
    (Op: '/'; A: '-9223372036854775808'; B: '-1'; Want: '8000000000000000'),
    (Op: '/'; A: '18446744073709551615'; B: '1'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '/'; A: '-9223372036854775808'; B: '18446744073709551615'; Want: '0000000000000000'),
    (Op: '/'; A: '-7'; B: '2'; Want: 'FFFFFFFFFFFFFFFD'),
    (Op: '/'; A: '7'; B: '-2'; Want: 'FFFFFFFFFFFFFFFD'),
    (Op: '/'; A: '-7'; B: '-2'; Want: '0000000000000003'),
    (Op: '/'; A: '0'; B: '9223372036854775808'; Want: '0000000000000000'),
    (Op: '/'; A: '-1'; B: '2147483648'; Want: '0000000000000000'),
    (Op: '/'; A: '2'; B: '9223372036854775807'; Want: '0000000000000000'),
    (Op: '/'; A: '10'; B: '4294967296'; Want: '0000000000000000'),
    (Op: '/'; A: '-2'; B: '10'; Want: '0000000000000000'),
    (Op: '/'; A: '0'; B: '2'; Want: '0000000000000000'),
    (Op: '/'; A: '-9223372036854775808'; B: '2'; Want: 'C000000000000000'),
    (Op: '/'; A: '9223372036854775807'; B: '10'; Want: '0CCCCCCCCCCCCCCC'),
    (Op: '/'; A: '7'; B: '9223372036854775807'; Want: '0000000000000000'),
    (Op: '/'; A: '-9223372036854775807'; B: '2'; Want: 'C000000000000001'),
    (Op: '/'; A: '7'; B: '1'; Want: '0000000000000007'),
    (Op: '/'; A: '-7'; B: '4294967296'; Want: '0000000000000000'),
    (Op: '/'; A: '1'; B: '-2'; Want: '0000000000000000'),
    (Op: '/'; A: '1'; B: '7'; Want: '0000000000000000'),
    (Op: '/'; A: '1'; B: '4294967296'; Want: '0000000000000000'),
    (Op: '/'; A: '2'; B: '4294967296'; Want: '0000000000000000'),
    (Op: '/'; A: '4294967296'; B: '-4294967296'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '/'; A: '9223372036854775807'; B: '-9223372036854775808'; Want: '0000000000000000'),
    (Op: '/'; A: '-2'; B: '2'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '/'; A: '0'; B: '-2'; Want: '0000000000000000'),
    (Op: '/'; A: '9223372036854775807'; B: '-2'; Want: 'C000000000000001'),
    (Op: '/'; A: '-7'; B: '7'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '/'; A: '-7'; B: '-7'; Want: '0000000000000001'),
    (Op: '/'; A: '9223372036854775807'; B: '9223372036854775807'; Want: '0000000000000001'),
    (Op: '/'; A: '10'; B: '18446744073709551615'; Want: '0000000000000000'),
    (Op: '/'; A: '-1'; B: '2'; Want: '0000000000000000'),
    (Op: '/'; A: '-5789073693455906733'; B: '17558207245877303233'; Want: '0000000000000000'),
    (Op: '/'; A: '-5789073693455906733'; B: '7'; Want: 'F485DE4E8AB6EEE8'),
    (Op: '/'; A: '18446744073709551615'; B: '-7'; Want: 'DB6DB6DB6DB6DB6E'),
    (Op: '/'; A: '-809851'; B: '7'; Want: 'FFFFFFFFFFFE3C13'),
    (Op: '/'; A: '4294967296'; B: '2147483648'; Want: '0000000000000002'),
    (Op: '/'; A: '-3626606606854918714'; B: '2147483648'; Want: 'FFFFFFFF9B576903'),
    (Op: '/'; A: '867263'; B: '10'; Want: '00000000000152C6'),
    (Op: '/'; A: '7'; B: '129722'; Want: '0000000000000000'),
    (Op: '%'; A: '9223372036854775808'; B: '-1'; Want: '0000000000000000'),
    (Op: '%'; A: '-9223372036854775808'; B: '-1'; Want: '0000000000000000'),
    (Op: '%'; A: '18446744073709551615'; B: '1'; Want: '0000000000000000'),
    (Op: '%'; A: '-9223372036854775808'; B: '18446744073709551615'; Want: '8000000000000000'),
    (Op: '%'; A: '-7'; B: '2'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '%'; A: '7'; B: '-2'; Want: '0000000000000001'),
    (Op: '%'; A: '-7'; B: '-2'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '%'; A: '4294967296'; B: '10'; Want: '0000000000000006'),
    (Op: '%'; A: '2'; B: '-7'; Want: '0000000000000002'),
    (Op: '%'; A: '9223372036854775808'; B: '9223372036854775808'; Want: '0000000000000000'),
    (Op: '%'; A: '-7'; B: '9223372036854775807'; Want: 'FFFFFFFFFFFFFFF9'),
    (Op: '%'; A: '-4294967296'; B: '1'; Want: '0000000000000000'),
    (Op: '%'; A: '2147483648'; B: '-2'; Want: '0000000000000000'),
    (Op: '%'; A: '9223372036854775807'; B: '7'; Want: '0000000000000000'),
    (Op: '%'; A: '1'; B: '-7'; Want: '0000000000000001'),
    (Op: '%'; A: '10'; B: '2'; Want: '0000000000000000'),
    (Op: '%'; A: '0'; B: '-9223372036854775808'; Want: '0000000000000000'),
    (Op: '%'; A: '1'; B: '18446744073709551615'; Want: '0000000000000001'),
    (Op: '%'; A: '1'; B: '-9223372036854775808'; Want: '0000000000000001'),
    (Op: '%'; A: '0'; B: '9223372036854775807'; Want: '0000000000000000'),
    (Op: '%'; A: '2147483648'; B: '18446744073709551615'; Want: '0000000080000000'),
    (Op: '%'; A: '-2'; B: '-7'; Want: 'FFFFFFFFFFFFFFFE'),
    (Op: '%'; A: '-2'; B: '-1'; Want: '0000000000000000'),
    (Op: '%'; A: '18446744073709551615'; B: '9223372036854775807'; Want: '0000000000000001'),
    (Op: '%'; A: '18446744073709551615'; B: '1'; Want: '0000000000000000'),
    (Op: '%'; A: '-7'; B: '9223372036854775808'; Want: 'FFFFFFFFFFFFFFF9'),
    (Op: '%'; A: '-4294967296'; B: '9223372036854775808'; Want: 'FFFFFFFF00000000'),
    (Op: '%'; A: '-4294967296'; B: '10'; Want: 'FFFFFFFFFFFFFFFA'),
    (Op: '%'; A: '-9223372036854775807'; B: '1'; Want: '0000000000000000'),
    (Op: '%'; A: '9223372036854775807'; B: '2'; Want: '0000000000000001'),
    (Op: '%'; A: '2147483648'; B: '-7'; Want: '0000000000000002'),
    (Op: '%'; A: '7'; B: '1'; Want: '0000000000000000'),
    (Op: '%'; A: '2147483648'; B: '-9223372036854775807'; Want: '0000000080000000'),
    (Op: '%'; A: '7'; B: '2'; Want: '0000000000000001'),
    (Op: '%'; A: '-2'; B: '2147483648'; Want: 'FFFFFFFFFFFFFFFE'),
    (Op: '%'; A: '-4294967296'; B: '-5789073693455906733'; Want: 'FFFFFFFF00000000'),
    (Op: '%'; A: '-809851'; B: '-809851'; Want: '0000000000000000'),
    (Op: '%'; A: '-3626606606854918714'; B: '2'; Want: '0000000000000000'),
    (Op: '%'; A: '2147483648'; B: '10'; Want: '0000000000000008'),
    (Op: '%'; A: '-7'; B: '1'; Want: '0000000000000000'),
    (Op: '%'; A: '-1'; B: '4294967296'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '?'; A: '9223372036854775808'; B: '-1'; Want: '1'),
    (Op: '?'; A: '-9223372036854775808'; B: '-1'; Want: '-1'),
    (Op: '?'; A: '18446744073709551615'; B: '1'; Want: '1'),
    (Op: '?'; A: '-9223372036854775808'; B: '18446744073709551615'; Want: '-1'),
    (Op: '?'; A: '-7'; B: '2'; Want: '-1'),
    (Op: '?'; A: '7'; B: '-2'; Want: '1'),
    (Op: '?'; A: '-7'; B: '-2'; Want: '-1'),
    (Op: '?'; A: '-9223372036854775808'; B: '-1'; Want: '-1'),
    (Op: '?'; A: '10'; B: '-1'; Want: '1'),
    (Op: '?'; A: '2'; B: '-4294967296'; Want: '1'),
    (Op: '?'; A: '0'; B: '-4294967296'; Want: '1'),
    (Op: '?'; A: '0'; B: '9223372036854775808'; Want: '-1'),
    (Op: '?'; A: '-1'; B: '-9223372036854775808'; Want: '1'),
    (Op: '?'; A: '-2'; B: '2147483648'; Want: '-1'),
    (Op: '?'; A: '7'; B: '-9223372036854775807'; Want: '1'),
    (Op: '?'; A: '2147483648'; B: '10'; Want: '1'),
    (Op: '?'; A: '4294967296'; B: '-1'; Want: '1'),
    (Op: '?'; A: '-1'; B: '1'; Want: '-1'),
    (Op: '?'; A: '1'; B: '10'; Want: '-1'),
    (Op: '?'; A: '7'; B: '18446744073709551615'; Want: '-1'),
    (Op: '?'; A: '-1'; B: '2'; Want: '-1'),
    (Op: '?'; A: '-9223372036854775807'; B: '-2'; Want: '-1'),
    (Op: '?'; A: '10'; B: '2'; Want: '1'),
    (Op: '?'; A: '7'; B: '-2'; Want: '1'),
    (Op: '?'; A: '9223372036854775807'; B: '2147483648'; Want: '1'),
    (Op: '?'; A: '9223372036854775808'; B: '9223372036854775808'; Want: '0'),
    (Op: '?'; A: '9223372036854775808'; B: '0'; Want: '1'),
    (Op: '?'; A: '2147483648'; B: '7'; Want: '1'),
    (Op: '?'; A: '4294967296'; B: '7'; Want: '1'),
    (Op: '?'; A: '-4294967296'; B: '-1'; Want: '-1'),
    (Op: '?'; A: '4294967296'; B: '10'; Want: '1'),
    (Op: '?'; A: '0'; B: '2147483648'; Want: '-1'),
    (Op: '?'; A: '0'; B: '-2'; Want: '1'),
    (Op: '?'; A: '-4294967296'; B: '18446744073709551615'; Want: '-1'),
    (Op: '?'; A: '697947'; B: '9223372036854775807'; Want: '-1'),
    (Op: '?'; A: '1'; B: '1'; Want: '0'),
    (Op: '?'; A: '-3626606606854918714'; B: '129722'; Want: '-1'),
    (Op: '?'; A: '-1'; B: '17558207245877303233'; Want: '-1'),
    (Op: '?'; A: '-1'; B: '9223372036854775807'; Want: '-1'),
    (Op: '?'; A: '9223372036854775807'; B: '7'; Want: '1'),
    (Op: '?'; A: '-1'; B: '2'; Want: '-1'),
    (Op: '^'; A: '0'; B: '0'; Want: '0000000000000001'),
    (Op: '^'; A: '0'; B: '5'; Want: '0000000000000000'),
    (Op: '^'; A: '1'; B: '18446744073709551615'; Want: '0000000000000001'),
    (Op: '^'; A: '2'; B: '63'; Want: '8000000000000000'),
    (Op: '^'; A: '2'; B: '64'; Want: '0000000000000000'),
    (Op: '^'; A: '-2'; B: '63'; Want: '8000000000000000'),
    (Op: '^'; A: '-2'; B: '64'; Want: '0000000000000000'),
    (Op: '^'; A: '3'; B: '40'; Want: 'A8B8B452291FE821'),
    (Op: '^'; A: '3'; B: '41'; Want: 'FA2A1CF67B5FB863'),
    (Op: '^'; A: '-3'; B: '39'; Want: 'C7C26E8F47A007F5'),
    (Op: '^'; A: '10'; B: '19'; Want: '8AC7230489E80000'),
    (Op: '^'; A: '10'; B: '20'; Want: '6BC75E2D63100000'),
    (Op: '^'; A: '-1'; B: '9223372036854775808'; Want: '0000000000000001'),
    (Op: '^'; A: '-1'; B: '18446744073709551615'; Want: 'FFFFFFFFFFFFFFFF'),
    (Op: '^'; A: '7'; B: '100'; Want: '33BE1FC93D3A1A61'));

function Num(const S: string): TScriptInt;
begin
  if S[1] = '-' then
    Result := IntOf(StrToInt64(S))
  else
    Result := IntOfQWord(StrToQWord(S));
end;

procedure TTestScriptInt.Operations;
var
  i, C: Integer;
  A, B, R: TScriptInt;
  Got: string;
begin
  for i := 0 to High(SAMPLES) do
  begin
    A := Num(SAMPLES[i].A);
    B := Num(SAMPLES[i].B);
    R := IntOf(0);
    case SAMPLES[i].Op of
      '+': R := IntAdd(A, B);
      '-': R := IntSub(A, B);
      '*': R := IntMul(A, B);
      '/': R := IntDiv(A, B);
      '%': R := IntMod(A, B);
      '^': R := IntPow(A, B.Mag);
    end;
    if SAMPLES[i].Op = '?' then
    begin
      C := IntCompare(A, B);
      Got := IntToStr(Ord(C > 0) - Ord(C < 0));
    end
    else
      Got := IntToHex(IntBits(R), 16);
    AssertEquals(SAMPLES[i].A + ' ' + SAMPLES[i].Op + ' ' + SAMPLES[i].B, SAMPLES[i].Want, Got);
  end;
end;

procedure TTestScriptInt.NoNegativeZero;
var
  Zero: TScriptInt;
begin
  Zero := IntOf(0);
  AssertFalse('negated', IntNeg(Zero).Neg);
  AssertFalse('-5 + 5', IntAdd(IntOf(-5), IntOf(5)).Neg);
  AssertFalse('-1 div 2', IntDiv(IntOf(-1), IntOf(2)).Neg);
  AssertFalse('-4 mod 2', IntMod(IntOf(-4), IntOf(2)).Neg);
  AssertFalse('0 * -1', IntMul(Zero, IntOf(-1)).Neg);
  AssertEquals('equal to 0', 0, IntCompare(IntAdd(IntOf(-5), IntOf(5)), Zero));
end;

{ TTestScriptStack }

procedure TTestScriptStack.SetUp;
begin
  FFile := GetTempFileName(GetTempDir(False), 'ths');
end;

procedure TTestScriptStack.TearDown;
begin
  FreeAndNil(FScript);
  DeleteFile(FFile);
end;

function TTestScriptStack.Run(const AText: string): string;
begin
  FScript.Free;
  FScript := TScript.Create;
  FScript.LoadFromString('var t text f file b byte'#13#10't = ""'#13#10 + AText + #13#10't = t + ""'#13#10, 'unittest');
  try
    FScript.Run;
  except
    FScript.RaiseScriptError;
    raise;
  end;
  Result := FScript.TextVarValue(FScript.LastAssignment);
end;

procedure TTestScriptStack.FileSeek;
begin
  AssertEquals('5 2', Run('f = fileopen("' + StringReplace(FFile, '\', '\\', [rfReplaceAll]) + '", "rwc")'#13#10 +
    'filewrite f, "0123456789"'#13#10'fileseek f, 5'#13#10't = dec(filepos(f))'#13#10 +
    'fileseek f, 2'#13#10't = t + " " + dec(filepos(f))'#13#10'fileclose f'));
end;

// file, distance, from where: 0 begin, 1 here, 2 end
procedure TTestScriptStack.FileSeekFrom;
begin
  AssertEquals('1 3 7', Run('f = fileopen("' + StringReplace(FFile, '\', '\\', [rfReplaceAll]) + '", "rwc")'#13#10 +
    'filewrite f, "0123456789"'#13#10'fileseek f, 1, 0'#13#10't = dec(filepos(f))'#13#10 +
    'fileseek f, 2, 1'#13#10't = t + " " + dec(filepos(f))'#13#10 +
    'fileseek f, -3, 2'#13#10't = t + " " + dec(filepos(f))'#13#10'fileclose f'));
end;

procedure TTestScriptStack.TextLineToWhitespace;

  function Line(const AParam: string): string;
  begin
    Result := Run('f = fileopen("' + StringReplace(FFile, '\', '\\', [rfReplaceAll]) + '", "rwc")'#13#10 +
      'filewrite f, "ab\tcd\r\nef"'#13#10'fileseek f, 0'#13#10'filereadtextline f, t' + AParam + #13#10'fileclose f');
  end;

begin
  AssertEquals('without', 'ab'#9'cd', Line(''));
  AssertEquals('0', 'ab'#9'cd', Line(', 0'));
  AssertEquals('1', 'ab', Line(', 1'));
end;

procedure TTestScriptStack.TextLineWithTag;

  // the text, its place and length
  function Line(const AParam: string): string;
  begin
    Result := Run('option readtags, 1'#13#10'f = fileopen("' + StringReplace(FFile, '\', '\\', [rfReplaceAll]) +
      '", "rwc")'#13#10'filewrite f, "..ab\tcd\r\nef"'#13#10'fileseek f, 2'#13#10'filereadtextline f, t' + AParam +
      #13#10'fileclose f'#13#10't = t + " " + dec(tag_pos(@t)) + " " + dec(tag_len(@t))');
  end;

begin
  AssertEquals('without', 'ab'#9'cd 2 5', Line(''));
  AssertEquals('0', 'ab'#9'cd 2 5', Line(', 0'));
  AssertEquals('1', 'ab 2 2', Line(', 1'));
end;

procedure TTestScriptStack.TakeProgress(Sender: TObject; AProgress: Byte; var Cancel: Boolean);
begin
  FProgress := IntToStr(AProgress);
end;

// max, current
procedure TTestScriptStack.Progress;

  function Shown(const AParams: string): string;
  begin
    FreeAndNil(FScript);
    FScript := TScript.Create;
    FScript.OnProgress := TakeProgress;
    FProgress := '';
    FScript.LoadFromString('showprogress ' + AParams, 'unittest');
    FScript.Run;
    Result := FProgress;
  end;

begin
  AssertEquals('25', Shown('200, 50'));
  AssertEquals('75', Shown('40, 30'));
  AssertEquals('7', Shown('7'));
  AssertEquals('100', Shown('100, 100'));
end;

initialization
  RegisterTest(TTestScriptStack);
  RegisterTest(TTestScriptInt);
end.
