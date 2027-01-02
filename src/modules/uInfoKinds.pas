(*
  Tiny Hexer - status window: kinds of information
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ what a line of the status window shows: one of the common data types
  (THDataTypes) or something about the file. and how a line is stored: with
  the id of its kind }
unit uInfoKinds;

{$mode delphi}{$H+}

interface

uses
  THDataTypes, THWideTypes;

type
  // iiType: a data type, the others belong to the window
  TInfoItem = (iiType, iiBinary, iiFileName, iiCurPos, iiCurSel, iiEOFCurPos,
    iiEOFCurSel, iiEditorSize, iiFileSize);

  // stored as its number. ifAuto: the number format of the program
  TInfoFormat = (ifAuto, ifHex, ifDec, ifOct);

  TInfoKind = class
  public
    Item: TInfoItem;
    DataType: TDataType; // only for iiType
    Id, Caption: string;
    // little or big endian
    function HasOrder: Boolean;
    // the number format can be chosen
    function IsNumber: Boolean;
    // in the list without choosing it
    function Common: Boolean;
    function UsuallyBigEndian: Boolean;
  end;

  TInfoRecord = record
    Kind: TInfoKind;
    BigEndian: Boolean;
    NumberFormat: TInfoFormat;
  end;

function InfoKindCount: Integer;
function InfoKinds(Index: Integer): TInfoKind;
// nil if there is none
function FindInfoKind(const Id: string): TInfoKind;

function InfoRecord(Kind: TInfoKind; BigEndian: Boolean;
  NumberFormat: TInfoFormat): TInfoRecord;
// the name with byte order and number format, as far as the kind has them
function InfoCaption(const Info: TInfoRecord): string;
// a line in the object pointer of a list, only for this run of the program
function PackInfo(const Info: TInfoRecord): PtrInt;
function UnpackInfo(Value: PtrInt): TInfoRecord;
// *.thinfos (uDataFile). a kind of a newer version is left out
type
  TInfoRecords = array of TInfoRecord;
procedure SaveInfoRecords(const Infos: TInfoRecords; const FileName: string);
function LoadInfoRecords(const FileName: string): TInfoRecords;

{ a number in this format. hex and octal show a negative one as the bits of its
  Size bytes }
function InfoNumber(Number: Int64; NumberFormat: TInfoFormat; Size: Integer = 8;
  Signed: Boolean = True): string;
// the same for the bytes of 128 bits
function InfoWideNumber(const B; T: TWideIntType; NumberFormat: TInfoFormat): string;

implementation

uses
  SysUtils, fpjson, uDataConv, uDataFile;

resourcestring
  CAP_BINARY = 'Binary';
  CAP_FILENAME = 'Filename';
  CAP_CURPOS = 'Current position';
  CAP_CURSEL = 'Selection';
  CAP_EOFCURPOS = 'Current position from EOF';
  CAP_EOFCURSEL = 'Selection from EOF';
  CAP_EDITORSIZE = 'Editor data size';
  CAP_FILESIZE = 'Size of file on disk';

var
  Kinds: array of TInfoKind;

procedure Add(Item: TInfoItem; DataType: TDataType; const Id, Caption: string);
var
  K: TInfoKind;
begin
  K := TInfoKind.Create;
  K.Item := Item;
  K.DataType := DataType;
  K.Id := Id;
  K.Caption := Caption;
  SetLength(Kinds, Length(Kinds) + 1);
  Kinds[High(Kinds)] := K;
end;

// with the first use: all data types are registered then
procedure NeedKinds;
var
  i: Integer;
begin
  if Kinds <> nil then
    Exit;
  for i := 0 to DataTypeCount - 1 do
    Add(iiType, DataTypes(i), DataTypes(i).Id, DataTypes(i).Name);
  Add(iiBinary, nil, 'binary', CAP_BINARY);
  Add(iiFileName, nil, 'filename', CAP_FILENAME);
  Add(iiCurPos, nil, 'curpos', CAP_CURPOS);
  Add(iiCurSel, nil, 'cursel', CAP_CURSEL);
  Add(iiEOFCurPos, nil, 'eofcurpos', CAP_EOFCURPOS);
  Add(iiEOFCurSel, nil, 'eofcursel', CAP_EOFCURSEL);
  Add(iiEditorSize, nil, 'editorsize', CAP_EDITORSIZE);
  Add(iiFileSize, nil, 'filesize', CAP_FILESIZE);
end;

function TInfoKind.HasOrder: Boolean;
begin
  Result := (Item = iiBinary) or ((DataType <> nil) and (DataType.Size > 1));
end;

function TInfoKind.IsNumber: Boolean;
begin
  Result := (Item >= iiCurPos) or (DataType is TIntegerType) or (DataType is TWideIntType);
end;

function TInfoKind.Common: Boolean;
begin
  Result := (Item = iiBinary) or ((DataType <> nil) and DataType.Common);
end;

function TInfoKind.UsuallyBigEndian: Boolean;
begin
  Result := (DataType <> nil) and DataType.UsuallyBigEndian;
end;

function InfoKindCount: Integer;
begin
  NeedKinds;
  Result := Length(Kinds);
end;

function InfoKinds(Index: Integer): TInfoKind;
begin
  NeedKinds;
  Result := Kinds[Index];
end;

function FindInfoKind(const Id: string): TInfoKind;
var
  K: TInfoKind;
begin
  NeedKinds;
  for K in Kinds do
    if SameText(K.Id, Id) then
      Exit(K);
  Result := nil;
end;

function InfoRecord(Kind: TInfoKind; BigEndian: Boolean;
  NumberFormat: TInfoFormat): TInfoRecord;
begin
  Result.Kind := Kind;
  Result.BigEndian := BigEndian;
  if (NumberFormat < Low(NumberFormat)) or (NumberFormat > High(NumberFormat)) then
    NumberFormat := ifAuto;
  Result.NumberFormat := NumberFormat;
end;

function InfoCaption(const Info: TInfoRecord): string;
const
  ORDERS: array[Boolean] of string = ('LE', 'BE');
  FORMATS: array[TInfoFormat] of string = ('auto', 'hex', 'dec', 'oct');
begin
  Result := Info.Kind.Caption;
  if Info.Kind.HasOrder then
    Result := Result + ', ' + ORDERS[Info.BigEndian];
  if Info.Kind.IsNumber then
    Result := Result + ', ' + FORMATS[Info.NumberFormat];
end;

function PackInfo(const Info: TInfoRecord): PtrInt;
begin
  Result := 0;
  while InfoKinds(Result) <> Info.Kind do
    Inc(Result);
  Result := Result shl 16 + Ord(Info.BigEndian) shl 8 + Ord(Info.NumberFormat);
end;

function UnpackInfo(Value: PtrInt): TInfoRecord;
begin
  Result := InfoRecord(InfoKinds(Value shr 16), Value and $100 <> 0,
    TInfoFormat(Value and $FF));
end;

const
  KIND = 'list of infos';
  KEY_INFOS = 'infos';
  KEY_ID = 'id';
  KEY_BIGENDIAN = 'bigEndian';
  KEY_FORMAT = 'numberFormat';
  FORMAT_NAMES: array[TInfoFormat] of string = ('auto', 'hex', 'dec', 'oct');

procedure SaveInfoRecords(const Infos: TInfoRecords; const FileName: string);
var
  D: TDataFile;
  L: TJSONArray;
  Info: TInfoRecord;
begin
  D := TDataFile.Create(KIND);
  try
    L := TJSONArray.Create;
    D.Root.Add(KEY_INFOS, L);
    for Info in Infos do
      L.Add(TJSONObject.Create([KEY_ID, Info.Kind.Id, KEY_BIGENDIAN, Info.BigEndian,
        KEY_FORMAT, FORMAT_NAMES[Info.NumberFormat]]));
    D.Save(FileName);
  finally
    D.Free;
  end;
end;

function LoadInfoRecords(const FileName: string): TInfoRecords;
var
  D: TDataFile;
  L: TJSONArray;
  O: TJSONObject;
  InfoKind: TInfoKind;
  i: Integer;

  function NumberFormat: TInfoFormat;
  var
    S: string;
  begin
    S := D.Text(O, KEY_FORMAT, FORMAT_NAMES[ifAuto]);
    for Result in TInfoFormat do
      if FORMAT_NAMES[Result] = S then
        Exit;
    D.Bad(KEY_FORMAT);
  end;

begin
  Result := nil;
  D := TDataFile.Load(FileName, KIND);
  try
    L := D.List(D.Root, KEY_INFOS);
    for i := 0 to L.Count - 1 do
    begin
      O := D.ObjectAt(L, i, KEY_INFOS);
      InfoKind := FindInfoKind(D.Text(O, KEY_ID));
      if InfoKind = nil then
        Continue;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := InfoRecord(InfoKind, D.Flag(O, KEY_BIGENDIAN, False), NumberFormat);
    end;
  finally
    D.Free;
  end;
end;

function UsedFormat(NumberFormat: TInfoFormat): TNumberFormat;
begin
  case NumberFormat of
    ifHex: Result := nfHex;
    ifDec: Result := nfDec;
    ifOct: Result := nfOct;
  else
    Result := Number_Format;
    // hidden offsets, but there are numbers here
    if Result = nfNone then
      Result := nfHex;
  end;
end;

function InfoNumber(Number: Int64; NumberFormat: TInfoFormat; Size: Integer;
  Signed: Boolean): string;
var
  F: TNumberFormat;
begin
  F := UsedFormat(NumberFormat);
  if (F = nfDec) and not Signed then
    Exit(UIntToStr(QWord(Number)));
  if (F <> nfDec) and (Number < 0) and (Size < 8) then
    Number := Number and (Int64(1) shl (8 * Size) - 1);
  Result := Offset2String(F, Number);
end;

function InfoWideNumber(const B; T: TWideIntType; NumberFormat: TInfoFormat): string;
begin
  case UsedFormat(NumberFormat) of
    nfDec: Result := T.ToText(B, dbDec);
    nfOct: Result := FormatDigits(nfOct, T.ToText(B, dbOct));
  else
    Result := FormatDigits(nfHex, T.ToText(B, dbHex));
  end;
end;

procedure FreeKinds;
var
  K: TInfoKind;
begin
  for K in Kinds do
    K.Free;
  Kinds := nil;
end;

finalization
  FreeKinds;

end.
