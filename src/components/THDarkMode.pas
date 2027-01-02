{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: the dark mode of windows for title bars, menus, scroll bars
  and the controls windows draws itself, the dialogs of windows, and the
  painter of the frames windows draws. the windows layer only: no state of
  the theme, its colours come in as parameters (or DarkModeColors) }

unit THDarkMode;

{$mode objfpc}{$H+}

interface

uses
  Windows;

{ true when windows is set to the dark mode for apps }
function SystemUsesDarkTheme: Boolean;

{ true when this windows knows the dark mode for menus and controls
  (windows 10 1903 and later) }
function DarkModeSupported: Boolean;

{ the dark or light mode for the whole program: context menus, menus and
  the scroll bars of new windows }
procedure SetAppDark(Dark: Boolean);

{ the title bar of a top level window and all windows inside it (lists,
  fields, check boxes, scroll bars) in the dark or light mode }
procedure SetWindowTreeDark(Wnd: HWND; Dark: Boolean);

{ the frame windows draws around a window: its rings (1 pixel each) for the
  styles of the window: 2 with WS_EX_CLIENTEDGE, 1 with WS_BORDER (also part
  of a caption), else 0 }
function FrameRings(Style, ExStyle: DWORD): Integer;

{ the corner between a vertical and a horizontal scroll bar: right of and
  below the client area (in window coordinates), CX and CY the widths of the
  scroll bars }
function ScrollCornerRect(const ClientInWindow: TRect; CX, CY: Integer): TRect;

{ paints the rings of a frame into R of any dc: the outer one in Line, the
  inner one (Rings = 2) in Inner }
procedure PaintFrameRings(DC: HDC; const R: TRect; Rings: Integer; Line, Inner: COLORREF);

{ paints the frame windows draws around Wnd over in these colours, and the
  corner between its two scroll bars in Corner (CLR_INVALID: left to
  windows); call it after windows painted the non client area. the one frame
  painter of the program: the dark frame of the lcl windows (theme engine)
  and the frame of the lists (THLists) }
procedure PaintWindowFrame(Wnd: HWND; Line, Inner, Corner: COLORREF);

{ WM_NCPAINT in a subclass procedure of such a window: windows paints only
  inside the frame (the scroll bars), its own frame would show for a moment }
function PaintNcInside(Wnd: HWND; WP: WPARAM; LP: LPARAM): LRESULT;

type
  { the colours of the dark design for what windows draws itself: the title
    bar (windows 11) and the frame of the lcl windows (outer and inner ring,
    the corner between two scroll bars); the background of the mdi work area
    is set with its colour (uLclMdi.MDIClientSetBack) }
  TDarkModeColors = record
    Caption, FrameLine, FrameInner, ScrollCorner: COLORREF;
  end;

var
  { set from the theme by UpdateTheme (THThemeCore) when it turns dark; until
    then the values of the dark theme }
  DarkModeColors: TDarkModeColors = (Caption: $00202020; FrameLine: $003A3A3A;
    FrameInner: $001F1F1F; ScrollCorner: $00171717);

{ only the title bar of a top level window, dark or light }
procedure SetTitleBarDark(Wnd: HWND; Dark: Boolean);

{ a new window, as it is made: windows may draw its parts (scroll bars,
  frame) in the dark mode from the first painting on }
procedure AllowWindowDark(Wnd: HWND);

{ hides a window from the screen while windows still treats it as shown, or
  shows it again: so it appears only once it is painted completely }
procedure SetWindowCloaked(Wnd: HWND; Cloaked: Boolean);

{ the dialogs of windows (font, printer setup) opened between these two calls
  are made dark: their controls take the dark mode, their background and text
  the colours given here }
procedure BeginDarkSystemDialog(Back, Field, Text, Sel: COLORREF);
procedure EndDarkSystemDialog;

const
  { a field with this property draws its own frame; the theme engine gives it
    no visual style }
  TH_OWN_FRAME_PROP = 'THOwnFrame';

{ the visual style of a window: the dark variants are named DarkMode_... }
function SetWindowTheme(Wnd: HWND; SubAppName, SubIdList: PWideChar): HRESULT;
  stdcall; external 'uxtheme.dll';

implementation

uses
  Themes, THCallbacks, THSysDll,
  CommCtrl, THGdi;

const
  PERSONALIZE_KEY = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize';
  DWMWA_USE_IMMERSIVE_DARK_MODE_OLD = 19;
  DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
  // the preferred app mode of uxtheme: follow nothing, force dark or light
  APPMODE_FORCEDARK = 2;
  APPMODE_FORCELIGHT = 3;

type
  TSetPreferredAppMode = function(Mode: Integer): Integer; stdcall;
  TAllowDarkModeForWindow = function(Wnd: HWND; Allow: BOOL): BOOL; stdcall;
  TFlushMenuThemes = procedure; stdcall;
  TRefreshImmersiveColorPolicyState = procedure; stdcall;
  TDwmSetWindowAttribute = function(Wnd: HWND; Attr: DWORD; Data: Pointer;
    Size: DWORD): HRESULT; stdcall;
  TRtlGetNtVersionNumbers = procedure(out Major, Minor, Build: DWORD); stdcall;

var
  Loaded: Boolean;
  Build: DWORD;
  SetPreferredAppMode: TSetPreferredAppMode;
  AllowDarkModeForWindow: TAllowDarkModeForWindow;
  FlushMenuThemes: TFlushMenuThemes;
  RefreshImmersiveColorPolicyState: TRefreshImmersiveColorPolicyState;
  DwmSetWindowAttribute: TDwmSetWindowAttribute;


{ the undocumented functions of uxtheme are only exported by number; they
  exist since windows 10 1903 (build 18362) in this form }
procedure LoadFunctions;
var
  h: HMODULE;
  GetVersion: TRtlGetNtVersionNumbers;
  Major, Minor: DWORD;
begin
  if Loaded then
    Exit;
  Loaded := True;
  Build := 0;
  h := GetModuleHandle('ntdll.dll');
  if h <> 0 then
  begin
    Pointer(GetVersion) := GetProcAddress(h, 'RtlGetNtVersionNumbers');
    if Assigned(GetVersion) then
    begin
      GetVersion(Major, Minor, Build);
      Build := Build and $0FFFFFFF;
      if Major < 10 then
        Build := 0;
    end;
  end;
  h := LoadSystemDll('dwmapi.dll');
  if h <> 0 then
    Pointer(DwmSetWindowAttribute) := GetProcAddress(h, 'DwmSetWindowAttribute');
  if Build < 18362 then
    Exit;
  h := LoadSystemDll('uxtheme.dll');
  if h = 0 then
    Exit;
  Pointer(RefreshImmersiveColorPolicyState) := GetProcAddress(h, PChar(104));
  Pointer(AllowDarkModeForWindow) := GetProcAddress(h, PChar(133));
  Pointer(SetPreferredAppMode) := GetProcAddress(h, PChar(135));
  Pointer(FlushMenuThemes) := GetProcAddress(h, PChar(136));
end;

function SystemUsesDarkTheme: Boolean;
var
  Key: HKEY;
  Value, Size, Kind: DWORD;
begin
  Result := False;
  if RegOpenKeyEx(HKEY_CURRENT_USER, PERSONALIZE_KEY, 0, KEY_READ, Key) <> ERROR_SUCCESS then
    Exit;
  try
    Size := SizeOf(Value);
    if (RegQueryValueEx(Key, 'AppsUseLightTheme', nil, @Kind, @Value, @Size) = ERROR_SUCCESS)
      and (Kind = REG_DWORD) then
      Result := Value = 0;
  finally
    RegCloseKey(Key);
  end;
end;

function DarkModeSupported: Boolean;
begin
  LoadFunctions;
  Result := Assigned(SetPreferredAppMode) and Assigned(AllowDarkModeForWindow);
end;

procedure SetAppDark(Dark: Boolean);
begin
  if not DarkModeSupported then
    Exit;
  if Dark then
    SetPreferredAppMode(APPMODE_FORCEDARK)
  else
    SetPreferredAppMode(APPMODE_FORCELIGHT);
  if Assigned(RefreshImmersiveColorPolicyState) then
    RefreshImmersiveColorPolicyState;
  if Assigned(FlushMenuThemes) then
    FlushMenuThemes;
  // the lcl draws the light menus with theme data it opened before
  ThemeServices.UpdateThemes;
end;

procedure AllowWindowDark(Wnd: HWND);
begin
  if DarkModeSupported and Assigned(AllowDarkModeForWindow) then
    AllowDarkModeForWindow(Wnd, True);
end;

procedure SetTitleBarDark(Wnd: HWND; Dark: Boolean);
const
  DWMWA_CAPTION_COLOR = 35;
  DWMWA_COLOR_DEFAULT = $FFFFFFFF;
var
  Value: BOOL;
  Caption: DWORD;
begin
  LoadFunctions;
  if not Assigned(DwmSetWindowAttribute) or (Build < 17763) then
    Exit;
  Value := Dark;
  if DwmSetWindowAttribute(Wnd, DWMWA_USE_IMMERSIVE_DARK_MODE, @Value, SizeOf(Value)) <> S_OK then
    DwmSetWindowAttribute(Wnd, DWMWA_USE_IMMERSIVE_DARK_MODE_OLD, @Value, SizeOf(Value));
  // windows 11: the caption of a tool window gets a tinted dark otherwise;
  // the window colour of the design, or the default of windows again
  if Build >= 22000 then
  begin
    if Dark then
      Caption := DarkModeColors.Caption
    else
      Caption := DWMWA_COLOR_DEFAULT;
    DwmSetWindowAttribute(Wnd, DWMWA_CAPTION_COLOR, @Caption, SizeOf(Caption));
  end;
end;

function FrameRings(Style, ExStyle: DWORD): Integer;
begin
  if ExStyle and WS_EX_CLIENTEDGE <> 0 then
    Result := 2
  else if Style and WS_BORDER <> 0 then
    Result := 1
  else
    Result := 0;
end;

function ScrollCornerRect(const ClientInWindow: TRect; CX, CY: Integer): TRect;
begin
  SetRect(Result, ClientInWindow.Right, ClientInWindow.Bottom,
    ClientInWindow.Right + CX, ClientInWindow.Bottom + CY);
end;

procedure PaintFrameRings(DC: HDC; const R: TRect; Rings: Integer; Line, Inner: COLORREF);
var
  W: TRect;
begin
  if Rings <= 0 then
    Exit;
  W := R;
  FrameRgb(DC, W, Line);
  if Rings > 1 then
  begin
    InflateRect(W, -1, -1);
    FrameRgb(DC, W, Inner);
  end;
end;

procedure PaintWindowFrame(Wnd: HWND; Line, Inner, Corner: COLORREF);
var
  DC: HDC;
  W, C: TRect;
  Rings: Integer;
  Style: DWORD;
  P: TPoint;
  Both: Boolean;
begin
  Style := DWORD(GetWindowLong(Wnd, GWL_STYLE));
  Rings := FrameRings(Style, DWORD(GetWindowLong(Wnd, GWL_EXSTYLE)));
  Both := (Corner <> CLR_INVALID) and
    (Style and (WS_VSCROLL or WS_HSCROLL) = WS_VSCROLL or WS_HSCROLL);
  if (Rings = 0) and not Both then
    Exit;
  GetWindowRect(Wnd, W);
  OffsetRect(W, -W.Left, -W.Top);
  if (W.Right <= 4) or (W.Bottom <= 4) then
    Exit;
  DC := GetWindowDC(Wnd);
  try
    PaintFrameRings(DC, W, Rings, Line, Inner);
    if Both then
    begin
      // the client area ends where the scroll bars begin
      Windows.GetClientRect(Wnd, C);
      P.X := 0;
      P.Y := 0;
      ClientToScreen(Wnd, P);
      GetWindowRect(Wnd, W);
      OffsetRect(C, P.X - W.Left, P.Y - W.Top);
      FillRgb(DC, ScrollCornerRect(C, GetSystemMetrics(SM_CXVSCROLL),
        GetSystemMetrics(SM_CYHSCROLL)), Corner);
    end;
  finally
    ReleaseDC(Wnd, DC);
  end;
end;

function PaintNcInside(Wnd: HWND; WP: WPARAM; LP: LPARAM): LRESULT;
var
  R: TRect;
  Rgn: HRGN;
  Ring: Integer;
begin
  Ring := FrameRings(GetWindowLong(Wnd, GWL_STYLE), GetWindowLong(Wnd, GWL_EXSTYLE));
  GetWindowRect(Wnd, R);
  InflateRect(R, -Ring, -Ring);
  Rgn := CreateRectRgnIndirect(R);
  try
    if WP > 1 then   // 1: the whole area
      CombineRgn(Rgn, Rgn, HRGN(WP), RGN_AND);
    Result := DefSubclassProc(Wnd, WM_NCPAINT, WPARAM(Rgn), LP);
  finally
    DeleteObject(Rgn);
  end;
end;

procedure SetControlDark(Wnd: HWND; Dark: Boolean);
var
  Name: array[0..63] of Char;
begin
  // the visual styles of the controls come from the theme engine; here only
  // what windows draws without them: the frame of the lcl windows
  if GetClassName(Wnd, Name, Length(Name)) = 0 then
    Exit;
  AllowDarkModeForWindow(Wnd, Dark);
  // the work area of the mdi window: windows draws its scroll bars itself,
  // dark only with the dark style of the window
  if lstrcmpi(Name, 'MDIClient') = 0 then
  begin
    if Dark then
      SetWindowTheme(Wnd, 'DarkMode_Explorer', nil)
    else
      SetWindowTheme(Wnd, nil, nil);
    // the background of the work area (also its class brush) comes with the
    // colour of the design from MDIClientSetBack (uLclMdi)
    SetWindowPos(Wnd, 0, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or
      SWP_NOACTIVATE or SWP_FRAMECHANGED);
  end;
  // the frame of the lcl windows (painted over by the theme engine while
  // dark)
  if string(Name) = 'Window' then
    RedrawWindow(Wnd, nil, 0, RDW_FRAME or RDW_INVALIDATE);
  SendMessage(Wnd, WM_THEMECHANGED, 0, 0);
end;

function EnumChild(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  try
    SetControlDark(Wnd, Param <> 0);
    Result := True;
  except
    CallbackFailed;
    Result := False;
  end;
end;

procedure SetWindowTreeDark(Wnd: HWND; Dark: Boolean);
begin
  SetTitleBarDark(Wnd, Dark);
  if not DarkModeSupported then
    Exit;
  AllowDarkModeForWindow(Wnd, Dark);
  EnumChildWindows(Wnd, @EnumChild, LPARAM(Ord(Dark)));
  SendMessage(Wnd, WM_THEMECHANGED, 0, 0);
end;

procedure SetWindowCloaked(Wnd: HWND; Cloaked: Boolean);
const
  DWMWA_CLOAK = 13;
var
  Value: BOOL;
begin
  LoadFunctions;
  if not Assigned(DwmSetWindowAttribute) or (Wnd = 0) then
    Exit;
  Value := Cloaked;
  DwmSetWindowAttribute(Wnd, DWMWA_CLOAK, @Value, SizeOf(Value));
end;

const
  SYSDLG_SUBCLASS_ID = $4D53;

var
  SysDlgHook: HHOOK = 0;
  SysDlgBack, SysDlgField, SysDlgText, SysDlgSel: COLORREF;

{ the combo boxes of the dialog are asked for the colours of their edit and
  list, not the dialog }
function SysDlgChildProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    case Msg of
      WM_CTLCOLOREDIT, WM_CTLCOLORLISTBOX, WM_CTLCOLORSTATIC:
        Exit(CtlColorReply(HDC(WP), SysDlgText, SysDlgField));
      WM_NCDESTROY:
        RemoveWindowSubclass(Wnd, SUBCLASSPROC(@SysDlgChildProc), Id);
    end;
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function SysDlgEnumChild(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  Name: array[0..15] of Char;
begin
  try
    if GetClassName(Wnd, Name, Length(Name)) > 0 then
    begin
      if (lstrcmpi(Name, 'ComboBox') = 0) or (lstrcmpi(Name, 'ListBox') = 0) then
        SetWindowSubclass(Wnd, SUBCLASSPROC(@SysDlgChildProc), SYSDLG_SUBCLASS_ID, 0)
      // push buttons: some dialogs (the font dialog) give them a style of their
      // own, over which the theme engine does not reach; the dark one by name
      else if (lstrcmpi(Name, 'Button') = 0) and
        (DWORD(GetWindowLong(Wnd, GWL_STYLE)) and $F in [BS_PUSHBUTTON, BS_DEFPUSHBUTTON]) then
        SetWindowTheme(Wnd, 'DarkMode_Explorer', nil);
    end;
    Result := True;
  except
    CallbackFailed;
    Result := False;
  end;
end;

const
  FONT_NAME_COMBO = $470;   // cmb1 of the font dialog: names in their own face

{ the owner drawn lists of the dialog (font names, styles, sizes): windows
  draws them in the system colours, here in the dark ones }
procedure SysDlgDrawItem(Dlg: HWND; DI: PDrawItemStruct);
var
  Len: LRESULT;
  S: UnicodeString;
  Back: COLORREF;
  LF: TLogFont;
  F, OldF: HFONT;
  R: TRect;
begin
  if DI^.itemState and ODS_SELECTED <> 0 then
    Back := SysDlgSel
  else
    Back := SysDlgField;
  FillRgb(DI^.hDC, DI^.rcItem, Back);
  if Integer(DI^.itemID) < 0 then
    Exit;
  S := '';
  if DI^.CtlType = ODT_COMBOBOX then
  begin
    Len := SendMessageW(DI^.hwndItem, CB_GETLBTEXTLEN, DI^.itemID, 0);
    if Len > 0 then
    begin
      SetLength(S, Len);
      SendMessageW(DI^.hwndItem, CB_GETLBTEXT, DI^.itemID, LPARAM(PWideChar(S)));
    end;
  end
  else
  begin
    Len := SendMessageW(DI^.hwndItem, LB_GETTEXTLEN, DI^.itemID, 0);
    if Len > 0 then
    begin
      SetLength(S, Len);
      SendMessageW(DI^.hwndItem, LB_GETTEXT, DI^.itemID, LPARAM(PWideChar(S)));
    end;
  end;
  F := 0;
  OldF := 0;
  if (DI^.CtlID = FONT_NAME_COMBO) and (DI^.itemState and ODS_COMBOBOXEDIT = 0) and
    (S <> '') and (GetObject(SendMessage(Dlg, WM_GETFONT, 0, 0), SizeOf(LF), @LF) > 0) then
  begin
    lstrcpyn(LF.lfFaceName, PChar(S), Length(LF.lfFaceName));
    LF.lfCharSet := DEFAULT_CHARSET;
    F := CreateFontIndirect(LF);
    OldF := SelectObject(DI^.hDC, F);
  end;
  SetBkMode(DI^.hDC, TRANSPARENT);
  SetTextColor(DI^.hDC, SysDlgText);
  R := DI^.rcItem;
  Inc(R.Left, 3);
  DrawTextW(DI^.hDC, PWideChar(S), Length(S), R, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  if F <> 0 then
  begin
    SelectObject(DI^.hDC, OldF);
    DeleteObject(F);
  end;
end;

function SysDlgProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    case Msg of
      WM_DRAWITEM:
        if PDrawItemStruct(LP)^.CtlType in [ODT_COMBOBOX, ODT_LISTBOX] then
        begin
          SysDlgDrawItem(Wnd, PDrawItemStruct(LP));
          Result := 1;
          Exit;
        end;
      WM_CTLCOLORDLG, WM_CTLCOLORSTATIC, WM_CTLCOLORBTN:
        Exit(CtlColorReply(HDC(WP), SysDlgText, SysDlgBack));
      WM_CTLCOLOREDIT, WM_CTLCOLORLISTBOX:
        Exit(CtlColorReply(HDC(WP), SysDlgText, SysDlgField));
      WM_ERASEBKGND:
        begin
          Result := DefSubclassProc(Wnd, Msg, WP, LP);
          Exit;
        end;
      WM_NCDESTROY:
        RemoveWindowSubclass(Wnd, SUBCLASSPROC(@SysDlgProc), Id);
    end;
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    if Msg = WM_INITDIALOG then
    begin
      // the controls exist now
      SetWindowTreeDark(Wnd, True);
      EnumChildWindows(Wnd, @SysDlgEnumChild, 0);
      InvalidateRect(Wnd, nil, True);
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ catches the dialog windows of windows when they are made }
function SysDlgCbtProc(Code: Integer; WP: WPARAM; LP: LPARAM): LRESULT; stdcall;
var
  Name: array[0..15] of Char;
begin
  try
    if (Code = HCBT_CREATEWND) and (GetClassName(HWND(WP), Name, Length(Name)) > 0) and
      (lstrcmp(Name, '#32770') = 0) then
      SetWindowSubclass(HWND(WP), SUBCLASSPROC(@SysDlgProc), SYSDLG_SUBCLASS_ID, 0);
    Result := CallNextHookEx(SysDlgHook, Code, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure BeginDarkSystemDialog(Back, Field, Text, Sel: COLORREF);
begin
  EndDarkSystemDialog;
  if not DarkModeSupported then
    Exit;
  SysDlgBack := Back;
  SysDlgField := Field;
  SysDlgText := Text;
  SysDlgSel := Sel;
  SysDlgHook := SetWindowsHookEx(WH_CBT, @SysDlgCbtProc, 0, GetCurrentThreadId);
end;

procedure EndDarkSystemDialog;
begin
  if SysDlgHook <> 0 then
    UnhookWindowsHookEx(SysDlgHook);
  SysDlgHook := 0;
end;

end.
