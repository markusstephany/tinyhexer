(*
  Tiny Hexer - main program
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

program tinyhexer;
{$MODE DELPHI}

uses
  Interfaces,
  Windows,
  Forms,
  THThemeEngine,
  ffmTinyHexer1Main in 'forms\ffmTinyHexer1Main.pas' {fmTinyHexer1Main},
  fdlgFindReplace in 'forms\fdlgFindReplace.pas' {dlgFindReplace},
  fdlgConvert in 'forms\fdlgConvert.pas' {dlgConvert},
  fdlgSettings in 'forms\fdlgSettings.pas' {dlgSettings},
  uStrings in 'core\uStrings.pas',
  uScript in 'script\uScript.pas',
  ffmEditValue in 'forms\ffmEditValue.pas' {fmEditValue},
  fdlgEditBookmarks in 'forms\fdlgEditBookmarks.pas' {dlgEditBookmarks},
  fdlgSelect in 'forms\fdlgSelect.pas' {dlgSelect},
  uUtils in 'core\uUtils.pas',
  ffmChild in 'forms\ffmChild.pas' {fmChild},
  fdlgWriteProcess in 'forms\fdlgWriteProcess.pas' {dlgWriteProcess},
  fdlgOpenDisk in 'forms\fdlgOpenDisk.pas' {dlgOpenDisk},
  uElevation in 'forms\uElevation.pas',
  uLclModalCursor in 'lcl\uLclModalCursor.pas',
  fdlgOpenProcess in 'forms\fdlgOpenProcess.pas' {dlgOpenProcess},
  uHelpIndices in 'core\uHelpIndices.pas',
  ffmStructView in 'forms\ffmStructView.pas' {fmStructView},
  ffmPrinting in 'forms\ffmPrinting.pas' {fmPrinting},
  uMTHForm in 'core\uMTHForm.pas',
  fdlgTextBox in 'forms\fdlgTextBox.pas' {dlgTextBox},
  fdlgLog in 'forms\fdlgLog.pas' {dlgLog},
  fdlgChooseWindow in 'forms\fdlgChooseWindow.pas' {dlgChooseWindow},
  fdlgPasteFormat in 'forms\fdlgPasteFormat.pas' {dlgPasteFormat},
  uExpression in 'script\uExpression.pas',
  ffmPosList in 'forms\ffmPosList.pas' {fmPosList},
  uRegExpHelper in 'core\uRegExpHelper.pas',
  uPlugins in 'script\uPlugins.pas',
  uLocalPlugin in 'core\uLocalPlugin.pas',
  uAllModules in 'modules\uAllModules.pas',
  THHexEditor in 'components\THHexEditor.pas',
  THHexEditorEx in 'components\THHexEditorEx.pas',
  fdlgInsertPartialFile in 'forms\fdlgInsertPartialFile.pas' {dlgInsertPartialFile},
  fdlgPasteOverFile in 'forms\fdlgPasteOverFile.pas' {dlgPasteOverFile},
  uEditorExport in 'core\uEditorExport.pas',
  fdlgExport in 'forms\fdlgExport.pas' {dlgExport},
  fdlgCalc in 'forms\fdlgCalc.pas' {dlgCalc},
  fdlgOpenDiskImage in 'forms\fdlgOpenDiskImage.pas' {dlgOpenDiskImage},
  uDataConv in 'core\uDataConv.pas',
  uSettings in 'core\uSettings.pas',
  uUserInput in 'core\uUserInput.pas',
  uPersistence in 'core\uPersistence.pas',
  fdlgSimilarityComparison in 'forms\fdlgSimilarityComparison.pas' {dlgSimilarityComparison},
  uMacro in 'core\uMacro.pas',
  uKeyMap in 'core\uKeyMap.pas'
,
  fdlgNewFileAdvanced in 'forms\fdlgNewFileAdvanced.pas' {dlgNewFileAdvanced};

{$R *.res}
// *.res belongs to lazarus (manifest, version info); the program icon
{$R res\tinyhexer_ico.rc}

function SetDllDirectoryW(lpPathName: PWideChar): BOOL; stdcall;
  external 'kernel32.dll' name 'SetDllDirectoryW';
function SetSearchPathMode(Flags: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'SetSearchPathMode';

const
  BASE_SEARCH_PATH_ENABLE_SAFE_SEARCHMODE = $00000001;
  BASE_SEARCH_PATH_PERMANENT = $00008000;

begin
  // no dlls from the current folder (dll planting); the program folder and
  // system32 stay in the search order, so do the dlls of scripts
  SetDllDirectoryW('');
  // SearchPath (programs started by scripts) looks into the current folder
  // only after the system folders
  SetSearchPathMode(BASE_SEARCH_PATH_ENABLE_SAFE_SEARCHMODE or BASE_SEARCH_PATH_PERMANENT);
  InitStuff;
  Application.Initialize;
  // the main window itself is in the taskbar, not the hidden one of the lcl
  Application.MainFormOnTaskBar := True;
  UserInputStart;
  // the parts windows draws itself follow the theme in every window
  InstallThemeEngine;
  Application.CreateForm(TfmTinyHexer1Main, fmTinyHexer1Main);
  Application.Run;
end.







