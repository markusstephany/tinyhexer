(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ FPCUnit tests of the core units, without program windows. They never use the
  real settings and never talk to a running Tiny Hexer (uTestRun, which must stay
  the first unit).

    thunit --all --format=plain
    thunit --suite=TTestFloat80 --format=plain }
program thunit;

{$mode delphi}

uses
  uTestRun, Interfaces, Forms, Classes, consoletestrunner, fpcunit, testregistry,
  tcNumbers, tcFloat80, tcSearch, tcSearchRange, tcEditor, tcScript, tcBench, tcConvert, tcUnicode, tcUtf8, tcInfoBar, tcDocking, tcCallbacks, tcMcp, tcAiRisk, tcSettings, tcGdi, tcTheme, tcEditorColors, tcWindowSnap, tcDialogs, tcPalette, tcFileMap, tcPrinting, tcCalc,
  tcGateUsage, tcNoFrames, tcGateFiles, tcVersion, tcScriptFiles, tcOwner, tcMcpGuard, tcToolForms, tcAnsiText, tcRegistry, tcBrowser, tcFindWildcard, tcStats, tcDirWatch, tcSave, tcUndo, tcUndoLong, tcGrid, tcMdiFrame, tcFindReplace, tcFindValue, tcDevices, tcPluginFiles, tcClipboard, tcClipBig, tcPasteData, tcMacro, tcLog, tcCmdCatalog, tcDllGate, tcCmdSpec, tcCmdNames, tcPermit, tcPermitRules, tcSafeFolders, tcProtected, tcUserInput, tcRun, tcRunLock, tcExpression, tcAccessible, tcHtmlText, tcConsoleExec, tcKeyMap, tcDataTypes, tcInfoKinds, tcDataFile, tcModules, tcEditorExport, tcModuleMenus, tcSettingsPages, tcShortcuts, tcExports, tcScriptForms, tcSmallDialogs, tcScriptCheck, tcDetect, tcHelpKey, tcReplaced, tcBigNum, tcHashes, tcSmallUnits, tcScriptInt, tcScriptDll;

{$R *.res}

var
  App: TTestRunner;
begin
  Application.Initialize;
  DefaultFormat := fPlain;
  DefaultRunAllTests := True;
  // the runner sets the exit code (bit 0 failures, bit 1 errors)
  App := TTestRunner.Create(nil);
  try
    App.Initialize;
    App.Title := 'Tiny Hexer unit tests';
    App.Run;
  finally
    App.Free;
  end;
end.
