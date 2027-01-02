(*
  Tiny Hexer - the only way to a printer
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  as THFileGate for files: OnPrintGate is told before a print job starts and
  raises if it is not allowed
*)
unit THPrintGate;

{$mode objfpc}{$H+}

interface

var
  // raises if it is not allowed; nil: everything is
  OnPrintGate: procedure(const ATitle: string) = nil;

// Printer.BeginDoc
procedure BeginPrintJob(const ATitle: string);

implementation

uses
  Printers;

procedure BeginPrintJob(const ATitle: string);
begin
  if Assigned(OnPrintGate) then
    OnPrintGate(ATitle);
  Printer.Title := ATitle;
  Printer.BeginDoc;
end;

end.
