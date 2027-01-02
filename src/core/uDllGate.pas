(*
  Tiny Hexer - the dlls of scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the only place that loads a dll which is not part of windows or of the
  program.
*)
unit uDllGate;

{$mode objfpc}{$H+}

interface

uses
  Windows;

{ for every function of a script declared with DLLFUNC: asks for the permission, once for each
  run (uPermit): a function may do anything. loads the dll if Dll is 0. windows searches for a bare
  name. Dll stays 0 if it cannot be loaded, the reason is in GetLastError }
procedure DllForScript(const FileName, FuncName: string; var Dll: HMODULE);

implementation

uses
  SysUtils, THFileGate, uCmdEffect, uPermit;

procedure DllForScript(const FileName, FuncName: string; var Dll: HMODULE);
begin
  FlushGateFiles;
  PermitCheck(ceLoadDll, FileName + ', function ' + FuncName);
  if Dll = 0 then
    Dll := SafeLoadLibrary(FileName);
end;

end.
