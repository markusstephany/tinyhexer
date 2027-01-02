(*
  Tiny Hexer - unit tests: checksums and hashes
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcHashes;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, uChecksums, uCngHash;

type
  { the expected values come from python (zlib, hashlib) and the published
    check values for "123456789" and "abc" }
  TTestHashes = class(TTestCase)
  published
    procedure Crc16;
    procedure Crc32;
    procedure Sha;
    procedure InParts;
    procedure UnknownAlgorithm;
  end;

implementation

const
  CHECK_TEXT: RawByteString = '123456789';

// 1000 bytes
function TestData: RawByteString;
var
  i: Integer;
begin
  Result := '';
  SetLength(Result, 1000);
  for i := 0 to 999 do
    Result[i + 1] := AnsiChar((i * 7 + 3) and 255);
end;

function Crc16Of(const S: RawByteString): Word;
begin
  Result := $FFFF;
  UpdateCRC16(Result, Pointer(S)^, Length(S));
end;

function Crc32Of(const S: RawByteString): Cardinal;
begin
  Result := $FFFFFFFF;
  UpdateCRC32(Result, Pointer(S)^, Length(S));
  Result := not Result;
end;

// APart: bytes of each call
function HashOf(const AAlg: UnicodeString; ASize: Integer; const S: RawByteString;
  APart: Integer = MaxInt): string;
var
  H: TCngHash;
  LRaw: RawByteString;
  i, n: Integer;
begin
  H := TCngHash.Create(AAlg, ASize);
  try
    i := 1;
    while i <= Length(S) do
    begin
      n := Length(S) - i + 1;
      if n > APart then
        n := APart;
      H.Update(S[i], n);
      Inc(i, n);
    end;
    LRaw := H.Finish;
  finally
    H.Free;
  end;
  Result := '';
  for i := 1 to Length(LRaw) do
    Result := Result + LowerCase(IntToHex(Ord(LRaw[i]), 2));
end;

procedure TTestHashes.Crc16;
begin
  AssertEquals('check value', $4B37, Crc16Of(CHECK_TEXT));
  AssertEquals('1000 bytes', $88FC, Crc16Of(TestData));
  AssertEquals('nothing', $FFFF, Crc16Of(''));
end;

procedure TTestHashes.Crc32;
begin
  AssertEquals('check value', IntToHex(Cardinal($CBF43926), 8), IntToHex(Crc32Of(CHECK_TEXT), 8));
  AssertEquals('1000 bytes', IntToHex(Cardinal($17BC2A46), 8), IntToHex(Crc32Of(TestData), 8));
  AssertEquals('nothing', '00000000', IntToHex(Crc32Of(''), 8));
end;

procedure TTestHashes.Sha;
begin
  AssertEquals('sha-256, nothing',
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855', HashOf('SHA256', 32, ''));
  AssertEquals('sha-256, abc',
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad', HashOf('SHA256', 32, 'abc'));
  AssertEquals('sha-512, abc',
    'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a' +
    '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f', HashOf('SHA512', 64, 'abc'));
  AssertEquals('sha-256, 1000 bytes',
    '1e9bc38cbf860b9ec31918b065f9b52476c549a782e0e7990bed8ce3868d2371', HashOf('SHA256', 32, TestData));
end;

procedure TTestHashes.InParts;
var
  S: RawByteString;
  C16: Word;
  C32: Cardinal;
begin
  S := TestData;
  AssertEquals('sha-256', HashOf('SHA256', 32, S), HashOf('SHA256', 32, S, 7));
  C16 := $FFFF;
  UpdateCRC16(C16, S[1], 333);
  UpdateCRC16(C16, S[334], 667);
  AssertEquals('crc16', Crc16Of(S), C16);
  C32 := $FFFFFFFF;
  UpdateCRC32(C32, S[1], 1);
  UpdateCRC32(C32, S[2], 999);
  AssertEquals('crc32', IntToHex(Crc32Of(S), 8), IntToHex(not C32, 8));
end;

procedure TTestHashes.UnknownAlgorithm;
begin
  try
    TCngHash.Create('NOSUCHHASH', 32).Free;
  except
    on Exception do
      Exit;
  end;
  Fail('no error for an unknown algorithm');
end;

initialization
  RegisterTest(TTestHashes);
end.
