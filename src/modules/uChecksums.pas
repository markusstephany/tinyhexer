(*
  Tiny Hexer - module: checksums
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the script function FILECHECKSUM(kind, file[, start[, count]]) for files on disk
  (CRC16, CRC32, MD5, SHA256, and SUM8: the sum of the bytes modulo 256)
  and for the data of an editor ('::current')
*)
unit uChecksums;

{$mode delphi}

interface

uses
  uModules, uPlugins;

type
  TChecksums = class(TModule)
  private
    procedure FileChecksum(Sender: TCustomPlugin; const Args: TPluginVars;
      var Res: TPluginVar);
  public
    class function Name: string; override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

{ crc16 with the polynomial $A001 (reflected x^16+x^15+x^2+1, start value
  $FFFF), crc32 with $EDB88320 (start value and final xor $FFFFFFFF) }
procedure UpdateCRC16(var CRC: Word; const Data; Count: Integer);
procedure UpdateCRC32(var CRC: Cardinal; const Data; Count: Integer);

implementation

uses
  SysUtils, Classes, StrUtils, md5, uCmdEffect, uExpression, uUtils, uCngHash;

resourcestring
  STR_CHECKSUM_KIND = 'Unknown kind of checksum: %s';
  STR_CHECKSUM_PART = 'This part is not in the data: start %s';

function StrToHex(const S: RawByteString): string;
var
  C: AnsiChar;
begin
  Result := '';
  for C in S do
    Result := Result + IntToHex(Ord(C), 2);
end;

procedure UpdateCRC16(var CRC: Word; const Data; Count: Integer);
var
  LData: PByte;
  i: Integer;
begin
  LData := @Data;
  for i := 0 to Count - 1 do
    CRC := (CRC shr 8) xor CRCTable16[Byte(CRC) xor LData[i]];
end;

procedure UpdateCRC32(var CRC: Cardinal; const Data; Count: Integer);
var
  LData: PByte;
  i: Integer;
begin
  LData := @Data;
  for i := 0 to Count - 1 do
    CRC := (CRC shr 8) xor CRCTable32[Byte(CRC) xor LData[i]];
end;

{ TChecksums }

class function TChecksums.Name: string;
begin
  Result := 'checksums';
end;

procedure TChecksums.AddFunctions(Script: TCustomPlugin);
begin
  Script.AddExtFunc('FILECHECKSUM', 2, 4, vkText, FileChecksum, nil,
    [ceEditorRead, ceFileRead]);
end;

procedure TChecksums.FileChecksum(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Kind, n: Integer;
  F: TPluginFile;
  Start, Count, Done: Int64;
  Buf: array of Byte;
  C16: Word;
  C32: Cardinal;
  S8: Byte;
  i: Integer;
  Ctx: TMD5Context;
  Dig: TMD5Digest;
  Sha: TCngHash;
  Hex: string;
begin
  Kind := AnsiIndexText(Sender.TextVarValue(Args[0]), ['CRC16', 'CRC32', 'MD5', 'SHA256', 'SUM8']);
  if Kind < 0 then
    Sender.Error(STR_CHECKSUM_KIND, Sender.TextVarValue(Args[0]), PLUGIN_ERROR_PARAMS);
  Start := 0;
  Count := -1;
  if Length(Args) > 2 then
    Start := Sender.OrdinalVarValue(Args[2]);
  if Length(Args) > 3 then
    Count := Sender.OrdinalVarValue(Args[3]);
  if Start = -1 then
    Start := 0;
  C16 := $FFFF;
  C32 := $FFFFFFFF;
  S8 := 0;
  MD5Init(Ctx);
  SetLength(Buf, $10000);
  Sha := nil;
  F := TPluginFile.Create(Sender, Sender.TextVarValue(Args[1]), 'r');
  try
    if Kind = 3 then
      Sha := TCngHash.Create('SHA256', 32);
    if (Count = -1) and (Start <= F.Size) then
      Count := F.Size - Start;
    // else the checksum of no data or of another part
    if (Start < 0) or (Count < 0) or (Start > F.Size) or (Count > F.Size - Start) then
      Sender.Error(STR_CHECKSUM_PART, Format('%d, count %d', [Start, Count]),
        PLUGIN_ERROR_PARAMS);
    F.Position := Start;
    Done := 0;
    while Done < Count do
    begin
      Sender.ShowProgress(Count, Done);
      n := Length(Buf);
      if Count - Done < n then
        n := Count - Done;
      // fewer bytes than wanted are an error, as for FILEREAD
      F.ReadBuffer(Buf[0], n);
      case Kind of
        0: UpdateCRC16(C16, Buf[0], n);
        1: UpdateCRC32(C32, Buf[0], n);
        2: MD5Update(Ctx, Buf[0], n);
        3: Sha.Update(Buf[0], n);
        4:
          for i := 0 to n - 1 do
            S8 := Byte(S8 + Buf[i]);
      end;
      Inc(Done, n);
    end;
    if Sha <> nil then
      Hex := StrToHex(Sha.Finish);
  finally
    Sha.Free;
    F.Free;
    Sender.HideProgress;
  end;
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  case Kind of
    0: Res.T_Value := IntToHex(C16, 4);
    1: Res.T_Value := IntToHex(C32 xor $FFFFFFFF, 8);
    2:
    begin
      MD5Final(Ctx, Dig);
      Res.T_Value := UpperCase(MD5Print(Dig));
    end;
    3: Res.T_Value := Hex;
    4: Res.T_Value := IntToHex(S8, 2);
  end;
end;

initialization
  RegisterModule(TChecksums);

end.
