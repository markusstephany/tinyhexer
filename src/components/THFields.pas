{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: the input fields in the design of the program: combo box, edit,
  memo, up/down }

unit THFields;

{$MODE DELPHI}

interface

uses
  Windows, Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, StdCtrls, ComCtrls, LCLType, LMessages,
  CommCtrl, ImgList, Dialogs,
  THThemeCore,
  THDrawUtils;

type
  { a combo box whose closed state is drawn in the windows 11 style: rounded,
    flat, a chevron, an accent line at the bottom when focused. Only the
    drop-down list style is drawn; the opened list stays the native one. }
  TTHComboBox = class(StdCtrls.TComboBox)
  private
    FHot: Boolean;
    // only a list, without an edit
    function ListStyle: Boolean;
    procedure PaintClosed(DC: HDC);
    procedure CMMouseEnter(var Message: TLMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TLMessage); message CM_MOUSELEAVE;
  protected
    procedure CreateWnd; override;
    procedure WndProc(var Message: TLMessage); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  end;

  { a list with headings that cannot be chosen; the items below them are indented.
    the open list is as wide as its longest item }
  TTHGroupComboBox = class(TTHComboBox)
  private
    FBefore: Integer;      // the item chosen before
    FByKey: Boolean;       // windows works on a key or the wheel
    function IndentOf(Index: Integer): Integer;
  protected
    procedure CreateWnd; override;
    procedure DropDown; override;
    procedure Select; override;
    procedure DrawItem(Index: Integer; ARect: TRect; State: TOwnerDrawState); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure AddHeading(const S: string);
    function IsHeading(Index: Integer): Boolean;
  end;

  { an edit field with the windows 11 frame: rounded, a darker line at the
    bottom, an accent line when focused. The frame is drawn in the non-client
    area, the text area stays the native edit. }
  TTHEdit = class(StdCtrls.TEdit)
  protected
    procedure CreateWnd; override;
    // room at the right end, such as for a button
    function RightMargin: Integer; virtual;
  end;

  { the same frame for a memo }
  { the up/down buttons beside a number field, flat as in windows 11: two
    rounded halves with a chevron each. The native control keeps the mouse
    and the keys, only the painting is our own. }
  TTHUpDown = class(ComCtrls.TUpDown)
  private
    FHot: Integer; // -1 none, 0 up, 1 down
    function PartAt(Y: Integer): Integer;
    procedure PaintSelf(DC: HDC);
  protected
    procedure WndProc(var Message: TLMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TTHMemo = class(StdCtrls.TMemo)
  protected
    procedure CreateWnd; override;
  end;

  { and for a list }
  TTHListBox = class(StdCtrls.TListBox)
  protected
    procedure CreateWnd; override;
  end;

implementation

uses
  THCallbacks, THGdi, THDarkMode,
  IntfGraphics, FPImage, TypInfo, ToolWin, Math;

const
  COMBO_LIST_SUBCLASS_ID = $4D43;

{ the open list of a combo box is a window of its own: windows asks the combo
  box for its colours, past the lcl, which leaves it white (the default
  answer of windows does not go through the redirected GetSysColorBrush) }
function ComboListProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    if THThemeDark and (Msg = WM_CTLCOLORLISTBOX) then
      Exit(CtlColorReply(HDC(WP), ColorToRGB(THTheme.Text), ColorToRGB(THTheme.Surface)));
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, @ComboListProc, Id);
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ windows draws the frame of the open list in a light grey, also in the dark
  design: painted over after it, also into the picture it makes to slide the
  list open (WM_PRINT) }
function ComboPopupProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
var
  R: Windows.TRect;
  Line, Inner: COLORREF;
begin
  try
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, @ComboPopupProc, Id)
    else if THThemeDark and ((Msg = WM_NCPAINT) or (Msg = WM_PRINT)) then
    begin
      Line := ColorToRGB(THTheme.BtnBorder);
      Inner := ColorToRGB(THTheme.Surface);
      if Msg = WM_NCPAINT then
        PaintWindowFrame(Wnd, Line, Inner, CLR_INVALID)
      else if LP and PRF_NONCLIENT <> 0 then
      begin
        Windows.GetWindowRect(Wnd, R);
        OffsetRect(R, -R.Left, -R.Top);
        PaintFrameRings(HDC(WP), R, FrameRings(DWORD(GetWindowLong(Wnd, GWL_STYLE)),
          DWORD(GetWindowLong(Wnd, GWL_EXSTYLE))), Line, Inner);
      end;
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ TTHComboBox }

function TTHComboBox.ListStyle: Boolean;
begin
  Result := Style in [csDropDownList, csOwnerDrawFixed];
end;

procedure TTHComboBox.CreateWnd;
var
  CI: TComboBoxInfo;
begin
  inherited CreateWnd;
  SetWindowSubclass(Handle, @ComboListProc, COMBO_LIST_SUBCLASS_ID, 0);
  FillChar(CI, SizeOf(CI), 0);
  CI.cbSize := SizeOf(CI);
  if GetComboBoxInfo(Handle, @CI) and (CI.hwndList <> 0) then
    SetWindowSubclass(CI.hwndList, @ComboPopupProc, COMBO_LIST_SUBCLASS_ID, 0);
end;

procedure TTHComboBox.CMMouseEnter(var Message: TLMessage);
begin
  inherited;
  FHot := True;
  Invalidate;
end;

procedure TTHComboBox.CMMouseLeave(var Message: TLMessage);
begin
  inherited;
  FHot := False;
  Invalidate;
end;

procedure TTHComboBox.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TTHComboBox.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

procedure TTHComboBox.PaintClosed(DC: HDC);
var
  C: TCanvas;
  R, T: TRect;
  Fill: TColor;
  S: string;
  TS: TTextStyle;
begin
  C := TCanvas.Create;
  try
    C.Handle := DC;
    R := ClientRect;
    if Parent <> nil then
      C.Brush.Color := Parent.Brush.Color
    else
      C.Brush.Color := THTheme.Window;
    C.FillRect(R);
    if not Enabled then
      Fill := THTheme.BtnFillDisabled
    else if not ListStyle then
    begin
      // the edit inside has the colour of the combo box; clDefault would
      // be black here
      if (Color = clDefault) or (Color = clWindow) then
        Fill := THTheme.Surface
      else
        Fill := Color;
    end
    else if DroppedDown then
      Fill := THTheme.BtnDown
    else if FHot then
      Fill := THTheme.BtnHot
    else
      Fill := THTheme.Surface;
    C.Brush.Color := Fill;
    C.Pen.Color := THTheme.BtnBorder;
    C.RoundRect(R.Left, R.Top, R.Right, R.Bottom, 8, 8);
    // the button of an editable combo box lights up alone
    if (not ListStyle) and Enabled and (DroppedDown or FHot) then
    begin
      if DroppedDown then
        C.Brush.Color := THTheme.BtnDown
      else
        C.Brush.Color := THTheme.BtnHot;
      C.Pen.Color := C.Brush.Color;
      C.RoundRect(R.Right - 24, R.Top + 3, R.Right - 3, R.Bottom - 3, 6, 6);
    end;
    // windows 11 marks the focused field with an accent line at the bottom
    if Focused and Enabled then
    begin
      C.Pen.Color := THTheme.AccFill;
      C.Pen.Width := 2;
      C.MoveTo(R.Left + 3, R.Bottom - 1);
      C.LineTo(R.Right - 3, R.Bottom - 1);
      C.Pen.Width := 1;
    end;
    // the canvas takes the lcl text
    if ItemIndex >= 0 then
      S := StdCtrls.TComboBox(Self).Items[ItemIndex]
    else
      S := StdCtrls.TComboBox(Self).Text;
    C.Font.Assign(Font);
    if Enabled then
      C.Font.Color := THTheme.Text
    else
      C.Font.Color := THTheme.TextDisabled;
    C.Brush.Style := bsClear;
    T := Rect(R.Left + 8, R.Top, R.Right - 20, R.Bottom);
    // TextRect selects the canvas font into the dc; a bare DrawText would not
    TS := C.TextStyle;
    TS.Layout := tlCenter;
    TS.EndEllipsis := True;
    TS.SingleLine := True;
    TS.ShowPrefix := False;
    TS.Opaque := False;
    // an editable combo box shows its text in the edit inside
    if ListStyle then
      C.TextRect(T, T.Left, T.Top, S, TS);
    T := Rect(R.Right - 22, R.Top, R.Right - 4, R.Bottom);
    DrawSymbol(DC, T, GLYPH_CHEVRON_DOWN, ColorToRGB(C.Font.Color), -9, False);
    C.Brush.Style := bsSolid;
  finally
    C.Handle := 0;
    C.Free;
  end;
end;

procedure TTHComboBox.WndProc(var Message: TLMessage);
var
  PS: Windows.TPaintStruct;
  DC: HDC;
  CI: TComboBoxInfo;
  ER: Windows.TRect;
begin
  if (ListStyle or (Style = csDropDown)) and HandleAllocated then
    case Message.Msg of
      LM_PAINT:
        begin
          DC := BeginPaint(Handle, PS);
          try
            // the edit of an editable combo box paints itself
            if Style = csDropDown then
            begin
              FillChar(CI, SizeOf(CI), 0);
              CI.cbSize := SizeOf(CI);
              if GetComboBoxInfo(Handle, @CI) and (CI.hwndItem <> 0) then
              begin
                Windows.GetWindowRect(CI.hwndItem, ER);
                MapWindowPoints(0, Handle, ER, 2);
                ExcludeClipRect(DC, ER.Left, ER.Top, ER.Right, ER.Bottom);
              end;
            end;
            PaintClosed(DC);
          finally
            EndPaint(Handle, PS);
          end;
          Message.Result := 0;
          Exit;
        end;
      LM_ERASEBKGND:
        begin
          Message.Result := 1;
          Exit;
        end;
    end;
  inherited WndProc(Message);
  // the native control repaints itself on these; draw over it again
  if (ListStyle or (Style = csDropDown)) and HandleAllocated then
    case Message.Msg of
      LM_SETFOCUS, LM_KILLFOCUS, CB_SETCURSEL, LM_ENABLE, LM_LBUTTONUP, CN_COMMAND:
        Invalidate;
    end;
end;

{ TTHGroupComboBox }

const
  GROUP_SUBCLASS_ID = $4D56;
  HEADING = 1;             // Items.Objects

// the lcl gets the choice while windows works on the key
function GroupKeyProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
var
  Box: TTHGroupComboBox;
begin
  Box := TTHGroupComboBox(Ref);
  try
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, @GroupKeyProc, Id);
    if (Msg <> WM_KEYDOWN) and (Msg <> WM_CHAR) and (Msg <> WM_MOUSEWHEEL) then
      Exit(DefSubclassProc(Wnd, Msg, WP, LP));
    Box.FBefore := Box.ItemIndex;
    Box.FByKey := True;
    try
      Result := DefSubclassProc(Wnd, Msg, WP, LP);
    finally
      Box.FByKey := False;
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

constructor TTHGroupComboBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Style := csOwnerDrawFixed;
  FBefore := -1;
end;

procedure TTHGroupComboBox.CreateWnd;
begin
  inherited CreateWnd;
  SetWindowSubclass(Handle, @GroupKeyProc, GROUP_SUBCLASS_ID, DWORD_PTR(Self));
end;

procedure TTHGroupComboBox.AddHeading(const S: string);
begin
  Items.AddObject(S, TObject(PtrUInt(HEADING)));
end;

function TTHGroupComboBox.IsHeading(Index: Integer): Boolean;
begin
  Result := (Index >= 0) and (Index < Items.Count) and
    (PtrUInt(Items.Objects[Index]) = HEADING);
end;

function TTHGroupComboBox.IndentOf(Index: Integer): Integer;
begin
  Result := 4;
  // without headings nothing is indented; the first item is one
  if not IsHeading(Index) and IsHeading(0) then
    Result := 16;
end;

procedure TTHGroupComboBox.DropDown;
var
  i, W: Integer;
begin
  inherited DropDown;
  FBefore := ItemIndex;
  W := 0;
  Canvas.Font.Assign(Font);
  Canvas.Font.Style := [fsBold];
  for i := 0 to Items.Count - 1 do
    W := Max(W, Canvas.TextWidth(Items[i]) + IndentOf(i));
  SendMessage(Handle, CB_SETDROPPEDWIDTH, Max(Width, W + 8 + GetSystemMetrics(SM_CXVSCROLL)), 0);
end;

procedure TTHGroupComboBox.Select;
var
  i, Step: Integer;
begin
  if IsHeading(ItemIndex) then
  begin
    i := FBefore;
    if FByKey then
    begin
      // on to the next one in the same direction
      Step := 1;
      if ItemIndex < FBefore then
        Step := -1;
      i := ItemIndex;
      while IsHeading(i) do
        Inc(i, Step);
      // there is none: back to the nearest
      if (i < 0) or (i >= Items.Count) then
      begin
        i := ItemIndex;
        while IsHeading(i) do
          Dec(i, Step);
        if (i < 0) or (i >= Items.Count) then
          i := FBefore;
      end;
    end;
    ItemIndex := i;
    if i = FBefore then
      Exit;
  end;
  FBefore := ItemIndex;
  inherited Select;
end;

procedure TTHGroupComboBox.DrawItem(Index: Integer; ARect: TRect; State: TOwnerDrawState);
var
  TS: TTextStyle;
begin
  if (Index < 0) or (Index >= Items.Count) then
    Exit;
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := THTheme.Text;
  Canvas.Brush.Color := THTheme.Surface;
  if IsHeading(Index) then
  begin
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := THTheme.TextSecondary;
  end
  else if odSelected in State then
  begin
    Canvas.Brush.Color := THTheme.AccFill;
    Canvas.Font.Color := THTheme.AccText;
  end;
  Canvas.FillRect(ARect);
  TS := Canvas.TextStyle;
  TS.Layout := tlCenter;
  TS.SingleLine := True;
  TS.ShowPrefix := False;
  TS.Opaque := False;
  Canvas.TextRect(ARect, ARect.Left + IndentOf(Index), ARect.Top, Items[Index], TS);
end;

{ the frame of TTHEdit, TTHMemo and TTHListBox; they have WS_EX_CLIENTEDGE, so the
  non-client area is a ring of 2 pixels around the client area }
procedure PaintFieldFrame(Ctl: TWinControl);
const
  RING = 2;
var
  DC: HDC;
  C: TCanvas;
  W, H: Integer;
  WR: Windows.TRect;
begin
  if not Ctl.HandleAllocated
    or (GetWindowLong(Ctl.Handle, GWL_EXSTYLE) and WS_EX_CLIENTEDGE = 0) then
    Exit;   // no frame (BorderStyle bsNone)
  Windows.GetWindowRect(Ctl.Handle, WR);
  W := WR.Right - WR.Left;
  H := WR.Bottom - WR.Top;
  if (W <= 2 * RING) or (H <= 2 * RING) then
    Exit;
  DC := GetWindowDC(Ctl.Handle);
  C := TCanvas.Create;
  try
    C.Handle := DC;
    ExcludeClipRect(DC, RING, RING, W - RING, H - RING);
    if Ctl.Parent <> nil then
      C.Brush.Color := Ctl.Parent.Brush.Color
    else
      C.Brush.Color := THTheme.Window;
    C.FillRect(Rect(0, 0, W, H));
    if not Ctl.Enabled then
      C.Brush.Color := THTheme.BtnFillDisabled
    else if Ctl.Color = clDefault then
      C.Brush.Color := clWindow   // the field's own colour (a canvas makes clDefault black)
    else
      C.Brush.Color := Ctl.Color;
    C.Pen.Color := THTheme.BtnBorder;
    C.RoundRect(0, 0, W, H, 8, 8);
    if Ctl.Enabled then
    begin
      if Ctl.Focused then
      begin
        C.Pen.Color := THTheme.AccFill;
        C.Pen.Width := 2;
        C.MoveTo(3, H - 1);
        C.LineTo(W - 3, H - 1);
        C.Pen.Width := 1;
      end
      else
      begin
        C.Pen.Color := THTheme.TextSecondary;
        C.MoveTo(3, H - 1);
        C.LineTo(W - 3, H - 1);
      end;
    end;
  finally
    C.Handle := 0;
    C.Free;
    ReleaseDC(Ctl.Handle, DC);
  end;
end;

const
  FIELD_FRAME_SUBCLASS_ID = $4D54; // 'MT'
  FIELD_MARGIN = 4; // a little room between the frame and the text, as in windows 11

{ on the window itself: the lcl passes no WM_NCPAINT on }
function FieldFrameProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
begin
  try
    if Msg = WM_NCPAINT then
      Result := PaintNcInside(Wnd, WP, LP)
    else
    begin
      // the lcl takes the margins away with each new font
      if (Msg = EM_SETMARGINS) and (TObject(Ref) is TTHEdit) then
      begin
        if (WP and EC_LEFTMARGIN <> 0) and (LoWord(LP) = 0) then
          LP := MakeLong(FIELD_MARGIN, HiWord(LP));
        if (WP and EC_RIGHTMARGIN <> 0) and (HiWord(LP) = 0) then
          LP := MakeLong(LoWord(LP), TTHEdit(Ref).RightMargin);
      end;
      Result := DefSubclassProc(Wnd, Msg, WP, LP);
    end;
    case Msg of
      WM_NCPAINT, WM_PAINT, WM_THEMECHANGED:
        PaintFieldFrame(TWinControl(Ref));
      WM_SETFOCUS, WM_KILLFOCUS, WM_ENABLE:
        RedrawWindow(Wnd, nil, 0, RDW_FRAME or RDW_INVALIDATE);
      WM_NCDESTROY:
        RemoveWindowSubclass(Wnd, @FieldFrameProc, Id);
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ the frame is our own: no visual style of windows for the field, it would
  paint its frame over ours (light, square, the hot one on hovering) }
procedure OwnFieldFrame(Ctl: TWinControl);
begin
  SetProp(Ctl.Handle, TH_OWN_FRAME_PROP, 1);
  SetWindowSubclass(Ctl.Handle, @FieldFrameProc, FIELD_FRAME_SUBCLASS_ID, DWORD_PTR(Ctl));
  // the style was opened while the window was made: again, now without
  SendMessage(Ctl.Handle, WM_THEMECHANGED, 0, 0);
end;

{ TTHEdit }

function TTHEdit.RightMargin: Integer;
begin
  Result := 0;
end;

procedure TTHEdit.CreateWnd;
begin
  inherited CreateWnd;
  OwnFieldFrame(Self);
  SendMessage(Handle, EM_SETMARGINS, EC_LEFTMARGIN, MakeLong(FIELD_MARGIN, 0));
end;


{ TTHUpDown }

constructor TTHUpDown.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHot := -1;
end;

function TTHUpDown.PartAt(Y: Integer): Integer;
begin
  if Y < ClientHeight div 2 then
    Result := 0
  else
    Result := 1;
end;

procedure TTHUpDown.PaintSelf(DC: HDC);
const
  GLYPH: array[0..1] of WideChar = (GLYPH_CHEVRON_UP, GLYPH_CHEVRON_DOWN);
var
  C: TCanvas;
  R, Part: TRect;
  i, Half: Integer;
  Pressed: Boolean;
  Fnt: HFONT;
begin
  C := TCanvas.Create;
  try
    C.Handle := DC;
    R := ClientRect;
    if Parent <> nil then
      C.Brush.Color := Parent.Brush.Color
    else
      C.Brush.Color := THTheme.Window;
    C.FillRect(R);
    Half := R.Bottom div 2;
    Fnt := CreateSymbolFont(-8, False);
    try
      for i := 0 to 1 do
      begin
        if i = 0 then
          Part := Rect(R.Left + 1, R.Top, R.Right, Half)
        else
          Part := Rect(R.Left + 1, Half, R.Right, R.Bottom);
        Pressed := Enabled and (FHot = i) and (GetCapture = Handle);
        if not Enabled then
          C.Brush.Color := THTheme.BtnFillDisabled
        else if Pressed then
          C.Brush.Color := THTheme.BtnDown
        else if FHot = i then
          C.Brush.Color := THTheme.BtnHot
        else
          C.Brush.Color := THTheme.BtnFill;
        C.Pen.Color := THTheme.BtnBorder;
        C.RoundRect(Part.Left, Part.Top + Ord(i = 1), Part.Right, Part.Bottom - Ord(i = 0), 6, 6);
        if Enabled then
          DrawSymbolWith(DC, Part, GLYPH[i], ColorToRGB(THTheme.Text), Fnt)
        else
          DrawSymbolWith(DC, Part, GLYPH[i], ColorToRGB(THTheme.TextDisabled), Fnt);
      end;
    finally
      DeleteObject(Fnt);
    end;
  finally
    C.Handle := 0;
    C.Free;
  end;
end;

procedure TTHUpDown.WndProc(var Message: TLMessage);
var
  PS: Windows.TPaintStruct;
  DC: HDC;
  TME: TTrackMouseEvent;
  NewHot: Integer;
begin
  if HandleAllocated then
    case Message.Msg of
      LM_PAINT:
        begin
          // the lcl may have begun the painting and passes its dc
          DC := TLMPaint(Message).DC;
          if DC <> 0 then
            PaintSelf(DC)
          else
          begin
            DC := BeginPaint(Handle, PS);
            try
              PaintSelf(DC);
            finally
              EndPaint(Handle, PS);
            end;
          end;
          Message.Result := 0;
          Exit;
        end;
      LM_ERASEBKGND:
        begin
          Message.Result := 1;
          Exit;
        end;
      LM_MOUSEMOVE:
        begin
          NewHot := PartAt(SmallInt(HiWord(Message.LParam)));
          if NewHot <> FHot then
          begin
            FHot := NewHot;
            Invalidate;
          end;
          TME.cbSize := SizeOf(TME);
          TME.dwFlags := TME_LEAVE;
          TME.hwndTrack := Handle;
          TME.dwHoverTime := 0;
          Windows.TrackMouseEvent(@TME);
        end;
      WM_MOUSELEAVE:
        begin
          FHot := -1;
          Invalidate;
        end;
    end;
  inherited WndProc(Message);
  // the native control paints the pressed state at once, without WM_PAINT
  case Message.Msg of
    LM_LBUTTONDOWN, LM_LBUTTONUP, LM_LBUTTONDBLCLK, LM_ENABLE:
      if HandleAllocated then
        RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_UPDATENOW);
  end;
end;

{ TTHMemo }

procedure TTHMemo.CreateWnd;
begin
  inherited CreateWnd;
  OwnFieldFrame(Self);
end;

{ TTHListBox }

procedure TTHListBox.CreateWnd;
begin
  inherited CreateWnd;
  OwnFieldFrame(Self);
end;

initialization
  RegisterClasses([TTHComboBox, TTHGroupComboBox, TTHEdit, TTHMemo, TTHUpDown]);

end.
