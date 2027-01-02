(*
  Tiny Hexer - thcheck: never the settings of the user
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ must stay the first unit of thcheck: it is initialized before uUtils, which
  opens the settings file and looks for a running Tiny Hexer }
unit uCheckMode;

{$mode delphi}

interface

implementation

uses
  uTestMode;

initialization
  IN_UNIT_TESTS := True;
end.
