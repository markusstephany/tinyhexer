(*
  Tiny Hexer - export of what an editor shows
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  rows with offsets, hex and character column: for the scripts that write them to a file
  (VIEWROW), and as html for the clipboard
*)
unit uEditorExport;

{$mode delphi}

interface

uses
  Classes, THHexEditorEx, uUtils;

const
  EXPORT_CLIPBOARD = '::clipboard';

{ the part of an editor as html with the header for the clipboard: a table with a cell for
  each byte. raises EAbort when AProgress cancels }
function ViewForClipboard(Ed: TTHHexEditorEx; const ATitle: string;
  const AStart, ACount: Int64; AProgress: TCancelProgressEvent): RawByteString;
// puts it into the clipboard
procedure CopyViewAsHtml(Ed: TTHHexEditorEx; const ATitle: string;
  const AStart, ACount: Int64; AProgress: TCancelProgressEvent);

// what the editor shows of the row that begins at Offset
procedure DisplayRow(Ed: TTHHexEditorEx; const Offset: Int64;
  out OffsetText, Hex: string; out Chars: WideString);
{ the colors at Offset, nothing is changed behind the end of the data. Start:
  where a row begins, for the odd and even columns }
procedure DisplayColors(Ed: TTHHexEditorEx; const Offset, Start: Int64;
  CharPane: Boolean; var Fore, Back: Cardinal);

type
  // the text parts have the full width of a row, the html parts are escaped
  TRowPart = (rpOffset, rpHex, rpText, rpRuler, rpRulerText, rpHexHtml, rpTextHtml);

const
  // the names for scripts
  ROW_PARTS: array[TRowPart] of string = ('offset', 'hex', 'text', 'ruler',
    'rulertext', 'hexhtml', 'texthtml');

function FindRowPart(const AName: string; out APart: TRowPart): Boolean;
{ a part of the row from Position on as utf-8, with Count bytes at most. the html parts put
  <i class=..> around what has not the usual colors of its pane. Styles collects the css
  lines: .p page, .o offset, .h hex pane, .d its other columns, .t characters, .c1.. more }
function ViewRow(Ed: TTHHexEditorEx; Part: TRowPart; const Position, Count: Int64;
  var Styles: string): RawByteString;

implementation

uses
  THHexEditor, Windows, SysUtils, Graphics, Math, THAnsiText, THClipGate;

type
  TExporter = class
    Ed: TTHHexEditorEx;
    Title: string;
    Start, Count: Int64;
    Target: TStream;
    OnProgress: TCancelProgressEvent;
    Shown: Integer;
    procedure Progress(Percent: Integer);
    procedure AsHtml;
  end;

// the digits of the row from Offset on
function RowHex(Ed: TTHHexEditorEx; const Offset: Int64): string;
const
  DIGITS: array[Boolean] of string[16] = ('0123456789ABCDEF', '0123456789abcdef');
var
  i, n: Integer;
  B: Byte;
begin
  n := Min(Ed.BytesPerRow, Ed.DataSize - Offset);
  SetLength(Result, 2 * n);
  for i := 0 to n - 1 do
  begin
    B := Ed.Data[Offset + i];
    if Ed.SwapNibbles then
      B := (B shr 4) or Byte(B shl 4);
    Result[2 * i + 1] := DIGITS[Ed.HexLowerCase][B shr 4 + 1];
    Result[2 * i + 2] := DIGITS[Ed.HexLowerCase][B and 15 + 1];
  end;
end;

function RowChars(Ed: TTHHexEditorEx; const Offset: Int64): UnicodeString;
var
  I, Last: Int64;
  Follows: Boolean;
begin
  Result := '';
  Last := Min(Offset + Ed.BytesPerRow, Ed.DataSize) - 1;
  I := Offset;
  while I <= Last do
  begin
    Result := Result + Ed.CellText(I, Follows);
    Inc(I, Ed.Charset.UnitSize);
  end;
end;

procedure DisplayRow(Ed: TTHHexEditorEx; const Offset: Int64;
  out OffsetText, Hex: string; out Chars: WideString);
begin
  OffsetText := '';
  Hex := '';
  Chars := '';
  if Offset >= Ed.DataSize then
    Exit;
  OffsetText := Ed.GetOffsetString(Offset);
  Hex := RowHex(Ed, Offset);
  Chars := RowChars(Ed, Offset);
end;

// the first cell of the character pane, cut off: with one byte for a cell a character
// can be two units of utf-16
function TakeCell(var Chars: WideString; Wide: Boolean): WideString;
var
  n: Integer;
begin
  n := 1;
  if not Wide and (Length(Chars) > 1) and (Ord(Chars[1]) and $FC00 = $D800) then
    n := 2;
  Result := Copy(Chars, 1, n);
  Delete(Chars, 1, n);
end;

procedure DisplayColors(Ed: TTHHexEditorEx; const Offset, Start: Int64;
  CharPane: Boolean; var Fore, Back: Cardinal);
var
  Col: Integer;
  Bold, Follows: Boolean;
begin
  if Offset >= Ed.DataSize then
    Exit;
  if CharPane then
    Fore := Ed.Font.Color
  else
  begin
    Col := Integer((Offset - Start) mod Ed.BytesPerRow);
    if ((Col div Ed.BytesPerColumn) mod 2) = 0 then
      Fore := Ed.Colors.OddColumn
    else
      Fore := Ed.Colors.EvenColumn;
  end;
  if CharPane = Ed.InCharField then
    Back := Ed.Colors.ActiveFieldBackground
  else
    Back := Ed.Colors.Background;
  if Ed.ByteChanged[Offset] then
  begin
    Fore := Ed.Colors.ChangedText;
    Back := Ed.Colors.ChangedBackground;
  end;
  if Assigned(Ed.OnGetColor) then
  begin
    Bold := False;
    Ed.DrawDataPosition := Offset;
    Ed.OnGetColor(Ed, TColor(Fore), TColor(Back), Bold);
  end;
  if CharPane and Ed.Charset.MultiByte then
  begin
    Ed.CellText(Offset, Follows);
    if Follows then
      Fore := Cardinal(PaleColor(TColor(Fore), TColor(Back)));
  end;
end;

procedure TExporter.Progress(Percent: Integer);
var
  Cancel: Boolean;
begin
  if (Percent = Shown) or not Assigned(OnProgress) then
    Exit;
  Shown := Percent;
  Cancel := False;
  OnProgress(nil, Percent, Cancel);
  if Cancel then
    Abort;
end;

resourcestring
  EXP_HTML_TITLE = '%s (created by Tiny Hexer HTML export)';

const
  HTML_HEADER =
    '<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">'#13#10+
    '<html><head><meta name="generator" content="Tiny Hexer HTML exporter">'#13#10 +
    '<title>%s</title>'#13#10 +
    '<meta http-equiv="content-type" content="text/html; charset=utf-8">'#13#10 +
    '<meta http-equiv="content-language" content="en">'#13#10 +
    '<style type="text/css">'#13#10 +
    '<!--'#13#10 +
    '%s'#13#10 +
    '--></style></head>'#13#10 +
    '<body text="black" bgcolor="white" link="black" alink="gray" vlink="black">'#13#10;

  HTML_CB_HEADER = 'Version:0.9'#13#10+
                   'StartHTML:0000000000'#13#10+     // is replaced by the actual position (23)
                   'EndHTML:0000000000'#13#10+       // is replaced by the actual position (43)
                   'StartFragment:0000000000'#13#10+ // is replaced by the actual position (69)
                   'EndFragment:0000000000'#13#10;   // is replaced by the actual position (93)
  HTML_CB_START =  '<!--StartFragment-->';
  HTML_CB_END =    '<!--EndFragment-->';

procedure TExporter.AsHtml;
var
  bDoRuler: boolean;
  sForeTD, sBackTD, sForeEvenTD, sForeOddTD: string;
  // the beginnings of the last cells: most have the colors of one of them
  Cells: array[0..7] of record
    Fore, Back: Cardinal;
    Html: string;
  end;
  iNextCell: Integer;

  // write text to the target
  procedure WriteText(const s: string);
  begin
    if s <> '' then
      Target.WriteBuffer(s[1], Length(s));
  end;

  // convert a color to a css value
  function ColorToCss(cv: Integer): string;
  var
    b: Byte;
  begin
    if cv < 0 then
      cv := GetSysColor(cv and $000000FF);
    b := GetRValue(cv);
    Result := '#' + IntToHex(b, 2);
    b := GetGValue(cv);
    Result := Result + IntToHex(b, 2);
    b := GetBValue(cv);
    Result := Result + IntToHex(b, 2);
  end;

  // create css depending on the colors and properties of the editor
  function CreateCSS: string;
  var
    bGrid: boolean;
    clGrid: string;

    function GetBorder: string;
    begin
      Result := '';
      if bGrid then
      begin
        Result := ' border-color:' + clGrid +
          '; border-style:none; border-width:1px; border-bottom-style:solid;';
      end;
    end;

    function GetRightBorderOnly: string;
    begin
      Result := '';
      if bGrid then
      begin
        Result := ' border-bottom-style:none;border-right-style:solid;';
      end;
    end;

    function GetRightBottomBorder: string;
    begin
      Result := '';
      if bGrid then
      begin
        Result :=
          ' border-style:none; border-bottom-style:solid;border-right-style:solid;';
      end;
    end;

  begin
    // check gridlines
    clGrid := ColorToCSS(Ed.Colors.Grid);
    bGrid := Ed.DrawGridLines;
    // body: font size, font face, background
    sBackTD := ColorToCSS(Ed.Colors.Background);
    Result :=
      Format('body {font-family:%s; background:%s; font-size:%dpt;}'#13#10, [
      Ed.Font.Name, sBackTD,
      Ed.Font.Size]);
    // char column
    sForeTD := ColorToCSS(Ed.Font.Color);
    Result := Result +
      Format('td {padding:0; padding-bottom:1px; font-size:%dpt; color:%s;%s}'#13#10, [
      Ed.Font.Size,
        sForeTD, GetBorder]);
    // hex columns
    sForeEvenTD := ColorToCSS(Ed.Colors.EvenColumn);
    Result := Result +
      Format('td.even {color:%s; background-color:%s;%s}'#13#10, [
        sForeEvenTD,
        sBackTD,
        GetBorder]);
    sForeOddTD := ColorToCSS(Ed.Colors.OddColumn);
    Result := Result +
      Format('td.odd {color:%s; background-color:%s;%s}'#13#10, [
        sForeOddTD,
        ColorToCSS(Ed.Colors.Background),
        GetBorder]);
    // ruler column
    if bDoRuler then
    begin
      Result := Result +
        Format('td.ruler {color:%s; background-color:%s;%s}'#13#10, [
        ColorToCSS(Ed.Colors.Offset),
          ColorToCSS(Ed.Colors.OffsetBackground),
          GetBorder]);
      Result := Result +
        Format('td.lt {border-style:none; color:%s; background-color:%s;}'#13#10, [
        ColorToCSS(Ed.Colors.Offset),
          ColorToCSS(Ed.Colors.OffsetBackground)]);
      Result := Result +
        Format('td.curruler {color:%s; background-color:%s;%s}'#13#10, [
        ColorToCSS(Ed.Colors.CurrentOffset),
          ColorToCSS(Ed.Colors.CurrentOffsetBackground),
          GetBorder]);
    end;
    // offset
    Result := Result +
      Format('td.ofs {padding-left:1em; padding-right:0.2em; color:%s; background:%s; text-align:right;%s}'#13#10, [
      ColorToCSS(Ed.Colors.Offset),
        ColorToCSS(Ed.Colors.OffsetBackground),
          GetRightBorderOnly]);
    Result := Result +
      Format('td.curofs {padding-left:1em; padding-right:0.2em; color:%s; background:%s; text-align:right;%s}'#13#10, [
      ColorToCSS(Ed.Colors.CurrentOffset),
        ColorToCSS(Ed.Colors.CurrentOffsetBackground),
          GetRightBorderOnly]);
    // separator column
    Result := Result + Format('td.end {%s}'#13#10, [
      GetRightBottomBorder]);
  end;

  // the beginning of a table cell; check if the colors match one of the
  // predefined cells, a css entry otherwise
  function CellStart(const Fore, Back: Cardinal): string;
  var
    sFore, sBack: string;
    i: Integer;
  begin
    for i := 0 to High(Cells) do
      if (Cells[i].Fore = Fore) and (Cells[i].Back = Back) and (Cells[i].Html <> '') then
        Exit(Cells[i].Html);
    sFore := ColorToCss(Integer(Fore));
    sBack := ColorToCss(Integer(Back));
    if (sFore = sForeTD) and (sBack = sBackTD) then
      Result := '<td>'
    else if (sFore = sForeEvenTD) and (sBack = sBackTD) then
      Result := '<td class="even">'
    else if (sFore = sForeOddTD) and (sBack = sBackTD) then
      Result := '<td class="odd">'
    else
      Result := '<td style="background-color:' + sBack + ';color:' + sFore + ';">';
    Cells[iNextCell].Fore := Fore;
    Cells[iNextCell].Back := Back;
    Cells[iNextCell].Html := Result;
    iNextCell := (iNextCell + 1) mod Length(Cells);
  end;

  procedure WriteTD(const sIn: widestring; const Fore, Back: cardinal);
  begin
    WriteText(CellStart(Fore, Back));
    WriteText(QuoteHTML(sIn, False));
    WriteText('</td>');
  end;

  // update a clipboard header position
  procedure UpdateCBHTMLHeader(const Ofs: integer);
  var
    i: Int64;
    s: string;
  begin
    i := Target.Position;
    Target.Position := Ofs;
    try
      s := IntToStr(i);
      while Length(s) < 10 do
        s := '0'+s;
      WriteText(s);
    finally
      Target.Position := Target.Size;
    end;
  end;

var
  iBytesPerLine, iBytesPerCharLine: integer;
  iCurrent, iLast: Int64;
  sOffset, sHex: string;
  sRulerHex, sRulerChars: string;
  sChars: Widestring;
  iCol: integer;
  sPart: WideString;
  iBytesPerBlock, iBytesPerCharBlock, iBytesPerCol: integer;
  bWide: boolean;
  aCol: integer;
  aRow: Int64;

  cFore, cBack: Cardinal;

begin
  // get number of bytes per line
  iBytesPerLine := Ed.BytesPerRow;
  iBytesPerCharLine := iBytesPerLine;
  // get number of bytes per column
  iBytesPerCol := Ed.BytesPerColumn;
  // get number of bytes per block
  iBytesPerBlock := Ed.BytesPerBlock;
  iBytesPerCharBlock := iBytesPerBlock;

  // get current row/col
  aCol := Ed.Col;
  aRow := Ed.Row;

  iNextCell := 0;
  cFore := 0;
  cBack := 0;
  bDoRuler := Ed.ShowRuler;
  bWide := Ed.Charset.Wide;
  if bWide then
  begin
    iBytesPerCharLine := iBytesPerCharLine div 2;
    iBytesPerCharBlock := iBytesPerCharBlock div 2;
  end;

  iCurrent := Start;
  iLast := Start + Count - 1;
  // the clipboard wants a header with the positions of the parts
  WriteText(HTML_CB_HEADER);
  UpdateCBHTMLHeader(23);

  // write html header
  WriteText(Format(HTML_HEADER, [
    Format(EXP_HTML_TITLE, [
      QuoteHTML(Title, False)]), CreateCSS]));

  WriteText(HTML_CB_START);
  UpdateCBHTMLHeader(69);

  // write table start
  WriteText('<table summary="" cellspacing="0" cellpadding="0" border="0">'#13#10);

  // write ruler?
  if bDoRuler then
  begin
    sRulerHex := Ed.RulerString;
    sRulerChars := Ed.RulerCharString;
    if sRulerHex <> '' then
    begin
      // write row start
      WriteText('<tr>'#13#10);
      WriteText('<td class="lt">&nbsp;</td><td class="ruler">&nbsp;</td>');

      // write hex ruler
      for iCol := 1 to iBytesPerLine do
      begin
        sPart := Copy(sRulerHex, 1, 2);
        Delete(sRulerHex, 1, 2);
        if sPart = '' then
          sPart := '&nbsp;'
        else
          sPart := QuoteHTML(sPart, False);

        if iCol = (aCol div 2) then
          WriteText('<td class="curruler">' + AnsiString(sPart) + '</td>')
        else
          WriteText('<td class="ruler">' + AnsiString(sPart) + '</td>');
        if (iCol < iBytesPerLine) and (iBytesPerBlock > 0) and ((iCol mod
          iBytesPerBlock) = 0) then
          WriteText('<td class="ruler">&nbsp;</td>');
        if (iCol < iBytesPerLine) and ((iCol mod iBytesPerCol) = 0) then
          WriteText('<td class="ruler">&nbsp;</td>');
      end;

      WriteText('<td class="ruler">&nbsp;</td>');
      WriteText('<td class="ruler">&nbsp;</td>');

      // write chars ruler
      for iCol := 1 to iBytesPerCharLine do
      begin
        sPart := Copy(sRulerChars, 1, 1);
        Delete(sRulerChars, 1, 1);
        if sPart = '' then
          sPart := '&nbsp;'
        else
          sPart := QuoteHTML(sPart, False);

        if (iCol+2+(iBytesPerLine*2)) = aCol then
          WriteText('<td class="curruler">' + AnsiString(sPart) + '</td>')
        else
          WriteText('<td class="ruler">' + AnsiString(sPart) + '</td>');
        if (iCol < iBytesPerCharLine) and (iBytesPerCharBlock > 0) and ((iCol mod
          iBytesPerCharBlock) = 0) then
          WriteText('<td class="ruler">&nbsp;</td>');
      end;

      WriteText('<td class="ruler">&nbsp;</td>');

      // write row end
      WriteText('</tr>'#13#10);

    end;
  end;

  while iCurrent <= iLast do
  begin
    Progress(100 * (iCurrent - Start) div Count);

    // write row start
    WriteText('<tr>'#13#10);

    // read the whole row at the current line
    DisplayRow(Ed, iCurrent, sOffset, sHex, sChars);

    // write offset
    if (aRow-2) = (iCurrent div iBytesPerLine) then
      WriteText('<td class="curofs">' + QuoteHTML(sOffset, False) + '</td>')
    else
      WriteText('<td class="ofs">' + QuoteHTML(sOffset, False) + '</td>');

    WriteText('<td>&nbsp;</td>');

    // write hex
    for iCol := 1 to iBytesPerLine do
    begin
      if (iCol + iCurrent) > (iLast + 1) then
        sPart := ' '
      else
      begin
        sPart := Copy(sHex, 1, 2);
        Delete(sHex, 1, 2);
        if sPart = '' then
          sPart := ' '
      end;

      // get colors of the editor at the current position
      DisplayColors(Ed, iCurrent + iCol -1, Start, False, cFore, cBack);

      WriteTD(sPart, cFore, cBack);
      if (iCol < iBytesPerLine) and (iBytesPerBlock > 0) and ((iCol mod
        iBytesPerBlock) = 0) then
        WriteTD(' ', cFore, cBack);
      if (iCol < iBytesPerLine) and ((iCol mod iBytesPerCol) = 0) then
        WriteTD(' ', cFore, cBack);
    end;

    WriteText('<td class="end">&nbsp;</td>');
    WriteText('<td>&nbsp;</td>');

    // write chars
    for iCol := 1 to iBytesPerCharLine do
    begin
      if iCurrent + (iCol - 1) * (1 + Ord(bWide)) > iLast then
        sPart := ' '
      else
      begin
        sPart := TakeCell(sChars, bWide);
        if sPart = '' then
          sPart := ' '
      end;

      // get colors of the editor at the current position
      if not bWide then
        DisplayColors(Ed, iCurrent + iCol -1, Start, True, cFore, cBack)
      else
        DisplayColors(Ed, iCurrent + (iCol*2) -1, Start, True, cFore, cBack);

      WriteTD(sPart, cFore, cBack);

      if (iCol < iBytesPerCharLine) and (iBytesPerCharBlock > 0) and ((iCol mod
        iBytesPerCharBlock) = 0) then
        WriteTD(' ', cFore, cBack);
    end;

    WriteText('<td class="end">&nbsp;</td>');

    // write row end
    WriteText('</tr>'#13#10);

    inc(iCurrent, iBytesPerLine);
  end;

  // write end
  WriteText('</table>');
  WriteText(HTML_CB_END);
  UpdateCBHTMLHeader(93);
  WriteText('</body></html>'#13#10);
  UpdateCBHTMLHeader(43);
end;

function FindRowPart(const AName: string; out APart: TRowPart): Boolean;
begin
  for APart in TRowPart do
    if SameText(AName, ROW_PARTS[APart]) then
      Exit(True);
  APart := rpOffset;
  Result := False;
end;

function RowStyle(Fore, Back: Cardinal): string;

  function Css(C: Cardinal): string;
  begin
    C := Cardinal(ColorToRGB(TColor(C)));
    Result := '#' + IntToHex(GetRValue(C), 2) + IntToHex(GetGValue(C), 2) +
      IntToHex(GetBValue(C), 2);
  end;

begin
  Result := '{color:' + Css(Fore) + ';background:' + Css(Back) + '}';
end;

function ViewRow(Ed: TTHHexEditorEx; Part: TRowPart; const Position, Count: Int64;
  var Styles: string): RawByteString;
var
  IsText, IsHtml: Boolean;
  Style, Base: string; // the open one ('' none), the one of the pane
  LastFore, LastBack: Cardinal;
  Known: Boolean;
  Text: UnicodeString; // not yet in the result

  procedure Add(const S: UnicodeString);
  begin
    Text := Text + S;
  end;

  procedure Flush;
  var
    C: RawByteString;
    i: Integer;
  begin
    if Text = '' then
      Exit;
    C := UTF8Encode(Text);
    Text := '';
    if IsHtml then
      for i := Length(C) downto 1 do
        case C[i] of
          '&': Insert('amp;', C, i + 1);
          '<': C := Copy(C, 1, i - 1) + '&lt;' + Copy(C, i + 1, MaxInt);
          '>': C := Copy(C, 1, i - 1) + '&gt;' + Copy(C, i + 1, MaxInt);
        end;
    Result := Result + C;
  end;

  // the name of the class with this style, a new one if there is none
  function ClassOf(const S: string): string;
  var
    p, q, n: Integer;
  begin
    p := Pos(S, Styles);
    if p > 0 then
    begin
      q := p;
      while Styles[q] <> '.' do
        Dec(q);
      Exit(Copy(Styles, q + 1, p - q - 1));
    end;
    n := 1;
    while Pos('.c' + IntToStr(n) + '{', Styles) > 0 do
      Inc(n);
    Result := 'c' + IntToStr(n);
    Styles := Styles + '.' + Result + S + #13#10;
  end;

  procedure SetStyle(Fore, Back: Cardinal);
  var
    S: string;
  begin
    if Known and (Fore = LastFore) and (Back = LastBack) then
      Exit;
    Known := True;
    LastFore := Fore;
    LastBack := Back;
    S := RowStyle(Fore, Back);
    if S = Base then
      S := '';
    if S = Style then
      Exit;
    Flush;
    if Style <> '' then
      Result := Result + '</i>';
    if S <> '' then
      Result := Result + '<i class=' + ClassOf(S) + '>';
    Style := S;
  end;

  // Unit_ bytes are a cell
  procedure Cells(AText: UnicodeString; Unit_, Width, PerColumn, PerBlock, Bytes: Integer;
    Ruler: Boolean);
  var
    i, n, p, W: Integer;
    S: UnicodeString;
    Fore, Back: Cardinal;
    Second: Boolean; // of the two units
  begin
    n := Ed.BytesPerRow div Unit_;
    p := 1;
    Second := False;
    for i := 0 to n - 1 do
    begin
      S := '';
      W := Width;
      if not Second and (Ruler or (i * Unit_ < Bytes)) then
      begin
        // a character can be two units of utf-16
        if IsText and not Ruler and (p < Length(AText)) and
          (Ord(AText[p]) and $FC00 = $D800) and (Ord(AText[p + 1]) and $FC00 = $DC00) then
          W := 2;
        S := Copy(AText, p, W);
        Inc(p, W);
      end;
      if IsHtml then
        if i * Unit_ < Bytes then
        begin
          Fore := 0;
          Back := 0;
          DisplayColors(Ed, Position + i * Unit_, Position, IsText, Fore, Back);
          SetStyle(Fore, Back);
        end
        else if Style <> '' then
        begin
          Flush;
          Result := Result + '</i>';
          Style := '';
        end;
      // the character is as wide as two
      if not Second then
        while Length(S) < Width do
          S := S + ' ';
      // utf-8: the other bytes have dots of their own
      Second := (W > Width) and (Unit_ = 2);
      if i < n - 1 then
      begin
        if (PerBlock > 0) and ((i + 1) mod PerBlock = 0) then
          S := S + ' ';
        if (PerColumn > 0) and ((i + 1) mod PerColumn = 0) then
          S := S + ' ';
      end;
      Add(S);
    end;
  end;

  procedure FirstStyles;
  var
    Back: array[Boolean] of Cardinal;
  begin
    Back[Ed.InCharField] := Ed.Colors.ActiveFieldBackground;
    Back[not Ed.InCharField] := Ed.Colors.Background;
    Styles := '.p' + RowStyle(Ed.Font.Color, Ed.Colors.Background) + #13#10 +
      '.o' + RowStyle(Ed.Colors.Offset, Ed.Colors.OffsetBackground) + #13#10 +
      '.h' + RowStyle(Ed.Colors.EvenColumn, Back[False]) + #13#10 +
      '.d' + RowStyle(Ed.Colors.OddColumn, Back[False]) + #13#10 +
      '.t' + RowStyle(Ed.Font.Color, Back[True]) + #13#10;
  end;

  // the style of the class
  function StyleOf(const Name: string): string;
  begin
    Result := Copy(Styles, Pos('.' + Name + '{', Styles) + Length(Name) + 1, MaxInt);
    Result := Copy(Result, 1, Pos('}', Result));
  end;

var
  Hex: string;
  Chars: UnicodeString;
  Bytes, U: Integer;
begin
  Result := '';
  if (Position < 0) or (Position >= Ed.DataSize) then
    Exit;
  IsText := Part in [rpText, rpRulerText, rpTextHtml];
  IsHtml := Part in [rpHexHtml, rpTextHtml];
  Style := '';
  Text := '';
  Known := False;
  if IsHtml then
  begin
    if Styles = '' then
      FirstStyles;
    if IsText then
      Base := StyleOf('t')
    else
      Base := StyleOf('h');
  end;
  U := 1;
  if IsText then
    U := 1 + Ord(Ed.Charset.Wide);
  if Part = rpOffset then
    Exit(UTF8Encode(UnicodeString(Ed.GetOffsetString(Position))));
  Bytes := Min(Min(Count, Ed.BytesPerRow), Ed.DataSize - Position);
  Hex := '';
  Chars := '';
  case Part of
    rpRuler: Hex := Ed.RulerString;
    rpRulerText: Chars := UnicodeString(Ed.RulerCharString);
  else
    if IsText then
      Chars := RowChars(Ed, Position)
    else
      Hex := RowHex(Ed, Position);
  end;
  if IsText then
    Cells(Chars, U, 1, 0, Ed.BytesPerBlock div U, Bytes, Part = rpRulerText)
  else
    Cells(UnicodeString(Hex), 1, 2, Ed.BytesPerColumn, Ed.BytesPerBlock, Bytes, Part = rpRuler);
  Flush;
  if Style <> '' then
    Result := Result + '</i>';
end;

function ViewForClipboard(Ed: TTHHexEditorEx; const ATitle: string;
  const AStart, ACount: Int64; AProgress: TCancelProgressEvent): RawByteString;
var
  E: TExporter;
  Data: TMemoryStream;
begin
  Data := TMemoryStream.Create;
  E := TExporter.Create;
  try
    E.Ed := Ed;
    E.Title := ATitle;
    E.Start := AStart;
    E.Count := ACount;
    E.Target := Data;
    E.OnProgress := AProgress;
    E.Shown := -1;
    try
      E.AsHtml;
    finally
      // hides it; too late to cancel
      try
        E.Progress(100);
      except
        on EAbort do;
      end;
    end;
    SetString(Result, PAnsiChar(Data.Memory), Data.Size);
  finally
    E.Free;
    Data.Free;
  end;
end;

procedure CopyViewAsHtml(Ed: TTHHexEditorEx; const ATitle: string;
  const AStart, ACount: Int64; AProgress: TCancelProgressEvent);
var
  Writer: TClipWriter;
begin
  Writer := TClipWriter.Create;
  try
    Writer.Put(RegisterClipboardFormat('HTML Format'),
      ViewForClipboard(Ed, ATitle, AStart, ACount, AProgress));
  finally
    Writer.Free;
  end;
end;

end.
