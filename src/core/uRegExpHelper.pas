(*
  Tiny Hexer - preparation of regular expressions for the search
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uRegExpHelper;

{$MODE DELPHI}

interface
uses
  SysUtils, THHexEditor, THCharsets;

{ a pattern for utf-16 data, each character as its two bytes. IgnoreCase: the
  result has both cases of a letter; [...] needs roFoldSets and takes only
  characters below U+0100. \xHH is the character of this byte of the ansi code page }
function Utf16RegExp(const AText: UnicodeString; BigEndian, IgnoreCase: Boolean): string;
// \xHH is the character of this byte of the data
function Replace_x_Escapes(const sIn: string; Charset: TTHCharset):
  string;

type
  TRegExpBytes = array[Char] of Char;

{ a pattern is searched with the ansi code page: letters, digits and special
  characters are known only there. each byte of the data has one byte there: the one of
  its character, or one that is left over if the ansi code page has not this
  character }
procedure GetRegExpBytes(Charset: TTHCharset; out ToData, FromData: TRegExpBytes);
// a text in the bytes of a pattern. raises for a character that the data cannot have
function TextToRegExp(const S: string; Charset: TTHCharset): string;

implementation
uses
  uStrings, THAnsiText, uRegExpSearch;

function RegExp_Escape(sIn: string): string;
var
  i: integer;
begin
  Result := '';
  if Length(sIn) > 0 then
    for i := 1 to Length(sIn) do
    begin
      if sIn[i] in ['.', '*', '\', '+', '(', ')', '?', '|', '[', ']', '^', '$']
        then
        Result := Result + '\';
      Result := Result + sIn[i];
    end;
end;

// the character at Index, with both halves of one beyond U+FFFF
function WholeChar(const S: UnicodeString; Index: Integer): UnicodeString;
begin
  Result := Copy(S, Index, 1);
  if (S[Index] >= #$D800) and (S[Index] <= #$DBFF) and (Index < Length(S)) and
    (S[Index + 1] >= #$DC00) and (S[Index + 1] <= #$DFFF) then
    Result := Copy(S, Index, 2);
end;

function Utf16RegExp(const AText: UnicodeString; BigEndian, IgnoreCase: Boolean): string;
var
  Pat: UnicodeString;
  sPre, sPost: string;
  i: Integer;

  // the two bytes of a character
  function CharRule(w: WideChar): string;
  begin
    if BigEndian then
      Result := RegExp_Escape(Chr(Hi(Word(w))) + Chr(Lo(Word(w))))
    else
      Result := RegExp_Escape(Chr(Lo(Word(w))) + Chr(Hi(Word(w))));
  end;

  function AnyCase(w: WideChar): string;
  var
    Other: UnicodeString;
  begin
    Result := CharRule(w);
    if IgnoreCase then
    begin
      Other := WideLowerCase(w);
      if Other = w then
        Other := WideUpperCase(w);
      if (Length(Other) = 1) and (Other[1] <> w) then
        Result := Result + '|' + CharRule(Other[1]);
    end;
    Result := '(' + Result + ')';
  end;

  // \xHH at i: the byte
  function HexByte: Char;
  var
    s: string;
    n: Integer;
  begin
    s := string(Copy(Pat, i + 2, 2));
    if (Length(s) <> 2) or not TryStrToInt('$' + s, n) then
      raise Exception.CreateFmt(STR_ERR_REGEX_X_ESCAPE, [s]);
    Result := Char(n);
  end;

  // [...] at i: only one of the two bytes can be a set
  function SetRule: string;
  var
    High: string;
  begin
    High := #0;
    Result := '[';
    Inc(i);
    if (i <= Length(Pat)) and (Pat[i] = '^') then
    begin
      High := '.';
      Result := '[^';
      Inc(i);
    end;
    while (i <= Length(Pat)) and (Pat[i] <> ']') do
    begin
      if (Pat[i] = '\') and (i < Length(Pat)) then
      begin
        if Pat[i + 1] = 'x' then
        begin
          Result := Result + RegExp_Escape(HexByte);
          Inc(i, 4);
          Continue;
        end;
        Result := Result + '\';
        Inc(i);
      end;
      if Ord(Pat[i]) > $FF then
        raise Exception.CreateFmt(STR_ERR_REGEX_SET_CHAR, [UTF8Encode(WholeChar(Pat, i))]);
      Result := Result + Chr(Ord(Pat[i]));
      Inc(i);
    end;
    // without the end the search says what is missing
    if i <= Length(Pat) then
      Result := Result + ']';
    if BigEndian then
      Result := '(' + High + Result + ')'
    else
      Result := '(' + Result + High + ')';
  end;

  function EscapeRule: string;
  begin
    if Pat[i + 1] = 'x' then
    begin
      Result := AnyCase(AnsiByteToWide(HexByte));
      Inc(i, 3);
      Exit;
    end;
    Inc(i);
    if Ord(Pat[i]) > 127 then
      Result := AnyCase(Pat[i])
    else if BigEndian then
      Result := '('#0'\' + Chr(Ord(Pat[i])) + ')'
    else
      Result := '(\' + Chr(Ord(Pat[i])) + #0')';
  end;

begin
  (* special patterns:
    '^...', '...$', '(...)', '[...]', '*', '?', '+', '.', '\', '[^...]',
    '[...-...]', '\bdawtnx', '|'
  *)
  Pat := AText;
  sPre := '';
  sPost := '';
  if (Copy(Pat, 1, 2) = '?^') or (Copy(Pat, 1, 2) = '^?') then
    sPre := '^?'
  else if (Copy(Pat, 1, 1) = '^') or (Copy(Pat, 1, 1) = '?') then
    sPre := string(Copy(Pat, 1, 1));
  Delete(Pat, 1, Length(sPre));
  if HasEndMark(UTF8Encode(Pat)) then
  begin
    sPost := '$';
    Delete(Pat, Length(Pat), 1);
  end;

  Result := '';
  i := 1;
  while i <= Length(Pat) do
  begin
    case Pat[i] of
      '\':
        if i < Length(Pat) then
          Result := Result + EscapeRule
        else
          Result := Result + '\';
      '[':
        Result := Result + SetRule;
      '(', ')', '?', '*', '+', '|':
        Result := Result + Chr(Ord(Pat[i]));
      '.':
        if BigEndian then
          Result := Result + '('#0'.)'
        else
          Result := Result + '(.'#0')';
      #$D800..#$DBFF:
        begin
          // both halves are one character
          Result := Result + '(' + CharRule(Pat[i]);
          if Length(WholeChar(Pat, i)) = 2 then
          begin
            Inc(i);
            Result := Result + CharRule(Pat[i]);
          end;
          Result := Result + ')';
        end;
    else
      Result := Result + AnyCase(Pat[i]);
    end;
    Inc(i);
  end;
  Result := sPre + Result + sPost;
end;

procedure GetRegExpBytes(Charset: TTHCharset; out ToData, FromData: TRegExpBytes);
var
  c: Char;
  b, Free: Byte;
  Done, Used: set of Byte;
begin
  Done := [];
  Used := [];
  for c := #0 to #255 do
    if Charset.CharToByte(AnsiByteToWide(c), b) and not (b in Used) and
      (Charset.ByteToChar(b) = AnsiByteToWide(c)) then
    begin
      ToData[c] := Char(b);
      FromData[Char(b)] := c;
      Include(Done, Ord(c));
      Include(Used, b);
    end;
  Free := 0;
  for c := #0 to #255 do
    if not (Ord(c) in Done) then
    begin
      while Free in Used do
        Inc(Free);
      ToData[c] := Char(Free);
      FromData[Char(Free)] := c;
      Include(Used, Free);
    end;
end;

function TextToRegExp(const S: string; Charset: TTHCharset): string;
var
  i: Integer;
  ToData, FromData: TRegExpBytes;
  W, c: UnicodeString;
  b: Byte;
  Known: Boolean;
begin
  W := UTF8Decode(S);
  Result := '';
  GetRegExpBytes(Charset, ToData, FromData);
  i := 1;
  while i <= Length(W) do
  begin
    c := WholeChar(W, i);
    Inc(i, Length(c));
    // also the special characters of a pattern that the data do not have
    if c[1] < #128 then
    begin
      Result := Result + Char(Ord(c[1]));
      Continue;
    end;
    // exactly this character, no best fit. a '?' instead of it would be a part of the
    // pattern
    if Charset = csAnsi then
    begin
      // two bytes in some code pages
      Known := AnsiBytesToWide(WideToAnsiBytes(c)) = c;
      if Known then
        Result := Result + WideToAnsiBytes(c);
    end
    else
    begin
      Known := (Length(c) = 1) and Charset.CharToByte(c[1], b) and (Charset.ByteToChar(b) = c[1]);
      if Known then
        Result := Result + FromData[Char(b)];
    end;
    if not Known then
      raise Exception.CreateFmt(STR_ERR_REGEX_NO_CHAR, [UTF8Encode(c), Charset.Name]);
  end;
end;

function Replace_x_Escapes(const sIn: string; Charset: TTHCharset):
  string;
var
  i, j: integer;
  s1: string;
  c: Char;
  ToData, FromData: TRegExpBytes;
begin
  Result := sIn;
  if Pos('\x', sIn) = 0 then
    Exit;
  GetRegExpBytes(Charset, ToData, FromData);
  i := 1;
  while i <= Length(Result) do
  begin
    if Result[i] = '\' then
    begin
      if Copy(Result, i + 1, 1) = 'x' then
      begin
        s1 := Copy(Result, i + 2, 2);
        if (Length(s1) <> 2) or (not TryStrToInt('$' + s1, j)) then
          raise Exception.CreateFmt(STR_ERR_REGEX_X_ESCAPE, [s1]);
        Delete(Result, i, 4);
        c := Char(j);
        c := FromData[c];
        s1 := RegExp_Escape(c);
        Insert(s1, Result, i);
        Inc(i, Length(s1) - 1);
      end
      else
        Inc(i);
    end;
    Inc(i);
  end;
end;

end.
