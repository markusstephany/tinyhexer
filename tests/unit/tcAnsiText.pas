(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ bytes of the ansi code page and texts: the conversions of THAnsiText, the
  search preparation (compared with RefBody), the text conversion of the data
  and the oem characters of the editor, the characters of SendCharacters, the
  character codes of typed bytes. The literal values assume the ansi
  code page 1252, as the other tests do. }
unit tcAnsiText;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Forms, fpcunit, testregistry, THHexEditor, THCharsets, THHexEditorEx,
  uUtils, uDataConv, THDataTypes, THAnsiText, LazUTF8;

type
  TTestAnsiText = class(TTestCase)
  private
    FForm: TForm;
    function NewEditor(const Data: string; Unicode, BigEndian: Boolean;
      Tr: TTHCharset): TTHHexEditorEx;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TypeNamesAreUtf8;
    procedure WideConversions;
    procedure CharConversions;
    procedure ByteCase;
    procedure FindReplaceBytesDirect;
    procedure EditorPrepareMatchesReference;
    procedure UtilsPrepareMatchesReference;
    procedure PrepareLiterals;
    procedure ReplaceKeepsFindTables;
    procedure PrepareThenFind;
    procedure ConvertAnsiToUnicode;
    procedure ConvertUnicodeToAnsi;
    procedure ConvertUtf8;
    procedure ConvertSwapByteOrder;
    procedure ShownChars;
    procedure CodePageUtf8;
    procedure AnsiFileName;
    procedure TypedChars;
    procedure TypedCharOfByte;
    procedure TypedCharRoundTrip;
  end;

implementation

const
  // the character sets with one byte for a character come first
  TRANSLATIONS = 6;
  // utf-8: '', a, abc, ABC, ÄÖÜäöüß, €, ŠŒŽŸšœžÿ, Ж, a #0 b, a byte that is no
  // utf-8, and bytes
  SAMPLES: array[0..10] of string = (
    '', 'a', 'abc', 'ABC',
    #$C3#$84#$C3#$96#$C3#$9C#$C3#$A4#$C3#$B6#$C3#$BC#$C3#$9F,
    #$E2#$82#$AC,
    #$C5#$A0#$C5#$92#$C5#$BD#$C5#$B8#$C5#$A1#$C5#$93#$C5#$BE#$C3#$BF,
    #$D0#$96,
    'a'#0'b',
    'x'#$E4'y',
    #$41#$C4#$80#$8A#$9F#$FF#$00);
  UTF8_AE_UPPER = #$C3#$84; // Ä
  UTF8_AE_LOWER = #$C3#$A4; // ä
  UTF8_EURO = #$E2#$82#$AC;
  UTF8_Y_DIAERESIS_UPPER = #$C5#$B8; // Ÿ
  UTF8_ZHE = #$D0#$96; // Ж

function Hex(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    Result := Result + IntToHex(Ord(S[i]), 2);
end;

function AllBytes: string;
var
  i: Integer;
begin
  SetLength(Result, 256);
  for i := 0 to 255 do
    Result[i + 1] := Chr(i);
end;

function TableHex(const T: TTHFindTable): string;
var
  s: string;
begin
  SetString(s, PChar(@T[#0]), 256);
  Result := Hex(s);
end;

function Sentinel: TTHFindTable;
begin
  FillChar(Result, SizeOf(Result), $AA);
end;

function FromAnsi(Tr: TTHCharset; C: Char): Char;
begin
  Result := C;
  Result := Tr.TextToBytes(UnicodeString(AnsiByteToWide(C)))[1];
end;

// a second search preparation to compare with: the same as the editor method
// and the else branch of uUtils.Prepare_FindReplaceData, with the fields of the
// editor or the conversion of the caller
function RefBody(StrData: string; const IgnoreCase, IsText, Unicode,
  BigEndian: Boolean; Tr: TTHCharset; out ft, ftI: TTHFindTable): string;
var
  LWStrTemp: WideString;
  LIntLoop: Integer;
  c: Char;
  W: WideChar;
  b: Byte;
begin
  if IsText then
  begin
    if IgnoreCase then
      StrData := AnsiLowerCase(StrData);
    LWStrTemp := UTF8Decode(StrData);
    if not Unicode then
      StrData := Tr.TextToBytes(LWStrTemp);
  end
  else if IgnoreCase and (StrData <> '') then
  begin
    UniqueString(StrData);
    for LIntLoop := 1 to Length(StrData) do
      StrData[LIntLoop] := Char(Tr.ByteInCase(Ord(StrData[LIntLoop]), False));
  end;
  if (not IsText) or (not Unicode) then
    Result := StrData
  else
  begin
    if BigEndian then
      for LIntLoop := 1 to Length(LWStrTemp) do
        SwapWideChar(LWStrTemp[LIntLoop]);
    SetLength(Result, Length(LWStrTemp) * 2);
    Move(LWStrTemp[1], Result[1], Length(Result));
  end;
  for c := #0 to #255 do
  begin
    ft[c] := c;
    ftI[c] := c;
    if Tr = csAnsi then
      CharLowerBuffA(@ftI[c], 1)
    else
    begin
      W := Tr.ByteToChar(Ord(c));
      CharLowerBuffW(@W, 1);
      if Tr.CharToByte(W, b) and (Tr.ByteToChar(b) = W) then
        ftI[c] := Chr(b);
    end;
  end;
end;

function RefUtils(E: TCustomTHHexEditor; const StrData: string; IgnoreCase,
  IsText: Boolean; Charset: TTHCharset;
  out ft, ftI: TTHFindTable): string;
begin
  if Charset = nil then
    Charset := E.Charset;
  Result := RefBody(StrData, IgnoreCase, IsText, Charset.Wide, Charset.BigEndian,
    Charset, ft, ftI);
end;

procedure TTestAnsiText.SetUp;
begin
  FForm := TForm.CreateNew(nil);
end;

procedure TTestAnsiText.TearDown;
begin
  FreeAndNil(FForm);
end;

// an editor that is not shown; unicode needs data of even size first
function TTestAnsiText.NewEditor(const Data: string; Unicode, BigEndian: Boolean;
  Tr: TTHCharset): TTHHexEditorEx;
var
  m: TStringStream;
begin
  Result := TTHHexEditorEx.Create(FForm);
  Result.Parent := FForm;
  m := TStringStream.Create(Data);
  try
    Result.LoadFromStream(m);
  finally
    m.Free;
  end;
  if Unicode then
  begin
    if BigEndian then
      Result.Charset := csUtf16BE
    else
      Result.Charset := csUtf16LE;
  end
  else
    Result.Charset := Tr;
end;

// the editor states: ansi with each translation, unicode le and be
procedure EditorState(i: Integer; out Unicode, BigEndian: Boolean;
  out Tr: TTHCharset);
begin
  Unicode := i >= TRANSLATIONS;
  BigEndian := i > TRANSLATIONS;
  // utf-8 is between them, see tcUtf8
  Tr := CharsetAt(i + Ord(Unicode));
end;

// the lcl shows an ansi byte as ?
procedure TTestAnsiText.TypeNamesAreUtf8;
var
  i: Integer;
begin
  for i := 0 to DataTypeCount - 1 do
    AssertEquals(DataTypes(i).Id, 0, FindInvalidUTF8Codepoint(
      PChar(DataTypes(i).Name), Length(DataTypes(i).Name)) + 1);
  AssertEquals('+-', #$C2#$B1' BYTE (8 bits)', FindDataType('s8').Name);
end;

procedure TTestAnsiText.WideConversions;
var
  i: Integer;
  W: UnicodeString;
begin
  AssertEquals('empty', 0, Length(AnsiBytesToWide('')));
  AssertEquals('empty back', '', WideToAnsiBytes(''));
  AssertEquals('zero', '00', Hex(WideToAnsiBytes(#0)));
  // the two steps are the direct way plus utf-8
  AssertEquals('text', Hex(UTF8Encode(AnsiBytesToWide(AllBytes))), Hex(AnsiBytesToText(AllBytes)));
  AssertEquals('bytes', Hex(WideToAnsiBytes(UTF8Decode(UTF8_EURO + 'a'))),
    Hex(TextToAnsiBytes(UTF8_EURO + 'a')));
  if GetACP <> 1252 then
    Exit;
  W := AnsiBytesToWide(#$E4#$80);
  AssertEquals('length', 2, Length(W));
  AssertEquals('umlaut', $E4, Ord(W[1]));
  AssertEquals('euro', $20AC, Ord(W[2]));
  AssertEquals('umlaut euro zhe', 'E4803F', Hex(WideToAnsiBytes(#$E4#$20AC#$0416)));
  // a surrogate without its partner: '?' on the direct way
  AssertEquals('lone surrogate', '3F', Hex(WideToAnsiBytes(#$D800)));
  // every byte of 1252 comes back, and one byte is the same as a string of it
  AssertEquals('round trip', Hex(AllBytes), Hex(TextToAnsiBytes(AnsiBytesToText(AllBytes))));
  for i := 0 to 255 do
    AssertEquals('byte ' + IntToStr(i), Ord(AnsiBytesToWide(Chr(i))[1]),
      Ord(AnsiByteToWide(Chr(i))));
end;

procedure TTestAnsiText.CharConversions;
var
  b: Byte;
begin
  if GetACP <> 1252 then
    Exit;
  AssertTrue('euro', WideCharToAnsiByte(#$20AC, b));
  AssertEquals('euro byte', $80, b);
  AssertFalse('zhe', WideCharToAnsiByte(#$0416, b));
  AssertEquals('zhe byte', 0, b);
  // a real question mark is not the default character
  AssertTrue('question mark', WideCharToAnsiByte('?', b));
  AssertEquals('question mark byte', $3F, b);
end;

procedure TTestAnsiText.ByteCase;
var
  i: Integer;
  c: AnsiChar;
  s, r: string;
begin
  for i := 0 to 255 do
  begin
    c := Chr(i);
    CharLowerBuffA(@c, 1);
    AssertEquals('lower ' + IntToStr(i), Ord(c), Ord(AnsiByteLower(Chr(i))));
    c := Chr(i);
    CharUpperBuffA(@c, 1);
    AssertEquals('upper ' + IntToStr(i), Ord(c), Ord(AnsiByteUpper(Chr(i))));
  end;
  s := AllBytes;
  r := s;
  UniqueString(r);
  CharLowerBuffA(PAnsiChar(r), Length(r));
  AnsiBytesLower(s);
  AssertEquals('buffer', Hex(r), Hex(s));
  s := '';
  AnsiBytesLower(s);
  AssertEquals('empty', '', s);
  // a constant is not changed in place
  r := 'ABC';
  s := r;
  AnsiBytesLower(s);
  AssertEquals('copy', 'abc', s);
  AssertEquals('original', 'ABC', r);
  if GetACP <> 1252 then
    Exit;
  AssertEquals('lower C4', $E4, Ord(AnsiByteLower(#$C4)));
  AssertEquals('lower 8A', $9A, Ord(AnsiByteLower(#$8A)));
  AssertEquals('lower 9F', $FF, Ord(AnsiByteLower(#$9F)));
  AssertEquals('lower D7', $D7, Ord(AnsiByteLower(#$D7)));
  AssertEquals('lower DF', $DF, Ord(AnsiByteLower(#$DF)));
  AssertEquals('upper E4', $C4, Ord(AnsiByteUpper(#$E4)));
  AssertEquals('upper FF', $9F, Ord(AnsiByteUpper(#$FF)));
  AssertEquals('upper DF', $DF, Ord(AnsiByteUpper(#$DF)));
  AssertEquals('upper F7', $F7, Ord(AnsiByteUpper(#$F7)));
end;

procedure TTestAnsiText.FindReplaceBytesDirect;
var
  si, t: Integer;
  ic, tx: Boolean;
  c: TTHCharset;
  ft, ftI, mt, mtI: TTHFindTable;
begin
  // the function without an editor is the old body, the tables as well
  for t := 0 to CharsetCount - 1 do
  begin
    c := CharsetAt(t);
    if c.MultiByte then
      Continue;
    MakeFindTables(c, mt, mtI);
    for si := 0 to High(SAMPLES) do
      for ic := False to True do
        for tx := False to True do
          if SAMPLES[si] = '' then
            AssertEquals('empty', '', FindReplaceBytes('', ic, tx, c))
          else
            AssertEquals(Format('tr %d sample %d', [t, si]),
              Hex(RefBody(SAMPLES[si], ic, tx, c.Wide, c.BigEndian, c, ft, ftI)),
              Hex(FindReplaceBytes(SAMPLES[si], ic, tx, c)));
    RefBody('a', False, False, False, False, c, ft, ftI);
    AssertEquals('table ' + IntToStr(t), TableHex(ft), TableHex(mt));
    AssertEquals('table i ' + IntToStr(t), TableHex(ftI), TableHex(mtI));
  end;
end;

procedure TTestAnsiText.EditorPrepareMatchesReference;
var
  st, si: Integer;
  ic, tx, uc, be: Boolean;
  tr: TTHCharset;
  E: TTHHexEditorEx;
  ft, ftI: TTHFindTable;
  s, r, msg: string;
begin
  for st := 0 to TRANSLATIONS + 1 do
  begin
    EditorState(st, uc, be, tr);
    E := NewEditor('xxyy', uc, be, tr);
    try
      for si := 0 to High(SAMPLES) do
        for ic := False to True do
          for tx := False to True do
          begin
            msg := Format('state %d sample %d case %d text %d',
              [st, si, Ord(ic), Ord(tx)]);
            E.SetFindTables(Sentinel, Sentinel);
            s := E.PrepareFindReplaceData(SAMPLES[si], ic, tx);
            if SAMPLES[si] = '' then
            begin
              AssertEquals(msg + ' empty', '', s);
              AssertEquals(msg + ' tables kept', TableHex(Sentinel), TableHex(E.FindTable));
              AssertEquals(msg + ' tables i kept', TableHex(Sentinel), TableHex(E.FindTableI));
            end
            else
            begin
              r := RefBody(SAMPLES[si], ic, tx, E.Charset.Wide, E.Charset.BigEndian,
                E.Charset, ft, ftI);
              AssertEquals(msg, Hex(r), Hex(s));
              AssertEquals(msg + ' table', TableHex(ft), TableHex(E.FindTable));
              AssertEquals(msg + ' table i', TableHex(ftI), TableHex(E.FindTableI));
            end;
          end;
    finally
      E.Free;
    end;
  end;
end;

procedure TTestAnsiText.UtilsPrepareMatchesReference;
var
  st, si, ck: Integer;
  ic, tx, uc, be: Boolean;
  tr: TTHCharset;
  conv: TTHCharset;
  E: TTHHexEditorEx;
  ft, ftI: TTHFindTable;
  s, r, msg: string;
begin
  for st := 0 to TRANSLATIONS + 1 do
  begin
    EditorState(st, uc, be, tr);
    E := NewEditor('xxyy', uc, be, tr);
    try
      // that of the editor, then each one
      for ck := -1 to CharsetCount - 1 do
      begin
        if ck < 0 then
          conv := nil
        else
          conv := CharsetAt(ck);
        if (conv <> nil) and conv.MultiByte then
          Continue;
        for si := 0 to High(SAMPLES) do
          for ic := False to True do
            for tx := False to True do
            begin
              msg := Format('state %d conv %d sample %d case %d text %d',
                [st, ck, si, Ord(ic), Ord(tx)]);
              E.SetFindTables(Sentinel, Sentinel);
              s := Prepare_FindReplaceData(E, SAMPLES[si], ic, tx, conv);
              if SAMPLES[si] = '' then
              begin
                AssertEquals(msg + ' empty', '', s);
                AssertEquals(msg + ' tables kept', TableHex(Sentinel), TableHex(E.FindTable));
                AssertEquals(msg + ' tables i kept', TableHex(Sentinel), TableHex(E.FindTableI));
              end
              else
              begin
                r := RefUtils(E, SAMPLES[si], ic, tx, conv, ft, ftI);
                AssertEquals(msg, Hex(r), Hex(s));
                AssertEquals(msg + ' table', TableHex(ft), TableHex(E.FindTable));
                AssertEquals(msg + ' table i', TableHex(ftI), TableHex(E.FindTableI));
              end;
            end;
      end;
      // the editor itself is not changed
      AssertEquals('unicode kept', uc, E.Charset.Wide);
      AssertEquals('big endian kept', be, E.Charset.BigEndian);
      AssertTrue('translation kept', E.Charset = tr);
    finally
      E.Free;
    end;
  end;
end;

procedure TTestAnsiText.PrepareLiterals;
var
  E: TTHHexEditorEx;
  c: Char;
begin
  if GetACP <> 1252 then
    Exit;
  E := NewEditor('xxyy', False, False, csAnsi);
  try
    AssertEquals('text', 'C4', Hex(E.PrepareFindReplaceData(UTF8_AE_UPPER, False, True)));
    AssertEquals('text no case', 'E4', Hex(E.PrepareFindReplaceData(UTF8_AE_UPPER, True, True)));
    AssertEquals('bytes no case', 'E461', Hex(E.PrepareFindReplaceData(#$C4#$41, True, False)));
    AssertEquals('bytes', 'C441', Hex(E.PrepareFindReplaceData(#$C4#$41, False, False)));
    AssertEquals('y diaeresis no case', 'FF',
      Hex(E.PrepareFindReplaceData(UTF8_Y_DIAERESIS_UPPER, True, True)));
    AssertEquals('no ansi form', '3F', Hex(E.PrepareFindReplaceData(UTF8_ZHE, False, True)));
    AssertEquals('table i C4', 'E4', Hex(E.FindTableI[#$C4]));
    AssertEquals('table i 9F', 'FF', Hex(E.FindTableI[#$9F]));
    AssertEquals('table i DF', 'DF', Hex(E.FindTableI[#$DF]));
    for c := #0 to #255 do
      AssertEquals('table identity', Ord(c), Ord(E.FindTable[c]));
    AssertEquals('euro le', 'AC20',
      Hex(Prepare_FindReplaceData(E, UTF8_EURO, False, True, csUtf16LE)));
    AssertEquals('euro be', '20AC',
      Hex(Prepare_FindReplaceData(E, UTF8_EURO, False, True, csUtf16BE)));
    // dos: compared with the translation, the oem code page decides
    AssertEquals('dos', Hex(FromAnsi(csDos, #$E4)),
      Hex(Prepare_FindReplaceData(E, UTF8_AE_LOWER, False, True, csDos)));
    AssertEquals('dos table i', Hex(FromAnsi(csDos, #$E4)),
      Hex(E.FindTableI[FromAnsi(csDos, #$C4)]));
  finally
    E.Free;
  end;
end;

procedure TTestAnsiText.ReplaceKeepsFindTables;
var
  E: TTHHexEditorEx;
  dos: string;
begin
  // the replace data are prepared after the find data (Replace, Replace all);
  // they must not replace the find tables, so the replace passes
  // SetTables = False
  E := NewEditor('xxyy', False, False, csDos);
  try
    Prepare_FindReplaceData(E, 'a', True, True, nil);
    dos := TableHex(E.FindTableI);
    AssertEquals('dos table', Hex(FromAnsi(csDos, 'a')),
      Hex(E.FindTableI[FromAnsi(csDos, 'A')]));
    // replace with nothing: the tables stay
    Prepare_FindReplaceData(E, '', False, True, csAnsi);
    AssertEquals('empty keeps', dos, TableHex(E.FindTableI));
    // the replace data (as Replace and Replace all prepare them): tables stay
    Prepare_FindReplaceData(E, 'x', False, True, csAnsi, False);
    AssertEquals('replace keeps', dos, TableHex(E.FindTableI));
    // the data to find (the default) still set the tables of their conversion
    Prepare_FindReplaceData(E, 'x', False, True, csAnsi);
    AssertEquals('asis table', 'E4', Hex(E.FindTableI[#$C4]));
    AssertEquals('asis table a', '61', Hex(E.FindTableI['A']));
  finally
    E.Free;
  end;
end;

procedure TTestAnsiText.PrepareThenFind;
var
  E: TTHHexEditorEx;
  s: string;
begin
  // dos: the upper case umlaut finds the lower case byte of the oem code page
  E := NewEditor('xx' + FromAnsi(csDos, #$E4) + 'yy', False, False, csDos);
  try
    s := Prepare_FindReplaceData(E, UTF8_AE_UPPER, True, True, nil);
    AssertEquals('dos no case', 2, E.Find(PChar(s), Length(s), 0, E.DataSize - 1, True));
    s := Prepare_FindReplaceData(E, 'x*y', False, True, nil);
    AssertEquals('dos wildcard', 1,
      E.FindWithWildcard(PChar(s), Length(s), 0, E.DataSize - 1, False, '*'));
  finally
    E.Free;
  end;
  // unicode le
  E := NewEditor('x'#0#$C4#0'y'#0, True, False, csAnsi);
  try
    s := Prepare_FindReplaceData(E, UTF8_AE_UPPER, False, True, nil);
    AssertEquals('le bytes', 'C400', Hex(s));
    AssertEquals('le', 2, E.Find(PChar(s), Length(s), 0, E.DataSize - 1, False));
    s := Prepare_FindReplaceData(E, UTF8_AE_LOWER, True, True, nil);
    AssertEquals('le no case', 2, E.Find(PChar(s), Length(s), 0, E.DataSize - 1, True));
    s := E.PrepareFindReplaceData(UTF8_AE_UPPER, False, True);
    AssertEquals('le editor', 2, E.Find(PChar(s), Length(s), 0, E.DataSize - 1, False));
  finally
    E.Free;
  end;
  // unicode be
  E := NewEditor(#0'x'#0#$C4#0'y', True, True, csAnsi);
  try
    s := Prepare_FindReplaceData(E, UTF8_AE_LOWER, True, True, nil);
    AssertEquals('be bytes', '00E4', Hex(s));
    AssertEquals('be no case', 2, E.Find(PChar(s), Length(s), 0, E.DataSize - 1, True));
  finally
    E.Free;
  end;
end;

procedure TTestAnsiText.ConvertAnsiToUnicode;
var
  S, W8, le, be: string;
  W: UnicodeString;
  i: Integer;
begin
  // the way through utf-8 is the reference
  S := AllBytes;
  W := UTF8Decode(AnsiBytesToText(S));
  SetString(le, PChar(@W[1]), Length(W) * 2);
  for i := 1 to Length(W) do
    W[i] := WideChar(Swap(Word(W[i])));
  SetString(be, PChar(@W[1]), Length(W) * 2);
  AssertEquals('le', Hex(le), Hex(TextConvertI(S, TEXTCONVERT_ANSI, TEXTCONVERT_UTF16LE)));
  AssertEquals('be', Hex(be), Hex(TextConvertI(S, TEXTCONVERT_ANSI, TEXTCONVERT_UTF16BE)));
  // and back
  AssertEquals('round trip le', Hex(TextToAnsiBytes(AnsiBytesToText(S))),
    Hex(TextConvertI(le, TEXTCONVERT_UTF16LE, TEXTCONVERT_ANSI)));
  AssertEquals('round trip be', Hex(TextToAnsiBytes(AnsiBytesToText(S))),
    Hex(TextConvertI(be, TEXTCONVERT_UTF16BE, TEXTCONVERT_ANSI)));
  // dos: not through the ansi code page
  AssertEquals('dos and back', Hex(S), Hex(TextConvertI(TextConvertI(S, TEXTCONVERT_DOS8,
    TEXTCONVERT_UTF16LE), TEXTCONVERT_UTF16LE, TEXTCONVERT_DOS8)));
  if GetACP = 1252 then
    AssertEquals('euro', 'AC20E400', Hex(TextConvertI(#$80#$E4, TEXTCONVERT_ANSI,
      TEXTCONVERT_UTF16LE)));
end;

procedure TTestAnsiText.ConvertUtf8;
const
  // a, umlaut, euro, a character beyond U+FFFF
  U8 = 'a'#$C3#$A4#$E2#$82#$AC#$F0#$9F#$98#$80;
  LE = 'a'#0#$E4#0#$AC#$20#$3D#$D8#$00#$DE;
  BE = #0'a'#0#$E4#$20#$AC#$D8#$3D#$DE#$00;
var
  S: string;
begin
  AssertEquals('from le', Hex(U8), Hex(TextConvertI(LE, TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF8)));
  AssertEquals('from be', Hex(U8), Hex(TextConvertI(BE, TEXTCONVERT_UTF16BE, TEXTCONVERT_UTF8)));
  AssertEquals('to le', Hex(LE), Hex(TextConvertI(U8, TEXTCONVERT_UTF8, TEXTCONVERT_UTF16LE)));
  AssertEquals('to be', Hex(BE), Hex(TextConvertI(U8, TEXTCONVERT_UTF8, TEXTCONVERT_UTF16BE)));
  S := AllBytes;
  AssertEquals('ansi', Hex(AnsiBytesToText(S)), Hex(TextConvertI(S, TEXTCONVERT_ANSI, TEXTCONVERT_UTF8)));
  AssertEquals('ansi back', Hex(TextToAnsiBytes(AnsiBytesToText(S))),
    Hex(TextConvertI(AnsiBytesToText(S), TEXTCONVERT_UTF8, TEXTCONVERT_ANSI)));
  AssertEquals('dos', Hex(#$C3#$9C), Hex(TextConvertI(#$9A, TEXTCONVERT_DOS8, TEXTCONVERT_UTF8)));
  AssertEquals('lone surrogates', Hex('a'#$EF#$BF#$BD'b'#$EF#$BF#$BD), Hex(TextConvertI(
    'a'#0#$3D#$D8'b'#0#$00#$DE, TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF8)));
  AssertEquals('odd byte', 'a', TextConvertI('a'#0'b', TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF8));
  AssertEquals('empty', '', TextConvertI('', TEXTCONVERT_UTF8, TEXTCONVERT_UTF8));
end;

procedure TTestAnsiText.ConvertUnicodeToAnsi;
var
  W: UnicodeString;
  s: string;
begin
  if GetACP <> 1252 then
    Exit;
  AssertEquals('euro umlaut zhe', '80E43F', Hex(TextConvertI(#$AC#$20#$E4#$00#$16#$04,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_ANSI)));
  AssertEquals('zero', '410042', Hex(TextConvertI('A'#0#0#0'B'#0,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_ANSI)));
  // a pair of surrogates (U+1F600) is one character
  W := #$D83D#$DE00;
  SetLength(s, 8);
  SetLength(s, WideCharToMultiByte(CP_ACP, 0, PWideChar(W), Length(W), PAnsiChar(s),
    Length(s), nil, nil));
  AssertEquals('pair', Hex(s), Hex(TextConvertI(#$3D#$D8#$00#$DE,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_ANSI)));
  // a lone surrogate becomes '?'
  AssertEquals('lone high', '3F41', Hex(TextConvertI(#$00#$D8'A'#0,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_ANSI)));
  AssertEquals('lone low', '413F', Hex(TextConvertI('A'#0#$00#$DC,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_ANSI)));
  AssertEquals('lone high be', '3F41', Hex(TextConvertI(#$D8#$00#0'A',
    TEXTCONVERT_UTF16BE, TEXTCONVERT_ANSI)));
end;

procedure TTestAnsiText.ConvertSwapByteOrder;
var
  s: string;
begin
  AssertEquals('le to be', '00410042', Hex(TextConvertI('A'#0'B'#0,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF16BE)));
  AssertEquals('be to le', '41004200', Hex(TextConvertI(#0'A'#0'B',
    TEXTCONVERT_UTF16BE, TEXTCONVERT_UTF16LE)));
  // the swap ends with the last whole word: the zero behind the string and the
  // byte after it stay
  s := TextConvertI('A'#0'B'#0, TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF16BE);
  AssertEquals('length', 4, Length(s));
  AssertEquals('terminated', 0, Ord(PChar(s)[4]));
  s := TextConvertI('A'#0'B', TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF16BE);
  AssertEquals('odd', '004142', Hex(s));
  AssertEquals('odd terminated', 0, Ord(PChar(s)[3]));
  AssertEquals('one byte', '41', Hex(TextConvertI('A', TEXTCONVERT_UTF16LE,
    TEXTCONVERT_UTF16BE)));
  AssertEquals('same order', '41004200', Hex(TextConvertI('A'#0'B'#0,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF16LE)));
end;

type
  // MaskChar is protected in TTHHexEditorEx
  TEditorAccess = class(TTHHexEditorEx);

// windows with utf-8 as ansi code page
procedure TTestAnsiText.CodePageUtf8;
var
  B: Byte;
  I: Integer;
begin
  AssertEquals('three bytes each', 'E282ACE282ACE282AC',
    Hex(WideToAnsiBytes(#$20AC#$20AC#$20AC, 65001)));
  AssertEquals('ansi', '80E4', Hex(WideToAnsiBytes(#$20AC#$00E4, 1252)));
  for I := $100 to $17F do
    AssertFalse('no single byte', TypedCharToAnsiByte(I, B, 65001));
end;

procedure TTestAnsiText.AnsiFileName;
const
  W = #$00E4'-'#$20AC'-'#$0416'.bin';
  EMOJI = #$D83D#$DE00;
begin
  AssertEquals('ansi', 'E42D802D5F2E62696E', Hex(WideToAnsiFileName(W, 259, 1252)));
  AssertEquals('utf-8', 'C3A42DE282AC2DD0962E62696E', Hex(WideToAnsiFileName(W, 259, 65001)));
  AssertEquals('empty', '', Hex(WideToAnsiFileName('', 259, 65001)));
  AssertEquals('cut ansi', 'E42D80', Hex(WideToAnsiFileName(W, 3, 1252)));
  AssertEquals('cut before the euro', 'C3A42D', Hex(WideToAnsiFileName(W, 5, 65001)));
  AssertEquals('pair', '61F09F9880', Hex(WideToAnsiFileName('a' + EMOJI, 5, 65001)));
  AssertEquals('cut before the pair', '61', Hex(WideToAnsiFileName('a' + EMOJI, 4, 65001)));
end;

// the characters shown for the bytes in the views with one byte for each
procedure TTestAnsiText.ShownChars;
var
  E: TTHHexEditorEx;
  tr: TTHCharset;
  t, b: Integer;
  want: Word;
begin
  E := NewEditor('xxyy', False, False, csAnsi);
  try
    for t := 0 to TRANSLATIONS - 1 do
    begin
      tr := CharsetAt(t);
      E.Charset := tr;
      for b := 0 to 255 do
      begin
        want := Ord(tr.ByteToChar(b));
        if (want < 32) or ((tr = csAscii) and (b > 127)) then
          want := Ord('.');
        AssertEquals(Format('%d %d', [t, b]), want, Ord(E.ShownChar(b)));
      end;
    end;
  finally
    E.Free;
  end;
end;

// the characters SendCharacters types for a text: valid utf-8 as
// one character, every other byte as a code below 256
procedure TTestAnsiText.TypedChars;

  function Codes(const S: RawByteString): string;
  var
    c: TTypedCharCodes;
    i: Integer;
  begin
    c := TextToTypedChars(S);
    Result := '';
    for i := 0 to High(c) do
      Result := Result + IntToHex(c[i], 4) + ' ';
    Result := TrimRight(Result);
  end;

begin
  AssertEquals('empty', '', Codes(''));
  AssertEquals('ascii', '0061 0062 0063', Codes('abc'));
  AssertEquals('umlaut', '00E4', Codes(#$C3#$A4));
  AssertEquals('euro', '20AC', Codes(#$E2#$82#$AC));
  AssertEquals('lone byte', '00E4', Codes(#$E4));
  AssertEquals('cut at the end', '0061 00C3', Codes('a'#$C3));
  AssertEquals('cut three bytes', '00E2 0082', Codes(#$E2#$82));
  AssertEquals('overlong two', '00C0 0080', Codes(#$C0#$80));
  AssertEquals('overlong C1', '00C1 00BF', Codes(#$C1#$BF));
  AssertEquals('overlong three', '00E0 0080 0080', Codes(#$E0#$80#$80));
  AssertEquals('surrogate', '00ED 00A0 0080', Codes(#$ED#$A0#$80));
  AssertEquals('beyond U+10FFFF', '00F4 0090 0080 0080', Codes(#$F4#$90#$80#$80));
  AssertEquals('no lead byte F5', '00F5 0080 0080 0080', Codes(#$F5#$80#$80#$80));
  AssertEquals('overlong four', '00F0 0080 0080 0080', Codes(#$F0#$80#$80#$80));
  AssertEquals('beyond U+FFFF: two surrogates', 'D83D DE00', Codes(#$F0#$9F#$98#$80));
  AssertEquals('last character', 'DBFF DFFF', Codes(#$F4#$8F#$BF#$BF));
  AssertEquals('trail byte alone', '0080', Codes(#$80));
  AssertEquals('bad trail byte', '00C3 0041', Codes(#$C3'A'));
  AssertEquals('mixed', '0061 00E4 0062', Codes('a'#$C3#$A4'b'));
  AssertEquals('raw bytes', '00E4 0080 00FF', Codes(#$E4#$80#$FF));
  AssertEquals('cjk', '4E2D', Codes(#$E4#$B8#$AD));
  AssertEquals('control', '0000 0008 000D', Codes(#0#8#13));
end;

// the character code of a byte of the key map, with the code page
// given, so that other ansi code pages are covered
procedure TTestAnsiText.TypedCharOfByte;

  procedure Check(CP: Cardinal; B: Byte; Unicode: Boolean; Want: Word);
  begin
    AssertEquals(Format('cp %d byte %.2x unicode %d', [CP, B, Ord(Unicode)]),
      Want, AnsiByteToTypedChar(B, Unicode, CP));
  end;

begin
  if IsValidCodePage(1252) then
  begin
    Check(1252, $41, False, $41);
    Check(1252, $41, True, $41);
    Check(1252, $E4, False, $E4);
    Check(1252, $E4, True, $E4);
    Check(1252, $80, False, $20AC);
    Check(1252, $80, True, $20AC);
    Check(1252, $81, False, $81);
  end;
  // the character of the byte is another code below 256
  if IsValidCodePage(1255) then
  begin
    Check(1255, $AA, False, $AA);
    Check(1255, $AA, True, $D7);
    Check(1255, $BA, False, $BA);
    Check(1255, $BA, True, $F7);
  end;
  if IsValidCodePage(1257) then
  begin
    Check(1257, $A8, False, $A8);
    Check(1257, $A8, True, $D8);
  end;
  // a lead byte alone; in unicode windows may give its default character
  if IsValidCodePage(932) then
    Check(932, $82, False, $82);
end;

procedure TTestAnsiText.TypedCharRoundTrip;
const
  PAGES: array[0..11] of Cardinal = (874, 932, 936, 1250, 1251, 1252, 1253, 1254,
    1255, 1256, 1257, 1258);
var
  i, b: Integer;
  x: Byte;
  msg: string;
begin
  for i := 0 to High(PAGES) do
  begin
    if not IsValidCodePage(PAGES[i]) then
      Continue;
    for b := 0 to 255 do
    begin
      msg := Format('cp %d byte %.2x', [PAGES[i], b]);
      AssertTrue(msg, TypedCharToAnsiByte(AnsiByteToTypedChar(b, False, PAGES[i]),
        x, PAGES[i]));
      AssertEquals(msg, b, x);
    end;
  end;
  if IsValidCodePage(1252) then
  begin
    AssertFalse('zhe', TypedCharToAnsiByte($416, x, 1252));
    AssertTrue('A with macron', TypedCharToAnsiByte($100, x, 1252));
    AssertEquals('best fit', $41, x);
  end;
end;

initialization
  RegisterTest(TTestAnsiText);
end.
