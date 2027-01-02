{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: menus in the dark theme. The lcl draws the items of menus
  itself with the light menu style of windows; in the dark theme the items
  are drawn here in the windows 11 style with the theme's colours. }

unit THMenuPainter;

{$mode objfpc}{$H+}

interface

uses
  Forms, Menus;

{ the menus of a form (main menu and popup menus) drawn by the theme while
  the dark theme is shown, by the lcl in the light theme }
procedure ThemeMenus(AForm: TCustomForm);
// a single one, about to be shown
procedure ThemeMenu(M: TMenu);

implementation

uses
  THCallbacks,
  Windows, Types, Classes, SysUtils, Graphics, ImgList, LCLType, LCLProc,
  CommCtrl, InterfaceBase, THThemeCore, THGdi, THGdiColors;


type
  TTHMenuPainter = class
  public
    procedure DrawItem(Sender: TObject; ACanvas: TCanvas; ARect: TRect;
      AState: TOwnerDrawState);
  end;

var
  Painter: TTHMenuPainter;
  BarBrush, PopupBrush: HBRUSH;

procedure DrawText(DC: HDC; const S: string; R: TRect; Color: TColor; Flags: UINT);
var
  W: WideString;
begin
  W := UTF8Decode(S);
  SetBkMode(DC, TRANSPARENT);
  SetTextColor(DC, ColorToRGB(Color));
  DrawTextW(DC, PWideChar(W), Length(W), R, Flags or DT_SINGLELINE or DT_VCENTER);
end;

procedure TTHMenuPainter.DrawItem(Sender: TObject; ACanvas: TCanvas; ARect: TRect;
  AState: TOwnerDrawState);
var
  Item: TMenuItem;
  Hot: Boolean;
  DC: HDC;
  R: TRect;
  TextCol: TColor;
  Flags: UINT;
  Images: TCustomImageList;
  ImgW: Integer;
  Glyph: WideChar;
begin
  Item := Sender as TMenuItem;
  Hot := (odSelected in AState) or (odHotLight in AState);
  ACanvas.Font.Assign(Screen.MenuFont);
  DC := ACanvas.Handle;
  if Item.Enabled then
    TextCol := THTheme.Text
  else
    TextCol := THTheme.TextDisabled;
  Flags := 0;
  if odNoAccel in AState then
    Flags := DT_HIDEPREFIX;
  if Item.IsInMenuBar then
  begin
    ACanvas.Brush.Color := THTheme.Window;
    ACanvas.FillRect(ARect);
    if Hot and Item.Enabled then
    begin
      ACanvas.Pen.Color := THTheme.SubHot;
      ACanvas.Brush.Color := THTheme.SubHot;
      ACanvas.RoundRect(ARect.Left + 1, ARect.Top + 2, ARect.Right - 1, ARect.Bottom - 2, 6, 6);
    end;
    DrawText(DC, Item.Caption, ARect, TextCol, Flags or DT_CENTER);
    Exit;
  end;
  ACanvas.Brush.Color := THTheme.Surface;
  ACanvas.FillRect(ARect);
  if Item.IsLine then
  begin
    ACanvas.Pen.Color := THTheme.Line;
    R.Top := (ARect.Top + ARect.Bottom) div 2;
    ACanvas.Line(ARect.Left + 4, R.Top, ARect.Right - 4, R.Top);
    Exit;
  end;
  if Hot and Item.Enabled then
  begin
    ACanvas.Brush.Color := THTheme.MenuHot;
    ACanvas.Pen.Color := ACanvas.Brush.Color;
    ACanvas.RoundRect(ARect.Left + 4, ARect.Top + 1, ARect.Right - 4, ARect.Bottom - 1, 6, 6);
  end;
  // check mark or icon on the left
  R := Rect(ARect.Left + 6, ARect.Top, ARect.Left + 30, ARect.Bottom);
  Item.GetImageList(Images, ImgW);
  if (Images <> nil) and (Item.ImageIndex >= 0) and (Item.ImageIndex < Images.Count) then
  begin
    if Item.Checked then
    begin
      ACanvas.Pen.Color := THTheme.SubDown;
      ACanvas.Brush.Color := THTheme.SubDown;
      ACanvas.RoundRect(R.Left, R.Top + 2, R.Right, R.Bottom - 2, 4, 4);
    end;
    Images.Draw(ACanvas, (R.Left + R.Right - Images.Width) div 2,
      (R.Top + R.Bottom - Images.Height) div 2, Item.ImageIndex, Item.Enabled);
  end
  else if Item.Checked then
  begin
    if Item.RadioItem then
      Glyph := GLYPH_RADIO
    else
      Glyph := GLYPH_CHECK;
    DrawSymbol(DC, R, Glyph, ColorToRGB(TextCol), -12, False);
  end
  else if Item.HasBitmap then
    ACanvas.Draw((R.Left + R.Right - Item.Bitmap.Width) div 2,
      (R.Top + R.Bottom - Item.Bitmap.Height) div 2, Item.Bitmap);
  // caption, shortcut and the arrow of a submenu
  R := Rect(ARect.Left + 36, ARect.Top, ARect.Right - 28, ARect.Bottom);
  DrawText(DC, Item.Caption, R, TextCol, Flags or DT_LEFT);
  if Item.ShortCut <> 0 then
  begin
    if Item.Enabled then
      DrawText(DC, ShortCutToText(Item.ShortCut), R, THTheme.TextSecondary, DT_RIGHT or DT_NOPREFIX)
    else
      DrawText(DC, ShortCutToText(Item.ShortCut), R, TextCol, DT_RIGHT or DT_NOPREFIX);
  end;
  if Item.Count > 0 then
  begin
    DrawSymbol(DC, Rect(ARect.Right - 26, ARect.Top, ARect.Right - 8, ARect.Bottom),
      GLYPH_SUBMENU, ColorToRGB(TextCol), -9, False);
    // windows draws its own arrow over it after this: not on our one
    ExcludeClipRect(DC, ARect.Right - 30, ARect.Top, ARect.Right, ARect.Bottom);
  end;
end;

procedure SetMenuBack(Menu: HMENU; Brush: HBRUSH);
var
  MI: TMenuInfo;
begin
  if Menu = 0 then
    Exit;
  FillChar(MI, SizeOf(MI), 0);
  MI.cbSize := SizeOf(MI);
  MI.fMask := MIM_BACKGROUND;
  MI.hbrBack := Brush;
  SetMenuInfo(Menu, @MI);
end;

procedure SetSubMenuBacks(Item: TMenuItem; Brush: HBRUSH);
var
  i: Integer;
begin
  for i := 0 to Pred(Item.Count) do
    if Item.Items[i].Count > 0 then
    begin
      SetMenuBack(Item.Items[i].Handle, Brush);
      SetSubMenuBacks(Item.Items[i], Brush);
    end;
end;

procedure UpdateBrushes;
begin
  // cached (THGdi): a menu may still have the brush of the other design
  BarBrush := 0;
  PopupBrush := 0;
  if THThemeDark then
  begin
    BarBrush := CachedBrush(ColorToRGB(THTheme.Window));
    PopupBrush := CachedBrush(ColorToRGB(THTheme.Surface));
  end;
end;

var
  { the design the brushes were made for (a cache key, not the design) }
  BrushesDark: Boolean;

const
  MENULINE_SUBCLASS_ID = $4D4C;
  OBJID_MENU_ = -3;

{ windows draws a light line below the menu bar, outside of the menu items;
  in the dark theme it is painted over in the colour of the bar }
procedure PaintMenuLine(Wnd: HWND);
var
  MBI: MENUBARINFO;
  RW, R: TRect;
  DC: HDC;
begin
  FillChar(MBI, SizeOf(MBI), 0);
  MBI.cbSize := SizeOf(MBI);
  if not GetMenuBarInfo(Wnd, OBJID_MENU_, 0, @MBI) then
    Exit;
  GetWindowRect(Wnd, RW);
  R := MBI.rcBar;
  Types.OffsetRect(R, -RW.Left, -RW.Top);
  R.Top := R.Bottom;
  R.Bottom := R.Top + 1;
  DC := GetWindowDC(Wnd);
  try
    FillColor(DC, R, THTheme.Window);
  finally
    ReleaseDC(Wnd, DC);
  end;
end;

const
  MENUWND_SUBCLASS_ID = $4D57;
  MENUIDLE_SUBCLASS_ID = $4D49;

{ the menu items are drawn here, so windows frames the menu windows the
  classic way: the popup menus with a light 3D border. In the dark theme the
  border is painted over: a thin line and the colour of the menu inside }
procedure PaintMenuBorder(Wnd: HWND);
var
  W, C: TRect;
  P: TPoint;
  DC: HDC;
begin
  GetWindowRect(Wnd, W);
  Windows.GetClientRect(Wnd, C);
  P.X := 0;
  P.Y := 0;
  ClientToScreen(Wnd, P);
  Types.OffsetRect(C, P.X - W.Left, P.Y - W.Top);
  Types.OffsetRect(W, -W.Left, -W.Top);
  DC := GetWindowDC(Wnd);
  try
    ExcludeClipRect(DC, C.Left, C.Top, C.Right, C.Bottom);
    FillColor(DC, W, THTheme.Surface);
    FrameColor(DC, W, THTheme.Line);
  finally
    ReleaseDC(Wnd, DC);
  end;
end;

function MenuWndProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    if Msg = WM_NCPAINT then
    begin
      if THThemeDark then
        PaintMenuBorder(Wnd);
    end
    else if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, SUBCLASSPROC(@MenuWndProc), Id);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ the owner of an open menu hears of it with WM_ENTERIDLE, which also names
  the window of the menu }
procedure WatchMenuWindow(WP: WPARAM; LP: LPARAM);
var
  Old: DWORD_PTR;
begin
  if not THThemeDark or (WP <> MSGF_MENU) or (LP = 0) then
    Exit;
  if GetWindowSubclass(HWND(LP), @MenuWndProc, MENUWND_SUBCLASS_ID, @Old) then
    Exit;
  SetWindowSubclass(HWND(LP), @MenuWndProc, MENUWND_SUBCLASS_ID, 0);
  RedrawWindow(HWND(LP), nil, 0, RDW_FRAME or RDW_INVALIDATE or RDW_UPDATENOW);
end;

function MenuIdleProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    if Msg = WM_ENTERIDLE then
      WatchMenuWindow(WP, LP)
    else if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, SUBCLASSPROC(@MenuIdleProc), Id);
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function MenuLineProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    if THThemeDark and ((Msg = WM_NCPAINT) or (Msg = WM_NCACTIVATE)) then
      PaintMenuLine(Wnd);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure ThemeMenu(M: TMenu);
var
  Mine: TMenuDrawItemEvent;
begin
  if (BrushesDark <> THThemeDark) or (THThemeDark and (BarBrush = 0)) then
  begin
    UpdateBrushes;
    BrushesDark := THThemeDark;
  end;
  Mine := @Painter.DrawItem;
  if THThemeDark then
    M.OnDrawItem := Mine
  else if TMethod(M.OnDrawItem).Code = TMethod(Mine).Code then
    M.OnDrawItem := nil
  else
    Exit;
  if not M.HandleAllocated then
    Exit;
  if M is TMainMenu then
    SetMenuBack(M.Handle, BarBrush)
  else
    SetMenuBack(M.Handle, PopupBrush);
  SetSubMenuBacks(M.Items, PopupBrush);
end;

procedure ThemeMenus(AForm: TCustomForm);
var
  i: Integer;
begin
  for i := 0 to Pred(AForm.ComponentCount) do
    if AForm.Components[i] is TMenu then
      ThemeMenu(TMenu(AForm.Components[i]));
  // popup menus open at the hidden window of the application, the menus of
  // the bar at the form
  if WidgetSet.AppHandle <> 0 then
    SetWindowSubclass(WidgetSet.AppHandle, @MenuIdleProc, MENUIDLE_SUBCLASS_ID, 0);
  if AForm.HandleAllocated then
    SetWindowSubclass(AForm.Handle, @MenuIdleProc, MENUIDLE_SUBCLASS_ID, 0);
  if (AForm.Menu <> nil) and AForm.HandleAllocated then
  begin
    // the same subclass again changes nothing
    SetWindowSubclass(AForm.Handle, @MenuLineProc, MENULINE_SUBCLASS_ID, 0);
    DrawMenuBar(AForm.Handle);
  end;
end;

initialization
  Painter := TTHMenuPainter.Create;

finalization
  FreeAndNil(Painter);

end.
