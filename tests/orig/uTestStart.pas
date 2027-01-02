(*
  Tiny Hexer - test start: fresh settings
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ test code: deletes the settings of the test run before uUtils opens them in its
  initialization (else uSettings keeps them in memory and writes the old content
  back at the end). Must come before uUtils in testorig.lpr. }
unit uTestStart;

{$mode delphi}

interface

implementation

uses
  SysUtils;

var
  Dir: string;

initialization
  Dir := GetEnvironmentVariable('U3_APP_DATA_PATH');
  if Dir <> '' then
  begin
    Dir := IncludeTrailingPathDelimiter(Dir);
    // the child with /STARTERROR gets its settings from testorig
    if not FindCmdLineSwitch('STARTERROR') then
      DeleteFile(Dir + 'settings.json');
    DeleteFile(Dir + 'settings.json.broken');
  end;
end.
