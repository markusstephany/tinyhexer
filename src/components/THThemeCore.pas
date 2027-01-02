{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: the colours of the light and the dark design and the switch
  between them. Knows no controls and no forms:
  those that follow the design register a listener. }

unit THThemeCore;

{$MODE DELPHI}

interface

uses
  Graphics, THDarkMode;

type
  { how the theme is chosen: like windows, or always light or dark }
  TTHThemeMode = (tmSystem, tmLight, tmDark);

  TTHTheme = record
    Window, Footer, FooterLine: TColor;
    Text, TextDisabled: TColor;
    BtnFill, BtnHot, BtnDown, BtnBorder, BtnFillDisabled: TColor;
    AccFill, AccHot, AccDown, AccText, AccFillDisabled: TColor;
    SubFill, SubHot, SubDown: TColor;
    Focus: TColor;
    { secondary text (hints), thin lines, white surfaces (display, fields),
      the grey behind print previews, line icons }
    TextSecondary, Line, Surface, PreviewBack, Icon: TColor;
    { the info bar: back, border and symbol per kind }
    InfoBack, InfoLine: TColor;
    WarnBack, WarnLine, WarnSymbol: TColor;
    ErrorBack, ErrorLine, ErrorSymbol: TColor;
    { the hover in menus, the mark on the round symbols of messages, the
      lines of the 3d gutter of the hex view }
    MenuHot, SymbolMark, GutterShadow, GutterHighlight: TColor;
    { the statistics chart: ground, text, bars (a quarter of the accent colour) and its lines }
    ChartBack, ChartText, ChartBars, ChartError: TColor;
    ChartLines: array[0..6] of TColor;
    { the file map: the kinds of bytes, and the scale of the entropy from low
      to high }
    MapZero, MapFull, MapText, MapControl, MapOther: TColor;
    MapScale: array[0..4] of TColor;
    { the html of the structure viewer: the colour names its scripts and the
      viewer write (blue links and headings, navy numbers, teal strings, red
      errors) }
    HtmlBlue, HtmlNavy, HtmlTeal, HtmlRed: TColor;
    { the frame windows draws around lists and memos: its inner ring and the
      corner between two scroll bars; painted only in the dark design }
    FrameInner, ScrollCorner: TColor;
    { the close buttons under the mouse (tab bar, frame of the child windows)
      and their glyph; the hover behind the pin of a tab and the pin itself }
    CloseHot, CloseHotText, TabBtnHot, TabPin: TColor;
    { text that reports an error (an invalid value) }
    ErrorText: TColor;
  end;

  { called after a switch; WasDark: the dark design was shown before, so the
    parts windows draws must be set back to light too }
  TTHThemeListener = procedure(Dark, WasDark: Boolean);

var
  THTheme: TTHTheme;
  THThemeMode: TTHThemeMode = tmSystem;
  { true while the dark theme is shown }
  THThemeDark: Boolean = False;
  { true once THTheme holds the colours of a design (from the initialization
    of this unit on); before, the theme engine leaves the system colours to
    windows }
  THThemeReady: Boolean = False;

{ the colours of the light or the dark design, without showing them }
function ThemeColorsOf(Dark: Boolean): TTHTheme;

{ the colours of a design for what windows draws itself in the dark mode }
function DarkModeColorsOf(const T: TTHTheme): TDarkModeColors;

{ the role colour of a designed colour: the forms are designed with the light
  theme's values, each of which stands for a role }
function ThemeColor(C: TColor; IsFont: Boolean): TColor;

{ chooses the theme and tells all listeners at once }
procedure SetThemeMode(Mode: TTHThemeMode);

{ for the system mode: windows was switched between light and dark (from
  WM_SETTINGCHANGE "ImmersiveColorSet"); true if the theme changed }
function SystemThemeChanged: Boolean;

{ sets the colours from the mode; Force: tell the listeners even when light
  or dark stays the same. in this order: THThemeDark and THTheme, the theme
  engine (ThemeEngineRefresh), the dark mode of windows (SetAppDark), then
  the listeners in the order they were added: the one of the forms
  (THThemeApply, at the start of the program), then those added later (the
  dock manager of THDocking) }
procedure UpdateTheme(Force: Boolean);

procedure AddThemeListener(L: TTHThemeListener);
{ removes every registration of L }
procedure RemoveThemeListener(L: TTHThemeListener);
{ the number of registered listeners (a listener added twice counts twice) }
function ThemeListenerCount: Integer;

implementation

uses
  THThemeEngine;

var
  Listeners: array of TTHThemeListener;

var
  { the dark theme was shown once: the windows parts must go back to light }
  WasDark: Boolean;

procedure InitLightTheme(var T: TTHTheme);
begin
  with T do
  begin
    Window := RGBToColor($F9, $F9, $F9);
    Footer := RGBToColor($F3, $F3, $F3);
    FooterLine := RGBToColor($E5, $E5, $E5);
    Text := RGBToColor($1B, $1B, $1B);
    TextDisabled := RGBToColor($A0, $A0, $A0);
    BtnFill := RGBToColor($FD, $FD, $FD);
    BtnHot := RGBToColor($F6, $F6, $F6);
    BtnDown := RGBToColor($EE, $EE, $EE);
    BtnBorder := RGBToColor($D0, $D0, $D0);
    BtnFillDisabled := RGBToColor($F5, $F5, $F5);
    AccFill := RGBToColor($00, $5F, $B8);
    AccHot := RGBToColor($19, $6E, $BF);
    AccDown := RGBToColor($31, $7D, $C6);
    AccText := clWhite;
    AccFillDisabled := RGBToColor($C5, $C5, $C5);
    SubFill := RGBToColor($F0, $F0, $F0);
    SubHot := RGBToColor($E8, $E8, $E8);
    SubDown := RGBToColor($E0, $E0, $E0);
    Focus := RGBToColor($1B, $1B, $1B);
    TextSecondary := RGBToColor($70, $70, $70);
    Line := RGBToColor($E5, $E5, $E5);
    Surface := clWhite;
    PreviewBack := RGBToColor($E8, $E8, $E8);
    Icon := RGBToColor($5C, $5C, $5C);
    InfoBack := RGBToColor($F0, $F0, $F0);
    InfoLine := RGBToColor($E0, $E0, $E0);
    WarnBack := RGBToColor($FF, $F4, $CE);
    WarnLine := RGBToColor($F0, $E0, $A8);
    WarnSymbol := RGBToColor($9D, $5D, $00);
    ErrorBack := RGBToColor($FD, $E7, $E9);
    ErrorLine := RGBToColor($F2, $C8, $CC);
    ErrorSymbol := RGBToColor($C4, $2B, $1C);
    MenuHot := SubHot;
    SymbolMark := clWhite;
    GutterShadow := clBtnShadow;
    GutterHighlight := clBtnHighlight;
    ChartBack := clWhite;
    ChartText := clBlack;
    ChartBars := RGBToColor($BC, $D6, $EE);
    // apart from each other also for the colour-blind, and from the bars
    ChartLines[0] := RGBToColor($F4, $72, $30);
    ChartLines[1] := RGBToColor($00, $B8, $94);
    ChartLines[2] := RGBToColor($F2, $A6, $00);
    ChartLines[3] := RGBToColor($EE, $7F, $AC);
    ChartLines[4] := RGBToColor($00, $8A, $17);
    ChartLines[5] := RGBToColor($6A, $4C, $E2);
    ChartLines[6] := RGBToColor($60, $60, $60);
    ChartError := clRed;
    MapZero := RGBToColor($00, $00, $00);
    MapFull := RGBToColor($FF, $FF, $FF);
    MapText := RGBToColor($2F, $6F, $D0);
    MapControl := RGBToColor($1F, $9D, $57);
    MapOther := RGBToColor($D0, $34, $2C);
    MapScale[0] := RGBToColor($0B, $13, $54);
    MapScale[1] := RGBToColor($4B, $1D, $8F);
    MapScale[2] := RGBToColor($A3, $30, $7E);
    MapScale[3] := RGBToColor($EB, $6A, $47);
    MapScale[4] := RGBToColor($FC, $E3, $4A);
    HtmlBlue := clBlue;
    HtmlNavy := clNavy;
    HtmlTeal := clTeal;
    HtmlRed := clRed;
    // not painted in the light design
    FrameInner := Window;
    ScrollCorner := PreviewBack;
    CloseHot := RGBToColor($C4, $2B, $1C);
    CloseHotText := clWhite;
    TabBtnHot := RGBToColor($DA, $DA, $DA);
    TabPin := RGBToColor($40, $40, $40);
    ErrorText := RGBToColor($C4, $2B, $1C);
  end;
end;

{ the colours of windows 11 in the dark mode }
procedure InitDarkTheme(var T: TTHTheme);
begin
  with T do
  begin
    Window := RGBToColor($20, $20, $20);
    Footer := RGBToColor($1C, $1C, $1C);
    FooterLine := RGBToColor($2E, $2E, $2E);
    Text := RGBToColor($FF, $FF, $FF);
    TextDisabled := RGBToColor($78, $78, $78);
    BtnFill := RGBToColor($2D, $2D, $2D);
    BtnHot := RGBToColor($32, $32, $32);
    BtnDown := RGBToColor($27, $27, $27);
    BtnBorder := RGBToColor($3A, $3A, $3A);
    BtnFillDisabled := RGBToColor($2A, $2A, $2A);
    AccFill := RGBToColor($4C, $C2, $FF);
    AccHot := RGBToColor($47, $B1, $E8);
    AccDown := RGBToColor($42, $A1, $D2);
    AccText := clBlack;
    AccFillDisabled := RGBToColor($43, $43, $43);
    SubFill := RGBToColor($2B, $2B, $2B);
    SubHot := RGBToColor($33, $33, $33);
    SubDown := RGBToColor($3B, $3B, $3B);
    Focus := RGBToColor($FF, $FF, $FF);
    TextSecondary := RGBToColor($A6, $A6, $A6);
    Line := RGBToColor($38, $38, $38);
    Surface := RGBToColor($2C, $2C, $2C);
    PreviewBack := RGBToColor($17, $17, $17);
    Icon := RGBToColor($D0, $D0, $D0);
    InfoBack := RGBToColor($2B, $2B, $2B);
    InfoLine := RGBToColor($3A, $3A, $3A);
    WarnBack := RGBToColor($43, $35, $19);
    WarnLine := RGBToColor($5C, $4A, $22);
    WarnSymbol := RGBToColor($FC, $E1, $00);
    ErrorBack := RGBToColor($44, $27, $26);
    ErrorLine := RGBToColor($5E, $35, $33);
    ErrorSymbol := RGBToColor($FF, $99, $A4);
    // the hover of SubHot is too close to the menu ground
    MenuHot := RGBToColor($3D, $3D, $3D);
    // the symbols are light here: a dark mark on them
    SymbolMark := clBlack;
    // one thin line instead of the 3d edges
    GutterShadow := Line;
    GutterHighlight := Line;
    ChartBack := Window;
    ChartText := Text;
    ChartBars := RGBToColor($2B, $4A, $60);
    ChartLines[0] := RGBToColor($E7, $66, $24);
    ChartLines[1] := RGBToColor($00, $A8, $88);
    ChartLines[2] := RGBToColor($D2, $8E, $05);
    ChartLines[3] := RGBToColor($E2, $4D, $8B);
    ChartLines[4] := RGBToColor($0A, $AC, $23);
    ChartLines[5] := RGBToColor($98, $87, $EF);
    ChartLines[6] := RGBToColor($D0, $D0, $D0);
    ChartError := RGBToColor($FF, $99, $A4);
    MapZero := RGBToColor($00, $00, $00);
    MapFull := RGBToColor($F2, $F2, $F2);
    MapText := RGBToColor($4A, $8F, $E7);
    MapControl := RGBToColor($3F, $B8, $73);
    MapOther := RGBToColor($D9, $48, $3F);
    MapScale[0] := RGBToColor($0B, $13, $54);
    MapScale[1] := RGBToColor($4B, $1D, $8F);
    MapScale[2] := RGBToColor($A3, $30, $7E);
    MapScale[3] := RGBToColor($EB, $6A, $47);
    MapScale[4] := RGBToColor($FC, $E3, $4A);
    HtmlBlue := RGBToColor($6C, $B6, $FF);
    HtmlNavy := RGBToColor($9C, $C8, $FF);
    HtmlTeal := RGBToColor($4E, $C9, $B0);
    HtmlRed := RGBToColor($FF, $99, $A4);
    FrameInner := RGBToColor($1F, $1F, $1F);
    ScrollCorner := RGBToColor($17, $17, $17);
    // the red of windows 11 in both designs
    CloseHot := RGBToColor($C4, $2B, $1C);
    CloseHotText := clWhite;
    // apart from the hovered tab (SubHot) and the active one (Surface)
    TabBtnHot := RGBToColor($45, $45, $45);
    TabPin := Icon;
    ErrorText := RGBToColor($FF, $99, $A4);
  end;
end;

function ThemeColorsOf(Dark: Boolean): TTHTheme;
begin
  if Dark then
    InitDarkTheme(Result)
  else
    InitLightTheme(Result);
end;

function DarkModeColorsOf(const T: TTHTheme): TDarkModeColors;
begin
  Result.Caption := ColorToRGB(T.Window);
  Result.FrameLine := ColorToRGB(T.BtnBorder);
  Result.FrameInner := ColorToRGB(T.FrameInner);
  Result.ScrollCorner := ColorToRGB(T.ScrollCorner);
end;

{ the design values in the .lfm files; ThemeColor maps each to its role }
const
  DESIGN_TEXT2 = $00707070;
  DESIGN_LINE = $00E5E5E5;
  DESIGN_PREVIEW = $00E8E8E8;

function ThemeColor(C: TColor; IsFont: Boolean): TColor;
begin
  case C of
    DESIGN_TEXT2: Result := THTheme.TextSecondary;
    DESIGN_LINE: Result := THTheme.Line;
    DESIGN_PREVIEW: Result := THTheme.PreviewBack;
    clWhite:
      // a white background is a field; white text stays white
      if IsFont then
        Result := C
      else
        Result := THTheme.Surface;
  else
    // the system colours (clBtnFace, clWindow, clWindowText ...) are those
    // of the theme already: the theme engine answers for them
    Result := C;
  end;
end;

procedure UpdateTheme(Force: Boolean);
var
  Dark: Boolean;
  i: Integer;
begin
  Dark := (THThemeMode = tmDark) or ((THThemeMode = tmSystem) and SystemUsesDarkTheme);
  if not Force and (Dark = THThemeDark) then
    Exit;
  THThemeDark := Dark;
  THTheme := ThemeColorsOf(Dark);
  // what windows draws itself follows the theme (the light parts are windows')
  if Dark then
    DarkModeColors := DarkModeColorsOf(THTheme);
  ThemeEngineRefresh;
  if Dark or WasDark then
    SetAppDark(Dark);
  for i := 0 to High(Listeners) do
    Listeners[i](Dark, WasDark);
  WasDark := WasDark or Dark;
end;

procedure SetThemeMode(Mode: TTHThemeMode);
begin
  THThemeMode := Mode;
  UpdateTheme(True);
end;

function SystemThemeChanged: Boolean;
var
  Old: Boolean;
begin
  Result := False;
  if THThemeMode <> tmSystem then
    Exit;
  Old := THThemeDark;
  UpdateTheme(False);
  Result := Old <> THThemeDark;
end;

procedure AddThemeListener(L: TTHThemeListener);
begin
  SetLength(Listeners, Length(Listeners) + 1);
  Listeners[High(Listeners)] := L;
end;

procedure RemoveThemeListener(L: TTHThemeListener);
var
  i, j: Integer;
begin
  for i := High(Listeners) downto 0 do
    if @Listeners[i] = @L then
    begin
      for j := i to High(Listeners) - 1 do
        Listeners[j] := Listeners[j + 1];
      SetLength(Listeners, Length(Listeners) - 1);
    end;
end;

function ThemeListenerCount: Integer;
begin
  Result := Length(Listeners);
end;

initialization
  InitLightTheme(THTheme);
  THThemeReady := True;

end.
