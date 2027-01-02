{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/. }

unit THThemeEngine;

{ the theme engine of Tiny Hexer: windows draws its own parts (scroll bars,
  headers, check boxes ...) through a handful of calls into uxtheme and user32.
  instead of switching every window to dark one by one, the engine redirects
  these calls once for the whole process: every window, also one created
  later, then draws in the current theme. light: the calls go through
  unchanged.
  the program redirects the system colours of its own imports at its start,
  before the first brush. }

{$MODE DELPHI}

interface

uses
  Windows;

{ installs the redirections; call once, after the widgetset is up (comctl32
  loaded) and before the first form }
procedure InstallThemeEngine;

{ after a switch: the lcl of this module keeps the brushes of the system
  colours it got once; they are dropped, so that it asks anew }
procedure ThemeEngineRefresh;

{ in the dark design a new window is hidden from the screen until a timer
  comes; this shows it now if that is still ahead (no message loop runs) }
procedure RevealWindow(Wnd: HWND);

{ redirects the import Name (nil: by Ordinal) of Dll in Module to NewProc,
  in the plain and in the delay loaded import table; true if found }
function RedirectImport(Module: HMODULE; Dll, Name: PAnsiChar; Ordinal: Word;
  NewProc: Pointer): Boolean;

type
  { shows a message box of windows (MessageBox) as a dialog of the design;
    False: it could not, windows shows its own }
  TThemeMessageBox = function(Wnd: HWND; const Text, Caption: UnicodeString;
    Flags: UINT; out Res: Integer): Boolean;

var
  { set by uVclDialogs: the message boxes (of the lcl, of scripts) come in the
    design }
  ThemeEngineMessageBox: TThemeMessageBox = nil;

implementation

uses
  THEditMenu, THCallbacks, THSysDll,
  SysUtils, Graphics, LCLType, LCLResCache, CommCtrl, THThemeCore, THDarkMode, THGdi,
  THGdiColors;

{ --- the import tables of a loaded module ---------------------------------- }

const
  DIR_IMPORT = 1;
  DIR_DELAY_IMPORT = 13;

type
  TImportDescriptor = packed record
    OriginalFirstThunk, TimeDateStamp, ForwarderChain, Name, FirstThunk: DWORD;
  end;
  PImportDescriptor = ^TImportDescriptor;

  TDelayDescriptor = packed record
    Attributes, DllNameRVA, ModuleHandleRVA, ImportAddressTableRVA,
    ImportNameTableRVA, BoundImportAddressTableRVA, UnloadInformationTableRVA,
    TimeDateStamp: DWORD;
  end;
  PDelayDescriptor = ^TDelayDescriptor;

  TDataDirectory = packed record
    VirtualAddress, Size: DWORD;
  end;
  PDataDirectory = ^TDataDirectory;

const
  ORDINAL_FLAG = PtrUInt(1) shl (SizeOf(PtrUInt) * 8 - 1);

{ the data directory Index of the module at Base, nil if there is none }
function Directory(Base: PtrUInt; Index: Integer): PDataDirectory;
var
  Nt: PtrUInt;
  Magic: Word;
  DirOffset: PtrUInt;
begin
  Result := nil;
  if PWord(Base)^ <> $5A4D then   // 'MZ'
    Exit;
  Nt := Base + PDWORD(Base + $3C)^;
  if PDWORD(Nt)^ <> $00004550 then   // 'PE'#0#0
    Exit;
  // the optional header follows the 4 byte signature and the 20 byte file header
  // only 64 bit modules (PE32+) are loaded into a win64 process
  Magic := PWord(Nt + 24)^;
  if Magic <> $20B then
    Exit;
  DirOffset := 24 + 112;
  Result := PDataDirectory(Nt + DirOffset + PtrUInt(Index) * SizeOf(TDataDirectory));
  if Result^.VirtualAddress = 0 then
    Result := nil;
end;

{ does the name or ordinal entry of the name table fit Name (nil) / Ordinal }
function ThunkMatches(Base, Thunk: PtrUInt; Name: PAnsiChar; Ordinal: Word): Boolean;
begin
  if Thunk and ORDINAL_FLAG <> 0 then
    Result := (Name = nil) and (Word(Thunk and $FFFF) = Ordinal)
  else
    // an import by name: a hint word, then the name
    Result := (Name <> nil) and (StrIComp(PAnsiChar(Base + Thunk + 2), Name) = 0);
end;

procedure WriteEntry(Entry: PPointer; NewProc: Pointer);
var
  Old: DWORD;
begin
  if VirtualProtect(Entry, SizeOf(Pointer), PAGE_READWRITE, Old) then
  begin
    Entry^ := NewProc;
    VirtualProtect(Entry, SizeOf(Pointer), Old, Old);
  end;
end;

{ redirects the import Name (nil: by Ordinal) of Dll in Module to NewProc,
  in the plain and in the delay loaded import table; true if found }
function RedirectImport(Module: HMODULE; Dll, Name: PAnsiChar; Ordinal: Word;
  NewProc: Pointer): Boolean;
var
  Base, Names, Addrs: PtrUInt;
  Dir: PDataDirectory;
  Imp: PImportDescriptor;
  Delay: PDelayDescriptor;
begin
  Result := False;
  if Module = 0 then
    Exit;
  Base := PtrUInt(Module);
  Dir := Directory(Base, DIR_IMPORT);
  if Assigned(Dir) then
  begin
    Imp := PImportDescriptor(Base + Dir^.VirtualAddress);
    while Imp^.Name <> 0 do
    begin
      if (StrIComp(PAnsiChar(Base + Imp^.Name), Dll) = 0) and (Imp^.OriginalFirstThunk <> 0) then
      begin
        Names := Base + Imp^.OriginalFirstThunk;
        Addrs := Base + Imp^.FirstThunk;
        while PPtrUInt(Names)^ <> 0 do
        begin
          if ThunkMatches(Base, PPtrUInt(Names)^, Name, Ordinal) then
          begin
            WriteEntry(PPointer(Addrs), NewProc);
            Result := True;
          end;
          Inc(Names, SizeOf(PtrUInt));
          Inc(Addrs, SizeOf(PtrUInt));
        end;
      end;
      Inc(Imp);
    end;
  end;
  Dir := Directory(Base, DIR_DELAY_IMPORT);
  if Assigned(Dir) then
  begin
    Delay := PDelayDescriptor(Base + Dir^.VirtualAddress);
    // the addresses in the descriptor are relative (attribute bit 0, always
    // so since visual c++ 7)
    while Delay^.DllNameRVA <> 0 do
    begin
      if (Delay^.Attributes and 1 <> 0) and
        (StrIComp(PAnsiChar(Base + Delay^.DllNameRVA), Dll) = 0) then
      begin
        Names := Base + Delay^.ImportNameTableRVA;
        Addrs := Base + Delay^.ImportAddressTableRVA;
        while PPtrUInt(Names)^ <> 0 do
        begin
          if ThunkMatches(Base, PPtrUInt(Names)^, Name, Ordinal) then
          begin
            WriteEntry(PPointer(Addrs), NewProc);
            Result := True;
          end;
          Inc(Names, SizeOf(PtrUInt));
          Inc(Addrs, SizeOf(PtrUInt));
        end;
      end;
      Inc(Delay);
    end;
  end;
end;

{ --- the redirections ------------------------------------------------------- }

type
  TOpenThemeData = function(Wnd: HWND; ClassList: PWideChar): THandle; stdcall;
  TOpenThemeDataForDpi = function(Wnd: HWND; ClassList: PWideChar; Dpi: UINT): THandle; stdcall;

var
  OrgOpenNcThemeData: TOpenThemeData;
  OrgOpenThemeData: TOpenThemeData;
  OrgOpenThemeDataForDpi: TOpenThemeDataForDpi;

{ the variant of a visual style class for the design, as windows itself has
  them (the explorer, the file dialog); empty: the class stays as it is }
function DarkClass(Wnd: HWND; const Cls: WideString): WideString;
var
  C: WideString;
  Style: DWORD;
begin
  Result := '';
  C := WideLowerCase(Cls);
  if not THThemeDark then
  begin
    // light: lists and trees as in the explorer (the selection of windows 11)
    if (C = 'listview') or (C = 'treeview') then
      Result := 'Explorer::' + Cls;
    Exit;
  end;
  if C = 'button' then
  begin
    // check boxes, radio buttons and group boxes: the explorer style draws
    // their text black; the dark theme of windows 11 draws them right
    Style := 0;
    if Wnd <> 0 then
      Style := DWORD(GetWindowLong(Wnd, GWL_STYLE)) and $F;
    if Style in [BS_CHECKBOX, BS_AUTOCHECKBOX, BS_3STATE, BS_AUTO3STATE,
      BS_RADIOBUTTON, BS_AUTORADIOBUTTON, BS_GROUPBOX] then
      Result := 'DarkMode_DarkTheme::Button'
    else
      Result := 'DarkMode_Explorer::Button';
  end
  else if (C = 'listview') or (C = 'treeview') or (C = 'tooltip') or (C = 'spin')
    or (C = 'tab') then
    Result := 'DarkMode_Explorer::' + Cls
  else if C = 'header' then
    Result := 'DarkMode_ItemsView::Header'
  else if C = 'taskdialog' then
    // the task dialogs of windows (e.g. "replace the file?" of a file dialog)
    Result := 'DarkMode_Explorer::TaskDialog'
  else if (C = 'edit') or (C = 'combobox') or (C = 'listbox') then
    Result := 'DarkMode_CFD::' + Cls;
end;

{ a field that draws its own frame (THFields) gets no style for the field, in
  no design: windows would draw its frame over ours, also outside WM_NCPAINT
  (the hot one stays). The scroll bars have a style of their own }
function HasOwnFrame(Wnd: HWND; ClassList: PWideChar): Boolean;
begin
  Result := (Wnd <> 0) and Assigned(ClassList) and (GetProp(Wnd, TH_OWN_FRAME_PROP) <> 0) and
    ((WideLowerCase(ClassList) = 'edit') or (WideLowerCase(ClassList) = 'listbox'));
end;

{ the dark styles of the column heads: their items are drawn by the engine
  (DrawThemeBackground), as in the explorer in the colour of the list }
var
  HeaderThemes: array[0..63] of THandle;
  HeaderThemeCount: Integer;

procedure NoteHeaderTheme(const D: WideString; Theme: THandle);
var
  i: Integer;
begin
  if (Theme = 0) or (D <> 'DarkMode_ItemsView::Header') then
    Exit;
  for i := 0 to HeaderThemeCount - 1 do
    if HeaderThemes[i] = Theme then
      Exit;
  if HeaderThemeCount <= High(HeaderThemes) then
  begin
    HeaderThemes[HeaderThemeCount] := Theme;
    Inc(HeaderThemeCount);
  end;
end;

{ the theme handles of the progress bars, as for the column heads }
var
  ProgressThemes: array[0..63] of THandle;
  ProgressThemeCount: Integer;

procedure NoteProgressTheme(ClassList: PWideChar; Theme: THandle);
var
  i: Integer;
begin
  if (Theme = 0) or (Pos('progress', LowerCase(WideString(ClassList))) = 0) then
    Exit;
  for i := 0 to ProgressThemeCount - 1 do
    if ProgressThemes[i] = Theme then
      Exit;
  if ProgressThemeCount <= High(ProgressThemes) then
  begin
    ProgressThemes[ProgressThemeCount] := Theme;
    Inc(ProgressThemeCount);
  end;
end;

function IsProgressTheme(Theme: THandle): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to ProgressThemeCount - 1 do
    if ProgressThemes[i] = Theme then
      Exit(True);
end;

var
  TaskThemeCount: Integer;
  TaskThemes: array[0..15] of THandle;

{ the task dialogs: their text is drawn black in the dark style }
procedure NoteTaskTheme(const D: WideString; Theme: THandle);
var
  i: Integer;
begin
  // the panes of the dialog, and the text style it draws its texts with
  if (Theme = 0) or not ((D = 'DarkMode_Explorer::TaskDialog') or
    (THThemeDark and (WideLowerCase(D) = 'taskdialogstyle'))) then
    Exit;
  for i := 0 to TaskThemeCount - 1 do
    if TaskThemes[i] = Theme then
      Exit;
  if TaskThemeCount <= High(TaskThemes) then
  begin
    TaskThemes[TaskThemeCount] := Theme;
    Inc(TaskThemeCount);
  end;
end;

function IsTaskTheme(Theme: THandle): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to TaskThemeCount - 1 do
    if TaskThemes[i] = Theme then
      Exit(True);
end;

function IsHeaderTheme(Theme: THandle): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to HeaderThemeCount - 1 do
    if HeaderThemes[i] = Theme then
      Exit(True);
end;

{ the controls of comctl32 (buttons, check boxes, lists, headers, edits, tool
  tips) open their visual style through these calls: in the dark design they
  get its dark variant, without any control being touched }
function EngineOpenThemeData(Wnd: HWND; ClassList: PWideChar): THandle; stdcall;
var
  D: WideString;
begin
  try
    if HasOwnFrame(Wnd, ClassList) then
      Exit(0);
    if Assigned(ClassList) then
    begin
      D := DarkClass(Wnd, ClassList);
      if D <> '' then
      begin
        Result := OrgOpenThemeData(Wnd, PWideChar(D));
        NoteHeaderTheme(D, Result);
        NoteTaskTheme(D, Result);
        if Result <> 0 then
          Exit;
      end;
    end;
    Result := OrgOpenThemeData(Wnd, ClassList);
    if Assigned(ClassList) then
    begin
      NoteProgressTheme(ClassList, Result);
      NoteTaskTheme(ClassList, Result);
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function EngineOpenThemeDataForDpi(Wnd: HWND; ClassList: PWideChar; Dpi: UINT): THandle; stdcall;
var
  D: WideString;
begin
  try
    if HasOwnFrame(Wnd, ClassList) then
      Exit(0);
    if Assigned(ClassList) then
    begin
      D := DarkClass(Wnd, ClassList);
      if D <> '' then
      begin
        Result := OrgOpenThemeDataForDpi(Wnd, PWideChar(D), Dpi);
        NoteHeaderTheme(D, Result);
        NoteTaskTheme(D, Result);
        if Result <> 0 then
          Exit;
      end;
    end;
    Result := OrgOpenThemeDataForDpi(Wnd, ClassList, Dpi);
    if Assigned(ClassList) then
    begin
      NoteProgressTheme(ClassList, Result);
      NoteTaskTheme(ClassList, Result);
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

type
  TDrawThemeBackground = function(Theme: THandle; DC: HDC; Part, State: Integer;
    const R: TRect; Clip: PRect): HRESULT; stdcall;

var
  OrgDrawThemeBackground: TDrawThemeBackground;

type
  TDTTOpts = record
    dwSize, dwFlags: DWORD;
    crText, crBorder, crShadow: COLORREF;
    iTextShadowType: Integer;
    ptShadowOffset: TPoint;
    iBorderSize, iFontPropId, iColorPropId, iStateId: Integer;
    fApplyOverlay: BOOL;
    iGlowSize: Integer;
    pfnDrawTextCallback: Pointer;
    lParam: LPARAM;
  end;
  PDTTOpts = ^TDTTOpts;
  TDrawThemeText = function(Theme: THandle; DC: HDC; Part, State: Integer;
    Text: PWideChar; Count: Integer; Flags, Flags2: DWORD; const R: TRect): HRESULT; stdcall;
  TDrawThemeTextEx = function(Theme: THandle; DC: HDC; Part, State: Integer;
    Text: PWideChar; Count: Integer; Flags: DWORD; R: PRect; Opts: PDTTOpts): HRESULT; stdcall;

const
  DTT_TEXTCOLOR = 1;

type
  TGetThemeColor = function(Theme: THandle; Part, State, Prop: Integer;
    out Color: COLORREF): HRESULT; stdcall;

var
  OrgGetThemeColor: TGetThemeColor;

{ a task dialog in the dark design asks the style for its text colour (and
  gets black): the text colour of the design }
function EngineGetThemeColor(Theme: THandle; Part, State, Prop: Integer;
  out Color: COLORREF): HRESULT; stdcall;
const
  TMT_TEXTCOLOR = 3803;
begin
  try
    Result := OrgGetThemeColor(Theme, Part, State, Prop, Color);
    if (Prop = TMT_TEXTCOLOR) and THThemeDark and IsTaskTheme(Theme) then
    begin
      Color := ColorToRGB(THTheme.Text);
      Result := S_OK;
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

var
  OrgDrawThemeText: TDrawThemeText;
  OrgDrawThemeTextEx: TDrawThemeTextEx;

{ a task dialog in the dark design: its text in the text colour of the design }
function EngineDrawThemeTextEx(Theme: THandle; DC: HDC; Part, State: Integer;
  Text: PWideChar; Count: Integer; Flags: DWORD; R: PRect; Opts: PDTTOpts): HRESULT; stdcall;
var
  O: TDTTOpts;
begin
  try
    if THThemeDark and IsTaskTheme(Theme) then
    begin
      FillChar(O, SizeOf(O), 0);
      if Assigned(Opts) then
        Move(Opts^, O, Opts^.dwSize);
      O.dwSize := SizeOf(O);
      O.dwFlags := O.dwFlags or DTT_TEXTCOLOR;
      O.crText := ColorToRGB(THTheme.Text);
      Result := OrgDrawThemeTextEx(Theme, DC, Part, State, Text, Count, Flags, R, @O);
      Exit;
    end;
    Result := OrgDrawThemeTextEx(Theme, DC, Part, State, Text, Count, Flags, R, Opts);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function EngineDrawThemeText(Theme: THandle; DC: HDC; Part, State: Integer;
  Text: PWideChar; Count: Integer; Flags, Flags2: DWORD; const R: TRect): HRESULT; stdcall;
var
  RR: TRect;
begin
  try
    if THThemeDark and IsTaskTheme(Theme) and
      Assigned(OrgDrawThemeTextEx) then
    begin
      RR := R;
      Result := EngineDrawThemeTextEx(Theme, DC, Part, State, Text, Count, Flags, @RR, nil);
      Exit;
    end;
    Result := OrgDrawThemeText(Theme, DC, Part, State, Text, Count, Flags, Flags2, R);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

const
  HP_HEADERITEM = 1;
  HP_HEADERITEMLEFT = 2;
  HP_HEADERITEMRIGHT = 3;
  PP_BAR = 1;
  PP_BARVERT = 2;
  PP_FILL = 5;
  PP_FILLVERT = 6;
  PP_TRANSPARENTBAR = 11;
  PP_TRANSPARENTBARVERT = 12;

{ the divider of the column heads: the line colour of the theme is too close
  to the list; as in the explorer a fifth of the text over the ground }
function DividerColor: COLORREF;
var
  B, T: COLORREF;
  function Mix(X, Y: Byte): Byte;
  begin
    Result := X + (Integer(Y) - Integer(X)) div 5;
  end;
begin
  B := ColorToRGB(THTheme.Surface);
  T := ColorToRGB(THTheme.Text);
  Result := Windows.RGB(Mix(GetRValue(B), GetRValue(T)), Mix(GetGValue(B), GetGValue(T)),
    Mix(GetBValue(B), GetBValue(T)));
end;

{ a column head in the dark design: the ground of the list, a fine divider
  on the right, hot and pressed a little lighter; the dark style of windows
  draws it lighter than the list and with light dividers }
function EngineDrawThemeBackground(Theme: THandle; DC: HDC; Part, State: Integer;
  const R: TRect; Clip: PRect): HRESULT; stdcall;
var
  Back: TColor;
  L: TRect;
  Rgn: HRGN;
begin
  try
    if THThemeDark and (Part in [HP_HEADERITEM,
      HP_HEADERITEMLEFT, HP_HEADERITEMRIGHT]) and IsHeaderTheme(Theme) then
    begin
      // the states: 1 normal, 2 hot, 3 pressed, then the same sorted and with
      // an icon (4..12)
      case (State - 1) mod 3 of
        1: Back := THTheme.SubHot;
        2: Back := THTheme.SubDown;
      else
        Back := THTheme.Surface;
      end;
      Rgn := 0;
      if Assigned(Clip) then
      begin
        Rgn := CreateRectRgn(0, 0, 0, 0);
        if GetClipRgn(DC, Rgn) <> 1 then
        begin
          DeleteObject(Rgn);
          Rgn := 0;
          SelectClipRgn(DC, 0);
        end;
        IntersectClipRect(DC, Clip^.Left, Clip^.Top, Clip^.Right, Clip^.Bottom);
      end;
      FillColor(DC, R, Back);
      // the divider: the inner two thirds of the height, as in the explorer
      L.Left := R.Right - 1;
      L.Right := R.Right;
      L.Top := R.Top + (R.Bottom - R.Top) div 6;
      L.Bottom := R.Bottom - (R.Bottom - R.Top) div 6;
      FillRgb(DC, L, DividerColor);
      if Assigned(Clip) then
      begin
        SelectClipRgn(DC, Rgn);
        if Rgn <> 0 then
          DeleteObject(Rgn);
      end;
      Exit(S_OK);
    end;
    // a progress bar in the dark design (in the status bar): the track in the
    // line colour, the bar in the accent colour, no light glow
    if THThemeDark and IsProgressTheme(Theme) then
    begin
      case Part of
        PP_BAR, PP_BARVERT, PP_TRANSPARENTBAR, PP_TRANSPARENTBARVERT:
          Back := THTheme.Line;
        PP_FILL, PP_FILLVERT:
          Back := THTheme.AccFill;
      else
        Exit(S_OK);   // the moving glow
      end;
      if Assigned(Clip) then
      begin
        IntersectRect(L, R, Clip^);
        FillColor(DC, L, Back);
      end
      else
        FillColor(DC, R, Back);
      Exit(S_OK);
    end;
    Result := OrgDrawThemeBackground(Theme, DC, Part, State, R, Clip);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ the scroll bars of all windows (non client area and scroll bar controls):
  comctl32 opens their theme through this call }
function EngineOpenNcThemeData(Wnd: HWND; ClassList: PWideChar): THandle; stdcall;
begin
  try
    if THThemeDark and Assigned(ClassList) and (WideString(ClassList) = 'ScrollBar') then
      Result := OrgOpenNcThemeData(0, 'DarkMode_Explorer::ScrollBar')
    else
      Result := OrgOpenNcThemeData(Wnd, ClassList);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ the system colours: their roles take the theme colours, so that windows,
  the lcl and the forms (clBtnFace, clWindow, clWindowText ...) paint in the
  theme without any form being recoloured }

type
  TGetSysColor = function(Index: Integer): DWORD; stdcall;
  TGetSysColorBrush = function(Index: Integer): HBRUSH; stdcall;

const
  SYS_COLORS = 31;

var
  OrgGetSysColor: TGetSysColor;
  OrgGetSysColorBrush: TGetSysColorBrush;
  { the answers of GetSysColorBrush. not THGdi.CachedBrush: the lcl keeps
    such a handle in its BrushResourceCache and deletes it when no brush
    uses it any more (ThemeEngineRefresh re-keys those entries), a shared
    cached brush would then be dead for menus, lists and dialogs }
  // of the program and of the dlls of windows: an edit field paints the frame
  // of the design into its own area if its brush is the one of the system
  Brushes: array[Boolean, 0..SYS_COLORS - 1] of HBRUSH;
  BrushColors: array[Boolean, 0..SYS_COLORS - 1] of DWORD;

{ a theme colour as rgb; a system colour in it (light: the gutter) is that of
  windows, not ours again }
function Rgb(C: TColor): DWORD;
begin
  if C < 0 then
    Result := OrgGetSysColor(C and $FF)
  else
    Result := DWORD(C) and $FFFFFF;
end;

{ the theme colour of the system colour Index; false: that of windows }
function RoleColor(Index: Integer; out C: DWORD): Boolean;
begin
  // THThemeCore and this unit use each other: until the theme core's
  // initialization THTheme is empty (black), the colours stay windows'
  Result := THThemeReady;
  if not Result then
    Exit;
  case Index of
    COLOR_BTNFACE: C := Rgb(THTheme.Window);
    COLOR_WINDOW: C := Rgb(THTheme.Surface);
    COLOR_WINDOWTEXT, COLOR_BTNTEXT: C := Rgb(THTheme.Text);
    COLOR_GRAYTEXT: C := Rgb(THTheme.TextDisabled);
  else
    // the others are windows' own in the light theme
    Result := THThemeDark;
    if Result then
      case Index of
        COLOR_MENU, COLOR_MENUBAR, COLOR_SCROLLBAR, COLOR_BACKGROUND,
        COLOR_ACTIVECAPTION, COLOR_INACTIVECAPTION, COLOR_GRADIENTACTIVECAPTION,
        COLOR_GRADIENTINACTIVECAPTION:
          C := Rgb(THTheme.Window);
        COLOR_MENUTEXT, COLOR_CAPTIONTEXT, COLOR_HIGHLIGHTTEXT, COLOR_INFOTEXT:
          C := Rgb(THTheme.Text);
        COLOR_INACTIVECAPTIONTEXT: C := Rgb(THTheme.TextSecondary);
        // the mdi work area of the design (uLclMdi) has the window colour
        COLOR_APPWORKSPACE: C := Rgb(THTheme.Window);
        COLOR_INFOBK: C := Rgb(THTheme.SubFill);
        COLOR_BTNSHADOW, COLOR_3DLIGHT, COLOR_WINDOWFRAME, COLOR_INACTIVEBORDER:
          C := Rgb(THTheme.Line);
        COLOR_BTNHIGHLIGHT, COLOR_ACTIVEBORDER: C := Rgb(THTheme.BtnBorder);
        COLOR_3DDKSHADOW: C := Rgb(THTheme.Footer);
        COLOR_HIGHLIGHT: C := $9E5A00;   // bgr: a muted blue
        COLOR_HOTLIGHT, COLOR_MENUHILIGHT: C := Rgb(THTheme.MenuHot);
      else
        Result := False;
      end;
  end;
end;

function EngineGetSysColor(Index: Integer): DWORD; stdcall;
begin
  try
    if not RoleColor(Index, Result) then
      Result := OrgGetSysColor(Index);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function SysBrush(Index: Integer; OfWindows: Boolean): HBRUSH;
var
  C: DWORD;
begin
  try
    if (Index < 0) or (Index >= SYS_COLORS) or not RoleColor(Index, C) then
      Result := OrgGetSysColorBrush(Index)
    else
    begin
      // callers do not free system brushes: one per colour is kept (after a
      // switch the old one stays, it may still be selected somewhere)
      if (Brushes[OfWindows, Index] = 0) or (BrushColors[OfWindows, Index] <> C) then
      begin
        Brushes[OfWindows, Index] := CreateSolidBrush(C);
        BrushColors[OfWindows, Index] := C;
      end;
      Result := Brushes[OfWindows, Index];
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function EngineGetSysColorBrush(Index: Integer): HBRUSH; stdcall;
begin
  Result := SysBrush(Index, False);
end;

function WindowsGetSysColorBrush(Index: Integer): HBRUSH; stdcall;
begin
  Result := SysBrush(Index, True);
end;

{ the message boxes of windows: the dialog of the design, in the main thread
  and when the dialog unit is there }
type
  TMessageBoxW = function(Wnd: HWND; Text, Caption: PWideChar; Flags: UINT): Integer; stdcall;
  TMessageBoxA = function(Wnd: HWND; Text, Caption: PAnsiChar; Flags: UINT): Integer; stdcall;

var
  OrgMessageBoxW: TMessageBoxW;
  OrgMessageBoxA: TMessageBoxA;
  InMessageBox: Boolean;
  UiThread: DWORD;   // the thread that loaded the module

function ThemedBox(Wnd: HWND; const Text, Caption: UnicodeString; Flags: UINT;
  out Res: Integer): Boolean;
begin
  Result := False;
  if (@ThemeEngineMessageBox = nil) or InMessageBox or
    (GetCurrentThreadId <> UiThread) then
    Exit;
  InMessageBox := True;
  try
    try
      Result := ThemeEngineMessageBox(Wnd, Text, Caption, Flags, Res);
    except
      Result := False;
    end;
  finally
    InMessageBox := False;
  end;
end;

function EngineMessageBoxW(Wnd: HWND; Text, Caption: PWideChar; Flags: UINT): Integer; stdcall;
begin
  try
    if not ThemedBox(Wnd, UnicodeString(Text), UnicodeString(Caption), Flags, Result) then
      Result := OrgMessageBoxW(Wnd, Text, Caption, Flags);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function EngineMessageBoxA(Wnd: HWND; Text, Caption: PAnsiChar; Flags: UINT): Integer; stdcall;
begin
  try
    if not ThemedBox(Wnd, UnicodeString(AnsiString(Text)), UnicodeString(AnsiString(Caption)),
      Flags, Result) then
      Result := OrgMessageBoxA(Wnd, Text, Caption, Flags);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure RedirectColors(Module: HMODULE; OfWindows: Boolean);
begin
  RedirectImport(Module, 'user32.dll', 'GetSysColor', 0, @EngineGetSysColor);
  if OfWindows then
    RedirectImport(Module, 'user32.dll', 'GetSysColorBrush', 0, @WindowsGetSysColorBrush)
  else
    RedirectImport(Module, 'user32.dll', 'GetSysColorBrush', 0, @EngineGetSysColorBrush);
end;

{ the common controls keep the system colours they read at the start (and
  paint with them at once, e.g. a status bar on a new text); a
  WM_SYSCOLORCHANGE to one of their windows reads them again, now through
  the redirection }
function SysColorChild(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  try
    SendMessage(Wnd, WM_SYSCOLORCHANGE, 0, 0);
    Result := True;
  except
    CallbackFailed;
    Result := False;
  end;
end;

function SysColorTop(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  try
    EnumChildWindows(Wnd, @SysColorChild, 0);
    Result := True;
  except
    CallbackFailed;
    Result := False;
  end;
end;

procedure ThemeEngineRefresh;
var
  LB, Keep: LCLType.TLogBrush;
  D: TBlockResourceCacheDescriptor;
  H: TLCLHandle;
  i: Integer;
begin
  // every brush of the lcl takes its handle anew on its next use
  UpdateHandleObjects;
  BrushResourceCache.Lock;
  try
    for i := 0 to SYS_COLORS - 1 do
    begin
      // the key under which the lcl keeps a brush of a system colour
      FillChar(LB, SizeOf(LB), 0);
      LB.lbStyle := BS_SOLID;
      LB.lbColor := TColorRef(SYS_COLOR_BASE or TColorRef(i));
      D := BrushResourceCache.FindDescriptor(@LB);
      if not Assigned(D) then
        Continue;
      // the entry may still be in use by a brush that gives it back later:
      // it stays, under a key no brush asks for (a style that does not
      // exist, the handle), and goes once unused, as any other entry; only
      // the key of the system colour is freed, so that the next brush gets
      // the new colour
      H := D.Item.Handle;
      FillChar(Keep, SizeOf(Keep), 0);
      Keep.lbStyle := $7FFF;
      Keep.lbColor := TColorRef(H);
      Keep.lbHatch := PtrUInt(H);
      if BrushResourceCache.FindDescriptor(@Keep) = nil then
        BrushResourceCache.AddResource(H, @Keep);
      D.Free;
    end;
  finally
    BrushResourceCache.Unlock;
  end;
  // new brushes for the new colours; the old ones stay with their entries
  FillChar(Brushes, SizeOf(Brushes), 0);
  EnumThreadWindows(GetCurrentThreadId, @SysColorTop, 0);
  // every dialog of windows in the program (file, font, printer dialogs,
  // those of a printer driver, message boxes windows shows itself) wholly
  // in the design, not half: once for the program, in the exe
  if HInstance = GetModuleHandle(nil) then
    if THThemeDark then
      BeginDarkSystemDialog(ColorToRGB(THTheme.Window), ColorToRGB(THTheme.Surface),
        ColorToRGB(THTheme.Text), ColorToRGB(THTheme.BtnDown))
    else
      EndDarkSystemDialog;
end;

var
  Installed: Boolean;

procedure InstallThemeEngine;
var
  UxTheme, ComCtl: HMODULE;
begin
  if Installed then
    Exit;
  Installed := True;
  UxTheme := LoadSystemDll('uxtheme.dll');
  ComCtl := GetModuleHandle('comctl32.dll');
  if (UxTheme = 0) or (ComCtl = 0) then
    Exit;
  // ordinal 49: OpenNcThemeData, not exported by name
  OrgOpenNcThemeData := TOpenThemeData(GetProcAddress(UxTheme, PAnsiChar(PtrUInt(49))));
  if @OrgOpenNcThemeData <> nil then
    RedirectImport(ComCtl, 'uxtheme.dll', nil, 49, @EngineOpenNcThemeData);
  OrgOpenThemeData := TOpenThemeData(GetProcAddress(UxTheme, 'OpenThemeData'));
  if @OrgOpenThemeData <> nil then
    RedirectImport(ComCtl, 'uxtheme.dll', 'OpenThemeData', 0, @EngineOpenThemeData);
  OrgOpenThemeDataForDpi := TOpenThemeDataForDpi(GetProcAddress(UxTheme, 'OpenThemeDataForDpi'));
  if @OrgOpenThemeDataForDpi <> nil then
    RedirectImport(ComCtl, 'uxtheme.dll', 'OpenThemeDataForDpi', 0, @EngineOpenThemeDataForDpi);
  OrgDrawThemeBackground := TDrawThemeBackground(GetProcAddress(UxTheme, 'DrawThemeBackground'));
  if @OrgDrawThemeBackground <> nil then
    RedirectImport(ComCtl, 'uxtheme.dll', 'DrawThemeBackground', 0, @EngineDrawThemeBackground);
  OrgGetThemeColor := TGetThemeColor(GetProcAddress(UxTheme, 'GetThemeColor'));
  if @OrgGetThemeColor <> nil then
    RedirectImport(ComCtl, 'uxtheme.dll', 'GetThemeColor', 0, @EngineGetThemeColor);
  OrgDrawThemeText := TDrawThemeText(GetProcAddress(UxTheme, 'DrawThemeText'));
  OrgDrawThemeTextEx := TDrawThemeTextEx(GetProcAddress(UxTheme, 'DrawThemeTextEx'));
  if (@OrgDrawThemeText <> nil) and (@OrgDrawThemeTextEx <> nil) then
  begin
    RedirectImport(ComCtl, 'uxtheme.dll', 'DrawThemeText', 0, @EngineDrawThemeText);
    RedirectImport(ComCtl, 'uxtheme.dll', 'DrawThemeTextEx', 0, @EngineDrawThemeTextEx);
  end;
  // comctl32 (lists, headers, tabs) is one for the whole process; comdlg32
  // paints parts of its dialogs itself in the system colours (the sample of
  // the font dialog)
  if @OrgGetSysColor <> nil then
  begin
    RedirectColors(ComCtl, True);
    RedirectColors(LoadSystemDll('comdlg32.dll'), True);
  end;
end;


{ --- new windows: hidden from the screen until painted ---------------------
  the screen shows a new window white until it has painted itself; in the
  dark design every window of the program (forms, dialogs, script
  windows, popups) stays hidden from the screen for its first painting. a
  hook of the ui thread sees each window as it is shown }

const
  REVEAL_TIMER = $4D55;
  FRAME_SUBCLASS_ID = $4D46; // 'MF'

{ the frame windows draws itself around an lcl window (border, corner
  between the scroll bars), on top of it in the dark design; in the light
  design windows' stays. also on forms (a caption has WS_BORDER: the outer
  ring) and on the frame of the mdi children (THMdiFrame paints first) }
function DarkFrameProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, SUBCLASSPROC(@DarkFrameProc), Id)
    else if THThemeDark then
      case Msg of
        WM_NCPAINT:
          PaintWindowFrame(Wnd, DarkModeColors.FrameLine, DarkModeColors.FrameInner,
            DarkModeColors.ScrollCorner);
        WM_SETFOCUS, WM_KILLFOCUS:
          // on a change of the focus windows draws a light edge into the
          // frame (seen below and right of the scroll bar): the frame again
          RedrawWindow(Wnd, nil, 0, RDW_FRAME or RDW_INVALIDATE);
      end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ puts the frame painter on a window; again on the same window it stays one }
procedure HookDarkFrame(Wnd: HWND);
begin
  SetWindowSubclass(Wnd, SUBCLASSPROC(@DarkFrameProc), FRAME_SUBCLASS_ID, 0);
end;

var
  ShowHook: HHOOK;

procedure RevealWindow(Wnd: HWND);
begin
  if not KillTimer(Wnd, REVEAL_TIMER) then
    Exit;
  RedrawWindow(Wnd, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or
    RDW_ALLCHILDREN or RDW_UPDATENOW or RDW_ERASENOW);
  SetWindowCloaked(Wnd, False);
end;

{ a timer with its own callback: the window gets no WM_TIMER it might keep }
procedure RevealProc(Wnd: HWND; Msg: UINT; Id: UINT_PTR; Time: DWORD); stdcall;
begin
  try
    RevealWindow(Wnd);
  except
    CallbackFailed;
  end;
end;

{ sees the messages sent to the windows of the ui thread before they get
  them; only watches, the window procedures stay as they are }
function ShowHookProc(Code: Integer; W: WPARAM; L: LPARAM): LRESULT; stdcall;
var
  M: PCWPStruct;
  Cls: array[0..31] of AnsiChar;
begin
  try
    M := PCWPStruct(L);
    // every new window of the lcl (also the controls inside): in the dark its
    // scroll bars dark from the first painting on, before the theme reaches it
    if (Code = HC_ACTION) and (M^.message = WM_CREATE) and THThemeDark and
      (GetClassNameA(M^.hwnd, Cls, Length(Cls)) > 0) and (StrComp(Cls, 'Window') = 0) then
      AllowWindowDark(M^.hwnd);
    if (Code = HC_ACTION) and (M^.message = WM_CREATE) then
      HookEditMenu(M^.hwnd);
    // its frame in the design (painted dark only while dark); not before the
    // window is made, the lcl takes its window procedure while making it
    if (Code = HC_ACTION) and (M^.message = WM_NCPAINT) and
      (GetClassNameA(M^.hwnd, Cls, Length(Cls)) > 0) and
      (StrComp(Cls, 'Window') = 0) then
      HookDarkFrame(M^.hwnd);
    // a top level window of the lcl (the class of its
    // forms) is shown, by ShowWindow or SetWindowPos; menus, tooltips and the
    // dialogs of windows are left alone
    if (Code = HC_ACTION) and (M^.message = WM_WINDOWPOSCHANGING) and THThemeDark and
      (PWindowPos(M^.lParam)^.flags and SWP_SHOWWINDOW <> 0) and
      not IsWindowVisible(M^.hwnd) and
      (GetWindowLong(M^.hwnd, GWL_STYLE) and WS_CHILD = 0) and
      (GetClassNameA(M^.hwnd, Cls, Length(Cls)) > 0) and (StrComp(Cls, 'Window') = 0) then
    begin
      SetWindowCloaked(M^.hwnd, True);
      // also windows that do not theme themselves (scripts, tests): a dark
      // title bar
      SetTitleBarDark(M^.hwnd, True);
      SetTimer(M^.hwnd, REVEAL_TIMER, 40, @RevealProc);
    end;
    Result := CallNextHookEx(ShowHook, Code, W, L);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

initialization
  OrgGetSysColor := TGetSysColor(GetProcAddress(GetModuleHandle('user32.dll'), 'GetSysColor'));
  OrgGetSysColorBrush := TGetSysColorBrush(GetProcAddress(GetModuleHandle('user32.dll'),
    'GetSysColorBrush'));
  if (@OrgGetSysColor <> nil) and (@OrgGetSysColorBrush <> nil) then
    // this module, before its lcl paints anything
    RedirectColors(HInstance, False)
  else
    OrgGetSysColor := nil;
  UiThread := GetCurrentThreadId;
  OrgMessageBoxW := TMessageBoxW(GetProcAddress(GetModuleHandle('user32.dll'), 'MessageBoxW'));
  OrgMessageBoxA := TMessageBoxA(GetProcAddress(GetModuleHandle('user32.dll'), 'MessageBoxA'));
  if @OrgMessageBoxW <> nil then
    RedirectImport(HInstance, 'user32.dll', 'MessageBoxW', 0, @EngineMessageBoxW);
  if @OrgMessageBoxA <> nil then
    RedirectImport(HInstance, 'user32.dll', 'MessageBoxA', 0, @EngineMessageBoxA);
  // the windows of the ui thread
  ShowHook := SetWindowsHookEx(WH_CALLWNDPROC, @ShowHookProc, 0, GetCurrentThreadId);

finalization
  if ShowHook <> 0 then
    UnhookWindowsHookEx(ShowHook);

end.
