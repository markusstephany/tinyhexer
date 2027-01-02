(*
  Tiny Hexer - tab bar of the mdi windows
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ a flat tab bar for the windows of an mdi frame: pin and close buttons on the
  tabs, minimize and restore of a maximized child at the right end. it paints
  the native tab control itself, in the colours of THTheme. }
unit THTabBar;

{$MODE DELPHI}

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, ComCtrls,
  CommCtrl, LCLType;

type
  // the tabs of the lcl tab control keep no objects (PutObject does nothing),
  // this list keeps them next to the tab texts
  TTabObjStrings = class(TStrings)
  private
    FTabs: TStrings;
    FObjects: TList;
  protected
    function Get(Index: Integer): string; override;
    function GetCount: Integer; override;
    function GetObject(Index: Integer): TObject; override;
    procedure Put(Index: Integer; const S: string); override;
    procedure PutObject(Index: Integer; AObject: TObject); override;
    procedure SetUpdateState(Updating: Boolean); override;
  public
    constructor Create(ATabs: TStrings);
    destructor Destroy; override;
    procedure Clear; override;
    procedure Delete(Index: Integer); override;
    procedure Insert(Index: Integer; const S: string); override;
  end;

  TTabButton = (tbNone, tbPin, tbClose);
  TTabButtonEvent = procedure(Sender: TObject; TabIndex: Integer) of object;
  TTabPinnedQuery = function(TabIndex: Integer): Boolean of object;

  // the tabs have a pin and a close button at the right (like notepad++): both
  // on the active tab and under the mouse, the pin of a pinned tab always
  TTHTabBar = class(ComCtrls.TTabControl)
  private
    FTabObjs: TTabObjStrings;
    FOldProc: LONG_PTR;
    FHooked: HWND;
    FHotTab: Integer;
    FHotButton: TTabButton;
    FOnCloseTab: TTabButtonEvent;
    FOnPinTab: TTabButtonEvent;
    FOnIsPinned: TTabPinnedQuery;
    // 1 minimize, 2 restore of a maximized child under the mouse, else 0
    FHotSys: Integer;
    function GetTabs: TStrings;
    procedure SetHot(ATab: Integer; AButton: TTabButton);
  protected
    procedure Paint; override;
  public
    function TabsHandle: HWND;
    procedure HookTabs;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function ButtonRect(TabIndex: Integer; Button: TTabButton): TRect;
    function ButtonAt(X, Y: Integer; out TabIndex: Integer): TTabButton;
    procedure DrawButtons(DC: HDC);
    { the maximized child window or 0; its minimize and restore buttons sit at
      the right end of the tab bar (1 minimize, 2 restore) }
    function MaxChild: HWND;
    function SysButtonRect(Index: Integer): TRect;
    function SysButtonAt(X, Y: Integer): Integer;
    { minimize only for a window that may be minimized (the editors may not) }
    function HasSysButton(Index: Integer): Boolean;
    procedure MdiStateChanged;
    property Tabs: TStrings read GetTabs;
    property OnCloseTab: TTabButtonEvent read FOnCloseTab write FOnCloseTab;
    property OnPinTab: TTabButtonEvent read FOnPinTab write FOnPinTab;
    property OnIsPinned: TTabPinnedQuery read FOnIsPinned write FOnIsPinned;
  end;


implementation

uses
  THCallbacks,
  StrUtils, THThemeCore, THMdiFrame, THGdi, THGdiColors;

{ TTabObjStrings }

constructor TTabObjStrings.Create(ATabs: TStrings);
begin
  inherited Create;
  FTabs := ATabs;
  FObjects := TList.Create;
end;

destructor TTabObjStrings.Destroy;
begin
  FObjects.Free;
  inherited;
end;

// room for the pin and the close button at the right of a tab
const
  TAB_BUTTON_ROOM = '               ';

function TTabObjStrings.Get(Index: Integer): string;
begin
  Result := FTabs[Index]; // tab texts are utf-8
  if AnsiEndsStr(TAB_BUTTON_ROOM, Result) then
    SetLength(Result, Length(Result) - Length(TAB_BUTTON_ROOM));
end;

function TTabObjStrings.GetCount: Integer;
begin
  Result := FTabs.Count;
end;

function TTabObjStrings.GetObject(Index: Integer): TObject;
begin
  if (Index >= 0) and (Index < FObjects.Count) then
    Result := TObject(FObjects[Index])
  else
    Result := nil;
end;

procedure TTabObjStrings.Put(Index: Integer; const S: string);
begin
  FTabs[Index] := S + TAB_BUTTON_ROOM;
end;

procedure TTabObjStrings.PutObject(Index: Integer; AObject: TObject);
begin
  while FObjects.Count <= Index do
    FObjects.Add(nil);
  FObjects[Index] := AObject;
end;

procedure TTabObjStrings.SetUpdateState(Updating: Boolean);
begin
  if Updating then
    FTabs.BeginUpdate
  else
    FTabs.EndUpdate;
end;

procedure TTabObjStrings.Clear;
begin
  FTabs.Clear;
  FObjects.Clear;
end;

procedure TTabObjStrings.Delete(Index: Integer);
begin
  FTabs.Delete(Index);
  if Index < FObjects.Count then
    FObjects.Delete(Index);
end;

procedure TTabObjStrings.Insert(Index: Integer; const S: string);
begin
  FTabs.Insert(Index, S + TAB_BUTTON_ROOM);
  if Index <= FObjects.Count then
    FObjects.Insert(Index, nil);
end;

{ TTHTabBar }

function TTHTabBar.GetTabs: TStrings;
begin
  if FTabObjs = nil then
    FTabObjs := TTabObjStrings.Create(inherited Tabs);
  Result := FTabObjs;
end;

destructor TTHTabBar.Destroy;
begin
  if (FHooked <> 0) and IsWindow(FHooked) then
  begin
    SetWindowLongPtr(FHooked, GWLP_WNDPROC, FOldProc);
    RemoveProp(FHooked, 'mpthTabs');
  end;
  FHooked := 0;
  FreeAndNil(FTabObjs);
  inherited;
end;

const
  TAB_BTN_SIZE = 18; // size of a button
  TAB_BTN_GAP = 2;   // space between the buttons and to the right edge

constructor TTHTabBar.Create(AOwner: TComponent);
begin
  inherited;
  FHotTab := -1;
end;

function TTHTabBar.ButtonRect(TabIndex: Integer; Button: TTabButton): TRect;
var
  r: TRect;
  x, sys: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  if (Button = tbNone) or (TabsHandle = 0) or
    (SendMessage(TabsHandle, TCM_GETITEMRECT, TabIndex, LPARAM(@r)) = 0) then
    Exit;
  // the buttons of a maximized child lie over the last tab: its own ones before them
  if MaxChild <> 0 then
  begin
    sys := SysButtonRect(1 + Ord(not HasSysButton(1))).Left;
    if (r.Right > sys) and (sys - r.Left >= 4 * TAB_BTN_SIZE) then
      r.Right := sys;
  end;
  x := r.Right - TAB_BTN_GAP - 2 - TAB_BTN_SIZE;
  if Button = tbPin then
    Dec(x, TAB_BTN_SIZE + TAB_BTN_GAP);
  Result.Left := x;
  Result.Right := x + TAB_BTN_SIZE;
  Result.Top := (r.Top + r.Bottom - TAB_BTN_SIZE) div 2;
  if TabIndex = TabIndex then
    ;
  Result.Bottom := Result.Top + TAB_BTN_SIZE;
end;

function TTHTabBar.ButtonAt(X, Y: Integer; out TabIndex: Integer): TTabButton;
var
  ht: TTCHitTestInfo;
  p: TPoint;
begin
  Result := tbNone;
  TabIndex := -1;
  if TabsHandle = 0 then
    Exit;
  ht.pt := Point(X, Y);
  ht.flags := 0;
  TabIndex := SendMessage(TabsHandle, TCM_HITTEST, 0, LPARAM(@ht));
  if TabIndex < 0 then
    Exit;
  p := Point(X, Y);
  if PtInRect(ButtonRect(TabIndex, tbClose), p) then
    Result := tbClose
  else if PtInRect(ButtonRect(TabIndex, tbPin), p) then
    Result := tbPin;
end;

procedure TTHTabBar.SetHot(ATab: Integer; AButton: TTabButton);
begin
  if (ATab <> FHotTab) or (AButton <> FHotButton) then
  begin
    FHotTab := ATab;
    FHotButton := AButton;
    if TabsHandle <> 0 then
      InvalidateRect(TabsHandle, nil, False);
  end;
end;

// the buttons are glyphs of the windows symbol font (windows 10 and later):
// the pin is drawn here: filled and pointing down on a pinned tab, an outline
// leaning to the right otherwise (like notepad++); over the pin, it shows what
// a click does. the close button is E8BB of the windows symbol font
procedure TTHTabBar.DrawButtons(DC: HDC);
var
  i, cur: Integer;
  r: TRect;
  pinned, hot: Boolean;
  fnt: HFONT;
  br, oldBr: HBRUSH;
  pen, oldPen: HPEN;

  procedure HotBack(const R: TRect; Color: TColorRef);
  begin
    br := CreateSolidBrush(Color);
    pen := CreatePen(PS_SOLID, 1, Color);
    oldBr := SelectObject(DC, br);
    oldPen := SelectObject(DC, pen);
    RoundRect(DC, R.Left, R.Top, R.Right, R.Bottom, 4, 4);
    SelectObject(DC, oldPen);
    SelectObject(DC, oldBr);
    DeleteObject(pen);
    DeleteObject(br);
  end;

  // slim filled pin pointing down: head, collar and a thin needle
  procedure PinDown(const R: TRect; Color: TColorRef);
  var
    cx, t: Integer;
  begin
    cx := (R.Left + R.Right) div 2;
    t := (R.Top + R.Bottom) div 2 - 7;
    br := CreateSolidBrush(Color);
    pen := CreatePen(PS_SOLID, 1, Color);
    oldBr := SelectObject(DC, br);
    oldPen := SelectObject(DC, pen);
    Rectangle(DC, cx - 2, t, cx + 3, t + 6);       // head, 5 x 6
    Rectangle(DC, cx - 4, t + 6, cx + 5, t + 8);   // collar, 9 x 2
    Rectangle(DC, cx, t + 8, cx + 1, t + 14);      // needle, 1 x 6
    SelectObject(DC, oldPen);
    SelectObject(DC, oldBr);
    DeleteObject(pen);
    DeleteObject(br);
  end;

  // the same pin as an outline, turned by 45 degrees clockwise; gdi lines at
  // 45 degrees look ragged, so each pixel gets the color by how much of it the
  // line covers (4 x 4 samples), mixed with what is already drawn there
  procedure PinLeaning(const R: TRect; Color: TColorRef);
  const
    SHAPE: array[0..7] of TPoint = ((X: -2; Y: -7), (X: 2; Y: -7), (X: 2; Y: -1),
      (X: 4; Y: -1), (X: 4; Y: 1), (X: -4; Y: 1), (X: -4; Y: -1), (X: -2; Y: -1));
    C45 = 0.70710678;
  var
    ax, ay, bx, by: array[0..8] of Double;
    k, x, y, sx, sy, n: Integer;
    cx, cy, px, py: Double;
    bg: TColorRef;
    a: Double;

    function SegDist(i: Integer): Double;
    var
      dx, dy, l, t: Double;
    begin
      dx := bx[i] - ax[i];
      dy := by[i] - ay[i];
      l := dx * dx + dy * dy;
      t := ((px - ax[i]) * dx + (py - ay[i]) * dy) / l;
      if t < 0 then
        t := 0
      else if t > 1 then
        t := 1;
      Result := Sqrt(Sqr(px - (ax[i] + t * dx)) + Sqr(py - (ay[i] + t * dy)));
    end;

  begin
    // the outline and the needle as 9 line segments, around (0, 0)
    for k := 0 to 7 do
    begin
      ax[k] := (SHAPE[k].X - SHAPE[k].Y) * C45;
      ay[k] := (SHAPE[k].X + SHAPE[k].Y) * C45;
      bx[k] := (SHAPE[(k + 1) mod 8].X - SHAPE[(k + 1) mod 8].Y) * C45;
      by[k] := (SHAPE[(k + 1) mod 8].X + SHAPE[(k + 1) mod 8].Y) * C45;
    end;
    ax[8] := (0 - 1) * C45;   ay[8] := (0 + 1) * C45;
    bx[8] := (0 - 7.5) * C45; by[8] := (0 + 7.5) * C45;
    cx := (R.Left + R.Right) / 2;
    cy := (R.Top + R.Bottom) / 2;
    for y := R.Top to R.Bottom - 1 do
      for x := R.Left to R.Right - 1 do
      begin
        n := 0;
        for sy := 0 to 3 do
          for sx := 0 to 3 do
          begin
            px := x + (sx + 0.5) / 4 - cx;
            py := y + (sy + 0.5) / 4 - cy;
            for k := 0 to 8 do
              if SegDist(k) <= 0.5 then
              begin
                Inc(n);
                Break;
              end;
          end;
        if n = 0 then
          Continue;
        a := n / 16;
        bg := GetPixel(DC, x, y);
        SetPixel(DC, x, y, BlendRgb(bg, Color, a));
      end;
  end;

begin
  cur := TabIndex;
  fnt := CreateSymbolFont(-11, False);
  SetBkMode(DC, TRANSPARENT);
  try
    for i := 0 to Tabs.Count - 1 do
    begin
      pinned := Assigned(FOnIsPinned) and FOnIsPinned(i);
      // pin: always on pinned tabs, else on the active tab and under the mouse
      r := ButtonRect(i, tbPin);
      hot := (i = FHotTab) and (FHotButton = tbPin);
      if hot then
        HotBack(r, ColorToRGB(THTheme.TabBtnHot));
      if not (pinned or (i = cur) or (i = FHotTab)) then
        // nothing
      else if pinned <> hot then
        PinDown(r, ColorToRGB(THTheme.TabPin))
      else if hot then
        PinLeaning(r, ColorToRGB(THTheme.TabPin))
      else
        PinLeaning(r, ColorToRGB(THTheme.TextDisabled));
      // close button: on the active tab and on the tab under the mouse,
      // white on red under the mouse
      if (i = cur) or (i = FHotTab) then
      begin
        r := ButtonRect(i, tbClose);
        hot := (i = FHotTab) and (FHotButton = tbClose);
        if hot then
        begin
          HotBack(r, ColorToRGB(THTheme.CloseHot));
          DrawSymbolWith(DC, r, GLYPH_CLOSE, ColorToRGB(THTheme.CloseHotText), fnt);
        end
        else if i = cur then
          DrawSymbolWith(DC, r, GLYPH_CLOSE, ColorToRGB(THTheme.Text), fnt)
        else
          DrawSymbolWith(DC, r, GLYPH_CLOSE, ColorToRGB(THTheme.TextDisabled), fnt);
      end;
    end;
  finally
    DeleteObject(fnt);
  end;
end;

// the tabs are painted flat in the design instead of the 3d tabs of windows:
// the active tab white with an accent line on top, the tab under the mouse
// grey, a thin line under all tabs
procedure PaintFlatTabs(ctl: TTHTabBar; Wnd: HWND; DC: HDC);
var
  cr, r, tr: TRect;
  mem: HDC;
  bmp, oldBmp: HBITMAP;
  oldFnt: HFONT;
  i, cur, img, n: Integer;
  sys: WideChar;
  item: TTCItemW;
  txt: array[0..259] of WideChar;
  il: HIMAGELIST;
  cx, cy: Integer;

begin
  Windows.GetClientRect(Wnd, cr);
  mem := CreateCompatibleDC(DC);
  bmp := CreateCompatibleBitmap(DC, cr.Right, cr.Bottom);
  oldBmp := SelectObject(mem, bmp);
  oldFnt := SelectObject(mem, SendMessage(Wnd, WM_GETFONT, 0, 0));
  try
    FillColor(mem, cr, THTheme.Window);
    cur := SendMessage(Wnd, TCM_GETCURSEL, 0, 0);
    il := HIMAGELIST(SendMessage(Wnd, TCM_GETIMAGELIST, 0, 0));
    SetBkMode(mem, TRANSPARENT);
    for i := 0 to SendMessage(Wnd, TCM_GETITEMCOUNT, 0, 0) - 1 do
    begin
      if SendMessage(Wnd, TCM_GETITEMRECT, i, LPARAM(@r)) = 0 then
        Continue;
      r.Top := cr.Top;
      r.Bottom := cr.Bottom - 1;
      if i = cur then
      begin
        FillColor(mem, r, THTheme.Surface);
        FillColor(mem, Rect(r.Left, r.Top, r.Right, r.Top + 2), THTheme.AccFill);
      end
      else if i = ctl.FHotTab then
        FillColor(mem, r, THTheme.SubHot);
      FillChar(item, SizeOf(item), 0);
      item.mask := TCIF_TEXT or TCIF_IMAGE;
      item.pszText := @txt[0];
      item.cchTextMax := Length(txt);
      txt[0] := #0;
      SendMessage(Wnd, TCM_GETITEMW, i, LPARAM(@item));
      img := item.iImage;
      // without the spaces that make room for the buttons
      n := lstrlenW(txt);
      while (n > 0) and (txt[n - 1] = ' ') do
        Dec(n);
      txt[n] := #0;
      tr := r;
      Inc(tr.Left, 6);
      if (il <> 0) and (img >= 0) then
      begin
        ImageList_GetIconSize(il, cx, cy);
        ImageList_Draw(il, img, mem, tr.Left, (r.Top + r.Bottom - cy) div 2, ILD_TRANSPARENT);
        Inc(tr.Left, cx + 4);
      end;
      // the room of the pin and close buttons stays free
      tr.Right := ctl.ButtonRect(i, tbPin).Left - 2;
      if i = cur then
        SetTextColor(mem, ColorToRGB(THTheme.Text))
      else
        SetTextColor(mem, ColorToRGB(THTheme.TextSecondary));
      // "&&" stands for "&" in the tab texts
      DrawTextW(mem, txt, -1, tr, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
        DT_HIDEPREFIX or DT_END_ELLIPSIS);
    end;
    FillColor(mem, Rect(cr.Left, cr.Bottom - 1, cr.Right, cr.Bottom), THTheme.Line);
    ctl.DrawButtons(mem);
    // minimize and restore of a maximized child, in place of the old buttons
    // that windows puts into the menu bar
    if ctl.MaxChild <> 0 then
      for i := 1 to 2 do
        if ctl.HasSysButton(i) then
      begin
        r := ctl.SysButtonRect(i);
        FillColor(mem, r, THTheme.Window);
        if ctl.FHotSys = i then
          FillColor(mem, r, THTheme.SubHot);
        if i = 1 then
          sys := GLYPH_MIN
        else
          sys := GLYPH_RESTORE;
        DrawSymbol(mem, r, sys, ColorToRGB(THTheme.Text), -10);
      end;
    BitBlt(DC, 0, 0, cr.Right, cr.Bottom, mem, 0, 0, SRCCOPY);
  finally
    SelectObject(mem, oldFnt);
    SelectObject(mem, oldBmp);
    DeleteObject(bmp);
    DeleteDC(mem);
  end;
end;

function TTHTabBar.MaxChild: HWND;
begin
  Result := 0;
  if Owner is TForm then
    Result := MaximizedChild(TForm(Owner).ClientHandle);
end;

function TTHTabBar.SysButtonRect(Index: Integer): TRect;
var
  cr, ar: TRect;
  arrows: HWND;
begin
  Windows.GetClientRect(TabsHandle, cr);
  // windows puts its scroll arrows there if the tabs do not fit
  arrows := FindWindowExW(TabsHandle, 0, 'msctls_updown32', nil);
  if (arrows <> 0) and (GetWindowLong(arrows, GWL_STYLE) and WS_VISIBLE <> 0) then
  begin
    Windows.GetWindowRect(arrows, ar);
    MapWindowPoints(0, TabsHandle, ar, 2);
    cr.Right := ar.Left;
  end;
  Result := Rect(cr.Right - (3 - Index) * 40, cr.Top, cr.Right - (2 - Index) * 40, cr.Bottom - 1);
end;

function TTHTabBar.HasSysButton(Index: Integer): Boolean;
begin
  Result := (Index <> 1) or
    (GetWindowLong(MaxChild, GWL_STYLE) and WS_MINIMIZEBOX <> 0);
end;

function TTHTabBar.SysButtonAt(X, Y: Integer): Integer;
var
  i: Integer;
begin
  Result := 0;
  if (TabsHandle = 0) or (MaxChild = 0) then
    Exit;
  for i := 1 to 2 do
    if HasSysButton(i) and PtInRect(SysButtonRect(i), Point(X, Y)) then
      Exit(i);
end;

procedure TTHTabBar.MdiStateChanged;
begin
  if TabsHandle <> 0 then
    InvalidateRect(TabsHandle, nil, False);
end;

// the native tab control is subclassed: it is painted here, and clicks on the
// buttons do not reach it
function TabsWndProc(Wnd: HWND; Msg: UINT; WParam: WPARAM; LParam: LPARAM): LRESULT; stdcall;
var
  ctl: TTHTabBar;
  b: TTabButton;
  i: Integer;
  dc: HDC;
  ps: Windows.TPaintStruct;
  tme: Windows.TTrackMouseEvent;
  pt: TPoint;
begin
  try
    ctl := TTHTabBar(GetProp(Wnd, 'mpthTabs'));
    if ctl = nil then
      Exit(DefWindowProc(Wnd, Msg, WParam, LParam));
    case Msg of
      WM_LBUTTONDOWN, WM_LBUTTONDBLCLK:
        begin
          i := ctl.SysButtonAt(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)));
          if i <> 0 then
          begin
            if Msg = WM_LBUTTONDOWN then
              if i = 1 then
                PostMessage(ctl.MaxChild, WM_SYSCOMMAND, SC_MINIMIZE, 0)
              else
                PostMessage(ctl.MaxChild, WM_SYSCOMMAND, SC_RESTORE, 0);
            Exit(0);
          end;
          b := ctl.ButtonAt(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)), i);
          if b <> tbNone then
          begin
            if Msg = WM_LBUTTONDOWN then
              if (b = tbClose) and Assigned(ctl.FOnCloseTab) then
                ctl.FOnCloseTab(ctl, i)
              else if (b = tbPin) and Assigned(ctl.FOnPinTab) then
                ctl.FOnPinTab(ctl, i);
            Exit(0);
          end;
        end;
      WM_MBUTTONUP:
        begin
          ctl.ButtonAt(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)), i);
          if (i >= 0) and Assigned(ctl.FOnCloseTab) then
            ctl.FOnCloseTab(ctl, i);
          Exit(0);
        end;
      WM_MOUSEMOVE:
        begin
          b := ctl.ButtonAt(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)), i);
          ctl.SetHot(i, b);
          i := ctl.SysButtonAt(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)));
          if i <> ctl.FHotSys then
          begin
            ctl.FHotSys := i;
            InvalidateRect(Wnd, nil, False);
          end;
          tme.cbSize := SizeOf(tme);
          tme.dwFlags := TME_LEAVE;
          tme.hwndTrack := Wnd;
          tme.dwHoverTime := 0;
          Windows.TrackMouseEvent(@tme);
        end;
      WM_MOUSELEAVE:
        begin
          ctl.SetHot(-1, tbNone);
          if ctl.FHotSys <> 0 then
          begin
            ctl.FHotSys := 0;
            InvalidateRect(Wnd, nil, False);
          end;
        end;
      WM_NCHITTEST:
        begin
          // the tab control lets the mouse through where there is no tab: not
          // over the buttons of a maximized child
          pt := Point(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)));
          Windows.ScreenToClient(Wnd, pt);
          if ctl.SysButtonAt(pt.X, pt.Y) <> 0 then
            Exit(HTCLIENT);
        end;
      WM_ERASEBKGND:
        Exit(1);
      WM_PAINT:
        begin
          dc := BeginPaint(Wnd, ps);
          try
            PaintFlatTabs(ctl, Wnd, dc);
          finally
            EndPaint(Wnd, ps);
          end;
          Exit(0);
        end;
    end;
    Result := CallWindowProc(WNDPROC(ctl.FOldProc), Wnd, Msg, WParam, LParam);
    // the scroll arrows may have come or gone, and the buttons are beside them
    case Msg of
      WM_SIZE, TCM_INSERTITEMA, TCM_INSERTITEMW, TCM_SETITEMA, TCM_SETITEMW, TCM_DELETEITEM:
        if ctl.MaxChild <> 0 then
          InvalidateRect(Wnd, nil, False);
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

// the lcl tab control is a frame; the native tabs are in its inner notebook
function TTHTabBar.TabsHandle: HWND;
var
  nb: TCustomTabControl;
begin
  Result := 0;
  if not (inherited Tabs is TTabControlNoteBookStrings) then
    Exit;
  nb := TTabControlNoteBookStrings(inherited Tabs).NoteBook;
  if Assigned(nb) and nb.HandleAllocated then
    Result := nb.Handle;
end;

// subclasses the native tabs (again, if the lcl created a new window)
procedure TTHTabBar.HookTabs;
var
  h: HWND;
begin
  h := TabsHandle;
  if (h = 0) or (h = FHooked) then
    Exit;
  SetProp(h, 'mpthTabs', THandle(Self));
  FOldProc := SetWindowLongPtr(h, GWLP_WNDPROC, LONG_PTR(@TabsWndProc));
  FHooked := h;
  InvalidateRect(h, nil, False);
end;

// the vcl tab control with Height = TabHeight shows only the tabs; the lcl one
// paints the frame of its (empty) page area, a line under the tabs and at the right.
// paint the window colour instead.
procedure TTHTabBar.Paint;
begin
  HookTabs;
  Canvas.Brush.Color := THTheme.Window;
  Canvas.FillRect(ClientRect);
end;

end.
