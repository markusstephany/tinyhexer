{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: the navigation list, the info bar and the empty state in the design of
  the program }

unit THPanels;

{$MODE DELPHI}

interface

uses
  Windows, Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, StdCtrls, ComCtrls, LCLType, LMessages,
  CommCtrl, ImgList, Dialogs,
  THThemeCore, THAccessible,
  THDrawUtils;

type

  { the navigation on the left of a settings dialog, like in the windows 11
    settings: one entry per page, the current one with a light background and
    an accent bar. Items holds the captions, ItemIndex the current page. }
  TTHNavList = class(TCustomControl)
  private
    FItems: TStrings;
    FHeadings: array of string;
    FItemIndex, FHotIndex: Integer;
    FScroll: Integer;   // pixels above the first one shown
    FKeyFocus: Boolean; // the focus ring only after keyboard use, like windows 11
    FOnChange: TNotifyEvent;
    procedure SetItems(Value: TStrings);
    procedure SetItemIndex(Value: Integer);
    procedure ItemsChanged(Sender: TObject);
    function GetHeading(Index: Integer): string;
    procedure SetHeading(Index: Integer; const Value: string);
    function HeadingOf(Index: Integer): string;
    function ItemAt(Y: Integer): Integer;
    function ItemRect(Index: Integer): TRect;
    function FullHeight: Integer;
    procedure ScrollTo(Value: Integer);
    procedure ShowItem;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure AccPress(Part: Integer);
    function AccCount: Integer;
    procedure CMMouseLeave(var Message: TLMessage); message CM_MOUSELEAVE;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // above this entry: the name of the group that begins with it, '' for none
    property Headings[Index: Integer]: string read GetHeading write SetHeading;
  published
    property Items: TStrings read FItems write SetItems;
    property ItemIndex: Integer read FItemIndex write SetItemIndex default 0;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property Align;
    property BorderSpacing;
    property Font;
    property ParentFont;
    property TabOrder;
    property TabStop default True;
    property Width;
  end;

  TTHInfoKind = (ikInfo, ikWarning, ikError);

const
  { the status symbol of each kind }
  INFO_STATUS: array[TTHInfoKind] of TTHStatusKind = (skInfo, skWarning, skError);

type
  { a calm notice like the windows 11 info bar: a light rounded area with a
    small round symbol and normal dark text, instead of red bold labels.
    With AutoSize it is as high as its wrapped caption. }
  TTHInfoBar = class(TCustomControl)
  private
    FKind: TTHInfoKind;
    FLastWidth: Integer;
    FActionWidth: Integer;
    // the height the text needs, measured while painting, and for which width
    FPaintHeight, FPaintWidth: Integer;
    procedure SetKind(Value: TTHInfoKind);
    procedure SetActionWidth(Value: Integer);
    function TextRect: TRect;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure TextChanged; override;
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
    procedure Resize; override;
    procedure AsyncAdjust(Data: PtrInt);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { the height the bar needs at AWidth for its wrapped caption }
    function NeededHeight(AWidth: Integer): Integer;
  published
    property Kind: TTHInfoKind read FKind write SetKind default ikInfo;
    { room on the right that the text leaves free, for controls placed on the
      bar (a button) }
    property ActionWidth: Integer read FActionWidth write SetActionWidth default 0;
    property Caption;
    property Align;
    property Anchors;
    property AutoSize default True;
    property BorderSpacing;
    property Font;
    property ParentFont;
    property Visible;
  end;

  { the heading of a group of settings, as in TTHNavList }
  TTHHeading = class(TCustomLabel)
  protected
    procedure Paint; override;
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
  published
    property Caption;
    property FocusControl;
    property Visible;
  end;

  { stands in for content that cannot be shown (an empty state): a symbol,
    a short title and a detail line, centred in its area }
  { a flat progress bar in the colours of the design, in place of the progress
    bar of windows (which paints itself in the light system colours) }
  TTHProgressBar = class(TCustomControl)
  private
    FMin, FMax, FPosition: Integer;
    procedure SetMin(Value: Integer);
    procedure SetMax(Value: Integer);
    procedure SetPosition(Value: Integer);
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure WMEraseBkgnd(var Msg: TLMEraseBkgnd); message LM_ERASEBKGND;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Min: Integer read FMin write SetMin default 0;
    property Max: Integer read FMax write SetMax default 100;
    property Position: Integer read FPosition write SetPosition default 0;
    property Align;
    property Anchors;
    property BorderSpacing;
    property Visible;
  end;

  TTHEmptyState = class(TCustomControl)
  private
    FKind: TTHInfoKind;
    FDetail: string;
    procedure SetKind(Value: TTHInfoKind);
    procedure SetDetail(const Value: string);
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure TextChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Kind: TTHInfoKind read FKind write SetKind default ikWarning;
    property Caption;
    property Detail: string read FDetail write SetDetail;
    property Align;
    property Anchors;
    property BorderSpacing;
    property Font;
    property ParentFont;
    property Visible;
  end;

type
  { the hints of the program in the colours of the design; the one of the lcl
    takes the light style of windows, also in the dark design }
  TTHHintWindow = class(THintWindow)
  protected
    procedure Paint; override;
  end;

implementation

uses
  LazUTF8,
  IntfGraphics, FPImage, TypInfo, ToolWin, Math;

resourcestring
  SInfoWarning = 'Warning';
  SInfoError = 'Error';

// what the colour and the symbol say
function KindText(Kind: TTHInfoKind): UnicodeString;
begin
  case Kind of
    ikWarning: Result := UnicodeString(SInfoWarning);
    ikError: Result := UnicodeString(SInfoError);
  else
    Result := '';
  end;
end;

{ TTHProgressBar }

constructor TTHProgressBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMax := 100;
  ControlStyle := ControlStyle + [csOpaque];
  SetInitialBounds(0, 0, 150, 17);
end;

procedure TTHProgressBar.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe);
end;

// Paint fills everything; an erased background would flash
procedure TTHProgressBar.WMEraseBkgnd(var Msg: TLMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TTHProgressBar.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_PROGRESSBAR;
  Info.State := STATE_SYSTEM_READONLY;
  if FMax > FMin then
    Info.Value := UnicodeString(IntToStr(Int64(FPosition - FMin) * 100 div (FMax - FMin)) + '%');
end;

procedure TTHProgressBar.SetMin(Value: Integer);
begin
  if Value = FMin then
    Exit;
  FMin := Value;
  Invalidate;
end;

procedure TTHProgressBar.SetMax(Value: Integer);
begin
  if Value = FMax then
    Exit;
  FMax := Value;
  Invalidate;
end;

procedure TTHProgressBar.SetPosition(Value: Integer);
begin
  if Value < FMin then
    Value := FMin;
  if Value > FMax then
    Value := FMax;
  if Value = FPosition then
    Exit;
  FPosition := Value;
  Invalidate;
  AccChanged(Self, EVENT_OBJECT_VALUECHANGE);
end;

procedure TTHProgressBar.Paint;
var
  Done: Double;
begin
  if FMax > FMin then
    Done := (FPosition - FMin) / (FMax - FMin)
  else
    Done := 0;
  DrawProgressBar(Canvas, ClientRect, Done, THTheme.Window);
end;

{ TTHNavList }

constructor TTHNavList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TStringList.Create;
  TStringList(FItems).OnChange := ItemsChanged;
  FHotIndex := -1;
  TabStop := True;
  Width := 180;
  ControlStyle := ControlStyle - [csSetCaption];
end;

destructor TTHNavList.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TTHNavList.SetItems(Value: TStrings);
begin
  FItems.Assign(Value);
end;

procedure TTHNavList.ItemsChanged(Sender: TObject);
begin
  Invalidate;
  AccChanged(Self, EVENT_OBJECT_REORDER);
end;

procedure TTHNavList.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe, AccPress, AccCount);
end;

function TTHNavList.GetHeading(Index: Integer): string;
begin
  Result := '';
  if (Index >= 0) and (Index < Length(FHeadings)) then
    Result := FHeadings[Index];
end;

procedure TTHNavList.SetHeading(Index: Integer; const Value: string);
begin
  if Index >= Length(FHeadings) then
    SetLength(FHeadings, Index + 1);
  FHeadings[Index] := Value;
  Invalidate;
end;

{ the group an entry belongs to }
function TTHNavList.HeadingOf(Index: Integer): string;
begin
  repeat
    Result := GetHeading(Index);
    Dec(Index);
  until (Result <> '') or (Index < 0);
end;

function TTHNavList.AccCount: Integer;
begin
  Result := FItems.Count;
end;

procedure TTHNavList.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  if Part = 0 then
  begin
    Info.Role := ROLE_SYSTEM_LIST;
    Exit;
  end;
  Info.Role := ROLE_SYSTEM_LISTITEM;
  Info.Name := UnicodeString(FItems[Part - 1]);
  Info.Description := UnicodeString(HeadingOf(Part - 1));
  Info.Action := ACC_SELECT;
  Info.Bounds := ItemRect(Part - 1);
  Info.State := STATE_SYSTEM_SELECTABLE or STATE_SYSTEM_FOCUSABLE;
  if Part - 1 = FItemIndex then
  begin
    Info.State := Info.State or STATE_SYSTEM_SELECTED;
    if Focused then
      Info.State := Info.State or STATE_SYSTEM_FOCUSED;
  end;
end;

procedure TTHNavList.AccPress(Part: Integer);
begin
  if Part > 0 then
    ItemIndex := Part - 1;
end;

procedure TTHNavList.SetItemIndex(Value: Integer);
begin
  if Value = FItemIndex then
    Exit;
  FItemIndex := Value;
  ShowItem;
  Invalidate;
  if (Value >= 0) and (Value < FItems.Count) then
  begin
    AccChanged(Self, EVENT_OBJECT_SELECTION, Value + 1);
    if Focused then
      AccChanged(Self, EVENT_OBJECT_FOCUS, Value + 1);
  end;
  if Assigned(FOnChange) and not (csLoading in ComponentState) then
    FOnChange(Self);
end;

function TTHNavList.ItemAt(Y: Integer): Integer;
begin
  for Result := 0 to Pred(FItems.Count) do
    if (Y >= ItemRect(Result).Top) and (Y < ItemRect(Result).Top + TH_NAV_ITEMHEIGHT) then
      Exit;
  Result := -1;
end;

function TTHNavList.ItemRect(Index: Integer): TRect;
var
  i, Y: Integer;
begin
  Y := TH_GAP + Index * TH_NAV_ITEMHEIGHT - FScroll;
  for i := 0 to Index do
    if GetHeading(i) <> '' then
      Inc(Y, TH_NAV_HEADHEIGHT);
  Result := Rect(TH_GAP, Y, Width - TH_GAP, Y + TH_NAV_ITEMHEIGHT - 2);
end;

function TTHNavList.FullHeight: Integer;
begin
  Result := ItemRect(Pred(FItems.Count)).Bottom + FScroll + TH_GAP;
end;

procedure TTHNavList.ScrollTo(Value: Integer);
begin
  Value := Max(0, Min(Value, FullHeight - ClientHeight));
  if Value = FScroll then
    Exit;
  FScroll := Value;
  FHotIndex := -1;
  Invalidate;
end;

{ the chosen entry, with its heading, is in the window }
procedure TTHNavList.ShowItem;
var
  R: TRect;
begin
  if (FItemIndex < 0) or (FItemIndex >= FItems.Count) or not HandleAllocated then
    Exit;
  R := ItemRect(FItemIndex);
  if GetHeading(FItemIndex) <> '' then
    Dec(R.Top, TH_NAV_HEADHEIGHT);
  if R.Top < TH_GAP then
    ScrollTo(FScroll + R.Top - TH_GAP)
  else if R.Bottom > ClientHeight - TH_GAP then
    ScrollTo(FScroll + R.Bottom + TH_GAP - ClientHeight);
end;

procedure TTHNavList.Resize;
begin
  inherited Resize;
  if not HandleAllocated then
    Exit;
  ScrollTo(FScroll);
  ShowItem;
end;

function TTHNavList.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result or (FullHeight <= ClientHeight) then
    Exit;
  ScrollTo(FScroll - WheelDelta * TH_NAV_ITEMHEIGHT div 120);
  Result := True;
end;

procedure TTHNavList.Paint;
var
  i, H, Indent: Integer;
  R: TRect;
begin
  Canvas.Font := Font;
  Canvas.Brush.Color := THTheme.Window;
  Canvas.FillRect(ClientRect);
  Indent := 14;
  if FHeadings <> nil then
    Indent := 20;
  for i := 0 to Pred(FItems.Count) do
  begin
    R := ItemRect(i);
    if GetHeading(i) <> '' then
      DrawHeading(Canvas, Font, R.Left + 6, R.Top - 3, GetHeading(i), THTheme.TextSecondary);
    if (i = FItemIndex) or (i = FHotIndex) then
    begin
      if i = FItemIndex then
        Canvas.Brush.Color := THTheme.BtnDown
      else
        Canvas.Brush.Color := THTheme.BtnHot;
      Canvas.Pen.Color := Canvas.Brush.Color;
      Canvas.RoundRect(R, 8, 8);
    end;
    if i = FItemIndex then
    begin
      Canvas.Brush.Color := THTheme.AccFill;
      Canvas.Pen.Color := THTheme.AccFill;
      Canvas.RoundRect(R.Left, R.Top + 6, R.Left + 3, R.Bottom - 6, 3, 3);
      if Focused and FKeyFocus then
      begin
        Canvas.Brush.Style := bsClear;
        Canvas.Pen.Color := THTheme.Focus;
        Canvas.RoundRect(R, 8, 8);
        Canvas.Brush.Style := bsSolid;
      end;
    end;
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := THTheme.Text;
    Canvas.TextOut(R.Left + Indent, (R.Top + R.Bottom - Canvas.TextHeight('Ag')) div 2, FItems[i]);
    Canvas.Brush.Style := bsSolid;
  end;
  // there is more: where the window is in the list
  H := FullHeight;
  if H > ClientHeight then
  begin
    Canvas.Brush.Color := THTheme.BtnDown;
    Canvas.Pen.Color := THTheme.BtnDown;
    Canvas.RoundRect(Width - 5, FScroll * ClientHeight div H, Width - 2,
      (FScroll + ClientHeight) * ClientHeight div H, 3, 3);
  end;
end;

procedure TTHNavList.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TTHNavList.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

procedure TTHNavList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  FKeyFocus := False;
  if CanFocus then
    SetFocus;
  i := ItemAt(Y);
  if (Button = mbLeft) and (i >= 0) then
    ItemIndex := i;
end;

procedure TTHNavList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  i := ItemAt(Y);
  if i <> FHotIndex then
  begin
    FHotIndex := i;
    Invalidate;
  end;
end;

procedure TTHNavList.CMMouseLeave(var Message: TLMessage);
begin
  inherited;
  FHotIndex := -1;
  Invalidate;
end;

procedure TTHNavList.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if not FKeyFocus then
  begin
    FKeyFocus := True;
    Invalidate;
  end;
  case Key of
    VK_UP: if FItemIndex > 0 then ItemIndex := FItemIndex - 1;
    VK_DOWN: if FItemIndex < Pred(FItems.Count) then ItemIndex := FItemIndex + 1;
    VK_HOME: ItemIndex := 0;
    VK_END: ItemIndex := Pred(FItems.Count);
  else
    Exit;
  end;
  Key := 0;
end;

{ TTHInfoBar }

const
  INFO_PAD = 12;
  INFO_ICON = 16;

constructor TTHInfoBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // a button can stand on it (ActionWidth)
  ControlStyle := ControlStyle + [csSetCaption, csAcceptsControls];
  AutoSize := True;
  Width := 300;
  Height := 40;
end;

procedure TTHInfoBar.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe);
end;

procedure TTHInfoBar.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_STATICTEXT;
  Info.State := STATE_SYSTEM_READONLY;
  Info.Name := UnicodeString(Caption);
  Info.Description := KindText(FKind);
end;

procedure TTHInfoBar.SetKind(Value: TTHInfoKind);
begin
  FKind := Value;
  Invalidate;
end;

procedure TTHInfoBar.SetActionWidth(Value: Integer);
begin
  if Value < 0 then
    Value := 0;
  if Value = FActionWidth then
    Exit;
  FActionWidth := Value;
  FPaintHeight := 0;
  InvalidatePreferredSize;
  AdjustSize;
  Invalidate;
end;

procedure TTHInfoBar.TextChanged;
begin
  inherited TextChanged;
  AccChanged(Self, EVENT_OBJECT_NAMECHANGE);
  FPaintHeight := 0;
  InvalidatePreferredSize;
  AdjustSize;
  Invalidate;
end;

{ the height follows the wrapped text, so it changes with the width (an
  aligned bar gets its width only from the parent) }
procedure TTHInfoBar.Resize;
begin
  inherited Resize;
  if Width <> FLastWidth then
  begin
    FLastWidth := Width;
    if AutoSize then
    begin
      InvalidatePreferredSize;
      // not while the parent aligns its controls: afterwards
      Application.QueueAsyncCall(AsyncAdjust, 0);
    end;
  end;
end;

destructor TTHInfoBar.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  inherited Destroy;
end;

procedure TTHInfoBar.AsyncAdjust(Data: PtrInt);
begin
  InvalidatePreferredSize;
  AdjustSize;
end;

function TTHInfoBar.TextRect: TRect;
var
  W: Integer;
begin
  // aligned to the top or bottom the bar gets the width of the parent, also
  // when the height is asked for before it is placed
  W := Width;
  if (Align in [alTop, alBottom]) and Assigned(Parent) and (FLastWidth <> Width) then
    // not placed at this width yet: a first guess, corrected after the
    // parent has aligned it (Resize)
    W := Parent.ClientWidth - BorderSpacing.Left - BorderSpacing.Right -
      2 * BorderSpacing.Around;
  Result := Rect(INFO_PAD + INFO_ICON + 10, INFO_PAD, W - INFO_PAD - FActionWidth, INFO_PAD);
end;

function TTHInfoBar.NeededHeight(AWidth: Integer): Integer;
var
  R: TRect;
  B: TBitmap;
begin
  R := Rect(INFO_PAD + INFO_ICON + 10, INFO_PAD, AWidth - INFO_PAD - FActionWidth, INFO_PAD);
  // measured on a bitmap: the bar may have no window yet
  B := TBitmap.Create;
  try
    B.Canvas.Font := Font;
    DrawTextW(B.Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, R, DT_CALCRECT or DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX);
  finally
    B.Free;
  end;
  Result := R.Bottom + INFO_PAD;
  if Result < INFO_ICON + 2 * INFO_PAD then
    Result := INFO_ICON + 2 * INFO_PAD;
end;

procedure TTHInfoBar.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
var
  R: TRect;
begin
  PreferredWidth := Width;
  if (FPaintHeight > 0) and (FPaintWidth = Width) then
    // measured where the text is drawn: exact
    PreferredHeight := FPaintHeight
  else
  begin
    R := TextRect;
    Canvas.Font := Font;
    DrawTextW(Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, R, DT_CALCRECT or DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX);
    PreferredHeight := R.Bottom + INFO_PAD;
  end;
  if PreferredHeight < INFO_ICON + 2 * INFO_PAD then
    PreferredHeight := INFO_ICON + 2 * INFO_PAD;
end;

procedure TTHInfoBar.Paint;
var
  Back, Line: TColor;
  R, N: TRect;
  Y, Need: Integer;
begin
  case FKind of
    ikWarning: begin Back := THTheme.WarnBack; Line := THTheme.WarnLine; end;
    ikError: begin Back := THTheme.ErrorBack; Line := THTheme.ErrorLine; end;
  else
    Back := THTheme.InfoBack; Line := THTheme.InfoLine;
  end;
  Canvas.Brush.Color := Parent.Brush.Color;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := Back;
  Canvas.Pen.Color := Line;
  Canvas.RoundRect(0, 0, Width, Height, 8, 8);
  Y := INFO_PAD + 1;
  // the caption below is drawn transparent too
  Canvas.Brush.Style := bsClear;
  Canvas.Font := Font;
  DrawStatusSymbol(Canvas, INFO_PAD, Y, INFO_ICON, INFO_STATUS[FKind], Back);
  Canvas.Font := Font;
  Canvas.Font.Color := THTheme.Text;
  R := TextRect;
  // the height the text needs here; if the bar is not as high, it adjusts
  // itself once the painting is done
  N := R;
  DrawTextW(Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, N, DT_CALCRECT or DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX);
  Need := N.Bottom + INFO_PAD;
  if Need < INFO_ICON + 2 * INFO_PAD then
    Need := INFO_ICON + 2 * INFO_PAD;
  if AutoSize and ((Need <> FPaintHeight) or (Width <> FPaintWidth)) then
  begin
    FPaintHeight := Need;
    FPaintWidth := Width;
    if Need <> Height then
      Application.QueueAsyncCall(AsyncAdjust, 0);
  end;
  R.Bottom := Height - INFO_PAD + 4;
  DrawTextW(Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, R, DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX);
  Canvas.Brush.Style := bsSolid;
end;

{ TTHEmptyState }

constructor TTHEmptyState.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FKind := ikWarning;
  SetInitialBounds(0, 0, 300, 160);
end;

procedure TTHEmptyState.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe);
end;

procedure TTHEmptyState.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_STATICTEXT;
  Info.State := STATE_SYSTEM_READONLY;
  Info.Name := UnicodeString(Caption);
  if FDetail <> '' then
    Info.Name := Info.Name + #13#10 + UnicodeString(FDetail);
  Info.Description := KindText(FKind);
end;

procedure TTHEmptyState.SetKind(Value: TTHInfoKind);
begin
  if FKind <> Value then
  begin
    FKind := Value;
    Invalidate;
  end;
end;

procedure TTHEmptyState.SetDetail(const Value: string);
begin
  if FDetail <> Value then
  begin
    FDetail := Value;
    Invalidate;
    AccChanged(Self, EVENT_OBJECT_NAMECHANGE);
  end;
end;

procedure TTHEmptyState.TextChanged;
begin
  inherited TextChanged;
  AccChanged(Self, EVENT_OBJECT_NAMECHANGE);
  Invalidate;
end;

procedure TTHEmptyState.Paint;
const
  ICON = 32;
  TEXTW = 420;
var
  RT, RD: TRect;
  W, HT, HD, Y, X: Integer;
  F: Cardinal;
begin
  Canvas.Brush.Color := THTheme.Surface;
  Canvas.Pen.Color := THTheme.BtnBorder;
  Canvas.RoundRect(0, 0, Width, Height, 8, 8);
  W := Width - 40;
  if W > TEXTW then
    W := TEXTW;
  X := (Width - W) div 2;
  F := DT_CENTER or DT_WORDBREAK or DT_NOPREFIX;
  // measure title and detail to centre the whole block
  Canvas.Font := Font;
  Canvas.Font.Height := -15;
  Canvas.Font.Style := [fsBold];
  RT := Rect(X, 0, X + W, 0);
  DrawTextW(Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, RT, F or DT_CALCRECT);
  HT := RT.Bottom - RT.Top;
  Canvas.Font := Font;
  RD := Rect(X, 0, X + W, 0);
  if FDetail <> '' then
    DrawTextW(Canvas.Handle, PWideChar(UnicodeString(FDetail)), -1, RD, F or DT_CALCRECT);
  HD := RD.Bottom - RD.Top;
  Y := (Height - (ICON + 12 + HT + 6 + HD)) div 2;
  if Y < 8 then
    Y := 8;
  // symbol; title and detail below are drawn transparent too
  Canvas.Brush.Style := bsClear;
  Canvas.Font := Font;
  Canvas.Font.Height := -18;
  DrawStatusSymbol(Canvas, (Width - ICON) div 2, Y, ICON, INFO_STATUS[FKind], THTheme.Surface);
  Inc(Y, ICON + 12);
  // title
  Canvas.Font := Font;
  Canvas.Font.Height := -15;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := THTheme.Text;
  RT := Rect(X, Y, X + W, Y + HT);
  DrawTextW(Canvas.Handle, PWideChar(UnicodeString(Caption)), -1, RT, F);
  Inc(Y, HT + 6);
  // detail
  Canvas.Font := Font;
  Canvas.Font.Color := THTheme.TextSecondary;
  RD := Rect(X, Y, X + W, Y + HD);
  if FDetail <> '' then
    DrawTextW(Canvas.Handle, PWideChar(UnicodeString(FDetail)), -1, RD, F);
  Canvas.Brush.Style := bsSolid;
end;

{ TTHHeading }

procedure TTHHeading.Paint;
begin
  DrawHeading(Canvas, Font, 0, Height, Caption, THTheme.TextSecondary);
end;

procedure TTHHeading.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
begin
  // the capitals are wider, the font is smaller
  PreferredWidth := MeasureText(Font, UTF8UpperCase(Caption));
  PreferredHeight := 16;
end;

{ TTHHintWindow }

procedure TTHHintWindow.Paint;
const
  PADDING = 4;   // as THintWindow leaves around its text
var
  R: TRect;
  S: UnicodeString;
begin
  if ControlCount > 0 then
  begin
    inherited Paint;
    Exit;
  end;
  R := ClientRect;
  Canvas.Brush.Color := THTheme.SubFill;
  Canvas.Pen.Color := THTheme.BtnBorder;
  Canvas.Rectangle(R);
  InflateRect(R, -PADDING, -PADDING);
  Canvas.Font.Color := THTheme.Text;
  Canvas.Brush.Style := bsClear;
  S := UTF8Decode(Caption);
  Windows.DrawTextW(Canvas.GetUpdatedHandle([csFontValid]), PWideChar(S), Length(S), R,
    DT_NOPREFIX or DT_VCENTER or DT_WORDBREAK);
  Canvas.Brush.Style := bsSolid;
end;

initialization
  HintWindowClass := TTHHintWindow;
  RegisterClasses([TTHHeading, TTHNavList, TTHInfoBar, TTHEmptyState]);

end.
