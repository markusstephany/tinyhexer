{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: helpers for drawing in the design of the program: sizes, smooth
  circles, line icons, text widths }

unit THDrawUtils;

{$MODE DELPHI}

interface

uses
  Windows, Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, StdCtrls, ComCtrls, LCLType, LMessages,
  CommCtrl, ImgList, Dialogs,
  THThemeCore;

{ fills Dest with faded copies of the icons in Src, for disabled buttons: the
  lcl draws them with the normal icons, which look the same as line icons }
procedure MakeDisabledImages(Src, Dest: TCustomImageList);

const
  TH_BUTTON_HEIGHT = 36;     // 32 for the button, 2 on each side for the focus ring
  TH_BUTTON_MINWIDTH = 88;
  TH_FOOTER_HEIGHT = 64;
  TH_GAP = 8;
  TH_PADDING = 20;
  TH_NAV_ITEMHEIGHT = 28;
  TH_NAV_HEADHEIGHT = 28; // a heading above an entry, with the gap to the group before

{ a flat progress bar in the colours of the design: a thin track with round
  ends, centred in R, the done part (0..1) in the accent colour; Back is the
  colour around it }
procedure DrawProgressBar(C: TCanvas; const R: TRect; Done: Double; Back: TColor);

{ a filled circle with smooth edges, or a ring of Ring pixels when Ring > 0:
  drawn four times as large and scaled down with halftone, as gdi itself
  does not smooth ellipses; Back is the colour around (and inside a ring) }
procedure DrawSmoothCircle(C: TCanvas; X, Y, D: Integer; Fill, Back: TColor;
  Ring: Integer = 0);

type
  { the round symbols of notices, empty states and messages }
  TTHStatusKind = (skInfo, skWarning, skError, skQuestion);

{ the colour of the circle and the mark of a status symbol in the design }
procedure StatusSymbolStyle(Kind: TTHStatusKind; out Fill: TColor; out Mark: Char);

{ the left of a mark TW wide, centred in a symbol at X of Size }
function StatusMarkLeft(X, Size, TW: Integer): Integer;

{ a status symbol of Size at X, Y: a smooth circle on Back with its mark in
  the middle. The caller sets the name and height of C.Font; the mark is bold
  in THTheme.SymbolMark. C.Brush.Style is the same afterwards. }
procedure DrawStatusSymbol(C: TCanvas; X, Y, Size: Integer; Kind: TTHStatusKind;
  Back: TColor);

{ the name of a resource (RT_RCDATA) of the module AInst in the design: its
  dark variant (name_DARK) while the dark design is shown, if the module has
  one, else the name itself }
function ThemedResName(AInst: THandle; const ResName: string): string;

{ adds some images of a png strip in the resources (the line icons, with
  alpha) to an image list: Indices are the places in the strip. A masked
  bitmap would leave the mask colour around the smoothed lines. }
procedure AddPngStripImages(IL: TCustomImageList; const ResName: string;
  const Indices: array of Integer);

{ the focus cue: windows hides focus rectangles until the keyboard is used
  (tab or the arrow keys) }
function KeyboardCuesOf(Ctl: TWinControl): Boolean;

{ a check box in the accent colour }
procedure DrawCheckBox(C: TCanvas; const R: TRect; Checked: Boolean);

{ the access keys: windows hides their underlines until alt is pressed }
function AccelCuesOf(Ctl: TWinControl): Boolean;

{ the width of a caption in a font, without the & of the access key }
function MeasureText(AFont: TFont; const S: string): Integer;

{ the heading of a group: small, dim, upper case, not to be taken for an entry;
  ABottom is that of the text. The result is the right edge of the text }
function DrawHeading(C: TCanvas; AFont: TFont; X, ABottom: Integer; const S: string;
  AColor: TColor): Integer;

implementation

uses
  THGdi, LazUTF8, IntfGraphics, FPImage, TypInfo, ToolWin, Math;


function ThemedResName(AInst: THandle; const ResName: string): string;
begin
  Result := ResName;
  if THThemeDark and (FindResource(AInst, PChar(ResName + '_DARK'), RT_RCDATA) <> 0) then
    Result := ResName + '_DARK';
end;

procedure AddPngStripImages(IL: TCustomImageList; const ResName: string;
  const Indices: array of Integer);
var
  Rs: TResourceStream;
  Png: TPortableNetworkGraphic;
  Strip: TImageList;
  B: TBitmap;
  i: Integer;
  Res: string;
begin
  if FindResource(HInstance, PChar(ResName), RT_RCDATA) = 0 then
    Exit;
  // the light strip, or its dark variant (name_DARK) in the dark design
  Res := ThemedResName(HInstance, ResName);
  Rs := TResourceStream.Create(HInstance, Res, RT_RCDATA);
  Png := TPortableNetworkGraphic.Create;
  Strip := TImageList.Create(nil);
  B := TBitmap.Create;
  try
    Png.LoadFromStream(Rs);
    Strip.Width := IL.Width;
    Strip.Height := IL.Height;
    Strip.AddSliced(Png, Png.Width div IL.Width, 1);
    for i := 0 to High(Indices) do
      if (Indices[i] >= 0) and (Indices[i] < Strip.Count) then
      begin
        Strip.GetBitmap(Indices[i], B);
        IL.Add(B, nil);
      end;
  finally
    B.Free;
    Strip.Free;
    Png.Free;
    Rs.Free;
  end;
end;

{ the focus cue: windows hides focus rectangles until the keyboard is used
  (tab or the arrow keys) }
function KeyboardCuesOf(Ctl: TWinControl): Boolean;
const
  UISF_HIDEFOCUS = 1;
begin
  Result := not Ctl.HandleAllocated or
    (SendMessage(Ctl.Handle, WM_QUERYUISTATE, 0, 0) and UISF_HIDEFOCUS = 0);
end;

{ the access keys: windows hides their underlines until alt is pressed }
function AccelCuesOf(Ctl: TWinControl): Boolean;
const
  UISF_HIDEACCEL = 2;
begin
  Result := not Ctl.HandleAllocated or
    (SendMessage(Ctl.Handle, WM_QUERYUISTATE, 0, 0) and UISF_HIDEACCEL = 0);
end;

var
  MeasureBmp: TBitmap = nil;

function MeasureText(AFont: TFont; const S: string): Integer;
begin
  if MeasureBmp = nil then
    MeasureBmp := TBitmap.Create;
  MeasureBmp.Canvas.Font.Assign(AFont);
  Result := MeasureBmp.Canvas.TextWidth(StringReplace(S, '&', '', [rfReplaceAll]));
end;

procedure DrawSmoothCircle(C: TCanvas; X, Y, D: Integer; Fill, Back: TColor;
  Ring: Integer);
const
  K = 4;
var
  B: TBitmap;
begin
  B := TBitmap.Create;
  try
    B.SetSize(D * K, D * K);
    B.Canvas.Brush.Color := Back;
    B.Canvas.FillRect(0, 0, D * K, D * K);
    B.Canvas.Brush.Color := Fill;
    B.Canvas.Pen.Color := Fill;
    B.Canvas.Ellipse(0, 0, D * K, D * K);
    if Ring > 0 then
    begin
      B.Canvas.Brush.Color := Back;
      B.Canvas.Pen.Color := Back;
      B.Canvas.Ellipse(Ring * K, Ring * K, (D - Ring) * K, (D - Ring) * K);
    end;
    SetStretchBltMode(C.Handle, HALFTONE);
    SetBrushOrgEx(C.Handle, 0, 0, nil);
    StretchBlt(C.Handle, X, Y, D, D, B.Canvas.Handle, 0, 0, D * K, D * K, SRCCOPY);
  finally
    B.Free;
  end;
end;

procedure StatusSymbolStyle(Kind: TTHStatusKind; out Fill: TColor; out Mark: Char);
begin
  case Kind of
    skWarning: begin Fill := THTheme.WarnSymbol; Mark := '!'; end;
    skError: begin Fill := THTheme.ErrorSymbol; Mark := 'X'; end;
    skQuestion: begin Fill := THTheme.AccFill; Mark := '?'; end;
  else
    Fill := THTheme.AccFill; Mark := 'i';
  end;
end;

function StatusMarkLeft(X, Size, TW: Integer): Integer;
begin
  Result := X + (Size - TW) div 2;
end;

procedure DrawStatusSymbol(C: TCanvas; X, Y, Size: Integer; Kind: TTHStatusKind;
  Back: TColor);
var
  Fill: TColor;
  Mark: Char;
  OldStyle: TBrushStyle;
begin
  StatusSymbolStyle(Kind, Fill, Mark);
  DrawSmoothCircle(C, X, Y, Size, Fill, Back);
  C.Font.Style := [fsBold];
  C.Font.Color := THTheme.SymbolMark;
  // the callers draw their text after it transparent or opaque: as they were
  OldStyle := C.Brush.Style;
  C.Brush.Style := bsClear;
  C.TextOut(StatusMarkLeft(X, Size, C.TextWidth(Mark)),
    Y + (Size - C.TextHeight(Mark)) div 2, Mark);
  C.Brush.Style := OldStyle;
end;

procedure DrawProgressBar(C: TCanvas; const R: TRect; Done: Double; Back: TColor);
const
  BAR = 4;
var
  T, F: TRect;
  W: Integer;
begin
  C.Brush.Color := Back;
  C.FillRect(R);
  if R.Right - R.Left < BAR * 2 then
    Exit;
  T := R;
  T.Top := (R.Top + R.Bottom - BAR) div 2;
  T.Bottom := T.Top + BAR;
  C.Pen.Style := psClear;
  C.Brush.Color := THTheme.Line;
  C.RoundRect(T.Left, T.Top, T.Right + 1, T.Bottom + 1, BAR, BAR);
  if Done > 1 then
    Done := 1;
  if Done > 0 then
  begin
    W := Round((T.Right - T.Left) * Done);
    if W < BAR then
      W := BAR;
    F := T;
    F.Right := F.Left + W;
    C.Brush.Color := THTheme.AccFill;
    C.RoundRect(F.Left, F.Top, F.Right + 1, F.Bottom + 1, BAR, BAR);
  end;
  C.Pen.Style := psSolid;
end;

procedure MakeDisabledImages(Src, Dest: TCustomImageList);
var
  i, x, y: Integer;
  bmp: TBitmap;
  img: TLazIntfImage;
  c: TFPColor;
begin
  Dest.Clear;
  Dest.Width := Src.Width;
  Dest.Height := Src.Height;
  bmp := TBitmap.Create;
  try
    for i := 0 to Src.Count - 1 do
    begin
      Src.GetBitmap(i, bmp);
      img := bmp.CreateIntfImage;
      try
        for y := 0 to img.Height - 1 do
          for x := 0 to img.Width - 1 do
          begin
            c := img.Colors[x, y];
            c.Alpha := c.Alpha * 35 div 100;
            img.Colors[x, y] := c;
          end;
        bmp.LoadFromIntfImage(img);
      finally
        img.Free;
      end;
      Dest.Add(bmp, nil);
    end;
  finally
    bmp.Free;
  end;
end;

function DrawHeading(C: TCanvas; AFont: TFont; X, ABottom: Integer; const S: string;
  AColor: TColor): Integer;
var
  Text: string;
begin
  Text := UTF8UpperCase(S);
  C.Font := AFont;
  C.Font.Color := AColor;
  C.Font.Height := MulDiv(C.Font.Height, 5, 6);
  C.Brush.Style := bsClear;
  C.TextOut(X, ABottom - C.TextHeight('Ag'), Text);
  Result := X + C.TextWidth(Text);
  C.Font := AFont;
  C.Brush.Style := bsSolid;
end;

procedure DrawCheckBox(C: TCanvas; const R: TRect; Checked: Boolean);
begin
  if Checked then
  begin
    C.Brush.Color := THTheme.AccFill;
    C.Pen.Color := THTheme.AccFill;
  end
  else
  begin
    C.Brush.Color := THTheme.Surface;
    C.Pen.Color := THTheme.TextSecondary;
  end;
  C.Brush.Style := bsSolid;
  C.RoundRect(R.Left, R.Top, R.Right, R.Bottom, 4, 4);
  // drawn on the dc: the canvas does not see changes made there, DrawSymbol
  // puts colour and mode back (else the following digits are drawn in white)
  if Checked then
    DrawSymbol(C.Handle, R, GLYPH_CHECK, ColorToRGB(THTheme.AccText),
      -(R.Bottom - R.Top - 4), False);
end;

finalization
  FreeAndNil(MeasureBmp);

end.
