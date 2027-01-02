(*
  Tiny Hexer - the menu commands in the command catalog
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  what a script reaches as EXTERN "CMD.<name>" of the main window: this unit is
  its registration, without the lcl so that it can be tested. every action of
  the main window has to be here, the unit test tcAiRisk compares with
  ffmTinyHexer1Main.lfm. other windows register their commands themselves
  (CmdAddWindow), entries that modules make while the program runs (uCmdNames).
  the parameters are those of help/actions.html, counted from 1.
*)
unit uCmdMenu;

{$mode objfpc}{$H+}

interface

uses
  uCmdCatalog;

procedure AddMenuCommands(Catalog: TCmdCatalog);

implementation

uses
  uCmdEffect;

const
  NOTHING = [];

procedure AddMenuCommands(Catalog: TCmdCatalog);
  procedure Cmd(const AName: string; ACategory: TCmdCategory;
    AAlways, APossible: TCmdEffects; const ARules: array of TCmdRule;
    const ADescription: string);
  var
    Info: TCmdInfo;
    i: Integer;
  begin
    Info := Default(TCmdInfo);
    Info.Space := csMenu;
    Info.Name := AName;
    Info.Category := ACategory;
    Info.Description := ADescription;
    Info.Always := AAlways;
    Info.Possible := APossible;
    SetLength(Info.Rules, Length(ARules));
    for i := 0 to High(ARules) do
      Info.Rules[i] := ARules[i];
    Catalog.Add(Info);
  end;

  // without parameters that matter
  procedure Cmd(const AName: string; ACategory: TCmdCategory;
    AAlways: TCmdEffects; const ADescription: string);
  begin
    Cmd(AName, ACategory, AAlways, NOTHING, [], ADescription);
  end;

begin
  Cmd('FileNew', ccFile, [ceUiControl], 'Opens a new, empty editor window.');
  Cmd('FileNewAdvanced', ccFile, [ceUiControl],
    'Opens a new editor window with a given size, fill byte and mode.');
  Cmd('FileOpen', ccFile, [ceFileRead, ceUiControl], NOTHING,
    [CmdTarget(ceFileRead, 1)], 'Opens one or more files.');
  Cmd('FileInsertFile', ccFile, [ceFileRead, ceEditorWrite], NOTHING,
    [CmdTarget(ceFileRead, 1)], 'Inserts the contents of a file.');
  Cmd('FileInsertPartialFile', ccFile, [ceFileRead, ceEditorWrite], NOTHING,
    [CmdTarget(ceFileRead, 1)], 'Inserts a part of a file.');
  Cmd('FilePasteOverFile', ccFile, [ceEditorRead, ceFileWrite], NOTHING,
    [CmdTarget(ceFileWrite, 1)],
    'Writes the data or the selection over a part of a file.');
  Cmd('FileSave', ccFile, [ceFileWrite], 'Saves the file.');
  Cmd('FileSaveAs', ccFile, [ceFileWrite], NOTHING,
    [CmdSaves(1)], 'Saves the data under another name.');
  Cmd('FileSaveCopyAs', ccFile, [ceFileWrite], NOTHING,
    [CmdSaves(1)], 'Saves the data as another file, the window keeps its own.');
  Cmd('FileSaveSelection', ccFile, [ceFileWrite], NOTHING,
    [CmdTarget(ceFileWrite, 1)], 'Saves the selection as a file.');
  Cmd('FilePrint', ccFile, [ceEditorRead, cePrint], 'Prints the data.');
  Cmd('FileExit', ccFile, [ceEditorDiscard], 'Ends Tiny Hexer.');
  Cmd('FileOpenFolder', ccFile, [ceRunProgram],
    'Shows the file in the Windows Explorer.');
  Cmd('FileCopyPath', ccFile, [ceClipWrite],
    'Copies the full path of the file to the clipboard.');
  Cmd('FileCopyName', ccFile, [ceClipWrite],
    'Copies the name of the file to the clipboard.');
  Cmd('FileClose', ccFile, [ceEditorDiscard], NOTHING,
    [CmdTarget(ceEditorDiscard, 1)], 'Closes an editor window.');
  Cmd('FileCloseAll', ccFile, [ceEditorDiscard], 'Closes all editor windows.');
  Cmd('FileCloseAllButActive', ccFile, [ceEditorDiscard],
    'Closes all editor windows except the active one.');
  Cmd('FileCloseAllButPinned', ccFile, [ceEditorDiscard],
    'Closes all editor windows whose tab is not pinned.');
  Cmd('FileCloseAllLeft', ccFile, [ceEditorDiscard],
    'Closes the editor windows left of the active tab.');
  Cmd('FileCloseAllRight', ccFile, [ceEditorDiscard],
    'Closes the editor windows right of the active tab.');
  // loses nothing
  Cmd('FileCloseAllUnchanged', ccFile, [ceUiControl],
    'Closes all editor windows without unsaved changes.');
  Cmd('FileReload', ccFile, [ceFileRead, ceDriveRead, ceProcessRead, ceEditorDiscard],
    'Reads the file, the sectors or the process memory again and drops the changes.');

  Cmd('EditUndo', ccEdit, [ceEditorWrite], 'Takes the last change back.');
  Cmd('EditRedo', ccEdit, [ceEditorWrite], 'Does the last undone change again.');
  Cmd('EditUndoClearBuffer', ccEdit, [ceEditorDiscard],
    'Clears the undo data, the changes cannot be undone any more.');
  Cmd('EditCut', ccEdit, [ceEditorWrite, ceClipWrite],
    'Moves the selection to the clipboard.');
  Cmd('EditCopy', ccEdit, [ceEditorRead, ceClipWrite],
    'Copies the selection to the clipboard.');
  Cmd('EditPaste', ccEdit, [ceClipRead, ceEditorWrite],
    'Inserts the contents of the clipboard.');
  Cmd('EditInsertNibble', ccEdit, [ceEditorWrite],
    'Inserts a half byte at the current position.');
  Cmd('EditDeleteNibble', ccEdit, [ceEditorWrite],
    'Deletes a half byte at the current position.');
  Cmd('EditReplaceBytes', ccEdit, [ceEditorWrite],
    'Replaces bytes at a position. Parameters: position, bytes as hex digits.');
  Cmd('EditSelectAll', ccEdit, [ceUiControl], 'Selects all data.');
  Cmd('EditFindReplace', ccEdit, [ceEditorRead], [ceEditorWrite], [],
    'Finds data and replaces it if wanted.');
  Cmd('EditFindNext', ccEdit, [ceEditorRead], [ceEditorWrite], [],
    'Repeats the last search.');
  Cmd('EditFindStore', ccEdit, [ceEditorRead, ceUiControl],
    'Finds all places of some data and puts them into the position list.');
  Cmd('EditConvert', ccEdit, [ceEditorWrite],
    'Converts the data to another character set or byte order.');
  Cmd('EditGoto', ccEdit, [ceUiControl], 'Goes to a position.');
  Cmd('EditSelect', ccEdit, [ceUiControl], 'Selects a range.');
  Cmd('EditAddToPosList', ccEdit, [ceEditorRead, ceUiControl],
    'Adds the current position to the position list.');
  Cmd('EditDelete', ccEdit, [ceEditorWrite], 'Deletes the selection.');

  Cmd('ViewNumberOct', ccView, [ceUiControl], 'Shows octal numbers.');
  Cmd('ViewNumberDec', ccView, [ceUiControl], 'Shows decimal numbers.');
  Cmd('ViewNumberHex', ccView, [ceUiControl], 'Shows hexadecimal numbers.');
  Cmd('ViewEditorOffsetOct', ccView, [ceUiControl], 'Shows octal offsets.');
  Cmd('ViewEditorOffsetDec', ccView, [ceUiControl], 'Shows decimal offsets.');
  Cmd('ViewEditorOffsetHex', ccView, [ceUiControl], 'Shows hexadecimal offsets.');
  Cmd('ViewEditorOffsetNone', ccView, [ceUiControl], 'Hides the offsets.');
  Cmd('ViewEditorOffsetAbsolute', ccView, [ceUiControl],
    'Shows absolute offsets for sectors and memory blocks.');
  Cmd('ViewToggleInsertMode', ccView, [ceUiControl],
    'Switches between insert and overwrite mode.');
  Cmd('ViewReadOnlyView', ccView, [ceUiControl],
    'Protects the data in the editor against changes.');
  Cmd('ViewTranslationUTF16LE', ccView, [ceUiControl],
    'Shows the characters as UTF-16, little endian.');
  Cmd('ViewTranslationUTF16BE', ccView, [ceUiControl],
    'Shows the characters as UTF-16, big endian.');
  // these seven are made at run time, they are not in the lfm
  Cmd('ViewTranslationASCII7bits', ccView, [ceUiControl],
    'Shows the characters as 7 bit ASCII.');
  Cmd('ViewTranslationCustomTranslation', ccView, [ceUiControl],
    'Shows the characters with the user defined table.');
  Cmd('ViewTranslationDos8bits', ccView, [ceUiControl],
    'Shows the characters as 8 bit DOS text.');
  Cmd('ViewTranslationEBCDICCodepage38', ccView, [ceUiControl],
    'Shows the characters as EBCDIC code page 38.');
  Cmd('ViewTranslationMacintosh', ccView, [ceUiControl],
    'Shows the characters as Macintosh text.');
  Cmd('ViewTranslationUTF8', ccView, [ceUiControl],
    'Shows the characters as UTF-8.');
  Cmd('ViewTranslationWindows', ccView, [ceUiControl],
    'Shows the characters as Windows text.');
  Cmd('ViewToolBar', ccView, [ceUiControl], 'Shows or hides the tool bar.');
  Cmd('ViewWindowBar', ccView, [ceUiControl], 'Shows or hides the window bar.');
  Cmd('ViewThemeSystem', ccView, [ceUiControl], 'Uses the design set in Windows.');
  Cmd('ViewThemeLight', ccView, [ceUiControl], 'Uses the light design.');
  Cmd('ViewThemeDark', ccView, [ceUiControl], 'Uses the dark design.');
  Cmd('ViewSynchronize', ccView, [ceUiControl],
    'Scrolls two editor windows together.');
  Cmd('ViewPositionFromEOF', ccView, [ceUiControl],
    'Shows the position from the end of the file.');

  // the settings change only when the user confirms the dialog
  Cmd('ToolsSettings', ccTools, [ceUiControl], [ceSettings],
    [CmdInDialog(ceSettings)], 'Shows the settings of Tiny Hexer, on the page with the name given.');
  Cmd('ToolsEditorSettings', ccTools, [ceUiControl], [ceSettings],
    [CmdInDialog(ceSettings)], 'Shows the settings of the editor, on the page with the name given.');
  Cmd('ToolsCommandPalette', ccTools, [ceUiControl],
    'Shows the command palette, where the user finds and runs commands.');
  Cmd('HelpAbout', ccHelp, [ceUiControl], 'Shows the about box.');
  Cmd('HelpIndex', ccHelp, [ceUiControl], 'Shows the help.');
  Cmd('HelpVersionHistory', ccHelp, [ceUiControl], 'Shows the version history.');
  Cmd('HelpScriptReference', ccHelp, [ceUiControl], 'Shows the script reference.');
  Cmd('HelpLog', ccHelp, [ceUiControl], 'Shows the log window.');

  Cmd('ToolsStructureViewer', ccTools, [ceUiControl],
    'Shows or hides the structure viewer.');
  Cmd('ToolsValueEditor', ccTools, [ceUiControl], 'Shows or hides the value editor.');
  // the commands of the script are checked themselves
  Cmd('ToolsExecuteScript', ccTools, [ceFileRead], NOTHING,
    [CmdTarget(ceFileRead, 1)], 'Runs a script.');
  Cmd('ToolsPosList', ccTools, [ceUiControl], 'Shows or hides the position list.');
  Cmd('ToolsCalculator', ccTools, [ceUiControl], 'Shows or hides the calculator.');

  Cmd('BookmarkEdit', ccBookmark, [ceUiControl], 'Shows the bookmarks to change them.');
  Cmd('BookmarkAdd', ccBookmark, [ceUiControl],
    'Adds the current position to the bookmarks.');

  Cmd('CompareShowDiffs', ccCompare, [ceUiControl],
    'Highlights the differences of the last comparison.');
  Cmd('CompareCompareFile', ccCompare, [ceEditorRead, ceFileRead], NOTHING,
    [CmdTarget(ceFileRead, 1)], 'Compares the data with a file.');
  Cmd('CompareCompareSelFile', ccCompare, [ceEditorRead, ceFileRead], NOTHING,
    [CmdTarget(ceFileRead, 1)], 'Compares the selection with a file.');
  Cmd('CompareCompareEditor', ccCompare, [ceEditorRead],
    'Compares the data with another editor window.');
  Cmd('CompareCompareSelEditor', ccCompare, [ceEditorRead],
    'Compares the selection with another editor window.');
  Cmd('CompareCompareSimilarity', ccCompare, [ceEditorRead],
    'Compares the data with another editor window, with a tolerance.');
  Cmd('CompareReset', ccCompare, [ceUiControl],
    'Clears the result of the last comparison.');
  Cmd('ComparePrevious', ccCompare, [ceUiControl], 'Goes to the previous difference.');
  Cmd('CompareNext', ccCompare, [ceUiControl], 'Goes to the next difference.');

  Cmd('WindowTileH', ccWindow, [ceUiControl], 'Tiles the windows horizontally.');
  Cmd('WindowTileV', ccWindow, [ceUiControl], 'Tiles the windows vertically.');
  Cmd('WindowCascade', ccWindow, [ceUiControl], 'Cascades the windows.');
  Cmd('WindowPinTab', ccWindow, [ceUiControl],
    'Pins or unpins the tab of the active window.');
  Cmd('WindowSortName', ccWindow, [ceUiControl], 'Sorts the tabs by name.');
  Cmd('WindowSortPath', ccWindow, [ceUiControl], 'Sorts the tabs by path.');
  Cmd('WindowSortType', ccWindow, [ceUiControl], 'Sorts the tabs by file type.');
  Cmd('WindowSortSize', ccWindow, [ceUiControl], 'Sorts the tabs by size.');
  Cmd('WindowSortTime', ccWindow, [ceUiControl],
    'Sorts the tabs by modification time.');

  Cmd('DiskOpenDrive', ccDrive, [ceDriveRead], NOTHING,
    [CmdTarget(ceDriveRead, 1)], 'Opens a drive in an editor window.');
  Cmd('DiskOpenFileAsDrive', ccDrive, [ceFileRead], NOTHING,
    [CmdTarget(ceFileRead, 1)], 'Opens a disk image in sector mode.');
  Cmd('DiskPreviousSector', ccDrive, [ceDriveRead], [ceEditorDiscard],
    [CmdInDialog(ceEditorDiscard)], 'Reads the previous sector.');
  Cmd('DiskNextSector', ccDrive, [ceDriveRead], [ceEditorDiscard],
    [CmdInDialog(ceEditorDiscard)], 'Reads the next sector.');
  Cmd('DiskGotoSectorPosition', ccDrive, [ceDriveRead], [ceEditorDiscard],
    [CmdInDialog(ceEditorDiscard)], 'Reads a given sector.');
  Cmd('DiskFirstSector', ccDrive, [ceDriveRead], [ceEditorDiscard],
    [CmdInDialog(ceEditorDiscard)], 'Reads the first sector.');
  Cmd('DiskLastSector', ccDrive, [ceDriveRead], [ceEditorDiscard],
    [CmdInDialog(ceEditorDiscard)], 'Reads the last sector.');
  Cmd('DiskWriteSector', ccDrive, [ceDriveWrite],
    'Writes the changed sectors to the drive.');

  // asked where it happens, with the name and the number of the process
  Cmd('ProcessReadMemory', ccProcess, [ceProcessRead],
    'Reads the memory of a running program.');
  Cmd('ProcessWriteMemory', ccProcess, [ceProcessWrite],
    'Writes the data into the memory of a running program.');

  Cmd('MacroRecordStart', ccMacro, [ceUiControl], 'Starts to record a macro that begins in this window, by its title.');
  Cmd('MacroRecordRelative', ccMacro, [ceUiControl],
    'Starts to record a macro that begins in the window that is active when it is played.');
  Cmd('MacroRecordStop', ccMacro, [ceUiControl], [ceFileWrite],
    [CmdIfGiven(ceFileWrite, 1)], 'Ends the recording and saves the macro.');
  Cmd('MacroRecordPause', ccMacro, [ceUiControl],
    'Pauses the recording or goes on with it.');
end;

initialization
  AddMenuCommands(CmdCatalog);
end.
