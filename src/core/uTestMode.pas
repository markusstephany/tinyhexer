(*
  Tiny Hexer - running inside the unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ uses nothing, so that the test program can set the flag before any other
  unit is initialized (tests\unit\uTestRun) }
unit uTestMode;

{$mode delphi}

interface

var
  // the unit tests run: never the real settings, never another instance
  IN_UNIT_TESTS: Boolean = False;

implementation

end.
