(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the shared gdi and theme helpers (THGdi, THGdiColors, THDarkMode,
  THThemeCore, THDrawUtils): they give the same values as the single
  functions kept here to compare with. no windows, no switch of the
  design (only memory dcs and the plain THThemeDark variable) }
unit tcGdi;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Graphics, LCLType, fpcunit, testregistry,
  THGdi, THGdiColors, THDarkMode, THThemeCore, THDrawUtils, THColorPicker;

type
  TTestGdi = class(TTestCase)
  published
    procedure OwnFrameProp;
    procedure CloakWithoutWindow;
    procedure DarkModeColorsOfTheme;
    procedure ThemeColorsKeepValues;
    procedure HexTexts;
    procedure HexSameAsOldCopies;
    procedure BlendBytes;
    procedure BlendSameAsTabBar;
    procedure BlendSameAsColorWheel;
    procedure DecColorSameAsDarker;
    procedure DividerColorOld;
    procedure FillAndFrame;
    procedure NoBrushLeft;
    procedure UiFont;
    procedure ThemedResource;
    procedure CachedBrushSame;
    procedure CachedBrushSolid;
    procedure CachedBrushNoGrowth;
    procedure CachedBrushFills;
    procedure CtlColorAnswer;
    procedure GlyphCodes;
    procedure SymbolFontNames;
    procedure SymbolFontMade;
    procedure SymbolGlyphsInBothFonts;
    procedure SymbolDrawnAndRestored;
    procedure PickColorNeedsAnchor;
  end;

implementation

{$R tcGdi.rc}

const
  GLYPHS: array[0..11] of WideChar = (GLYPH_CHEVRON_DOWN, GLYPH_CHEVRON_UP,
    GLYPH_PIN, GLYPH_CHECK, GLYPH_SUBMENU, GLYPH_PINNED, GLYPH_CLOSE, GLYPH_RADIO,
    GLYPH_MIN, GLYPH_MAX, GLYPH_RESTORE, GLYPH_INFO);

{ --- functions to compare with ------------------------- }

// ffmStructView.ThemeViewer.Hex
function OldStructHex(C: TColor): string;
begin
  C := ColorToRGB(C);
  Result := '#' + IntToHex(Red(C), 2) + IntToHex(Green(C), 2) + IntToHex(Blue(C), 2);
end;

// fdlgStats.CssColor and uStatChart.SvgColor
function OldCssColor(C: TColor): string;
var
  RGB: Integer;
begin
  RGB := ColorToRGB(C);
  Result := Format('#%.2x%.2x%.2x', [GetRValue(RGB), GetGValue(RGB), GetBValue(RGB)]);
end;

// THColorPicker.THColorText
function OldColorText(AColor: TColor): string;
var
  C: TColor;
begin
  if AColor = clNone then
    Exit('None');
  C := ColorToRGB(AColor);
  Result := Format('%.2x%.2x%.2x', [Red(C), Green(C), Blue(C)]);
end;

// THTabBar.PinLeaning.Mix
function OldTabMix(c1, c2: Byte; a: Double): Byte;
begin
  Result := Round(c1 * (1 - a) + c2 * a);
end;

// THColorPicker.BuildWheel.Mix (A1 the wheel, A2 the ground)
function OldWheelMix(A1, A2: Byte; Cov: Double): Word;
begin
  Result := Round(A1 * Cov + A2 * (1 - Cov)) * 257;
end;

function OldDarker(AColor: TColor; AAmount: Integer): TColor;
var
  C: LongInt;
  R, G, B: Integer;
begin
  C := ColorToRGB(AColor);
  R := Red(C) - AAmount;
  G := Green(C) - AAmount;
  B := Blue(C) - AAmount;
  if R < 0 then R := 0;
  if G < 0 then G := 0;
  if B < 0 then B := 0;
  Result := RGBToColor(R, G, B);
end;

// THThemeEngine.DividerColor (stays as it is)
function OldDivider(B, T: COLORREF): COLORREF;
  function Mix(X, Y: Byte): Byte;
  begin
    Result := X + (Integer(Y) - Integer(X)) div 5;
  end;
begin
  Result := Windows.RGB(Mix(GetRValue(B), GetRValue(T)), Mix(GetGValue(B), GetGValue(T)),
    Mix(GetBValue(B), GetBValue(T)));
end;

function GetGuiResources(Process: THandle; Flags: DWORD): DWORD; stdcall;
  external 'user32.dll';

const
  GR_GDIOBJECTS = 0;

{ --- tests --------------------------------------------------------------- }

procedure TTestGdi.OwnFrameProp;
begin
  // the name THFields (TTHEdit) sets and the theme engine reads
  AssertEquals('THOwnFrame', TH_OWN_FRAME_PROP);
end;

procedure TTestGdi.CloakWithoutWindow;
begin
  // no window: nothing happens, no exception
  SetWindowCloaked(0, True);
  SetWindowCloaked(0, False);
end;

procedure TTestGdi.DarkModeColorsOfTheme;
var
  D: TDarkModeColors;
begin
  // the values of the former constants of THDarkMode
  D := DarkModeColorsOf(ThemeColorsOf(True));
  AssertEquals('caption', $00202020, D.Caption);
  AssertEquals('frame line', $003A3A3A, D.FrameLine);
  AssertEquals('frame inner', $001F1F1F, D.FrameInner);
  AssertEquals('scroll corner', $00171717, D.ScrollCorner);
  AssertEquals('caption = window', ColorToRGB(ThemeColorsOf(True).Window), D.Caption);
  // the start values before the first switch are the same
  AssertEquals('default caption', $00202020, DarkModeColors.Caption);
  AssertEquals('default frame line', $003A3A3A, DarkModeColors.FrameLine);
  AssertEquals('default frame inner', $001F1F1F, DarkModeColors.FrameInner);
  AssertEquals('default scroll corner', $00171717, DarkModeColors.ScrollCorner);
end;

procedure TTestGdi.ThemeColorsKeepValues;
var
  L, D, Cur: TTHTheme;
begin
  L := ThemeColorsOf(False);
  D := ThemeColorsOf(True);
  // the set shown now is the one of its design
  Cur := ThemeColorsOf(THThemeDark);
  AssertTrue('current set', CompareMem(@Cur, @THTheme, SizeOf(TTHTheme)));
  AssertEquals('light window', RGBToColor($F9, $F9, $F9), L.Window);
  AssertEquals('light border', RGBToColor($D0, $D0, $D0), L.BtnBorder);
  AssertEquals('light menu hot', L.SubHot, L.MenuHot);
  AssertEquals('light gutter', clBtnShadow, L.GutterShadow);
  AssertEquals('light html blue', clBlue, L.HtmlBlue);
  AssertEquals('dark window', RGBToColor($20, $20, $20), D.Window);
  AssertEquals('dark border', RGBToColor($3A, $3A, $3A), D.BtnBorder);
  AssertEquals('dark preview', RGBToColor($17, $17, $17), D.PreviewBack);
  AssertEquals('dark chart back', D.Window, D.ChartBack);
  AssertEquals('dark gutter', D.Line, D.GutterShadow);
  AssertEquals('dark html red', RGBToColor($FF, $99, $A4), D.HtmlRed);
  AssertEquals('dark frame inner', RGBToColor($1F, $1F, $1F), D.FrameInner);
  AssertEquals('dark scroll corner', RGBToColor($17, $17, $17), D.ScrollCorner);
end;

procedure TTestGdi.HexTexts;
begin
  AssertEquals('#6CB6FF', ColorToHtml(RGBToColor($6C, $B6, $FF)));
  AssertEquals('#800000', ColorToHtml(clMaroon));
  AssertEquals('#008000', ColorToHtml(clGreen));
  AssertEquals('#000000', ColorToHtml(clBlack));
  AssertEquals('#FFFFFF', ColorToHtml(clWhite));
  AssertEquals('#FFFFFF', ColorToHtml(clNone));
  AssertEquals('#0A0B0C', ColorToHtml(RGBToColor($0A, $0B, $0C)));
  AssertEquals('#ABCDEF', ColorToHtml(RGBToColor($AB, $CD, $EF)));
  AssertEquals('#' + ColorRefToHex(ColorToRGB(clBtnFace)), ColorToHtml(clBtnFace));
  AssertEquals('563412', ColorToHex($00123456));
  AssertEquals('563412', ColorRefToHex($00123456));
  AssertEquals('#563412', ColorRefToHtml($FF123456));
  AssertEquals('None', THColorText(clNone));
  AssertEquals('010203', THColorText(RGBToColor(1, 2, 3)));
end;

procedure TTestGdi.HexSameAsOldCopies;
const
  SYS: array[0..5] of TColor = (clBtnFace, clWindow, clWindowText, clHighlight,
    clBtnShadow, clNone);
var
  i: Integer;
  C: TColor;
begin
  for i := 0 to 4095 do
  begin
    C := RGBToColor((i * 37) and $FF, (i * 101 + 7) and $FF, (i * 13 + i shr 4) and $FF);
    AssertEquals('struct', OldStructHex(C), ColorToHtml(C));
    AssertEquals('css', OldCssColor(C), ColorToHtml(C));
    AssertEquals('text', OldColorText(C), THColorText(C));
  end;
  for i := 0 to High(SYS) do
  begin
    AssertEquals('struct sys', OldStructHex(SYS[i]), ColorToHtml(SYS[i]));
    AssertEquals('css sys', OldCssColor(SYS[i]), ColorToHtml(SYS[i]));
    AssertEquals('text sys', OldColorText(SYS[i]), THColorText(SYS[i]));
  end;
end;

procedure TTestGdi.BlendBytes;
begin
  AssertEquals(128, BlendByte(0, 255, 0.5));
  AssertEquals(0, BlendByte(1, 0, 0.5));
  AssertEquals(2, BlendByte(3, 0, 0.5));
  AssertEquals(10, BlendByte(10, 20, 0));
  AssertEquals(20, BlendByte(10, 20, 1));
  AssertEquals(Integer(RGB(128, 64, 32)), Integer(BlendRgb(RGB(0, 0, 0), RGB(255, 128, 64), 0.5)));
end;

procedure TTestGdi.BlendSameAsTabBar;
var
  c1, c2, n: Integer;
  a: Double;
  bg, Color: COLORREF;
begin
  for n := 1 to 16 do
  begin
    a := n / 16;
    for c1 := 0 to 255 do
      for c2 := 0 to 255 do
        if BlendByte(c1, c2, a) <> OldTabMix(c1, c2, a) then
          Fail(Format('tab bar %d %d %d', [c1, c2, n]));
    // whole pixels, as PinLeaning mixes them
    bg := RGB(n * 15, 255 - n * 9, n * 3);
    Color := RGB(64, 64, 64);
    AssertEquals('pixel', Integer(RGB(OldTabMix(GetRValue(bg), GetRValue(Color), a),
      OldTabMix(GetGValue(bg), GetGValue(Color), a), OldTabMix(GetBValue(bg), GetBValue(Color), a))),
      Integer(BlendRgb(bg, Color, a)));
  end;
end;

procedure TTestGdi.BlendSameAsColorWheel;
var
  c, bg, k: Integer;
  Cov: Double;
begin
  RandSeed := 4711;
  for k := 0 to 299 do
  begin
    case k of
      0: Cov := 0;
      1: Cov := 1;
      2: Cov := 0.5;
      3: Cov := 1 / 3;
      4: Cov := 2 / 3;
      5: Cov := 0.1;
    else
      Cov := Random;
    end;
    for c := 0 to 255 do
      for bg := 0 to 255 do
        if BlendByte(bg, c, Cov) * 257 <> OldWheelMix(c, bg, Cov) then
          Fail(Format('wheel %d %d %g', [c, bg, Cov]));
  end;
end;

procedure TTestGdi.DecColorSameAsDarker;
var
  r, g, b, k: Integer;
  C: TColor;
const
  AMOUNTS: array[0..1] of Integer = (26, 52);
begin
  for k := 0 to 1 do
    for r := 0 to 255 do
      for g := 0 to 15 do
        for b := 0 to 15 do
        begin
          C := RGBToColor(r, g * 17, b * 17);
          if DecColor(C, AMOUNTS[k]) <> OldDarker(C, AMOUNTS[k]) then
            Fail(Format('darker %d %d %d %d', [r, g, b, AMOUNTS[k]]));
        end;
  AssertEquals('btn face', OldDarker(clBtnFace, 26), DecColor(clBtnFace, 26));
  AssertEquals('btn face 52', OldDarker(clBtnFace, 52), DecColor(clBtnFace, 52));
end;

procedure TTestGdi.DividerColorOld;
begin
  // DividerColor keeps its own formula: a blend with Round would give
  // $D1D1D1 instead of $D2D2D2 in the light design
  AssertEquals('dark', $00565656, Integer(OldDivider($2C2C2C, $FFFFFF)));
  AssertEquals('dark blend', $00565656, Integer(BlendRgb($2C2C2C, $FFFFFF, 0.2)));
  AssertEquals('light', $00D2D2D2, Integer(OldDivider($FFFFFF, $1B1B1B)));
  AssertEquals('light blend differs', $00D1D1D1, Integer(BlendRgb($FFFFFF, $1B1B1B, 0.2)));
end;

type
  TMemDC = record
    DC: HDC;
    Bmp, Old: HBITMAP;
  end;

function MakeMemDC(Fill: COLORREF): TMemDC;
begin
  Result.DC := CreateCompatibleDC(0);
  Result.Bmp := CreateBitmap(10, 10, 1, 32, nil);
  Result.Old := SelectObject(Result.DC, Result.Bmp);
  FillRgb(Result.DC, Rect(0, 0, 10, 10), Fill);
end;

procedure FreeMemDC(var M: TMemDC);
begin
  SelectObject(M.DC, M.Old);
  DeleteObject(M.Bmp);
  DeleteDC(M.DC);
end;

procedure TTestGdi.FillAndFrame;
var
  M: TMemDC;
begin
  M := MakeMemDC($000000);
  try
    FillRgb(M.DC, Rect(2, 2, 8, 8), $123456);
    AssertEquals('inside', $123456, Integer(GetPixel(M.DC, 2, 2)));
    AssertEquals('inside 2', $123456, Integer(GetPixel(M.DC, 7, 7)));
    AssertEquals('outside', 0, Integer(GetPixel(M.DC, 8, 8)));
    AssertEquals('outside 2', 0, Integer(GetPixel(M.DC, 1, 1)));
    FillRgb(M.DC, Rect(0, 0, 10, 10), 0);
    FrameRgb(M.DC, Rect(2, 2, 8, 8), $654321);
    AssertEquals('frame', $654321, Integer(GetPixel(M.DC, 2, 5)));
    AssertEquals('frame 2', $654321, Integer(GetPixel(M.DC, 7, 2)));
    AssertEquals('centre', 0, Integer(GetPixel(M.DC, 5, 5)));
    AssertEquals('outside frame', 0, Integer(GetPixel(M.DC, 8, 5)));
    FillColor(M.DC, Rect(0, 0, 10, 10), clRed);
    AssertEquals('red', $0000FF, Integer(GetPixel(M.DC, 5, 5)));
    FillColor(M.DC, Rect(0, 0, 10, 10), clBtnFace);
    AssertEquals('btn face', Integer(ColorToRGB(clBtnFace)), Integer(GetPixel(M.DC, 5, 5)));
    FillRgb(M.DC, Rect(0, 0, 10, 10), 0);
    FrameColor(M.DC, Rect(0, 0, 10, 10), clLime);
    AssertEquals('lime frame', $00FF00, Integer(GetPixel(M.DC, 0, 0)));
    AssertEquals('lime centre', 0, Integer(GetPixel(M.DC, 5, 5)));
  finally
    FreeMemDC(M);
  end;
end;

procedure TTestGdi.NoBrushLeft;
var
  M: TMemDC;
  Before, i: Integer;
begin
  M := MakeMemDC(0);
  try
    Before := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
    for i := 1 to 1000 do
    begin
      FillRgb(M.DC, Rect(0, 0, 5, 5), i);
      FrameRgb(M.DC, Rect(0, 0, 5, 5), i);
      FillColor(M.DC, Rect(0, 0, 5, 5), clBtnFace);
      FrameColor(M.DC, Rect(0, 0, 5, 5), clRed);
    end;
    AssertEquals(Before, Integer(GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS)));
  finally
    FreeMemDC(M);
  end;
end;

procedure TTestGdi.UiFont;

  procedure Check(F: HFONT; Height, Weight, Esc: Integer);
  var
    LF: TLogFontW;
  begin
    try
      AssertTrue('font', F <> 0);
      AssertEquals('size', SizeOf(LF), GetObjectW(F, SizeOf(LF), @LF));
      AssertTrue('face', UnicodeString(PWideChar(@LF.lfFaceName[0])) = 'Segoe UI');
      AssertEquals('height', Height, LF.lfHeight);
      AssertEquals('weight', Weight, LF.lfWeight);
      AssertEquals('escapement', Esc, LF.lfEscapement);
      AssertEquals('orientation', Esc, LF.lfOrientation);
      AssertEquals('quality', CLEARTYPE_QUALITY, LF.lfQuality);
      AssertEquals('charset', DEFAULT_CHARSET, LF.lfCharSet);
      AssertEquals('pitch', DEFAULT_PITCH, LF.lfPitchAndFamily);
      AssertEquals('italic', 0, LF.lfItalic);
      AssertEquals('width', 0, LF.lfWidth);
    finally
      DeleteObject(F);
    end;
  end;

begin
  Check(CreateUiFont(-12), -12, FW_NORMAL, 0);
  Check(CreateUiFont(-12, FW_NORMAL, 2700), -12, FW_NORMAL, 2700);
  Check(CreateUiFont(-9, FW_SEMIBOLD), -9, FW_SEMIBOLD, 0);
end;

procedure TTestGdi.ThemedResource;
var
  Old: Boolean;
begin
  Old := THThemeDark;
  try
    THThemeDark := False;
    AssertEquals('light', 'TCGDI_RES', ThemedResName(HInstance, 'TCGDI_RES'));
    AssertEquals('light only', 'TCGDI_LIGHTONLY', ThemedResName(HInstance, 'TCGDI_LIGHTONLY'));
    THThemeDark := True;
    AssertEquals('dark', 'TCGDI_RES_DARK', ThemedResName(HInstance, 'TCGDI_RES'));
    AssertEquals('no dark one', 'TCGDI_LIGHTONLY', ThemedResName(HInstance, 'TCGDI_LIGHTONLY'));
    AssertEquals('missing', 'TCGDI_NONE', ThemedResName(HInstance, 'TCGDI_NONE'));
  finally
    THThemeDark := Old;
  end;
end;

procedure TTestGdi.CachedBrushSame;
var
  A: HBRUSH;
begin
  A := CachedBrush($123456);
  AssertTrue('made', A <> 0);
  AssertEquals('same colour', PtrUInt(A), PtrUInt(CachedBrush($123456)));
  AssertTrue('other colour', CachedBrush($654321) <> A);
end;

procedure TTestGdi.CachedBrushSolid;
var
  LB: Windows.TLogBrush;
begin
  FillChar(LB, SizeOf(LB), 0);
  AssertEquals('size', SizeOf(LB), GetObject(CachedBrush($2C2C2C), SizeOf(LB), @LB));
  AssertEquals('solid', BS_SOLID, Integer(LB.lbStyle));
  AssertEquals('colour', $2C2C2C, Integer(LB.lbColor));
end;

{ the same few colours again and again (switches of the design): at most one
  brush per colour, and they stay valid }
procedure TTestGdi.CachedBrushNoGrowth;
const
  COLORS: array[0..2] of COLORREF = ($00ABCDE1, $00ABCDE2, $00ABCDE3);
var
  Before, i: Integer;
begin
  Before := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
  for i := 1 to 1000 do
    CachedBrush(COLORS[i mod 3]);
  AssertTrue('grows', Integer(GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS)) - Before <= 3);
  for i := 0 to 2 do
    AssertEquals('valid ' + IntToStr(i), OBJ_BRUSH, Integer(GetObjectType(CachedBrush(COLORS[i]))));
end;

procedure TTestGdi.CachedBrushFills;
var
  M: TMemDC;
begin
  M := MakeMemDC(0);
  try
    Windows.FillRect(M.DC, Rect(0, 0, 10, 10), CachedBrush($00336699));
    AssertEquals('pixel', $00336699, Integer(GetPixel(M.DC, 5, 5)));
  finally
    FreeMemDC(M);
  end;
end;

{ the reply to WM_CTLCOLOR* (combo lists, the dialogs of windows) }
procedure TTestGdi.CtlColorAnswer;
var
  DC: HDC;
  R: LRESULT;
begin
  DC := CreateCompatibleDC(0);
  try
    R := CtlColorReply(DC, $00FFFFFF, $002C2C2C);
    AssertEquals('text', $FFFFFF, Integer(GetTextColor(DC)));
    AssertEquals('back', $2C2C2C, Integer(GetBkColor(DC)));
    AssertEquals('brush', PtrUInt(CachedBrush($2C2C2C)), PtrUInt(R));
  finally
    DeleteDC(DC);
  end;
end;

{ the glyph constants against the codes the program had at its places }
procedure TTestGdi.GlyphCodes;
const
  CODES: array[0..11] of Word = ($E70D, $E70E, $E718, $E73E, $E76C, $E840, $E8BB,
    $E915, $E921, $E922, $E923, $E946);
var
  i: Integer;
begin
  for i := 0 to High(CODES) do
    AssertEquals(IntToStr(i), CODES[i], Ord(GLYPHS[i]));
end;

function FamilyFound(LogFont, Metric: Pointer; FontType: DWORD; Param: LPARAM): LongInt; stdcall;
begin
  PBoolean(Param)^ := True;
  Result := 0;
end;

function HasFamily(const Name: UnicodeString): Boolean;
var
  DC: HDC;
  LF: TLogFontW;
begin
  Result := False;
  FillChar(LF, SizeOf(LF), 0);
  LF.lfCharSet := DEFAULT_CHARSET;
  Move(PWideChar(Name)^, LF.lfFaceName, Length(Name) * SizeOf(WideChar));
  DC := CreateCompatibleDC(0);
  EnumFontFamiliesExW(DC, @LF, @FamilyFound, LPARAM(@Result), 0);
  DeleteDC(DC);
end;

procedure TTestGdi.SymbolFontNames;
begin
  AssertTrue('mdl2', SymbolFontName(False) = SYMBOL_FONT_MDL2);
  if HasFamily(SYMBOL_FONT_FLUENT) then
    AssertTrue('fluent', SymbolFontName(True) = SYMBOL_FONT_FLUENT)
  else
    AssertTrue('fallback', SymbolFontName(True) = SYMBOL_FONT_MDL2);
end;

procedure TTestGdi.SymbolFontMade;
var
  Fluent: Boolean;
  Fnt: HFONT;
  LF: TLogFontW;
begin
  for Fluent := False to True do
  begin
    Fnt := CreateSymbolFont(-10, Fluent);
    try
      FillChar(LF, SizeOf(LF), 0);
      AssertTrue('logfont', GetObjectW(Fnt, SizeOf(LF), @LF) > 0);
      AssertEquals('height', -10, LF.lfHeight);
      AssertEquals('weight', FW_NORMAL, LF.lfWeight);
      AssertEquals('cleartype', 5, LF.lfQuality);
      AssertTrue('face', UnicodeString(PWideChar(@LF.lfFaceName[0])) = SymbolFontName(Fluent));
    finally
      DeleteObject(Fnt);
    end;
  end;
end;

function GetGlyphIndicesW(DC: HDC; Str: PWideChar; C: Integer; Indices: PWord;
  Flags: DWORD): DWORD; stdcall; external 'gdi32.dll';

{ the fallback holds: every glyph is in both fonts (those installed here) }
procedure TTestGdi.SymbolGlyphsInBothFonts;
const
  MARK_MISSING = 1; // GGI_MARK_NONEXISTING_GLYPHS
var
  Fluent: Boolean;
  Fnt, Old: HGDIOBJ;
  DC: HDC;
  i: Integer;
  Index: Word;
  G: WideChar;
begin
  DC := CreateCompatibleDC(0);
  try
    for Fluent := False to True do
    begin
      if not HasFamily(SymbolFontName(Fluent)) then
        Continue;
      Fnt := CreateSymbolFont(-16, Fluent);
      Old := SelectObject(DC, Fnt);
      try
        for i := 0 to High(GLYPHS) do
        begin
          G := GLYPHS[i];
          Index := $FFFF;
          AssertEquals('asked', 1, Integer(GetGlyphIndicesW(DC, @G, 1, @Index, MARK_MISSING)));
          AssertTrue(IntToHex(Ord(G), 4), Index <> $FFFF);
        end;
      finally
        SelectObject(DC, Old);
        DeleteObject(Fnt);
      end;
    end;
  finally
    DeleteDC(DC);
  end;
end;

procedure TTestGdi.SymbolDrawnAndRestored;
var
  M: TMemDC;
  Font: HGDIOBJ;
  x, y, Dark: Integer;
begin
  M := MakeMemDC($FFFFFF);
  try
    SetTextColor(M.DC, $00112233);
    SetBkMode(M.DC, OPAQUE);
    Font := GetCurrentObject(M.DC, OBJ_FONT);
    DrawSymbol(M.DC, Rect(0, 0, 10, 10), GLYPH_CHECK, $000000, -10);
    AssertEquals('text colour', $00112233, Integer(GetTextColor(M.DC)));
    AssertEquals('mode', OPAQUE, GetBkMode(M.DC));
    AssertTrue('font', GetCurrentObject(M.DC, OBJ_FONT) = Font);
    Dark := 0;
    for y := 0 to 9 do
      for x := 0 to 9 do
        if (GetPixel(M.DC, x, y) and $FFFFFF) <> $FFFFFF then
          Inc(Dark);
    AssertTrue('drawn', Dark > 0);
  finally
    FreeMemDC(M);
  end;
end;

// the colour dialog is only a drop-down: without its control it
// fails before any form is made
procedure TTestGdi.PickColorNeedsAnchor;
var
  C: TColor;
  Raised: Boolean;
begin
  C := clBlack;
  Raised := False;
  try
    THPickColorAt(clRed, False, nil, C);
  except
    on EArgumentNilException do
      Raised := True;
  end;
  AssertTrue('nil anchor raises', Raised);
end;

initialization
  RegisterTest(TTestGdi);
end.
