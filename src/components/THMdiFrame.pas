{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: a slim frame for the mdi child windows in the windows 11
  style instead of the frame windows draws for mdi children. }
unit THMdiFrame;

{$MODE DELPHI}

interface

uses
  Windows;

type
  TMdiActivated = procedure of object;

{ draws the frame of the mdi child AWnd itself: a thin border and a flat
  caption with its own minimize, maximize and close buttons. maximized and
  minimized windows keep the frame of windows. AActivated: AWnd has become the
  active child of the mdi client. OnActivate of the lcl comes with the focus,
  and there is none while another program is in front }
procedure InstallMdiFrame(AWnd: HWND; AActivated: TMdiActivated);

function IsActiveChild(Wnd: HWND): Boolean;

{ the own frame of AWnd is drawn as the active one }
function ShownActive(AWnd: HWND): Boolean;

{ takes the old style buttons out of the menu bar of AFrame that windows puts
  there for a maximized mdi child; OnMdiStateChanged tells that a child was
  maximized, restored or activated }
procedure InstallMdiMenuButtons(AFrame, AClient: HWND);

{ the maximized child of the mdi client AClient, or 0 }
function MaximizedChild(AClient: HWND): HWND;

var
  OnMdiStateChanged: procedure of object = nil;

implementation

uses
  THCallbacks,
  Classes, Messages, CommCtrl, LCLType, Graphics, THThemeCore, THGdi, THGdiColors;

const
  CAPTION_H = 30;
  BORDER = 4;
  BTN_W = 40;
  // own codes for the hot and pressed button, 0 = none
  BT_NONE = 0;
  BT_MIN = 1;
  BT_MAX = 2;
  BT_CLOSE = 3;
  FRAME_ID = 2; // of the subclass
  // undocumented: windows paints caption and frame outside WM_NCPAINT
  WM_NCUAHDRAWCAPTION = $00AE;
  WM_NCUAHDRAWFRAME = $00AF;

type
  PFrameState = ^TFrameState;
  TFrameState = record
    Hot, Down: Integer;
    Tracking: Boolean;
    { the own frame was drawn at the last size change }
    WasOwn: Boolean;
    { as WM_NCACTIVATE told it last }
    Active: Boolean;
    { the place in the mdi client before a move, see WM_WINDOWPOSCHANGED }
    OldRect: TRect;
    Activated: TMdiActivated;
  end;

function OwnFrame(Wnd: HWND): Boolean;
begin
  Result := not IsZoomed(Wnd) and not IsIconic(Wnd);
end;

{ the rectangle of a caption button in window coordinates }
function ButtonRect(Wnd: HWND; Btn: Integer): TRect;
var
  W: TRect;
  X: Integer;
begin
  GetWindowRect(Wnd, W);
  X := (W.Right - W.Left) - 1 - (4 - Btn) * BTN_W;
  Result := Classes.Rect(X, 1, X + BTN_W, CAPTION_H);
end;

{ minimize only for a window that may be minimized (the editors may not) }
function HasButton(Wnd: HWND; Btn: Integer): Boolean;
begin
  Result := (Btn <> BT_MIN) or (GetWindowLong(Wnd, GWL_STYLE) and WS_MINIMIZEBOX <> 0);
end;

{ where the title ends: left of the first button }
function TitleRight(Wnd: HWND): Integer;
begin
  if HasButton(Wnd, BT_MIN) then
    Result := ButtonRect(Wnd, BT_MIN).Left
  else
    Result := ButtonRect(Wnd, BT_MAX).Left;
end;

function HitButton(Wnd: HWND; const P: TPoint): Integer;
var
  W: TRect;
  Q: TPoint;
  b: Integer;
begin
  Result := BT_NONE;
  GetWindowRect(Wnd, W);
  Q := Point(P.X - W.Left, P.Y - W.Top);
  for b := BT_MIN to BT_CLOSE do
    if HasButton(Wnd, b) and PtInRect(ButtonRect(Wnd, b), Q) then
      Exit(b);
end;

function IsActiveChild(Wnd: HWND): Boolean;
begin
  Result := SendMessage(GetParent(Wnd), WM_MDIGETACTIVE, 0, 0) = LRESULT(Wnd);
end;

procedure PaintFrame(Wnd: HWND; St: PFrameState);
var
  DC, Mem: HDC;
  Bmp, OldBmp: HBITMAP;
  W, R, C: TRect;
  Wd, Ht, b: Integer;
  Br: HBRUSH;
  Pen, OldPen: HPEN;
  Fnt, OldFnt: HFONT;
  Title: array[0..511] of WideChar;
  Active: Boolean;
  G: WideChar;
  Back, Fore, GlyphColor: COLORREF;
begin
  DC := GetWindowDC(Wnd);
  if DC = 0 then
    Exit;
  try
    GetWindowRect(Wnd, W);
    Wd := W.Right - W.Left;
    Ht := W.Bottom - W.Top;
    Active := St^.Active;
    // only the frame, the client area stays as it is
    GetClientRect(Wnd, C);
    MapWindowPoints(Wnd, 0, C, 2);
    OffsetRect(C, -W.Left, -W.Top);
    ExcludeClipRect(DC, C.Left, C.Top, C.Right, C.Bottom);
    // the whole frame first: right after a change between maximized and
    // restored the frame of windows (wider) is still there until the posted
    // frame change, and windows would show its light frame in the gap
    R := Classes.Rect(0, 0, W.Right - W.Left, W.Bottom - W.Top);
    if St^.Active then
      FillColor(DC, R, THTheme.Surface)
    else
      FillColor(DC, R, THTheme.Footer);
    // drawn into a bitmap first, against flicker
    Mem := CreateCompatibleDC(DC);
    Bmp := CreateCompatibleBitmap(DC, Wd, CAPTION_H + BORDER);
    OldBmp := SelectObject(Mem, Bmp);
    try
      Back := ColorToRGB(THTheme.Footer);
      if Active then
        Back := ColorToRGB(THTheme.Surface);
      R := Classes.Rect(0, 0, Wd, CAPTION_H + BORDER);
      FillRgb(Mem, R, Back);
      SetBkMode(Mem, TRANSPARENT);
      // title
      if Active then
        Fore := ColorToRGB(THTheme.Text)
      else
        Fore := ColorToRGB(THTheme.TextSecondary);
      SetTextColor(Mem, Fore);
      Fnt := CreateUiFont(-12);
      OldFnt := SelectObject(Mem, Fnt);
      GetWindowTextW(Wnd, Title, Length(Title));
      R := Classes.Rect(12, 1, TitleRight(Wnd) - 8, CAPTION_H);
      DrawTextW(Mem, Title, -1, R, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
        DT_NOPREFIX or DT_END_ELLIPSIS);
      SelectObject(Mem, OldFnt);
      DeleteObject(Fnt);
      // buttons
      Fnt := CreateSymbolFont(-10);
      for b := BT_MIN to BT_CLOSE do
        if HasButton(Wnd, b) then
      begin
        R := ButtonRect(Wnd, b);
        if (St^.Hot = b) or (St^.Down = b) then
        begin
          if b = BT_CLOSE then
            FillColor(Mem, R, THTheme.CloseHot)
          else if St^.Down = b then
            FillColor(Mem, R, THTheme.SubDown)
          else
            FillColor(Mem, R, THTheme.SubHot);
        end;
        if (b = BT_CLOSE) and ((St^.Hot = b) or (St^.Down = b)) then
          GlyphColor := ColorToRGB(THTheme.CloseHotText)
        else
          GlyphColor := Fore;
        case b of
          BT_MIN: G := GLYPH_MIN;
          BT_MAX: if IsZoomed(Wnd) then G := GLYPH_RESTORE else G := GLYPH_MAX;
        else
          G := GLYPH_CLOSE;
        end;
        DrawSymbolWith(Mem, R, G, GlyphColor, Fnt);
      end;
      DeleteObject(Fnt);
      BitBlt(DC, 0, 0, Wd, CAPTION_H + BORDER, Mem, 0, 0, SRCCOPY);
    finally
      SelectObject(Mem, OldBmp);
      DeleteObject(Bmp);
      DeleteDC(Mem);
    end;
    // the borders at the sides and below
    Br := CreateSolidBrush(Back);
    R := Classes.Rect(0, CAPTION_H + BORDER, BORDER, Ht);
    FillRect(DC, R, Br);
    R := Classes.Rect(Wd - BORDER, CAPTION_H + BORDER, Wd, Ht);
    FillRect(DC, R, Br);
    R := Classes.Rect(0, Ht - BORDER, Wd, Ht);
    FillRect(DC, R, Br);
    DeleteObject(Br);
    // a thin line around the whole window
    // the active window shows by its caption colour, the line is the same
    Pen := CreatePen(PS_SOLID, 1, ColorToRGB(THTheme.Line));
    OldPen := SelectObject(DC, Pen);
    SelectObject(DC, GetStockObject(NULL_BRUSH));
    Windows.Rectangle(DC, 0, 0, Wd, Ht);
    SelectObject(DC, OldPen);
    DeleteObject(Pen);
  finally
    ReleaseDC(Wnd, DC);
  end;
end;

procedure SetHot(Wnd: HWND; St: PFrameState; Btn: Integer);
var
  T: TTrackMouseEvent;
begin
  if Btn <> BT_NONE then
    if not St^.Tracking then
    begin
      T.cbSize := SizeOf(T);
      T.dwFlags := TME_LEAVE or TME_NONCLIENT;
      T.hwndTrack := Wnd;
      T.dwHoverTime := 0;
      _TrackMouseEvent(@T);
      St^.Tracking := True;
    end;
  if St^.Hot <> Btn then
  begin
    St^.Hot := Btn;
    PaintFrame(Wnd, St);
  end;
end;

var
  // posted to a child after a change between maximized and normal
  UM_FRAMECHANGED: UINT = 0;

{ the frame changes only after windows has finished maximizing or restoring:
  a SWP_FRAMECHANGED in the middle of it confuses the mdi client (the next
  new child stayed half maximized, with a part of the old frame) }
procedure PostFrameChanged(Wnd: HWND);
begin
  if UM_FRAMECHANGED = 0 then
    UM_FRAMECHANGED := RegisterWindowMessage('THMdiFrameChanged');
  PostMessage(Wnd, UM_FRAMECHANGED, 0, 0);
end;

function FrameProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM; Id: UINT_PTR;
  RefData: DWORD_PTR): LRESULT; stdcall;
var
  St: PFrameState;
  P: TPoint;
  W: TRect;
  b: Integer;
  Vis: Boolean;
begin
  try
    St := PFrameState(RefData);
    if (UM_FRAMECHANGED <> 0) and (Msg = UM_FRAMECHANGED) then
    begin
      St^.WasOwn := OwnFrame(Wnd);
      SetWindowPos(Wnd, 0, 0, 0, 0, 0, SWP_FRAMECHANGED or SWP_NOMOVE or SWP_NOSIZE or
        SWP_NOZORDER or SWP_NOACTIVATE);
      Exit(0);
    end;
    case Msg of
      WM_MDIACTIVATE:
        begin
          Result := DefSubclassProc(Wnd, Msg, WP, LP);
          // both get it, the old one and the new one
          if (HWND(LP) = Wnd) and Assigned(St^.Activated) then
            St^.Activated();
          Exit;
        end;
      WM_NCCALCSIZE:
        if OwnFrame(Wnd) then
        begin
          with PRect(LP)^ do
          begin
            Inc(Left, BORDER);
            Inc(Top, CAPTION_H + BORDER);
            Dec(Right, BORDER);
            Dec(Bottom, BORDER);
          end;
          Exit(0);
        end;
      WM_NCPAINT, WM_NCUAHDRAWCAPTION, WM_NCUAHDRAWFRAME:
        // windows also paints parts of the old frame with these two messages
        if OwnFrame(Wnd) then
        begin
          PaintFrame(Wnd, St);
          Exit(0);
        end;
      WM_NCACTIVATE:
        begin
          // also while maximized: the own frame comes back when restored
          St^.Active := WP <> 0;
          if OwnFrame(Wnd) then
          begin
            // windows would paint its own caption (an mdi child has no visual
            // style, so the -1 does not stop it): let it do the rest unseen
            Vis := GetWindowLong(Wnd, GWL_STYLE) and WS_VISIBLE <> 0;
            if Vis then
              SetWindowLong(Wnd, GWL_STYLE, GetWindowLong(Wnd, GWL_STYLE) and not WS_VISIBLE);
            Result := DefSubclassProc(Wnd, Msg, WP, LPARAM(-1));
            if Vis then
              SetWindowLong(Wnd, GWL_STYLE, GetWindowLong(Wnd, GWL_STYLE) or WS_VISIBLE);
            PaintFrame(Wnd, St);
            Exit;
          end;
        end;
      WM_SETTEXT, WM_SETICON:
        if OwnFrame(Wnd) then
        begin
          // DefMDIChildProc repaints the old caption: hide that from it
          Vis := GetWindowLong(Wnd, GWL_STYLE) and WS_VISIBLE <> 0;
          if Vis then
            SetWindowLong(Wnd, GWL_STYLE, GetWindowLong(Wnd, GWL_STYLE) and not WS_VISIBLE);
          Result := DefSubclassProc(Wnd, Msg, WP, LP);
          if Vis then
            SetWindowLong(Wnd, GWL_STYLE, GetWindowLong(Wnd, GWL_STYLE) or WS_VISIBLE);
          PaintFrame(Wnd, St);
          Exit;
        end;
      WM_NCHITTEST:
        if OwnFrame(Wnd) then
        begin
          P := Point(SmallInt(LoWord(LP)), SmallInt(HiWord(LP)));
          GetWindowRect(Wnd, W);
          case HitButton(Wnd, P) of
            BT_MIN: Exit(HTMINBUTTON);
            BT_MAX: Exit(HTMAXBUTTON);
            BT_CLOSE: Exit(HTCLOSE);
          end;
          if P.Y < W.Top + BORDER then
          begin
            if P.X < W.Left + 2 * BORDER then Exit(HTTOPLEFT);
            if P.X >= W.Right - 2 * BORDER then Exit(HTTOPRIGHT);
            Exit(HTTOP);
          end;
          if P.Y >= W.Bottom - BORDER then
          begin
            if P.X < W.Left + 2 * BORDER then Exit(HTBOTTOMLEFT);
            if P.X >= W.Right - 2 * BORDER then Exit(HTBOTTOMRIGHT);
            Exit(HTBOTTOM);
          end;
          if P.X < W.Left + BORDER then Exit(HTLEFT);
          if P.X >= W.Right - BORDER then Exit(HTRIGHT);
          if P.Y < W.Top + CAPTION_H + BORDER then Exit(HTCAPTION);
          Exit(HTCLIENT);
        end;
      WM_NCMOUSEMOVE:
        if OwnFrame(Wnd) then
        begin
          P := Point(SmallInt(LoWord(LP)), SmallInt(HiWord(LP)));
          SetHot(Wnd, St, HitButton(Wnd, P));
          if WP in [HTMINBUTTON, HTMAXBUTTON, HTCLOSE] then
            Exit(0);
        end;
      WM_NCMOUSELEAVE:
        begin
          St^.Tracking := False;
          St^.Down := BT_NONE;
          if St^.Hot <> BT_NONE then
          begin
            St^.Hot := BT_NONE;
            if OwnFrame(Wnd) then
              PaintFrame(Wnd, St);
          end;
        end;
      WM_NCLBUTTONDOWN, WM_NCLBUTTONDBLCLK:
        if OwnFrame(Wnd) and (WP in [HTMINBUTTON, HTMAXBUTTON, HTCLOSE]) then
        begin
          // the buttons are ours: windows would draw its own pressed buttons
          P := Point(SmallInt(LoWord(LP)), SmallInt(HiWord(LP)));
          St^.Down := HitButton(Wnd, P);
          PaintFrame(Wnd, St);
          Exit(0);
        end;
      WM_NCLBUTTONUP:
        if OwnFrame(Wnd) and (St^.Down <> BT_NONE) then
        begin
          P := Point(SmallInt(LoWord(LP)), SmallInt(HiWord(LP)));
          b := St^.Down;
          St^.Down := BT_NONE;
          St^.Hot := BT_NONE;
          PaintFrame(Wnd, St);
          if HitButton(Wnd, P) = b then
            case b of
              BT_MIN: PostMessage(Wnd, WM_SYSCOMMAND, SC_MINIMIZE, 0);
              BT_MAX: PostMessage(Wnd, WM_SYSCOMMAND, SC_MAXIMIZE, 0);
              BT_CLOSE: PostMessage(Wnd, WM_SYSCOMMAND, SC_CLOSE, 0);
            end;
          Exit(0);
        end;
      WM_WINDOWPOSCHANGING:
        begin
          GetWindowRect(Wnd, St^.OldRect);
          MapWindowPoints(0, GetParent(Wnd), St^.OldRect, 2);
        end;
      WM_WINDOWPOSCHANGED:
        begin
          Result := DefSubclassProc(Wnd, Msg, WP, LP);
          // windows copies the bits of the moved window and leaves bits of the
          // own frame behind on the workspace: the old place painted anew
          if (PWindowPos(LP)^.flags and (SWP_NOMOVE or SWP_NOSIZE) <>
            (SWP_NOMOVE or SWP_NOSIZE)) and not IsRectEmpty(St^.OldRect) then
            RedrawWindow(GetParent(Wnd), @St^.OldRect, 0, RDW_INVALIDATE or RDW_ERASE);
          Exit;
        end;
      WM_SIZE:
        begin
          Result := DefSubclassProc(Wnd, Msg, WP, LP);
          // switching between the own frame and the one of windows
          if OwnFrame(Wnd) <> St^.WasOwn then
          begin
            St^.WasOwn := OwnFrame(Wnd);
            PostFrameChanged(Wnd);
          end;
          Exit;
        end;
      WM_NCDESTROY:
        begin
          RemoveWindowSubclass(Wnd, SUBCLASSPROC(@FrameProc), Id);
          Dispose(St);
        end;
    end;
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure InstallMdiFrame(AWnd: HWND; AActivated: TMdiActivated);
var
  St: PFrameState;
begin
  if AWnd = 0 then
    Exit;
  New(St);
  St^.Hot := BT_NONE;
  St^.Down := BT_NONE;
  St^.Tracking := False;
  St^.WasOwn := OwnFrame(AWnd);
  St^.Active := IsActiveChild(AWnd);
  St^.Activated := AActivated;
  SetWindowSubclass(AWnd, SUBCLASSPROC(@FrameProc), FRAME_ID, DWORD_PTR(St));
  PostFrameChanged(AWnd);
end;

function ShownActive(AWnd: HWND): Boolean;
var
  Ref: DWORD_PTR;
begin
  Result := GetWindowSubclass(AWnd, SUBCLASSPROC(@FrameProc), FRAME_ID, @Ref) and
    PFrameState(Ref)^.Active;
end;

{ the menu bar of a maximized child }

{ windows puts the system menu of a maximized child and its minimize, restore
  and close buttons into the menu bar, in the old style. they are taken out
  again; the tab bar shows these buttons instead. }
procedure CleanMenuBar(Frame: HWND);
var
  M: HMENU;
  i: Integer;
  MI: TMenuItemInfo;
  Changed: Boolean;
begin
  M := GetMenu(Frame);
  if M = 0 then
    Exit;
  Changed := False;
  for i := GetMenuItemCount(M) - 1 downto 0 do
  begin
    FillChar(MI, SizeOf(MI), 0);
    MI.cbSize := SizeOf(MI);
    MI.fMask := MIIM_BITMAP or MIIM_ID;
    if not GetMenuItemInfo(M, i, True, MI) then
      Continue;
    if (MI.wID = SC_MINIMIZE) or (MI.wID = SC_RESTORE) or (MI.wID = SC_CLOSE) or
      (MI.hbmpItem = HBMMENU_SYSTEM) or (MI.hbmpItem = HBMMENU_MBAR_RESTORE) or
      (MI.hbmpItem = HBMMENU_MBAR_MINIMIZE) or (MI.hbmpItem = HBMMENU_MBAR_CLOSE) then
    begin
      // RemoveMenu keeps the system menu of the child alive
      RemoveMenu(M, i, MF_BYPOSITION);
      Changed := True;
    end;
  end;
  if Changed then
    DrawMenuBar(Frame);
end;

function MenuClientProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM; Id: UINT_PTR;
  RefData: DWORD_PTR): LRESULT; stdcall;
begin
  try
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    // after windows has put its buttons into the menu bar or changed them
    case Msg of
      WM_MDIMAXIMIZE, WM_MDIRESTORE, WM_MDIACTIVATE, WM_MDISETMENU,
      WM_MDIREFRESHMENU, WM_MDINEXT, WM_MDIDESTROY, $3F:
        begin
          CleanMenuBar(HWND(RefData));
          if Assigned(OnMdiStateChanged) then
            OnMdiStateChanged;
        end;
      WM_NCDESTROY:
        RemoveWindowSubclass(Wnd, SUBCLASSPROC(@MenuClientProc), Id);
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure InstallMdiMenuButtons(AFrame, AClient: HWND);
begin
  if (AFrame = 0) or (AClient = 0) then
    Exit;
  SetWindowSubclass(AClient, SUBCLASSPROC(@MenuClientProc), 4, DWORD_PTR(AFrame));
end;

function MaximizedChild(AClient: HWND): HWND;
var
  Maxed: BOOL;
begin
  Maxed := False;
  Result := HWND(SendMessage(AClient, WM_MDIGETACTIVE, 0, LPARAM(@Maxed)));
  if not Maxed then
    Result := 0;
end;

end.
