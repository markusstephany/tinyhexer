{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: the list view and the status bar in the design of the program }

unit THLists;

{$MODE DELPHI}

interface

uses
  Windows, Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, StdCtrls, ComCtrls, LCLType, LMessages,
  CommCtrl, ImgList, Dialogs,
  THThemeCore,
  THDrawUtils;

type

  { a list view in the explorer look: rounded hover and selection, flat
    header; set each time the window is made, as the lcl may make it again }
  { paints over the text of a visible row after windows drew it; ARect is
    the place of the text }
  TTHPaintItemEvent = procedure(Sender: TObject; Index: Integer;
    const ARect: TRect) of object;

  { a row that warns; Column: the one with the reason }
  TTHWarnRowEvent = procedure(Sender: TObject; Index: Integer; var Warn: Boolean;
    var Column: Integer) of object;

  TTHListView = class(ComCtrls.TListView)
  private
    FRowImages: HIMAGELIST;
    FIcons: TCustomImageList;
    FOnPaintItem: TTHPaintItemEvent;
    FOnWarnRow: TTHWarnRowEvent;
    FShared: array of Boolean; // the columns, see ShareWidth
    FSharedWidth: Integer;
    procedure ShareWidth;
    procedure SetIcons(Value: TCustomImageList);
    procedure UpdateRowImages;
    procedure FitSingleColumn;
    procedure PaintWarnRow(Index: Integer; Item: ComCtrls.TListItem);
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure Resize; override;
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    function IsCustomDrawn(ATarget: TCustomDrawTarget; AStage: TCustomDrawStage): Boolean; override;
    function CustomDraw(const ARect: TRect; AStage: TCustomDrawStage): Boolean; override;
  public
    destructor Destroy; override;
  published
    { the small icons, drawn centred in the taller rows; SmallImages from a
      form are taken over, as windows draws those at the top of a row }
    property Icons: TCustomImageList read FIcons write SetIcons;
    { own content of a row (e.g. a color sample); the selection stays the
      one of windows }
    property OnPaintItem: TTHPaintItemEvent read FOnPaintItem write FOnPaintItem;
    { rows on the warning ground of the design; the text of one column is in the
      warning colour, a WARNING_SIGN in front of it larger }
    property OnWarnRow: TTHWarnRowEvent read FOnWarnRow write FOnWarnRow;
  end;

  { a flat status bar in the footer colour: the panels have no sunken frame,
    thin lines part them }
  TTHStatusBar = class(TStatusBar)
  private
    FProgress: Integer;
    procedure SetProgress(Value: Integer);
    function ProgressRect: TRect;
    procedure PaintProgress(DC: HDC);
    function PanelMessage(var Message: TLMessage): Boolean;
    procedure THThemeChanged(var Message: TLMessage); message WM_THEMECHANGED;
  protected
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure CreateWnd; override;
    procedure WndProc(var Message: TLMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    { all panels drawn by the bar itself, without bevel }
    procedure FlattenPanels;
    { a flat progress bar at the right end, 0..100; -1 hides it. A click on
      it hides it too }
    property Progress: Integer read FProgress write SetProgress;
  end;

const
  // in front of a text
  WARNING_SIGN = #$E2#$9A#$A0' ';

{ the inner ring of the frame of a list (with a client edge): the colour of
  the list; clDefault is the window colour (a canvas or ColorToRGB would make
  it black) }
function ListFrameInnerColor(Ctl: TWinControl): COLORREF;

implementation

uses
  THCallbacks, THDarkMode, THGdi,
  IntfGraphics, FPImage, TypInfo, ToolWin, Math;

{ TTHListView }

const
  LV_ROW_HEIGHT = 26;
  LV_ICON_MARGIN = 4;
  LV_CHECK_SIZE = 14;
  LV_CHECK_MARGIN = 10;

const
  LVM_SETIMAGELIST = $1003;
  LVSIL_STATE = 2;

procedure TTHListView.UpdateRowImages;
var
  Old, Mine: HIMAGELIST;
  W: Integer;

  // windows goes on to the next image with a click and starts again after
  // the last one: without two of them a check box does not change
  procedure AddEmpty;
  var
    Bits: array of Byte;
    Image, Mask: HBITMAP;
  begin
    SetLength(Bits, (W * 2 + 15) div 16 * 2 * LV_ROW_HEIGHT);
    FillChar(Bits[0], Length(Bits), $FF);
    Mask := CreateBitmap(W * 2, LV_ROW_HEIGHT, 1, 1, @Bits[0]);
    FillChar(Bits[0], Length(Bits), 0);
    Image := CreateBitmap(W * 2, LV_ROW_HEIGHT, 1, 1, @Bits[0]);
    ImageList_Add(FRowImages, Image, Mask);
    DeleteObject(Image);
    DeleteObject(Mask);
  end;

begin
  // the list view takes its row height from its image lists: an empty state
  // image list gives taller rows; with icons it is as wide as an icon, and
  // the icon or the check box is painted into that place (CustomDraw)
  if not HandleAllocated then
    Exit;
  if Checkboxes then
    W := LV_CHECK_SIZE + LV_CHECK_MARGIN
  else if FIcons <> nil then
    W := FIcons.Width + LV_ICON_MARGIN
  else
    W := 1;
  Mine := FRowImages;
  FRowImages := ImageList_Create(W, LV_ROW_HEIGHT, ILC_COLOR32 or ILC_MASK, 0, 0);
  if Checkboxes then
    AddEmpty;
  Old := HIMAGELIST(SendMessage(Handle, LVM_SETIMAGELIST, LVSIL_STATE, LPARAM(FRowImages)));
  // with check boxes windows makes and frees this list itself, also with a
  // switch of the design: Mine may be gone, only the returned one is valid
  if Checkboxes then
    Mine := Old;
  if Mine <> 0 then
    ImageList_Destroy(Mine);
end;

function ListFrameInnerColor(Ctl: TWinControl): COLORREF;
begin
  if Ctl.Color = clDefault then
    Result := GetSysColor(COLOR_WINDOW)
  else
    Result := ColorToRGB(Ctl.Color);
end;

{ the frame of a list: windows paints it light in the dark mode, and in the
  light design in the frame colour of windows; in both a thin line in the
  colour of the other frames, the inner ring in the list colour. the corner
  between the scroll bars stays windows' (the dark explorer style) }
procedure PaintListFrame(Ctl: TWinControl);
begin
  if Ctl.HandleAllocated then
    PaintWindowFrame(Ctl.Handle, ColorToRGB(THTheme.BtnBorder), ListFrameInnerColor(Ctl),
      CLR_INVALID);
end;

const
  // its own id, apart from the dark frame of the theme engine ($4D46)
  LIST_FRAME_SUBCLASS_ID = $4D56; // 'MV'

{ the list view paints its frame in its own window procedure, past the lcl:
  painted over right after it }
function ListFrameProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    if Msg = WM_NCPAINT then
      Result := PaintNcInside(Wnd, WP, LP)
    else
      Result := DefSubclassProc(Wnd, Msg, WP, LP);
    // windows has made its own check boxes again, with low rows
    if (Msg = WM_THEMECHANGED) and (TObject(Ref) is TTHListView) and TTHListView(Ref).Checkboxes then
      TTHListView(Ref).UpdateRowImages;
    if (Msg = WM_NCPAINT) or (Msg = WM_THEMECHANGED) or (Msg = WM_PAINT) then
      PaintListFrame(TWinControl(Ref))
    else if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, @ListFrameProc, Id);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

// takes the list back before windows may free it with the window
procedure TTHListView.DestroyWnd;
var
  Rows: HIMAGELIST;
begin
  Rows := HIMAGELIST(SendMessage(Handle, LVM_SETIMAGELIST, LVSIL_STATE, 0));
  if Rows <> 0 then
    ImageList_Destroy(Rows);
  FRowImages := 0;
  inherited DestroyWnd;
end;

procedure TTHListView.CreateWnd;
begin
  inherited CreateWnd;
  SetWindowSubclass(Handle, @ListFrameProc, LIST_FRAME_SUBCLASS_ID, DWORD_PTR(Self));
  UpdateRowImages;
  FitSingleColumn;
  FSharedWidth := 0;
  ShareWidth;
end;

procedure TTHListView.FitSingleColumn;
var
  W: Integer;
  R: TRect;
begin
  // a plain list (one column, no header) is as wide as the list: long
  // entries end in an ellipsis instead of a horizontal scroll bar
  if (ViewStyle <> vsReport) or ShowColumnHeaders or (Columns.Count <> 1) or
    not HandleAllocated then
    Exit;
  // the client area of the window now, without a vertical scroll bar that
  // appeared after the last resize
  Windows.GetClientRect(Handle, R);
  W := R.Right - R.Left;
  // the list view counts the state image place (UpdateRowImages) on top of
  // the column width when it sizes its scroll range
  if FIcons <> nil then
    Dec(W, FIcons.Width + LV_ICON_MARGIN)
  else
    Dec(W, 1);
  if W < 20 then
    Exit;
  Columns[0].AutoSize := False;
  if Columns[0].Width <> W then
    Columns[0].Width := W
  else if GetWindowLong(Handle, GWL_STYLE) and WS_HSCROLL <> 0 then
  begin
    // the scroll range is from before the last change; the list view only
    // computes it again when the width really changes
    ListView_SetColumnWidth(Handle, 0, W - 1);
    ListView_SetColumnWidth(Handle, 0, W);
  end;
end;

{ columns with AutoSize in the form share the free width equally, like in the
  vcl; in the lcl AutoSize means as wide as the content. only when the list gets
  another width: in between the user may change them }
procedure TTHListView.ShareWidth;
var
  i, n, Rest, W: Integer;
  R: TRect;

  // the scroll range is from before the columns fitted, see FitSingleColumn
  procedure RemoveScrollBar;
  var
    i, Last, Sum: Integer;
  begin
    if GetWindowLong(Handle, GWL_STYLE) and WS_HSCROLL = 0 then
      Exit;
    Last := 0;
    Sum := 0;
    for i := 0 to Columns.Count - 1 do
    begin
      Inc(Sum, Columns[i].Width);
      if (i <= High(FShared)) and FShared[i] then
        Last := i;
    end;
    // the user may have made them wider
    if Sum > R.Right then
      Exit;
    W := Columns[Last].Width;
    ListView_SetColumnWidth(Handle, Last, W - 1);
    ListView_SetColumnWidth(Handle, Last, W);
  end;

begin
  if (FShared = nil) or not HandleAllocated then
    Exit;
  // ClientWidth may be the one before a scroll bar appeared
  Windows.GetClientRect(Handle, R);
  if R.Right = FSharedWidth then
  begin
    RemoveScrollBar;
    Exit;
  end;
  FSharedWidth := R.Right;
  Rest := FSharedWidth;
  n := 0;
  for i := 0 to Columns.Count - 1 do
    if (i <= High(FShared)) and FShared[i] then
      Inc(n)
    else
      Dec(Rest, Columns[i].Width);
  if (n = 0) or (Rest <= 0) then
    Exit;
  for i := 0 to Min(High(FShared), Columns.Count - 1) do
    if FShared[i] then
    begin
      W := (Rest + n - 1) div n;
      Columns[i].Width := W;
      Dec(Rest, W);
      Dec(n);
    end;
end;

procedure TTHListView.Resize;
begin
  inherited Resize;
  FitSingleColumn;
  ShareWidth;
end;

procedure TTHListView.Loaded;
var
  i: Integer;
begin
  inherited Loaded;
  if SmallImages <> nil then
  begin
    Icons := SmallImages;
    SmallImages := nil;
  end;
  // a plain list has its own way, see FitSingleColumn
  if ShowColumnHeaders or (Columns.Count > 1) then
    for i := 0 to Columns.Count - 1 do
      if Columns[i].AutoSize then
      begin
        Columns[i].AutoSize := False;
        SetLength(FShared, Columns.Count);
        FShared[i] := True;
      end;
  ShareWidth;
end;

procedure TTHListView.SetIcons(Value: TCustomImageList);
begin
  if FIcons = Value then
    Exit;
  if FIcons <> nil then
    FIcons.RemoveFreeNotification(Self);
  FIcons := Value;
  if FIcons <> nil then
    FIcons.FreeNotification(Self);
  UpdateRowImages;
  Invalidate;
end;

procedure TTHListView.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FIcons) then
    FIcons := nil;
end;

function TTHListView.IsCustomDrawn(ATarget: TCustomDrawTarget;
  AStage: TCustomDrawStage): Boolean;
begin
  Result := inherited IsCustomDrawn(ATarget, AStage);
  if (not Result) and ((FIcons <> nil) or Assigned(FOnPaintItem) or
    Assigned(FOnWarnRow) or Checkboxes or ((Columns.Count = 1) and not ShowColumnHeaders)) then
    // no item prepaint: there the lcl would set the text colours of every
    // item and spoil the themed selection; the icons are painted once after
    // the whole list (the lcl asks for that post paint on dtItem/cdPostPaint)
    Result := ((ATarget = dtControl) and (AStage in [cdPrePaint, cdPostPaint])) or
      ((ATarget = dtItem) and (AStage = cdPostPaint));
end;

{ over what windows drew, like the icons }
procedure TTHListView.PaintWarnRow(Index: Integer; Item: ComCtrls.TListItem);
const
  // as windows
  CAPTION_PAD = 2;
  TEXT_PAD = 6;
var
  Warn: Boolean;
  Reason, i, Size: Integer;
  R: TRect;
  S: string;
  W: UnicodeString;
  Back: COLORREF;

  procedure Put(const AText: UnicodeString);
  begin
    DrawTextW(Canvas.Handle, PWideChar(AText), Length(AText), R, DT_LEFT or DT_VCENTER or
      DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  end;

begin
  Warn := False;
  Reason := -1;
  FOnWarnRow(Self, Index, Warn, Reason);
  if not Warn then
    Exit;
  Back := ColorToRGB(THTheme.WarnBack);
  if Item.Selected then
    Back := BlendRgb(Back, ColorToRGB(THTheme.WarnSymbol), 0.12);
  R := Item.DisplayRect(drBounds);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor(Back);
  Canvas.FillRect(R);
  Canvas.Brush.Style := bsClear;
  for i := 0 to Columns.Count - 1 do
  begin
    if i = 0 then
    begin
      R := Item.DisplayRect(drLabel);
      Inc(R.Left, CAPTION_PAD - TEXT_PAD);
      S := Item.Caption;
    end
    else
    begin
      R := Item.DisplayRectSubItem(i, drLabel);
      if i <= Item.SubItems.Count then
        S := Item.SubItems[i - 1]
      else
        S := '';
    end;
    Inc(R.Left, TEXT_PAD);
    Dec(R.Right, TEXT_PAD);
    if R.Right <= R.Left then
      Continue;
    Canvas.Font.Assign(Font);
    Canvas.Font.Color := THTheme.Text;
    if i = Reason then
    begin
      Canvas.Font.Color := THTheme.WarnSymbol;
      if Copy(S, 1, Length(WARNING_SIGN)) = WARNING_SIGN then
      begin
        System.Delete(S, 1, Length(WARNING_SIGN));
        Size := GetFontData(Font.Reference.Handle).Height;
        Canvas.Font.Height := MulDiv(Size, 3, 2);
        W := UTF8Decode(Trim(WARNING_SIGN));
        Put(W);
        Inc(R.Left, Canvas.TextWidth(Trim(WARNING_SIGN)) + TEXT_PAD);
        Canvas.Font.Height := Size;
      end;
    end;
    Put(UTF8Decode(S));
  end;
end;

function TTHListView.CustomDraw(const ARect: TRect; AStage: TCustomDrawStage): Boolean;
var
  i, Last: Integer;
  R: TRect;
  It: ComCtrls.TListItem;
begin
  Result := inherited CustomDraw(ARect, AStage);
  if AStage in [cdPrePaint, cdPostPaint] then
  begin
    FitSingleColumn;
    ShareWidth;
  end;
  if (AStage <> cdPostPaint) or ((FIcons = nil) and not Assigned(FOnPaintItem) and
    not Assigned(FOnWarnRow) and not Checkboxes) or
    (Items.Count = 0) then
    Exit;
  i := ListView_GetTopIndex(Handle);
  if i < 0 then
    i := 0;
  Last := i + ListView_GetCountPerPage(Handle) + 1;
  if Last > Items.Count - 1 then
    Last := Items.Count - 1;
  for i := i to Last do
  begin
    It := ComCtrls.TListItems(inherited Items)[i];
    if Assigned(FOnWarnRow) then
      PaintWarnRow(i, It);
    if Assigned(FOnPaintItem) then
      FOnPaintItem(Self, i, It.DisplayRect(drLabel));
    if Checkboxes then
    begin
      R := It.DisplayRect(drBounds);
      DrawCheckBox(Canvas, Bounds(R.Left + LV_CHECK_MARGIN div 2,
        R.Top + (R.Bottom - R.Top - LV_CHECK_SIZE) div 2, LV_CHECK_SIZE, LV_CHECK_SIZE), It.Checked);
      Continue;
    end;
    if (FIcons = nil) or (It.ImageIndex < 0) or (It.ImageIndex >= FIcons.Count) then
      Continue;
    R := It.DisplayRect(drBounds);
    FIcons.Draw(Canvas, R.Left + LV_ICON_MARGIN div 2,
      R.Top + (R.Bottom - R.Top - FIcons.Height) div 2, It.ImageIndex);
  end;
end;

destructor TTHListView.Destroy;
begin
  inherited Destroy;
  if FRowImages <> 0 then
    ImageList_Destroy(FRowImages);
end;

{ TTHStatusBar }

constructor TTHStatusBar.Create(AOwner: TComponent);
begin
  FProgress := -1;
  inherited Create(AOwner);
  Height := 26;
end;

const
  STATUS_ERASE_SUBCLASS_ID = 1;

{ the window procedure of the lcl for status bars fills the background with the
  light visual style (tsStatusRoot) before it asks the control: the bar flashed.
  WM_PAINT draws the whole bar, so nothing is erased }
function StatusEraseProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    if Msg = WM_ERASEBKGND then
      Exit(1);
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, @StatusEraseProc, Id);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure TTHStatusBar.CreateWnd;
const
  SB_SETBKCOLOR = $2001;
begin
  inherited CreateWnd;
  SetWindowSubclass(Handle, @StatusEraseProc, STATUS_ERASE_SUBCLASS_ID, 0);
  // without the visual style the bar takes its own background colour
  SetWindowTheme(Handle, ' ', ' ');
  SendMessage(Handle, SB_SETBKCOLOR, 0, LPARAM(ColorToRGB(THTheme.Footer)));
end;

procedure TTHStatusBar.THThemeChanged(var Message: TLMessage);
const
  SB_SETBKCOLOR = $2001;
begin
  if HandleAllocated then
    SendMessage(Handle, SB_SETBKCOLOR, 0, LPARAM(ColorToRGB(THTheme.Footer)));
  Invalidate;
end;

procedure TTHStatusBar.FlattenPanels;
var
  i: Integer;
begin
  for i := 0 to Panels.Count - 1 do
  begin
    Panels[i].Bevel := pbNone;
  end;
end;

const
  PROGRESS_WIDTH = 100;

function TTHStatusBar.ProgressRect: TRect;
begin
  Result := Classes.Rect(ClientWidth - PROGRESS_WIDTH - 8, 7, ClientWidth - 8,
    ClientHeight - 6);
end;

procedure TTHStatusBar.SetProgress(Value: Integer);
var
  R: TRect;
begin
  if Value > 100 then
    Value := 100;
  if Value < -1 then
    Value := -1;
  if Value = FProgress then
    Exit;
  FProgress := Value;
  if HandleAllocated then
  begin
    R := ProgressRect;
    InflateRect(R, 2, 2);
    Windows.InvalidateRect(Handle, @R, False);
  end;
end;

procedure TTHStatusBar.PaintProgress(DC: HDC);
begin
  if FProgress >= 0 then
    DrawProgressBar(Canvas, ProgressRect, FProgress / 100, THTheme.Footer);
end;

procedure TTHStatusBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  R: TRect;
begin
  R := ProgressRect;
  InflateRect(R, 4, 6);
  if (Button = mbLeft) and (FProgress >= 0) and PtInRect(R, Classes.Point(X, Y)) then
    Progress := -1;
  inherited MouseDown(Button, Shift, X, Y);
end;

{ the texts and widths of the panels stay here, the status bar of windows never
  gets them: it paints a new text at once, outside WM_PAINT and in the light
  system colours, and WM_SETREDRAW around it lets the whole bar flash, as it
  takes WS_VISIBLE away for the time. screen readers and ui automation ask the
  window for texts and parts, so these questions are answered here }
function TTHStatusBar.PanelMessage(var Message: TLMessage): Boolean;
var
  i, n: Integer;
  X: LongInt;
  U: UnicodeString;
  A: RawByteString;
begin
  Result := True;
  // the panel; SB_SETTEXT has the way to draw in the high byte
  n := Message.WParam and $FF;
  case Message.Msg of
    SB_SETTEXTA, SB_SETTEXTW, SB_SETPARTS:
      begin
        Windows.InvalidateRect(Handle, nil, False);
        Message.Result := 1;
      end;
    SB_GETPARTS:
      begin
        // WParam: how many right edges fit into the array
        X := 0;
        if Message.LParam <> 0 then
          for i := 0 to Min(Integer(Message.WParam), Panels.Count) - 1 do
          begin
            Inc(X, Panels[i].Width);
            PLongInt(Message.LParam)[i] := X;
          end;
        Message.Result := Panels.Count;
      end;
    SB_GETRECT:
      begin
        Message.Result := 0;
        if (n >= Panels.Count) or (Message.LParam = 0) then
          Exit;
        X := 0;
        for i := 0 to n - 1 do
          Inc(X, Panels[i].Width);
        PRect(Message.LParam)^ := Classes.Rect(X, 1, X + Panels[n].Width, ClientHeight);
        Message.Result := 1;
      end;
    SB_GETTEXTLENGTHA, SB_GETTEXTLENGTHW, SB_GETTEXTA, SB_GETTEXTW:
      begin
        U := '';
        if n < Panels.Count then
          U := UTF8Decode(Panels[n].Text);
        if (Message.Msg = SB_GETTEXTLENGTHW) or (Message.Msg = SB_GETTEXTW) then
        begin
          Message.Result := Length(U);
          if (Message.Msg = SB_GETTEXTW) and (Message.LParam <> 0) then
            Move(PWideChar(U)^, PWideChar(Message.LParam)^, (Length(U) + 1) * SizeOf(WideChar));
        end
        else
        begin
          A := UTF8Encode(U);
          SetCodePage(A, Windows.GetACP);
          Message.Result := Length(A);
          if (Message.Msg = SB_GETTEXTA) and (Message.LParam <> 0) then
            Move(PAnsiChar(A)^, PAnsiChar(Message.LParam)^, Length(A) + 1);
        end;
      end;
  else
    Result := False;
  end;
end;

{ windows draws a 3d edge above the bar and between the panels: the whole bar
  is painted here instead, empty panels stay invisible }
procedure TTHStatusBar.WndProc(var Message: TLMessage);
var
  PS: Windows.TPaintStruct;
  DC: HDC;
  i, X: Integer;
  R: TRect;
  W: WideString;
  Fnt: HGDIOBJ;
begin
  if HandleAllocated and PanelMessage(Message) then
    Exit;
  // a control on the bar (the progress) asks the bar for its background
  // (DrawThemeParentBackground): the bar paints itself into the given dc,
  // not the status bar of windows in the light colours
  if (Message.Msg = WM_PRINTCLIENT) and HandleAllocated and (Message.WParam <> 0) then
    Message.Msg := LM_PAINT;
  if (Message.Msg = LM_PAINT) and HandleAllocated then
  begin
    // the lcl may have begun the painting already and passes its dc
    if Message.WParam <> 0 then
      DC := HDC(Message.WParam)
    else
      DC := BeginPaint(Handle, PS);
    try
      Canvas.Handle := DC;
      try
        Canvas.Brush.Color := THTheme.Footer;
        Canvas.FillRect(ClientRect);
        Canvas.Pen.Color := THTheme.FooterLine;
        Canvas.MoveTo(0, 0);
        Canvas.LineTo(ClientWidth, 0);
        X := 0;
        Fnt := SelectObject(DC, Font.Reference.Handle);
        SetBkMode(DC, TRANSPARENT);
        SetTextColor(DC, ColorToRGB(THTheme.Text));
        for i := 0 to Panels.Count - 1 do
        begin
          R := Classes.Rect(X, 1, X + Panels[i].Width, ClientHeight);
          Inc(X, Panels[i].Width);
          if (Panels[i].Width <= 0) or (Trim(Panels[i].Text) = '') then
            Continue;
          W := UTF8Decode(Panels[i].Text);
          Inc(R.Left, 8);
          DrawTextW(DC, PWideChar(W), Length(W), R, DT_LEFT or DT_VCENTER or
            DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
          // a thin line at the right edge parts the panels
          Canvas.Pen.Color := THTheme.FooterLine;
          Canvas.MoveTo(X - 1, 6);
          Canvas.LineTo(X - 1, ClientHeight - 5);
        end;
        SelectObject(DC, Fnt);
        PaintProgress(DC);
      finally
        Canvas.Handle := 0;
      end;
    finally
      if Message.WParam = 0 then
        EndPaint(Handle, PS);
    end;
    Message.Result := 0;
    Exit;
  end;
  inherited WndProc(Message);
  // a larger window: the new part of the bar is shown unpainted until the
  // bar's turn to paint comes, after the docked tool windows had theirs;
  // the bar paints itself at once instead
  if (Message.Msg = LM_SIZE) and HandleAllocated and IsWindowVisible(Handle) then
    Windows.RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_UPDATENOW or RDW_NOERASE);
end;

initialization
  RegisterClasses([TTHListView, TTHStatusBar]);

end.
