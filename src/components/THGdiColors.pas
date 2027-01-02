(*
  Tiny Hexer - the gdi helpers of THGdi for colours of the lcl
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  system colours (clBtnFace ...) through ColorToRGB, that is through the
  theme engine of the module the unit is compiled into
*)

unit THGdiColors;

{$mode delphi}

interface

uses
  Windows, Graphics;

{ fills or frames a rectangle with a colour (with a brush made for it) }
procedure FillColor(DC: HDC; const R: TRect; C: TColor);
procedure FrameColor(DC: HDC; const R: TRect; C: TColor);

{ a colour as 'RRGGBB' (upper case), or '#RRGGBB' for html, css and svg;
  clNone gives white }
function ColorToHex(C: TColor): string;
function ColorToHtml(C: TColor): string;

implementation

uses
  THGdi;

procedure FillColor(DC: HDC; const R: TRect; C: TColor);
begin
  FillRgb(DC, R, ColorToRGB(C));
end;

procedure FrameColor(DC: HDC; const R: TRect; C: TColor);
begin
  FrameRgb(DC, R, ColorToRGB(C));
end;

function ColorToHex(C: TColor): string;
begin
  Result := ColorRefToHex(ColorToRGB(C));
end;

function ColorToHtml(C: TColor): string;
begin
  Result := ColorRefToHtml(ColorToRGB(C));
end;

end.
