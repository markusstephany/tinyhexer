(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the colours of the hex view: one table per design, the colour
  sets as property strings made from it, the previews in both designs, the
  defaults and Assign of TTHColors. no windows: the editor is made without a
  parent and never gets a handle; THThemeDark is set for a moment and put
  back, the theme engine is not switched }
unit tcEditorColors;

{$mode delphi}

interface

uses
  SysUtils, Classes, Graphics, fpcunit, testregistry, THThemeCore, THHexEditor,
  THHexEditorEx;

type
  TTestEditorColors = class(TTestCase)
  private
    FSavedDark: Boolean;
    FEditor: TTHHexEditor;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure LightStringUnchanged;
    procedure DarkStringUnchanged;
    procedure StringLinesAreColours;
    procedure UseThemeColorsDark;
    procedure TableValues;
    procedure NoSystemColours;
    procedure EveryRoleIsAColourProp;
    procedure LinesInRoleOrder;
    procedure UseThemeColorsBothWays;
    procedure TableMatchesStringSet;
    procedure ColorsDefaultsAreLight;
    procedure ColorsAssignAll;
  end;

implementation

{ --- the colours as they were before the table (THHexEditorEx, the Add
  calls of LightEditorColors and DarkEditorColors), in their order --------- }

type
  TRGB = record
    Prop: Integer;
    R, G, B: Byte;
  end;

const
  OLD_LIGHT: array[0..17] of TRGB = (
    (Prop: THPROP_Font_Color; R: $00; G: $00; B: $00),
    (Prop: THPROP_Colors_Background; R: $FF; G: $FF; B: $FF),
    (Prop: THPROP_Colors_ActiveFieldBackground; R: $FF; G: $FF; B: $FF),
    (Prop: THPROP_Colors_ChangedText; R: $80; G: $00; B: $00),
    (Prop: THPROP_Colors_ChangedBackground; R: $FF; G: $FF; B: $A8),
    (Prop: THPROP_Colors_CursorFrame; R: $00; G: $00; B: $80),
    (Prop: THPROP_Colors_NonFocusCursorFrame; R: $00; G: $FF; B: $FF),
    (Prop: THPROP_Colors_Offset; R: $00; G: $00; B: $00),
    (Prop: THPROP_Colors_OffsetBackGround; R: $F0; G: $F0; B: $F0),
    (Prop: THPROP_Colors_CurrentOffset; R: $FF; G: $FF; B: $FF),
    (Prop: THPROP_Colors_CurrentOffsetBackground; R: $A0; G: $A0; B: $A0),
    (Prop: THPROP_Colors_EvenColumn; R: $00; G: $00; B: $80),
    (Prop: THPROP_Colors_OddColumn; R: $00; G: $00; B: $FF),
    (Prop: THPROP_Colors_Grid; R: $F0; G: $F0; B: $F0),
    (Prop: THPROP_Colors_ValueEditFore; R: $00; G: $00; B: $00),
    (Prop: THPROP_Colors_ValueEditBack; R: $FF; G: $FF; B: $00),
    (Prop: THPROP_Colors_CompareFore; R: $00; G: $00; B: $00),
    (Prop: THPROP_Colors_CompareBack; R: $C0; G: $DC; B: $C0));

  OLD_DARK: array[0..17] of TRGB = (
    (Prop: THPROP_Font_Color; R: $E0; G: $E0; B: $E0),
    (Prop: THPROP_Colors_Background; R: $1F; G: $1F; B: $1F),
    (Prop: THPROP_Colors_ActiveFieldBackground; R: $1F; G: $1F; B: $1F),
    (Prop: THPROP_Colors_ChangedText; R: $FF; G: $99; B: $A4),
    (Prop: THPROP_Colors_ChangedBackground; R: $44; G: $27; B: $26),
    (Prop: THPROP_Colors_CursorFrame; R: $4C; G: $C2; B: $FF),
    (Prop: THPROP_Colors_NonFocusCursorFrame; R: $2A; G: $7A; B: $8A),
    (Prop: THPROP_Colors_Offset; R: $A6; G: $A6; B: $A6),
    (Prop: THPROP_Colors_OffsetBackGround; R: $26; G: $26; B: $26),
    (Prop: THPROP_Colors_CurrentOffset; R: $FF; G: $FF; B: $FF),
    (Prop: THPROP_Colors_CurrentOffsetBackground; R: $00; G: $5A; B: $9E),
    (Prop: THPROP_Colors_EvenColumn; R: $D4; G: $D4; B: $D4),
    (Prop: THPROP_Colors_OddColumn; R: $6C; G: $B6; B: $FF),
    (Prop: THPROP_Colors_Grid; R: $38; G: $38; B: $38),
    (Prop: THPROP_Colors_ValueEditFore; R: $FF; G: $FF; B: $FF),
    (Prop: THPROP_Colors_ValueEditBack; R: $6B; G: $5B; B: $00),
    (Prop: THPROP_Colors_CompareFore; R: $FF; G: $FF; B: $FF),
    (Prop: THPROP_Colors_CompareBack; R: $2E; G: $5E; B: $3A));

// the colour as TColor, without RGBToColor (that is what is tested)
function Col(const C: TRGB): TColor;
begin
  Result := TColor(C.R or (C.G shl 8) or (C.B shl 16));
end;

function Golden(const A: array of TRGB): string;
var
  i: Integer;
begin
  Result := '';
  for i := Low(A) to High(A) do
    Result := Result + '#' + IntToStr(A[i].Prop) + '=' + IntToStr(Integer(Col(A[i]))) +
      LineEnding;
end;

// the colour of the property with the index Prop in the font and the colours
function PropColor(F: TFont; C: TTHColors; Prop: Integer): TColor;
begin
  case Prop of
    THPROP_Font_Color: Result := F.Color;
    THPROP_Colors_Background: Result := C.Background;
    THPROP_Colors_ActiveFieldBackground: Result := C.ActiveFieldBackground;
    THPROP_Colors_ChangedText: Result := C.ChangedText;
    THPROP_Colors_ChangedBackground: Result := C.ChangedBackground;
    THPROP_Colors_CursorFrame: Result := C.CursorFrame;
    THPROP_Colors_NonFocusCursorFrame: Result := C.NonFocusCursorFrame;
    THPROP_Colors_Offset: Result := C.Offset;
    THPROP_Colors_OffsetBackGround: Result := C.OffsetBackground;
    THPROP_Colors_CurrentOffset: Result := C.CurrentOffset;
    THPROP_Colors_CurrentOffsetBackground: Result := C.CurrentOffsetBackground;
    THPROP_Colors_EvenColumn: Result := C.EvenColumn;
    THPROP_Colors_OddColumn: Result := C.OddColumn;
    THPROP_Colors_Grid: Result := C.Grid;
    THPROP_Colors_ValueEditFore: Result := C.ValueEditFore;
    THPROP_Colors_ValueEditBack: Result := C.ValueEditBack;
    THPROP_Colors_CompareFore: Result := C.CompareFore;
    THPROP_Colors_CompareBack: Result := C.CompareBack;
  else
    Result := clNone;
  end;
end;

function EditorColor(E: TTHHexEditor; Prop: Integer): TColor; overload;
begin
  Result := PropColor(E.Font, E.Colors, Prop);
end;

function EditorColor(E: TTHHexEditorEx; Prop: Integer): TColor; overload;
begin
  Result := PropColor(E.Font, E.Colors, Prop);
end;

{ --- TTestEditorColors ---------------------------------------------------- }

procedure TTestEditorColors.SetUp;
begin
  FSavedDark := THThemeDark;
  // no parent: the editor never gets a window
  FEditor := TTHHexEditor.Create(nil);
end;

procedure TTestEditorColors.TearDown;
begin
  AssertFalse('no window', FEditor.HandleAllocated);
  FreeAndNil(FEditor);
  THThemeDark := FSavedDark;
end;

procedure TTestEditorColors.LightStringUnchanged;
begin
  // the settings EditorColorsLight and the colours per file are diffs
  // against this string: same lines, same order, same values
  AssertEquals(Golden(OLD_LIGHT), LightEditorColors);
end;

procedure TTestEditorColors.DarkStringUnchanged;
begin
  AssertEquals(Golden(OLD_DARK), DarkEditorColors);
end;

procedure TTestEditorColors.StringLinesAreColours;
var
  sl: TStringList;
  i: Integer;
begin
  sl := TStringList.Create;
  try
    sl.Text := LightEditorColors;
    AssertEquals('light lines', 18, sl.Count);
    AssertEquals('light colour part', LightEditorColors, EditorColorPart(LightEditorColors));
    sl.Text := DarkEditorColors;
    AssertEquals('dark lines', 18, sl.Count);
    AssertEquals('dark colour part', DarkEditorColors, EditorColorPart(DarkEditorColors));
    for i := Low(OLD_LIGHT) to High(OLD_LIGHT) do
      AssertTrue(TH_PUBLIC_PROPS[OLD_LIGHT[i].Prop] + ' is a colour',
        (Pos('Colors.', TH_PUBLIC_PROPS[OLD_LIGHT[i].Prop]) = 1) or
        SameText(TH_PUBLIC_PROPS[OLD_LIGHT[i].Prop], 'Font.Color'));
  finally
    sl.Free;
  end;
end;

procedure TTestEditorColors.UseThemeColorsDark;
var
  i: Integer;
begin
  THThemeDark := True;
  FEditor.UseThemeColors;
  // the four value edit and compare colours have no entry there
  for i := Low(OLD_DARK) to 13 do
    AssertEquals(TH_PUBLIC_PROPS[OLD_DARK[i].Prop], Integer(Col(OLD_DARK[i])),
      Integer(EditorColor(FEditor, OLD_DARK[i].Prop)));
end;

procedure TTestEditorColors.TableValues;
var
  r: TTHEditorColorRole;
begin
  // the role order is the order of the old Add calls
  for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
  begin
    AssertEquals('light ' + IntToStr(Ord(r)), Integer(Col(OLD_LIGHT[Ord(r)])),
      Integer(EDITOR_COLORS_LIGHT[r]));
    AssertEquals('dark ' + IntToStr(Ord(r)), Integer(Col(OLD_DARK[Ord(r)])),
      Integer(EDITOR_COLORS_DARK[r]));
    AssertEquals('prop ' + IntToStr(Ord(r)), OLD_LIGHT[Ord(r)].Prop, EDITOR_COLOR_PROPS[r]);
    AssertEquals('table light', Integer(EDITOR_COLORS_LIGHT[r]), Integer(EditorColorTable(False)[r]));
    AssertEquals('table dark', Integer(EDITOR_COLORS_DARK[r]), Integer(EditorColorTable(True)[r]));
  end;
end;

procedure TTestEditorColors.NoSystemColours;
var
  r: TTHEditorColorRole;
begin
  for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
  begin
    AssertTrue('light ' + IntToStr(Ord(r)), (Integer(EDITOR_COLORS_LIGHT[r]) >= 0) and
      (Integer(EDITOR_COLORS_LIGHT[r]) < $01000000));
    AssertTrue('dark ' + IntToStr(Ord(r)), (Integer(EDITOR_COLORS_DARK[r]) >= 0) and
      (Integer(EDITOR_COLORS_DARK[r]) < $01000000));
  end;
end;

procedure TTestEditorColors.EveryRoleIsAColourProp;
var
  r, q: TTHEditorColorRole;
  n: string;
begin
  for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
  begin
    n := TH_PUBLIC_PROPS[EDITOR_COLOR_PROPS[r]];
    AssertTrue(n + ' is a colour', EditorColorPart('#' + IntToStr(EDITOR_COLOR_PROPS[r]) +
      '=0') <> '');
    AssertTrue(n, (Pos('Colors.', n) = 1) or SameText(n, 'Font.Color'));
    // all other roles (Pred of the first role would wrap around)
    for q := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
      if q <> r then
        AssertFalse(n + ' twice', EDITOR_COLOR_PROPS[r] = EDITOR_COLOR_PROPS[q]);
  end;
end;

procedure TTestEditorColors.LinesInRoleOrder;
var
  T: TTHEditorColorTable;
  r: TTHEditorColorRole;
  s: string;
begin
  s := '';
  for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
  begin
    T[r] := TColor(Ord(r) + 1);
    s := s + '#' + IntToStr(OLD_LIGHT[Ord(r)].Prop) + '=' + IntToStr(Ord(r) + 1) + LineEnding;
  end;
  AssertEquals(s, EditorColorLines(T));
end;

procedure TTestEditorColors.UseThemeColorsBothWays;
var
  i: Integer;
begin
  // dark, then light: the light preview must not keep the dark colours
  THThemeDark := True;
  FEditor.UseThemeColors;
  for i := Low(OLD_DARK) to High(OLD_DARK) do
    AssertEquals('dark ' + TH_PUBLIC_PROPS[OLD_DARK[i].Prop], Integer(Col(OLD_DARK[i])),
      Integer(EditorColor(FEditor, OLD_DARK[i].Prop)));
  THThemeDark := False;
  FEditor.UseThemeColors;
  for i := Low(OLD_LIGHT) to High(OLD_LIGHT) do
    AssertEquals('light ' + TH_PUBLIC_PROPS[OLD_LIGHT[i].Prop], Integer(Col(OLD_LIGHT[i])),
      Integer(EditorColor(FEditor, OLD_LIGHT[i].Prop)));
end;

procedure TTestEditorColors.TableMatchesStringSet;
var
  E: TTHHexEditorEx;
  r: TTHEditorColorRole;
begin
  E := TTHHexEditorEx.Create(nil);
  try
    E.PropertiesAsString := DarkEditorColors;
    for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
      AssertEquals('dark ' + IntToStr(Ord(r)), Integer(EDITOR_COLORS_DARK[r]),
        Integer(EditorColor(E, EDITOR_COLOR_PROPS[r])));
    E.PropertiesAsString := LightEditorColors;
    for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
      AssertEquals('light ' + IntToStr(Ord(r)), Integer(EDITOR_COLORS_LIGHT[r]),
        Integer(EditorColor(E, EDITOR_COLOR_PROPS[r])));
    AssertFalse('no window', E.HandleAllocated);
  finally
    E.Free;
  end;
end;

procedure TTestEditorColors.ColorsDefaultsAreLight;
var
  r: TTHEditorColorRole;
begin
  // a new editor without lfm has the light table (the font is not part of
  // TTHColors)
  for r := Succ(ecFont) to High(TTHEditorColorRole) do
    AssertEquals(TH_PUBLIC_PROPS[EDITOR_COLOR_PROPS[r]], Integer(EDITOR_COLORS_LIGHT[r]),
      Integer(EditorColor(FEditor, EDITOR_COLOR_PROPS[r])));
end;

procedure TTestEditorColors.ColorsAssignAll;
var
  T: TTHEditorColorTable;
  r: TTHEditorColorRole;
  C: TTHColors;
  E: TTHHexEditor;
begin
  // distinct values, so that a colour left out or mixed up shows
  for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
    T[r] := TColor($010101 * (Ord(r) + 1));
  FEditor.SetColorTable(T);
  AssertEquals('font', Integer(T[ecFont]), Integer(FEditor.Font.Color));
  // as TTHCanvasPrinter.ReadPrintColors makes its own colours
  C := TTHColors.Create(nil);
  E := TTHHexEditor.Create(nil);
  try
    C.Assign(FEditor.Colors);
    E.Colors.Assign(C);
    for r := Succ(ecFont) to High(TTHEditorColorRole) do
      AssertEquals(TH_PUBLIC_PROPS[EDITOR_COLOR_PROPS[r]], Integer(T[r]),
        Integer(EditorColor(E, EDITOR_COLOR_PROPS[r])));
  finally
    E.Free;
    C.Free;
  end;
end;

initialization
  RegisterTest(TTestEditorColors);
end.
