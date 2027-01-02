(*
  Tiny Hexer - libraries of windows
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  windows looks for a dll given by its bare name in the folder of the program
  first; one that somebody puts there would be loaded instead
*)
unit THSysDll;

{$mode objfpc}{$H+}

interface

uses
  Windows;

// only from the system folder; 0 if it is not there
function LoadSystemDll(const Name: UnicodeString): HMODULE;

implementation

const
  LOAD_LIBRARY_SEARCH_SYSTEM32 = $800;

function LoadSystemDll(const Name: UnicodeString): HMODULE;
begin
  Result := LoadLibraryExW(PWideChar(Name), 0, LOAD_LIBRARY_SEARCH_SYSTEM32);
end;

end.
