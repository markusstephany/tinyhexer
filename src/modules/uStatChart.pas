(*
  Tiny Hexer - chart control of the statistics dialog
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a small x/y chart on an offscreen bitmap: a world rectangle, two axes with
  ticks, labels and arrows, and lines in world coordinates. the plot area
  leaves room for the tick labels, ticks are powers of ten (about eight per
  axis, every quarter labelled), the scale is rounded to three significant
  digits, and lines are clipped to the plot area.
*)

unit uStatChart;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Controls, Graphics;

type
  TStatChart = class(TGraphicControl)
  private
    FBitmap: TBitmap;
    FPen: TPen;
    FBrush: TBrush;
    FAxes: Boolean;
    FX1, FXW, FY1, FYW: Extended;    // world
    FAX, FBX, FAY, FBY: Extended;    // screen = b + a * world
    FPlot: TRect;                    // plot area (clip rect for lines)
    FSnapX1, FSnapX2, FSnapY1, FSnapY2: Extended;
    FSvg: TStringList;               // the drawing as svg, see BeginSvg
    FSvgClass: string;               // of the next lines
    FSvgClip: Boolean;               // lines are clipped to the plot area
    FXLabel: string;
    procedure SvgLine(X1, Y1, X2, Y2: Integer; const Extra: string = '');
    procedure Seg(X1, Y1, X2, Y2: Integer);
    procedure Txt(X, Y: Integer; const S: string);
    procedure Layout;
    procedure SetClip(const R: TRect);
    procedure ToScreen(X, Y: Extended; out XS, YS: Integer);
    function TickLabelWidth(A1, A2: Extended): Integer;
    procedure PrepareCanvas;
    procedure PolyLine(X1, Y1, X2, Y2: Extended);
  protected
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Clear;
    procedure SetWorld(X1, Y1, X2, Y2: Extended);
    procedure DrawAxes(const XLabel, YLabel: string; Arrows: Boolean = True);
    procedure DrawLine(X1, Y1, X2, Y2: Extended);
    // a line over the whole width, two pixels high; Dash: 0 or the length of a dash
    procedure DrawLevel(Y: Extended; Color: TColor; Dash: Integer; const AClass: string = '');
    { record the following drawing (from Clear on) as svg as well, with classes for other
      colours: back, text, axis, bar and AClass of DrawLevel }
    procedure BeginSvg;
    function EndSvg: string;
    property Bitmap: TBitmap read FBitmap;
    property Pen: TPen read FPen;
    property Brush: TBrush read FBrush;
  published
    property Align;
    property Font;
    property OnResize;
  end;

// a number of the statistics dialog: at most 15 significant digits (all a
// double holds, so no binary noise like 0.402000000000000024), '.' as the
// decimal separator, no trailing zeros
function StatNumberText(Value: Extended): string;
function TickText(V, Step: Extended): string;

implementation

uses
  Math, THGdiColors, THHtml;

const
  ScreenLimit = 22000;

function StatNumberText(Value: Extended): string;
var
  F: TFormatSettings;
begin
  F := DefaultFormatSettings;
  F.DecimalSeparator := '.';
  Result := FloatToStrF(Value, ffGeneral, 15, 0, F);
end;

// a tick of an axis, whole numbers in full up to a billion; Step: the distance of the ticks
function TickText(V, Step: Extended): string;
var
  F: TFormatSettings;
begin
  if Abs(V) < Step / 2 then
    Exit('0');
  F := DefaultFormatSettings;
  F.DecimalSeparator := '.';
  if (Abs(V) < 1E10) and (Step >= 1E-4) then
    Result := FloatToStrF(V, ffGeneral, 12, 0, F)
  else
    Result := StringReplace(FloatToStrF(V, ffGeneral, 3, 1, F), 'E+', 'E', []);
end;

// power of ten for about eight ticks over Range
function TickStep(Range: Extended): Extended;
var
  L: Extended;
begin
  L := Log10(0.125 * Abs(Range));
  Result := IntPower(10, Floor(L));
end;

// Value = Mant * 10^Expo with 1 <= Mant < 10 (Value > 0)
procedure Decompose(Value: Extended; out Expo: Integer; out Mant: Extended);
begin
  Expo := Floor(Log10(Value));
  Mant := Value / IntPower(10, Expo);
end;

{ TStatChart }

constructor TStatChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  FBitmap := TBitmap.Create;
  FPen := TPen.Create;
  FBrush := TBrush.Create;
  FX1 := 0;
  FXW := 1;
  FY1 := 0;
  FYW := 1;
  Width := 30;
  Height := 30;
end;

destructor TStatChart.Destroy;
begin
  FSvg.Free;
  FBrush.Free;
  FPen.Free;
  FBitmap.Free;
  inherited Destroy;
end;

procedure TStatChart.PrepareCanvas;
begin
  if (FBitmap.Width <> Width) or (FBitmap.Height <> Height) then
    FBitmap.SetSize(Max(Width, 1), Max(Height, 1));
  FBitmap.Canvas.Font.Assign(Font);
  FBitmap.Canvas.Pen.Assign(FPen);
  FBitmap.Canvas.Brush.Assign(FBrush);
end;

procedure TStatChart.Resize;
begin
  if (Width > 0) and (Height > 0) then
  begin
    PrepareCanvas;
    Layout;
    Invalidate;
  end;
  inherited Resize;
end;

procedure TStatChart.Paint;
begin
  Canvas.Draw(0, 0, FBitmap);
end;

procedure TStatChart.SetClip(const R: TRect);
var
  Rgn: HRGN;
begin
  Rgn := CreateRectRgnIndirect(R);
  try
    SelectClipRgn(FBitmap.Canvas.Handle, Rgn);
  finally
    DeleteObject(Rgn);
  end;
  FSvgClip := EqualRect(R, FPlot);
end;

procedure TStatChart.BeginSvg;
begin
  FreeAndNil(FSvg);
  FSvg := TStringList.Create;
end;

function TStatChart.EndSvg: string;
begin
  Result := '';
  if FSvg = nil then
    Exit;
  Result := Format('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" ' +
    'viewBox="0 0 %0:d %1:d" font-family="%2:s"><defs><clipPath id="plot">' +
    '<rect x="%3:d" y="%4:d" width="%5:d" height="%6:d"/></clipPath></defs>',
    [Width, Height, HtmlEscape(Font.Name), FPlot.Left, FPlot.Top, FPlot.Right - FPlot.Left,
    FPlot.Bottom - FPlot.Top]) + FSvg.Text + '</svg>';
  FreeAndNil(FSvg);
end;

procedure TStatChart.SvgLine(X1, Y1, X2, Y2: Integer; const Extra: string);
var
  S: string;
begin
  if FSvg = nil then
    Exit;
  S := Format('<line x1="%d.5" y1="%d.5" x2="%d.5" y2="%d.5" stroke="%s" class="%s"',
    [X1, Y1, X2, Y2, ColorToHtml(FBitmap.Canvas.Pen.Color), FSvgClass]);
  if Extra <> '' then
    S := S + ' ' + Extra;
  if FSvgClip then
    S := S + ' clip-path="url(#plot)"';
  FSvg.Add(S + '/>');
end;

// a line segment on the bitmap (with its end point) and in the svg
procedure TStatChart.Seg(X1, Y1, X2, Y2: Integer);
begin
  FBitmap.Canvas.MoveTo(X1, Y1);
  FBitmap.Canvas.LineTo(X2, Y2);
  SvgLine(X1, Y1, X2, Y2);
end;

procedure TStatChart.Txt(X, Y: Integer; const S: string);
var
  C: TCanvas;
begin
  C := FBitmap.Canvas;
  C.TextOut(X, Y, S);
  if FSvg <> nil then
    FSvg.Add(Format('<text x="%d" y="%d" font-size="%dpt" fill="%s" class="text">%s</text>',
      [X, Y + C.TextHeight(S) * 4 div 5, C.Font.Size, ColorToHtml(C.Font.Color), HtmlEscape(S)]));
end;

procedure TStatChart.Clear;
begin
  PrepareCanvas;
  SetClip(Rect(0, 0, FBitmap.Width, FBitmap.Height));
  FBitmap.Canvas.FillRect(Rect(0, 0, FBitmap.Width, FBitmap.Height));
  if FSvg <> nil then
  begin
    FSvg.Clear;
    FSvg.Add(Format('<rect width="%d" height="%d" fill="%s" class="back"/>', [Width, Height,
      ColorToHtml(FBitmap.Canvas.Brush.Color)]));
  end;
  SetClip(FPlot);
  Invalidate;
end;

function TStatChart.TickLabelWidth(A1, A2: Extended): Integer;
var
  Step: Extended;
  First, Count, I: Integer;
  C: TCanvas;
begin
  Result := 0;
  Step := TickStep(A2 - A1);
  if Abs(A1 / Step) >= MaxInt then
    Exit;
  Count := Max(Round((A2 - A1) / Step) div 4, 1);
  First := Floor(A1 / Step / Count);
  C := FBitmap.Canvas;
  C.Font.Size := C.Font.Size - 1;
  try
    for I := 0 to 4 do
      Result := Max(Result, C.TextWidth(TickText((First + I) * Count * Step, Step)));
  finally
    C.Font.Size := C.Font.Size + 1;
  end;
end;

// world to screen mapping; with axes the plot area leaves room for the labels
procedure TStatChart.Layout;
var
  PW, PH, PX, PY, TH, Expo: Integer;
  M: Extended;
  C: TCanvas;
begin
  C := FBitmap.Canvas;
  if FAxes then
  begin
    TH := C.TextHeight('-1.234');
    PX := 10 + TickLabelWidth(FY1, FY1 + FYW);
    // half of the last number, then the name of the axis
    PW := Width - PX - TickLabelWidth(FX1, FX1 + FXW) div 2 - C.TextWidth(FXLabel) - 10;
    PY := 2 * TH - TH div 8;
    PH := Height - 3 * TH - TH div 2;
  end
  else
  begin
    PX := 0;
    PW := Width;
    PY := 0;
    PH := Height;
  end;
  // scales rounded to three significant digits
  Decompose(FXW / PW, Expo, M);
  FAX := IntPower(10, 3 - Expo) / Round(1000 * M);
  FBX := PX + Round(0.5 * (PW - FAX * (2 * FX1 + FXW)));
  Decompose(FYW / PH, Expo, M);
  FAY := -IntPower(10, 3 - Expo) / Round(1000 * M);
  FBY := Height - PY - Round(0.5 * (PH + FAY * (2 * FY1 + FYW)));
  FSnapX1 := (PX - FBX) / FAX;
  FSnapX2 := (PX + PW - FBX) / FAX;
  FSnapY1 := (Height - PY - FBY) / FAY;
  FSnapY2 := (Height - PY - PH - FBY) / FAY;
  if FAxes then
    FPlot := Rect(PX + 1, Height - PY - PH, PX + PW + 1, Height - PY)
  else
    FPlot := Rect(0, 0, Width, Height);
end;

procedure TStatChart.SetWorld(X1, Y1, X2, Y2: Extended);
const
  // the width, the scales and 2 * start + width must stay below the largest
  // float (MaxDouble on win64: Extended is Double there)
  WorldLimit = MaxFloat / 8;
  // a smaller width overflows the scale
  MinWidth = 1E-300;
begin
  X1 := EnsureRange(X1, -WorldLimit, WorldLimit);
  X2 := EnsureRange(X2, -WorldLimit, WorldLimit);
  Y1 := EnsureRange(Y1, -WorldLimit, WorldLimit);
  Y2 := EnsureRange(Y2, -WorldLimit, WorldLimit);
  if X2 - X1 < MinWidth then
    X2 := X1 + MinWidth;
  if Y2 - Y1 < MinWidth then
    Y2 := Y1 + MinWidth;
  FX1 := X1;
  FXW := X2 - X1;
  FY1 := Y1;
  FYW := Y2 - Y1;
  PrepareCanvas;
  Layout;
end;

procedure TStatChart.ToScreen(X, Y: Extended; out XS, YS: Integer);
begin
  XS := Round(EnsureRange(FBX + FAX * X, -ScreenLimit, ScreenLimit));
  YS := Round(EnsureRange(FBY + FAY * Y, -ScreenLimit, ScreenLimit));
end;

procedure TStatChart.DrawLine(X1, Y1, X2, Y2: Extended);
begin
  FBitmap.Canvas.Pen.Assign(FPen);
  FSvgClass := 'bar';
  PolyLine(X1, Y1, X2, Y2);
end;

procedure TStatChart.DrawLevel(Y: Extended; Color: TColor; Dash: Integer; const AClass: string);
var
  XS, YS, X: Integer;
  S: string;
begin
  ToScreen(FX1, Y, XS, YS);
  FBitmap.Canvas.Pen.Color := Color;
  // gdi has no dashes wider than a pixel
  FBitmap.Canvas.Brush.Style := bsSolid;
  FBitmap.Canvas.Brush.Color := Color;
  if Dash = 0 then
    FBitmap.Canvas.FillRect(FPlot.Left, YS - 1, FPlot.Right, YS + 1)
  else
  begin
    X := FPlot.Left;
    while X < FPlot.Right do
    begin
      FBitmap.Canvas.FillRect(X, YS - 1, Min(X + Dash, FPlot.Right), YS + 1);
      Inc(X, Dash + 4);
    end;
  end;
  S := 'stroke-width="2"';
  FSvgClass := AClass;
  if Dash > 0 then
    S := S + Format(' stroke-dasharray="%d 4"', [Dash]);
  SvgLine(FPlot.Left, YS, FPlot.Right, YS, S);
  FBitmap.Canvas.Brush.Assign(FBrush);
  Invalidate;
end;

// line with the current pen of the bitmap
procedure TStatChart.PolyLine(X1, Y1, X2, Y2: Extended);
var
  P: array[0..2] of TPoint;
begin
  ToScreen(X1, Y1, P[0].X, P[0].Y);
  ToScreen(X2, Y2, P[1].X, P[1].Y);
  P[2] := P[0]; // back to the start: both end points are drawn
  FBitmap.Canvas.Polyline(P);
  SvgLine(P[0].X, P[0].Y, P[1].X, P[1].Y);
  Invalidate;
end;

procedure TStatChart.DrawAxes(const XLabel, YLabel: string; Arrows: Boolean);
var
  C: TCanvas;
  Step: Extended;
  First, Count, I, XS, YS: Integer;
  S: string;
begin
  PrepareCanvas;
  FAxes := True;
  FXLabel := XLabel;
  Layout;
  C := FBitmap.Canvas;
  SetClip(Rect(0, 0, FBitmap.Width, FBitmap.Height));
  C.Brush.Style := bsClear;
  C.Pen.Style := psSolid;
  C.Pen.Width := 1;
  FSvgClass := 'axis';
  C.Pen.Color := Font.Color;   // the axes in the colour of their labels
  // x axis
  PolyLine(FSnapX1, FSnapY1, FSnapX2, FSnapY1);
  Step := TickStep(FXW);
  if Abs(FX1 / Step) < MaxInt then
  begin
    First := Round(FX1 / Step);
    while First * Step < FX1 do
      Inc(First);
    Count := Round(FXW / Step);
    C.Font.Size := C.Font.Size - 1;
    if Count <= 2000 then
    begin
      I := First;
      repeat
        ToScreen(I * Step, FSnapY1, XS, YS);
        Seg(XS, YS, XS, YS + 4);
        // from 0 on, so 0 has a number whenever it is there
        if I mod (Count div 4) = 0 then
        begin
          S := TickText(I * Step, Step);
          Txt(XS - C.TextWidth(S) div 2, YS + 6, S);
          Seg(XS, YS, XS, YS + 6);
        end;
        Inc(I);
      until I * Step > FX1 + FXW;
    end;
    C.Font.Size := C.Font.Size + 1;
  end;
  ToScreen(FSnapX2, FSnapY1, XS, YS);
  if Arrows then
  begin
    Seg(XS - 6, YS - 6, XS, YS);
    Seg(XS - 6, YS + 6, XS, YS);
  end;
  Txt(Width - C.TextWidth(XLabel) - 2, Height - C.TextHeight(XLabel) - 2, XLabel);
  // y axis
  PolyLine(FSnapX1, FSnapY1, FSnapX1, FSnapY2);
  Step := TickStep(FYW);
  if Abs(FY1 / Step) < MaxInt then
  begin
    First := Round(FY1 / Step);
    while First * Step < FY1 do
      Inc(First);
    Count := Round(FYW / Step);
    C.Font.Size := C.Font.Size - 1;
    if Count <= 2000 then
    begin
      I := First;
      repeat
        ToScreen(FSnapX1, I * Step, XS, YS);
        Seg(XS, YS, XS - 4, YS);
        // from 0 on, so 0 has a number whenever it is there
        if I mod (Count div 4) = 0 then
        begin
          S := TickText(I * Step, Step);
          Txt(XS - C.TextWidth(S) - 6, YS - C.TextHeight(S) div 2, S);
          Seg(XS, YS, XS - 6, YS);
        end;
        Inc(I);
      until I * Step > FY1 + FYW;
    end;
    C.Font.Size := C.Font.Size + 1;
  end;
  ToScreen(FSnapX1, FSnapY2, XS, YS);
  if Arrows then
  begin
    Seg(XS + 6, YS + 6, XS, YS);
    Seg(XS - 6, YS + 6, XS, YS);
  end;
  Txt(2, 2, YLabel);
  C.Pen.Assign(FPen);
  C.Brush.Assign(FBrush);
  SetClip(FPlot);
  Invalidate;
end;

end.
