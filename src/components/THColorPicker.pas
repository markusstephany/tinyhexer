(*
  Tiny Hexer - color picker (TTHColorPicker)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a flat button that shows a color swatch and the color as RRGGBB (hex); a click
  (or Space, Enter, F4, Alt+Down) opens an own color dialog: a brightness
  slider above a color wheel, the old and new color, a hex box and the
  recently used colors.
  of Style only cbIncludeNone is used: it adds a "None" button (clNone).
  a system color stored in the settings is shown and edited by its
  current rgb value.
*)

unit THColorPicker;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, StdCtrls, ExtCtrls,
  Forms, ColorBox, LCLType, LCLIntf, Windows, FPImage,
  IntfGraphics, GraphType,
  THAccessible;

type
  TTHColorPicker = class(TCustomControl)
  private
    FSelected: TColor;
    FStyle: TColorBoxStyle;
    FHot: Boolean;
    FOnSelect: TNotifyEvent;
    FOnChange: TNotifyEvent;
    procedure SetSelected(Value: TColor);
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure AccPress(Part: Integer);
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure Click; override;
    class function GetControlClassDefaultSize: TSize; override;
  public
    constructor Create(AOwner: TComponent); override;
    { shows the color dialog; true when a color was chosen }
    function Execute: Boolean;
  published
    property Align;
    property Anchors;
    property BorderSpacing;
    property Enabled;
    property Font;
    property ParentFont;
    property ParentShowHint;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property Visible;
    property Selected: TColor read FSelected write SetSelected default clBlack;
    property Style: TColorBoxStyle read FStyle write FStyle;
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

{ shows the color dialog for AColor as a drop-down under AAnchor, like the
  list of a combo box (AAnchor is required, nil raises EArgumentNilException);
  with AAllowNone a "None" button gives clNone. a click beside it, Enter, a
  double click on a recent colour or None takes the colour (true), Esc keeps
  the old one (false) }
function THPickColorAt(AColor: TColor; AAllowNone: Boolean; AAnchor: TControl;
  out AResult: TColor): Boolean;

type
  { makes the hex box of the color dialog; the program sets it to its edit
    with the calculator button }
  TTHColorEditFactory = function(AOwner: TComponent): TEdit;

var
  THColorEditFactory: TTHColorEditFactory = nil;

{ RRGGBB of a color (system colors by their current value), 'None' for clNone }
function THColorText(AColor: TColor): string;

implementation

uses
  THButtons, THPopup, THThemedForm, THThemeCore, // the colours of the light and the dark theme
  THGdi, THGdiColors;

const
  CELL = 16;
  PITCH = 18;
  RECENT_MAX = 11;
  SWATCH_FRAME = $A0A0A0;

resourcestring
  SColorNone = 'None';
  SColorBrightness = 'Brightness:';
  SColorRecent = 'Recently used:';
  SColorHex = 'Hex:';
  SColorOld = 'Old';
  SColorNew = 'New';

var
  // recently chosen colors of this process, newest first
  RecentColors: array of TColor;

function Sc(N: Integer): Integer;
begin
  Result := MulDiv(N, Screen.PixelsPerInch, 96);
end;

function RgbOf(AColor: TColor): TColor;
begin
  if AColor = clNone then
    Result := clWhite
  else
    Result := ColorToRGB(AColor);
end;

function THColorText(AColor: TColor): string;
begin
  if AColor = clNone then
    Exit(SColorNone);
  Result := ColorToHex(AColor);
end;

{ fills R with the color, a red diagonal for clNone, and a gray frame }
procedure DrawSwatch(ACanvas: TCanvas; const R: TRect; AColor: TColor);
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := RgbOf(AColor);
  ACanvas.FillRect(R);
  if AColor = clNone then
  begin
    ACanvas.Pen.Color := RGBToColor(220, 0, 0);
    ACanvas.Pen.Width := Max(1, Sc(1));
    ACanvas.Line(R.Left, R.Bottom - 1, R.Right - 1, R.Top);
    ACanvas.Pen.Width := 1;
  end;
  ACanvas.Brush.Color := SWATCH_FRAME;
  ACanvas.FrameRect(R);
end;

procedure AddRecent(AColor: TColor);
var
  I, J: Integer;
begin
  if AColor = clNone then
    Exit;
  AColor := ColorToRGB(AColor);
  for I := 0 to High(RecentColors) do
    if RecentColors[I] = AColor then
    begin
      for J := I downto 1 do
        RecentColors[J] := RecentColors[J - 1];
      RecentColors[0] := AColor;
      Exit;
    end;
  if Length(RecentColors) < RECENT_MAX then
    SetLength(RecentColors, Length(RecentColors) + 1);
  for J := High(RecentColors) downto 1 do
    RecentColors[J] := RecentColors[J - 1];
  RecentColors[0] := AColor;
end;

function HsvColor(AHue, ASat, AVal: Double): TColor;
var
  C, X, H, R, G, B, M: Double;
begin
  C := AVal * ASat;
  H := AHue / 60;
  X := C * (1 - Abs(H - 2 * Floor(H / 2) - 1));
  case Trunc(H) mod 6 of
    0: begin R := C; G := X; B := 0; end;
    1: begin R := X; G := C; B := 0; end;
    2: begin R := 0; G := C; B := X; end;
    3: begin R := 0; G := X; B := C; end;
    4: begin R := X; G := 0; B := C; end;
  else
    begin R := C; G := 0; B := X; end;
  end;
  M := AVal - C;
  Result := RGBToColor(Round((R + M) * 255), Round((G + M) * 255), Round((B + M) * 255));
end;

{ hue (0..360), saturation and value (0..1) of an rgb color; the hue stays
  AHue for grays }
procedure ColorToHsv(AColor: TColor; var AHue: Double; out ASat, AVal: Double);
var
  R, G, B, Mx, Mn, D: Double;
begin
  AColor := RgbOf(AColor);
  R := Red(AColor) / 255;
  G := Green(AColor) / 255;
  B := Blue(AColor) / 255;
  Mx := Math.Max(R, Math.Max(G, B));
  Mn := Math.Min(R, Math.Min(G, B));
  D := Mx - Mn;
  AVal := Mx;
  if Mx > 0 then
    ASat := D / Mx
  else
    ASat := 0;
  if D > 0 then
  begin
    if Mx = R then
      AHue := 60 * (G - B) / D
    else if Mx = G then
      AHue := 60 * ((B - R) / D + 2)
    else
      AHue := 60 * ((R - G) / D + 4);
    if AHue < 0 then
      AHue := AHue + 360;
  end;
end;

type
  { the color dialog, built in code; a drop-down under its control }
  TTHColorDialog = class(TTHThemedForm)
  private
    FOld, FColor: TColor;
    FHue, FSat, FVal: Double;
    FUpdating: Boolean;
    FWheel: Graphics.TBitmap;
    FWheelVal: Double;
    FDragWheel, FDragBar: Boolean;
    pbWheel, pbBar, pbRecent, pbPreview: TPaintBox;
    edHex: TEdit;
    procedure BuildWheel;
    procedure SetPick(AColor: TColor; ASource: TObject; AKeepHsv: Boolean = False);
    procedure WheelAt(X, Y: Integer);
    procedure BarAt(X: Integer);
    procedure PaintWheel(Sender: TObject);
    procedure PaintBar(Sender: TObject);
    procedure PaintRecent(Sender: TObject);
    procedure PaintPreview(Sender: TObject);
    procedure WheelDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure WheelMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure WheelUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure BarDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure BarMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure BarUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure RecentDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure CellDblClick(Sender: TObject);
    procedure HexChange(Sender: TObject);
    procedure NoneClick(Sender: TObject);
    procedure PopupPaint(Sender: TObject);
    procedure PopupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure UMClosePopup(var Message: TMessage); message UM_CLICKBESIDE;
  protected
    procedure ThemeChanged; override;
  public
    constructor CreateDialog(AColor: TColor; AAllowNone: Boolean);
    destructor Destroy; override;
  end;

const
  WHEEL_SIZE = 216;
  BAR_HEIGHT = 18;

constructor TTHColorDialog.CreateDialog(AColor: TColor; AAllowNone: Boolean);

  function AddLabel(X, Y: Integer; const S: string): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := Self;
    Result.SetBounds(Sc(X), Sc(Y), Sc(120), Sc(16));
    Result.Caption := S;
  end;

  function AddBox(X, Y, W, H: Integer): TPaintBox;
  begin
    Result := TPaintBox.Create(Self);
    Result.Parent := Self;
    Result.SetBounds(Sc(X), Sc(Y), Sc(W), Sc(H));
  end;

  function AddButton(X, Y: Integer; const S: string; AResult: TModalResult): TTHButton;
  begin
    Result := TTHButton.Create(Self);
    Result.Parent := Self;
    Result.SetBounds(Sc(X), Sc(Y - 3), Sc(72), Sc(32));
    Result.Caption := S;
    Result.ModalResult := AResult;
  end;

begin
  inherited CreateNew(nil, 0);
  // system colours, which the theme engine answers (the labels follow the
  // font of the form), also after a switch of the design
  Font.Color := clWindowText;
  Color := clBtnFace;
  BorderStyle := bsNone;
  Position := poDesigned;
  KeyPreview := True;
  OnKeyDown := @PopupKeyDown;
  OnPaint := @PopupPaint;
  ClientWidth := Sc(WHEEL_SIZE + 24);
  ClientHeight := Sc(404);
  FOld := AColor;
  FColor := AColor;
  FWheel := Graphics.TBitmap.Create;
  FWheelVal := -1;

  // brightness above the wheel
  AddLabel(12, 10, SColorBrightness);
  pbBar := AddBox(12, 28, WHEEL_SIZE, BAR_HEIGHT);
  pbBar.OnPaint := @PaintBar;
  pbBar.OnMouseDown := @BarDown;
  pbBar.OnMouseMove := @BarMove;
  pbBar.OnMouseUp := @BarUp;

  pbWheel := AddBox(12, 56, WHEEL_SIZE, WHEEL_SIZE);
  pbWheel.OnPaint := @PaintWheel;
  pbWheel.OnMouseDown := @WheelDown;
  pbWheel.OnMouseMove := @WheelMove;
  pbWheel.OnMouseUp := @WheelUp;

  pbPreview := AddBox(12, 284, 90, 24);
  pbPreview.OnPaint := @PaintPreview;
  pbPreview.Hint := SColorOld + ' / ' + SColorNew;
  pbPreview.ShowHint := True;
  AddLabel(110, 288, SColorHex).Width := Sc(36);
  if Assigned(THColorEditFactory) then
    edHex := THColorEditFactory(Self)
  else
    edHex := TEdit.Create(Self);
  edHex.Parent := Self;
  edHex.SetBounds(Sc(148), Sc(285), Sc(80), Sc(23));
  edHex.MaxLength := 7;
  edHex.OnChange := @HexChange;

  AddLabel(12, 318, SColorRecent);
  pbRecent := AddBox(12, 336, RECENT_MAX * PITCH - 2, CELL);
  pbRecent.OnPaint := @PaintRecent;
  pbRecent.OnMouseDown := @RecentDown;
  pbRecent.OnDblClick := @CellDblClick;

  // the drop-down takes the colour on its own; only None needs a button
  if AAllowNone then
    AddButton(12, 364, SColorNone, mrNone).OnClick := @NoneClick
  else
    ClientHeight := Sc(362);
  FHue := 0;
  SetPick(AColor, nil);
end;

{ the paint boxes take the colours of the theme themselves; the wheel is kept
  with the old ground at its edge }
procedure TTHColorDialog.ThemeChanged;
begin
  FWheelVal := -1;
  pbWheel.Invalidate;
  pbBar.Invalidate;
  pbRecent.Invalidate;
end;

destructor TTHColorDialog.Destroy;
begin
  FWheel.Free;
  inherited Destroy;
end;

procedure TTHColorDialog.BuildWheel;
var
  Img: TLazIntfImage;
  N, X, Y: Integer;
  Rad, DX, DY, D, A, Cov: Double;
  C, Bg: TColor;
  FC: TFPColor;
begin
  N := pbWheel.Width;
  if (FWheelVal = FVal) and (FWheel.Width = N) then
    Exit;
  FWheelVal := FVal;
  Bg := ColorToRGB(THTheme.Window);
  Rad := N / 2 - 1;
  Img := TLazIntfImage.Create(N, N, [riqfRGB]);
  try
    for Y := 0 to N - 1 do
      for X := 0 to N - 1 do
      begin
        DX := X + 0.5 - N / 2;
        DY := N / 2 - (Y + 0.5);
        D := Sqrt(DX * DX + DY * DY);
        // coverage of the pixel by the circle (smooth edge)
        Cov := EnsureRange(Rad - D + 0.5, 0, 1);
        if Cov > 0 then
        begin
          A := ArcTan2(DY, DX) * 180 / Pi;
          if A < 0 then
            A := A + 360;
          C := HsvColor(A, Math.Min(1.0, D / Rad), FVal);
        end
        else
          C := Bg;
        // the wheel over the ground by the coverage, 8 to 16 bits
        FC.Red := BlendByte(Red(Bg), Red(C), Cov) * 257;
        FC.Green := BlendByte(Green(Bg), Green(C), Cov) * 257;
        FC.Blue := BlendByte(Blue(Bg), Blue(C), Cov) * 257;
        FC.Alpha := $FFFF;
        Img.Colors[X, Y] := FC;
      end;
    FWheel.LoadFromIntfImage(Img);
  finally
    Img.Free;
  end;
end;

procedure TTHColorDialog.PaintWheel(Sender: TObject);
var
  Rad, A: Double;
  X, Y, M: Integer;
begin
  BuildWheel;
  pbWheel.Canvas.Draw(0, 0, FWheel);
  // marker: a small ring at hue (angle) and saturation (distance)
  Rad := pbWheel.Width / 2 - 1;
  A := FHue * Pi / 180;
  X := Round(pbWheel.Width / 2 + Cos(A) * FSat * Rad);
  Y := Round(pbWheel.Height / 2 - Sin(A) * FSat * Rad);
  M := Sc(5);
  with pbWheel.Canvas do
  begin
    Brush.Style := bsClear;
    Pen.Width := 1;
    Pen.Color := clBlack;
    Ellipse(X - M - 1, Y - M - 1, X + M + 2, Y + M + 2);
    Pen.Color := clWhite;
    Ellipse(X - M, Y - M, X + M + 1, Y + M + 1);
    Brush.Style := bsSolid;
  end;
end;

procedure TTHColorDialog.PaintBar(Sender: TObject);
var
  X, W, M, H, Rd: Integer;
begin
  W := pbBar.Width;
  H := pbBar.Height;
  with pbBar.Canvas do
  begin
    Brush.Color := THTheme.Window;
    FillRect(pbBar.ClientRect);
    // track: black to the full color, 6 pixels high
    for X := 0 to W - 1 do
    begin
      Pen.Color := HsvColor(FHue, FSat, X / (W - 1));
      Line(X, H div 2 - Sc(3), X, H div 2 + Sc(3));
    end;
    // knob: a white circle with a gray ring at the brightness
    Rd := H div 2 - 1;
    M := EnsureRange(Round(FVal * (W - 1)), Rd, W - 1 - Rd);
    Pen.Color := SWATCH_FRAME;
    Brush.Color := clWhite;
    Ellipse(M - Rd, H div 2 - Rd, M + Rd + 1, H div 2 + Rd + 1);
  end;
end;

procedure TTHColorDialog.WheelAt(X, Y: Integer);
var
  DX, DY, Rad, A: Double;
begin
  Rad := pbWheel.Width / 2 - 1;
  DX := X - pbWheel.Width / 2;
  DY := pbWheel.Height / 2 - Y;
  A := ArcTan2(DY, DX) * 180 / Pi;
  if A < 0 then
    A := A + 360;
  FHue := A;
  FSat := Math.Min(1.0, Sqrt(DX * DX + DY * DY) / Rad);
  if FVal < 0.05 then
    // a click on the wheel of a black color should show a color
    FVal := 1;
  SetPick(HsvColor(FHue, FSat, FVal), pbWheel, True);
end;

procedure TTHColorDialog.BarAt(X: Integer);
begin
  FVal := EnsureRange(X / (pbBar.Width - 1), 0, 1);
  SetPick(HsvColor(FHue, FSat, FVal), pbBar, True);
end;

procedure TTHColorDialog.WheelDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then
    Exit;
  FDragWheel := True;
  WheelAt(X, Y);
end;

procedure TTHColorDialog.WheelMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if FDragWheel then
    WheelAt(X, Y);
end;

procedure TTHColorDialog.WheelUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDragWheel := False;
end;

procedure TTHColorDialog.BarDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then
    Exit;
  FDragBar := True;
  BarAt(X);
end;

procedure TTHColorDialog.BarMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if FDragBar then
    BarAt(X);
end;

procedure TTHColorDialog.BarUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDragBar := False;
end;

{ the recently used colors in one row }
procedure TTHColorDialog.PaintRecent(Sender: TObject);
var
  I, X: Integer;
  R: TRect;
begin
  with pbRecent.Canvas do
  begin
    Brush.Color := THTheme.Window;
    FillRect(pbRecent.ClientRect);
    for I := 0 to RECENT_MAX - 1 do
    begin
      X := I * Sc(PITCH);
      R := Types.Rect(X, 0, X + Sc(CELL), Sc(CELL));
      if I <= High(RecentColors) then
        DrawSwatch(pbRecent.Canvas, R, RecentColors[I])
      else
      begin
        // empty place
        Brush.Color := SWATCH_FRAME;
        FrameRect(R);
      end;
    end;
  end;
end;

procedure TTHColorDialog.PaintPreview(Sender: TObject);
var
  R, L: TRect;
begin
  R := pbPreview.ClientRect;
  L := R;
  L.Right := (R.Left + R.Right) div 2;
  R.Left := L.Right - 1;
  DrawSwatch(pbPreview.Canvas, L, FOld);
  DrawSwatch(pbPreview.Canvas, R, FColor);
end;

procedure TTHColorDialog.SetPick(AColor: TColor; ASource: TObject; AKeepHsv: Boolean);
begin
  if FUpdating then
    Exit;
  FUpdating := True;
  try
    FColor := AColor;
    if not AKeepHsv then
      ColorToHsv(AColor, FHue, FSat, FVal);
    if ASource <> edHex then
      if AColor = clNone then
        edHex.Text := ''
      else
        edHex.Text := THColorText(AColor);
  finally
    FUpdating := False;
  end;
  pbWheel.Invalidate;
  pbBar.Invalidate;
  pbPreview.Invalidate;
end;

procedure TTHColorDialog.RecentDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  if (X < 0) or (X mod Sc(PITCH) >= Sc(CELL)) then
    Exit;
  I := X div Sc(PITCH);
  if (I >= 0) and (I <= High(RecentColors)) then
    SetPick(RecentColors[I], nil);
end;

procedure TTHColorDialog.CellDblClick(Sender: TObject);
begin
  ModalResult := mrOK;
end;

procedure TTHColorDialog.HexChange(Sender: TObject);
var
  S: string;
  V: LongInt;
begin
  if FUpdating then
    Exit;
  S := Trim(edHex.Text);
  if (S <> '') and (S[1] = '#') then
    Delete(S, 1, 1);
  if (Length(S) = 6) and TryStrToInt('$' + S, V) then
    SetPick(RGBToColor((V shr 16) and $FF, (V shr 8) and $FF, V and $FF), edHex);
end;

procedure TTHColorDialog.NoneClick(Sender: TObject);
begin
  FColor := clNone;
  ModalResult := mrOK;
end;

procedure TTHColorDialog.PopupPaint(Sender: TObject);
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := THTheme.BtnBorder;
  Canvas.Rectangle(ClientRect);
end;

procedure TTHColorDialog.PopupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_RETURN: ModalResult := mrOK;
    VK_ESCAPE: ModalResult := mrCancel;
  else
    Exit;
  end;
  Key := 0;
end;

procedure TTHColorDialog.UMClosePopup(var Message: TMessage);
begin
  if ModalResult = mrNone then
    ModalResult := mrOK;
end;

// a click beside the drop-down closes it and takes the colour
function RunColorDialog(D: TTHColorDialog; AColor: TColor; AAnchor: TControl;
  out AResult: TColor): Boolean;
var
  Pt: TPoint;
  WA: TRect;
  L, T: Integer;
begin
  // under the field, or above it where the screen ends
  Pt := AAnchor.ClientToScreen(Types.Point(0, AAnchor.Height));
  WA := Screen.MonitorFromPoint(Pt).WorkareaRect;
  L := Pt.X;
  T := Pt.Y + 2;
  if L + D.Width > WA.Right then
    L := WA.Right - D.Width;
  if T + D.Height > WA.Bottom then
    T := AAnchor.ClientToScreen(Types.Point(0, 0)).Y - D.Height - 2;
  D.Left := L;
  D.Top := T;
  Result := ShowPopup(D) = mrOK;
  if Result then
  begin
    AResult := D.FColor;
    if AResult <> AColor then
      AddRecent(AResult);
  end
  else
    AResult := AColor;
end;

function THPickColorAt(AColor: TColor; AAllowNone: Boolean; AAnchor: TControl;
  out AResult: TColor): Boolean;
var
  D: TTHColorDialog;
begin
  // before any form exists
  if AAnchor = nil then
    raise EArgumentNilException.Create('THPickColorAt: AAnchor');
  D := TTHColorDialog.CreateDialog(AColor, AAllowNone);
  try
    Result := RunColorDialog(D, AColor, AAnchor, AResult);
  finally
    D.Free;
  end;
end;

{ TTHColorPicker }

constructor TTHColorPicker.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSelected := clBlack;
  TabStop := True;
  DoubleBuffered := True;
  with GetControlClassDefaultSize do
    SetInitialBounds(0, 0, CX, CY);
end;

class function TTHColorPicker.GetControlClassDefaultSize: TSize;
begin
  Result.CX := 193;
  Result.CY := 23;
end;

procedure TTHColorPicker.SetSelected(Value: TColor);
begin
  if FSelected = Value then
    Exit;
  FSelected := Value;
  Invalidate;
  AccChanged(Self, EVENT_OBJECT_VALUECHANGE);
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TTHColorPicker.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, @AccDescribe, @AccPress);
end;

procedure TTHColorPicker.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_COMBOBOX;
  Info.State := STATE_SYSTEM_HASPOPUP or STATE_SYSTEM_COLLAPSED;
  Info.Action := ACC_OPEN;
  // like the text: none while disabled
  if Enabled then
    Info.Value := UnicodeString(THColorText(FSelected));
end;

procedure TTHColorPicker.AccPress(Part: Integer);
begin
  Click;
end;

procedure TTHColorPicker.Paint;

  procedure DrawChevron(const AR: TRect);
  var
    C: TColor;
  begin
    if Enabled then
      C := THTheme.Text
    else
      C := THTheme.TextDisabled;
    DrawSymbol(Canvas.Handle, Types.Rect(AR.Right - Sc(22), AR.Top, AR.Right - 4, AR.Bottom),
      GLYPH_CHEVRON_DOWN, ColorToRGB(C), -Sc(9), False);
  end;

var
  R, S: TRect;
  Border: TColor;
  T: string;
  Y: Integer;
begin
  R := ClientRect;
  // the shape of the combo boxes (TTHComboBox): rounded, an accent line at
  // the bottom when focused
  if Parent <> nil then
    Canvas.Brush.Color := Parent.Brush.Color
  else
    Canvas.Brush.Color := THTheme.Window;
  Canvas.FillRect(R);
  if not Enabled then
    Canvas.Brush.Color := THTheme.BtnFillDisabled
  else if FHot then
    Canvas.Brush.Color := THTheme.BtnHot
  else
    Canvas.Brush.Color := THTheme.Surface;
  Border := THTheme.BtnBorder;
  Canvas.Pen.Color := Border;
  Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, 8, 8);
  if Enabled and Focused then
  begin
    Canvas.Pen.Color := THTheme.AccFill;
    Canvas.Pen.Width := 2;
    Canvas.MoveTo(R.Left + 3, R.Bottom - 1);
    Canvas.LineTo(R.Right - 3, R.Bottom - 1);
    Canvas.Pen.Width := 1;
  end;
  // swatch
  S := Types.Rect(R.Left + 4, R.Top + 4, R.Left + 4 + 2 * (R.Bottom - R.Top - 8), R.Bottom - 4);
  if Enabled then
    DrawSwatch(Canvas, S, FSelected)
  else
  begin
    Canvas.Brush.Color := SWATCH_FRAME;
    Canvas.FrameRect(S);
  end;
  // text
  Canvas.Brush.Style := bsClear;
  Canvas.Font := Font;
  if Enabled then
  begin
    Canvas.Font.Color := THTheme.Text;
    T := THColorText(FSelected);
  end
  else
  begin
    Canvas.Font.Color := THTheme.TextDisabled;
    T := '';
  end;
  Y := (R.Top + R.Bottom - Canvas.TextHeight('Xg')) div 2;
  Canvas.TextOut(S.Right + 8, Y, T);
  // chevron of the windows symbol font
  DrawChevron(R);
  Canvas.Brush.Style := bsSolid;
end;

procedure TTHColorPicker.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if CanFocus then
    SetFocus;
  inherited MouseDown(Button, Shift, X, Y);
end;

procedure TTHColorPicker.MouseEnter;
begin
  inherited MouseEnter;
  FHot := True;
  Invalidate;
end;

procedure TTHColorPicker.MouseLeave;
begin
  inherited MouseLeave;
  FHot := False;
  Invalidate;
end;

procedure TTHColorPicker.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TTHColorPicker.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

procedure TTHColorPicker.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if (Key in [VK_SPACE, VK_RETURN, VK_F4]) or ((Key = VK_DOWN) and (ssAlt in Shift)) then
  begin
    Key := 0;
    Execute;
  end
  else
    inherited KeyDown(Key, Shift);
end;

procedure TTHColorPicker.Click;
begin
  inherited Click;
  if Enabled and not (csDesigning in ComponentState) then
    Execute;
end;

function TTHColorPicker.Execute: Boolean;
var
  C: TColor;
begin
  Result := THPickColorAt(FSelected, cbIncludeNone in FStyle, Self, C);
  if Result and (C <> FSelected) then
  begin
    Selected := C;
    if Assigned(FOnSelect) then
      FOnSelect(Self);
  end;
end;

end.
