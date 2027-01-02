(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the colours of the two designs: contrasts,
  the fixed colours of the light design, the table and
  the drawing of the status symbols. no windows, no switch of the design: the
  colour sets come from ThemeColorsOf, THTheme is set for a moment and put
  back, the symbols are drawn into memory bitmaps }
unit tcTheme;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Math, Graphics, Dialogs, fpcunit, testregistry,
  Controls, StdCtrls, Forms, ExtCtrls, ComCtrls, THFields,
  THThemeCore, THThemeEngine, THDarkMode, THLists, THThemeApply, THThemedForm, THDrawUtils,
  THGdiColors, THPanels, CalcEditWithButton, uVclDialogs,
  fdlgOpenProcess, fdlgSelect;

type
  TTestTheme = class(TTestCase)
  private
    FSaved: TTHTheme;
    FSavedDark: Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ContrastFormula;
    procedure SymbolMarkContrast;
    procedure StatusStyleTable;
    procedure InfoAndDialogTables;
    procedure MarkLeftAsBefore;
    procedure DrawSymbolLarge;
    procedure DrawSymbolSmall;
    procedure DrawSymbolKeepsBrushStyle;
    procedure CloseRedOneColour;
    procedure TabBarLightAsBefore;
    procedure TabPinContrast;
    procedure TabBarSystemColours;
    procedure ErrorTextContrast;
    procedure WarnBackContrast;
    procedure HtmlMapLightAsBefore;
    procedure StatLabelsAsBefore;
    procedure WorkspaceOneColour;
    procedure InfoBarActionWidth;
    procedure ReadProcessError;
  end;

  { the structure of the theme: the system colours the
    engine answers, the frame painter, the form listener. no switch of the
    design and no window: the colours come from ThemeColorsOf, the flag of
    the design is set for a moment and put back; the forms are made with
    CreateNew and never shown, the frames are painted into memory bitmaps }
  TTestThemeStructure = class(TTestCase)
  private
    FSaved: TTHTheme;
    FSavedDark: Boolean;
    procedure UseDesign(Dark: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SysColorsDark;
    procedure SysColorsLight;
    procedure SysColorBrushDark;
    procedure ThemeReady;
    procedure FrameRingsTable;
    procedure FrameRingsPixels;
    procedure FrameRingsAsOldListFrame;
    procedure ScrollCorner;
    procedure ListInner;
    procedure ListCheckBoxes;
    procedure ListFrameStaysDark;
    procedure FieldMarginNewFont;
    procedure NumberMarginNewFont;
    procedure ListenerBookkeeping;
    procedure FormsPassOrder;
    procedure FormsWithoutStore;
    procedure PlainFormWithStore;
    procedure FormFreedMeanwhile;
    procedure FollowWithoutWindow;
  end;

implementation

{ --- helpers ------------------------------------------------------------- }

// relative luminance after wcag 2
function Luminance(C: TColor): Double;

  function Channel(B: Byte): Double;
  var
    V: Double;
  begin
    V := B / 255;
    if V <= 0.03928 then
      Result := V / 12.92
    else
      Result := Exp(2.4 * Ln((V + 0.055) / 1.055));
  end;

var
  R: COLORREF;
begin
  R := ColorToRGB(C);
  Result := 0.2126 * Channel(GetRValue(R)) + 0.7152 * Channel(GetGValue(R)) +
    0.0722 * Channel(GetBValue(R));
end;

function Contrast(A, B: TColor): Double;
var
  La, Lb, T: Double;
begin
  La := Luminance(A);
  Lb := Luminance(B);
  if La < Lb then
  begin
    T := La; La := Lb; Lb := T;
  end;
  Result := (La + 0.05) / (Lb + 0.05);
end;

function Near(A, B: TColor; Tol: Integer): Boolean;
var
  X, Y: COLORREF;
begin
  X := ColorToRGB(A);
  Y := ColorToRGB(B);
  Result := (Abs(Integer(GetRValue(X)) - GetRValue(Y)) <= Tol) and
    (Abs(Integer(GetGValue(X)) - GetGValue(Y)) <= Tol) and
    (Abs(Integer(GetBValue(X)) - GetBValue(Y)) <= Tol);
end;

const
  DESIGN_NAME: array[Boolean] of string = ('light', 'dark');

procedure TTestTheme.SetUp;
begin
  FSaved := THTheme;
  FSavedDark := THThemeDark;
end;

procedure TTestTheme.TearDown;
begin
  THTheme := FSaved;
  THThemeDark := FSavedDark;
end;

{ --- status symbols -------------------------------------------- }

procedure TTestTheme.ContrastFormula;
begin
  AssertEquals('black on white', 21, Contrast(clBlack, clWhite), 0.01);
  AssertEquals('same', 1, Contrast(clGray, clGray), 0.0001);
  // known values
  AssertEquals('white on $C42B1C', 5.66, Contrast(clWhite, RGBToColor($C4, $2B, $1C)), 0.01);
  AssertEquals('white on $E81123', 4.63, Contrast(clWhite, RGBToColor($E8, $11, $23)), 0.01);
  AssertEquals('white on $FCE100', 1.32, Contrast(clWhite, RGBToColor($FC, $E1, $00)), 0.01);
end;

procedure TTestTheme.SymbolMarkContrast;
var
  Dark: Boolean;
  T: TTHTheme;
begin
  for Dark := False to True do
  begin
    T := ThemeColorsOf(Dark);
    AssertTrue(DESIGN_NAME[Dark] + ' info', Contrast(T.SymbolMark, T.AccFill) >= 4.5);
    AssertTrue(DESIGN_NAME[Dark] + ' warning', Contrast(T.SymbolMark, T.WarnSymbol) >= 4.5);
    AssertTrue(DESIGN_NAME[Dark] + ' error', Contrast(T.SymbolMark, T.ErrorSymbol) >= 4.5);
  end;
  // white as mark would fail in the dark
  T := ThemeColorsOf(True);
  AssertTrue('white in the dark', Contrast(clWhite, T.WarnSymbol) < 4.5);
  // and the light design keeps its white mark
  AssertEquals('light mark', clWhite, ThemeColorsOf(False).SymbolMark);
end;

procedure TTestTheme.StatusStyleTable;
var
  Fill: TColor;
  Mark: Char;
begin
  // distinct values, so that each kind shows which field it takes
  THTheme.AccFill := $000001;
  THTheme.WarnSymbol := $000002;
  THTheme.ErrorSymbol := $000003;
  StatusSymbolStyle(skInfo, Fill, Mark);
  AssertEquals('info fill', $000001, Fill);
  AssertEquals('info mark', 'i', Mark);
  StatusSymbolStyle(skWarning, Fill, Mark);
  AssertEquals('warning fill', $000002, Fill);
  AssertEquals('warning mark', '!', Mark);
  StatusSymbolStyle(skError, Fill, Mark);
  AssertEquals('error fill', $000003, Fill);
  AssertEquals('error mark', 'X', Mark);
  StatusSymbolStyle(skQuestion, Fill, Mark);
  AssertEquals('question fill', $000001, Fill);
  AssertEquals('question mark', '?', Mark);
end;

procedure TTestTheme.InfoAndDialogTables;
begin
  // the info bar and the empty state: each kind its own symbol
  AssertTrue('ikInfo', INFO_STATUS[ikInfo] = skInfo);
  AssertTrue('ikWarning', INFO_STATUS[ikWarning] = skWarning);
  AssertTrue('ikError', INFO_STATUS[ikError] = skError);
  // the message dialog
  AssertTrue('mtWarning', DLG_STATUS[mtWarning] = skWarning);
  AssertTrue('mtError', DLG_STATUS[mtError] = skError);
  AssertTrue('mtInformation', DLG_STATUS[mtInformation] = skInfo);
  AssertTrue('mtConfirmation', DLG_STATUS[mtConfirmation] = skQuestion);
  AssertTrue('mtCustom', DLG_STATUS[mtCustom] = skInfo);
end;

procedure TTestTheme.MarkLeftAsBefore;
var
  W, TW: Integer;
begin
  // info bar and dialog
  for TW := 3 to 14 do
  begin
    AssertEquals('info bar', 12 + (16 - TW) div 2, StatusMarkLeft(12, 16, TW));
    AssertEquals('dialog', (32 - TW) div 2, StatusMarkLeft(0, 32, TW));
  end;
  // the empty state centres the mark in the circle, not in its width: one
  // pixel further left only when the width and the mark are both odd
  for W := 100 to 101 do
    for TW := 9 to 10 do
      if Odd(W) and Odd(TW) then
        AssertEquals('empty odd', (W - TW) div 2 - 1, StatusMarkLeft((W - 32) div 2, 32, TW))
      else
        AssertEquals('empty', (W - TW) div 2, StatusMarkLeft((W - 32) div 2, 32, TW));
end;

{ draws a warning symbol of Size on a green ground; Mark: the colour of the
  mark; checks ground, circle and mark }
procedure CheckDrawn(const AName: string; Size: Integer; Mark: TColor;
  const AFontName: string; AFontHeight: Integer);
const
  BACK = $0000FF00;
var
  B: TBitmap;
  x, y: Integer;
  Found: Boolean;
begin
  THTheme.SymbolMark := Mark;
  B := TBitmap.Create;
  try
    B.SetSize(Size, Size);
    B.Canvas.Brush.Color := BACK;
    B.Canvas.FillRect(0, 0, Size, Size);
    if AFontName <> '' then
      B.Canvas.Font.Name := AFontName;
    B.Canvas.Font.Height := AFontHeight;
    DrawStatusSymbol(B.Canvas, 0, 0, Size, skWarning, BACK);
    TAssert.AssertTrue(AName + ' ground', Near(B.Canvas.Pixels[0, 0], BACK, 2));
    // inside the circle, above the mark
    TAssert.AssertTrue(AName + ' circle', Near(B.Canvas.Pixels[Size div 2, Size * 3 div 32],
      THTheme.WarnSymbol, 2));
    Found := False;
    for y := Size div 4 to Size * 3 div 4 do
      for x := Size * 3 div 8 to Size * 5 div 8 do
        if Near(B.Canvas.Pixels[x, y], Mark, 40) then
          Found := True;
    TAssert.AssertTrue(AName + ' mark', Found);
    TAssert.AssertTrue(AName + ' mark bold', fsBold in B.Canvas.Font.Style);
  finally
    B.Free;
  end;
end;

procedure TTestTheme.DrawSymbolLarge;
begin
  // the message dialog and the empty state: 32 pixels, -18
  THTheme := ThemeColorsOf(False);
  CheckDrawn('light 32', 32, clWhite, 'Segoe UI', -18);
  THTheme := ThemeColorsOf(True);
  CheckDrawn('dark 32', 32, clBlack, 'Segoe UI', -18);
end;

procedure TTestTheme.DrawSymbolSmall;
begin
  // the info bar: 16 pixels in its font (the default font of the canvas)
  THTheme := ThemeColorsOf(False);
  CheckDrawn('light 16', 16, clWhite, '', -12);
  THTheme := ThemeColorsOf(True);
  CheckDrawn('dark 16', 16, clBlack, '', -12);
end;

procedure TTestTheme.DrawSymbolKeepsBrushStyle;
var
  B: TBitmap;
begin
  B := TBitmap.Create;
  try
    B.SetSize(32, 32);
    B.Canvas.Brush.Style := bsSolid;
    DrawStatusSymbol(B.Canvas, 0, 0, 32, skError, clWhite);
    AssertTrue('solid', B.Canvas.Brush.Style = bsSolid);
    // the info bar and the empty state draw their text transparent after it
    B.Canvas.Brush.Style := bsClear;
    DrawStatusSymbol(B.Canvas, 0, 0, 32, skInfo, clWhite);
    AssertTrue('clear', B.Canvas.Brush.Style = bsClear);
  finally
    B.Free;
  end;
end;

{ --- tab bar and close buttons -------------------------------------- }

procedure TTestTheme.CloseRedOneColour;
var
  Dark: Boolean;
  T: TTHTheme;
begin
  for Dark := False to True do
  begin
    T := ThemeColorsOf(Dark);
    AssertEquals(DESIGN_NAME[Dark] + ' close', RGBToColor($C4, $2B, $1C), T.CloseHot);
    AssertEquals(DESIGN_NAME[Dark] + ' close text', clWhite, T.CloseHotText);
    AssertTrue(DESIGN_NAME[Dark] + ' close contrast', Contrast(T.CloseHotText, T.CloseHot) >= 4.5);
  end;
end;

procedure TTestTheme.TabBarLightAsBefore;
var
  L: TTHTheme;
begin
  L := ThemeColorsOf(False);
  AssertEquals('pin hover', RGBToColor($DA, $DA, $DA), L.TabBtnHot);
  AssertEquals('pin', RGBToColor($40, $40, $40), L.TabPin);
end;

procedure TTestTheme.TabPinContrast;
var
  Dark: Boolean;
  T: TTHTheme;
begin
  for Dark := False to True do
  begin
    T := ThemeColorsOf(Dark);
    // inactive tab, active tab, tab under the mouse, the hover of the pin
    AssertTrue(DESIGN_NAME[Dark] + ' pin on window', Contrast(T.TabPin, T.Window) >= 3);
    AssertTrue(DESIGN_NAME[Dark] + ' pin on surface', Contrast(T.TabPin, T.Surface) >= 3);
    AssertTrue(DESIGN_NAME[Dark] + ' pin on sub hot', Contrast(T.TabPin, T.SubHot) >= 3);
    AssertTrue(DESIGN_NAME[Dark] + ' pin on hover', Contrast(T.TabPin, T.TabBtnHot) >= 3);
    AssertTrue(DESIGN_NAME[Dark] + ' hover <> sub hot', T.TabBtnHot <> T.SubHot);
    AssertTrue(DESIGN_NAME[Dark] + ' hover <> surface', T.TabBtnHot <> T.Surface);
  end;
end;

procedure TTestTheme.TabBarSystemColours;
begin
  // clBtnText and clGrayText of the theme engine give the same colours
  THTheme := ThemeColorsOf(False);
  AssertEquals('btn text', ColorToRGB(THTheme.Text), ColorToRGB(clBtnText));
  AssertEquals('gray text', ColorToRGB(THTheme.TextDisabled), ColorToRGB(clGrayText));
end;

{ --- error and warning texts ---------------------------------------- }

procedure TTestTheme.ErrorTextContrast;
var
  Dark: Boolean;
  T: TTHTheme;
begin
  for Dark := False to True do
  begin
    T := ThemeColorsOf(Dark);
    AssertTrue(DESIGN_NAME[Dark] + ' error text', Contrast(T.ErrorText, T.Surface) >= 4.5);
  end;
  // plain red is too light on white
  AssertTrue('clRed', Contrast(clRed, clWhite) < 4.5);
end;

procedure TTestTheme.WarnBackContrast;
var
  Dark: Boolean;
  T: TTHTheme;
begin
  for Dark := False to True do
  begin
    T := ThemeColorsOf(Dark);
    AssertTrue(DESIGN_NAME[Dark] + ' text on warning', Contrast(T.Text, T.WarnBack) >= 4.5);
  end;
end;

procedure TTestTheme.HtmlMapLightAsBefore;
var
  L: TTHTheme;
begin
  // the structure view maps the colour names in the light design too: to
  // the same colours
  L := ThemeColorsOf(False);
  AssertEquals('blue', '#0000FF', ColorToHtml(L.HtmlBlue));
  AssertEquals('navy', '#000080', ColorToHtml(L.HtmlNavy));
  AssertEquals('teal', '#008080', ColorToHtml(L.HtmlTeal));
  AssertEquals('red', '#FF0000', ColorToHtml(L.HtmlRed));
  AssertEquals('dark blue', '#6CB6FF', ColorToHtml(ThemeColorsOf(True).HtmlBlue));
end;

{ --- statistics ----------------------------------- }

procedure TTestTheme.StatLabelsAsBefore;
var
  L: TTHTheme;
begin
  // the colour the form file of the statistics had for the label
  L := ThemeColorsOf(False);
  AssertEquals('error', clRed, L.ChartError);
end;

{ --- work area ------------------------------------------------------ }

procedure TTestTheme.WorkspaceOneColour;
begin
  // the theme engine redirects GetSysColor of this program too
  THTheme := ThemeColorsOf(False);
  THThemeDark := False;
  AssertEquals('light form', $00F9F9F9, GetSysColor(COLOR_BTNFACE));
  THTheme := ThemeColorsOf(True);
  THThemeDark := True;
  AssertEquals('dark form', ColorToRGB(THTheme.Window), GetSysColor(COLOR_BTNFACE));
  AssertEquals('dark work area', ColorToRGB(THTheme.Window), GetSysColor(COLOR_APPWORKSPACE));
end;

{ --- the info bar with a button on it ----------------------------- }

procedure TTestTheme.InfoBarActionWidth;
var
  Bar: TTHInfoBar;
  H0, H1: Integer;
begin
  // no window: NeededHeight measures on a bitmap
  Bar := TTHInfoBar.Create(nil);
  try
    AssertEquals('default', 0, Bar.ActionWidth);
    Bar.Caption := 'Windows lets only programs with administrator rights read ' +
      'the memory of most processes. Start the program as administrator.';
    AssertEquals('one line at least', 40, Bar.NeededHeight(5000));
    H0 := Bar.NeededHeight(400);
    Bar.ActionWidth := 200;
    H1 := Bar.NeededHeight(400);
    AssertTrue('narrower text, more lines', H1 > H0);
    Bar.ActionWidth := -5;
    AssertEquals('not negative', 0, Bar.ActionWidth);
  finally
    Bar.Free;
  end;
end;

{ --- the error of a failed read ----------------------------------- }

procedure TTestTheme.ReadProcessError;
var
  Buf: array[0..15] of Byte;
  Err: DWORD;
begin
  // address 0 of the own process cannot be read: the error of windows must
  // reach the caller, not that of the calls after it (0 or 1300)
  SetLastError(0);
  AssertFalse('read', ReadProcMemory(Buf, GetCurrentProcessId, 0, SizeOf(Buf)));
  Err := GetLastError;
  AssertTrue('error ' + IntToStr(Err), (Err = ERROR_PARTIAL_COPY) or (Err = ERROR_NOACCESS));
end;

{ --- TTestThemeStructure ---------------------------------------------- }

procedure TTestThemeStructure.SetUp;
begin
  FSaved := THTheme;
  FSavedDark := THThemeDark;
end;

procedure TTestThemeStructure.TearDown;
begin
  THTheme := FSaved;
  THThemeDark := FSavedDark;
end;

procedure TTestThemeStructure.UseDesign(Dark: Boolean);
begin
  THTheme := ThemeColorsOf(Dark);
  THThemeDark := Dark;
end;

type
  TGetSysColorProc = function(Index: Integer): DWORD; stdcall;

{ the colour of windows itself, past the redirection of this module }
function WindowsSysColor(Index: Integer): DWORD;
var
  P: TGetSysColorProc;
begin
  P := TGetSysColorProc(GetProcAddress(GetModuleHandle('user32.dll'), 'GetSysColor'));
  Result := P(Index);
end;

{ --- the system colours the engine answers ------------------------- }

procedure TTestThemeStructure.SysColorsDark;
begin
  // the theme engine redirects GetSysColor of this module (its initialization)
  UseDesign(True);
  AssertEquals('btn face', $00202020, GetSysColor(COLOR_BTNFACE));
  AssertEquals('window', $002C2C2C, GetSysColor(COLOR_WINDOW));
  AssertEquals('window text', $00FFFFFF, GetSysColor(COLOR_WINDOWTEXT));
  AssertEquals('btn text', $00FFFFFF, GetSysColor(COLOR_BTNTEXT));
  AssertEquals('gray text', $00787878, GetSysColor(COLOR_GRAYTEXT));
  AssertEquals('menu', $00202020, GetSysColor(COLOR_MENU));
  AssertEquals('work area', $00202020, GetSysColor(COLOR_APPWORKSPACE));
  AssertEquals('info back', $002B2B2B, GetSysColor(COLOR_INFOBK));
  AssertEquals('highlight', $009E5A00, GetSysColor(COLOR_HIGHLIGHT));
  AssertEquals('btn shadow', $00383838, GetSysColor(COLOR_BTNSHADOW));
  AssertEquals('btn highlight', $003A3A3A, GetSysColor(COLOR_BTNHIGHLIGHT));
  AssertEquals('3d dark shadow', $001C1C1C, GetSysColor(COLOR_3DDKSHADOW));
  AssertEquals('inactive caption text', $00A6A6A6, GetSysColor(COLOR_INACTIVECAPTIONTEXT));
  AssertEquals('hot light', $003D3D3D, GetSysColor(COLOR_HOTLIGHT));
  // the one index without a role (25): the colour of windows
  AssertEquals('no role', WindowsSysColor(25), GetSysColor(25));
end;

procedure TTestThemeStructure.SysColorsLight;
begin
  UseDesign(False);
  AssertEquals('btn face', $00F9F9F9, GetSysColor(COLOR_BTNFACE));
  AssertEquals('window', $00FFFFFF, GetSysColor(COLOR_WINDOW));
  AssertEquals('window text', $001B1B1B, GetSysColor(COLOR_WINDOWTEXT));
  AssertEquals('btn text', $001B1B1B, GetSysColor(COLOR_BTNTEXT));
  AssertEquals('gray text', $00A0A0A0, GetSysColor(COLOR_GRAYTEXT));
  // the others are windows' own in the light design
  AssertEquals('menu', WindowsSysColor(COLOR_MENU), GetSysColor(COLOR_MENU));
  AssertEquals('highlight', WindowsSysColor(COLOR_HIGHLIGHT), GetSysColor(COLOR_HIGHLIGHT));
  AssertEquals('btn shadow', WindowsSysColor(COLOR_BTNSHADOW), GetSysColor(COLOR_BTNSHADOW));
  AssertEquals('work area', WindowsSysColor(COLOR_APPWORKSPACE), GetSysColor(COLOR_APPWORKSPACE));
end;

procedure TTestThemeStructure.SysColorBrushDark;
var
  LB: TLogBrush;
begin
  UseDesign(True);
  FillChar(LB, SizeOf(LB), 0);
  AssertTrue('object', GetObject(GetSysColorBrush(COLOR_WINDOW), SizeOf(LB), @LB) > 0);
  AssertEquals('brush colour', $002C2C2C, LB.lbColor);
  UseDesign(False);
  AssertTrue('object light', GetObject(GetSysColorBrush(COLOR_BTNFACE), SizeOf(LB), @LB) > 0);
  AssertEquals('brush colour light', $00F9F9F9, LB.lbColor);
end;

procedure TTestThemeStructure.ThemeReady;
begin
  // set by the initialization of THThemeCore: from then on the engine
  // answers the system colours with the theme's
  AssertTrue('ready', THThemeReady);
end;

{ --- the frame painter ---------------------------------------------- }

const
  FRAME_SIZE = 20;
  FRAME_BACK = $00FF00FF;

type
  TFrameDC = record
    DC: HDC;
    Bmp, Old: HBITMAP;
  end;

function MakeFrameDC: TFrameDC;
var
  BI: TBitmapInfo;
  Bits: Pointer;
  Br: HBRUSH;
  R: TRect;
begin
  FillChar(BI, SizeOf(BI), 0);
  BI.bmiHeader.biSize := SizeOf(BI.bmiHeader);
  BI.bmiHeader.biWidth := FRAME_SIZE;
  BI.bmiHeader.biHeight := -FRAME_SIZE;
  BI.bmiHeader.biPlanes := 1;
  BI.bmiHeader.biBitCount := 32;
  BI.bmiHeader.biCompression := BI_RGB;
  Result.DC := CreateCompatibleDC(0);
  Result.Bmp := CreateDIBSection(Result.DC, BI, DIB_RGB_COLORS, Bits, 0, 0);
  Result.Old := SelectObject(Result.DC, Result.Bmp);
  R := Rect(0, 0, FRAME_SIZE, FRAME_SIZE);
  Br := CreateSolidBrush(FRAME_BACK);
  Windows.FillRect(Result.DC, R, Br);
  DeleteObject(Br);
end;

procedure FreeFrameDC(var M: TFrameDC);
begin
  SelectObject(M.DC, M.Old);
  DeleteObject(M.Bmp);
  DeleteDC(M.DC);
end;

{ a frame to compare with: a pen and Rectangle }
procedure OldListFrame(DC: HDC; W, H, Ring: Integer; Line, Inner: COLORREF);
var
  Pen, OldPen: HPEN;
  OldBrush: HGDIOBJ;
begin
  OldBrush := SelectObject(DC, GetStockObject(NULL_BRUSH));
  Pen := CreatePen(PS_SOLID, 1, Line);
  OldPen := SelectObject(DC, Pen);
  Windows.Rectangle(DC, 0, 0, W, H);
  SelectObject(DC, OldPen);
  DeleteObject(Pen);
  if Ring = 2 then
  begin
    Pen := CreatePen(PS_SOLID, 1, Inner);
    SelectObject(DC, Pen);
    Windows.Rectangle(DC, 1, 1, W - 1, H - 1);
    SelectObject(DC, OldPen);
    DeleteObject(Pen);
  end;
  SelectObject(DC, OldBrush);
end;

procedure TTestThemeStructure.FrameRingsTable;
begin
  AssertEquals('none', 0, FrameRings(0, 0));
  AssertEquals('border', 1, FrameRings(WS_BORDER, 0));
  AssertEquals('caption', 1, FrameRings(WS_CAPTION, 0));
  AssertEquals('client edge', 2, FrameRings(0, WS_EX_CLIENTEDGE));
  AssertEquals('both', 2, FrameRings(WS_BORDER, WS_EX_CLIENTEDGE));
  AssertEquals('scroll bars only', 0, FrameRings(WS_VSCROLL or WS_HSCROLL, 0));
end;

procedure TTestThemeStructure.FrameRingsPixels;
var
  M: TFrameDC;
  R: TRect;
begin
  R := Rect(0, 0, FRAME_SIZE, FRAME_SIZE);
  M := MakeFrameDC;
  try
    PaintFrameRings(M.DC, R, 2, $003A3A3A, $001F1F1F);
    AssertEquals('outer top left', $003A3A3A, GetPixel(M.DC, 0, 0));
    AssertEquals('outer bottom right', $003A3A3A, GetPixel(M.DC, 19, 19));
    AssertEquals('outer middle', $003A3A3A, GetPixel(M.DC, 10, 0));
    AssertEquals('inner', $001F1F1F, GetPixel(M.DC, 1, 1));
    AssertEquals('inner bottom right', $001F1F1F, GetPixel(M.DC, 18, 18));
    AssertEquals('inside', FRAME_BACK, GetPixel(M.DC, 2, 2));
  finally
    FreeFrameDC(M);
  end;
  M := MakeFrameDC;
  try
    PaintFrameRings(M.DC, R, 1, $003A3A3A, $001F1F1F);
    AssertEquals('one ring', $003A3A3A, GetPixel(M.DC, 0, 0));
    AssertEquals('no inner ring', FRAME_BACK, GetPixel(M.DC, 1, 1));
  finally
    FreeFrameDC(M);
  end;
  M := MakeFrameDC;
  try
    PaintFrameRings(M.DC, R, 0, $003A3A3A, $001F1F1F);
    AssertEquals('nothing', FRAME_BACK, GetPixel(M.DC, 0, 0));
  finally
    FreeFrameDC(M);
  end;
end;

procedure TTestThemeStructure.FrameRingsAsOldListFrame;
var
  A, B: TFrameDC;
  Ring, X, Y: Integer;
begin
  // the brush frames of the shared painter give the pixels of a pen
  for Ring := 1 to 2 do
  begin
    A := MakeFrameDC;
    B := MakeFrameDC;
    try
      PaintFrameRings(A.DC, Rect(0, 0, FRAME_SIZE, FRAME_SIZE), Ring, $00D0D0D0, $00FFFFFF);
      OldListFrame(B.DC, FRAME_SIZE, FRAME_SIZE, Ring, $00D0D0D0, $00FFFFFF);
      for Y := 0 to FRAME_SIZE - 1 do
        for X := 0 to FRAME_SIZE - 1 do
          AssertEquals(Format('ring %d at %d,%d', [Ring, X, Y]),
            GetPixel(B.DC, X, Y), GetPixel(A.DC, X, Y));
    finally
      FreeFrameDC(A);
      FreeFrameDC(B);
    end;
  end;
end;

procedure TTestThemeStructure.ScrollCorner;
var
  R: TRect;
begin
  R := ScrollCornerRect(Rect(2, 2, 100, 80), 17, 17);
  AssertEquals('left', 100, R.Left);
  AssertEquals('top', 80, R.Top);
  AssertEquals('right', 117, R.Right);
  AssertEquals('bottom', 97, R.Bottom);
  // the values the dark frame takes from the theme
  AssertEquals('dark line', $003A3A3A, DarkModeColorsOf(ThemeColorsOf(True)).FrameLine);
  AssertEquals('dark inner', $001F1F1F, DarkModeColorsOf(ThemeColorsOf(True)).FrameInner);
  AssertEquals('dark corner', $00171717, DarkModeColorsOf(ThemeColorsOf(True)).ScrollCorner);
end;

procedure TTestThemeStructure.ListInner;
var
  L: TTHListView;
begin
  // only the colour is read: no window
  L := TTHListView.Create(nil);
  try
    L.Color := clDefault;
    UseDesign(True);
    AssertEquals('dark default', $002C2C2C, ListFrameInnerColor(L));
    UseDesign(False);
    AssertEquals('light default', $00FFFFFF, ListFrameInnerColor(L));
    L.Color := $00123456;
    AssertEquals('own colour', $00123456, ListFrameInnerColor(L));
    L.Color := clWindow;
    AssertEquals('system colour', $00FFFFFF, ListFrameInnerColor(L));
    AssertFalse('no window', L.HandleAllocated);
  finally
    L.Free;
  end;
end;

type
  TListWindow = class(TTHListView);

procedure TTestThemeStructure.ListCheckBoxes;
var
  F: TForm;
  L: TTHListView;

  procedure Space(Checked: Boolean; const Msg: string);
  begin
    SendMessage(L.Handle, WM_KEYDOWN, VK_SPACE, 0);
    SendMessage(L.Handle, WM_CHAR, VK_SPACE, 0);
    SendMessage(L.Handle, WM_KEYUP, VK_SPACE, 0);
    AssertEquals(Msg, Checked, L.Items[1].Checked);
    AssertFalse(Msg + ', the other', L.Items[0].Checked);
  end;

begin
  F := TForm.CreateNew(nil);
  try
    L := TTHListView.Create(F);
    L.Parent := F;
    L.ViewStyle := vsReport;
    L.Columns.Add;
    L.Checkboxes := True;
    AssertTrue('paints the boxes', TListWindow(L).IsCustomDrawn(dtItem, cdPostPaint) and
      TListWindow(L).IsCustomDrawn(dtControl, cdPostPaint));
    L.Items.Add.Caption := 'a';
    L.Items.Add.Caption := 'b';
    L.HandleNeeded;
    L.Items[1].Selected := True;
    L.Items[1].Focused := True;
    Space(True, 'on');
    Space(False, 'off');
    // as after a switch of the design
    SendMessage(L.Handle, WM_THEMECHANGED, 0, 0);
    Space(True, 'on again');
    // a new window for the same list
    TListWindow(L).DestroyHandle;
    L.HandleNeeded;
    L.Items[1].Selected := True;
    L.Items[1].Focused := True;
    Space(False, 'new window');
    Space(True, 'new window, on');
    AssertEquals('row height', 27, L.Items[1].DisplayRect(drBounds).Height);
  finally
    F.Free;
  end;
end;

// the lightest pixel in the frame of a window as it is on its surface
function LightestFramePixel(Wnd: HWND; Rings: Integer; out Where: string): Integer;
var
  DC: HDC;
  R: Windows.TRect;
  W, H, i, k: Integer;

  procedure Look(X, Y: Integer);
  var
    P: COLORREF;
    V: Integer;
  begin
    P := GetPixel(DC, X, Y);
    if P = CLR_INVALID then
      Exit;
    V := Max(GetRValue(P), Max(GetGValue(P), GetBValue(P)));
    if V > Result then
    begin
      Result := V;
      Where := Format('%d,%d of %dx%d: %.6x', [X, Y, W, H, P]);
    end;
  end;

begin
  Result := -1;
  Where := 'no pixel';
  Windows.GetWindowRect(Wnd, R);
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  DC := GetWindowDC(Wnd);
  try
    for k := 0 to Rings - 1 do
    begin
      for i := 0 to W - 1 do
      begin
        Look(i, k);
        Look(i, H - 1 - k);
      end;
      for i := 0 to H - 1 do
      begin
        Look(k, i);
        Look(W - 1 - k, i);
      end;
    end;
  finally
    ReleaseDC(Wnd, DC);
  end;
end;

{ the lcl takes the margin of a field away with each new font }
procedure TTestThemeStructure.FieldMarginNewFont;
var
  F: TTHThemedForm;
  Field: TTHEdit;

  function LeftMargin: Integer;
  begin
    Result := LoWord(SendMessage(Field.Handle, EM_GETMARGINS, 0, 0));
  end;

begin
  F := TTHThemedForm.CreateNew(nil);
  try
    Field := TTHEdit.Create(F);
    Field.Parent := F;
    AssertEquals('new', 4, LeftMargin);
    Field.Font.Size := 14;
    AssertEquals('larger font', 4, LeftMargin);
  finally
    F.Free;
  end;
end;

{ the text ends before the button }
procedure TTestThemeStructure.NumberMarginNewFont;
var
  F: TTHThemedForm;
  D: TdlgSelect;
  i, N: Integer;
  Field: TCalcEditWithButton;

  function RightMargin: Integer;
  begin
    Result := HiWord(DWORD(SendMessage(Field.Handle, EM_GETMARGINS, 0, 0)));
  end;

begin
  F := TTHThemedForm.CreateNew(nil);
  try
    Field := TCalcEditWithButton.Create(F);
    Field.Parent := F;
    AssertTrue('new: ' + IntToStr(RightMargin), RightMargin >= 15);
    Field.Font.Size := 14;
    AssertTrue('larger font: ' + IntToStr(RightMargin), RightMargin >= 15);
  finally
    F.Free;
  end;
  // in a dialog, from its form file
  D := TdlgSelect.Create(nil);
  try
    N := 0;
    for i := 0 to D.ComponentCount - 1 do
      if D.Components[i] is TCalcEditWithButton then
      begin
        Field := TCalcEditWithButton(D.Components[i]);
        Field.HandleNeeded;
        Inc(N);
        AssertTrue(Field.Name + ': ' + IntToStr(RightMargin), RightMargin >= 15);
      end;
    AssertEquals('fields', 2, N);
  finally
    D.Free;
  end;
end;

{ no list has a light frame in the dark design: right after it is shown, with
  and without the focus, after scrolling and after windows was told of a change }
procedure TTestThemeStructure.ListFrameStaysDark;
var
  F: TTHThemedForm;
  Lists: array of TWinControl;
  Other: TTHEdit;
  Combo: TTHComboBox;
  Info: TComboBoxInfo;
  Where: string;
  Light: Integer;
  i: Integer;

  function AddView(const AName: string; Header, Checks: Boolean; Rows: Integer): TTHListView;
  var
    i: Integer;
  begin
    Result := TTHListView.Create(F);
    Result.Name := AName;
    Result.Parent := F;
    Result.SetBounds(10 + 160 * Length(Lists), 40, 150, 120);
    Result.ViewStyle := vsReport;
    Result.ShowColumnHeaders := Header;
    Result.Checkboxes := Checks;
    Result.Columns.Add.Width := 100;
    if Header then
      Result.Columns.Add.Width := 200;
    for i := 1 to Rows do
      Result.Items.Add.Caption := 'row ' + IntToStr(i);
    SetLength(Lists, Length(Lists) + 1);
    Lists[High(Lists)] := Result;
  end;

  procedure Check(const When: string);
  var
    C: TWinControl;
    Where: string;
    V: Integer;
  begin
    Application.ProcessMessages;
    for C in Lists do
    begin
      UpdateWindow(C.Handle);
      V := LightestFramePixel(C.Handle, 2, Where);
      AssertTrue(C.Name + ', ' + When + ': ' + Where, (V >= 0) and (V < $60));
    end;
  end;

begin
  UseDesign(True);
  F := TTHThemedForm.CreateNew(nil);
  try
    F.Color := clBtnFace;
    F.Position := poDesigned;
    F.SetBounds(100, 100, 900, 220);
    Other := TTHEdit.Create(F);
    Other.Parent := F;
    Combo := TTHComboBox.Create(F);
    Combo.Parent := F;
    Combo.SetBounds(200, 8, 150, 24);
    Combo.Style := csDropDownList;
    Combo.Items.Text := 'a'#10'b'#10'c';
    AddView('Plain', False, False, 3);
    AddView('PlainScrolled', False, False, 40);
    AddView('Header', True, False, 40);
    AddView('Checks', False, True, 40);
    AddView('Empty', True, False, 0);
    F.Show;
    Check('shown');
    for i := 0 to High(Lists) do
    begin
      Lists[i].SetFocus;
      Check('focus on ' + Lists[i].Name);
      SendMessage(Lists[i].Handle, WM_VSCROLL, SB_PAGEDOWN, 0);
      SendMessage(Lists[i].Handle, WM_HSCROLL, SB_PAGERIGHT, 0);
      Check('scrolled ' + Lists[i].Name);
      SendMessage(Lists[i].Handle, WM_MOUSEMOVE, 0, MakeLParam(20, 20));
      Check('mouse on ' + Lists[i].Name);
    end;
    Other.SetFocus;
    Check('focus away');
    for i := 0 to High(Lists) do
      SendMessage(Lists[i].Handle, WM_THEMECHANGED, 0, 0);
    Check('theme changed');
    for i := 0 to High(Lists) do
      Lists[i].Enabled := False;
    Check('disabled');
    for i := 0 to High(Lists) do
    begin
      Lists[i].Enabled := True;
      Lists[i].Height := 100;
    end;
    Check('new size');
    // the open list of a combo box is a window of its own
    FillChar(Info, SizeOf(Info), 0);
    Info.cbSize := SizeOf(Info);
    Combo.SetFocus;
    Combo.DroppedDown := True;
    Application.ProcessMessages;
    AssertTrue(GetComboBoxInfo(Combo.Handle, @Info) and IsWindowVisible(Info.hwndList));
    Light := LightestFramePixel(Info.hwndList, 1, Where);
    AssertTrue('open list: ' + Where, (Light >= 0) and (Light < $60));
    Combo.DroppedDown := False;
  finally
    F.Free;
  end;
end;

{ --- the listener of the forms --------------------------------- }

type
  { a form of the program as the listener sees it: what it saw when it was
    told of the switch }
  TFakeThemedForm = class(TTHThemedForm)
  public
    Shape: TShape;
    Calls: Integer;
    SeenOwn, SeenOther: TColor;
    Other: TFakeThemedForm;
  protected
    procedure ThemeChanged; override;
  end;

var
  CallOrder: string;
  FakeListenerCalls: Integer;

procedure TFakeThemedForm.ThemeChanged;
begin
  Inc(Calls);
  CallOrder := CallOrder + Name + ';';
  if Shape <> nil then
    SeenOwn := Shape.Brush.Color;
  if (Other <> nil) and (Other.Shape <> nil) then
    SeenOther := Other.Shape.Brush.Color;
end;

function MakeFakeForm(const AName: string; WithShape: Boolean): TFakeThemedForm;
begin
  Result := TFakeThemedForm.CreateNew(nil);
  Result.Name := AName;
  if WithShape then
  begin
    Result.Shape := TShape.Create(Result);
    // the line colour of the light design: a role (THTheme.Line)
    Result.Shape.Brush.Color := $00E5E5E5;
    Result.Shape.Parent := Result;
  end;
end;

procedure FakeListener(Dark, WasDark: Boolean);
begin
  Inc(FakeListenerCalls);
end;

procedure TTestThemeStructure.ListenerBookkeeping;
var
  N: Integer;
begin
  N := ThemeListenerCount;
  // the program's own: at least the one of the forms (THThemeApply);
  // THThemedForm adds none of its own, it hooks into that one
  AssertTrue('forms listener', N >= 1);
  AssertTrue('hook of THThemedForm', Assigned(FormThemeHook));
  AddThemeListener(FakeListener);
  AssertEquals('added', N + 1, ThemeListenerCount);
  AddThemeListener(FakeListener);
  AssertEquals('added twice', N + 2, ThemeListenerCount);
  RemoveThemeListener(FakeListener);
  AssertEquals('all removed', N, ThemeListenerCount);
  RemoveThemeListener(FakeListener);
  AssertEquals('not there', N, ThemeListenerCount);
  AssertEquals('never called', 0, FakeListenerCalls);
end;

procedure TTestThemeStructure.FormsPassOrder;
var
  A, B: TFakeThemedForm;
begin
  A := MakeFakeForm('FakeA', True);
  B := MakeFakeForm('FakeB', True);
  try
    A.Other := B;
    B.Other := A;
    UseDesign(False);
    // the store, as at the first show
    ApplyTheme(A);
    ApplyTheme(B);
    UseDesign(True);
    CallOrder := '';
    ThemeForms([A, B], True, False);
    AssertEquals('told once', 1, A.Calls);
    AssertEquals('told once B', 1, B.Calls);
    AssertEquals('in the order of the forms', 'FakeA;FakeB;', CallOrder);
    // pass 1 ran for all forms before pass 2
    AssertEquals('own colour', ColorToRGB(THTheme.Line), ColorToRGB(A.SeenOwn));
    AssertEquals('colour of the next form', ColorToRGB(THTheme.Line), ColorToRGB(A.SeenOther));
    AssertEquals('dark line', $00383838, ColorToRGB(B.SeenOwn));
    UseDesign(False);
    ThemeForms([A, B], False, True);
    AssertEquals('told again', 2, A.Calls);
    AssertEquals('light again', $00E5E5E5, ColorToRGB(A.SeenOther));
    AssertFalse('no window', A.HandleAllocated or B.HandleAllocated);
  finally
    A.Free;
    B.Free;
  end;
end;

procedure TTestThemeStructure.FormsWithoutStore;
var
  A: TFakeThemedForm;
begin
  // the main form at the first switch (LoadSettings): no store yet, but it
  // is told (it sets its own parts)
  A := MakeFakeForm('FakeNoStore', True);
  try
    UseDesign(True);
    ThemeForms([A], True, False);
    AssertEquals('told', 1, A.Calls);
    // without a store the colours are not touched
    AssertEquals('designed colour', $00E5E5E5, ColorToRGB(A.SeenOwn));
    AssertFalse('no window', A.HandleAllocated);
  finally
    A.Free;
  end;
end;

procedure TTestThemeStructure.PlainFormWithStore;
var
  F: TForm;
  S: TShape;
begin
  // a plain form themed by ApplyTheme (the dialogs of uVclDialogs)
  F := TForm.CreateNew(nil);
  try
    S := TShape.Create(F);
    S.Brush.Color := $00E5E5E5;
    S.Parent := F;
    UseDesign(False);
    ApplyTheme(F);
    UseDesign(True);
    AssertFalse('not a form of the hook', FormThemeHook(F));
    ThemeForms([F], True, False);
    AssertEquals('recoloured', $00383838, ColorToRGB(S.Brush.Color));
    UseDesign(False);
    ThemeForms([F], False, True);
    AssertEquals('back', $00E5E5E5, ColorToRGB(S.Brush.Color));
  finally
    F.Free;
  end;
end;

var
  FormToFree: TCustomForm;
  SavedHook: TTHFormThemeHook;

function FreeingHook(AForm: TCustomForm): Boolean;
begin
  // a form told of the switch frees another
  if (FormToFree <> nil) and (AForm <> FormToFree) then
    FreeAndNil(FormToFree);
  Result := SavedHook(AForm);
end;

procedure TTestThemeStructure.FormFreedMeanwhile;
var
  A, B: TFakeThemedForm;
begin
  A := MakeFakeForm('FakeFirst', False);
  B := MakeFakeForm('FakeFreed', False);
  FormToFree := B;
  SavedHook := FormThemeHook;
  FormThemeHook := FreeingHook;
  try
    UseDesign(True);
    CallOrder := '';
    ThemeForms([A, B], True, False);
    AssertEquals('only the first', 'FakeFirst;', CallOrder);
    AssertNull('freed', FormToFree);
  finally
    FormThemeHook := SavedHook;
    FormToFree.Free;
    A.Free;
  end;
end;

procedure TTestThemeStructure.FollowWithoutWindow;
var
  F: TForm;
begin
  // a script form without a window: nothing to do, no window made
  F := TForm.CreateNew(nil);
  try
    FollowThemeSwitch(F, False, False);
    FollowThemeSwitch(F, True, False);
    FollowThemeSwitch(F, False, True);
    RethemeWindow(F, False, True);
    AssertFalse('no window', F.HandleAllocated);
  finally
    F.Free;
  end;
end;

initialization
  RegisterTest(TTestTheme);
  RegisterTest(TTestThemeStructure);
end.
