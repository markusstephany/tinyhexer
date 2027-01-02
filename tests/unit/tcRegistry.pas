(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany
  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ the registry functions of the scripts and the recursive delete. everything is
  written below HKEY_CURRENT_USER\Software\TinyHexerTest and deleted again }
unit tcRegistry;

{$mode delphi}

interface

uses
  Windows, SysUtils, fpcunit, testregistry, uUtils, uPersistence;

type
  TTestRegistry = class(TTestCase)
  private
    function TestKeyExists(const ASub: string): boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ValuesRoundTrip;
    procedure DeleteKeyWithSubkeys;
    procedure DeleteRefusesRootAndEmptyParts;
    procedure FailureGivesTheErrorCode;
  end;

implementation

const
  TEST_KEY = 'Software\TinyHexerTest';
  SCRIPT_KEY = 'HKCU\' + TEST_KEY;

function RegOverridePredefKey(hKey, hNewHKey: HKEY): LongInt; stdcall;
  external 'advapi32.dll' name 'RegOverridePredefKey';

function TTestRegistry.TestKeyExists(const ASub: string): boolean;
var
  hk: HKEY;
begin
  Result := RegOpenKeyExW(HKEY_CURRENT_USER,
    PWideChar(UTF8Decode(TEST_KEY + ASub)), 0, KEY_READ, hk) = ERROR_SUCCESS;
  if Result then
    RegCloseKey(hk);
end;

procedure TTestRegistry.SetUp;
begin
  RegDeleteKeyTree(HKEY_CURRENT_USER, TEST_KEY);
end;

procedure TTestRegistry.TearDown;
begin
  RegDeleteKeyTree(HKEY_CURRENT_USER, TEST_KEY);
end;

procedure TTestRegistry.ValuesRoundTrip;
const
  SUB = '\Жук';
  NAME = 'имя 😀';
  VALUE = 'Grüße € 😀';
var
  s: string;
  hk: HKEY;
  typ, size: DWORD;
begin
  Reg_SetString('A', SCRIPT_KEY + SUB, NAME, VALUE);
  AssertTrue('read', Reg_GetValue('A', SCRIPT_KEY + SUB, NAME, s));
  AssertEquals(VALUE, s);
  // the stored size includes the #0
  AssertEquals(ERROR_SUCCESS, RegOpenKeyExW(HKEY_CURRENT_USER,
    PWideChar(UTF8Decode(TEST_KEY + SUB)), 0, KEY_READ, hk));
  try
    size := 0;
    AssertEquals(ERROR_SUCCESS, RegQueryValueExW(hk,
      PWideChar(UTF8Decode(NAME)), nil, @typ, nil, @size));
    AssertEquals('REG_SZ', REG_SZ, typ);
    AssertEquals('bytes', (Length(UTF8Decode(VALUE)) + 1) * 2, Integer(size));
  finally
    RegCloseKey(hk);
  end;
  Reg_SetString('A', SCRIPT_KEY + SUB, 'empty', '');
  AssertTrue('empty', Reg_GetValue('A', SCRIPT_KEY + SUB, 'empty', s));
  AssertEquals('', s);
  Reg_SetCardinal('A', SCRIPT_KEY + SUB, 'n', $FFFFFFFF);
  AssertTrue('number', Reg_GetValue('A', SCRIPT_KEY + SUB, 'n', s));
  AssertEquals('4294967295', s);
  Reg_DeleteValue('A', SCRIPT_KEY + SUB, 'n');
  AssertFalse('deleted', Reg_GetValue('A', SCRIPT_KEY + SUB, 'n', s));
  Reg_DeleteValue('A', SCRIPT_KEY + SUB, 'n'); // missing: no error
end;

procedure TTestRegistry.DeleteKeyWithSubkeys;
begin
  Reg_SetString('A', SCRIPT_KEY + '\a\b\c', 'x', 'y');
  Reg_DeleteKey('A', SCRIPT_KEY + '\a');
  AssertFalse('tree deleted', TestKeyExists('\a'));
  AssertTrue('parent stays', TestKeyExists(''));
  Reg_DeleteKey('A', SCRIPT_KEY + '\a'); // missing: no error
end;

// HKEY_CURRENT_USER is redirected to the test key meanwhile, so a broken check
// could not delete anything else
procedure TTestRegistry.DeleteRefusesRootAndEmptyParts;
const
  BAD: array[0..6] of string = ('', 'HKCU\', 'HKEY_CURRENT_USER\', 'HKCU\\',
    'HKCU\keep\', 'HKCU\keep\\sub', 'HKCU\'#0'keep');
var
  hk: HKEY;
  i: integer;
  s: string;
begin
  Reg_SetString('A', SCRIPT_KEY + '\keep\sub', 'x', 'y');
  AssertEquals(ERROR_SUCCESS, RegOpenKeyExW(HKEY_CURRENT_USER,
    PWideChar(UnicodeString(TEST_KEY)), 0, KEY_ALL_ACCESS, hk));
  try
    AssertEquals('redirect', ERROR_SUCCESS,
      RegOverridePredefKey(HKEY_CURRENT_USER, hk));
    try
      // only go on if HKEY_CURRENT_USER is the test key now
      AssertTrue('redirected', Reg_GetValue('A', 'HKCU\keep\sub', 'x', s));
      for i := Low(BAD) to High(BAD) do
        try
          Reg_DeleteKey('A', BAD[i]);
          Fail('not refused: ' + IntToStr(i));
        except
          on E: EOSError do
            AssertEquals(IntToStr(i), ERROR_INVALID_PARAMETER, E.ErrorCode);
        end;
      AssertTrue('nothing deleted', Reg_GetValue('A', 'HKCU\keep\sub', 'x', s));
    finally
      RegOverridePredefKey(HKEY_CURRENT_USER, 0);
    end;
  finally
    RegCloseKey(hk);
  end;
  AssertTrue('still there', TestKeyExists('\keep\sub'));
end;

procedure TTestRegistry.FailureGivesTheErrorCode;
begin
  // a key name has at most 255 characters: refused for every user
  try
    Reg_SetString('A', SCRIPT_KEY + '\' + StringOfChar('a', 300), 'x', 'y');
    Fail('no error');
  except
    on E: EOSError do
      AssertTrue('error code', E.ErrorCode <> ERROR_SUCCESS);
  end;
end;

initialization
  RegisterTest(TTestRegistry);
end.
