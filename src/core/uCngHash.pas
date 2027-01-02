(*
  Tiny Hexer - hashes calculated by windows (bcrypt.dll)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uCngHash;

{$mode delphi}

interface

type
  TCngHash = class
  private
    FAlg, FHash: Pointer;
    FSize: Integer;
  public
    // AAlg: the name in windows ('SHA256', 'SHA512'), ASize: bytes of the hash
    constructor Create(const AAlg: UnicodeString; ASize: Integer);
    destructor Destroy; override;
    procedure Update(const Data; Count: Integer);
    // the hash, once
    function Finish: RawByteString;
  end;

implementation

uses
  SysUtils;

const
  bcrypt = 'bcrypt.dll';

function BCryptOpenAlgorithmProvider(out hAlg: Pointer; AlgId, Impl: PWideChar;
  Flags: LongWord): LongInt; stdcall; external bcrypt;
function BCryptCloseAlgorithmProvider(hAlg: Pointer; Flags: LongWord): LongInt;
  stdcall; external bcrypt;
function BCryptCreateHash(hAlg: Pointer; out hHash: Pointer; Obj: PByte;
  cbObj: LongWord; Secret: PByte; cbSecret, Flags: LongWord): LongInt; stdcall;
  external bcrypt;
function BCryptHashData(hHash: Pointer; Input: PByte; cbInput,
  Flags: LongWord): LongInt; stdcall; external bcrypt;
function BCryptFinishHash(hHash: Pointer; Output: PByte; cbOutput,
  Flags: LongWord): LongInt; stdcall; external bcrypt;
function BCryptDestroyHash(hHash: Pointer): LongInt; stdcall; external bcrypt;

procedure Win(Status: LongInt);
begin
  if Status < 0 then
    raise EOSError.CreateFmt('bcrypt.dll: error 0x%.8x', [LongWord(Status)]);
end;

constructor TCngHash.Create(const AAlg: UnicodeString; ASize: Integer);
begin
  inherited Create;
  FSize := ASize;
  Win(BCryptOpenAlgorithmProvider(FAlg, PWideChar(AAlg), nil, 0));
  Win(BCryptCreateHash(FAlg, FHash, nil, 0, nil, 0, 0));
end;

destructor TCngHash.Destroy;
begin
  if FHash <> nil then
    BCryptDestroyHash(FHash);
  if FAlg <> nil then
    BCryptCloseAlgorithmProvider(FAlg, 0);
  inherited Destroy;
end;

procedure TCngHash.Update(const Data; Count: Integer);
begin
  if Count > 0 then
    Win(BCryptHashData(FHash, @Data, Count, 0));
end;

function TCngHash.Finish: RawByteString;
begin
  Result := '';
  SetLength(Result, FSize);
  Win(BCryptFinishHash(FHash, PByte(PAnsiChar(Result)), FSize, 0));
end;

end.
