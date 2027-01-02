(*
  Tiny Hexer - state of a watched file
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uFileWatch;

{$mode delphi}

interface

uses
  Windows;

type
  { taken by the file window every second }
  TFileWatchRec = record
    HasFile, DoesExist, HasRec: boolean;
    rec: TByHandleFileInformation;
  end;

{ the file has changed between two states: it came or went, or its time of
  the last write or its size is another one }
function FileWatchChanged(const Old, New: TFileWatchRec): boolean;

implementation

function FileWatchChanged(const Old, New: TFileWatchRec): boolean;
begin
  Result := (New.HasFile <> Old.HasFile) or (New.DoesExist <> Old.DoesExist) or
    (New.HasRec <> Old.HasRec) or
    ((New.HasRec and Old.HasRec) and
    ((CompareFileTime(@New.rec.ftLastWriteTime, @Old.rec.ftLastWriteTime) <> 0) or
    (New.rec.nFileSizeLow <> Old.rec.nFileSizeLow) or
    (New.rec.nFileSizeHigh <> Old.rec.nFileSizeHigh)));
end;

end.
