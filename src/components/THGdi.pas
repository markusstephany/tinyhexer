(*
  Tiny Hexer - small helpers for drawing with gdi
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  uses only the windows unit (no lcl): also for THDarkMode and dlls without
  the lcl. the same helpers for colours of the lcl (TColor) are in
  THGdiColors
*)

unit THGdi;

{$mode delphi}

interface

uses
  Windows;

const
  UI_FONT = 'Segoe UI';

  { the symbol fonts of windows: Fluent comes with windows 11, MDL2 with
    windows 10; both have the glyphs below at the same places }
  SYMBOL_FONT_FLUENT = 'Segoe Fluent Icons';
  SYMBOL_FONT_MDL2 = 'Segoe MDL2 Assets';

  GLYPH_CHEVRON_DOWN = WideChar($E70D);
  GLYPH_CHEVRON_UP = WideChar($E70E);
  GLYPH_PIN = WideChar($E718);        // the pin lies (auto hidden)
  GLYPH_CHECK = WideChar($E73E);
  GLYPH_SUBMENU = WideChar($E76C);
  GLYPH_PINNED = WideChar($E840);     // the pin stands (docked)
  GLYPH_CLOSE = WideChar($E8BB);
  GLYPH_RADIO = WideChar($E915);
  GLYPH_MIN = WideChar($E921);
  GLYPH_MAX = WideChar($E922);
  GLYPH_RESTORE = WideChar($E923);
  GLYPH_INFO = WideChar($E946);

{ fills or frames a rectangle with a colour (with a brush made for it) }
procedure FillRgb(DC: HDC; const R: TRect; C: COLORREF);
procedure FrameRgb(DC: HDC; const R: TRect; C: COLORREF);

{ the mix of two colour values: Amount is the share of B (0..1); rounds as
  Round does (to the even value at .5) }
function BlendByte(A, B: Byte; Amount: Double): Byte;
function BlendRgb(A, B: COLORREF; Amount: Double): COLORREF;

{ a solid brush of a colour, made at the first call and kept until the
  program ends.
  the same colour gives the same handle, so nothing grows with switches of
  the design, and a brush still in use (an open list, a menu, a class
  background) is never deleted under it. never DeleteObject it, and never
  give it to SetClassLongPtr of a class the program registers
  and unregisters itself (windows deletes the class brush then); MDIClient
  and the classes of comctl32 are fine. not for the answers of the redirected
  GetSysColorBrush (THThemeEngine): the lcl deletes those }
function CachedBrush(C: COLORREF): HBRUSH;

{ the answer to WM_CTLCOLOR*: text and background colour in DC, the cached
  brush of Back as the result }
function CtlColorReply(DC: HDC; Text, Back: COLORREF): LRESULT;

{ the font of the program's own parts (captions, tabs), cleartype;
  Escapement in tenths of a degree (2700: read from top to bottom) }
function CreateUiFont(Height: Integer; Weight: Integer = FW_NORMAL;
  Escapement: Integer = 0): HFONT;

{ the symbol font: with Fluent the one of windows 11 if it is installed, else
  (and without Fluent) the one of windows 10 }
function SymbolFontName(Fluent: Boolean = True): UnicodeString;

{ the symbol font in cleartype, Height as for CreateFontW (negative: the
  character height); the caller deletes it }
function CreateSymbolFont(Height: Integer; Fluent: Boolean = True): HFONT;

{ a glyph of the symbol font in the middle of R, without background. the dc
  has its font, text colour and background mode again afterwards }
procedure DrawSymbol(DC: HDC; const R: TRect; Glyph: WideChar; Color: COLORREF;
  Height: Integer; Fluent: Boolean = True);

{ the same with a font of CreateSymbolFont, for several glyphs in a row }
procedure DrawSymbolWith(DC: HDC; const R: TRect; Glyph: WideChar;
  Color: COLORREF; Font: HFONT);

{ a colour as 'RRGGBB' (upper case), or '#RRGGBB' for html, css and svg }
function ColorRefToHex(C: COLORREF): string;
function ColorRefToHtml(C: COLORREF): string;

implementation

const
  CLEARTYPE_QUALITY = 5; // not in the windows unit of fpc

procedure FillRgb(DC: HDC; const R: TRect; C: COLORREF);
var
  Br: HBRUSH;
begin
  Br := CreateSolidBrush(C);
  Windows.FillRect(DC, R, Br);
  DeleteObject(Br);
end;

procedure FrameRgb(DC: HDC; const R: TRect; C: COLORREF);
var
  Br: HBRUSH;
begin
  Br := CreateSolidBrush(C);
  Windows.FrameRect(DC, R, Br);
  DeleteObject(Br);
end;

type
  TCachedBrush = record
    Color: COLORREF;
    Brush: HBRUSH;
  end;

var
  { about ten colours over both designs; not deleted at the end (windows
    frees them with the process, a class may still use one then) }
  Brushes: array of TCachedBrush;

function CachedBrush(C: COLORREF): HBRUSH;
var
  i: Integer;
begin
  for i := 0 to High(Brushes) do
    if Brushes[i].Color = C then
      Exit(Brushes[i].Brush);
  Result := CreateSolidBrush(C);
  if Result = 0 then
    Exit;
  i := Length(Brushes);
  SetLength(Brushes, i + 1);
  Brushes[i].Color := C;
  Brushes[i].Brush := Result;
end;

function CtlColorReply(DC: HDC; Text, Back: COLORREF): LRESULT;
begin
  SetTextColor(DC, Text);
  SetBkColor(DC, Back);
  Result := LRESULT(CachedBrush(Back));
end;

function BlendByte(A, B: Byte; Amount: Double): Byte;
begin
  Result := Round(A * (1 - Amount) + B * Amount);
end;

function BlendRgb(A, B: COLORREF; Amount: Double): COLORREF;
begin
  Result := RGB(BlendByte(GetRValue(A), GetRValue(B), Amount),
    BlendByte(GetGValue(A), GetGValue(B), Amount),
    BlendByte(GetBValue(A), GetBValue(B), Amount));
end;

function CreateUiFont(Height: Integer; Weight: Integer; Escapement: Integer): HFONT;
begin
  Result := CreateFontW(Height, 0, Escapement, Escapement, Weight, 0, 0, 0,
    DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
    DEFAULT_PITCH, UI_FONT);
end;

var
  FluentState: Integer = 0; // 0 not asked yet, 1 installed, -1 not

function FontFound(LogFont, Metric: Pointer; FontType: DWORD;
  Param: LPARAM): LongInt; stdcall;
begin
  PBoolean(Param)^ := True;
  Result := 0; // one is enough
end;

function FontInstalled(const Name: UnicodeString): Boolean;
var
  DC: HDC;
  LF: TLogFontW;
begin
  Result := False;
  FillChar(LF, SizeOf(LF), 0);
  LF.lfCharSet := DEFAULT_CHARSET;
  Move(PWideChar(Name)^, LF.lfFaceName, Length(Name) * SizeOf(WideChar));
  DC := CreateCompatibleDC(0);
  EnumFontFamiliesExW(DC, @LF, @FontFound, LPARAM(@Result), 0);
  DeleteDC(DC);
end;

function SymbolFontName(Fluent: Boolean): UnicodeString;
begin
  if Fluent then
  begin
    if FluentState = 0 then
      if FontInstalled(SYMBOL_FONT_FLUENT) then
        FluentState := 1
      else
        FluentState := -1;
    if FluentState = 1 then
      Exit(SYMBOL_FONT_FLUENT);
  end;
  Result := SYMBOL_FONT_MDL2;
end;

function CreateSymbolFont(Height: Integer; Fluent: Boolean): HFONT;
begin
  Result := CreateFontW(Height, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH,
    PWideChar(SymbolFontName(Fluent)));
end;

procedure DrawSymbolWith(DC: HDC; const R: TRect; Glyph: WideChar;
  Color: COLORREF; Font: HFONT);
var
  Old: HGDIOBJ;
  OldColor: COLORREF;
  OldMode: Integer;
  T: TRect;
begin
  Old := SelectObject(DC, Font);
  OldColor := SetTextColor(DC, Color);
  OldMode := SetBkMode(DC, TRANSPARENT);
  T := R;
  DrawTextW(DC, @Glyph, 1, T, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
  SetBkMode(DC, OldMode);
  SetTextColor(DC, OldColor);
  SelectObject(DC, Old);
end;

procedure DrawSymbol(DC: HDC; const R: TRect; Glyph: WideChar; Color: COLORREF;
  Height: Integer; Fluent: Boolean);
var
  Fnt: HFONT;
begin
  Fnt := CreateSymbolFont(Height, Fluent);
  DrawSymbolWith(DC, R, Glyph, Color, Fnt);
  DeleteObject(Fnt);
end;

function ColorRefToHex(C: COLORREF): string;
const
  DIGITS: array[0..15] of Char = '0123456789ABCDEF';
var
  V: array[0..2] of Byte;
  i: Integer;
begin
  // red, green, blue: the order of html, not that of a COLORREF
  V[0] := GetRValue(C);
  V[1] := GetGValue(C);
  V[2] := GetBValue(C);
  Result := '';
  SetLength(Result, 6);
  for i := 0 to 2 do
  begin
    Result[2 * i + 1] := DIGITS[V[i] shr 4];
    Result[2 * i + 2] := DIGITS[V[i] and $F];
  end;
end;

function ColorRefToHtml(C: COLORREF): string;
begin
  Result := '#' + ColorRefToHex(C);
end;

end.
