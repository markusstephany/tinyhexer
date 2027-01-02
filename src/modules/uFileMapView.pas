(*
  Tiny Hexer - the picture of the file map and its legend
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uFileMapView;

{$mode delphi}

interface

uses
  Windows, Messages, Types, Classes, Controls, Graphics, Forms, LMessages, THAccessible, uFileMap;

type
  // mcValue: the calculation has a data type
  TMapColors = (mcKind, mcEntropy, mcValue);

  // Cell: the one clicked or dragged to; Anchor: where the button went down
  TMapPickEvent = procedure(Sender: TObject; Anchor, Cell: Integer; Released: Boolean) of object;
  TMapZoomEvent = procedure(Sender: TObject; Cell: Integer; ZoomIn: Boolean) of object;

  TFileMapView = class(TCustomControl)
  private
    FCalc: TMapCalc;
    FScale: Integer;
    FColors: TMapColors;
    // the colour of each cell, in lines
    FBase: array of LongWord;
    // the picture as shown, with the marks
    FShown: array of LongWord;
    FShownPart: TRect;
    FStale: Boolean;
    // rows of a fixed length may be larger than the control: the pixels left out
    FOffset: TPoint;
    FInBars: Boolean;
    FDone: Integer;          // cells in FBase
    FLo, FHi: Double;        // the ends of the scale of mcValue
    FHasRange: Boolean;
    FRanged: Integer;        // cells ready when they were found
    FOnRange: TNotifyEvent;
    FFirst, FLast: Int64;    // the selection of the editor, or its cursor twice
    FSelected: Boolean;
    FAnchor, FPicked: Integer;
    FOnPick: TMapPickEvent;
    FOnZoom: TMapZoomEvent;
    procedure SetColors(Value: TMapColors);
    procedure FindRange;
    // Part of the enlarged picture
    procedure Compose(var Pixels: array of LongWord; const Part: TRect; AScale: Integer;
      Marks: Boolean);
    function PictureSize: TSize;
    function ShownPart: TRect;
    function Origin: TPoint;
    function CanScroll: Boolean;
    procedure UpdateBars;
    procedure Scroll(Bar, Code: Integer);
    procedure WMVScroll(var Msg: TWMVScroll); message WM_VSCROLL;
    procedure WMHScroll(var Msg: TWMHScroll); message WM_HSCROLL;
    function CellColor(Cell: Integer): LongWord;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure CMHintShow(var Message: TLMessage); message CM_HINTSHOW;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // takes it over and frees the one before; nil: an empty picture
    procedure SetCalc(ACalc: TMapCalc);
    procedure SetScale(Value: Integer);
    // Cell stays where it is, as far as possible
    procedure ZoomTo(Value, Cell: Integer);
    procedure ScrollTo(X, Y: Integer);
    // scrolls if the cell cannot be seen
    procedure ShowCell(Cell: Integer);
    // more cells are ready
    procedure CellsReady;
    // the colours of the design have changed
    procedure Recolor;
    // Last is included; not Selected: the cursor is at First
    procedure ShowRange(First, Last: Int64; Selected: Boolean);
    // the cell at a point of the control, Nearest: also beside the picture
    function CellAt(X, Y: Integer; Nearest: Boolean = False): Integer;
    // the middle of a cell in the control
    function CellPoint(Cell: Integer): TPoint;
    function CellText(Cell: Integer): string;
    // without the marks: pixels of 32 bits, lines from the top
    procedure GetPicture(out AWidth, AHeight: Integer; out Pixels: TLongWordDynArray);
    procedure SavePng(Stream: TStream);
    // the data of CF_DIB
    function AsDib: RawByteString;
    property Calc: TMapCalc read FCalc;
    property Colors: TMapColors read FColors write SetColors;
    property OnPick: TMapPickEvent read FOnPick write FOnPick;
    property Lo: Double read FLo;
    property Hi: Double read FHi;
    // are there values at all
    property HasRange: Boolean read FHasRange;
    // Lo and Hi are others
    property OnRange: TNotifyEvent read FOnRange write FOnRange;
    property OnZoom: TMapZoomEvent read FOnZoom write FOnZoom;
  end;

  { what the colours mean; as high as it needs }
  TMapLegend = class(TGraphicControl)
  private
    FColors: TMapColors;
    FLow, FHigh, FNote: string;
    procedure SetColors(Value: TMapColors);
    procedure SetNote(const Value: string);
    // draws, or only measures with DC 0
    function Draw(AWidth: Integer; Measure: Boolean): Integer;
  protected
    procedure Paint; override;
    procedure Resize; override;
  public
    procedure Arrange;
    // the ends of the scale of mcValue
    procedure SetEnds(const ALow, AHigh: string);
    property Colors: TMapColors read FColors write SetColors;
    // a line below the colours
    property Note: string read FNote write SetNote;
  end;

function MapKindName(Kind: TByteKind): string;
// Entropy: bits per byte
function MapEntropyColor(Entropy: Single): COLORREF;
// a value or the mean of some
function MapNumberText(const V: Double): string;

implementation

uses
  SysUtils, Math, LCLType, FPImage, FPWritePNG, THThemeCore, THGdi, uDataConv;

const
  // the names of the picture for screen readers
  ROLE_SYSTEM_GRAPHIC = $28;
  // pixels saved or copied
  MAX_PICTURE = 1 shl 25;

resourcestring
  STR_KIND_ZERO = '0x00';
  STR_KIND_FULL = '0xFF';
  STR_KIND_TEXT = 'Text';
  STR_KIND_CONTROL = 'Control characters';
  STR_KIND_OTHER = 'Other bytes';
  STR_MAP_NAME = 'File map';
  STR_MAP_POS = 'Position %s';
  STR_MAP_RANGE = 'Position %s - %s (%s bytes)';
  STR_MAP_MOSTLY = 'Mostly: %s';
  STR_MAP_ENTROPY = 'Entropy: %s bits per byte';
  STR_MAP_ENTROPY_AROUND = 'Entropy: %s bits per byte (%d bytes around)';
  STR_MAP_VALUE = 'Value: %s';
  STR_MAP_MEAN = 'Mean: %s';
  STR_MAP_NONUMBER = 'no number';
  STR_MAP_LOW = '0 uniform';
  STR_MAP_HIGH = '8 random';

function MapKindName(Kind: TByteKind): string;
begin
  case Kind of
    bkZero: Result := STR_KIND_ZERO;
    bkFull: Result := STR_KIND_FULL;
    bkText: Result := STR_KIND_TEXT;
    bkControl: Result := STR_KIND_CONTROL;
  else
    Result := STR_KIND_OTHER;
  end;
end;

function KindColor(Kind: TByteKind): COLORREF;
begin
  case Kind of
    bkZero: Result := ColorToRGB(THTheme.MapZero);
    bkFull: Result := ColorToRGB(THTheme.MapFull);
    bkText: Result := ColorToRGB(THTheme.MapText);
    bkControl: Result := ColorToRGB(THTheme.MapControl);
  else
    Result := ColorToRGB(THTheme.MapOther);
  end;
end;

function MapNumberText(const V: Double): string;
var
  F: TFormatSettings;
begin
  if IsNan(V) then
    Exit(STR_MAP_NONUMBER);
  F := DefaultFormatSettings;
  F.DecimalSeparator := '.';
  if (Abs(V) < 1E12) and (Frac(V) = 0) then
    Result := FloatToStrF(V, ffFixed, 15, 0, F)
  else
    Result := FloatToStrF(V, ffGeneral, 6, 0, F);
end;

// P: 0..1
function ScaleColor(P: Single): COLORREF;
var
  i: Integer;
begin
  P := EnsureRange(P, 0, 1) * High(THTheme.MapScale);
  i := Min(Trunc(P), High(THTheme.MapScale) - 1);
  Result := BlendRgb(ColorToRGB(THTheme.MapScale[i]), ColorToRGB(THTheme.MapScale[i + 1]), P - i);
end;

function MapEntropyColor(Entropy: Single): COLORREF;
begin
  Result := ScaleColor(Entropy / 8);
end;

// a pixel of a bitmap of windows: blue is the lowest byte
function PixelOf(C: COLORREF): LongWord;
begin
  Result := (C and $FF) shl 16 or (C and $FF00) or (C shr 16 and $FF);
end;

{ TFileMapView }

constructor TFileMapView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque, csCaptureMouse];
  ShowHint := True;
  TabStop := True;
  FScale := 1;
  FAnchor := -1;
  FFirst := -1;
end;

destructor TFileMapView.Destroy;
begin
  FCalc.Free;
  inherited Destroy;
end;

procedure TFileMapView.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe);
  UpdateBars;
end;

procedure TFileMapView.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_GRAPHIC;
  Info.State := STATE_SYSTEM_READONLY;
  Info.Name := UnicodeString(STR_MAP_NAME);
  if (FCalc <> nil) and (FFirst >= 0) then
    Info.Value := UnicodeString(CellText(FCalc.Layout.CellOf(FFirst)));
end;

procedure TFileMapView.SetCalc(ACalc: TMapCalc);
var
  Top: Int64;
begin
  FAnchor := -1;
  // the same data stay at the top when the rows get another length
  Top := -1;
  if CanScroll and (FOffset.Y > 0) then
    Top := FCalc.Layout.CellStart(FOffset.Y div FScale * FCalc.Layout.Cols);
  if ACalc <> FCalc then
    FCalc.Free;
  FCalc := ACalc;
  if FCalc <> nil then
    FScale := FCalc.Layout.Scale;
  if CanScroll and (Top >= 0) then
    FOffset.Y := FCalc.Layout.PointOf(Max(FCalc.Layout.CellOf(Top), 0)).Y * FScale
  else
    FOffset := Point(0, 0);
  UpdateBars;
  Recolor;
end;

procedure TFileMapView.SetScale(Value: Integer);
begin
  if Value = FScale then
    Exit;
  FScale := Value;
  FStale := True;
  UpdateBars;
  Invalidate;
end;

procedure TFileMapView.ZoomTo(Value, Cell: Integer);
var
  P, Q: TPoint;
begin
  P := CellPoint(Cell);
  SetScale(Value);
  Q := CellPoint(Cell);
  ScrollTo(FOffset.X + Q.X - P.X, FOffset.Y + Q.Y - P.Y);
end;

function TFileMapView.CanScroll: Boolean;
begin
  Result := (FCalc <> nil) and (FCalc.Layout.PerRow > 0);
end;

procedure TFileMapView.ScrollTo(X, Y: Integer);
var
  Size: TSize;
begin
  if not CanScroll then
  begin
    X := 0;
    Y := 0;
  end
  else
  begin
    Size := PictureSize;
    X := EnsureRange(X, 0, Max(Size.cx - ClientWidth, 0));
    Y := EnsureRange(Y, 0, Max(Size.cy - ClientHeight, 0));
  end;
  if (X = FOffset.X) and (Y = FOffset.Y) then
    Exit;
  FOffset := Point(X, Y);
  if HandleAllocated then
  begin
    SetScrollPos(Handle, SB_HORZ, X, True);
    SetScrollPos(Handle, SB_VERT, Y, True);
  end;
  Invalidate;
end;

procedure TFileMapView.ShowCell(Cell: Integer);
var
  P: TPoint;
begin
  if not CanScroll or (Cell < 0) or (FAnchor >= 0) then
    Exit;
  P := CellPoint(Cell);
  if not PtInRect(ClientRect, P) then
    ScrollTo(FOffset.X + P.X - EnsureRange(P.X, FScale, Max(ClientWidth - FScale, FScale)),
      FOffset.Y + P.Y - EnsureRange(P.Y, FScale, Max(ClientHeight - FScale, FScale)));
end;

procedure TFileMapView.UpdateBars;

  procedure Bar(Which: Integer; Shown: Boolean; All, Page, Pos: Integer);
  var
    SI: Windows.TScrollInfo;
  begin
    ShowScrollBar(Handle, Which, Shown);
    if not Shown then
      Exit;
    SI := Default(Windows.TScrollInfo);
    SI.cbSize := SizeOf(SI);
    SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
    SI.nMax := All - 1;
    SI.nPage := Max(Page, 1);
    SI.nPos := Pos;
    Windows.SetScrollInfo(Handle, Which, SI, True);
  end;

var
  Size: TSize;
  Vert, Horz: Boolean;
  BarW, BarH: Integer;
begin
  // a bar changes the size of the client area
  if not HandleAllocated or FInBars then
    Exit;
  FInBars := True;
  try
    Vert := False;
    Horz := False;
    Size := Default(TSize);
    BarW := GetSystemMetrics(SM_CXVSCROLL);
    BarH := GetSystemMetrics(SM_CYHSCROLL);
    if CanScroll then
    begin
      Size := PictureSize;
      Vert := Size.cy > Height;
      Horz := Size.cx > Width - IfThen(Vert, BarW);
      Vert := Size.cy > Height - IfThen(Horz, BarH);
    end;
    ShowScrollBar(Handle, SB_VERT, Vert);
    ShowScrollBar(Handle, SB_HORZ, Horz);
    ScrollTo(FOffset.X, FOffset.Y);
    Bar(SB_VERT, Vert, Size.cy, ClientHeight, FOffset.Y);
    Bar(SB_HORZ, Horz, Size.cx, ClientWidth, FOffset.X);
  finally
    FInBars := False;
  end;
end;

procedure TFileMapView.Resize;
begin
  UpdateBars;
  inherited Resize;
end;

procedure TFileMapView.Scroll(Bar, Code: Integer);
var
  SI: Windows.TScrollInfo;
  P, Line, Page: Integer;
begin
  SI := Default(Windows.TScrollInfo);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_ALL;
  if not Windows.GetScrollInfo(Handle, Bar, SI) then
    Exit;
  P := SI.nPos;
  Line := Max(MulDiv(16, Font.PixelsPerInch, 96), FScale);
  Page := Max(Integer(SI.nPage) - Line, Line);
  case Code of
    SB_LINEUP: Dec(P, Line);
    SB_LINEDOWN: Inc(P, Line);
    SB_PAGEUP: Dec(P, Page);
    SB_PAGEDOWN: Inc(P, Page);
    SB_THUMBTRACK, SB_THUMBPOSITION: P := SI.nTrackPos;
    SB_TOP: P := 0;
    SB_BOTTOM: P := SI.nMax;
  end;
  if Bar = SB_VERT then
    ScrollTo(FOffset.X, P)
  else
    ScrollTo(P, FOffset.Y);
end;

procedure TFileMapView.WMVScroll(var Msg: TWMVScroll);
begin
  Scroll(SB_VERT, Msg.ScrollCode);
  Msg.Result := 0;
end;

procedure TFileMapView.WMHScroll(var Msg: TWMHScroll);
begin
  Scroll(SB_HORZ, Msg.ScrollCode);
  Msg.Result := 0;
end;

procedure TFileMapView.SetColors(Value: TMapColors);
begin
  if Value = FColors then
    Exit;
  FColors := Value;
  Recolor;
end;

function TFileMapView.CellColor(Cell: Integer): LongWord;
begin
  case FColors of
    mcKind: Result := PixelOf(KindColor(FCalc.Cells[Cell].Kind));
    mcEntropy: Result := PixelOf(MapEntropyColor(FCalc.Cells[Cell].Entropy));
  else
    if (FCalc.DataType = nil) or IsNan(FCalc.Cells[Cell].Value) then
      // a gray, the scale has none
      Result := PixelOf(ColorToRGB(THTheme.TextSecondary))
    else
      Result := PixelOf(ScaleColor(ScalePosition(FCalc.Cells[Cell].Value, FLo, FHi)));
  end;
end;

// the colours of all cells depend on it: not for each piece of the calculation
procedure TFileMapView.FindRange;
begin
  if (FCalc = nil) or (FColors <> mcValue) or (FRanged = FCalc.Ready) or
    (FCalc.Ready < FCalc.Layout.Count) and (FCalc.Ready < Int64(2) * FRanged) then
    Exit;
  FRanged := FCalc.Ready;
  FHasRange := FCalc.GetRange(FLo, FHi);
  FDone := 0;
  if Assigned(FOnRange) then
    FOnRange(Self);
end;

procedure TFileMapView.Recolor;
var
  i: Integer;
  Back: LongWord;
begin
  if FCalc = nil then
    FBase := nil
  else
    SetLength(FBase, FCalc.Layout.Cols * FCalc.Layout.Rows);
  Back := PixelOf(ColorToRGB(THTheme.PreviewBack));
  for i := 0 to High(FBase) do
    FBase[i] := Back;
  FDone := 0;
  FRanged := 0;
  CellsReady;
end;

procedure TFileMapView.CellsReady;
begin
  FindRange;
  if FCalc <> nil then
    while FDone < FCalc.Ready do
    begin
      FBase[FCalc.Layout.PlaceOf(FDone)] := CellColor(FDone);
      Inc(FDone);
    end;
  FStale := True;
  Invalidate;
end;

procedure TFileMapView.ShowRange(First, Last: Int64; Selected: Boolean);
begin
  if (First = FFirst) and (Last = FLast) and (Selected = FSelected) then
    Exit;
  FFirst := First;
  FLast := Last;
  FSelected := Selected;
  FStale := True;
  Invalidate;
  AccChanged(Self, EVENT_OBJECT_VALUECHANGE);
end;

{ the cells enlarged. the marks are white with a black line beside it, so that
  they can be seen on each colour }
procedure TFileMapView.Compose(var Pixels: array of LongWord; const Part: TRect;
  AScale: Integer; Marks: Boolean);
const
  BLACK = $000000;
  WHITE = $FFFFFF;
var
  Cols, W, H, A, B: Integer;

  procedure Fill(X1, Y1, X2, Y2: Integer; C: LongWord);
  var
    X, Y: Integer;
  begin
    for Y := Max(Y1 - Part.Top, 0) to Min(Y2 - Part.Top, H) - 1 do
      for X := Max(X1 - Part.Left, 0) to Min(X2 - Part.Left, W) - 1 do
        Pixels[Y * W + X] := C;
  end;

  function IsIn(X, Y: Integer): Boolean;
  var
    Cell: Integer;
  begin
    Cell := FCalc.Layout.CellAt(X, Y);
    Result := (Cell >= A) and (Cell <= B);
  end;

  // Inner: the white line in the cells selected, else the black one around it
  procedure Frame(Inner: Boolean);
  var
    X, Y, L, T, D: Integer;
    C: LongWord;
  begin
    D := 0;
    C := WHITE;
    if not Inner then
    begin
      D := 1;
      C := BLACK;
    end;
    // the lines of a cell beside the part may be in it
    for Y := Max(Part.Top div AScale - 1, 0) to Min(Part.Bottom div AScale + 1, FCalc.Layout.Rows - 1) do
      for X := Max(Part.Left div AScale - 1, 0) to Min(Part.Right div AScale + 1, Cols - 1) do
        if IsIn(X, Y) then
        begin
          L := X * AScale;
          T := Y * AScale;
          if not IsIn(X - 1, Y) then
            Fill(L - D, T - D, L - D + 1, T + AScale + D, C);
          if not IsIn(X + 1, Y) then
            Fill(L + AScale - 1 + D, T - D, L + AScale + D, T + AScale + D, C);
          if not IsIn(X, Y - 1) then
            Fill(L - D, T - D, L + AScale + D, T - D + 1, C);
          if not IsIn(X, Y + 1) then
            Fill(L - D, T + AScale - 1 + D, L + AScale + D, T + AScale + D, C);
        end;
  end;

  procedure Cross(Cell: Integer);
  var
    P: TPoint;
    X, Y, Gap, Len, i: Integer;
    C: LongWord;
  begin
    P := FCalc.Layout.PointOf(Cell);
    X := P.X * AScale + AScale div 2;
    Y := P.Y * AScale + AScale div 2;
    Gap := AScale div 2 + 2;
    Len := Gap + 7;
    C := BLACK;
    for i := 1 downto 0 do
    begin
      Fill(X - Len - i, Y - i, X - Gap + i, Y + i + 1, C);
      Fill(X + Gap - i + 1, Y - i, X + Len + i + 1, Y + i + 1, C);
      Fill(X - i, Y - Len - i, X + i + 1, Y - Gap + i, C);
      Fill(X - i, Y + Gap - i + 1, X + i + 1, Y + Len + i + 1, C);
      C := WHITE;
    end;
  end;

var
  X, Y, Left: Integer;
  P, Src: PLongWord;
begin
  Cols := FCalc.Layout.Cols;
  W := Part.Width;
  H := Part.Height;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := @Pixels[0];
  for Y := Part.Top to Part.Bottom - 1 do
    if (Y = Part.Top) or (Y mod AScale = 0) then
    begin
      Src := @FBase[Y div AScale * Cols + Part.Left div AScale];
      // pixels of this cell
      Left := AScale - Part.Left mod AScale;
      for X := 1 to W do
      begin
        P^ := Src^;
        Inc(P);
        Dec(Left);
        if Left = 0 then
        begin
          Inc(Src);
          Left := AScale;
        end;
      end;
    end
    else
    begin
      Move((P - W)^, P^, W * SizeOf(P^));
      Inc(P, W);
    end;
  if not Marks or (FFirst < 0) or (FCalc.Layout.Count = 0) then
    Exit;
  if not FSelected then
  begin
    A := FCalc.Layout.CellOf(FFirst);
    if A >= 0 then
      Cross(A);
    Exit;
  end;
  // what lies beside the part shown is cut off
  if (FLast < FCalc.Layout.First) or (FFirst >= FCalc.Layout.First + FCalc.Layout.Length) then
    Exit;
  A := FCalc.Layout.CellOf(Max(FFirst, FCalc.Layout.First));
  B := FCalc.Layout.CellOf(Min(FLast, FCalc.Layout.First + FCalc.Layout.Length - 1));
  Frame(False);
  Frame(True);
end;

function TFileMapView.Origin: TPoint;
begin
  Result.X := Max((ClientWidth - PictureSize.cx) div 2, 0) - FOffset.X;
  Result.Y := Max((ClientHeight - PictureSize.cy) div 2, 0) - FOffset.Y;
end;

function TFileMapView.PictureSize: TSize;
begin
  Result.cx := FCalc.Layout.Cols * FScale;
  Result.cy := FCalc.Layout.Rows * FScale;
end;

function TFileMapView.ShownPart: TRect;
begin
  Result := Rect(FOffset.X, FOffset.Y, Min(PictureSize.cx, FOffset.X + ClientWidth),
    Min(PictureSize.cy, FOffset.Y + ClientHeight));
end;

procedure InitHeader(out Head: Windows.TBitmapInfoHeader; AWidth, AHeight: Integer);
begin
  Head := Default(Windows.TBitmapInfoHeader);
  Head.biSize := SizeOf(Head);
  Head.biWidth := AWidth;
  Head.biHeight := AHeight;
  Head.biPlanes := 1;
  Head.biBitCount := 32;
  Head.biCompression := BI_RGB;
end;

procedure TFileMapView.Paint;
var
  P: TPoint;
  Part: TRect;
  W, H: Integer;
  Info: Windows.TBitmapInfo;
begin
  if FCalc = nil then
  begin
    FillRgb(Canvas.Handle, ClientRect, ColorToRGB(THTheme.PreviewBack));
    Exit;
  end;
  Part := ShownPart;
  W := Max(Part.Width, 0);
  H := Max(Part.Height, 0);
  if FStale or (Part <> FShownPart) then
  begin
    SetLength(FShown, W * H);
    Compose(FShown, Part, FScale, True);
    FShownPart := Part;
    FStale := False;
  end;
  P := Origin;
  Inc(P.X, Part.Left);
  Inc(P.Y, Part.Top);
  // around it, not below it: it would flicker
  ExcludeClipRect(Canvas.Handle, P.X, P.Y, P.X + W, P.Y + H);
  FillRgb(Canvas.Handle, ClientRect, ColorToRGB(THTheme.PreviewBack));
  SelectClipRgn(Canvas.Handle, 0);
  Info := Default(Windows.TBitmapInfo);
  InitHeader(Info.bmiHeader, W, -H);
  if (W > 0) and (H > 0) then
    SetDIBitsToDevice(Canvas.Handle, P.X, P.Y, W, H, 0, 0, 0, H, @FShown[0], Info, DIB_RGB_COLORS);
end;

function TFileMapView.CellAt(X, Y: Integer; Nearest: Boolean): Integer;
var
  P: TPoint;
begin
  if (FCalc = nil) or (FCalc.Layout.Count = 0) then
    Exit(-1);
  P := Origin;
  X := Floor((X - P.X) / FScale);
  Y := Floor((Y - P.Y) / FScale);
  if Nearest then
  begin
    X := EnsureRange(X, 0, FCalc.Layout.Cols - 1);
    Y := EnsureRange(Y, 0, FCalc.Layout.Rows - 1);
  end;
  Result := FCalc.Layout.CellAt(X, Y);
  // behind the end
  if (Result < 0) and Nearest then
    Result := FCalc.Layout.Count - 1;
end;

function TFileMapView.CellPoint(Cell: Integer): TPoint;
var
  P: TPoint;
begin
  P := FCalc.Layout.PointOf(Cell);
  Result := Origin;
  Inc(Result.X, P.X * FScale + FScale div 2);
  Inc(Result.Y, P.Y * FScale + FScale div 2);
end;

function TFileMapView.CellText(Cell: Integer): string;
var
  A, B: Int64;
  Name: string;
begin
  Result := '';
  if (FCalc = nil) or (Cell < 0) then
    Exit;
  A := FCalc.Layout.CellStart(Cell);
  B := FCalc.Layout.CellStart(Cell + 1);
  if B - A = 1 then
    Result := Format(STR_MAP_POS, [Number2String(A)])
  else
    Result := Format(STR_MAP_RANGE, [Number2String(A), Number2String(B - 1), Number2String(B - A)]);
  if Cell >= FCalc.Ready then
    Exit;
  Name := MapKindName(FCalc.Cells[Cell].Kind);
  if B - A > 1 then
    Name := Format(STR_MAP_MOSTLY, [Name]);
  Result := Result + LineEnding + Name + LineEnding;
  // a small block: the entropy is that of the window around it (uFileMap)
  if B - A < ENTROPY_WINDOW then
    Result := Result + Format(STR_MAP_ENTROPY_AROUND, [FormatFloat('0.00',
      FCalc.Cells[Cell].Entropy), Min(Int64(ENTROPY_WINDOW), FCalc.Size)])
  else
    Result := Result + Format(STR_MAP_ENTROPY, [FormatFloat('0.00', FCalc.Cells[Cell].Entropy)]);
  if (FColors <> mcValue) or (FCalc.DataType = nil) then
    Exit;
  if B - A > FCalc.DataType.Size then
    Name := STR_MAP_MEAN
  else
    Name := STR_MAP_VALUE;
  Result := Result + LineEnding + Format(Name, [MapNumberText(FCalc.Cells[Cell].Value)]);
end;

procedure TFileMapView.CMHintShow(var Message: TLMessage);
var
  Info: PHintInfo;
  Cell: Integer;
  P: TPoint;
begin
  Info := PHintInfo(Message.LParam);
  Cell := CellAt(Info^.CursorPos.X, Info^.CursorPos.Y);
  if Cell < 0 then
  begin
    Message.Result := 1;
    Exit;
  end;
  Info^.HintStr := CellText(Cell);
  P := CellPoint(Cell);
  Dec(P.X, FScale div 2);
  Dec(P.Y, FScale div 2);
  Info^.CursorRect := Bounds(P.X, P.Y, FScale, FScale);
  Info^.ReshowTimeout := 100;
  Info^.HideTimeout := 20000;
  Message.Result := 0;
end;

procedure TFileMapView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> mbLeft then
    Exit;
  if CanSetFocus then
    SetFocus;
  FAnchor := CellAt(X, Y);
  FPicked := FAnchor;
  if (FAnchor >= 0) and Assigned(FOnPick) then
    FOnPick(Self, FAnchor, FAnchor, False);
end;

procedure TFileMapView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Cell: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  if FAnchor < 0 then
    Exit;
  // dragged out of the control
  if CanScroll then
    ScrollTo(FOffset.X + X - EnsureRange(X, 0, ClientWidth - 1),
      FOffset.Y + Y - EnsureRange(Y, 0, ClientHeight - 1));
  Cell := CellAt(EnsureRange(X, 0, ClientWidth - 1), EnsureRange(Y, 0, ClientHeight - 1), True);
  if Cell = FPicked then
    Exit;
  FPicked := Cell;
  if Assigned(FOnPick) then
    FOnPick(Self, FAnchor, Cell, False);
end;

procedure TFileMapView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Cell: Integer;
begin
  inherited MouseUp(Button, Shift, X, Y);
  if (Button <> mbLeft) or (FAnchor < 0) then
    Exit;
  Cell := FAnchor;
  FAnchor := -1;
  if Assigned(FOnPick) then
    FOnPick(Self, Cell, FPicked, True);
end;

function TFileMapView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
var
  Cell, Lines: Integer;
begin
  Result := True;
  if CanScroll and not (ssCtrl in Shift) then
  begin
    Lines := -WheelDelta * Max(MulDiv(48, Font.PixelsPerInch, 96), FScale) div WHEEL_DELTA;
    if ssShift in Shift then
      ScrollTo(FOffset.X + Lines, FOffset.Y)
    else
      ScrollTo(FOffset.X, FOffset.Y + Lines);
    Exit;
  end;
  Cell := CellAt(MousePos.X, MousePos.Y, True);
  if (Cell >= 0) and (FAnchor < 0) and (WheelDelta <> 0) and Assigned(FOnZoom) then
    FOnZoom(Self, Cell, WheelDelta > 0);
end;

// at the cursor of the editor, if it is in the picture
procedure TFileMapView.KeyDown(var Key: Word; Shift: TShiftState);
var
  Bar, Code: Integer;
begin
  inherited KeyDown(Key, Shift);
  if CanScroll then
  begin
    Bar := SB_VERT;
    Code := -1;
    case Key of
      VK_UP: Code := SB_LINEUP;
      VK_DOWN: Code := SB_LINEDOWN;
      VK_PRIOR: Code := SB_PAGEUP;
      VK_NEXT: Code := SB_PAGEDOWN;
      VK_HOME: Code := SB_TOP;
      VK_END: Code := SB_BOTTOM;
      VK_LEFT, VK_RIGHT:
      begin
        Bar := SB_HORZ;
        Code := IfThen(Key = VK_LEFT, SB_LINELEFT, SB_LINERIGHT);
      end;
    end;
    if Code >= 0 then
    begin
      Scroll(Bar, Code);
      Key := 0;
      Exit;
    end;
  end;
  if (FCalc = nil) or (FCalc.Layout.Count = 0) or not Assigned(FOnZoom) then
    Exit;
  case Key of
    VK_ADD, VK_OEM_PLUS, VK_SUBTRACT, VK_OEM_MINUS:
    begin
      FOnZoom(Self, Max(FCalc.Layout.CellOf(FFirst), 0), (Key = VK_ADD) or (Key = VK_OEM_PLUS));
      Key := 0;
    end;
  end;
end;

procedure TFileMapView.GetPicture(out AWidth, AHeight: Integer; out Pixels: TLongWordDynArray);
var
  S: Integer;
begin
  S := FScale;
  // all of it, also what is scrolled away: too much if it is enlarged
  if Int64(PictureSize.cx) * PictureSize.cy > MAX_PICTURE then
    S := 1;
  AWidth := FCalc.Layout.Cols * S;
  AHeight := FCalc.Layout.Rows * S;
  Pixels := nil;
  SetLength(Pixels, AWidth * AHeight);
  Compose(Pixels, Rect(0, 0, AWidth, AHeight), S, False);
end;

procedure TFileMapView.SavePng(Stream: TStream);
var
  W, H, X, Y: Integer;
  Pixels: TLongWordDynArray;
  C: LongWord;
  Img: TFPMemoryImage;
  Writer: TFPWriterPNG;
begin
  GetPicture(W, H, Pixels);
  Writer := nil;
  Img := TFPMemoryImage.Create(W, H);
  try
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        C := Pixels[Y * W + X];
        Img.Colors[X, Y] := FPColor((C shr 16 and $FF) * $101, (C shr 8 and $FF) * $101,
          (C and $FF) * $101);
      end;
    Writer := TFPWriterPNG.Create;
    Writer.Indexed := False;
    Writer.WordSized := False;
    Img.SaveToStream(Stream, Writer);
  finally
    Writer.Free;
    Img.Free;
  end;
end;

function TFileMapView.AsDib: RawByteString;
var
  W, H, Y: Integer;
  Pixels: TLongWordDynArray;
  Head: Windows.TBitmapInfoHeader;
begin
  GetPicture(W, H, Pixels);
  InitHeader(Head, W, H);
  SetLength(Result, SizeOf(Head) + W * H * SizeOf(LongWord));
  Move(Head, Result[1], SizeOf(Head));
  // from the bottom up
  for Y := 0 to H - 1 do
    Move(Pixels[(H - 1 - Y) * W], Result[1 + SizeOf(Head) + Y * W * SizeOf(LongWord)],
      W * SizeOf(LongWord));
end;

{ TMapLegend }

procedure TMapLegend.SetColors(Value: TMapColors);
begin
  if Value = FColors then
    Exit;
  FColors := Value;
  Arrange;
  Invalidate;
end;

procedure TMapLegend.Arrange;
begin
  if (Parent <> nil) and Parent.HandleAllocated then
    Height := Draw(Width, True);
end;

procedure TMapLegend.SetEnds(const ALow, AHigh: string);
begin
  FLow := ALow;
  FHigh := AHigh;
  Invalidate;
end;

procedure TMapLegend.SetNote(const Value: string);
begin
  if Value = FNote then
    Exit;
  FNote := Value;
  Arrange;
  Invalidate;
end;

procedure TMapLegend.Resize;
begin
  inherited Resize;
  Arrange;
end;

procedure TMapLegend.Paint;
begin
  Draw(Width, False);
end;

function TMapLegend.Draw(AWidth: Integer; Measure: Boolean): Integer;
const
  KINDS: array[0..4] of TByteKind = (bkZero, bkFull, bkText, bkControl, bkOther);
var
  M, X, Y, Box, RowH, W, i, Left, Right: Integer;
  K: TByteKind;
  S, S2: string;
  R: TRect;

  procedure ShowNote;
  begin
    if FNote = '' then
      Exit;
    if not Measure then
      Canvas.TextOut(M, Y, FNote);
    Inc(Y, RowH);
  end;

begin
  Canvas.Font := Font;
  Canvas.Font.Color := THTheme.Text;
  Canvas.Brush.Style := bsClear;
  M := MulDiv(8, Font.PixelsPerInch, 96);
  Box := MulDiv(12, Font.PixelsPerInch, 96);
  RowH := Canvas.TextHeight('Xg') + M div 2;
  Y := M div 2;
  if FColors <> mcKind then
  begin
    S := FLow;
    S2 := FHigh;
    if FColors = mcEntropy then
    begin
      S := STR_MAP_LOW;
      S2 := STR_MAP_HIGH;
    end;
    if not Measure then
    begin
      Left := M + Canvas.TextWidth(S) + M;
      Right := AWidth - 2 * M - Canvas.TextWidth(S2);
      Canvas.TextOut(M, Y, S);
      Canvas.TextOut(Right + M, Y, S2);
      R := Rect(Left, Y + (RowH - M div 2 - Box) div 2, Right, 0);
      R.Bottom := R.Top + Box;
      for i := Left to Right - 1 do
        FillRgb(Canvas.Handle, Rect(i, R.Top, i + 1, R.Bottom),
          ScaleColor((i - Left) / Max(Right - Left - 1, 1)));
    end;
    Inc(Y, RowH);
    ShowNote;
    Exit(Y);
  end;
  X := M;
  for K in KINDS do
  begin
    S := MapKindName(K);
    W := Box + M div 2 + Canvas.TextWidth(S);
    if (X > M) and (X + W > AWidth - M) then
    begin
      X := M;
      Inc(Y, RowH);
    end;
    if not Measure then
    begin
      R := Bounds(X, Y + (RowH - M div 2 - Box) div 2, Box, Box);
      FillRgb(Canvas.Handle, R, KindColor(K));
      FrameRgb(Canvas.Handle, R, ColorToRGB(THTheme.BtnBorder));
      Canvas.TextOut(X + Box + M div 2, Y, S);
    end;
    Inc(X, W + 3 * M div 2);
  end;
  Inc(Y, RowH);
  ShowNote;
  Result := Y;
end;

end.
