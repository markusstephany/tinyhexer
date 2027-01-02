{ Tiny Hexer - reading and writing large blocks with a stream
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/. }

{ TStream.ReadBuffer and WriteBuffer of fpc 3.2.2 take a 32 bit count; these two split larger
  blocks into parts of 1 GB. }
unit THStreamIO;

{$mode delphi}

interface

uses
  Classes;

procedure StreamReadBuffer(Stream: TStream; var Buffer; Count: Int64);
procedure StreamWriteBuffer(Stream: TStream; const Buffer; Count: Int64);

implementation

const
  STREAM_CHUNK = $40000000;

procedure StreamReadBuffer(Stream: TStream; var Buffer; Count: Int64);
var
  p: PByte;
  n: Longint;
begin
  p := @Buffer;
  while Count > 0 do
  begin
    if Count > STREAM_CHUNK then
      n := STREAM_CHUNK
    else
      n := Count;
    Stream.ReadBuffer(p^, n);
    Inc(p, n);
    Dec(Count, n);
  end;
end;

procedure StreamWriteBuffer(Stream: TStream; const Buffer; Count: Int64);
var
  p: PByte;
  n: Longint;
begin
  p := @Buffer;
  while Count > 0 do
  begin
    if Count > STREAM_CHUNK then
      n := STREAM_CHUNK
    else
      n := Count;
    Stream.WriteBuffer(p^, n);
    Inc(p, n);
    Dec(Count, n);
  end;
end;

end.
