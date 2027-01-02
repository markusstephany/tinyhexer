(*
  Tiny Hexer - all modules, to link them
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a new module only needs its unit here, it registers itself (uModules)
*)
unit uAllModules;

{$mode delphi}

interface

implementation

{$R modules.rc} // the images of the commands, see tools/iconbuild.py

uses
  fdlgEditorFinder, fdlgStrings, fdlgStatusWindow, uChecksums, uCustomTable, uStatistics, uExports,
  uImports, uExtractStrings, uFileDetect, uFileGroups, uHighlights, uMathFuncs, uPasteNew,
  uRecentFiles, uScriptForms, uToolsMenu, uScriptsMenu, uScriptEvents, uDataStreams, uFileProps, uFolders,
  uDataValues, ffmFileMap,
  // the pages of the settings
  fraMenuOptions, fraCustomTable, fraSetGeneral, fraSetFiles,
  fraSetEditing, fraSetToolbar, fraSetAiTools, fraSetPermissions, fraSetLayout, fraSetColors, fraHighlights, fraSetShortcuts, fraSetKeyboard, fraSetScripts;

end.
