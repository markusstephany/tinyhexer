(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ find and replace with several MB of data: hits across the block
  borders of loading (TH_FILEIO_BLOCKSIZE), at the start and the end, the
  search end inside a hit, ignore case, wildcards, the boyer-moore-horspool
  search as the child window uses it, replace all with growing and shrinking
  data and its undo, and the regular expressions of uRegExpSearch. Find and
  the BMH handler work on the contiguous memory stream of the editor: the
  block borders are those of loading (Stream2Stream), the search itself is
  not blockwise. the editor is not shown }
unit tcFindReplace;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, Controls, fpcunit, testregistry, THHexEditor, THCharsets, THHexEditorEx,
  RegExpr, uByteSearch, uRegExpSearch, uRegExpHelper, THAnsiText, uUtils, uDataConv, ffmChild;

type
  TTestFindReplace = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    FData: string;
    FHits: array of Int64;
    function Link(const Kind: TLinkNotify; const Value): Integer;
    function NewChild: TfmChild;
    // the places found, one per try
    function FindInChild(const AData, ARule: string; AIgnoreCase: Boolean; ATries: Integer): string;
    function Content: string;
    procedure LoadText(const S: string);
    procedure BuildBigData;
    procedure BmhFindHandler(Sender: TObject; const Pattern: PChar;
      const PatLength: Integer; const SearchFrom, SearchUntil: Int64;
      const IgnoreCase: Boolean; const Wildcard: Char; var FoundPos: Int64);
    function FindAll(const APattern: string; AIgnoreCase: Boolean;
      AWildcard: Char = #0): string;
    function ExpectedHits: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EditorFindAcrossBlocks;
    procedure EditorFindEnd;
    procedure EditorFindRestart;
    procedure EditorFindIgnoreCase;
    procedure EditorFindWildcard;
    procedure BmhAcrossBlocks;
    procedure ReplaceAllGrowing;
    procedure ReplaceAllShrinking;
    procedure RegExpBasics;
    procedure RegExpGroups;
    procedure RegExpErrors;
    procedure RegExpEscapedDollar;
    procedure RegExpEndMark;
    procedure RegExpRandom;
    procedure RegExpNoEmptyMatch;
    procedure RegExpInvertedCase;
    procedure RegExpRefusedTwice;
    procedure UnicodeViewUnits;
    procedure RegExpUnicode;
    procedure RegExpUnicodeCase;
    procedure RegExpHexEscapes;
    procedure RegExpBigData;
    procedure WideIgnoreCase;
    procedure WideWildcard;
    procedure BytesIgnoreCase;
  end;

implementation

const
  NEEDLE = 'Needle!';
  BLOCK = $F000; // TH_FILEIO_BLOCKSIZE
  BIG_SIZE = 3 * 1024 * 1024 + 5;

function TTestFindReplace.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestFindReplace.LoadText(const S: string);
var
  m: TStringStream;
begin
  // LoadFromStream copies in blocks of TH_FILEIO_BLOCKSIZE
  m := TStringStream.Create(S);
  try
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
end;

procedure TTestFindReplace.BuildBigData;
const
  // near misses of the needle, but never the needle itself
  BACK = 'Needl eedle! N';
var
  i, k: Integer;
  N: string;
  procedure Put(APos: Int64);
  begin
    Move(N[1], FData[APos + 1], Length(N));
    SetLength(FHits, Length(FHits) + 1);
    FHits[High(FHits)] := APos;
  end;
begin
  // a variable: NEEDLE[1] of the constant would be a single char
  N := NEEDLE;
  SetLength(FData, BIG_SIZE);
  for i := 1 to BIG_SIZE do
    FData[i] := BACK[(i - 1) mod Length(BACK) + 1];
  SetLength(FHits, 0);
  // at the start, across every block border of the first 20 blocks (one
  // byte before up to all but one byte), in the middle and at the end; the
  // hits in ascending order
  Put(0);
  for k := 1 to 20 do
    Put(Int64(k) * BLOCK - 1 - (k mod (Length(NEEDLE) - 1)));
  Put(BIG_SIZE div 2);
  Put(BIG_SIZE - Length(NEEDLE));
end;

function TTestFindReplace.ExpectedHits: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(FHits) do
    Result := Result + IntToStr(FHits[i]) + ' ';
end;

// all hits as text, the search starts after each hit
function TTestFindReplace.FindAll(const APattern: string; AIgnoreCase: Boolean;
  AWildcard: Char): string;
var
  p: string;
  Pos, Found: Int64;
  n: Integer;
begin
  Result := '';
  p := FEditor.PrepareFindReplaceData(APattern, AIgnoreCase, True);
  Pos := 0;
  n := 0;
  repeat
    if AWildcard = #0 then
      Found := FEditor.Find(PChar(p), Length(p), Pos, FEditor.DataSize - 1,
        AIgnoreCase)
    else
      Found := FEditor.FindWithWildcard(PChar(p), Length(p), Pos,
        FEditor.DataSize - 1, AIgnoreCase, AWildcard);
    if Found >= 0 then
    begin
      Result := Result + IntToStr(Found) + ' ';
      Pos := Found + Length(p);
    end;
    Inc(n);
  until (Found < 0) or (n > 1000);
end;

// as TfmChild.EditorFindHandler: the bytes of the range straight from the
// storage of the editor, the position relative to SearchFrom
procedure TTestFindReplace.BmhFindHandler(Sender: TObject; const Pattern: PChar;
  const PatLength: Integer; const SearchFrom, SearchUntil: Int64;
  const IgnoreCase: Boolean; const Wildcard: Char; var FoundPos: Int64);
var
  s: TByteSearch;
  Bytes: string;
  Map: PByteMap;
begin
  SetString(Bytes, Pattern, PatLength);
  Map := nil;
  if IgnoreCase then
    Map := @TCustomTHHexEditor(Sender).FindTableI;
  s := TByteSearch.Create;
  try
    FoundPos := s.Find(PChar(TCustomTHHexEditor(Sender).GetFastPointer(SearchFrom,
      SearchUntil - SearchFrom + 1)), SearchUntil - SearchFrom + 1, Bytes, Map);
    if FoundPos > -1 then
      Inc(FoundPos, SearchFrom);
  finally
    s.Free;
  end;
end;

procedure TTestFindReplace.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
end;

procedure TTestFindReplace.TearDown;
begin
  FEditor := nil;
  FreeAndNil(FForm);
  FData := '';
end;

procedure TTestFindReplace.EditorFindAcrossBlocks;
begin
  BuildBigData;
  LoadText(FData);
  AssertEquals('loaded', BIG_SIZE, FEditor.DataSize);
  AssertTrue('loaded data', Content = FData);
  AssertEquals('all hits', ExpectedHits, FindAll(NEEDLE, False));
end;

procedure TTestFindReplace.EditorFindEnd;
var
  p: string;
  h: Int64;
begin
  BuildBigData;
  LoadText(FData);
  p := FEditor.PrepareFindReplaceData(NEEDLE, False, True);
  h := FHits[5];
  // the end of the search inside the hit: not found, the last byte: found
  AssertEquals('end at the last byte', h, FEditor.Find(PChar(p), Length(p), h,
    h + Length(p) - 1, False));
  AssertEquals('end one short', -1, FEditor.Find(PChar(p), Length(p), h,
    h + Length(p) - 2, False));
  // a start one byte into a hit skips it
  AssertEquals('start inside', FHits[6], FEditor.Find(PChar(p), Length(p),
    h + 1, FEditor.DataSize - 1, False));
  // the last hit ends with the data; an end beyond the data is cut
  AssertEquals('last hit', FHits[High(FHits)], FEditor.Find(PChar(p),
    Length(p), FHits[High(FHits) - 1] + 1, FEditor.DataSize + 100, False));
end;

procedure TTestFindReplace.EditorFindRestart;
var
  p: string;
begin
  // after a partial hit the search goes on at the next byte
  LoadText('aaab');
  p := FEditor.PrepareFindReplaceData('aab', False, True);
  AssertEquals('aab', 1, FEditor.Find(PChar(p), Length(p), 0, 3, False));
  LoadText('abababc');
  p := FEditor.PrepareFindReplaceData('ababc', False, True);
  AssertEquals('ababc', 2, FEditor.Find(PChar(p), Length(p), 0, 6, False));
end;

function WordCount(const S: string): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 1 to Length(S) do
    if S[i] = ' ' then
      Inc(Result);
end;

procedure TTestFindReplace.EditorFindIgnoreCase;
var
  i: Integer;
begin
  BuildBigData;
  // every second hit in capitals
  for i := 0 to High(FHits) do
    if Odd(i) then
      Move(PChar(UpperCase(NEEDLE))^, FData[FHits[i] + 1], Length(NEEDLE));
  LoadText(FData);
  AssertEquals('ignore case', ExpectedHits, FindAll('nEEDLE!', True));
  AssertEquals('case: only half', Length(FHits) div 2 + Length(FHits) mod 2,
    WordCount(FindAll(NEEDLE, False)));
end;

procedure TTestFindReplace.EditorFindWildcard;
begin
  BuildBigData;
  LoadText(FData);
  AssertEquals('wildcard', ExpectedHits, FindAll('Ne?dle!', False, '?'));
  // the background holds 'Needl e': not a hit of this one
  AssertEquals('wildcard before the last char', ExpectedHits,
    FindAll('Needl?!', False, '?'));
  // variants of the needle that differ only where the '?' is (at 14 and 28)
  LoadText('Needl eedle! NNexdle! Needl Needlx! Needl');
  AssertEquals('variants: not the plain needle', '', FindAll(NEEDLE, False));
  AssertEquals('variants: wildcard', '14 ', FindAll('Ne?dle!', False, '?'));
  AssertEquals('variants: wildcard before the last char', '28 ',
    FindAll('Needl?!', False, '?'));
end;

procedure TTestFindReplace.BmhAcrossBlocks;
begin
  // the search of the child window (boyer-moore-horspool on the storage)
  BuildBigData;
  LoadText(FData);
  FEditor.OnFind := BmhFindHandler;
  AssertEquals('all hits', ExpectedHits, FindAll(NEEDLE, False));
  AssertEquals('ignore case', ExpectedHits, FindAll('NEEDLE!', True));
end;

procedure TTestFindReplace.ReplaceAllGrowing;
const
  REP = '<replaced by a longer text>';
var
  p: string;
  Pos, Found: Int64;
  n, Undos: Integer;
begin
  BuildBigData;
  LoadText(FData);
  FEditor.MaxUndo := 0;
  p := FEditor.PrepareFindReplaceData(NEEDLE, False, True);
  Pos := 0;
  n := 0;
  repeat
    Found := FEditor.Find(PChar(p), Length(p), Pos, FEditor.DataSize - 1, False);
    if Found >= 0 then
    begin
      FEditor.Replace(PChar(REP), Found, Length(p), Length(REP));
      Pos := Found + Length(REP);
      Inc(n);
    end;
  until (Found < 0) or (n > 1000);
  AssertEquals('replaced', Length(FHits), n);
  AssertTrue('data', Content = StringReplace(FData, NEEDLE, REP, [rfReplaceAll]));
  Undos := 0;
  while FEditor.CanUndo and (Undos <= n) do
  begin
    FEditor.Undo;
    Inc(Undos);
  end;
  AssertEquals('undo steps', n, Undos);
  AssertTrue('undone', Content = FData);
end;

procedure TTestFindReplace.ReplaceAllShrinking;
const
  REP = '#';
var
  p: string;
  Pos, Found: Int64;
  n: Integer;
begin
  BuildBigData;
  LoadText(FData);
  p := FEditor.PrepareFindReplaceData(NEEDLE, False, True);
  Pos := 0;
  n := 0;
  repeat
    Found := FEditor.Find(PChar(p), Length(p), Pos, FEditor.DataSize - 1, False);
    if Found >= 0 then
    begin
      FEditor.Replace(PChar(REP), Found, Length(p), Length(REP));
      Pos := Found + Length(REP);
      Inc(n);
    end;
  until (Found < 0) or (n > 1000);
  AssertEquals('replaced', Length(FHits), n);
  AssertTrue('data', Content = StringReplace(FData, NEEDLE, REP, [rfReplaceAll]));
  AssertEquals('size', Int64(BIG_SIZE - n * (Length(NEEDLE) - 1)), FEditor.DataSize);
end;

// match ARule in AText: 'pos len' or 'none'
function RE(const ARule, AText: string; AOptions: TRegExpOptions = []): string;
var
  r: TByteRegExp;
  LStart, LLength: PtrInt;
begin
  r := TByteRegExp.Create(ARule, AOptions);
  try
    if r.Find(PChar(AText), Length(AText), LStart, LLength) then
      Result := IntToStr(LStart) + ' ' + IntToStr(LLength)
    else
    begin
      Result := 'none';
      if LLength <> 0 then
        Result := 'none, but a length';
    end;
  finally
    r.Free;
  end;
end;

procedure TTestFindReplace.RegExpBasics;
begin
  AssertEquals('literal', '2 3', RE('abc', 'xxabcxx'));
  AssertEquals('missing', 'none', RE('abd', 'xxabcxx'));
  AssertEquals('any byte', '2 3', RE('a.c', 'xxabcxx'));
  AssertEquals('longest', '2 3', RE('b+', 'aabbbc'));
  AssertEquals('shortest', '2 1', RE('?b+', 'aabbbc'));
  AssertEquals('range', '3 5', RE('[0-9]+', 'ab 12345 x'));
  AssertEquals('digit escape', '3 5', RE('\d+', 'ab 12345 x'));
  AssertEquals('inverted range', '0 3', RE('[^0-9]+', 'ab 12345 x'));
  AssertEquals('ignore case', '4 5', RE('HELLO', 'say hello', [roIgnoreCase]));
  AssertEquals('case', 'none', RE('HELLO', 'say hello'));
  AssertEquals('start only', 'none', RE('^ab', 'xab'));
  AssertEquals('start', '0 2', RE('^ab', 'abx'));
  AssertEquals('escaped dot', '1 2', RE('b\.', 'ab.c'));
  AssertEquals('escaped dot missing', 'none', RE('b\.', 'abxc'));
  AssertEquals('a*b+', '0 2', RE('a*b+', 'abab'));
  AssertEquals('x?b+', '1 1', RE('x?b+', 'abxb'));
  AssertEquals('a*b*', '0 3', RE('a*b*', 'aabaab'));
  // the earlier start wins, also if it ends later
  AssertEquals('earlier start', '1 4', RE('abcd|bc', 'xabcd'));
  AssertEquals('start without end', '2 2', RE('abcd|bc', 'xabce'));
  AssertEquals('nested repetition', 'none', RE('(a+)+b', StringOfChar('a', 2000)));
  AssertEquals('hyphen behind a class', '1 3', RE('[\d-]+', 'a1-2'));
  AssertEquals('tab as limit', '0 2', RE('[\t- ]+', #9' '));
end;

procedure TTestFindReplace.RegExpGroups;
begin
  AssertEquals('alternative', '3 3', RE('cat|dog', 'hotdog'));
  AssertEquals('first alternative', '0 3', RE('cat|dog', 'catdog'));
  AssertEquals('repeated group', '1 6', RE('(ab)+', 'xababab'));
  AssertEquals('optional', '0 5', RE('colou?r', 'color'));
  AssertEquals('optional present', '0 6', RE('colou?r', 'colour'));
end;

procedure TTestFindReplace.RegExpErrors;

  procedure Bad(const ARule: string);
  var
    Raised: Boolean;
  begin
    Raised := False;
    try
      TByteRegExp.Create(ARule, []).Free;
    except
      on E: ERegExpError do
        Raised := True;
    end;
    AssertTrue('refused: ' + ARule, Raised);
  end;

begin
  Bad('');
  Bad('(*a)');
  Bad('+a');
  Bad('a)');
  Bad('a\');
  Bad('(ab');
  Bad('[ab');
  Bad('[]');
  Bad('[b-a]');
end;

procedure TTestFindReplace.RegExpNoEmptyMatch;
begin
  AssertEquals('later', '2 2', RE('(ab)*', 'acab1'));
  AssertEquals('none', 'none', RE('(ab)*', 'acad'));
  AssertEquals('optional', 'none', RE('(ab)?', 'ac'));
  AssertEquals('shortest', '1 1', RE('?b*', 'abb'));
  AssertEquals('start only', 'none', RE('^(ab)*', 'acab'));
end;

function TTestFindReplace.Link(const Kind: TLinkNotify; const Value): Integer;
begin
  Result := 0;
end;

// a window without the main window: never shown, off the screen
function TTestFindReplace.NewChild: TfmChild;
begin
  Result := TfmChild.Create(nil);
  Result.FormStyle := fsNormal;
  Result.Position := poDesigned;
  Result.ShowInTaskBar := stNever;
  Result.SetBounds(-3000, -3000, 400, 200);
end;

function TTestFindReplace.FindInChild(const AData, ARule: string; AIgnoreCase: Boolean;
  ATries: Integer): string;
var
  c: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Result := '';
  Old := NotifyLink;
  NotifyLink := Link;
  c := NewChild;
  try
    c.Editor.DataSize := Length(AData);
    Move(AData[1], c.Editor.GetFastPointer(0, Length(AData))^, Length(AData));
    c.SetSearchUsingRegExp(True, csAnsi);
    // a good expression first
    c.Editor.Find('x', 1, 0, Length(AData) - 1, False);
    for ATries := ATries downto 1 do
      try
        Result := Result + IntToStr(c.Editor.Find(PChar(ARule), Length(ARule), 0, Length(AData) - 1,
          AIgnoreCase)) + ' ';
      except
        on ERegExpError do
          Result := Result + 'refused ';
      end;
  finally
    c.Free;
    NotifyLink := Old;
  end;
end;

// an inverted set leaves out both cases, also of letters outside of a..z
procedure TTestFindReplace.RegExpInvertedCase;
begin
  AssertEquals('case', '1 ', FindInChild(#$E4#$C4'x'#$E4, '[^'#$E4']', False, 1));
  AssertEquals('ignore case', '2 ', FindInChild(#$E4#$C4'x'#$E4, '[^'#$E4']', True, 1));
end;

// a refused expression leaves no older one behind
procedure TTestFindReplace.RegExpRefusedTwice;
begin
  AssertEquals('refused refused ', FindInChild('abx', 'ab)', False, 2));
end;

// a text in a Unicode view begins where a character begins; bytes are found anywhere
procedure TTestFindReplace.UnicodeViewUnits;
var
  c: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  c := NewChild;
  try
    c.Editor.DataSize := 8;
    Move(PChar(#0'A'#0#1'x'#0'A'#0)^, c.Editor.GetFastPointer(0, 8)^, 8);
    c.Editor.Charset := csUtf16LE;
    c.SetSearchUnit(True, nil);
    AssertEquals('text', 6, c.FindFrom('A'#0, 0, False, False, #0));
    AssertEquals('none behind', -1, c.FindFrom('A'#0, 7, False, False, #0));
    // sets the tables a search with a wildcard uses
    AssertEquals('pattern', 'A'#0, Prepare_FindReplaceData(c.Editor, 'A', False, True, nil));
    AssertEquals('wildcard', 6, c.FindFrom('A'#0, 0, False, True, '?'));
    c.SetSearchUnit(False, nil);
    AssertEquals('bytes', 1, c.FindFrom('A'#0, 0, False, False, #0));
    c.Editor.Charset := csAnsi;
    c.SetSearchUnit(True, csUtf16LE);
    AssertEquals('view of bytes', 1, c.FindFrom('A'#0, 0, False, False, #0));
  finally
    c.Free;
    NotifyLink := Old;
  end;
end;

// an escaped $ at the end is no end mark
procedure TTestFindReplace.RegExpEscapedDollar;
begin
  AssertEquals('escaped', '1 2', RE('0\$', '10$'));
  AssertEquals('escaped backslash and end mark', '1 2', RE('0\\$', '10\'));
  AssertEquals('not at the end', 'none', RE('0$', '10$'));
end;

procedure TTestFindReplace.RegExpEndMark;
var
  r: TByteRegExp;
  LStart, LLength: PtrInt;
begin
  AssertEquals('last one', '2 1', RE('0$', '010'));
  AssertEquals('not the end', 'none', RE('1$', '010'));
  AssertEquals('up to the end', '3 3', RE('b+$', 'abcbbb'));
  AssertEquals('shortest up to the end', '3 3', RE('?b+$', 'abcbbb'));
  AssertEquals('both ends', '0 3', RE('^b+$', 'bbb'));
  AssertEquals('both ends, more behind', 'none', RE('^b+$', 'bbbc'));
  AssertEquals('alternatives', '2 2', RE('ab|bc$', 'abbc'));
  AssertEquals('nothing but the mark in front', 'none', RE('b*$', 'aba'));
  // the buffer begins later than the data
  r := TByteRegExp.Create('^0', []);
  try
    r.DataStart := False;
    AssertFalse('later', r.Find(PChar('00'), 2, LStart, LLength));
    r.DataStart := True;
    AssertTrue('at the start', r.Find(PChar('00'), 2, LStart, LLength));
  finally
    r.Free;
  end;
  // the end of the buffer is not the end of the data
  r := TByteRegExp.Create('0$', []);
  try
    r.DataEnd := False;
    AssertFalse('part of the data', r.Find(PChar('10'), 2, LStart, LLength));
    r.DataEnd := True;
    AssertTrue('all data', r.Find(PChar('10'), 2, LStart, LLength));
  finally
    r.Free;
  end;
end;

// random expressions against TRegExpr of fpc: the first match, the longest one
procedure TTestFindReplace.RegExpRandom;

  // Empty: it matches also nothing
  function Rule(Depth: Integer; out Empty: Boolean): string;
  var
    i: Integer;
    S: string;
    E, All: Boolean;
  begin
    Result := '';
    All := True;
    Empty := False;
    for i := 0 to Random(4) do
    begin
      E := False;
      case Random(7) of
        0, 1: S := 'a';
        2, 3: S := 'b';
        4: S := '[ab]';
        5: S := '.';
      else
        if Depth > 0 then
          S := '(' + Rule(Depth - 1, E) + ')'
        else
          S := 'c';
      end;
      if not E then
        case Random(6) of
          0: S := S + '+';
          1:
            begin
              S := S + '*';
              E := True;
            end;
          2:
            begin
              S := S + '?';
              E := True;
            end;
        end;
      Result := Result + S;
      All := All and E;
      if Random(6) = 0 then
      begin
        Result := Result + '|';
        Empty := Empty or All;
        All := True;
        S := Chr(Ord('a') + Random(3));
        Result := Result + S;
        All := False;
      end;
    end;
    Empty := Empty or All;
  end;

  function Expected(const ARule, S: string; AtEnd: Boolean): string;
  var
    R: TRegExpr;
    i, n: Integer;
  begin
    R := TRegExpr.Create('^(' + ARule + ')$');
    try
      for i := 1 to Length(S) do
        for n := Length(S) - i + 1 downto 1 do
          if (not AtEnd or (i + n - 1 = Length(S))) and R.Exec(Copy(S, i, n)) then
            Exit(IntToStr(i - 1) + ' ' + IntToStr(n));
      Result := 'none';
    finally
      R.Free;
    end;
  end;

var
  Run, i: Integer;
  S, X: string;
  E: Boolean;
begin
  RandSeed := 1812;
  for Run := 1 to 3000 do
  begin
    X := Rule(2, E);
    S := '';
    for i := 0 to Random(8) do
      S := S + Chr(Ord('a') + Random(3));
    // a group: the mark is for the whole expression
    X := '(' + X + ')';
    AssertEquals(X + ' in ' + S, Expected(X, S, False), RE(X, S));
    AssertEquals(X + '$ in ' + S, Expected(X, S, True), RE(X + '$', S));
  end;
end;

// ARule as the child window prepares it, in AText as utf-16
function REW(const ARule: string; const AText: UnicodeString; BigEndian: Boolean;
  IgnoreCase: Boolean = False): string;
var
  S: string;
  C: Char;
  I: Integer;
begin
  SetLength(S, Length(AText) * 2);
  Move(AText[1], S[1], Length(S));
  if BigEndian then
    for I := 1 to Length(AText) do
    begin
      C := S[I * 2 - 1];
      S[I * 2 - 1] := S[I * 2];
      S[I * 2] := C;
    end;
  if IgnoreCase then
    Result := RE(Utf16RegExp(AnsiBytesToWide(ARule), BigEndian, True), S, [roFoldSets])
  else
    Result := RE(Utf16RegExp(AnsiBytesToWide(ARule), BigEndian, False), S);
end;

procedure TTestFindReplace.RegExpUnicode;
var
  B: Boolean;
begin
  for B := False to True do
  begin
    AssertEquals('literal', '4 6', REW('abc', 'xxabcxx', B));
    AssertEquals('any', '4 6', REW('a.c', 'xxabcxx', B));
    AssertEquals('range', '6 6', REW('[0-9]+', 'ab 123 x', B));
    AssertEquals('digits', '6 6', REW('\d+', 'ab 123 x', B));
    AssertEquals('inverted', '0 6', REW('[^0-9]+', 'ab 123', B));
    AssertEquals('group', '2 6', REW('(cat|dog)', 'xdogx', B));
    AssertEquals('escaped dot', '2 4', REW('b\.', 'ab.c', B));
    AssertEquals('start', 'none', REW('^ab', 'xab', B));
    AssertEquals('euro sign', '2 2', REW(#$80, 'x'#$20AC, B));
    AssertEquals('escaped dollar', '2 4', REW('0\$', '10$', B));
  end;
end;

// characters, not bytes, have an upper and lower case
procedure TTestFindReplace.RegExpUnicodeCase;
var
  B: Boolean;
begin
  for B := False to True do
  begin
    AssertEquals('letters', '2 4', REW('aB', 'xAb', B, True));
    AssertEquals('umlaut', '2 2', REW(#$E4, 'x'#$00C4, B, True));
    AssertEquals('case matters', 'none', REW(#$E4, 'x'#$00C4, B));
    AssertEquals('repeated', '2 6', REW('('#$E4')+', 'x'#$00C4#$00E4#$00C4'y', B, True));
    AssertEquals('beyond U+00FF', '2 2', REW(#$9A, 'x'#$0160, B, True));
    AssertEquals('OE', '2 2', REW(#$9C, 'x'#$0152, B, True));
    AssertEquals('Z caron', '2 2', REW(#$8E, 'x'#$017E, B, True));
    AssertEquals('Y diaeresis', '2 2', REW(#$FF, 'x'#$0178, B, True));
    AssertEquals('y diaeresis', '2 2', REW(#$9F, 'x'#$00FF, B, True));
    AssertEquals('other character', 'none', REW(#$9A, 'x'#$0141, B, True));
    AssertEquals('set', '2 4', REW('['#$E0'-'#$E4']+', 'x'#$00C4#$00C0'y', B, True));
    AssertEquals('inverted set', 'none', REW('[^'#$E4']', #$00C4, B, True));
    AssertEquals('inverted set, other', '0 2', REW('[^'#$E4']', 'x', B, True));
    AssertEquals('no letters', 'none', REW('['#$D7']', 'x'#$00F7, B, True));
  end;
end;

// a utf-16 text is compared by characters: Cyrillic capitals differ in both bytes
procedure TTestFindReplace.WideIgnoreCase;
const
  CAPITALS = #$D0#$90#$D0#$A0#$C4#$80; // U+0410 U+0420 U+0100
  DATA: array[Boolean] of string = ('..'#$30#$04#$20#$04#1#1'..', '..'#4#$30#4#$20#1#1'..');
var
  BigEndian: Boolean;
  Conv: TTHCharset;
  s: string;
begin
  for BigEndian := False to True do
  begin
    Conv := csUtf16LE;
    if BigEndian then
      Conv := csUtf16BE;
    LoadText(DATA[BigEndian]);
    s := Prepare_FindReplaceData(FEditor, CAPITALS, True, True, Conv);
    AssertEquals('ignore case', 2, FEditor.Find(PChar(s), Length(s), 0, FEditor.DataSize - 1, True));
    AssertEquals('behind', -1, FEditor.Find(PChar(s), Length(s), 3, FEditor.DataSize - 1, True));
    AssertEquals('up to its last byte', 2, FEditor.Find(PChar(s), Length(s), 0, 7, True));
    AssertEquals('cut off', -1, FEditor.Find(PChar(s), Length(s), 0, 6, True));
    s := Prepare_FindReplaceData(FEditor, CAPITALS, False, True, Conv);
    AssertEquals('exact case', -1, FEditor.Find(PChar(s), Length(s), 0, FEditor.DataSize - 1, False));
    // any character, not any byte
    s := Prepare_FindReplaceData(FEditor, '?'#$D0#$A0, True, True, Conv);
    AssertEquals('wildcard', 2, FEditor.FindWithWildcard(PChar(s), Length(s), 0,
      FEditor.DataSize - 1, True, '?', True));
  end;
end;

// off: a byte of the text that is the wildcard stands for any byte, the other one stays
procedure TTestFindReplace.WideWildcard;
const
  // A U+0141 A b
  DATA: array[Boolean] of string = ('A'#0'A'#1'A'#0'b'#0, #0'A'#1'A'#0'A'#0'b');
var
  BigEndian, IgnoreCase: Boolean;
  Conv: TTHCharset;

  function Found(const What: string; Wildcard: Char; WholeChar: Boolean): Int64;
  var
    s: string;
  begin
    s := Prepare_FindReplaceData(FEditor, What, IgnoreCase, True, Conv);
    Result := FEditor.FindWithWildcard(PChar(s), Length(s), 0, FEditor.DataSize - 1, IgnoreCase,
      Wildcard, WholeChar);
  end;

begin
  for IgnoreCase := False to True do
    for BigEndian := False to True do
    begin
      Conv := csUtf16LE;
      if BigEndian then
        Conv := csUtf16BE;
      LoadText(DATA[BigEndian]);
      AssertEquals('character', 0, Found('A?', '?', True));
      AssertEquals('byte', 4, Found('A?', '?', False));
      // the zero byte of each character
      AssertEquals('byte 00', 0, Found('AA', #0, False));
      AssertEquals('character 00', -1, Found('AA', #0, True));
    end;
end;

// the bytes to find take the lower case of the character set, as the data do
procedure TTestFindReplace.BytesIgnoreCase;
var
  s, All: string;
  k, i: Integer;
begin
  SetLength(All, 256);
  for i := 0 to 255 do
    All[i + 1] := Char(i);
  LoadText(All);
  for k := 0 to CharsetCount - 1 do
    for i := 0 to 255 do
    begin
      s := Prepare_FindReplaceData(FEditor, Char(i), True, False, CharsetAt(k));
      AssertEquals(Format('set %d byte %d', [k, i]), i,
        FEditor.Find(PChar(s), 1, i, i, True));
    end;
end;

procedure TTestFindReplace.RegExpHexEscapes;

  procedure Bad(const S: string);
  var
    Raised: Boolean;
  begin
    Raised := False;
    try
      Replace_x_Escapes(S, csAnsi);
    except
      Raised := True;
    end;
    AssertTrue(S, Raised);
  end;

begin
  AssertEquals('letter', 'aBc', Replace_x_Escapes('a\x42c', csAnsi));
  AssertEquals('special character', 'a\.', Replace_x_Escapes('a\x2E', csAnsi));
  AssertEquals('zero', #0'1', Replace_x_Escapes('\x001', csAnsi));
  AssertEquals('escaped backslash', '\\x41', Replace_x_Escapes('\\x41', csAnsi));
  AssertEquals('backslash', '\\x41', Replace_x_Escapes('\x5Cx41', csAnsi));
  AssertEquals('ebcdic', 'A', Replace_x_Escapes('\xC1', csEbcdic));
  Bad('\x4');
  Bad('\xZZ');
end;

procedure TTestFindReplace.RegExpBigData;
var
  S: string;
  i: Integer;
  h: Int64;
begin
  SetLength(S, BIG_SIZE);
  for i := 1 to BIG_SIZE do
    if Odd(i) then
      S[i] := 'x'
    else
      S[i] := 'y';
  // in the middle of 3 MB and at the very end
  h := 3 * BLOCK - 4;
  Move(PChar('needle4711')^, S[h + 1], 10);
  Move(PChar('tail99')^, S[BIG_SIZE - 5], 6);
  AssertEquals('across a border', IntToStr(h) + ' 10', RE('nee+dle[0-9]+', S));
  AssertEquals('at the end', IntToStr(BIG_SIZE - 6) + ' 6', RE('tail[0-9]+', S));
  AssertEquals('not there', 'none', RE('zz+', S));
  // a hit that is cut by the end of the buffer
  AssertEquals('cut at the end', 'none', RE('tail99z', S));
end;

initialization
  RegisterTest(TTestFindReplace);
end.
