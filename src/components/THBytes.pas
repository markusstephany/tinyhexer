{ Tiny Hexer - byte order helpers
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/. }

{ One place for turning the byte order of values around (big endian <-> little endian). }
unit THBytes;

{$mode delphi}

interface

// copies Count bytes from Src to Dest in reverse order; Src and Dest may be the same
// (reversed in place), other overlaps are not allowed
procedure ReverseBytes(const Src; var Dest; Count: PtrInt);
// the same for 2, 4, 8 and 10 byte values
procedure Swap2(const wIn; var wOut); inline;
procedure Swap4(const dIn; var dOut); inline;
procedure Swap8(const cIn; var cOut); inline;
procedure Swap10(const e1; var e2); inline;

implementation

procedure ReverseBytes(const Src; var Dest; Count: PtrInt);
var
  s, d: PByte;
  i: PtrInt;
  b: Byte;
begin
  s := @Src;
  d := @Dest;
  if s = d then
    for i := 0 to Count div 2 - 1 do
    begin
      b := d[i];
      d[i] := d[Count - 1 - i];
      d[Count - 1 - i] := b;
    end
  else
    for i := 0 to Count - 1 do
      d[i] := s[Count - 1 - i];
end;

procedure Swap2(const wIn; var wOut);
begin
  ReverseBytes(wIn, wOut, 2);
end;

procedure Swap4(const dIn; var dOut);
begin
  ReverseBytes(dIn, dOut, 4);
end;

procedure Swap8(const cIn; var cOut);
begin
  ReverseBytes(cIn, cOut, 8);
end;

procedure Swap10(const e1; var e2);
begin
  ReverseBytes(e1, e2, 10);
end;

end.
