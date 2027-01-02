{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: the dialog button and the footer in the design of the program }

unit THButtons;

{$MODE DELPHI}

interface

uses
  Windows, Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, StdCtrls, ComCtrls, LCLType, LMessages,
  CommCtrl, ImgList, Dialogs,
  THThemeCore, THAccessible,
  THDrawUtils;

type
  { how a button is filled: bkStandard white with a border, bkSubtle grey
    without a border, bkFlat only on hover, bkAccent in the accent colour. bkHeading is flat and
    looks like the heading of a group, with an arrow: it opens and closes the
    group (Expanded) }
  TTHButtonKind = (bkStandard, bkSubtle, bkFlat, bkAccent, bkHeading);

  { a push button that draws itself in the windows 11 style }
  TTHButton = class(TCustomControl)
  private
    FDefault, FCancel: Boolean;
    FModalResult: TModalResult;
    FHot, FDown, FKeyDown: Boolean;
    FKind: TTHButtonKind;
    FInset: Integer;
    FExpanded: Boolean;
    FWordWrap: Boolean;
    procedure SetExpanded(Value: Boolean);
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure AccPress(Part: Integer);
    procedure SetKind(Value: TTHButtonKind);
    procedure SetInset(Value: Integer);
    procedure SetWordWrap(Value: Boolean);
    procedure SetDefault(Value: Boolean);
    procedure SetCancel(Value: Boolean);
    procedure UpdateDefaultCancel;
    procedure CMMouseEnter(var Message: TLMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TLMessage); message CM_MOUSELEAVE;
    procedure WMUpdateUIState(var Message: TLMessage); message WM_UPDATEUISTATE;
  protected
    procedure Paint; override;
    procedure CreateWnd; override;
    procedure TextChanged; override;
    procedure EnabledChanged; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
    function DialogChar(var Message: TLMKey): Boolean; override;
    procedure SetParent(NewParent: TWinControl); override;
    procedure Loaded; override;
    { more than one line where the caption is too wide }
    property WordWrap: Boolean read FWordWrap write SetWordWrap default False;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Click; override;
    procedure ExecuteDefaultAction; override;
    procedure ExecuteCancelAction; override;
    { the width the caption needs }
    function NeededWidth: Integer;
  published
    property Caption;
    property Default: Boolean read FDefault write SetDefault default False;
    property Cancel: Boolean read FCancel write SetCancel default False;
    property ModalResult: TModalResult read FModalResult write FModalResult default mrNone;
    property Kind: TTHButtonKind read FKind write SetKind default bkStandard;
    { the space between the control's edge and the drawn button }
    property Inset: Integer read FInset write SetInset default 2;
    property Expanded: Boolean read FExpanded write SetExpanded default False;
    property Anchors;
    property BorderSpacing;
    property Constraints;
    property Enabled;
    property Font;
    property ParentFont;
    property Hint;
    property ShowHint;
    property ParentShowHint;
    property TabOrder;
    property TabStop default True;
    property Visible;
    property OnClick;
    property OnEnter;
    property OnExit;
  end;

  { the footer of a dialog: a light gray band at the bottom with the buttons }
  TTHFooter = class(TCustomPanel)
  protected
    procedure Paint; override;
    procedure AlignControls(AControl: TControl; var RemainingClientRect: TRect); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Align default alBottom;
    property Height;
    property TabOrder;
    property TabStop;
    property Visible;
  end;

{ makes a dialog with a footer as high as its content: the lowest control
  plus the margin plus the footer. Nothing happens for dialogs whose content
  is aligned (they size themselves, like find/replace). }
procedure FitDialogHeight(AForm: TCustomForm);

implementation

uses
  THGdi, IntfGraphics, FPImage, TypInfo, ToolWin, Math;

const
  HEADING_PAD = 8;
  HEADING_ARROW = 20;

{ TTHButton }

constructor TTHButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csClickEvents, csCaptureMouse] - [csDoubleClicks, csSetCaption];
  TabStop := True;
  FInset := 2;
  SetInitialBounds(0, 0, TH_BUTTON_MINWIDTH, TH_BUTTON_HEIGHT);
end;

procedure TTHButton.SetKind(Value: TTHButtonKind);
begin
  if FKind <> Value then
  begin
    FKind := Value;
    Invalidate;
  end;
end;

procedure TTHButton.SetInset(Value: Integer);
begin
  if FInset <> Value then
  begin
    FInset := Value;
    Invalidate;
  end;
end;

procedure TTHButton.SetExpanded(Value: Boolean);
begin
  if FExpanded <> Value then
  begin
    FExpanded := Value;
    Invalidate;
    if HandleAllocated then
      AccChanged(Self, EVENT_OBJECT_STATECHANGE);
  end;
end;

function TTHButton.NeededWidth: Integer;
begin
  if FKind = bkHeading then
    Exit(MeasureText(Font, UpperCase(Caption)) + 2 * HEADING_PAD + HEADING_ARROW);
  Result := MeasureText(Font, Caption) + 2 * 16 + 4;
  if Result < TH_BUTTON_MINWIDTH then
    Result := TH_BUTTON_MINWIDTH;
end;

procedure TTHButton.WMUpdateUIState(var Message: TLMessage);
begin
  inherited;
  // tab shows the focus ring now, alt the underlined access keys
  Invalidate;
end;

// screen readers and ui automation: a push button, not just a window
procedure TTHButton.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe, AccPress);
end;

procedure TTHButton.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_PUSHBUTTON;
  Info.Action := ACC_PRESS;
  if FDown or FKeyDown then
    Info.State := Info.State or STATE_SYSTEM_PRESSED;
  if FKind = bkHeading then
    if FExpanded then
      Info.State := Info.State or STATE_SYSTEM_EXPANDED
    else
      Info.State := Info.State or STATE_SYSTEM_COLLAPSED;
  if FDefault then
    Info.State := Info.State or STATE_SYSTEM_DEFAULT;
end;

procedure TTHButton.AccPress(Part: Integer);
begin
  Click;
end;

procedure TTHButton.SetWordWrap(Value: Boolean);
begin
  if FWordWrap = Value then
    Exit;
  FWordWrap := Value;
  Invalidate;
end;

procedure TTHButton.Paint;
var
  R, Lines: TRect;
  Fill, Border, TextCol: TColor;
  Flags: Cardinal;
begin
  R := ClientRect;
  // the parent's background around the button
  Canvas.Brush.Color := Parent.Brush.Color;
  Canvas.FillRect(R);
  InflateRect(R, -FInset, -FInset);
  if FDefault or (FKind = bkAccent) then
  begin
    if not Enabled then
      Fill := THTheme.AccFillDisabled
    else if FDown and FHot or FKeyDown then
      Fill := THTheme.AccDown
    else if FHot then
      Fill := THTheme.AccHot
    else
      Fill := THTheme.AccFill;
    Border := Fill;
    TextCol := THTheme.AccText;
  end
  else
  begin
    if not Enabled then
      Fill := THTheme.BtnFillDisabled
    else if FDown and FHot or FKeyDown then
      Fill := THTheme.BtnDown
    else if FHot then
      Fill := THTheme.BtnHot
    else if FKind = bkSubtle then
      Fill := THTheme.SubFill
    else if FKind in [bkFlat, bkHeading] then
      Fill := Parent.Brush.Color
    else
      Fill := THTheme.BtnFill;
    if FKind = bkStandard then
      Border := THTheme.BtnBorder
    else
      Border := Fill;
    if (FKind = bkSubtle) and Enabled then
      if FDown and FHot or FKeyDown then
      begin
        Fill := THTheme.SubDown; Border := Fill;
      end
      else if FHot then
      begin
        Fill := THTheme.SubHot; Border := Fill;
      end;
    if (FKind in [bkFlat, bkHeading]) and Enabled and (FHot or FKeyDown) then
      Border := Fill;
    if Enabled then
      TextCol := THTheme.Text
    else
      TextCol := THTheme.TextDisabled;
  end;
  // the focus ring: like windows 11 only while the keyboard is used (tab or
  // the arrow keys), not after a click, and outside the button with a small
  // gap; the button itself becomes smaller by that much
  if Focused and KeyboardCuesOf(Self) then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Color := THTheme.Focus;
    Canvas.Pen.Width := 2;
    Canvas.RoundRect(R.Left + 1, R.Top + 1, R.Right, R.Bottom, 10, 10);
    Canvas.Pen.Width := 1;
    Canvas.Brush.Style := bsSolid;
    InflateRect(R, -3, -3);
  end;
  Canvas.Pen.Color := Border;
  Canvas.Brush.Color := Fill;
  Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, 6, 6);
  if FKind = bkHeading then
  begin
    if Enabled then
      TextCol := THTheme.TextSecondary;
    R.Left := DrawHeading(Canvas, Font, R.Left + HEADING_PAD - FInset,
      (R.Top + R.Bottom + 13) div 2, Caption, TextCol) + 4;
    R.Right := R.Left + HEADING_ARROW - 4;
    if FExpanded then
      DrawSymbol(Canvas.Handle, R, GLYPH_CHEVRON_UP, ColorToRGB(TextCol), -9)
    else
      DrawSymbol(Canvas.Handle, R, GLYPH_CHEVRON_DOWN, ColorToRGB(TextCol), -9);
    Exit;
  end;
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := TextCol;
  Canvas.Brush.Style := bsClear;
  if FWordWrap then
  begin
    Flags := DT_CENTER or DT_WORDBREAK;
    InflateRect(R, -4, 0);
    Lines := R;
    DrawTextW(Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, Lines, Flags or DT_CALCRECT);
    if Lines.Bottom < R.Bottom then
      Inc(R.Top, (R.Bottom - Lines.Bottom) div 2);
  end
  else
    Flags := DT_CENTER or DT_VCENTER or DT_SINGLELINE;
  // the access key underline follows alt, on every button like in windows
  if not AccelCuesOf(Self) then
    Flags := Flags or DT_HIDEPREFIX;
  DrawTextW(Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, R, Flags);
  Canvas.Brush.Style := bsSolid;
end;

procedure TTHButton.TextChanged;
begin
  inherited TextChanged;
  if Parent <> nil then
    Parent.ReAlign;
  Invalidate;
end;

procedure TTHButton.EnabledChanged;
begin
  inherited EnabledChanged;
  FHot := False;
  FDown := False;
  Invalidate;
end;

procedure TTHButton.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TTHButton.DoExit;
begin
  inherited DoExit;
  FKeyDown := False;
  Invalidate;
end;

procedure TTHButton.CMMouseEnter(var Message: TLMessage);
begin
  inherited;
  FHot := True;
  Invalidate;
end;

procedure TTHButton.CMMouseLeave(var Message: TLMessage);
begin
  inherited;
  FHot := False;
  Invalidate;
end;

procedure TTHButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and Enabled then
  begin
    if CanFocus then
      SetFocus;
    FDown := True;
    Invalidate;
  end;
  inherited MouseDown(Button, Shift, X, Y);
end;

procedure TTHButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  // csClickEvents fires Click when the mouse goes up over the button
  FDown := False;
  Invalidate;
  inherited MouseUp(Button, Shift, X, Y);
end;

procedure TTHButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_SPACE) and (Shift = []) then
  begin
    FKeyDown := True;
    Invalidate;
    Key := 0;
  end
  else if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    Click;
  end;
  inherited KeyDown(Key, Shift);
end;

procedure TTHButton.KeyUp(var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_SPACE) and FKeyDown then
  begin
    FKeyDown := False;
    Invalidate;
    Key := 0;
    Click;
  end;
  inherited KeyUp(Key, Shift);
end;

function TTHButton.DialogChar(var Message: TLMKey): Boolean;
begin
  if IsAccel(Message.CharCode, Caption) and CanFocus then
  begin
    Click;
    Result := True;
  end
  else
    Result := inherited DialogChar(Message);
end;

procedure TTHButton.Click;
var
  Form: TCustomForm;
begin
  if not Enabled then
    Exit;
  if FModalResult <> mrNone then
  begin
    Form := GetParentForm(Self);
    if Form <> nil then
      Form.ModalResult := FModalResult;
  end;
  inherited Click;
end;

procedure TTHButton.ExecuteDefaultAction;
begin
  if FDefault and Enabled and IsVisible then
    Click;
end;

procedure TTHButton.ExecuteCancelAction;
begin
  if FCancel and Enabled and IsVisible then
    Click;
end;

procedure TTHButton.UpdateDefaultCancel;
var
  Form: TCustomForm;
begin
  Form := GetParentForm(Self);
  if Form = nil then
    Exit;
  if FDefault then
    Form.DefaultControl := Self
  else if Form.DefaultControl = Self then
    Form.DefaultControl := nil;
  if FCancel then
    Form.CancelControl := Self
  else if Form.CancelControl = Self then
    Form.CancelControl := nil;
end;

procedure TTHButton.SetDefault(Value: Boolean);
begin
  if FDefault = Value then
    Exit;
  FDefault := Value;
  if not (csLoading in ComponentState) then
    UpdateDefaultCancel;
  Invalidate;
end;

procedure TTHButton.SetCancel(Value: Boolean);
begin
  if FCancel = Value then
    Exit;
  FCancel := Value;
  if not (csLoading in ComponentState) then
    UpdateDefaultCancel;
end;

procedure TTHButton.SetParent(NewParent: TWinControl);
begin
  inherited SetParent(NewParent);
  if not (csLoading in ComponentState) then
    UpdateDefaultCancel;
end;

procedure TTHButton.Loaded;
begin
  inherited Loaded;
  UpdateDefaultCancel;
end;

{ TTHFooter }

constructor TTHFooter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  ParentBackground := False;
  Color := THTheme.Footer;
  Align := alBottom;
  Height := TH_FOOTER_HEIGHT;
end;

procedure TTHFooter.Paint;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := THTheme.FooterLine;
  Canvas.MoveTo(0, 0);
  Canvas.LineTo(ClientWidth, 0);
end;

function CompareTabOrder(A, B: Pointer): Integer;
begin
  Result := TWinControl(A).TabOrder - TWinControl(B).TabOrder;
end;

procedure TTHFooter.AlignControls(AControl: TControl; var RemainingClientRect: TRect);
var
  Left, Right: TList;
  i, X, W, Y, Total, Need: Integer;
  C: TControl;
begin
  Left := TList.Create;
  Right := TList.Create;
  try
    for i := 0 to Pred(ControlCount) do
    begin
      C := Controls[i];
      if not (C is TWinControl) or not C.Visible then
        Continue;
      if C.Tag = 1 then
        Left.Add(C)
      else
        Right.Add(C);
    end;
    Left.Sort(CompareTabOrder);
    Right.Sort(CompareTabOrder);
    Y := (ClientHeight - TH_BUTTON_HEIGHT) div 2 + 1;
    X := TH_PADDING - 2;
    for i := 0 to Pred(Left.Count) do
    begin
      C := TControl(Left[i]);
      if C is TTHButton then
        W := TTHButton(C).NeededWidth
      else
        W := C.Width;
      C.SetBounds(X, Y, W, TH_BUTTON_HEIGHT);
      Inc(X, W + TH_GAP - 4);
    end;
    Total := 0;
    for i := 0 to Pred(Right.Count) do
    begin
      C := TControl(Right[i]);
      if C is TTHButton then
        Inc(Total, TTHButton(C).NeededWidth)
      else
        Inc(Total, C.Width);
    end;
    Inc(Total, (Right.Count - 1) * (TH_GAP - 4));
    // a dialog is at least as wide as its buttons need
    Need := X + Total + (TH_PADDING - 2);
    if Left.Count > 0 then
      Inc(Need, 3 * TH_GAP - (TH_GAP - 4));
    if (Parent is TCustomForm) and (Parent.ClientWidth < Need) and
      not (csLoading in ComponentState) then
    begin
      Parent.ClientWidth := Need;
      Exit;   // the resize aligns again
    end;
    X := ClientWidth - (TH_PADDING - 2) - Total;
    for i := 0 to Pred(Right.Count) do
    begin
      C := TControl(Right[i]);
      if C is TTHButton then
        W := TTHButton(C).NeededWidth
      else
        W := C.Width;
      C.SetBounds(X, Y, W, TH_BUTTON_HEIGHT);
      Inc(X, W + TH_GAP - 4);
    end;
  finally
    Left.Free;
    Right.Free;
  end;
end;

procedure FitDialogHeight(AForm: TCustomForm);
var
  i, Bottom: Integer;
  C: TControl;
  Footer: TTHFooter;
begin
  Footer := nil;
  Bottom := 0;
  for i := 0 to Pred(AForm.ControlCount) do
  begin
    C := AForm.Controls[i];
    if C is TTHFooter then
      Footer := TTHFooter(C)
    else if C.Align <> alNone then
      Exit
    else if C.Visible and (C.Top + C.Height > Bottom) then
      Bottom := C.Top + C.Height;
  end;
  if Footer <> nil then
    AForm.ClientHeight := Bottom + TH_PADDING + Footer.Height;
end;

initialization
  RegisterClasses([TTHButton, TTHFooter]);

end.
