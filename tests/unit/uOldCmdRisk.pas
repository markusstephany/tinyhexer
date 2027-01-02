(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the ai risk of the menu commands as it was classified by hand before the
  command catalog (uCmdAiRisk until 2026-12-28). frozen: tcAiRisk checks that
  the risk derived from the catalog is never lower. do not add new commands }
unit uOldCmdRisk;

{$mode objfpc}{$H+}

interface

type
  // safe; asked for by the command itself; asked for in any case; forbidden
  TAiRisk = (airSafe, airCheck, airRisky, airForbidden);

  TOldCmdRisk = record
    Name: string;
    Risk: TAiRisk;
  end;

const
  OLD_CMD_RISKS: array[0..106] of TOldCmdRisk = (
    // actions of the main window
    (Name: 'FileNew'; Risk: airSafe),
    (Name: 'FileNewAdvanced'; Risk: airSafe),
    (Name: 'FileOpen'; Risk: airSafe),
    (Name: 'FileInsertFile'; Risk: airSafe),
    (Name: 'FileInsertPartialFile'; Risk: airSafe),
    (Name: 'FilePasteOverFile'; Risk: airRisky),      // writes into a file on disk
    (Name: 'FileSave'; Risk: airRisky),
    (Name: 'FileSaveAs'; Risk: airRisky),
    (Name: 'FileSaveSelection'; Risk: airRisky),
    (Name: 'FilePrint'; Risk: airRisky),              // prints
    (Name: 'FileExit'; Risk: airRisky),               // ends the program
    (Name: 'FileOpenFolder'; Risk: airRisky),         // starts the explorer
    (Name: 'FileCopyPath'; Risk: airSafe),
    (Name: 'FileCopyName'; Risk: airSafe),
    (Name: 'FileClose'; Risk: airRisky),              // may lose changes
    (Name: 'FileCloseAll'; Risk: airRisky),
    (Name: 'FileCloseAllButActive'; Risk: airRisky),
    (Name: 'FileCloseAllButPinned'; Risk: airRisky),
    (Name: 'FileCloseAllLeft'; Risk: airRisky),
    (Name: 'FileCloseAllRight'; Risk: airRisky),
    (Name: 'FileCloseAllUnchanged'; Risk: airSafe),   // loses nothing
    (Name: 'FileReload'; Risk: airRisky),             // drops changes
    (Name: 'EditUndo'; Risk: airSafe),
    (Name: 'EditRedo'; Risk: airSafe),
    (Name: 'EditUndoClearBuffer'; Risk: airRisky),    // the changes cannot be undone then
    (Name: 'EditCut'; Risk: airSafe),
    (Name: 'EditCopy'; Risk: airSafe),
    (Name: 'EditPaste'; Risk: airSafe),
    (Name: 'EditInsertNibble'; Risk: airSafe),
    (Name: 'EditDeleteNibble'; Risk: airSafe),
    (Name: 'EditSelectAll'; Risk: airSafe),
    (Name: 'EditFindReplace'; Risk: airSafe),
    (Name: 'EditFindNext'; Risk: airSafe),
    (Name: 'EditFindStore'; Risk: airSafe),
    (Name: 'EditConvert'; Risk: airSafe),
    (Name: 'EditGoto'; Risk: airSafe),
    (Name: 'EditSelect'; Risk: airSafe),
    (Name: 'EditAddToPosList'; Risk: airSafe),
    (Name: 'EditDelete'; Risk: airSafe),
    (Name: 'ViewNumberOct'; Risk: airSafe),
    (Name: 'ViewNumberDec'; Risk: airSafe),
    (Name: 'ViewNumberHex'; Risk: airSafe),
    (Name: 'ViewEditorOffsetOct'; Risk: airSafe),
    (Name: 'ViewEditorOffsetDec'; Risk: airSafe),
    (Name: 'ViewEditorOffsetHex'; Risk: airSafe),
    (Name: 'ViewEditorOffsetNone'; Risk: airSafe),
    (Name: 'ViewEditorOffsetAbsolute'; Risk: airSafe),
    (Name: 'ViewToggleInsertMode'; Risk: airSafe),
    (Name: 'ViewReadOnlyView'; Risk: airSafe),
    (Name: 'ViewTranslationUTF16LE'; Risk: airSafe),
    (Name: 'ViewTranslationUTF16BE'; Risk: airSafe),
    (Name: 'ViewToolBar'; Risk: airSafe),
    (Name: 'ViewWindowBar'; Risk: airSafe),
    (Name: 'ViewThemeSystem'; Risk: airSafe),
    (Name: 'ViewThemeLight'; Risk: airSafe),
    (Name: 'ViewThemeDark'; Risk: airSafe),
    (Name: 'ViewSynchronize'; Risk: airSafe),
    (Name: 'ViewPositionFromEOF'; Risk: airSafe),
    (Name: 'HelpAbout'; Risk: airSafe),
    (Name: 'HelpIndex'; Risk: airSafe),
    (Name: 'HelpVersionHistory'; Risk: airSafe),
    (Name: 'HelpScriptReference'; Risk: airSafe),
    (Name: 'HelpLog'; Risk: airSafe),                 // shows the log; settings only by the user
    (Name: 'ToolsStructureViewer'; Risk: airSafe),
    (Name: 'ToolsValueEditor'; Risk: airSafe),
    (Name: 'ToolsExecuteScript'; Risk: airSafe),      // its commands ask themselves
    (Name: 'ToolsPosList'; Risk: airSafe),
    (Name: 'ToolsCalculator'; Risk: airSafe),
    (Name: 'BookmarkEdit'; Risk: airSafe),
    (Name: 'BookmarkAdd'; Risk: airSafe),
    (Name: 'CompareShowDiffs'; Risk: airSafe),
    (Name: 'CompareCompareFile'; Risk: airSafe),
    (Name: 'CompareCompareSelFile'; Risk: airSafe),
    (Name: 'CompareCompareEditor'; Risk: airSafe),
    (Name: 'CompareCompareSelEditor'; Risk: airSafe),
    (Name: 'CompareCompareSimilarity'; Risk: airSafe),
    (Name: 'CompareReset'; Risk: airSafe),
    (Name: 'ComparePrevious'; Risk: airSafe),
    (Name: 'CompareNext'; Risk: airSafe),
    (Name: 'WindowTileH'; Risk: airSafe),
    (Name: 'WindowTileV'; Risk: airSafe),
    (Name: 'WindowCascade'; Risk: airSafe),
    (Name: 'WindowPinTab'; Risk: airSafe),
    (Name: 'WindowSortName'; Risk: airSafe),
    (Name: 'WindowSortPath'; Risk: airSafe),
    (Name: 'WindowSortType'; Risk: airSafe),
    (Name: 'WindowSortSize'; Risk: airSafe),
    (Name: 'WindowSortTime'; Risk: airSafe),
    (Name: 'DiskOpenDrive'; Risk: airSafe),
    (Name: 'DiskOpenFileAsDrive'; Risk: airSafe),
    (Name: 'DiskPreviousSector'; Risk: airSafe),
    (Name: 'DiskNextSector'; Risk: airSafe),
    (Name: 'DiskGotoSectorPosition'; Risk: airSafe),
    (Name: 'DiskFirstSector'; Risk: airSafe),
    (Name: 'DiskLastSector'; Risk: airSafe),
    (Name: 'DiskWriteSector'; Risk: airRisky),        // writes to a drive
    (Name: 'ProcessReadMemory'; Risk: airSafe),
    (Name: 'ProcessWriteMemory'; Risk: airRisky),     // writes into another program
    (Name: 'MacroRecordStart'; Risk: airSafe),
    (Name: 'MacroRecordStop'; Risk: airSafe),
    (Name: 'MacroRecordPause'; Risk: airSafe),
    // the commands of the plugins: testorig.lpr, PLUGIN_COMMANDS
    (Name: 'ViewTranslationASCII7bits'; Risk: airSafe),
    (Name: 'ViewTranslationCustomTranslation'; Risk: airSafe),
    (Name: 'ViewTranslationDos8bits'; Risk: airSafe),
    (Name: 'ViewTranslationEBCDICCodepage38'; Risk: airSafe),
    (Name: 'ViewTranslationMacintosh'; Risk: airSafe),
    (Name: 'ViewTranslationWindows'; Risk: airSafe)
    );

implementation

end.
