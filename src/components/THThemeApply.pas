{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: puts the theme on forms: the designed colours of the standard controls,
  tool bars, menus, the parts windows draws, the dialogs of windows }

unit THThemeApply;

{$MODE DELPHI}

interface

uses
  Windows, Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, StdCtrls, ComCtrls, LCLType, LMessages,
  CommCtrl, ImgList,
  THThemeCore,
  THDrawUtils, THButtons;

{ puts the theme's colours on a form: the forms are designed with the light
  theme's values, and each of those values stands for a role of the theme;
  the designed values are kept, so a form can be themed again after a switch }
procedure ApplyTheme(AForm: TCustomForm);

{ the parts windows draws itself (title bar, scroll bars, lists, fields) in
  the current theme; for a form that has just got its window }
procedure ApplyWindowTheme(AForm: TCustomForm);

{ after a switch: the parts windows draws itself on a form with a window,
  both ways: dark after a switch to dark, light again after a switch back
  (WasDark); nothing while light was all there was }
procedure RethemeWindow(AForm: TCustomForm; Dark, WasDark: Boolean);

{ a form without a theme store (the dialogs of scripts: their colours are
  system colours, which the theme engine answers) follows a switch: the
  parts windows draws (RethemeWindow), then it is painted anew }
procedure FollowThemeSwitch(AForm: TCustomForm; Dark, WasDark: Boolean);

type
  { a switch reached AForm, after the theme's colours were put on all forms;
    true: AForm took it (it was told, it is painted anew) }
  TTHFormThemeHook = function(AForm: TCustomForm): Boolean;

var
  { set by THThemedForm: TTHThemedForm.ThemeChanged }
  FormThemeHook: TTHFormThemeHook = nil;

{ the forms follow a switch of the design, in three passes and in this order
  (the one listener of the forms gives it all forms of Screen):
  1. every form with a theme store: ApplyTheme, then RethemeWindow;
  2. every form: FormThemeHook (TTHThemedForm.ThemeChanged, also on a form
     without a store, e.g. the main form at the start); it sees the colours
     of pass 1 on all forms, and the main form tells the modules here;
  3. every form of pass 1 or 2 with a window: painted anew once.
  a form freed meanwhile (no longer in Screen) is left out. the dock
  manager (THDocking) registers its listener later, so it runs after these
  passes and sets the colours of its panels last }
procedure ThemeForms(const Forms: array of TCustomForm; Dark, WasDark: Boolean);

implementation

uses
  IntfGraphics, FPImage, TypInfo, ToolWin, Math, WSControls, THMenuPainter, THDarkMode;

type
  { the designed colours of one control }
  TTHThemeEntry = record
    Ctl: TControl;
    Color, FontColor, PenColor, BrushColor: TColor;
    Edges: TEdgeBorders; // of a tool bar
  end;

  { keeps the designed colours of the controls of a form, so that the form
    can be themed again; owned by the form }
  TTHThemeStore = class(TComponent)
  private
    FItems: array of TTHThemeEntry;
    FCount: Integer;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    function Entry(C: TControl): Integer;
  end;

function TTHThemeStore.Entry(C: TControl): Integer;
begin
  for Result := 0 to Pred(FCount) do
    if FItems[Result].Ctl = C then
      Exit;
  if FCount = Length(FItems) then
    SetLength(FItems, FCount * 2 + 16);
  Result := FCount;
  Inc(FCount);
  FItems[Result].Ctl := C;
  FItems[Result].Color := C.Color;
  FItems[Result].FontColor := C.Font.Color;
  if C is TShape then
  begin
    FItems[Result].PenColor := TShape(C).Pen.Color;
    FItems[Result].BrushColor := TShape(C).Brush.Color;
  end;
  if C is TToolBar then
    FItems[Result].Edges := TToolBar(C).EdgeBorders;
  C.FreeNotification(Self);
end;

procedure TTHThemeStore.Notification(AComponent: TComponent; Operation: TOperation);
var
  i: Integer;
begin
  inherited Notification(AComponent, Operation);
  if Operation <> opRemove then
    Exit;
  for i := 0 to Pred(FCount) do
    if FItems[i].Ctl = AComponent then
    begin
      FItems[i] := FItems[Pred(FCount)];
      Dec(FCount);
      Exit;
    end;
end;

{ a published Parent... property set to true }
function FollowsParent(C: TControl; const PropName: string): Boolean;
begin
  Result := IsPublishedProp(C, PropName) and (GetOrdProp(C, PropName) <> 0);
end;

{ the controls whose own background is the theme's: panels, boxes, fields
  and lists; other windowed controls take the parent's }
function HasThemedBack(C: TControl): Boolean;
begin
  Result := not (C is TWinControl) or (C is TCustomPanel) or (C is TScrollingWinControl)
    or (C is TCustomEdit) or (C is TCustomComboBox) or (C is TCustomListView)
    or (C is TCustomListBox);
end;

type
  { draws the buttons of tool bars in the dark theme: the lcl draws their hover
    and pressed states in the light style }
  TTHToolBarPainter = class
    procedure PaintButton(Sender: TToolButton; State: Integer);
  end;

var
  ToolBarPainter: TTHToolBarPainter = nil;

{ a tool button in the dark theme: flat, a rounded field while hot, pressed
  or checked (state: 2 hot, 3 pressed, 5 checked, 6 hot and checked) }
procedure TTHToolBarPainter.PaintButton(Sender: TToolButton; State: Integer);
var
  C: TCanvas;
  R: TRect;
  IL: TCustomImageList;
  TB: TToolBar;
  x: Integer;
begin
  C := Sender.Canvas;
  R := Sender.ClientRect;
  C.Brush.Color := THTheme.Window;
  C.FillRect(R);
  if Sender.Style in [tbsSeparator, tbsDivider] then
  begin
    C.Pen.Color := THTheme.Line;
    x := (R.Left + R.Right) div 2;
    C.Line(x, R.Top + 4, x, R.Bottom - 4);
    Exit;
  end;
  if Sender.Enabled and (State in [2, 3, 5, 6]) then
  begin
    case State of
      3: C.Brush.Color := THTheme.SubDown;
      5: C.Brush.Color := THTheme.SubFill;
    else
      C.Brush.Color := THTheme.SubHot;
    end;
    C.Pen.Color := C.Brush.Color;
    C.RoundRect(R.Left + 1, R.Top + 1, R.Right - 1, R.Bottom - 1, 6, 6);
  end;
  if not (Sender.Parent is TToolBar) then
    Exit;
  TB := TToolBar(Sender.Parent);
  if Sender.Enabled or (TB.DisabledImages = nil) then
    IL := TB.Images
  else
    IL := TB.DisabledImages;
  if (IL <> nil) and (Sender.ImageIndex >= 0) and (Sender.ImageIndex < IL.Count) then
    IL.Draw(C, (R.Left + R.Right - IL.Width) div 2, (R.Top + R.Bottom - IL.Height) div 2,
      Sender.ImageIndex, True);
end;

procedure ThemeToolBar(TB: TToolBar; const Designed: TEdgeBorders);
var
  M: TMethod;
begin
  if ToolBarPainter = nil then
    ToolBarPainter := TTHToolBarPainter.Create;
  M := TMethod(TB.OnPaintButton);
  if THThemeDark then
  begin
    // the edges of the light style are white lines in the dark theme
    TB.EdgeBorders := [];
    if M.Code = nil then
      TB.OnPaintButton := ToolBarPainter.PaintButton;
  end
  else
  begin
    TB.EdgeBorders := Designed;
    if M.Data = Pointer(ToolBarPainter) then
      TB.OnPaintButton := nil;
  end;
  TB.Invalidate;
end;

procedure ApplyThemeTo(C: TControl; Store: TTHThemeStore);
var
  i: Integer;
  T: TColor;
begin
  // a control with its own colour set (the hex view) is themed by its owner
  if IsPublishedProp(C, 'Colors') then
    Exit;
  i := Store.Entry(C);
  if C is TToolBar then
    ThemeToolBar(TToolBar(C), Store.FItems[i].Edges);
  // the footer takes the theme colour when it is created; a form created
  // before the theme was known keeps the wrong one
  if C is TTHFooter then
    TTHFooter(C).Color := THTheme.Footer
  else if C is TShape then
  begin
    TShape(C).Pen.Color := ThemeColor(Store.FItems[i].PenColor, False);
    TShape(C).Brush.Color := ThemeColor(Store.FItems[i].BrushColor, False);
  end
  else if HasThemedBack(C) and not FollowsParent(C, 'ParentColor') then
  begin
    T := ThemeColor(Store.FItems[i].Color, False);
    // fields and lists with the default colour are white in windows
    if THThemeDark and (Store.FItems[i].Color = clDefault) and ((C is TCustomEdit)
      or (C is TCustomComboBox) or (C is TCustomListView) or (C is TCustomListBox)) then
      T := THTheme.Surface;
    if T <> C.Color then
      C.Color := T;
  end;
  // only where it changes: setting the font would end ParentFont
  if not FollowsParent(C, 'ParentFont') then
  begin
    T := ThemeColor(Store.FItems[i].FontColor, True);
    if T <> C.Font.Color then
      C.Font.Color := T;
  end;
  // a system colour reaches a native control as its value at the time it was
  // set (the text colour of a list): after a switch it is given anew
  if (C is TWinControl) and TWinControl(C).HandleAllocated then
  begin
    TWSWinControlClass(TWinControl(C).WidgetSetClass).SetColor(TWinControl(C));
    TWSWinControlClass(TWinControl(C).WidgetSetClass).SetFont(TWinControl(C), C.Font);
  end;
  if C is TWinControl then
    for i := 0 to Pred(TWinControl(C).ControlCount) do
      ApplyThemeTo(TWinControl(C).Controls[i], Store);
end;

const
  THEME_STORE_NAME = 'THThemeStore';

procedure ApplyTheme(AForm: TCustomForm);
var
  Store: TComponent;
begin
  Store := AForm.FindComponent(THEME_STORE_NAME);
  if not (Store is TTHThemeStore) then
  begin
    Store := TTHThemeStore.Create(AForm);
    Store.Name := THEME_STORE_NAME;
  end;
  ApplyThemeTo(AForm, TTHThemeStore(Store));
  ThemeMenus(AForm);
end;

procedure ApplyWindowTheme(AForm: TCustomForm);
begin
  if THThemeDark and AForm.HandleAllocated then
    SetWindowTreeDark(AForm.Handle, True);
end;

procedure RethemeWindow(AForm: TCustomForm; Dark, WasDark: Boolean);
begin
  if AForm.HandleAllocated and (Dark or WasDark) then
    SetWindowTreeDark(AForm.Handle, Dark);
end;

{ the whole form with its frame and all its children, painted in its turn }
procedure RedrawForm(AForm: TCustomForm);
begin
  if AForm.HandleAllocated then
    RedrawWindow(AForm.Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_ALLCHILDREN);
end;

procedure FollowThemeSwitch(AForm: TCustomForm; Dark, WasDark: Boolean);
begin
  RethemeWindow(AForm, Dark, WasDark);
  RedrawForm(AForm);
end;

{ the form still exists: a form told of the switch may free others }
function FormAlive(AForm: TCustomForm): Boolean;
begin
  Result := Screen.CustomFormIndex(AForm) >= 0;
end;

procedure ThemeForms(const Forms: array of TCustomForm; Dark, WasDark: Boolean);
var
  i: Integer;
  F: TCustomForm;
  Touched: array of Boolean;
begin
  SetLength(Touched, Length(Forms));
  // 1. the theme's colours on the controls, the parts windows draws
  for i := 0 to High(Forms) do
  begin
    F := Forms[i];
    if not FormAlive(F) or not (F.FindComponent(THEME_STORE_NAME) is TTHThemeStore) then
      Continue;
    ApplyTheme(F);
    RethemeWindow(F, Dark, WasDark);
    Touched[i] := True;
  end;
  // 2. the colours the forms keep elsewhere
  if Assigned(FormThemeHook) then
    for i := 0 to High(Forms) do
      if FormAlive(Forms[i]) and FormThemeHook(Forms[i]) then
        Touched[i] := True;
  // 3. painted anew, once
  for i := 0 to High(Forms) do
    if Touched[i] and FormAlive(Forms[i]) then
      RedrawForm(Forms[i]);
end;

{ the one listener of the forms of this module: all forms of Screen as they
  are now (the list may change while the forms are told) }
procedure ThemeFormsListener(Dark, WasDark: Boolean);
var
  Forms: array of TCustomForm;
  i: Integer;
begin
  SetLength(Forms, Screen.CustomFormCount);
  for i := 0 to High(Forms) do
    Forms[i] := Screen.CustomForms[i];
  ThemeForms(Forms, Dark, WasDark);
end;

initialization
  AddThemeListener(ThemeFormsListener);

finalization
  FreeAndNil(ToolBarPainter);

end.
