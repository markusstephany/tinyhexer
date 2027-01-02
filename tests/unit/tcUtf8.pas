(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ utf-8 as character set of the data: the character pane, typing, find and replace,
  regular expressions, converting, strings and export }
unit tcUtf8;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Forms, Graphics, Messages, fpcunit, testregistry, THHexEditor,
  THHexEditorEx, THCharsets, uUtils, uDataConv, uRegExpSearch, uExtractStrings,
  uEditorExport;

type
  TTestUtf8 = class(TTestCase)
  private
    FForm: TForm;
    FEd: TTHHexEditorEx;
    procedure Load(const S: string);
    function Content: string;
    // the pane; ~ stands for the dot of a following byte
    function Pane: string;
    procedure TypeText(const S: string);
    // place and bytes of the text found
    function Find(const What: string; IgnoreCase: Boolean = False;
      const Wildcard: string = ''; Start: Integer = 0): string;
    function Strings(const S: string; MinLength: Integer; const Chars: string = '';
      MaxText: Integer = 0): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Decode;
    procedure Texts;
    procedure Convert;
    procedure Cells;
    procedure CellsAtTheEdges;
    procedure Overwrite;
    procedure OverwriteNeedsPlace;
    procedure Insert;
    procedure FindExact;
    procedure FindIgnoreCase;
    procedure FindWildcard;
    procedure Expressions;
    procedure ExpressionSets;
    procedure ExpressionBytes;
    procedure ExpressionErrors;
    procedure ExtractTexts;
    procedure ExportRow;
  end;

implementation

const
  AE = #$C3#$A4;       // ä
  AE_UP = #$C3#$84;    // Ä
  SZ = #$C3#$9F;       // ß
  // a letter with two bytes, and its small one with three
  A_UP = #$C8#$BA;
  A_LOW = #$E2#$B1#$A5;
  EURO = #$E2#$82#$AC;
  SMILE = #$F0#$9F#$98#$80;

procedure TTestUtf8.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FEd := TTHHexEditorEx.Create(FForm);
  FEd.Parent := FForm;
  FEd.BytesPerRow := 8;
  FEd.BytesPerColumn := 2;
  FEd.ShowRuler := False;
  FEd.Charset := csUtf8;
end;

procedure TTestUtf8.TearDown;
begin
  FForm.Free;
end;

procedure TTestUtf8.Load(const S: string);
var
  M: TMemoryStream;
begin
  M := TMemoryStream.Create;
  try
    M.WriteBuffer(S[1], Length(S));
    M.Position := 0;
    FEd.LoadFromStream(M);
  finally
    M.Free;
  end;
end;

function TTestUtf8.Content: string;
begin
  SetLength(Result, FEd.DataSize);
  if Result <> '' then
    FEd.ReadBuffer(Result[1], 0, Length(Result));
end;

function TTestUtf8.Pane: string;
var
  i: Integer;
  Follows: Boolean;
  W: UnicodeString;
begin
  Result := '';
  for i := 0 to FEd.DataSize - 1 do
  begin
    W := FEd.CellText(i, Follows);
    if Follows then
    begin
      AssertEquals('dot', $B7, Ord(W[1]));
      Result := Result + '~';
    end
    else
      Result := Result + UTF8Encode(W);
  end;
end;

procedure TTestUtf8.TypeText(const S: string);
var
  M: TWMChar;
  W: UnicodeString;
  i: Integer;
begin
  FEd.InCharField := True;
  W := UTF8Decode(S);
  for i := 1 to Length(W) do
  begin
    FillChar(M, SizeOf(M), 0);
    M.Msg := WM_CHAR;
    M.CharCode := Ord(W[i]);
    FEd.TypeChar(M);
  end;
end;

function TTestUtf8.Find(const What: string; IgnoreCase: Boolean; const Wildcard: string;
  Start: Integer): string;
var
  s: string;
  p: Int64;
begin
  s := Prepare_FindReplaceData(FEd, What, IgnoreCase, True, nil);
  if Wildcard = '' then
    p := FEd.Find(PChar(s), Length(s), Start, FEd.DataSize - 1, IgnoreCase)
  else
    p := FEd.FindWithWildcard(PChar(s), Length(s), Start, FEd.DataSize - 1, IgnoreCase,
      Prepare_FindWildcard(FEd, Wildcard, IgnoreCase, nil), Wildcard[1] = '''');
  if p < 0 then
    Result := 'none'
  else
    Result := Format('%d %d', [p, FEd.FoundLen]);
end;

procedure TTestUtf8.Decode;

  procedure Check(const S: string; ALen: Integer; ACode: Cardinal = 0);
  var
    C: Cardinal;
  begin
    AssertEquals('bytes', ALen, Utf8CharAt(@S[1], Length(S), C));
    if ALen > 0 then
      AssertEquals('code', ACode, C);
  end;

begin
  Check('a' + AE, 1, Ord('a'));
  Check(AE, 2, $E4);
  Check(EURO, 3, $20AC);
  Check(SMILE, 4, $1F600);
  Check(#$F4#$8F#$BF#$BF, 4, $10FFFF);
  // cut off, no beginning, longer than needed, surrogate, too large
  Check(#$C3, 0);
  Check(#$C3'a', 0);
  Check(#$E2#$82, 0);
  Check(#$A4, 0);
  Check(#$C0#$80, 0);
  Check(#$E0#$80#$80, 0);
  Check(#$F0#$80#$80#$80, 0);
  Check(#$ED#$A0#$80, 0);
  Check(#$F4#$90#$80#$80, 0);
  Check(#$FF, 0);
end;

procedure TTestUtf8.Texts;
var
  S: string;
  W: UnicodeString;
begin
  S := 'a' + AE + EURO + SMILE;
  W := csUtf8.BytesToText(S);
  AssertEquals('units', 5, Length(W));
  AssertTrue('and back', csUtf8.TextToBytes(W) = S);
  AssertTrue('invalid', csUtf8.BytesToText(#$C3'b'#$FF) = #$FFFD'b'#$FFFD);
  AssertTrue('half a pair', csUtf8.TextToBytes(#$D83D'b') = #$EF#$BF#$BD'b');
  AssertTrue('empty', csUtf8.BytesToText('') = '');
end;

procedure TTestUtf8.Convert;

  procedure Check(const S: string; A, B: TTHCharset; const Want: string);
  begin
    AssertTrue(A.Name + ' - ' + B.Name, TextConvert(PChar(S), Length(S), A, B) = Want);
    AssertFalse('other size', SameSize(A, B));
  end;

begin
  Check(#$E4, csMac, csUtf8, UTF8Encode(csMac.BytesToText(#$E4)));
  Check(AE, csUtf8, csUtf16LE, #$E4#0);
  Check(AE, csUtf8, csUtf16BE, #0#$E4);
  Check(#$E4#0, csUtf16LE, csUtf8, AE);
  Check(EURO + 'x', csUtf8, csMac, #$DB'x');
  Check(SMILE, csUtf8, csUtf16BE, #$D8#$3D#$DE#$00);
  // no such character there
  Check(#$D0#$96, csUtf8, csMac, '?');
  AssertTrue('from a script', TextConvertI(AE, TEXTCONVERT_UTF8, TEXTCONVERT_DOS8) =
    csDos.TextToBytes(#$E4));
end;

procedure TTestUtf8.Cells;
begin
  Load(AE + 'b' + EURO + SMILE + 'c');
  AssertEquals(AE + '~b' + EURO + '~~' + SMILE + '~~~c', Pane);
  // invalid bytes show the mask
  Load('a'#$A4'b'#$C3'c'#$E2#$82'd'#$C0#$80);
  AssertEquals('a.b.c..d..', Pane);
  // one byte too many behind a character
  Load(AE + #$A4);
  AssertEquals(AE + '~.', Pane);
  // control characters as in the other sets
  Load(#1'a'#10);
  AssertEquals('.a.', Pane);
end;

procedure TTestUtf8.CellsAtTheEdges;
begin
  Load(#$82#$AC'a' + #$E2#$82);
  AssertEquals('..a..', Pane);
  // a character over two rows
  Load('1234567' + SMILE);
  AssertEquals('1234567' + SMILE + '~~~', Pane);
end;

procedure TTestUtf8.Overwrite;
begin
  Load('abcdef');
  FEd.InsertMode := False;
  FEd.Seek(1, soFromBeginning);
  TypeText(EURO + 'x');
  AssertEquals('a' + EURO + 'xf', Content);
  AssertEquals('cursor', 5, FEd.GetCursorPos);
  AssertTrue('marked', FEd.ByteChanged[1] and FEd.ByteChanged[3] and not FEd.ByteChanged[5]);
  FEd.Undo;
  AssertEquals('one step for the character', 'a' + EURO + 'ef', Content);
  FEd.Undo;
  AssertEquals('abcdef', Content);
  FEd.Redo;
  AssertEquals('a' + EURO + 'ef', Content);
  // the rest of a character stays
  Load(EURO + 'z');
  FEd.InsertMode := False;
  FEd.Seek(0, soFromBeginning);
  TypeText('a');
  AssertEquals('a'#$82#$AC'z', Content);
  AssertEquals('a..z', Pane);
end;

procedure TTestUtf8.OverwriteNeedsPlace;
begin
  Load('abc');
  FEd.InsertMode := False;
  FEd.Seek(2, soFromBeginning);
  TypeText(AE);
  AssertEquals('not a part of it', 'abc', Content);
  TypeText('z');
  AssertEquals('abz', Content);
  FEd.Seek(0, soFromBeginning);
  TypeText(SMILE);
  AssertEquals('abz', Content);
end;

procedure TTestUtf8.Insert;
begin
  Load('ab');
  FEd.InsertMode := True;
  FEd.Seek(1, soFromBeginning);
  TypeText(AE + SMILE + 'c');
  AssertEquals('a' + AE + SMILE + 'cb', Content);
  AssertEquals('cursor', 8, FEd.GetCursorPos);
  FEd.Undo;
  FEd.Undo;
  AssertEquals('a' + AE + 'b', Content);
end;

procedure TTestUtf8.FindExact;
begin
  Load('x' + AE_UP + AE + EURO);
  AssertEquals('3 2', Find(AE));
  AssertEquals('5 3', Find(EURO));
  AssertEquals('none', Find('y'));
  AssertEquals('none', Find(SMILE));
end;

procedure TTestUtf8.FindIgnoreCase;
begin
  Load('x' + AE_UP + 'B' + AE + 'b');
  AssertEquals('1 3', Find(AE + 'b', True));
  AssertEquals('1 3', Find(AE_UP + 'B', True));
  AssertEquals('4 3', Find(AE + 'B', True, '', 2));
  AssertEquals('none', Find(AE + 'B', True, '', 5));
  // the other case has another number of bytes
  Load('a' + A_UP + 'c' + A_LOW);
  AssertEquals('1 3', Find(A_LOW + 'C', True));
  AssertEquals('4 3', Find(A_UP, True, '', 2));
  AssertEquals('3 4', Find('c' + A_UP, True));
  // beyond U+FFFF there is no case
  Load('A' + SMILE);
  AssertEquals('0 5', Find('a' + SMILE, True));
  // nothing that is cut off
  Load('a'#$C3);
  AssertEquals('none', Find('a' + AE, True));
end;

procedure TTestUtf8.FindWildcard;
begin
  Load('a' + EURO + 'b a' + AE + 'b a'#$FF'b');
  AssertEquals('one character', '0 5', Find('a?b', False, '''?'));
  AssertEquals('6 4', Find('A?B', True, '''?', 1));
  AssertEquals('a byte is none', 'none', Find('a?b', False, '''?', 7));
  AssertEquals('hex: a byte', '11 3', Find('a?b', False, '3F'));
  AssertEquals('11 3', Find('A?B', True, '3F'));
  // the byte within a character
  AssertEquals('0 5', Find('a' + EURO + 'b', True, '82'));
end;

function RE(const ARule, AText: string; AOptions: TRegExpOptions = []): string;
var
  r: TByteRegExp;
  LStart, LLength: PtrInt;
begin
  r := TByteRegExp.Create(ARule, AOptions + [roUtf8]);
  try
    if r.Find(PChar(AText), Length(AText), LStart, LLength) then
      Result := Format('%d %d', [LStart, LLength])
    else
      Result := 'none';
  finally
    r.Free;
  end;
end;

procedure TTestUtf8.Expressions;
begin
  AssertEquals('literal', '1 2', RE(AE, 'x' + AE));
  AssertEquals('repeated', '1 4', RE(AE + '+', 'x' + AE + AE + 'x'));
  AssertEquals('optional', '0 2', RE('a' + AE + '?b', 'ab'));
  AssertEquals('0 4', RE('a' + AE + '?b', 'a' + AE + 'b'));
  AssertEquals('one', '0 5', RE('a.b', 'a' + EURO + 'b'));
  AssertEquals('0 6', RE('a.b', 'a' + SMILE + 'b'));
  AssertEquals('not two', 'none', RE('^a..b$', 'a' + AE + 'b'));
  AssertEquals('no invalid byte', 'none', RE('a.b', 'a'#$FF'b'));
  AssertEquals('groups', '1 5', RE('(' + AE + '|' + EURO + ')+', 'x' + AE + EURO));
  AssertEquals('ends', '0 2', RE('^' + AE + '$', AE));
  AssertEquals('escaped', '0 1', RE('\.', '.'));
  AssertEquals('digits', '2 3', RE('\d+', AE + '123'));
  AssertEquals('case', 'none', RE(AE, AE_UP));
  AssertEquals('any case', '0 2', RE(AE, AE_UP, [roIgnoreCase]));
  AssertEquals('other length', '0 5', RE(A_UP + '+', A_UP + A_LOW, [roIgnoreCase]));
  AssertEquals('ascii', '0 2', RE('aB', 'Ab', [roIgnoreCase]));
end;

procedure TTestUtf8.ExpressionSets;
begin
  AssertEquals('0 4', RE('[' + AE + SZ + ']+', AE + SZ + 'a'));
  AssertEquals('range', '1 2', RE('[à-ä]', 'a' + AE));
  AssertEquals('over the lengths', '0 7', RE('[a-' + EURO + ']+', 'z' + AE + 'z' + EURO + SMILE));
  AssertEquals('not these', '2 1', RE('[^' + AE + ']', AE + 'b'));
  AssertEquals('whole', '0 3', RE('[^a]', EURO));
  AssertEquals('dash at the end', '0 3', RE('[' + AE + '-]+', AE + '-'));
  AssertEquals('kinds', '0 4', RE('[\d' + AE + ']+', '1' + AE + '2'));
  AssertEquals('any case', '0 4', RE('[' + AE + ']+', AE_UP + AE, [roIgnoreCase]));
  AssertEquals('no case', 'none', RE('[^' + AE + ']', AE_UP, [roIgnoreCase]));
  AssertEquals('bracket', '0 1', RE('[\]]', ']'));
  // the borders between the lengths
  AssertEquals('1 2', RE('[' + #$C2#$80 + '-' + #$DF#$BF + ']', #$7F#$C2#$80));
  AssertEquals('0 4', RE('[' + #$F0#$90#$80#$80 + '-' + #$F4#$8F#$BF#$BF + ']', SMILE));
  AssertEquals('none', RE('[' + #$F0#$90#$80#$80 + '-' + #$F0#$9F#$98#$82 + ']', #$F0#$9F#$98#$83));
  AssertEquals('0 4', RE('[' + #$F0#$90#$80#$80 + '-' + #$F0#$9F#$98#$82 + ']', #$F0#$9F#$98#$82));
end;

procedure TTestUtf8.ExpressionBytes;
begin
  AssertEquals('a byte', '1 1', RE('\xFF', 'a'#$FF));
  AssertEquals('of a character', '1 1', RE('\xA4', AE));
  AssertEquals('repeated', '0 3', RE('\xC3\xA4+', AE + #$A4));
  AssertEquals('byte set', '1 2', RE('[\x80-\xFF]+', 'a' + AE + 'b'));
  AssertEquals('the other bytes', '2 1', RE('[^\x80-\xFF]', AE + 'b'));
  AssertEquals('below $80', '1 1', RE('[\x41-\x43]', 'xB'));
  AssertEquals('with characters', '0 2', RE('[\x41' + AE + ']', AE));
end;

procedure TTestUtf8.ExpressionErrors;

  procedure Refused(const ARule: string);
  begin
    try
      RE(ARule, 'a');
    except
      on ERegExpError do
        Exit;
    end;
    Fail(ARule);
  end;

begin
  Refused('\x4');
  Refused('\xZZ');
  Refused('\x-1');
  Refused('a\');
  Refused('[' + AE + '\xFF]');
  Refused('');
  Refused('+');
  Refused(')');
end;

function TTestUtf8.Strings(const S: string; MinLength: Integer; const Chars: string;
  MaxText: Integer): string;
var
  P: TExtractParams;
  F: TFoundString;
  M: TStringStream;
begin
  P := DefExtractParams;
  P.Charset := StringCharset('utf8', -1);
  P.MinLength := MinLength;
  P.MaxText := MaxText;
  if Chars <> '' then
    P.Chars := Chars;
  Result := '';
  M := TStringStream.Create(S);
  try
    for F in ExtractStrings(M, P) do
      Result := Result + Format('%d %d %s%s;', [F.Offset, F.Length, UTF8Encode(F.Text),
        BoolToStr(F.Cut, '...', '')]);
  finally
    M.Free;
  end;
end;

procedure TTestUtf8.ExtractTexts;
begin
  AssertEquals('1 6 ' + AE + 'b' + EURO + ';', Strings(#0 + AE + 'b' + EURO + #0, 3));
  AssertEquals('characters, not bytes', '', Strings(#0 + AE + 'b' + EURO + #0, 4));
  AssertEquals('1 4 ' + SMILE + ';', Strings(#1 + SMILE + #1, 1));
  // an invalid byte ends a text, a beginning without its end as well
  AssertEquals('0 3 abc;4 3 def;', Strings('abc'#$FF'def', 3));
  AssertEquals('0 3 abc;4 3 def;', Strings('abc'#$C3'def', 3));
  AssertEquals('0 3 abc;', Strings('abc'#$E2#$82, 3));
  AssertEquals('control characters', '0 2 ab;4 2 cd;', Strings('ab'#$C2#$85'cd', 2));
  AssertEquals('only these', '2 2 ' + AE + ';', Strings('ab' + AE + EURO, 1, AE));
  AssertEquals('0 6 a' + AE + '...;', Strings('a' + AE + EURO, 1, '', 2));
  AssertEquals('0 5 a...;', Strings('a' + SMILE, 1, '', 2));
end;

function Hex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + IntToHex(Ord(C), 2);
end;

procedure TTestUtf8.ExportRow;
var
  Styles: string;
  S: RawByteString;
  Fore, Back, Pale: Cardinal;
begin
  Load(AE + 'b' + SMILE + 'c');
  Styles := '';
  S := ViewRow(FEd, rpText, 0, FEd.DataSize, Styles);
  AssertTrue(Hex(S), Pos(AE + #$C2#$B7'b' + SMILE + #$C2#$B7#$C2#$B7#$C2#$B7'c', S) > 0);
  Fore := 0;
  Back := 0;
  DisplayColors(FEd, 0, 0, True, Fore, Back);
  Pale := 0;
  DisplayColors(FEd, 1, 0, True, Pale, Back);
  AssertTrue('pale', Pale <> Fore);
end;

initialization
  RegisterTest(TTestUtf8);

end.
