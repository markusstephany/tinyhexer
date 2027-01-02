(*
  Tiny Hexer - the global settings and the base of their pages
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uGlobalOptions;

{$MODE DELPHI}

interface

uses
  Classes, SysUtils, ImgList, uMacro, uUtils, uKeyMap, uSettingsPages, uPermitRules,
  uScriptFind;

const
  PAGE_TOOLBAR = 'toolbar';
  PAGE_SHORTCUTS = 'shortcuts';

type
  PHotKeyRec = ^THotKeyRec;
  THotkeyRec = record
    a: TAction;
    Menu, Command: string;
    s: TShortCut;
  end;

  // the server for ai tools
  TMcpOptions = record
    Enabled: Boolean;
    Port: Word;
    Token: string;
    Status: string;  // only shown
    Scripts: TScriptFiles; // the scripts that are tools
  end;

  TGlobalOptions = record
    HotKeyList: TStrings;
    ShowHotKey: TAction; // the command chosen first on the page, nil: the first
    // OK: gives the commands their shortcuts, before a module changes its menu
    TakeHotKeys: procedure(List: TStrings) of object;
    // the tool bar: a line for each button, empty for a separator
    ToolBar, ToolBarDefault: string;
    ToolBarActions: TStrings; // all that can be on it: their line and the action
    ToolBarIcons: TCustomImageList;
    TakeToolBar: procedure(const Lines: string) of object;
    Mcp: TMcpOptions;
    TakeMcp: procedure(const Value: TMcpOptions) of object;
    Permits: TPermitOptions;
    OpenDialog: TOpenDialogProc;
    PosDisplayFromEOF: boolean;
    ExplorerIntegration: boolean;
    KeyMap: TKeyMap;
    NewWindowAtStartup: boolean;
    TempPath: string;

    OLEDragAndDrop: boolean;
    MaxUndoBuffer: integer; // kb
    MaximizeNewChildren: boolean;
    InitialInsertMode: boolean;
    HexLowerChars: boolean;
    UndoAfterSave: boolean;

    CreateBackups: boolean;
    BackupFileExt: string;

    ClipBoardTextIsHex: boolean;
    ClipboardIsPersistent: boolean;

    EscapeChar: Char;
    EscapedChars: TSysCharSet;
    ZoomOnWheel: boolean;
    TileOnSynchronize: boolean;
    // a dialog waits behind another program (uDialogNotice)
    NotifyOfDialogs: boolean;
    // of THDataTypes
    ShortFloats: boolean;
  end;

  { a page for the settings of the main window }
  TGlobalPage = class(TSettingsPage)
  public
    class var Options: ^TGlobalOptions; // while the dialog is open
  end;

// the search fields: each word of Search is in Text, in any order
function FitsSearch(const Search, Text: string): Boolean;

implementation

uses
  LazUTF8;

function FitsSearch(const Search, Text: string): Boolean;
var
  W, S: string;
begin
  S := UTF8LowerCase(Text);
  for W in UTF8LowerCase(Search).Split([' ']) do
    if (W <> '') and (Pos(W, S) = 0) then
      Exit(False);
  Result := True;
end;

end.
