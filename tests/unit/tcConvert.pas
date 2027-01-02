(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ conversions: character sets (Windows, DOS, Mac, EBCDIC, Unicode) and the
  IBM floating point formats of the value editor }
unit tcConvert;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, uDataConv, THDataTypes, uUtils, THFloat80, THHtml;

type
  TTestConvert = class(TTestCase)
  published
    procedure UnicodeLE;
    procedure UnicodeBE;
    procedure Ebcdic;
    procedure Dos;
    procedure Mac;
    procedure RoundTrip;
    procedure QuoteHtmlTexts;
    procedure HtmlEscapeTexts;
    procedure Base64Texts;
    procedure IBMSingle;
    procedure IBMDouble;
  end;

implementation

function Hex(const s: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(s) do
    Result := Result + IntToHex(Ord(s[i]), 2);
end;

function BitsOfSingle(const S: Single): string;
begin
  Result := IntToHex(PLongWord(@S)^, 8);
end;

function BitsOfDouble(const D: Double): string;
begin
  Result := IntToHex(PQWord(@D)^, 16);
end;

procedure TTestConvert.UnicodeLE;
begin
  AssertEquals('to', '41004200', Hex(TextConvertI('AB', TEXTCONVERT_ANSI, TEXTCONVERT_UTF16LE)));
  AssertEquals('from', 'AB', TextConvertI('A'#0'B'#0, TEXTCONVERT_UTF16LE, TEXTCONVERT_ANSI));
  // a cp 1252 letter above 127: ä is U+00E4
  AssertEquals('umlaut', 'E400', Hex(TextConvertI(#$E4, TEXTCONVERT_ANSI, TEXTCONVERT_UTF16LE)));
end;

procedure TTestConvert.UnicodeBE;
begin
  AssertEquals('to', '00410042', Hex(TextConvertI('AB', TEXTCONVERT_ANSI, TEXTCONVERT_UTF16BE)));
  AssertEquals('from', 'AB', TextConvertI(#0'A'#0'B', TEXTCONVERT_UTF16BE, TEXTCONVERT_ANSI));
end;

procedure TTestConvert.Ebcdic;
begin
  // EBCDIC: A = C1, 0 = F0, blank = 40
  AssertEquals('to', 'C1F040', Hex(TextConvertI('A0 ', TEXTCONVERT_ANSI, TEXTCONVERT_EBCDIC)));
  AssertEquals('from', 'A0 ', TextConvertI(#$C1#$F0#$40, TEXTCONVERT_EBCDIC, TEXTCONVERT_ANSI));
end;

procedure TTestConvert.Dos;
begin
  // ä: cp 1252 E4, DOS 84
  AssertEquals('to', '84', Hex(TextConvertI(#$E4, TEXTCONVERT_ANSI, TEXTCONVERT_DOS8)));
  AssertEquals('from', 'E4', Hex(TextConvertI(#$84, TEXTCONVERT_DOS8, TEXTCONVERT_ANSI)));
end;

procedure TTestConvert.Mac;
begin
  // ä: cp 1252 E4, Mac Roman 8A
  AssertEquals('to', '8A', Hex(TextConvertI(#$E4, TEXTCONVERT_ANSI, TEXTCONVERT_MAC)));
end;

procedure TTestConvert.RoundTrip;
const
  S = 'Hello, World 0123';
var
  k: Integer;
begin
  for k in [TEXTCONVERT_DOS8, TEXTCONVERT_MAC, TEXTCONVERT_EBCDIC,
    TEXTCONVERT_UTF16LE, TEXTCONVERT_UTF16BE] do
    AssertEquals('round trip ' + IntToStr(k), S,
      TextConvertI(TextConvertI(S, TEXTCONVERT_ANSI, k), k, TEXTCONVERT_ANSI));
end;

procedure TTestConvert.IBMSingle;
var
  s: Single;
begin
  // the classic example: -118.625 is C276A000 in IBM single precision
  s := IEEESingleToIBMSingle(TFloat80(-118.625));
  AssertEquals('to', 'C276A000', BitsOfSingle(s));
  AssertEquals('from', -118.625, F80ToDouble(IBMSingleToIEEESingle(s)), 0);
  s := IEEESingleToIBMSingle(TFloat80(1.0));
  AssertEquals('one', '41100000', BitsOfSingle(s));
end;

procedure TTestConvert.IBMDouble;
var
  d: Double;
begin
  d := IEEEDoubleToIBMDouble(TFloat80(-118.625));
  AssertEquals('to', 'C276A00000000000', BitsOfDouble(d));
  AssertEquals('from', -118.625, F80ToDouble(IBMDoubleToIEEEDouble(d)), 0);
end;

// ESCAPEHTML of the scripts
procedure TTestConvert.QuoteHtmlTexts;
var
  W: UnicodeString;
begin
  AssertEquals('blanks', '&lt;a&nbsp;href&#61;&quot;x&quot;&gt;', QuoteHTML('<a href="x">'));
  AssertEquals('blanks left', '&lt;a href&#61;&quot;x&quot;&gt;', QuoteHTML('<a href="x">', True));
  W := #$E4#$20AC;
  AssertEquals('named', '&auml;&euro;', QuoteHTML(W));
  AssertEquals('numbers', '&#39;&#61;&#1;&#10;&#13;', QuoteHTML(''''#61#1#10#13));
end;

// reports and svg charts of the statistics
procedure TTestConvert.HtmlEscapeTexts;
begin
  AssertEquals('a&amp;b&lt;c&gt;&quot;d''e', HtmlEscape('a&b<c>"d''e'));
  AssertEquals('an entity is escaped once more', '&amp;lt;', HtmlEscape('&lt;'));
  AssertEquals('utf-8 stays', #$C3#$A4' '#$E2#$82#$AC, HtmlEscape(#$C3#$A4' '#$E2#$82#$AC));
  AssertEquals('', HtmlEscape(''));
end;

procedure TTestConvert.Base64Texts;

  procedure Both(const Data, Text: string; UrlSafe: Boolean = False);
  var
    S: string;
    Wrong: Integer;
  begin
    AssertEquals(Text, Base64Encode(Data, UrlSafe));
    AssertTrue(Text, Base64Decode(Text, S, Wrong));
    AssertEquals(Text + ' back', Hex(Data), Hex(S));
  end;

  procedure Bad(const Text: string; At: Integer);
  var
    S: string;
    Wrong: Integer;
  begin
    AssertFalse(Text, Base64Decode(Text, S, Wrong));
    AssertEquals(Text, At, Wrong);
    AssertEquals(Text, '', S);
  end;

var
  S: string;
  i, Wrong: Integer;
begin
  // the examples of rfc 4648
  Both('', '');
  Both('f', 'Zg==');
  Both('fo', 'Zm8=');
  Both('foo', 'Zm9v');
  Both('foob', 'Zm9vYg==');
  Both('fooba', 'Zm9vYmE=');
  Both('foobar', 'Zm9vYmFy');
  Both(#$FB#$FF#$FE, '+//+');
  Both(#$FB#$FF#$FE, '-__-', True);
  S := '';
  for i := 0 to 255 do
    S := S + Chr(i);
  Both(S, Base64Encode(S, False));
  AssertTrue('without =', Base64Decode('Zm8', S, Wrong));
  AssertEquals('fo', S);
  AssertTrue('white space', Base64Decode(' Z m'#13#10#9'8 = ', S, Wrong));
  AssertEquals('fo', S);
  Bad('Zm?v', 3);
  Bad('Zg==Zg', 5);
  Bad('Z===', 2);
  Bad('Zm9v=', 5);
  Bad('Zg===', 5);
  Bad('Zm9vY', 6);
end;

initialization
  RegisterTest(TTestConvert);
end.
