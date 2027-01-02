{ Tiny Hexer - windows functions the windows unit of fpc 3.2.2 does not declare
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/. }

{ File positions and sizes with 64 bit in one value, instead of splitting them into a low and
  a high half (SetFilePointer, GetFileSize). }
unit THWinApi;

{$mode delphi}

interface

uses
  Windows;

// moves the file pointer; NewPos may be nil
function SetFilePointerEx(hFile: THandle; DistanceToMove: Int64; NewPos: PInt64;
  MoveMethod: DWORD): BOOL; stdcall; external kernel32 name 'SetFilePointerEx';
// size of an open file
function GetFileSizeEx(hFile: THandle; out FileSize: Int64): BOOL; stdcall;
  external kernel32 name 'GetFileSizeEx';
// the volumes of the computer, as \\?\Volume{...}\
function FindFirstVolumeW(Name: PWideChar; Len: DWORD): THandle; stdcall;
  external kernel32 name 'FindFirstVolumeW';
function FindNextVolumeW(Search: THandle; Name: PWideChar; Len: DWORD): BOOL; stdcall;
  external kernel32 name 'FindNextVolumeW';
function FindVolumeClose(Search: THandle): BOOL; stdcall;
  external kernel32 name 'FindVolumeClose';
// the letters and folders of a volume, each with #0 at the end
function GetVolumePathNamesForVolumeNameW(Name, Paths: PWideChar; Len: DWORD;
  out Needed: DWORD): BOOL; stdcall;
  external kernel32 name 'GetVolumePathNamesForVolumeNameW';

implementation

end.
