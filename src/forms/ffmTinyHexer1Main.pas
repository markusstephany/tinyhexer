(*
  Tiny Hexer - main window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit ffmTinyHexer1Main;

{$MODE DELPHI}

interface

uses
  THFloat80,
  uMTHForm, Windows, Messages, SysUtils, Classes, Graphics, Controls, ActnList,
  LCLType, LMessages,
  Forms, uExpression,
  Dialogs, THHexEditor, THHexEditorEx, THCharsets, Menus,
  StdCtrls, commctrl, buttons, fDlgFindReplace,
  uGlobalOptions, fdlgSettings, uUtils, uTaggedPositions, uRun, uRunLock, uDialogNotice, uCmdEffect, uMcpServer, ImgList, ToolWin, ComCtrls, THDrawUtils, THLists, THThemeApply, THThemeCore, THTabBar, THDocking,
  fFmChild, strUtils, shellapi,  uHelp, // own html help
  uScript,
  uPlugins, uModules,
  clipbrd,
  uDataConv, THDataTypes,
  fDlgEditBookmarks, uMacro, uKeyMap,
  ExtCtrls, uPalette, uSearchRange, uSettingsPages, uCmdCatalog, THClipGate, uPermitRules, LazUTF8;

type

  TShortcutStorage = class(TList)
  private
    function GetItem(Index: integer): PHotKeyRec;
    procedure SetItem(Index: integer; const Value: PHotKeyRec);
  protected
    procedure Notify(Ptr: Pointer; Action: TListNotification); override;
  public
    function IndexOfAction(Action: TAction): integer;
    function Add(Action: TAction; Hotkey: TShortcut): integer;
    property Items[Index: integer]: PHotkeyRec read GetItem write SetItem;
  end;

  TSFileType = (ftHexEditor, ftClipboard, ftStructureBrowser, ftBuffer);

  TOpenFile = record
    _Editor: TCustomTHHexEditor;
    _DPosition: Int64;
    _Access: DWORD;
    _Type: TSFileType;
    _ClipFormat: Int64;
    _Buffer: TMemoryStream;
    _Writer: TClipWriter;
  end;
  TOpenFiles = array of TOpenFile;

  TStatusType = (stSize, stPosition, stSelection, stModified, stReadOnly,
    stInsOvw, stTranslation, stHint, stFixed,stRecording);

  // a command of a module (uModules)
  TModuleAction = class(TAction)
  end;

  // the entries a module changes while the program runs (SetItems)
  TModuleItemAction = class(TAction)
  protected
    function GetMacroName: string; override;
  public
    List: string;
    Command: string; // CMD.<Command>, '' for none
    Suggested: TShortCut; // until SuggestShortCuts has seen it
    IsContent: Boolean;   // see TModuleItem
  end;

  // a command of the main menu
  TMenuCommand = record
    Action: TAction;
    Menu: string;  // the names of the menus above it
    Shown: Boolean;
  end;
  TMenuCommands = array of TMenuCommand;

  TModuleMenuItem = class(TMenuItem)
  public
    List: string;
  end;

  TfmTinyHexer1Main = class(TMTHForm, IModuleHost)
    StatusBar1: TTHStatusBar;
    MainMenu1: TMainMenu;
    alMain: TActionList;
    acFileOpen: TAction;
    acFileNew: TAction;
    mnFile: TMenuItem;
    New1: TMenuItem;
    Open1: TMenuItem;
    ilMain: TImageList;
    ilDisabled: TImageList;
    acFileSave: TAction;
    Save1: TMenuItem;
    acFileSaveAs: TAction;
    acFileSaveCopyAs: TAction;
    SaveCopyAs1: TMenuItem;
    SaveAs1: TMenuItem;
    N1: TMenuItem;
    acFileExit: TAction;
    Exit1: TMenuItem;
    acEditUndo: TAction;
    mnEdit: TMenuItem;
    Undo1: TMenuItem;
    acEditRedo: TAction;
    Redo1: TMenuItem;
    acEditCopy: TAction;
    N3: TMenuItem;
    Copy1: TMenuItem;
    acEditCut: TAction;
    Cut1: TMenuItem;
    acEditPaste: TAction;
    Paste1: TMenuItem;
    acEditInsertNibble: TAction;
    acEditDeleteNibble: TAction;
    acEditReplaceBytes: TAction;
    acEditSelectAll: TAction;
    N4: TMenuItem;
    InsertNibble1: TMenuItem;
    DeleteNibble1: TMenuItem;
    SelectAll1: TMenuItem;
    acEditFindReplace: TAction;
    acEditFindNext: TAction;
    N5: TMenuItem;
    Find1: TMenuItem;
    FindNext1: TMenuItem;
    pmHexer: TPopupMenu;
    Cut2: TMenuItem;
    Copy2: TMenuItem;
    Paste2: TMenuItem;
    Undo2: TMenuItem;
    Redo2: TMenuItem;
    N6: TMenuItem;
    N7: TMenuItem;
    SelectAll2: TMenuItem;
    acEditConvert: TAction;
    N8: TMenuItem;
    Convert1: TMenuItem;
    mnView: TMenuItem;
    mnTranslation: TMenuItem;
    N9: TMenuItem;
    acFilePrint: TAction;
    Print1: TMenuItem;
    pmHexOffset: TPopupMenu;
    acViewEditorOffsetHex: TAction;
    acViewEditorOffsetDec: TAction;
    acViewEditorOffsetOct: TAction;
    OffsetFormat1: TMenuItem;
    Hex1: TMenuItem;
    Decimal1: TMenuItem;
    Octal1: TMenuItem;
    N11: TMenuItem;
    Octal2: TMenuItem;
    Decimal2: TMenuItem;
    Hex2: TMenuItem;
    N12: TMenuItem;
    N15: TMenuItem;
    acEditGoto: TAction;
    N14: TMenuItem;
    Goto1: TMenuItem;
    acViewReadOnlyView: TAction;
    NoEditing1: TMenuItem;
    NoEditing2: TMenuItem;
    acToolsSettings: TAction;
    acToolsCommandPalette: TAction;
    mnCommandPalette: TMenuItem;
    N49: TMenuItem;
    mnToolsSettings: TMenuItem;
    acViewTranslationUTF16LE: TAction;
    acViewTranslationUTF16BE: TAction;
    miUtf16LE: TMenuItem;
    miUtf16BE: TMenuItem;
    mnHelp: TMenuItem;
    acHelpAbout: TAction;
    About1: TMenuItem;
    acViewEditorOffsetNone: TAction;
    None1: TMenuItem;
    None2: TMenuItem;
    acToolsStructureViewer: TAction;
    StructureViewer1: TMenuItem;
    acFileSaveSelection: TAction;
    Saveselection1: TMenuItem;
    acFileInsertFile: TAction;
    InsertFile1: TMenuItem;
    acToolsValueEditor: TAction;
    ValueEditor1: TMenuItem;
    mnTools: TMenuItem;
    N18: TMenuItem;
    mnBookmarks: TMenuItem;
    acBookmarkEdit: TAction;
    Editbookmarks1: TMenuItem;
    acBookmarkAdd: TAction;
    Addbookmark1: TMenuItem;
    acEditSelect: TAction;
    Select1: TMenuItem;
    acCompareShowDiffs: TAction;
    mnCompare: TMenuItem;
    Highlightcomparisondifferences1: TMenuItem;
    acCompareCompareFile: TAction;
    Compare2: TMenuItem;
    acCompareCompareSelFile: TAction;
    Compareselection1: TMenuItem;
    N17: TMenuItem;
    acCompareReset: TAction;
    N21: TMenuItem;
    Reset1: TMenuItem;
    acComparePrevious: TAction;
    acCompareNext: TAction;
    N22: TMenuItem;
    Previous1: TMenuItem;
    Next1: TMenuItem;
    mnWindow: TMenuItem;
    acWindowTileH: TAction;
    acWindowTileV: TAction;
    acWindowCascade: TAction;
    Cascade1: TMenuItem;
    ilehorizontally1: TMenuItem;
    ilevertically1: TMenuItem;
    N23: TMenuItem;
    acFileClose: TAction;
    N26: TMenuItem;
    Close1: TMenuItem;
    acFileCloseAll: TAction;
    acWindowPinTab: TAction;
    acFileOpenFolder: TAction;
    acFileCopyPath: TAction;
    acFileCopyName: TAction;
    acWindowSortName: TAction;
    acWindowSortPath: TAction;
    acWindowSortType: TAction;
    acWindowSortSize: TAction;
    acWindowSortTime: TAction;
    acFileCloseAllButActive: TAction;
    acFileCloseAllButPinned: TAction;
    acFileCloseAllLeft: TAction;
    acFileCloseAllRight: TAction;
    acFileCloseAllUnchanged: TAction;
    CloseAll1: TMenuItem;
    acDiskOpenDrive: TAction;
    DiskMenu: TMenuItem;
    Opendrive1: TMenuItem;
    acDiskPreviousSector: TAction;
    acDiskNextSector: TAction;
    N28: TMenuItem;
    Loadprevioussector1: TMenuItem;
    Loadnextsector1: TMenuItem;
    acDiskGotoSectorPosition: TAction;
    Gotosector1: TMenuItem;
    acDiskFirstSector: TAction;
    acDiskLastSector: TAction;
    Loadlastsector1: TMenuItem;
    Loadfirstsector1: TMenuItem;
    N29: TMenuItem;
    acDiskWriteSector: TAction;
    Writebackchanges1: TMenuItem;
    acHelpIndex: TAction;
    N30: TMenuItem;
    Index1: TMenuItem;
    acToolsExecuteScript: TAction;
    ExecuteScript1: TMenuItem;
    N32: TMenuItem;
    NumberFormat1: TMenuItem;
    acViewNumberHex: TAction;
    acViewNumberDec: TAction;
    acViewNumberOct: TAction;
    Hexadecimal1: TMenuItem;
    Decimal3: TMenuItem;
    Octal3: TMenuItem;
    acProcessReadMemory: TAction;
    acProcessWriteMemory: TAction;
    N35: TMenuItem;
    Process1: TMenuItem;
    Readprocessmemory1: TMenuItem;
    Writetoprocessmemory1: TMenuItem;
    acCompareCompareSelEditor: TAction;
    acCompareCompareEditor: TAction;
    N36: TMenuItem;
    Compare3: TMenuItem;
    Compareselection2: TMenuItem;
    N37: TMenuItem;
    acHelpVersionHistory: TAction;
    Versionhistory1: TMenuItem;
    acHelpScriptReference: TAction;
    acHelpLog: TAction;
    mnHelpLog: TMenuItem;
    inyHexerScriptReference1: TMenuItem;
    acToolsPosList: TAction;
    PositionList1: TMenuItem;
    acEditAddToPosList: TAction;
    Storeinpositionlist1: TMenuItem;
    Storeinpositionlist2: TMenuItem;
    acEditFindStore: TAction;
    mnSearchTools: TMenuItem;
    FindAllandStore1: TMenuItem;
    acFileReload: TAction;
    Reload1: TMenuItem;
    N20: TMenuItem;
    ToolBar1: TToolBar;
    acViewToolBar: TAction;
    acViewThemeSystem: TAction;
    acViewThemeLight: TAction;
    acViewThemeDark: TAction;
    Theme1: TMenuItem;
    ThemeSystem1: TMenuItem;
    ThemeLight1: TMenuItem;
    ThemeDark1: TMenuItem;
    acViewWindowBar: TAction;
    N39: TMenuItem;
    ShowWindowBar1: TMenuItem;
    N40: TMenuItem;
    acToolsEditorSettings: TAction;
    mnToolsEditorSettings: TMenuItem;
    acViewSynchronize: TAction;
    N41: TMenuItem;
    Synchronize1: TMenuItem;
    N2: TMenuItem;
    acFileInsertPartialFile: TAction;
    InsertPartialFile1: TMenuItem;
    N10: TMenuItem;
    acFilePasteOverFile: TAction;
    PasteOverFile1: TMenuItem;
    acToolsCalculator: TAction;
    Calculator1: TMenuItem;
    N13: TMenuItem;
    acDiskOpenFileAsDrive: TAction;
    Opendiskimageorlargefileasdrive1: TMenuItem;
    acEditUndoClearBuffer: TAction;
    ClearUndobuffer1: TMenuItem;
    acViewEditorOffsetAbsolute: TAction;
    N16: TMenuItem;
    AbsoluteOffset1: TMenuItem;
    N19: TMenuItem;
    AbsoluteOffset2: TMenuItem;
    acEditDelete: TAction;
    Delete1: TMenuItem;
    acViewPositionFromEOF: TAction;
    N27: TMenuItem;
    ShowpositionrelativetoEOF1: TMenuItem;
    acMacroRecordStart: TAction;
    acMacroRecordRelative: TAction;
    RecordRelative1: TMenuItem;
    MenuItem64a: TMenuItem;
    acMacroRecordStop: TAction;
    acMacroRecordPause: TAction;
    mnMacroSub: TMenuItem;
    RecordScript1: TMenuItem;
    StopRecording1: TMenuItem;
    Pause1: TMenuItem;
    pmStatusSize: TPopupMenu;
    MenuItem1: TMenuItem;
    MenuItem2: TMenuItem;
    MenuItem3: TMenuItem;
    pmStatusPosSel: TPopupMenu;
    MenuItem12: TMenuItem;
    MenuItem13: TMenuItem;
    MenuItem14: TMenuItem;
    MenuItem15: TMenuItem;
    MenuItem16: TMenuItem;
    pmStatusInsOVW: TPopupMenu;
    MenuItem40: TMenuItem;
    pmStatusTranslation: TPopupMenu;
    pmStatusRecording: TPopupMenu;
    MenuItem64: TMenuItem;
    MenuItem65: TMenuItem;
    MenuItem66: TMenuItem;
    miUtf16LE2: TMenuItem;
    miUtf16BE2: TMenuItem;
    N31: TMenuItem;
    Numberformat2: TMenuItem;
    Numberformat3: TMenuItem;
    N38: TMenuItem;
    Macro1: TMenuItem;
    mnPopupTranslation: TMenuItem;
    N43: TMenuItem;
    acViewToggleInsertMode: TAction;
    InsertOverwritemode1: TMenuItem;
    Insertmode1: TMenuItem;
    acCompareCompareSimilarity: TAction;
    N44: TMenuItem;
    Similarity1: TMenuItem;
    N45: TMenuItem;
    N46: TMenuItem;
    acFileNewAdvanced: TAction;
    NewAdvanced1: TMenuItem;
    CopyasDecimal1: TMenuItem;
    N33: TMenuItem;
    N47: TMenuItem;
    CopyasDecimal2: TMenuItem;
    procedure acFileOpenExecute(Sender: TObject);
    procedure mnWindowClick(Sender: TObject);
    procedure acFileNewExecute(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure acFileSaveExecute(Sender: TObject);
    procedure acFileSaveAsExecute(Sender: TObject);
    procedure acFileSaveCopyAsExecute(Sender: TObject);
    procedure acFileSaveCopyAsUpdate(Sender: TObject);
    procedure acFileExitExecute(Sender: TObject);
    procedure acEditUndoExecute(Sender: TObject);
    procedure acEditRedoExecute(Sender: TObject);
    procedure acEditCopyExecute(Sender: TObject);
    procedure acEditCutExecute(Sender: TObject);
    procedure acEditPasteExecute(Sender: TObject);
    procedure acEditSelectAllExecute(Sender: TObject);
    procedure acEditInsertNibbleExecute(Sender: TObject);
    procedure acEditDeleteNibbleExecute(Sender: TObject);
    procedure acEditReplaceBytesExecute(Sender: TObject);
    procedure acEditFindReplaceExecute(Sender: TObject);
    procedure acEditConvertExecute(Sender: TObject);
    procedure acEditGotoExecute(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure acViewReadOnlyViewExecute(Sender: TObject);
    procedure acToolsSettingsExecute(Sender: TObject);
    procedure acToolsCommandPaletteExecute(Sender: TObject);
    procedure acViewTranslationUTF16LEExecute(Sender: TObject);
    procedure acViewTranslationUTF16BEExecute(Sender: TObject);
    procedure acHelpAboutExecute(Sender: TObject);
    procedure acToolsStructureViewerExecute(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure acEditUndoUpdate(Sender: TObject);
    procedure acFileSaveUpdate(Sender: TObject);
    procedure acFileSaveAsUpdate(Sender: TObject);
    procedure acEditRedoUpdate(Sender: TObject);
    procedure acEditCutUpdate(Sender: TObject);
    procedure acEditCopyUpdate(Sender: TObject);
    procedure acEditPasteUpdate(Sender: TObject);
    procedure acEditInsertNibbleUpdate(Sender: TObject);
    procedure acEditDeleteNibbleUpdate(Sender: TObject);
    procedure acEditReplaceBytesUpdate(Sender: TObject);
    procedure acEditSelectAllUpdate(Sender: TObject);
    procedure acEditFindReplaceUpdate(Sender: TObject);
    procedure acEditFindNextUpdate(Sender: TObject);
    procedure acEditConvertUpdate(Sender: TObject);
    procedure alMainUpdate(Action: TBasicAction;
      var Handled: Boolean);
    procedure acViewReadOnlyViewUpdate(Sender: TObject);
    procedure acFileSaveSelectionUpdate(Sender: TObject);
    procedure acFileSaveSelectionExecute(Sender: TObject);
    procedure acFileInsertFileUpdate(Sender: TObject);
    procedure acFileInsertFileExecute(Sender: TObject);
    procedure EditorChange(Sender: TObject);
    procedure EditorSelectionChanged(Sender: TObject);
    procedure EditorTopLeftChanged(Sender: TObject);
    procedure acToolsValueEditorExecute(Sender: TObject);
    procedure acBookmarkEditUpdate(Sender: TObject);
    procedure acBookmarkAddUpdate(Sender: TObject);
    procedure acBookmarkAddExecute(Sender: TObject);
    procedure acBookmarkEditExecute(Sender: TObject);
    procedure acEditSelectUpdate(Sender: TObject);
    procedure acEditSelectExecute(Sender: TObject);
    procedure acEditGotoUpdate(Sender: TObject);
    procedure ToolBar1DblClick(Sender: TObject);
    procedure ToolBar1Paint(Sender: TObject);
    procedure ThemeMainParts;
    function ThemedProps(const Props: string): string;
    function LightColors: string;
    function ThemeColors: string;
    function ChildColors(AChild: TfmChild): string;
    procedure SetChildColors(AChild: TfmChild; const Colors: string);
    function LightColorsOf(E: TTHHexEditorEx): string;
    procedure ApplyThemeColors;
    procedure acCompareShowDiffsUpdate(Sender: TObject);
    procedure acCompareShowDiffsExecute(Sender: TObject);
    procedure acCompareCompareFileUpdate(Sender: TObject);
    procedure acCompareCompareSelFileUpdate(Sender: TObject);
    procedure acCompareResetUpdate(Sender: TObject);
    procedure acCompareResetExecute(Sender: TObject);
    procedure acCompareCompareFileExecute(Sender: TObject);
    procedure acCompareCompareSelFileExecute(Sender: TObject);
    procedure acComparePreviousUpdate(Sender: TObject);
    procedure acCompareNextUpdate(Sender: TObject);
    procedure acCompareNextExecute(Sender: TObject);
    procedure acComparePreviousExecute(Sender: TObject);
    procedure acWindowTileHExecute(Sender: TObject);
    procedure acWindowTileVExecute(Sender: TObject);
    procedure acWindowCascadeExecute(Sender: TObject);
    procedure acWindowCascadeUpdate(Sender: TObject);
    procedure acWindowTileVUpdate(Sender: TObject);
    procedure acWindowTileHUpdate(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure acFileCloseUpdate(Sender: TObject);
    procedure acFileCloseExecute(Sender: TObject);
    procedure acFileCloseAllUpdate(Sender: TObject);
    procedure acFileCloseAllExecute(Sender: TObject);
    procedure acFileCloseMultipleExecute(Sender: TObject);
    procedure acFileCloseMultipleUpdate(Sender: TObject);
    procedure tcWindowsCloseTab(Sender: TObject; TabIndex: Integer);
    procedure tcWindowsPinTab(Sender: TObject; TabIndex: Integer);
    function tcWindowsIsPinned(TabIndex: Integer): Boolean;
    procedure CloseTabAsync(Data: PtrInt);
    procedure acWindowPinTabExecute(Sender: TObject);
    procedure acWindowPinTabUpdate(Sender: TObject);
    procedure acFileOpenFolderExecute(Sender: TObject);
    procedure acFileCopyPathExecute(Sender: TObject);
    procedure acFileOfWindowUpdate(Sender: TObject);
    procedure acWindowSortExecute(Sender: TObject);
    procedure acWindowSortUpdate(Sender: TObject);
    procedure ApplyStoredPin(Child: TfmChild);
    procedure StorePin(Child: TfmChild);
    procedure SetPinned(f: TfmChild; Value: Boolean);
    procedure MoveTabToGroup(TabIndex: Integer);
    function CloseMultipleAction(Index: Integer): TAction;
    procedure acDiskOpenDriveExecute(Sender: TObject);
    procedure acDiskNextSectorUpdate(Sender: TObject);
    procedure acDiskPreviousSectorUpdate(Sender: TObject);
    procedure acDiskPreviousSectorExecute(Sender: TObject);
    procedure acDiskNextSectorExecute(Sender: TObject);
    procedure acDiskGotoSectorPositionUpdate(Sender: TObject);
    procedure acDiskLastSectorUpdate(Sender: TObject);
    procedure acDiskFirstSectorUpdate(Sender: TObject);
    procedure acDiskFirstSectorExecute(Sender: TObject);
    procedure acDiskLastSectorExecute(Sender: TObject);
    procedure acDiskGotoSectorPositionExecute(Sender: TObject);
    procedure acDiskWriteSectorUpdate(Sender: TObject);
    procedure acDiskWriteSectorExecute(Sender: TObject);
    procedure acHelpIndexExecute(Sender: TObject);
    procedure acEditFindNextExecute(Sender: TObject);
    procedure acToolsExecuteScriptExecute(Sender: TObject);
    procedure acViewNumberHexExecute(Sender: TObject);
    procedure acViewNumberDecExecute(Sender: TObject);
    procedure acViewNumberOctExecute(Sender: TObject);
    procedure acViewNumberOctUpdate(Sender: TObject);
    procedure acViewNumberDecUpdate(Sender: TObject);
    procedure acViewNumberHexUpdate(Sender: TObject);
    procedure acViewEditorOffsetOctUpdate(Sender: TObject);
    procedure acViewEditorOffsetDecUpdate(Sender: TObject);
    procedure acViewEditorOffsetHexUpdate(Sender: TObject);
    procedure acViewEditorOffsetNoneUpdate(Sender: TObject);
    procedure acViewEditorOffsetOctExecute(Sender: TObject);
    procedure acViewEditorOffsetDecExecute(Sender: TObject);
    procedure acViewEditorOffsetHexExecute(Sender: TObject);
    procedure acViewEditorOffsetNoneExecute(Sender: TObject);
    procedure acProcessReadMemoryExecute(Sender: TObject);
    procedure acProcessWriteMemoryUpdate(Sender: TObject);
    procedure acProcessWriteMemoryExecute(Sender: TObject);
    procedure acCompareCompareSelEditorUpdate(Sender: TObject);
    procedure acCompareCompareEditorUpdate(Sender: TObject);
    procedure acCompareCompareEditorExecute(Sender: TObject);
    procedure acCompareCompareSelEditorExecute(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure acHelpVersionHistoryExecute(Sender: TObject);
    procedure acHelpScriptReferenceExecute(Sender: TObject);
    procedure acHelpLogExecute(Sender: TObject);
    procedure acToolsPosListExecute(Sender: TObject);
    procedure acEditAddToPosListUpdate(Sender: TObject);
    procedure acEditAddToPosListExecute(Sender: TObject);
    procedure acFileReloadUpdate(Sender: TObject);
    procedure acFileReloadExecute(Sender: TObject);
    procedure ChildFileChanged(C: TfmChild);
    procedure UpdateToolBarVisible;
    procedure acViewToolBarUpdate(Sender: TObject);
    procedure acViewToolBarExecute(Sender: TObject);
    procedure acViewWindowBarUpdate(Sender: TObject);
    procedure acViewWindowBarExecute(Sender: TObject);
    procedure acViewThemeExecute(Sender: TObject);
    procedure acViewThemeUpdate(Sender: TObject);
    procedure acViewTranslationUTF16LEUpdate(Sender: TObject);
    procedure acViewTranslationUTF16BEUpdate(Sender: TObject);
    procedure acToolsEditorSettingsExecute(Sender: TObject);
    procedure EditLook(const Page: string);
    procedure SetDefaultLook(const Props: string);
    procedure acViewSynchronizeUpdate(Sender: TObject);
    procedure acViewSynchronizeExecute(Sender: TObject);
    procedure acFileInsertPartialFileUpdate(Sender: TObject);
    procedure acFileInsertPartialFileExecute(Sender: TObject);
    procedure acFilePasteOverFileUpdate(Sender: TObject);
    procedure acFilePasteOverFileExecute(Sender: TObject);
    procedure acDiskOpenFileAsDriveExecute(Sender: TObject);
    procedure acEditUndoClearBufferUpdate(Sender: TObject);
    procedure acEditUndoClearBufferExecute(Sender: TObject);
    procedure acViewEditorOffsetAbsoluteUpdate(Sender: TObject);
    procedure acViewEditorOffsetAbsoluteExecute(Sender: TObject);
    procedure acEditDeleteUpdate(Sender: TObject);
    procedure acEditDeleteExecute(Sender: TObject);
    procedure StatusBar1ContextPopup(Sender: TObject; MousePos: TPoint;
      var Handled: Boolean);
    procedure acViewToggleInsertModeUpdate(Sender: TObject);
    procedure acViewToggleInsertModeExecute(Sender: TObject);
    procedure acCompareCompareSimilarityExecute(Sender: TObject);
    procedure acCompareCompareSimilarityUpdate(Sender: TObject);
    procedure acFileNewAdvancedExecute(Sender: TObject);
    procedure CopyasDecimal1Click(Sender: TObject);
  private
    type
      // the own tool windows, the first ones in FTools
      TToolWin = (twStructView, twCalc, twPosList, twValueEditor);
      TToolWindowInfo = record
        Window: TToolWindow;
        Action: TAction; // Tools menu, checked while shown
  end;
    var
      FTools: array of TToolWindowInfo;
      FMinimized: Boolean; // as told to the modules
  private
    procedure AddToolWindow(const AWindow: TToolWindow; AAction: TAction);
    procedure InitToolWindows;
    // shown or hidden as the settings say
    procedure LoadHelperWindow(const Tool: TToolWindowInfo);
    // those of the modules
    procedure LoadModuleWindows;
    procedure ModuleWindowExecute(Sender: TObject);
    function ToolStoredFloat(f: TForm; out R: TRect): Boolean;
    // T: the tool window F is; False for any other form (makes none)
    function ToolWindowOf(F: TObject; out T: Integer): Boolean;
    // the name of its command for scripts
    function ToolWindowName(T: Integer): string;
    // shows or hides it (a script may give the state), checks its action
    function ToggleToolWindow(T: Integer; Sender: TObject): Boolean;
  private
{$IFDEF TESTCORE}
  public // tests/orig reach the helpers of the form
{$ENDIF}
    FOldAppCount: QWord;
    FShortcutStorage: TShortcutStorage;
    FGlobalOpts: TGlobalOptions;
    FFindPrgAbs: boolean;
    FSearchAllSectors: boolean;
    FCurStat: TStatusType;
    FOpenFiles: TOpenFiles;
    // the answer of the user to the question before the sector changes
    FSectorAnswer: string;
    FSectorKept: Boolean;
    // see ScriptAnswer
    FCloseAnswer,
      FOpenAnswer: string;
    FSearchAllSectorsAsk,
      FOverwriteExistingList,
      FOverwriteExistingListAsk: boolean;
    FScriptArgs: TStrings;
    FRunScripts: boolean;
    FBusyChanged, FBusySelChanged: boolean;
    FHighlighters: array of record
      Owner: TObject;
      Proc: THighlightProc;
    end;
    FWaitingParams: array of string; // command lines of other instances (ReceiveParams)
    FForceChange: boolean;
    tcWindows: TTHTabBar;
    ilWindows: TImageList;
    // the window bar is wanted (View > Window bar); the tab bar shows when
    // it is wanted and windows are open
    FWindowBar: Boolean;
    // the tool bar is wanted (View > Show toolbar); it shows when it is
    // wanted and has buttons (settings page Toolbar)
    FToolBar: Boolean;
    FToolBarHasButtons: Boolean;
    FFirst: Boolean;
    // the lcl may call the first OnShow from inside CM_SHOWINGCHANGED, before the
    // window is visible (LoadState processes messages). the start routine then
    // waits until the window is shown, like with the vcl
    FInShowingChanged, FCheckStartPending: Boolean;
    FEditor_PropertiesAsString: string;
    { the colours of the hex view, a complete set for each design (fixed values,
      no system colours); FEditor_PropertiesAsString holds no colours }
    FDarkColors: string;
    FLightColors: string;
    // instead of them until the program ends, set by a script; '': none. never saved
    FOwnDarkColors: string;
    FOwnLightColors: string;
    FCurrentDiffBlocks: TStrings;
    FDiffBlocksVersion, FDiffBlocksSize: Int64; // what they were collected from
    FBookmarkList: TBookmarkList;
    // progress
    FPercent: Byte;
    // replace storage
    FFindReplaceRec: TFindReplaceRec;
    // find all storage
    FFindStoreRec: TFindReplaceRec;
    FSearchPlace: TSearchPlace;
    FSearchHint: Boolean; // the status bar says that a search went on at the other end
    // array of known translations, built at runtime
    FTranslationActions: array of TAction;
    // goto amount
    FGoto: string;
    { the resource of the tool bar icons, for the other theme }
    FImageRes: string;
    { the line icons loaded are those of the dark theme }
    FIconsDark: Boolean;
    FShortCutsLoaded: Boolean;
    FShortCutsOff: Boolean; // another window has the keyboard
    FDiskGoto: string;
    FTabsUpdating: Integer;   // nesting of UpdateWindowTaskBar
    FTabsRebuild: Boolean;    // RebuildWindowTabs after the last EndUpdate
    FPinnedFiles: TStringList; // files whose tab is pinned (saved in the settings)
    FMcp: TMcpServer; // server for ai tools, nil when off
    FMcpPort: Integer; // of the settings; the server may have another one
    FMcpError: string;
    FInstanceName: string;
    FPaletteRecent: TStringList; // the keys, that of the last use first
    FPaletteName: string;        // the workspace they belong to
    // the settings dialog is open / another instance has saved settings meanwhile
    FEditingGlobal, FSharedWaiting: Boolean;
    pmTabs: TPopupMenu;       // context menu of the tabs
    // starts or stops the mcp server as the settings say
    procedure McpApply;
    procedure LoadPermits;
    // Value: '' or the name a script has given to this instance
    procedure SetInstanceName(const Value: string);
    procedure ShowWindowOfTab(i: Integer);
    function MenuCommands: TMenuCommands;
    function PaletteItems: TPaletteItems;
    procedure LoadPaletteRecent;
    procedure SavePaletteRecent;
    procedure RunFromPalette(const Item: TPaletteItem);
    procedure TakeSharedSettings;
    procedure McpWriteStatus;

    procedure tcWindowsChange(Sender: TObject);
    procedure RebuildWindowTabs;
    procedure tcWindowsGetImageIndex(Sender: TObject; TabIndex: Integer; var
      ImageIndex: Integer);
    procedure tcWindowsContextPopup(Sender: TObject; MousePos: TPoint; var
      Handled: Boolean);
    procedure UpdateWindowTaskBar(Child: TfmChild; Kind: TLinkNotify);
    procedure RenewWindowBar;
    function L_GetVirtualIcon(ico: TIcon = nil): HIcon;
    function L_GetDiskIcon(ico: TIcon = nil): HIcon;
    procedure EditorMapChar(Sender: TObject; var AChar: WideChar);
    procedure EditorTypedChar(Sender: TObject; const CharCode: Word);
    procedure EditorDataChange(Sender: TObject; const APosition, ACount: Int64);
    procedure EditorKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure acEditFindStoreUpdate(Sender: TObject);
    procedure acEditFindStoreExecute(Sender: TObject);
    procedure acToolsCalculatorExecute(Sender: TObject);
    procedure acViewPositionFromEOFUpdate(Sender: TObject);
    procedure acViewPositionFromEOFExecute(Sender: TObject);
    procedure acMacroRecordPauseExecute(Sender: TObject);
    procedure acMacroRecordStopExecute(Sender: TObject);
    procedure acMacroRecordStartExecute(Sender: TObject);
    procedure acMacroRecordStartUpdate(Sender: TObject);
    procedure acMacroRecordStopUpdate(Sender: TObject);
    procedure acMacroRecordPauseUpdate(Sender: TObject);
    procedure EditorInvalidKey(Sender: TObject);
    procedure EditorInvalidKeyUD(Sender: TObject; const IsUpKey: boolean);
    procedure EditorProgress(Sender: TObject;
      const ProgressType: TTHProgressKind; const aName: TFileName;
      const Percent: Byte; var Cancel: Boolean);
    procedure DoOpenFile(const sFile: string);
    procedure DoOpenFiles(const sFiles: TStrings; RenewBar: boolean);

    function SearchPrepare(Editor: TCustomTHHexEditor;
      HelpNumber: Integer;
      var Rec: TFindReplaceRec; var Child: TfmChild; var StrToFind: string;
      var ChrWildcard: Char): boolean;

    procedure FindButtonClick(Sender: TObject; var CanReplace: boolean);
    procedure FormDropFiles(Sender: TObject; const FileNames: array of string);
    procedure PositionList_OnSelect(Sender: TObject; const Pos: TTaggedInt64;
      const Mouse: boolean;
      var OK: boolean; var Reason: string);
    procedure FindStoreButtonClick(Sender: TObject; var CanReplace: boolean);
    procedure SetNumber_Format(const Format: TNumberFormat);
    procedure ReplaceButtonClick(Sender: TObject);

    // check save file
    function CheckCanClose(AEditor: TTHHexEditorEx): Boolean;
    // the answer a script gives to the question of a command: '' if it gives
    // none, raises for another word
    function ScriptAnswer(const Words: array of string): string;
    // as above, about unsaved changes, until the command ends
    procedure CloseAnswerBegin(Sender: TObject);
    // for the macro: the answer of the user, or that he kept the sector
    procedure TakeSectorAnswer(Sender: TObject);
    procedure CloseAnswerEnd;
    function WarnWriteDiskSector(AChild: TFmChild): Boolean;
    // AWhole: all data are written, without the choice of the selection
    function DoWriteProcessMemory(AChild: TFmChild; AWhole: Boolean): Boolean;
    function WriteOrSaveFile(AEditor: TTHHexEditorEx): Boolean;
    // do save file
    function SaveFile(AEditor: TTHHexEditorEx; const ForceNewName: Boolean):
      Boolean;
    // idle handler
    procedure AppIdle(Sender: TObject; var Done: boolean);
    procedure CatchUpChanges;
    procedure DoExecuteScript(const ScriptName, ScriptParams: string);
    // a script with OPTION WINDOW is not run: its window, or how to get it
    procedure ShowScriptWindow(const FileName: string);
    procedure RunParams(sData: string);
    procedure RunWaitingParams(Data: PtrInt);
    procedure CheckSyncView(const diff: integer);
    procedure UpdateStatusbar(const FForce: Boolean = False);
    // translation handler
    procedure TranslationExecute(Sender: TObject);
    procedure TranslationUpdate(Sender: TObject);
    // load/save state
    procedure LoadSettings;
    procedure SaveSettings;
    procedure EnableMenuShortcuts(DoEnable: boolean);
    procedure LoadImages(const SRes: string);
    { adds the png resource ARes of AInst to ilMain, -1 if it cannot be read }
    function AddPngResource(AInst: THandle; const ARes: string): Integer;
    { faded copies of ilMain for disabled tool buttons }
    procedure RebuildDisabledImages;
    procedure ReloadThemeIcons;
    procedure ThemeChanged; override;
    procedure LoadGlobal;
    procedure SaveGlobal;
    // save/restore bookmarks and settings
    procedure LoadEditorSettings(AChild: TfmChild);
    procedure SaveEditorSettings(AChild: TfmChild);
    procedure StopModules;
    // IModuleHost
    procedure AddCommand(const Cmd: TModuleCommand);
    procedure AddLine(const Beside: string; Place: TMenuPlace);
    procedure AddMenu(const Name, Caption, Beside: string; Place: TMenuPlace);
    procedure ShowItem(const Name: string; Value: Boolean);
    procedure SetItems(const List, Beside: string; Place: TMenuPlace;
      const Items: array of TModuleItem);
    procedure AddWindow(const Cmd: TModuleCommand; const Window: TToolWindow);
    function IModuleHost.NextArg = ExtractScriptArg;
    function IModuleHost.NextFlag = CheckBoolScriptArg;
    function CurrentEditor: TTHHexEditorEx;
    function IModuleHost.EditorCount = EditorChildCount;
    function EditorAt(Index: Integer): TTHHexEditorEx;
    function EditorName(Index: Integer): string;
    procedure ActivateEditor(Index: Integer);
    function ShowEditor(Editor: TObject): Boolean;
    function NewEditor: TTHHexEditorEx;
    procedure CloseEditor(Editor: TTHHexEditorEx);
    procedure AddPositions(Editor: TTHHexEditorEx;
      const Offsets, Lengths: array of Int64);
    procedure OpenFiles(Files: TStrings);
    procedure RunWithFile(Action: uMacro.TAction; const FileName: string);
    procedure RunFileOpen(const FileName: string);
    procedure SaveCurrentAs(const FileName: string);
    procedure RenameCurrent(const FileName: string);
    procedure IModuleHost.OpenFile = RunFileOpen;
    function SaveCurrent: Boolean;
    procedure ChooseEditors(const Title, Prompt: string; Names: TStrings);
    function AskOpenName(const Title, Filter: string; out Name: string;
      const Start: string = ''): Boolean;
    function AskSaveName(const Title, Filter, Ext: string; out Name: string): Boolean;
    procedure RunScript(const FileName, Params: string);
    procedure SetHighlighter(Owner: TObject; const Proc: THighlightProc);
    procedure IModuleHost.ShowProgress = Ext_Progress;

    function FindCommandItem(Name: string): TMenuItem;
    function PlaceMenuItem(AItem: TMenuItem; const ABeside: string;
      APlace: TMenuPlace): TMenuItem;
    function AddThemedImage(AInst: THandle; const AKey, ARes: string): Integer;
    function AddFileImage(const AKey, AFile: string): Integer;
    procedure DetachToolButton(const AName: string);
    procedure KeepShortcut(Action: TAction);
    function SelectEditorNames(const ATitle, APrompt: string; AFiles: TStrings;
      AMulti: Boolean; ACurrent: Integer): string;

    // to the modules
    procedure Tell(AEvent: TModuleEvent; AEditor: TObject = nil);
    function CreateHotKeyList: TStrings;
    procedure FreeHotKeyList(var sl: TStrings);
    procedure TakeHotKeys(List: TStrings);
    // IModuleHost
    procedure ShowEditorSettings(const Page: string);
    procedure EditGlobalSettings(const Page: string);
    procedure SaveToolbar;
    function ToolBarLines: string;
    procedure TakeToolBar(const Lines: string);
    function CreateToolBarActions: TStrings;
    procedure LoadKeyboardMap;
    procedure SaveKeyboardMap;
    procedure LoadShortCuts;
    procedure SaveShortCuts;
    procedure SuggestShortCuts;
    procedure acFilePrintExecute(Sender: TObject);
    procedure acFilePrintUpdate(Sender: TObject);
    function McpOptions: TMcpOptions;
    procedure TakeMcp(const Value: TMcpOptions);
    procedure LoadToolbar;
    procedure LoadFavourites;
    procedure SaveFavourites;
    procedure HintHandler(Sender: TObject);
    procedure UpdateFavourites;
    procedure FavouriteClick(Sender: TObject);
    procedure WindowListClick(Sender: TObject);
    function _NotifyLink(const Kind: TLinkNotify; const Value): integer;
    // compare with another file
    function DoCompare(Sender: TObject; const AFrom, ACount: Int64;
      const ToEditor: boolean = False; CompareType: TNumberType = nil; CompareBigEndian: Boolean = False;
      CompareBias: Double = 0): TfmChild;

    function NewEditorWindow(const SFile: string; const
      ForceReadOnly: Boolean): TTHHexEditorEx;
    procedure EditorOptionsChanged(sOpts: string = '');
    procedure GlobalOptionsChanged;
    procedure AssignGlobalOptionsTo(E: TTHHexEditorEx);
    function CheckIsFileOpen(const FName: string; out IsOpen: Boolean): Boolean;
    function CheckEditorAction(Sender: TObject): boolean;
    // scripting
    procedure Ext_Progress(Sender: TObject; Progress: Byte; var
      ACancel: Boolean);
    procedure Ext_SectorChanging(Sender: TfmChild; var CanChange: boolean);
    function ExtractScriptArg(var S: string): Boolean;
    function CheckBoolScriptArg(const Default: boolean): boolean;
    function CheckParamBoolScriptArg(Sender: TObject; const Default: boolean): boolean;
    procedure ClearScriptArgs;
    procedure Plugin_Proc(Sender: TCustomPlugin; const Func: string; const Args:
      TPluginVars);
    // Omitted: the place of the argument is empty in the script (,,), s is ''
    procedure AddScriptArg(const s: string; const Omitted: boolean = False);
    // is there a next argument that is not omitted
    function ScriptArgGiven: boolean;
    // on or off, as the argument of the action says
    procedure SetWideCharset(Sender: TObject; ACharset: TTHCharset);
    procedure CheckTextConvScriptArg(var Charset: TTHCharset);
    procedure Plugin_GetFileLineAt(Sender: TCustomPlugin; const Handle: THandle;
      const Offset: Int64; var sOffs, sHex: string; var sChars: widestring);
    procedure Plugin_GetFileColorsAt(Sender: TCustomPlugin;
      const Handle: THandle; const Offset, Start: Int64; const CharPane:
      boolean;
      var Fore, Back: cardinal);
    procedure Plugin_ReadFile(Sender: TCustomPlugin; const Handle: THandle;
      var Buffer; const cSize: Cardinal; var cRead: Cardinal);
    procedure Plugin_WriteFile(Sender: TCustomPlugin; const Handle: THandle;
      const Buffer; const cSize: Cardinal; var cWritten: Cardinal);
    procedure Plugin_OpenFile(Sender: TCustomPlugin; const FName: string; const
      Disp:
      TPluginFileModes; var Handle: THandle);
    procedure Plugin_CloseFile(Sender: TCustomPlugin; const Handle: THandle);
    procedure Plugin_SeekFile(Sender: TCustomPlugin; const Handle: THandle;
      const Offset: Int64; const View: Integer; var Position: Int64);
    procedure Plugin_SetFileSize(Sender: TCustomPlugin; const Handle: THandle;
      const
      NewSize: int64);
    procedure Plugin_SetFileProp(Sender: TCustomPlugin; const Handle: THandle;
      const
      PropName: string; const Prop: TPluginVar);
    procedure Plugin_FilePropEffect(Sender: TCustomPlugin; const Handle: THandle;
      const PropName: string; out Effects: TCmdEffects; out Target: string);
    procedure Plugin_GetFileProp(Sender: TCustomPlugin; const Handle: THandle;
      const
      PropName: string; var Prop: TPluginVar);
    procedure Plugin_GetFileBuffer(Sender: TCustomPlugin; const Handle: THandle;
      var Buffer: Pointer; var Size: Int64);
    procedure PluginFunc_AskSaveFileName(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_AskFindOptions(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_AskOpenFileName(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_InputQuery(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_NumberInputQuery(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_CurrentFile(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Compare_Count(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_File_Count(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Files(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_ToolWindow_Count(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_ToolWindows(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_ToolWindow(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_ToolWindow_Layout(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginSetVar_ToolWindow_Layout(Plugin: TCustomPlugin; const Value: TPluginVar);
    function DesignColors(Dark: Boolean): string;
    procedure SetOwnColors(Dark: Boolean; Plugin: TCustomPlugin; const Value: TPluginVar);
    procedure PluginFunc_Colors_Light(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginSetVar_Colors_Light(Plugin: TCustomPlugin; const Value: TPluginVar);
    procedure PluginFunc_Instance_Find(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Instance_Start(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Instance_Name(Plugin: TCustomPlugin;
      const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginSetVar_Instance_Name(Plugin: TCustomPlugin;
      const Value: TPluginVar);
    procedure PluginFunc_Colors_Dark(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginSetVar_Colors_Dark(Plugin: TCustomPlugin; const Value: TPluginVar);
    procedure SetFileColors(AChild: TfmChild; Dark: Boolean; Plugin: TCustomPlugin;
      const PropName: string; const Value: TPluginVar);
    procedure PluginFunc_Compare_Start(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Compare_End(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Position_Count(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Positions(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Positions_Desc(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Positions_Add(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Positions_Selected(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_SelectEditorFile(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_NoDialogs(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_TextLineCount(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar); // 1
    procedure PluginFunc_TextReplace(Plugin: TCustomPlugin; const Args: TPluginVars;
      var Res: TPluginVar);
    procedure PluginFunc_TextLine(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar); // 2
    function BarChild(AIndex: Integer): TfmChild;
    procedure PluginFunc_CurrentWindow(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginSetVar_CurrentWindow(Plugin: TCustomPlugin; const Value: TPluginVar);
    procedure PluginFunc_Windows(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_WindowTitle(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginSetVar_CurrentFile(Plugin: TCustomPlugin; const Value:
      TPluginVar);
    procedure PluginSetVar_PositionsDesc(Plugin: TCustomPlugin; const Value:
      TPluginVar);

    procedure PluginFunc_NumberText(Plugin: TCustomPlugin;
      const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_EscapeHTML(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar); // 1-3
    procedure PluginFunc_Base64Encode(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_Base64Decode(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_ViewRow(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_AskDirectory(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    procedure PluginFunc_GetTempFileName(Plugin: TCustomPlugin; const Args:
      TPluginVars; var Res: TPluginVar);
    function CommandAction(Sender: TCustomPlugin; const Name: string): TComponent;
    procedure UMKEYUPDATEMACROPOS(var Msg: TMessage); message UM_KEYUPDATEMACROPOS;
    procedure SetPluginEvents(Plugin: TCustomPlugin);
    function L_SelectDirectory(const ATitle, ASelection: string;
      var ADirectory: string): Boolean;
    function L_GetTempDir: string;
    procedure DoFindAllAndStore(dlg: TdlgFindReplace);
    procedure CollectCurrentDiffBlocks;
    procedure StateChanged(Sender: TObject);
    procedure SizeNewChildren(Data: PtrInt);
    procedure AppActivate(Sender: TObject);
    procedure AppDeactivate(Sender: TObject);
    procedure AppModalBegin(Sender: TObject);
    procedure AppModalEnd(Sender: TObject);
    function FindChildEditor(const ACaption: string; UseWildCard: boolean): TCustomTHHexEditor;

    { the bytes to search. Fresh: a newly selected range, the search starts at its edge. else
      it goes on in the one of before while its last hit is selected }
    procedure GetSearchRange(InSelection: Boolean; out First, Last: Int64; out Fresh: Boolean);
    procedure KeepSearchPlace(AHit: Int64; InSelection: Boolean; AFirst, ALast: Int64);
    // where a search backwards goes on
    function SearchBefore: Int64;
    // on a drive the sectors beside; False if they are not shown then
    function MoveSectors(Child: TfmChild; Backwards: Boolean): Boolean;
    procedure ShowWrapped(Wrapped, Backwards: Boolean);
    procedure DoFind;
    procedure DoReplaceOne;
    procedure DoReplaceAll;
    procedure DoCheckReplace;
    procedure UpdateFindReplaceDialog;

    procedure ParseCommandLine(sl: TStrings = nil);
    procedure ReceiveParams(const AData: PCopyDataStruct);
    procedure UMNumberFormatChanged(var Msg: TMessage);
      message UM_NUMBERFORMATCHANGED;
    procedure UMCheckStart(var Msg: TMessage); message UM_CHECKSTART;
    procedure UMFocusMain(var Msg: TMessage); message UM_FOCUSMAIN;
    procedure UMMcpApply(var Msg: TMessage); message UM_MCPAPPLY;
    procedure WMSettingChange(var Msg: TMessage); message WM_SETTINGCHANGE;
    procedure CMShowingChanged(var Msg: TLMessage); message CM_SHOWINGCHANGED;
    procedure LoadHelperWindows(ReadLayout: Boolean = True);
    function SelectEditor(const strPrompt: string; var E: TCustomTHHexEditor;
      const Skip: TCustomTHHexEditor = nil): Boolean;
    procedure SetProgressStatus(const i: integer);
    property ProgressStatus: integer write SetProgressStatus;
    procedure SetHintStatus(const s: string);
    property HintStatus: string write SetHintStatus;
    procedure SetStatusBarPanel(Index: TStatusType; const Value: string);
    property Status[Index: TStatusType]: string write SetStatusBarPanel;
    function _LSaveDialog(const ATitle, AFilter: string;
      out AFileName: string; const ADefFileName: string=''): Boolean;
    { the file name for the save dialog ATitle: a window without a file proposes
      its own name in the folder used last }
    function SaveProposal(AEditor: TTHHexEditorEx; const ATitle: string): string;
    function _LSaveDialogExt(const ATitle, AFilter: string;
      out AFileName: string; const ADefFileName, ADefExt: string): Boolean;
    procedure _LOpenSaveDialogTypeChange(Sender: TObject);
    function _LOpenDialog(const ATitle, AFilter: string; out AFileName: string;
      AAllowMulti: Boolean = False; const ADefFileName: string=''): Boolean;
    procedure _LShowProgress(const Value: integer);
    procedure UpdateActionCategory(const ACategory: string);
    procedure RestoreShortCut(Action: TAction);
    procedure RemoveAndStoreShortcut(Action: TAction);
    procedure StoreShortcut(Action: TAction);
    procedure StartLog;
    // a dialog is open, the calls of ai tools have to wait
    procedure DialogWaits(const Text: string);
    procedure AppExcept(Sender: TObject; E: Exception);
    procedure AppExceptAgain(Sender: TObject; E: Exception);
    procedure ViewSynchronize(F1, F2: TfmChild; const Offset: Int64);
    procedure EditorGetColor(Sender: TCustomTHHexEditor; var Fore, Back:
      TColor; var Bold: boolean);
    function FindChild(const ACaption: string; UseWildCard: boolean): TfmChild;
  public
    function OwnsShortCut(Key: TShortCut): Boolean; override;
    // the editor windows (also for the mcp tools, uMcpTools)
    function EditorChildCount: integer;
    function EditorChildren(const Index: integer): TfmChild;
    // opens a file like DoOpenFile; the editor, nil if not opened
    function OpenEditor(const sFile: string; bReadOnly: boolean): TTHHexEditorEx;
    // runs a script like Tools/Execute script (also for the mcp tools)
    // Actor: who started it, says every caller itself
    procedure ExecuteScript(const ScriptName, ScriptParams: string; Actor: TActorKind);
  protected
    procedure WndProc(var Message: TMessage); override;
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
  end;

var
  fmTinyHexer1Main: TfmTinyHexer1Main;

implementation

uses
  uLog, LCLProc, THCallbacks, THBytes, THStreamIO, fDlgConvert, uStrings, THFieldCalc, uLclMdi, THMdiFrame, uElevation, Themes,
fFmPrinting, masks,
  fFmPosList, fFmStructView, fdlgCalc,
  fFmEditValue,
  fdlgPalette, fDlgSelect, fDlgOpenDisk, fDlgOpenProcess,
  fDlgWriteProcess, uHelpIndices, fdlgChooseWindow, fdlgPasteFormat,
  fraEditorLook, fdlgInsertPartialFile,
  fdlgPasteOverFile, uEditorExport, fdlgOpenDiskImage, uPersistence, uMcpTools, uScriptTools, fpjson, THScriptFiles, uMcpShared, uSettings, uCmdNames, uCmdActions,
  fdlgSimilarityComparison, fdlgNewFileAdvanced, THAnsiText, uPluginEditorFile, fdlgLog,
  THFileGate, uPermit, uHostFuncs, uMcpText;


{$R *.lfm}
{$R ..\res\ths_ico.rc} // built from the icon

const
  // icons of the windows, in ilMain
  IMG_DISK = 54;
  IMG_MEMORY = 55;

procedure TfmTinyHexer1Main.acFileOpenExecute(Sender: TObject);
var
  str, Answer: string;
  s: TStrings;
  b1: boolean;
begin
  if _LOpenDialog(STR_OPEN_ANY_TITLE, STR_OPENSAVE_ANY_FILTER, str, True) then
  begin
    s := TStringList.Create;
    try
      s.Text := str;
      b1 := CheckBoolScriptArg(False);
      FOpenAnswer := ScriptAnswer([ANSWER_COPY, ANSWER_SWITCH]);
      Answer := FOpenAnswer;
      try
        DoOpenFiles(s, b1);
      finally
        FOpenAnswer := '';
      end;
      TAction(Sender).AddParameter(Trim(s.Text));
      if b1 or (Answer <> '') then
        TAction(Sender).AddParameter(b1);
      if Answer <> '' then
        TAction(Sender).AddParameter(Answer);
    finally
      s.Free;
    end;
  end;
end;

procedure TfmTinyHexer1Main.acFileNewExecute(Sender: TObject);
var
  E: TTHHexEditorEx;
begin
  E := NewEditorWindow('', True);
  E.InsertMode := True;
  Tell(meEditorOpened, E)
end;

procedure TfmTinyHexer1Main.acFileNewAdvancedExecute(Sender: TObject);
var
  E: TTHHexEditorEx;
  b, b1: boolean;
  s1: string;
  _trans: integer;
  _datasize: Int64;
  _fillbyte: byte;
  _charset: TTHCharset;
  _insertmode,
  _fixedfilesize: boolean;
  _swapnibbles: boolean;
begin
  _datasize := 0;
  _fillbyte := 0;
  _insertmode := FGlobalOpts.InitialInsertMode;
  _fixedfilesize := False;
  _swapnibbles := False;
  _charset := csAnsi;
  // datasize, [fillbyte [, translation, [insertmode|fixedfilesize, [swapnibbles]]]
  b := ExtractScriptArg(S1);
  if b then
  begin
    try
      _datasize := CheckRadixToInt64(S1);
    except
      _datasize := 0;
      b := False;
    end;
    if b then
    begin
      if ExtractScriptArg(S1) then
      begin
        try
          _fillbyte := CheckRadixToInt(S1);
        except
        end;
        if ExtractScriptArg(S1) then
        begin
          try
            _trans := CheckRadixToInt(S1);
            _charset := CharsetOfScript(_trans);
          except
          end;
          if ExtractScriptArg(S1) then
          begin
            try
              case CheckRadixToInt(S1) of
                1: begin _insertmode := True; _fixedfilesize := False; end;
                2: begin _insertmode := False; _fixedfilesize := True; end;
              else
                _insertmode := False; _fixedfilesize := False;
              end;
            except
              if MyTryStrToBool(S1, b1) then
                case b1 of
                  True:  begin _insertmode := True; _fixedfilesize := False; end;
                  False:  begin _insertmode := False; _fixedfilesize := False; end;
                end;
            end;
            _swapnibbles := CheckBoolScriptArg(False);
          end;
        end;
      end;
    end;
  end;
  if  b or  NewFileAdvanced(_datasize, _fillbyte, _charset, _insertmode,
    _fixedfilesize, _swapnibbles) then
  begin
    CheckDataSize(_datasize);
    E := NewEditorWindow('', True);
    E.SetDataSizeFillByte := _fillbyte;
    E.DataSize  := _datasize;
    E.InsertMode := _insertmode;
    E.NoSizeChange := _fixedfilesize;
    E.SwapNibbles := _swapnibbles;
    E.Modified := False;
    E.ResetUndo;
    E.Charset := _charset;
    TAction(Sender).AddParameter(_datasize);
    TAction(Sender).AddParameter(_fillbyte);
    TAction(Sender).AddParameter(_charset.Id);
    if _fixedfilesize then
      TAction(Sender).AddParameter(2)
    else
      TAction(Sender).AddParameter(_insertmode);
    TAction(Sender).AddParameter(_swapnibbles);
    Tell(meEditorOpened, E);
  end;
end;


function TfmTinyHexer1Main.DoWriteProcessMemory(AChild: TFmChild; AWhole: Boolean): Boolean;
begin
  Result := False;
  with TdlgWriteProcess.Create(Application) do
  try
    BaseAddress := AChild.VMemBaseAddress;
    Process := AChild.VMemProcess;
    AllowSelectedOnly := not AWhole and (AChild.Editor.SelCount > 0);
    if ShowModal = mrOK then
    begin
      AChild.WriteProcessMemory(BaseAddress, SelectedOnly);
      Result := True;
    end;
  finally
    Free;
  end;
end;

function TfmTinyHexer1Main.WarnWriteDiskSector(AChild: TFmChild): Boolean;
begin
  Result := False;
  if AChild.IsDiskImage or
      (MsgDlg(mdWarningOC, Format(STR_WARNDISKWRITE, [AChild.SectorText, AChild.DiskName]), IDH_2008,
      mbCancel) = idOK) then
    begin
      AChild.WriteSector;
      Result := True;
    end;
end;

function TfmTinyHexer1Main.ScriptAnswer(const Words: array of string): string;
begin
  Result := '';
  ExtractScriptArg(Result);
  Result := CheckAnswer(Result, Words);
end;

procedure TfmTinyHexer1Main.CloseAnswerBegin(Sender: TObject);
begin
  FCloseAnswer := ScriptAnswer([ANSWER_DISCARD, ANSWER_SAVE]);
  if FCloseAnswer <> '' then
    TAction(Sender).AddParameter(FCloseAnswer);
end;

procedure TfmTinyHexer1Main.TakeSectorAnswer(Sender: TObject);
begin
  if FSectorKept then
    TAction(Sender).NothingDone := True
  else if (FCloseAnswer = '') and (FSectorAnswer <> '') then
    TAction(Sender).AddParameter(FSectorAnswer);
end;

procedure TfmTinyHexer1Main.CloseAnswerEnd;
begin
  FCloseAnswer := '';
  FSectorAnswer := '';
  FSectorKept := False;
end;

function TfmTinyHexer1Main.CheckCanClose(AEditor: TTHHexEditorEx): Boolean;
var
  W: TfmChild;
  Changed, Named: Boolean;
begin
  W := AEditor.Parent as TfmChild;
  Changed := AEditor.Modified;
  Named := AEditor.HasFile and not AEditor.ReadOnlyFile;
  with AEditor do
  begin
    if Modified and (FCloseAnswer = ANSWER_DISCARD) then
      Result := True
    else if Modified and (FCloseAnswer = ANSWER_SAVE) then
      Result := WriteOrSaveFile(AEditor)
    else if Modified then
      case MsgDlg(mdConfirmYNC, Format(STR_SAVECHANGES, [TfmChild(Parent).Caption]), IDH_2000)
        of
        mrNo: Result := True;
        mrYes: Result := WriteOrSaveFile(AEditor);
      else
        Result := False;
      end
    else
      Result := True;
  end;
  if not (Result and Changed) then
    Exit;
  if AEditor.Modified then
    W.CloseAnswer := ANSWER_DISCARD
  else
  begin
    W.CloseAnswer := ANSWER_SAVE;
    if not (Named or W.IsDisk or W.IsVirtual) then
      W.CloseSavedAs := AEditor.Filename;
  end;
end;

function TfmTinyHexer1Main.WriteOrSaveFile(AEditor: TTHHexEditorEx): Boolean;
begin
  if Assigned(AEditor) and Assigned(AEditor.Parent) and (AEditor.Parent is
    TfmChild) and TfmChild(AEditor.Parent).IsDisk then
    Result := WarnWriteDiskSector(TfmChild(AEditor.Parent))
  else if Assigned(AEditor) and Assigned(AEditor.Parent) and (AEditor.Parent is
    TfmChild) and TfmChild(AEditor.Parent).IsVirtual then
    // the window closes: a part only would lose the other changes
    Result := DoWriteProcessMemory(TfmChild(AEditor.Parent), True)
  else
    Result := SaveFile(AEditor, False);
end;

function TfmTinyHexer1Main.SaveFile(AEditor: TTHHexEditorEx; const ForceNewName:
  Boolean):
  Boolean;
var
  FFileName: string;
begin
  Result := True;
  with AEditor do
  try
    if (not Modified) or (not HasFile) or (ReadOnlyFile) or ForceNewName then
    begin
      if _LSaveDialog(STR_SAVE_ANY_TITLE, STR_OPENSAVE_ANY_FILTER, FFileName,
        SaveProposal(AEditor, STR_SAVE_ANY_TITLE)) then
        TfmChild(Parent).SaveAs(FFileName)
      else
        Result := False;
    end
    else
      TfmChild(Parent).SaveFile;
  except
    // to the script or the ai tool that saves, else shown by AppExcept
    ProgressStatus := -1;
    UpdateStatusBar(True);
    raise;
  end;
end;



{ the values the drop-down of a calculator field offers }
function FieldCalcEditorValues(var APos, ASelStart, ASelEnd, ASize: Int64): Boolean;
var
  E: TTHHexEditorEx;
begin
  E := CurrentHEditor;
  Result := E <> nil;
  if Result then
  begin
    APos := E.GetCursorPos;
    ASelStart := E.SelStart;
    ASelEnd := E.SelEnd;
    ASize := E.DataSize;
  end;
end;

// hides needless separators in the submenus, too
procedure RethinkAllLines(AItem: TMenuItem);
var
  i: Integer;
begin
  for i := 0 to AItem.Count - 1 do
    if AItem[i].Count > 0 then
      RethinkAllLines(AItem[i]);
  AItem.RethinkLines;
end;

procedure TfmTinyHexer1Main.FormCreate(Sender: TObject);



var
  LobjCharset: TTHCharset;
  LIntCharset: Integer;
  LobjMenuItem: TMenuItem;
  c: Char;
  i: integer;
begin
  FieldCalcValues := FieldCalcEditorValues;
  for i := 0 to 9 do
    StatusBar1.Panels.Add.Width := 0;
  StatusBar1.FlattenPanels;
  // more room around the icons of the tool bar
  ToolBar1.ButtonHeight := 30;
  ToolBar1.ButtonWidth := 30;
  DiskReadWriteProgress := Ext_Progress;
  GOnSectorChanging := Ext_SectorChanging;
  FOldAppCount := GetTickCount64;
  Application.OnException := AppExcept;
  Application.OnCircularException := AppExceptAgain;
  StartLog;
  FFindPrgAbs := False;
  FShortcutStorage := TShortcutStorage.Create;
  // update linked methods
  LSave_Dialog := _LSaveDialog;
  LOpen_Dialog := _LOpenDialog;
  LShowProgress := _LShowProgress;
  FillChar(FGlobalOpts, sizeof(FGlobalOpts), 0);
  FGlobalOpts.OLEDragAndDrop := True;
  FGlobalOpts.MaxUndoBuffer := 1024 * 1024;
  FGlobalOpts.InitialInsertMode := True;
  FGlobalOpts.CreateBackups := True;
  FGlobalOpts.BackupFileExt := '.bak';
  FGlobalOpts.ClipboardIsPersistent := True;
  FGlobalOpts.UndoAfterSave := False;
  FGlobalOpts.EscapeChar := '.';
  FGlobalOpts.EscapedChars := [#0..#31];
  FGlobalOpts.ZoomOnWheel := True;
  _MainImageList := ilMain;
  ilDisabled := TImageList.Create(Self);
  _MainDisabledImageList := ilDisabled;
  FGlobalOpts.PosDisplayFromEOF := False;
  LSelectDirectory := L_SelectDirectory;
  LGetTempDir := L_GetTempDir;
  LScriptArg := ExtractScriptArg;
  OnBusyEnded := CatchUpChanges;
  InstallRunLock;
  FRunScripts := not KeyPressed(VK_SHIFT);
  OnWindowStateChange := StateChanged;
  Application.OnActivate := AppActivate;
  Application.OnDeactivate := AppDeactivate;
  Application.OnModalBegin := AppModalBegin;
  Application.OnModalEnd := AppModalEnd;
  OnWaiting := DialogWaits;
  StartDialogNotice;
  FBusyChanged := False;
  FBusySelChanged := False;
  FForceChange := False;
  FGlobalOpts.TileOnSynchronize := True;
  FGlobalOpts.NotifyOfDialogs := True;
  FGlobalOpts.TempPath := '%temp%';
  Application.HelpFile := HelpFolder;
  // only the command chosen there is recorded
  acToolsCommandPalette.NoMacroAction := True;
  acMacroRecordStart.NoMacroAction := True;
  acMacroRecordRelative.NoMacroAction := True;
  acMacroRecordStop.NoMacroAction := True;
  acMacroRecordPause.NoMacroAction := True;
  acEditFindStore.NoMacroAction := True;
  // the windows do it, see MacroWindowCloses
  acFileClose.NoMacroAction := True;
  acFileCloseAll.NoMacroAction := True;
  acFileCloseAllButActive.NoMacroAction := True;
  acFileCloseAllButPinned.NoMacroAction := True;
  acFileCloseAllLeft.NoMacroAction := True;
  acFileCloseAllRight.NoMacroAction := True;
  acFileCloseAllUnchanged.NoMacroAction := True;
{$R ..\res\icons.rc} // the line icons as png, see tools/iconbuild.py

  FFirst := True;
  FSearchAllSectors := False;
  FOpenFiles := nil;
  _SetScriptEvents := self.SetPluginEvents;
  acEditFindStore.OnUpdate := acEditFindStoreUpdate;
  acEditFindStore.OnExecute := acEditFindStoreExecute;
  acToolsCalculator.OnExecute := acToolsCalculatorExecute;
  acViewPositionFromEOF.OnUpdate := acViewPositionFromEOFUpdate;
  acViewPositionFromEOF.OnExecute := acViewPositionFromEOFExecute;
  acMacroRecordPause.OnExecute := acMacroRecordPauseExecute;
  acMacroRecordStop.OnExecute := acMacroRecordStopExecute;
  acMacroRecordStart.OnExecute := acMacroRecordStartExecute;
  acMacroRecordStart.OnUpdate := acMacroRecordStartUpdate;
  acMacroRecordRelative.OnExecute := acMacroRecordStartExecute;
  acMacroRecordRelative.OnUpdate := acMacroRecordStartUpdate;
  acMacroRecordStop.OnUpdate := acMacroRecordStopUpdate;
  acMacroRecordPause.OnUpdate := acMacroRecordPauseUpdate;
  acFilePrint.OnExecute := acFilePrintExecute;
  acFilePrint.OnUpdate := acFilePrintUpdate;
  // flat on the window colour of the design, without 3d edges
  ToolBar1.Color := THTheme.Window;

  tcWindows := TTHTabBar.Create(self);
  // the tab bar lies under the tool bar
  FWindowBar := True;
  FToolBar := True;
  tcWindows.Parent := self;
  tcWindows.Align := alTop;
  tcWindows.Top := ToolBar1.Top + ToolBar1.Height;
  tcWindows.TabHeight := 24;
  tcWindows.Height := tcWindows.TabHeight;
  tcWindows.Visible := False;
  // the tool windows dock at the edges of the workspace (THDocking)
  ToolDock.Install(Self, tcWindows, StatusBar1);
  ToolDock.OnStoredFloat := ToolStoredFloat;
  InitToolWindows;
  tcWindows.OnChange := tcWindowsChange;
  tcWindows.OnGetImageIndex := tcWindowsGetImageIndex;
  tcWindows.OnContextPopup := tcWindowsContextPopup;
  tcWindows.OnCloseTab := tcWindowsCloseTab;
  tcWindows.OnPinTab := tcWindowsPinTab;
  acEditReplaceBytes.NoShortcut := True;
  tcWindows.OnIsPinned := tcWindowsIsPinned;
  tcWindows.MultiLine := False;
  tcWindows.ScrollOpposite := False;
  tcWindows.TabStop := False;
  // the tab bar shows the buttons of a maximized child
  OnMdiStateChanged := tcWindows.MdiStateChanged;

  ilWindows := TImageList.Create(self);
  ilWindows.BkColor := clNone;
  ilWindows.DrawingStyle := dsTransparent;
  ilWindows.Masked := True;
  ilWindows.ImageType := itMask;
  tcWindows.Images := ilWindows;
  tcWindows.Color := THTheme.Window;

  FPinnedFiles := TStringList.Create;
  FPinnedFiles.CaseSensitive := False;
  FPinnedFiles.Text := LoadConfigString(self, 'PinnedTabs', '');
  pmTabs := TPopupMenu.Create(self);
  pmTabs.Images := ilMain;
  with pmTabs do
  begin
    Items.Add(NewItem('', 0, False, True, nil, 0, ''));
    Items[0].Action := acFileClose;
    LobjMenuItem := TMenuItem.Create(pmTabs);
    LobjMenuItem.Caption := STR_TAB_CLOSE_MULTIPLE;
    Items.Add(LobjMenuItem);
    for i := 0 to 4 do
    begin
      LobjMenuItem := TMenuItem.Create(pmTabs);
      LobjMenuItem.Action := CloseMultipleAction(i);
      Items[1].Add(LobjMenuItem);
    end;
    Items.Add(NewLine);
    Items.Add(TMenuItem.Create(pmTabs));
    Items[3].Action := acWindowPinTab;
    Items.Add(NewLine);
    Items.Add(TMenuItem.Create(pmTabs));
    Items[5].Action := acFileSave;
    Items.Add(TMenuItem.Create(pmTabs));
    Items[6].Action := acFileSaveAs;
    Items.Add(NewLine);
    Items.Add(TMenuItem.Create(pmTabs));
    Items[8].Action := acFileOpenFolder;
    Items.Add(TMenuItem.Create(pmTabs));
    Items[9].Action := acFileCopyPath;
    Items.Add(TMenuItem.Create(pmTabs));
    Items[10].Action := acFileCopyName;
    Items.Add(NewLine);
    Items.Add(TMenuItem.Create(pmTabs));
    Items[12].Action := acViewReadOnlyView;
  end;

  GetVirtualIcon := L_GetVirtualIcon;
  GetDiskIcon := L_GetDiskIcon;

  FScriptArgs := TStringList.Create;
  FPaletteRecent := TStringList.Create;
  FCurrentDiffBlocks := TStringList.Create;
  // the title of the program; with administrator rights it says so, as
  // everything is allowed then (drives, other processes)
  SetInstanceName('');
  if IsElevated then
    Application.Title := Application.Title + STR_TITLE_ADMIN;
  LoadImages(STR_IMGLISTRES);

  NotifyLink := _NotifyLink;

  FGlobalOpts.NewWindowAtStartup := True;

  FBookmarkList := TBookmarkList.Create;

  Initialize(FFindReplaceRec);
  FGlobalOpts.ExplorerIntegration := False;
  Initialize(FFindStoreRec);
  FGoto := '+0x100';
  FDiskGoto := '+0x100';

  // create translation actions
  SetLength(FTranslationActions, CharsetCount);
  for LIntCharset := CharsetCount - 1 downto 0 do
  begin
    LobjCharset := CharsetAt(LIntCharset);
    // those have their own actions
    if LobjCharset.Wide then
      Continue;
    FTranslationActions[LIntCharset] := TAction.Create(self);
    with FTranslationActions[LIntCharset] do
    begin
      Name := 'acViewTranslation' + MakeValidIdent(LobjCharset.Name);
      ShortCut := 0;
      ActionList := alMain;
      Tag := LobjCharset.Id;
      Caption := LobjCharset.Name;
      GroupIndex := 1;
      OnExecute := TranslationExecute;
      OnUpdate := TranslationUpdate;

      // add menuitem
      LobjMenuItem := TMenuItem.Create(self);
      with LobjMenuItem do
      begin
        Name := 'mnViewTranslation' + IntToStr(LIntCharset);
        RadioItem := True;
        Action := FTranslationActions[LIntCharset];
        mnTranslation.Insert(0, LobjMenuItem);
      end;
      LobjMenuItem := TMenuItem.Create(self);
      with LobjMenuItem do
      begin
        Name := 'mnStatus_Translation' + IntToStr(LIntCharset);
        RadioItem := True;
        Action := FTranslationActions[LIntCharset];
        pmStatusTranslation.Items.Insert(2, LobjMenuItem);
      end;
    end;
  end;

  Modules.Start;
  Modules.AddMenus(Self);
  CmdMissingActions(alMain, '');
  // the modules insert menu items with their own separators
  for i := 0 to ComponentCount - 1 do
    if Components[i] is TMenu then
      RethinkAllLines(TMenu(Components[i]).Items);
  // load state
  LoadSettings;
  ThemeMainParts;
  // the colours before the window is first drawn: else tool bar and status
  // bar flash light at the start (DoShow themes the form only when shown)
  ApplyTheme(Self);
  if HandleAllocated then
    ApplyWindowTheme(Self);


  Application.OnHint := HintHandler;
  for i := 0 to Pred(ComponentCount) do
    if Components[i] is TAction then
      with TAction(Components[i]) do
        if Assigned(OnUpdate) and (Tag <> 4711) then
          Enabled := False;
  Application.OnIdle := AppIdle;
  // batch mode: the main window stays hidden, so FormShow never starts the
  // command line
  if DEF_BATCHLOG <> '' then
  begin
    ClipFormatNoDialog := True;
    PostMessage(Handle, UM_CHECKSTART, 0, 0);
  end;
end;

procedure TfmTinyHexer1Main.UpdateStatusBar(const FForce: Boolean = False);
var
  i1, i2, i3, i4, i5, abp, abs, gcp, dsz, sls, sle
, vof
: Int64;

begin

  if not HasCurrentHChild then
  begin
    // Position
    Status[stPosition] := '';
    // size
    Status[stSize] := '';
    // selection
    Status[stSelection] := '';
    // changed
    Status[stModified] := '';
    // readonly
    Status[stReadOnly] := '';
    // fixed
    Status[stFixed] := '';
    // ovw/ins
    Status[stInsOvw] := '';
    // character translation
    Status[stTranslation] := '';
  end
  else
    with CurrentHEditor do
    begin
      abp := CurrentHChild.AbsolutePosition;
      abs := CurrentHChild.AbsoluteSize;
      vof := VarOffset;
      gcp := GetCursorPos;
      dsz := DataSize;
      // set statusbar
      begin
        // Position
        if FGlobalOpts.PosDisplayFromEOF then
        begin
          // 0 without data, too
          i1 := Max(0, (dsz-1)-gcp);
          i2 := Max(0, (abs-1)-abp);
          if i1 = i2 then
            Status[stPosition] := Format(STR_SB_POS_EOF,
              [PositionText(i1)])
          else
            Status[stPosition] := Format(STR_SB_POS_ABS_EOF,
              [PositionText(i1), PositionText(i2)]);
        end
        else
        begin
          if vof = 0 then
          begin
            if gcp = abp then
              Status[stPosition] := Format(STR_SB_POS,
                [PositionText(gcp)])
            else
              Status[stPosition] := Format(STR_SB_POS_ABS,
                [PositionText(gcp), PositionText(abp)]);
          end
          else
          begin
            Status[stPosition] := Format(STR_SB_POS_VIR,
              [PositionText(gcp), PositionText(gcp+vof)]);
          end;
        end;
        // size
        i1 := dsz;
        i2 := abs;
        if i1 = i2 then
          Status[stSize] := Format(STR_SB_SIZE,
            [PositionText(i1)])
        else
          Status[stSize] := Format(STR_SB_SIZE_ABS,
            [PositionText(i1), PositionText(i2)]);
        // selection
        if SelCount > 0 then
        begin
          sls := SelStart;
          sle := SelEnd;
          i1 := Min(sls, sle);
          i2 := Max(sls, sle);
          i3 := i2-i1 + 1;
          if FGlobalOpts.PosDisplayFromEOF then
          begin
            i4 := (abs-1)-(i1+(abp-gcp));
            i5 := (abs-1)-(i2+(abp-gcp));
            i1 := (dsz-1)-i1;
            i2 := (dsz-1)-i2;
            if (i4 = i1) and (i2 = i5) then
              Status[stSelection] := Format(STR_SB_SEL_EOF,
                [PositionText(i1),
                PositionText(i2), PositionText(i3)])
            else
              Status[stSelection] := Format(STR_SB_SEL_ABS_EOF,
                [PositionText(i1),
                PositionText(i2), PositionText(i4),
                PositionText(i5),PositionText(i3)])
          end
          else
          begin
            if vof = 0 then
            begin
              i4 := i1+(abp-gcp);
              i5 := i2+(abp-gcp);
              if (i4 = i1) and (i2 = i5) then
                Status[stSelection] := Format(STR_SB_SEL,
                  [PositionText(i1),
                  PositionText(i2), PositionText(i3)])
              else
                Status[stSelection] := Format(STR_SB_SEL_ABS,
                  [PositionText(i1),
                  PositionText(i2), PositionText(i4),
                  PositionText(i5),PositionText(i3)])
            end
            else
            begin
              Status[stSelection] := Format(STR_SB_SEL_VIR,
                [PositionText(i1),
                PositionText(i2), PositionText(i1+vof),
                PositionText(i2+vof),PositionText(i3)])
            end;
          end;
        end
        else
          Status[stSelection] := '';
        // changed
        Status[stModified] := STR_SB_MOD[Modified];
        // readonly
        Status[stReadOnly] := STR_SB_RO[CurrentHChild.IsReadOnly];
        // fixed
        Status[stFixed] := STR_SB_FI[NoSizeChange];
        // ovw/ins
        if ReadOnlyView then
          Status[stInsOvw] := _STR_NOED
        else
        begin
          if InsertMode then
            Status[stInsOvw] := _STR_INS
          else
            Status[stInsOvw] := _STR_OVW;
        end;
        // character translation
        Status[stTranslation] := Charset.ShortName;
      end;
    end;
  try
    if fmEditValueVisible then
      fmEditValue.UpdateData(FForce);
  except
  end;
  Status[stRecording] := RECORDSTR(IsMacroRecording, IsMacroPaused);
end;

procedure TfmTinyHexer1Main.AppIdle(Sender: TObject; var Done: boolean);
begin
  Done := True;
  if (FWaitingParams <> nil) and not ProgramBusy then
    Application.QueueAsyncCall(RunWaitingParams, 0);
  // what no event reports (e.g. the insert mode, the macro recording)
  UpdateStatusBar;
  CheckSyncView(100);
end;


procedure TfmTinyHexer1Main.CheckSyncView;
var
  c: QWord;
begin
  c := GetTickCount64;
  if (c - FOldAppCount > QWord(diff)) or (c < FOldAppCount) then
  begin
    FOldAppCount := c;
    if HasCurrentHChild then
      CurrentHChild.CheckSync(True);
  end
end;

procedure TfmTinyHexer1Main.EditorProgress(Sender: TObject;
  const ProgressType: TTHProgressKind; const aName: TFileName;
  const Percent: Byte; var Cancel: Boolean);
var
  p: Byte;
begin
  p := Percent;
  if FFindPrgAbs and (ProgressType = pkFind) then
  begin
    with TfmChild(TCustomTHHexEditor(Sender).Parent) do
      p := Max(1, Get_Percent(AbsolutePosition, AbsoluteSize));

  end;
  if FPercent <> p then
  begin
    FPercent := p;
    // show progress indicator in statusbar
    ProgressStatus := p;
    // check esc key
    Cancel := IsEscOrMenuPressed;
    if ProgressType = pkFind then
      if Cancel then
        Abort;
  end;
end;

procedure TfmTinyHexer1Main.acFileSaveExecute(Sender: TObject);
begin
  if HasCurrentHChild then
  begin
    if CurrentHChild.IsDisk then
    begin
      acDiskWriteSector.Update;
      if acDiskWriteSector.Enabled then
        acDiskWriteSector.Execute;
    end
    else
      if CurrentHChild.IsVirtual then
      begin
        acProcessWriteMemory.Update;
        if acProcessWriteMemory.Enabled then
          acProcessWriteMemory.Execute;
      end
      else
        SaveFile(CurrentHEditor, False);
  end;
end;

procedure TfmTinyHexer1Main.acFileSaveAsExecute(Sender: TObject);
begin
  if SaveFile(CurrentHEditor, True) then
    TAction(Sender).AddParameter(CurrentHEditor.Filename);
end;

// the window keeps its name, target and changes
procedure TfmTinyHexer1Main.acFileSaveCopyAsExecute(Sender: TObject);
var
  FName, Proposed: string;
begin
  Proposed := SaveProposal(CurrentHEditor, STR_SAVE_COPY_TITLE);
  if CurrentHEditor.HasFile then
    Proposed := ExtractFilePath(Proposed) + Format(STR_COPY_NAME,
      [ChangeFileExt(ExtractFileName(Proposed), ''), ExtractFileExt(Proposed)]);
  if not _LSaveDialog(STR_SAVE_COPY_TITLE, STR_OPENSAVE_ANY_FILTER, FName, Proposed) then
    Exit;
  try
    CurrentHEditor.SaveCopy(FName);
  except
    ProgressStatus := -1;
    UpdateStatusBar(True);
    raise;
  end;
  TAction(Sender).AddParameter(FName);
end;

procedure TfmTinyHexer1Main.acFileSaveCopyAsUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHEditor.DataSize > 0;
end;

procedure TfmTinyHexer1Main.acFileExitExecute(Sender: TObject);
begin
  CloseAnswerBegin(Sender);
  try
    Close;
    TAction(Sender).NothingDone := not GlobalAppClosing;
  finally
    CloseAnswerEnd;
  end;
end;

procedure TfmTinyHexer1Main.acEditUndoExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHEditor.Undo;
end;

procedure TfmTinyHexer1Main.acEditRedoExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHEditor.Redo;
end;

procedure TfmTinyHexer1Main.acEditCopyExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHEditor.CBCopy;
end;

procedure TfmTinyHexer1Main.acEditCutExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHEditor.CBCut;
end;

procedure TfmTinyHexer1Main.acEditDeleteExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHEditor.DeleteSelection;
end;


procedure TfmTinyHexer1Main.acEditPasteExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHEditor.CBPaste;
end;

procedure TfmTinyHexer1Main.acEditSelectAllExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHEditor.SelectAll;
end;

procedure TfmTinyHexer1Main.acEditInsertNibbleExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      InsertNibble(GetCursorPos, InCharField or ((Col mod 2) = 0));
end;

procedure TfmTinyHexer1Main.acEditDeleteNibbleExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      DeleteNibble(GetCursorPos, InCharField or ((Col mod 2) = 0));
end;

// only for scripts and macros
procedure TfmTinyHexer1Main.acEditReplaceBytesExecute(Sender: TObject);
var
  Position, Bytes: string;
begin
  if not (ExtractScriptArg(Position) and ExtractScriptArg(Bytes)) then
    raise Exception.Create(STR_ERR_REPLACE_PARAMS);
  CurrentHChild.ReplaceBytes(CheckRadixToInt64(Position), McpHexToBytes(Bytes));
end;

procedure TfmTinyHexer1Main.acEditFindReplaceExecute(Sender: TObject);
var
  b: boolean;
  i: integer;
  s1: string;
  bReplace: Boolean;
begin
  if Assigned(Sender) then
    TAction(Sender).NoMacroAction := True;
  if not HasCurrentHChild then
    Exit;
  FSearchAllSectors := False;
  if ExtractScriptArg(S1) then
  begin
    Finalize(FFindReplaceRec);
    FillChar(FFindReplaceRec, sizeof(FFindReplaceRec), 0);
    with FFindReplaceRec do
    begin
      StrTextToFind := S1;
      StrDataToFind := S1;
      FindCharset := csAnsi;
      ReplaceCharset := csAnsi;
      BoolIgnoreCase := CheckBoolScriptArg(BoolIgnoreCase);
      if ExtractScriptArg(S1) then
      begin
        try
          i := CheckRadixToInt(S1);
          case i of
            0:
              begin
                BoolFindText := False;
                BoolRegExp := False;
              end;
            2:
              begin
                BoolFindText := False;
                BoolRegExp := True;
              end;
          else
            BoolFindText := True;
            BoolRegExp := False;
          end;
        except
          if MyTryStrToBool(S1, b) then
          begin
            BoolFindText := b;
            BoolRegExp := False;
          end;
        end;
      end;
      if ExtractScriptArg(S1) and (S1 <> '') then
      begin
        StrWildcard := s1;
        BoolUseWildcard := True;
      end;
      // an omitted replacement only searches, an empty text ("") replaces
      bReplace := ScriptArgGiven;
      if ExtractScriptArg(S1) then
      begin
        StrTextToReplace := S1;
        StrDataToReplace := S1;
        BoolReplaceText := CheckBoolScriptArg(BoolReplaceText);
        BoolReplaceAll := CheckBoolScriptArg(BoolReplaceAll);
        CheckTextConvScriptArg(FindCharset);
        CheckTextConvScriptArg(ReplaceCharset);
      end;
    end;
    FSearchAllSectors := CheckBoolScriptArg(False);
    FFindReplaceRec.BoolWildcardIsChar := CheckBoolScriptArg(False);
    FFindReplaceRec.BoolBackwards := CheckBoolScriptArg(False);
    FFindReplaceRec.BoolInSelection := CheckBoolScriptArg(False);
    FFindReplaceRec.BoolWrap := CheckBoolScriptArg(False);
    // now check find/replace depending on the options from script
    if bReplace then
      DoCheckReplace
    else
      DoFind;
  end
  else
  begin
    dlgFindReplace.Show;
    dlgFindReplace.BringToFront;
    // find the current selection, or something in it
    with CurrentHEditor do
      if (SelCount <> 0) and not dlgFindReplace.cbInSelection.Checked then
      begin
        dlgFindReplace.DataToFind := SelectionAsText; 
      end;
  end;
end;


procedure TfmTinyHexer1Main.acEditConvertExecute(Sender: TObject);
var
  LFrom, LTo: TTHCharset;
  LIntStart,
    LIntEnd: Int64;
  s1,
    s2: string;
  b: boolean;
  i, j: integer;
  bSelOnly: boolean;
  bPadded: Boolean;
  sConvert: string;
  sKinds: TStrings;
  DoSwap: boolean;
  bNoSizeChange: boolean;
  SwapIndex: integer;
  // the script knows that bytes are left over
  OddAllowed: boolean;
  cr: TCursor;


  // turns the byte order of each Size byte unit of the range around (2, 4 or 8)
  procedure SwapUnits(Size: Integer);
  var
    i, j: Int64;
  begin
    if (not OddAllowed) and ((((LIntEnd - LIntStart)+1) mod Size) <> 0) then
      if MsgDlg(mdWarningYN, STR_WARNSWAPODD, IDH_2017, mbYes) = mrNo then
        Abort;
    with CurrentHEditor do
    begin
      CurrentHEditor.CreateUndo(ufKindConvert,
        LIntStart, (LIntEnd - LIntStart) + 1, 0, '');
      i := LIntStart;
      j := 0;
      try
        while (i + Size - 1) <= LIntEnd do
        begin
          ReverseBytes(GetFastPointer(i, Size)^, GetFastPointer(i, Size)^, Size);
          Inc(i, Size);
          if (j mod 100) = 0 then
            ProgressStatus := Get_Percent(i-LIntStart, LIntEnd - LIntStart);
          Inc(j);
        end;
      finally
        ProgressStatus := 100;
      end;
    end;
  end;

begin
  if not HasCurrentHChild then
    Exit;
  OddAllowed := False;
  // until it is known what to convert
  TAction(Sender).NothingDone := True;
  cr := Screen_WaitCursor;
  sKinds := TStringList.Create;
  try
    FillCharsets(sKinds, False);
    with CurrentHEditor do
    begin
      DoSwap := False;
      bSelOnly := SelCount > 0;
      bNoSizeChange := NoSizeChange;
      b := False;
      SwapIndex := -1;
      LFrom := Charset;
      LTo := Charset;
      if ExtractScriptArg(S1) then
      begin
        b := True;
        if (UpperCase(s1) = 'SWAP') then
        begin
          if not ExtractScriptArg(S2) then
            b := False
          else
          begin
            SwapIndex := AnsiIndexText(s2, ['WORD', 'DWORD', 'QWORD']);
            if SwapIndex = -1 then
              SwapIndex := AnsiIndexText(s2, ['WORD', 'LONGWORD', 'SIGQWORD']);
            if SwapIndex = -1 then
              SwapIndex := AnsiIndexText(s2, ['SIGWORD', 'SIGLONGWORD', 'QUADWORD']);
            DoSwap := True;
            bSelOnly := CheckBoolScriptArg(bSelOnly);
            OddAllowed := CheckBoolScriptArg(False);
            if SwapIndex = -1 then
            begin
              b := False;
              SwapIndex := 0;
            end;
          end
        end
        else
        begin
          if ExtractScriptArg(S2) then
          begin
            i := sKinds.IndexOf(s1);
            if i = -1 then
              b := False
            else
            begin
              j := sKinds.IndexOf(s2);
              if j = -1 then
                b := False
              else
              begin
                LFrom := IndexToCharset(i, False);
                LTo := IndexToCharset(j, False);
                bSelOnly := CheckBoolScriptArg(bSelOnly);
                OddAllowed := CheckBoolScriptArg(False);
              end;
            end;
          end
          else
          begin
            i := sKinds.IndexOf(s1);
            if i = -1 then
              b := False
            else
            begin
              LTo := IndexToCharset(i, False);
            end;
          end;
        end;
      end;
      if b and bNoSizeChange and (not DoSwap) then
        b := SameSize(LFrom, LTo);
      if (b or ChooseConvertTranslation(LFrom, LTo,
        DoSwap, SwapIndex, bSelOnly, bNoSizeChange)) and
        (DoSwap or (LFrom <> LTo)) then
      begin
        TAction(Sender).NothingDone := False;
        if bSelOnly and (SelCount > 0) then
        begin
          // just selection
          LIntStart := Min(SelStart, SelEnd);
          LIntEnd := Max(SelStart, SelEnd);
        end
        else
        begin
          // whole file
          LIntStart := 0;
          LIntEnd := Pred(DataSize);
          bSelOnly := False;
        end;
        if not DoSwap then
        begin
          if not SameSize(LFrom, LTo) then
          begin
            if LFrom.Wide then
              if (not OddAllowed) and ((((LIntEnd - LIntStart)+1) mod 2) <> 0) then
                if MsgDlg(mdWarningYN, STR_WARNSWAPODD, IDH_2017, mbYes) = mrNo
                  then
                  Abort;
            sConvert := TextConvert(PChar(GetFastPointer(LIntStart,LIntEnd - LIntStart + 1)),
              LIntEnd - LIntStart + 1, LFrom, LTo);
            // the view of now needs an even size, the new one does not
            bPadded := Charset.Wide and Odd(Length(sConvert));
            if bPadded then
              sConvert := sConvert + #0;
            UndoBeginUpdate(STR_UNDO_CONVERT);
            try
              Replace(@sConvert[1], LIntStart, LIntEnd - LIntStart + 1,
                Length(sConvert), STR_UNDO_CONVERT);
              if bPadded and not bSelOnly then
              begin
                Charset := LTo;
                Replace(nil, DataSize - 1, 1, 0, STR_UNDO_CONVERT);
              end;
            finally
              UndoEndUpdate;
            end;
          end
          else if LFrom.Wide then
            // the other byte order
            SwapUnits(2)
          else
            ConvertRange(LIntStart, LIntEnd, LFrom, LTo);
          if (not bSelOnly) and ((not LTo.Wide) or ((DataSize mod 2) = 0)) then
            Charset := LTo;
        end
        else
        begin
          case SwapIndex of
            0: SwapUnits(2);
            1: SwapUnits(4);
            2: SwapUnits(8);
          end;
        end;
      end;
    end;
    if DoSwap then
    begin
      TAction(Sender).AddParameter('SWAP');
      case SwapIndex of
        0: TAction(Sender).AddParameter('WORD');
        1: TAction(Sender).AddParameter('LONGWORD');
        2: TAction(Sender).AddParameter('SIGQWORD');
      end;
    end
    else
    begin
      TAction(Sender).AddParameter(sKinds[CharsetToIndex(CurrentHEditor, LFrom, False)]);
      TAction(Sender).AddParameter(sKinds[CharsetToIndex(CurrentHEditor, LTo, False)]);
    end;
    TAction(Sender).AddParameter(bSelOnly);
  finally
    sKinds.Free;
    Screen.Cursor := cr;
  end;
end;

procedure TfmTinyHexer1Main.TranslationExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    with TAction(Sender) do
    begin
      CurrentHEditor.CharsetId := Tag;
      CurrentHEditor.BytesPerUnit := 1;
    end;
end;

procedure TfmTinyHexer1Main.TranslationUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with TAction(Sender) do
    begin
      Enabled := True;
      Checked := CurrentHEditor.CharsetId = Tag;
    end;
end;


procedure TfmTinyHexer1Main.acFilePrintExecute(Sender: TObject);
begin
  if not HasCurrentHChild then
    Exit;
  PrintPreview(CurrentHEditor, CheckBoolScriptArg(False), LightColorsOf(CurrentHEditor));
end;

procedure TfmTinyHexer1Main.LoadEditorSettings(AChild: TfmChild);
var
  sf, s: string;
begin
  with AChild, AChild.Editor do
  begin
    sf := RegFileName;
    if sf <> '' then
    begin
      BookMarksAsString := LoadConfigString(self, sf + '|bm', '', STR_INI_EDITOR);
      ColorsLight := LoadConfigString(self, sf + '|light', '', STR_INI_EDITOR);
      ColorsDark := LoadConfigString(self, sf + '|dark', '', STR_INI_EDITOR);
      s := LoadConfigString(self, sf, '', STR_INI_EDITOR);
      if s <> '' then
        Properties := EditorReplaceColors(s, ChildColors(AChild))
      else
        Editor.PropertiesAsString := ChildColors(AChild);
      Invalidate;
      if DEF_STORECUSTOMPROPS then
        VarsAsString := LoadConfigString(self, sf+'|cv', '', STR_INI_EDITOR)
      else
        VarsAsString := '';
      if HasFile then
        Tell(meLoadSave, AChild.Editor);
    end;
  end;
end;

procedure TfmTinyHexer1Main.SaveEditorSettings(AChild: TfmChild);
var
  sf: string;
  s: string;
begin
  with AChild, AChild.Editor do
  begin
    sf := RegFileName;
    if sf <> '' then
    begin
      s := BookmarksAsString;
      if s = '' then
        DeleteConfig(self, STR_INI_EDITOR, sf + '|bm')
      else
        SaveConfigString(self, sf + '|bm', s, STR_INI_EDITOR);
      // the own colours of the file apart, for each design
      SaveConfigString(self, sf, EditorReplaceColors(Properties, ''), STR_INI_EDITOR, True);
      if ColorsLight <> '' then
        SaveConfigString(self, sf + '|light', ColorsLight, STR_INI_EDITOR)
      else
        DeleteConfig(self, STR_INI_EDITOR, sf + '|light');
      if ColorsDark <> '' then
        SaveConfigString(self, sf + '|dark', ColorsDark, STR_INI_EDITOR)
      else
        DeleteConfig(self, STR_INI_EDITOR, sf + '|dark');
      if DEF_STORECUSTOMPROPS then
        s := VarsAsString
      else
        s := '';
      if s <> '' then
        SaveConfigString(self, sf + '|cv', s , STR_INI_EDITOR)
      else
        DeleteConfig(self, STR_INI_EDITOR, sf+'|cv');
      if HasFile then
        Tell(meLoadSave, AChild.Editor);
    end;
  end;
end;


procedure TfmTinyHexer1Main.acEditGotoExecute(Sender: TObject);
var
  LIntPos: Int64;
  LTPosition: TPositionType;
  s: string;
begin
  if not HasCurrentHChild then
    Exit;
  with CurrentHEditor do
    if (ExtractScriptArg(FGoto) or CalcInputQuery(STR_QT_GOTO, STR_Q_GOTO,
      '!-+>', FGoto))
      and (FGoto <> '') then
    begin
      if Copy(FGoto, 1, 1) = '!' then
      begin
        s := TrimLeft(Copy(FGoto, 2, MaxInt));
        CurrentHChild.VirtualPosition := CheckRadixToInt64(s);
        TAction(Sender).AddParameter(FGoto);
      end
      else
      begin
        GetPositionAndType64(FGoto, LIntPos, LTPosition);
        case LTPosition of
          ptMinus: CurrentHChild.GotoPosition(-LIntPos, soFromCurrent);
          ptPlus: CurrentHChild.GotoPosition(LIntPos, soFromCurrent);
          ptFromEnd:
            begin
              if (LIntPos = 0) and InsertMode then
                SeekToEOF
              else
                CurrentHChild.GotoPosition(-LIntPos, soFromEnd);
            end;
        else
          CurrentHChild.GotoPosition(LIntPos, soFromBeginning);
        end;
        if LTPosition = ptAbsolute then
          TAction(Sender).AddParameter(LIntPos)
        else
          TAction(Sender).AddParameter(FGoto);
      end;
    end;
end;

procedure TfmTinyHexer1Main.FormDestroy(Sender: TObject);
begin
  // ended by a tool call itself (CMD.FileExit in run_script): its thread waits for this one,
  // the server goes with the process
  if Assigned(FMcp) and not FMcp.InRequest then
  begin
    FreeAndNil(FMcp);
    McpWriteStatus;
  end;
  OnWaiting := nil;
  StopDialogNotice;
  ToolDock.ReleaseAll;
  FreeAndNil(FPinnedFiles);
  OnMdiStateChanged := nil;
  tcWindows.Free;
  ilWindows.Free;
  FBookmarkList.Free;
  FScriptArgs.Free;
  FPaletteRecent.Free;
  FCurrentDiffBlocks.Free;
  FShortcutStorage.Free;
  StopModules;
end;

const
  // see uPermitRules; lists have one per line
  PERMIT_KEY_OWN = 'PermitOwnScripts';
  PERMIT_KEY_AI = 'PermitAiTools';
  PERMIT_KEY_FOLDERS = 'McpSafeFolders';
  PERMIT_KEY_SERVERS = 'PermitServers';
  PERMIT_KEY_SCRIPTS = 'PermitScripts';

  MCP_KEY_ENABLED = 'McpEnabled';
  MCP_KEY_PORT = 'McpPort';
  MCP_KEY_TOKEN = 'McpToken';
  MCP_KEY_SCRIPTS = 'McpScripts';

procedure TfmTinyHexer1Main.LoadSettings;
var
  i: Integer;
begin
  // the design first: the modules show their windows as they load their state
  i := LoadConfigInt(self, 'Theme', Ord(tmSystem));
  if (i < Ord(Low(TTHThemeMode))) or (i > Ord(High(TTHThemeMode))) then
    i := Ord(tmSystem);
  // the tests run in a given design, whatever windows is set to
  if SameText(GetEnvironmentVariable('TH_THEME'), 'light') then
    i := Ord(tmLight)
  else if SameText(GetEnvironmentVariable('TH_THEME'), 'dark') then
    i := Ord(tmDark);
  SetThemeMode(TTHThemeMode(i));
  BroadCastLoadState;
  FEditor_PropertiesAsString := LoadConfigString(self, STR_INI_EDITOR, '');
  // a colour set for each design, complete and in fixed values
  FLightColors := EditorMergeColors(LightEditorColors,
    LoadConfigString(self, 'EditorColorsLight', ''));
  FDarkColors := EditorMergeColors(DarkEditorColors,
    LoadConfigString(self, 'EditorColorsDark', ''));
  FEditor_PropertiesAsString := EditorReplaceColors(FEditor_PropertiesAsString, '');
  FGlobalOpts.InitialInsertMode := LoadConfigBool(self, 'InitialInsMode', FGlobalOpts.InitialInsertMode);
  FGlobalOpts.MaximizeNewChildren := LoadConfigBool(self, 'MaximizeChildren', FGlobalOpts.MaximizeNewChildren);

  SetNumber_Format(TNumberFormat(LoadConfigRange(self,
    'NumberFormat', Integer(Number_Format), Ord(Low(TNumberFormat)), Ord(High(TNumberFormat)))));
  LoadWindowState(self);
  LoadFavourites;
  LoadGlobal;
  FWindowBar := LoadConfigBool(self, 'WindowBar', FWindowBar);
  FToolBar := LoadConfigBool(self, 'ToolBar', FToolBar);
  UpdateToolBarVisible;
end;

procedure TfmTinyHexer1Main.SaveSettings;
var
  i: integer;
  cr: TCursor;
  tw: Integer;
begin
  cr := Screen_WaitCursor;
  try
    BroadcastSaveState;
    SaveConfigInt(self, 'WindowBar', Integer(FWindowBar));
    SaveConfigInt(self, 'ToolBar', Integer(FToolBar));
    SaveConfigInt(self, 'Theme', Ord(THThemeMode));
    // save all editors
    if Bool(EditorChildCount) then
      for i := 0 to Pred(EditorChildCount) do
        SaveEditorSettings(EditorChildren(i));
    SaveConfigString(self, STR_INI_EDITOR, FEditor_PropertiesAsString);
    SaveConfigString(self, 'EditorColorsLight', FLightColors);
    SaveConfigString(self, 'EditorColorsDark', FDarkColors);
    SaveConfigInt(self, 'NumberFormat', Integer(Number_Format));
    SaveWindowState(self);
    SaveFavourites;
    SaveGlobal;
    for tw := 0 to High(FTools) do
      with FTools[tw] do
        if Window.Section = Name then
          SaveConfigInt(self, Window.Shown, Ord(Action.Checked))
        else
          SaveOptionInt(Window.Section, Window.Shown, Ord(Action.Checked));
    SaveConfigString(self, 'DockLayout', ToolDock.SaveLayout);
    FlushSettings;
  finally
    Screen.Cursor := cr;
  end;
end;

procedure TfmTinyHexer1Main.LoadGlobal;
var
  s: string;
  i: Integer;
  c: Char;
begin
  FGlobalOpts.InitialInsertMode := LoadConfigBool(self, 'InitialInsMode', FGlobalOpts.InitialInsertMode);
  FGlobalOpts.MaximizeNewChildren := LoadConfigBool(self, 'MaximizeChildren', FGlobalOpts.MaximizeNewChildren);
  FGlobalOpts.OLEDragAndDrop := LoadConfigBool(self, 'OLEDND', FGlobalOpts.OLEDragAndDrop);
  FGlobalOpts.UndoAfterSave := LoadConfigBool(self, 'UndoAfterSave', FGlobalOpts.UndoAfterSave);
  TH_UNDOAFTERSAVE := FGlobalOpts.UndoAfterSave;
  FGlobalOpts.PosDisplayFromEOF := LoadConfigBool(self, 'POSEOF', FGlobalOpts.PosDisplayFromEOF);

  FGlobalOpts.MaxUndoBuffer := LoadConfigInt(self, 'MaxUndoBuffer',
    FGlobalOpts.MaxUndoBuffer);
  FGlobalOpts.HexLowerChars := LoadConfigBool(self, 'HexLower', FGlobalOpts.HexLowerChars);
  FGlobalOpts.CreateBackups := LoadConfigBool(self, 'CreateBackups', FGlobalOpts.CreateBackups);
  FGlobalOpts.BackupFileExt := LoadConfigString(self, 'BackupFileExt',
    FGlobalOpts.BackupFileExt);
  FGlobalOpts.ClipBoardTextIsHex := LoadConfigBool(self, 'CB-HexText', FGlobalOpts.ClipBoardTextIsHex);
  FGlobalOpts.ClipboardIsPersistent := LoadConfigBool(self, 'CB-Persistent', FGlobalOpts.ClipboardIsPersistent);
  FGlobalOpts.EscapeChar := (LoadConfigString(self, 'MaskChar',
    FGlobalOpts.EscapeChar) + '.')[1];
  s := '';
  for c := #0 to #255 do
    if c in FGlobalOpts.EscapedChars then
      s := s + c;
  s := StrBin2Hex(s, False);
  s := LoadConfigString(self, 'MaskedChars', s);
  StrHex2Bin(s, False);
  FGlobalOpts.EscapedChars := [];
  if Length(s) <> 0 then
    for i := 1 to Length(s) do
      Include(FGlobalOpts.EscapedChars, s[i])
  else
    FGlobalOpts.EscapedChars := [#0..#31];
  FGlobalOpts.ZoomOnWheel := LoadConfigBool(self, 'ZoomOnWheel', FGlobalOpts.ZoomOnWheel);
  FGlobalOpts.TempPath := LoadConfigString(self, 'TempPath',
    FGlobalOpts.TempPath);
  FGlobalOpts.TileOnSynchronize := LoadConfigBool(self, 'TileOnSynchronizeView', FGlobalOpts.TileOnSynchronize);
  FGlobalOpts.ShortFloats := LoadConfigBool(self, 'ShortFloats', FGlobalOpts.ShortFloats);
  ShortFloats := FGlobalOpts.ShortFloats;
  FGlobalOpts.NotifyOfDialogs := LoadConfigBool(self, 'NotifyOfDialogs', FGlobalOpts.NotifyOfDialogs);
  NotifyOfDialogs := FGlobalOpts.NotifyOfDialogs;
  FGlobalOpts.NewWindowAtStartup := not LoadConfigBool(nil, 'DEF_NOEMPTYWINDOW', False);
  // the registry tells, also when the installer did it
  FGlobalOpts.ExplorerIntegration := ExplorerIntegrated;
  LoadPermits;
  LoadKeyboardMap;
  try
    Modules.LoadSettings;
  except
    on E: Exception do
      MsgDlg(mdError, E.Message, 0);
  end;
  LoadShortCuts;
end;

procedure TfmTinyHexer1Main.LoadPermits;
begin
  with FGlobalOpts.Permits do
  begin
    Rules[raOwn] := LoadConfigString(self, PERMIT_KEY_OWN, '');
    Rules[raAi] := LoadConfigString(self, PERMIT_KEY_AI, '');
    Folders := LoadConfigString(self, PERMIT_KEY_FOLDERS, '');
    Servers := LoadConfigString(self, PERMIT_KEY_SERVERS, '');
    Scripts := LoadConfigString(self, PERMIT_KEY_SCRIPTS, '');
  end;
  SetPermitOptions(FGlobalOpts.Permits);
end;

// what is forbidden in one instance is meant for all. everything else counts
// from the next start
procedure TfmTinyHexer1Main.TakeSharedSettings;
begin
  // the pages show the old values: OK there changes only what is different from them
  FSharedWaiting := FEditingGlobal;
  if FSharedWaiting then
    Exit;
  if ReloadConfig(self, [PERMIT_KEY_OWN, PERMIT_KEY_AI, PERMIT_KEY_FOLDERS,
    PERMIT_KEY_SERVERS, PERMIT_KEY_SCRIPTS]) then
    LoadPermits;
  if ReloadConfig(self, [MCP_KEY_ENABLED, MCP_KEY_PORT, MCP_KEY_TOKEN, MCP_KEY_SCRIPTS]) and
    (DEF_BATCHLOG = '') then
    McpApply;
end;

procedure TfmTinyHexer1Main.SaveGlobal;
var
  s: string;
  c: Char;
begin
  SaveConfigInt(self, 'MaximizeChildren',
    Integer(FGlobalOpts.MaximizeNewChildren));
  SaveConfigInt(self, 'InitialInsMode', Integer(FGlobalOpts.InitialInsertMode));
  SaveConfigInt(self, 'OLEDND', Integer(FGlobalOpts.OLEDragAndDrop));
  SaveConfigInt(self, 'UndoAfterSave', Integer(TH_UNDOAFTERSAVE));
  SaveConfigInt(self, 'POSEOF', Integer(FGlobalOpts.PosDisplayFromEOF));

  SaveConfigInt(self, 'MaxUndoBuffer',
    FGlobalOpts.MaxUndoBuffer);
  SaveConfigInt(self, 'HexLower',
    Integer(FGlobalOpts.HexLowerChars));
  SaveConfigInt(self, 'CreateBackups',
    Integer(FGlobalOpts.CreateBackups));
  SaveConfigString(self, 'BackupFileExt',
    FGlobalOpts.BackupFileExt);
  SaveConfigInt(self, 'CB-HexText',
    Integer(FGlobalOpts.ClipBoardTextIsHex));
  SaveConfigInt(self, 'CB-Persistent',
    Integer(FGlobalOpts.ClipboardIsPersistent));
  SaveConfigString(self, 'MaskChar',
    FGlobalOpts.EscapeChar);
  s := '';
  for c := #0 to #255 do
    if c in FGlobalOpts.EscapedChars then
      s := s + c;
  s := StrBin2Hex(s, False);
  SaveConfigString(self, 'MaskedChars', s);
  SaveConfigInt(self, 'ZoomOnWheel',
    Integer(FGlobalOpts.ZoomOnWheel));

  SaveConfigString(self, 'TempPath', FGlobalOpts.TempPath);
  SaveConfigInt(self, 'TileOnSynchronizeView',
    Integer(FGlobalOpts.TileOnSynchronize));
  SaveConfigInt(self, 'NotifyOfDialogs', Integer(FGlobalOpts.NotifyOfDialogs));
  SaveConfigInt(self, 'ShortFloats', Integer(FGlobalOpts.ShortFloats));
  SaveConfigInt(nil, 'DEF_NOEMPTYWINDOW', Integer(not
    FGlobalOpts.NewWindowAtStartup));
  with FGlobalOpts.Permits do
  begin
    SaveConfigString(self, PERMIT_KEY_OWN, Rules[raOwn]);
    SaveConfigString(self, PERMIT_KEY_AI, Rules[raAi]);
    SaveConfigString(self, PERMIT_KEY_FOLDERS, Folders);
    SaveConfigString(self, PERMIT_KEY_SERVERS, Servers);
    SaveConfigString(self, PERMIT_KEY_SCRIPTS, Scripts);
  end;
  // also brings an older or moved registration of this program up to date;
  // one of another program (a test build) is left alone, and so is the
  // registry by an instance without settings or on a stick (tests, u3)
  if not (DEF_FORCENOSETTINGS or DEF_U3) then
    if FGlobalOpts.ExplorerIntegration then
    begin
      if not ExplorerIntegrated or
        (not ExplorerIntegrationCurrent and ExplorerIntegrationOwned) then
        ExplorerIntegration(True);
    end
    else if ExplorerIntegrated and ExplorerIntegrationOwned then
      ExplorerIntegration(False);
  SaveKeyboardMap;
  SaveShortCuts;
  Modules.SaveSettings;
end;

procedure TfmTinyHexer1Main.acViewReadOnlyViewExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHChild do
      ReadOnlyView := CheckParamBoolScriptArg(Sender, not CurrentHEditor.ReadOnlyView);
  UpdateFindReplaceDialog;
end;

procedure TfmTinyHexer1Main.acToolsSettingsExecute(Sender: TObject);
var
  Page: string;
begin
  if not ExtractScriptArg(Page) then
    Page := '';
  EditGlobalSettings(Page);
end;

procedure TfmTinyHexer1Main.ShowEditorSettings(const Page: string);
begin
  EditLook(Page);
end;

procedure TfmTinyHexer1Main.EditGlobalSettings(const Page: string);
begin
  EnableMenuShortCuts(True);
  FGlobalOpts.HotKeyList := CreateHotkeyList;
  FGlobalOpts.TakeHotKeys := TakeHotKeys;
  FGlobalOpts.OpenDialog := _LOpenDialog;
  FGlobalOpts.ToolBar := ToolBarLines;
  FGlobalOpts.ToolBarDefault := STR_DEF_TB;
  FGlobalOpts.ToolBarActions := CreateToolBarActions;
  FGlobalOpts.ToolBarIcons := alMain.Images;
  FGlobalOpts.TakeToolBar := TakeToolBar;
  FGlobalOpts.Mcp := McpOptions;
  FGlobalOpts.TakeMcp := TakeMcp;
  TGlobalPage.Options := @FGlobalOpts;
  FEditingGlobal := True;
  try
    if EditSettings(Page) then
    begin
      GlobalOptionsChanged;
      TellOtherInstances(UM_SETTINGSCHANGED);
    end;
  finally
    FEditingGlobal := False;
    if FSharedWaiting then
      TakeSharedSettings;
    FreeHotkeyList(FGlobalOpts.HotKeyList);
    FreeAndNil(FGlobalOpts.ToolBarActions);
  end;
end;

procedure TfmTinyHexer1Main.SetWideCharset(Sender: TObject; ACharset: TTHCharset);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      if CheckParamBoolScriptArg(Sender, not TAction(Sender).Checked) then
        Charset := ACharset
      else if Charset.Wide then
        Charset := csAnsi;
end;

procedure TfmTinyHexer1Main.acViewTranslationUTF16LEExecute(Sender: TObject);
begin
  SetWideCharset(Sender, csUtf16LE);
end;

procedure TfmTinyHexer1Main.acViewTranslationUTF16BEExecute(Sender: TObject);
begin
  SetWideCharset(Sender, csUtf16BE);
end;

procedure TfmTinyHexer1Main.acHelpAboutExecute(Sender: TObject);
begin
  if IsPackaged then
    MsgDlg(mdAbout, Format(STR_ABOUT_PACKAGE, [GetBuild, GetCopyright]),
      IDH_ABOUT_MB)
  else
    MsgDlg(mdAbout, Format(STR_ABOUT, [GetBuild, GetCopyright]), IDH_ABOUT_MB)
end;

procedure TfmTinyHexer1Main.EditorInvalidKey(Sender: TObject);
begin
  Beep;
end;

procedure TfmTinyHexer1Main.EditorInvalidKeyUD(Sender: TObject; const IsUpKey: boolean);
var
  c: integer;
  a: int64;
  cs: int64;
begin
  if IsKeyDown(VK_SHIFT) then
    Exit;
  if HasCurrentHChild and (Sender = CurrentHEditor) and CurrentHChild.IsDisk then
  begin
    c := CurrentHEditor.Col;
    a := CurrentHChild.AbsolutePosition;
    try
      if IsUpKey then
      begin
        if CurrentHChild.CurrentSector = 0 then
          Exit;
        cs := CurrentHChild.CurrentSector -1;
        CurrentHChild.CurrentSector := cs;
        if CurrentHChild.CurrentSector = cs then
          CurrentHChild.AbsolutePosition := a-CurrentHEditor.BytesPerRow;
      end
      else
      begin
        if not CurrentHChild.HasNextSector then
          Exit;
        cs := CurrentHChild.CurrentSector +1;
        CurrentHChild.CurrentSector := cs;
        if CurrentHChild.CurrentSector = cs then
          CurrentHChild.AbsolutePosition := a+CurrentHEditor.BytesPerRow;
      end;
      CurrentHEditor.Col := c;
    except
    end;
  end;
end;

procedure TfmTinyHexer1Main.acToolsStructureViewerExecute(Sender: TObject);
begin
  if ToggleToolWindow(Ord(twStructView), Sender) and not fmStructView.HasText then
    fmStructView.UpdateStructure;
end;

procedure TfmTinyHexer1Main.FormShow(Sender: TObject);
begin
  if FFirst then
  begin
    if FInShowingChanged then
      FCheckStartPending := True
    else
      PostMessage(Handle, UM_CHECKSTART, 0, 0);
  end;
end;

procedure TfmTinyHexer1Main.CMShowingChanged(var Msg: TLMessage);
begin
  FInShowingChanged := True;
  try
    inherited;
  finally
    FInShowingChanged := False;
  end;
  if FCheckStartPending then
  begin
    FCheckStartPending := False;
    PostMessage(Handle, UM_CHECKSTART, 0, 0);
  end;
end;

procedure TfmTinyHexer1Main.acEditUndoUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor, TAction(Sender) do
    begin
      Enabled := CanUndo;
      Caption := Format(STR_MENU_EDIT_UNDO, [UndoDescription]);
    end
end;

procedure TfmTinyHexer1Main.acFileSaveUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (HasFile and Modified and not (ReadOnlyView or
        ReadOnlyFile)) or CurrentHChild.CanWriteSector or
        (CurrentHChild.IsVirtual and CurrentHEditor.Modified);

end;

procedure TfmTinyHexer1Main.acFileSaveAsUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      // also with "No editing": the data are only written to another file
      TAction(Sender).Enabled := DataSize > 0
end;


procedure TfmTinyHexer1Main.acFilePrintUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (DataSize > 0) and PrinterAvailable;
end;

procedure TfmTinyHexer1Main.acEditRedoUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := CanRedo
end;

procedure TfmTinyHexer1Main.acEditCutUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := CanCut
end;

procedure TfmTinyHexer1Main.acEditDeleteUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := CanCut and InsertMode
end;

procedure TfmTinyHexer1Main.acEditCopyUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := CanCopy
end;

procedure TfmTinyHexer1Main.acEditPasteUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := CanPaste
end;

procedure TfmTinyHexer1Main.acEditInsertNibbleUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := not (ReadOnlyView or NoSizeChange)
end;

procedure TfmTinyHexer1Main.acEditDeleteNibbleUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (DataSize > 0) and
        (not (ReadOnlyView or NoSizeChange))
end;

procedure TfmTinyHexer1Main.acEditReplaceBytesUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (DataSize > 0) and not ReadOnlyView;
end;

procedure TfmTinyHexer1Main.acEditSelectAllUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := DataSize > 0
end;

procedure TfmTinyHexer1Main.acEditFindReplaceUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := DataSize > 0
end;

procedure TfmTinyHexer1Main.acEditFindNextUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (DataSize > 0) and (FFindReplaceRec.StrDataToFind
        <> '');
end;

procedure TfmTinyHexer1Main.acEditConvertUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
    begin
      TAction(Sender).Enabled := (DataSize > 0) and (not ReadOnlyView);
    end;
end;

procedure TfmTinyHexer1Main.alMainUpdate(Action: TBasicAction;
  var Handled: Boolean);
begin
  // the action list calls this once for every action (some 70 times on each
  // update): the status bar follows once per idle pass in AppIdle
end;

procedure TfmTinyHexer1Main.acViewReadOnlyViewUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
    begin
      TAction(Sender).Enabled := True;
      TAction(Sender).Checked := ReadOnlyView
    end;
end;

procedure TfmTinyHexer1Main.acFileSaveSelectionUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := SelCount > 0
end;



function GetCurrentFilterExt(const Filter: string; const Index: integer): string;
var
  i, j: integer;
begin
  Result := ''; // name|x.ext[|name|x.ext]
  i := 1;
  j := 0;
  while (i <= Length(Filter)) do
  begin
    if Filter[i] = '|' then
    begin
      inc(j);
      if j = (Index*2)-1 then
        Break;
    end;
    Inc(i);
  end;
  if j <> 0 then
  begin
    Result := Copy(Filter,i+1,MaxInt);
    i := Pos('|', Result);
    if i > 0 then
      Delete(Result,i,MaxInt);
    i := Pos(';', Result);
    if i > 0 then
      Delete(Result,i,MaxInt);
    if (Pos('*.', Result) = 1) and (Result <> '*.*') then
      Result := Copy(Result,3,MaxInt)
    else
      Result := '';
  end;
end;


function TfmTinyHexer1Main._LSaveDialog(const ATitle, AFilter: string;
  out AFileName: string; const ADefFileName: string=''): Boolean;
begin
  Result := _LSaveDialogExt(ATitle, AFilter, AFileName, ADefFileName, '');
end;

function TfmTinyHexer1Main.SaveProposal(AEditor: TTHHexEditorEx; const ATitle: string): string;
begin
  if AEditor.HasFile then
    Result := AEditor.FileName
  else
    Result := ExtractFilePath(LoadConfigString(Self, ATitle + STR_OPENSAVE_ANY_FILTER, '', STR_INI_SAVE)) +
      TfmChild(AEditor.Parent).ProposedFileName;
end;

function TfmTinyHexer1Main._LSaveDialogExt(const ATitle, AFilter: string;
  out AFileName: string; const ADefFileName, ADefExt: string): Boolean;
var
  a: string;
  cd, ext: string;
begin
  if ExtractScriptArg(AFileName) then
    Result := True
  else if ScriptNoDialog(ATitle) then
  begin
    AFileName := '';
    Result := False;
  end
  else
    with TSaveDialog.Create(Application) do
    try
      Options := [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing];
      if DEF_ALLOW_ADS_FILENAMES then
        Options := Options + [ofNoValidate];
      cd := GetCurrentDir;
      if ADefFileName <> '' then
        a := ADefFileName
      else
        a := LoadConfigString(self, ATitle + AFilter, '', STR_INI_SAVE);
      if FileExists(a) or DirectoryExists(ExtractFilePath(a)) then
        SetCurrentDir(ExtractFilePath(a));
      if CheckWin32Version(5,1) then
        FileName := ExtractFileName(a)
      else
        FileName := '';
      if (ADefFileName <> '') and (ADefFileName[Length(ADefFileName)] in ['/','\']) and DirectoryExists(ExcludeTrailingPathDelimiter(ADefFileName)) then
      begin
        SetCurrentDir(ExcludeTrailingPathDelimiter(ADefFileName));
        InitialDir := '.';
        Filename := '';
      end
      else
        InitialDir := '.';
      Title := ATitle;
      Filter := AFilter;
      FilterIndex := 1;
      DefaultExt := GetCurrentFilterExt(Filter, FilterIndex);
      if ADefExt <> '' then
        DefaultExt := ADefExt;
      OnTypeChange := _LOpenSaveDialogTypeChange;
      BusyBegin;
      try
        Result := Execute;
        MacroDialogEnded(not Result);
      finally
        BusyEnd;
      end;
      if Result then
      begin
        AFileName := FileName;
        if ExtractFileExt(AFileName) = '' then
        begin
          if ADefExt <> '' then
            ext := ADefExt
          else
            ext := GetCurrentFilterExt(Filter, FilterIndex);
          if Ext <> '' then
              AFileName := ChangeFileExt(AFileName, '.'+ext)
        end;
        SaveConfigString(self, ATitle + AFilter, AFileName, STR_INI_SAVE);
        PermitChosen(AFileName);
      end;
      AFileName := ExpandFileName(AFileName);
    finally
      Free;
      SetCurrentDir(cd);
    end;
end;

// the lcl file dialogs are used as they are (the vista dialog has no
// read only box; view/no editing locks a file instead)

procedure TfmTinyHexer1Main._LOpenSaveDialogTypeChange(Sender: TObject);
begin
  with TOpenDialog(Sender) do
  begin
    DefaultExt := GetCurrentFilterExt(Filter, FilterIndex);
    FileName := ChangeFileExt(FileName, DefaultExt);
  end;
end;



function TfmTinyHexer1Main._LOpenDialog(const ATitle, AFilter: string; out AFileName: string;
  AAllowMulti: Boolean = False; const ADefFileName: string=''): Boolean;


  function CheckFiles(FN: string; FNM: TStrings; Multi: boolean): boolean;

    function _c(f: string): boolean;
    begin
      Result := FileOrADSExists(ExpandFileName(f));
      if not Result then
        MsgDlg(mdError, Format(STR_ERR_FILENOTFOUND, [ExpandFileName(f)]), 0);
    end;

  var
    i: integer;
  begin
    Result := True;
    if not Multi then
      Result := _c(FN)
    else
      for i := 0 to Pred(FNM.Count) do
        if not _c(FNM[i]) then
        begin
          Result := False;
          Break;
        end;
  end;

var
  a: string;
  i: integer;
  sl: TStrings;
  cd: string;
begin
  if ExtractScriptArg(AFileName) then
  begin
    a := ExpandFileName(AFileName);
    Result := FileOrADSExists(a);
    if Result then
      AFileName := a
    else if AAllowMulti then
    begin
      sl := TStringList.Create;
      try
        sl.Text := AFileName;
        AFileName := '';
        a := '';
        if sl.Count > 1 then
          for i := 0 to Pred(sl.Count) do
          begin
            AFileName := ExpandFileName(sl[i]);
            a := a + AFileName + #13#10;
            if FileOrADSExists(AFileName) then
              Result := True;
          end
        else
          AFileName := Trim(sl.Text);
      finally
        sl.Free;
      end;
      if Result then
        AFileName := a;
    end;
    if not Result then
      raise
        EPlugin.Create_ErrorFmt(STR_ERR_FILENOTFOUND, [AFileName],
        USER_ERROR_PRG_FILE_NOT_FOUND, -1)
  end
  else if ScriptNoDialog(ATitle) then
  begin
    AFileName := '';
    Result := False;
  end
  else
    with TOpenDialog.Create(Application) do
    try
      Options :=[ofPathMustExist, ofEnableSizing];
      if DEF_ALLOW_ADS_FILENAMES then
        Options := Options + [ofNoValidate];
      cd := GetCurrentDir;
      if AAllowMulti then
        Options := Options + [ofAllowMultiSelect];
      if ADefFileName <> '' then
        a := ADefFileName
      else
        a := LoadConfigString(self, ATitle + AFilter, '', STR_INI_LOAD);
      if FileExists(a) or DirectoryExists(ExtractFilePath(a)) then
        SetCurrentDir(ExtractFilePath(a));
      if CheckWin32Version(5,1) then
        FileName := ExtractFileName(a)
      else
        FileName := '';
      if (ADefFileName <> '') and (ADefFileName[Length(ADefFileName)] in ['/','\']) and DirectoryExists(ExcludeTrailingPathDelimiter(ADefFileName)) then
      begin
        SetCurrentDir(ExcludeTrailingPathDelimiter(ADefFileName));
        InitialDir := '.';
        Filename := '';
      end
      else
        InitialDir := '.';
      Title := ATitle;
      Filter := AFilter;
      BusyBegin;
      try
        repeat
          Result := Execute;
        until (not Result) or (CheckFiles(Filename, Files, AAllowMulti));
        MacroDialogEnded(not Result);
      finally
        BusyEnd;
      end;
      if Result then
      begin
        if AAllowMulti then
        begin
          if Files.Count = 0 then
            Result := False
          else
          begin
            SaveConfigString(self, ATitle + AFilter, Files[0], STR_INI_LOAD);
            AFileName := '';
            for i := 0 to Pred(Files.Count) do
              AFileName := AFileName + ExpandFileName(Files[i]) + #13#10;
          end;
        end
        else
        begin
          SaveConfigString(self, ATitle + AFilter, FileName, STR_INI_LOAD);
          AFileName := ExpandFileName(FileName);
        end;
      end;
    finally
      Free;
      SetCurrentDir(cd);
    end;

end;

procedure TfmTinyHexer1Main.acFileSaveSelectionExecute(Sender: TObject);
var
  FName: string;
begin
  if _LSaveDialog(STR_SAVE_SELECTION_TITLE, STR_OPENSAVE_ANY_FILTER, FName)
    then
  begin
    with CurrentHEditor do
      SaveRangeCopy(FName, Min(SelStart, SelEnd), SelCount);
    TAction(Sender).AddParameter(FName);
  end;
end;

procedure TfmTinyHexer1Main.acFileInsertFileUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := not (ReadOnlyView or NoSizeChange)
end;



function TfmTinyHexer1Main.L_SelectDirectory(const ATitle, ASelection: string;
  var ADirectory: string): Boolean;

  // the folder dialog of windows vista and later (like the open dialog)
  // instead of the old SHBrowseForFolder tree
  function SelectDirectory(const Caption: string; var Directory: string): Boolean;
  var
    Dlg: TSelectDirectoryDialog;
  begin
    Dlg := TSelectDirectoryDialog.Create(nil);
    try
      Dlg.Title := Caption;
      Dlg.Options := Dlg.Options + [ofPathMustExist, ofEnableSizing];
      if DirectoryExists(Directory) then
      begin
        // the dialog opens in InitialDir, FileName only fills the name field
        Dlg.InitialDir := ExcludeTrailingPathDelimiter(Directory);
        Dlg.FileName := Dlg.InitialDir;
      end;
      Result := Dlg.Execute;
      if Result then
        Directory := Dlg.FileName;
    finally
      Dlg.Free;
    end;
  end;

var
  a: string;
begin
  if ExtractScriptArg(ADirectory) then
  begin
    a := ExpandFileName(ADirectory);
    Result := DirectoryExists(a);
    if Result then
      ADirectory := a
    else
      raise EPlugin.Create_ErrorFmt(STR_ERR_DIRNOTFOUND, [ADirectory],
        USER_ERROR_PRG_DIR_NOT_FOUND, -1);
  end
  else if ScriptNoDialog(ATitle) then
    Result := False
  else
  begin
    BusyBegin;
    try
      a := LoadConfigString(self, ATitle + ASelection, '', STR_INI_DIR);
      if ASelection = '' then
        ADirectory := a
      else
        ADirectory := ASelection;
      Result := SelectDirectory(ATitle, ADirectory);
      MacroDialogEnded(not Result);
    finally
      BusyEnd;
    end;
    if Result then
    begin
      SaveConfigString(self, ATitle + ASelection, ADirectory, STR_INI_DIR);
    end;
  end;
end;

function TfmTinyHexer1Main.L_GetTempDir: string;
begin
  Result := ExcludeTrailingPathDelimiter(SubstituteEnvVars(FGlobalOpts.TempPath)) + '\';
end;

{ in every way the main window can be minimized (button, taskbar, Win+D);
  windows hides its tool windows by itself }
procedure TfmTinyHexer1Main.StateChanged(Sender: TObject);
begin
  if (csDestroying in ComponentState) or ((WindowState = wsMinimized) = FMinimized) then
    Exit;
  FMinimized := not FMinimized;
  if FMinimized then
    Tell(meMinimized)
  else
  begin
    Tell(meRestored);
    // the space for the editors gets its size only after this
    Application.QueueAsyncCall(SizeNewChildren, 0);
  end;
end;

procedure TfmTinyHexer1Main.SizeNewChildren(Data: PtrInt);
var
  i: Integer;
begin
  if not FMinimized then
    for i := 0 to EditorChildCount - 1 do
      EditorChildren(i).SizeAfterRestore;
end;

procedure TfmTinyHexer1Main.AppActivate(Sender: TObject);
begin
  if not (csDestroying in ComponentState) then
    Tell(meActivated)
end;

procedure TfmTinyHexer1Main.AppDeactivate(Sender: TObject);
begin
  if not (csDestroying in ComponentState) then
    Tell(meDeactivated)
end;

procedure TfmTinyHexer1Main.AppModalBegin(Sender: TObject);
begin
  if not (csDestroying in ComponentState) then
    Tell(meModalBegin)
end;

procedure TfmTinyHexer1Main.AppModalEnd(Sender: TObject);
begin
  if not (csDestroying in ComponentState) then
    Tell(meModalEnd)
end;


type
  TProgressMemoryStream =
 class(TMemoryStream)
  public
    procedure LoadFromFile(const FileName: string);
    function CopyFrom(Source: TStream; Count: Int64): Int64;
  end;

procedure TProgressMemoryStream.LoadFromFile(const FileName: string);
var
  Stream: TStream;
begin
  Stream := TGateFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    CopyFrom(Stream, 0);
  finally
    Stream.Free;
  end;
end;
const
  STR_MaxBufSize = $F000;

function TProgressMemoryStream.CopyFrom(Source: TStream; Count: Int64): Int64;
var
  LStart: Int64;
  LBlock, LPercent, LShown: Integer;
begin
  if Count = 0 then
  begin
    Source.Position := 0;
    Count := Source.Size;
  end;
  LStart := Size;
  LShown := -1;
  Result := 0;
  Size := LStart + Count;
  try
    while Result < Count do
    begin
      LPercent := Get_Percent(Result, Count);
      if LPercent <> LShown then
      begin
        LShown := LPercent;
        LShowProgress(LPercent);
      end;
      LBlock := STR_MaxBufSize;
      if LBlock > Count - Result then
        LBlock := Count - Result;
      Source.ReadBuffer((PByte(Memory) + LStart + Result)^, LBlock);
      Inc(Result, LBlock);
      if IsEscOrMenuPressed then
        Abort;
    end;
  finally
    // only what was read, if it was cancelled or failed
    Size := LStart + Result;
    Position := Size;
    LShowProgress(100);
  end;
end;

type
  // over a part of a file. only Esc cancels, not Alt (Alt+Tab): the file is
  // left half overwritten
  TProgressFileStream =
 class(TGateFileStream)
  public
    procedure WriteBuffer(const Buffer; Count: Int64);
  end;

procedure TProgressFileStream.WriteBuffer(const Buffer; Count: Int64);
var
  BufSize, N: Integer;
  c,b: Byte;
  p: Pointer;
  Max: int64;
begin
  b := 255;
  P :=@Buffer;
  Max := Count;
  if Count > STR_MaxBufSize then BufSize := STR_MaxBufSize else BufSize := Count;
  try
    while Count <> 0 do
    begin
      if Count > BufSize then N := BufSize else N := Count;
      c := Get_Percent(Max-Count, Max);
      if c <> b then
      begin
        b := c;
        LShowProgress(b);
      end;
      inherited WriteBuffer(P^, N);
      P := Pointer(PByte(P)+N);
      Dec(Count, N);
      if (Count <> 0) and IsEscPressed then
        raise Exception.CreateFmt(STR_ERR_FILE_WRITE_CANCELLED, [Max - Count, Max]);
    end;
  finally
    LShowProgress(100);
  end;
end
;

procedure TfmTinyHexer1Main.acFileInsertFileExecute(Sender: TObject);
var
  str: string;
  strM: TProgressMemoryStream;
  cr: TCursor;
begin
  if _LOpenDialog(STR_OPEN_INSERT_TITLE, STR_OPENSAVE_ANY_FILTER, str) then
  begin
    strM := TProgressMemoryStream.Create;
    cr := Screen_WaitCursor;
    try
      CheckDataSize(CurrentHEditor.DataSize + uUtils.GetFileSize(str));
      strM.LoadFromFile(str);
      CurrentHEditor.PasteData(strM.Memory, strM.Size, STR_UNDO_INSERTFILE);
    finally
      Screen.Cursor := cr;
      strM.Free;
    end;
    TAction(Sender).AddParameter(str);
  end;
end;

procedure TfmTinyHexer1Main.EditorChange(Sender: TObject);
begin
  if (not ProgramBusy) or FForceChange then
  begin
    UpdateActions;
    UpdateStatusBar(True);
    with TfmChild(TTHHexEditorEx(Sender).Parent) do
      if HasDiffBits and HighlightDifferences then
        acCompareShowDiffs.Update;
    FBusyChanged := False;
  end
  else
    FBusyChanged := True;
  with TfmChild(TTHHexEditorEx(Sender).Parent) do
    ChangeVersion := ChangeVersion +1;
  Tell(meEditorChanged, Sender);
end;

procedure TfmTinyHexer1Main.EditorSelectionChanged(Sender: TObject);
begin
  if (not ProgramBusy) or FForceChange then
  begin
    UpdateActions;
    UpdateStatusBar;
    UpdateFindReplaceDialog;
    CheckSyncView(-1);
    FBusySelChanged := False;
  end
  else
    FBusySelChanged := True;
  Tell(meSelectionChanged, Sender);
end;

procedure TfmTinyHexer1Main.EditorTopLeftChanged(Sender: TObject);
begin
  CheckSyncView(-1);
end;

procedure TfmTinyHexer1Main.EditorGetColor(Sender: TCustomTHHexEditor; var
  Fore, Back: TColor; var Bold: boolean);
var
  p: Int64;
  l: integer;
begin
  with Sender do
    if DrawDataPosition <> -1 then
      with TfmChild(Parent) do
      begin
        Bold := False;
        for l := 0 to High(FHighlighters) do
          FHighlighters[l].Proc(Sender, Fore, Back, Bold, PChar(GetFastPointer(0, DataSize)),
            DrawDataPosition, DataSize, DrawDataPositionIsHex);
        if TfmEditValue.IsMade and (Screen.ActiveForm = fmEditValue) and (Sender =
          CurrentHEditor) then
          with fmEditValue do
          begin
            l := DataLength;
            if l > 0 then
            begin
              p := DataPos;
              if p > -1 then
              begin
                if (DrawDataPosition >= p) and (DrawDataPosition < (l + p)) then
                begin
                  Back := CurrentHEditor.Colors.ValueEditBack;
                  Fore := CurrentHEditor.Colors.ValueEditFore;
                end;
              end;
            end;
          end
        else if HighlightDifferences then
        begin
          if DiffBits[DrawDataPosition] then
          begin
            Back := CurrentHEditor.Colors.CompareBack;
            Fore := CurrentHEditor.Colors.CompareFore;
          end;
        end
      end

end;

procedure TfmTinyHexer1Main.acToolsValueEditorExecute(Sender: TObject);
begin
  if ToggleToolWindow(Ord(twValueEditor), Sender) then
    fmEditValue.UpdateData(True);
end;



procedure TfmTinyHexer1Main.HintHandler(Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      if (Hint <> '') and (Application.Hint <> Hint) then
        Hint := '';
  HintStatus := Application.Hint; // lcl hints are utf-8
end;

procedure TfmTinyHexer1Main.UpdateActionCategory(const ACategory: string);
var
  i: integer;
begin
  for i := 0 to Pred(ComponentCount) do
    if Components[i] is TAction then
      with TAction(Components[i]) do
        if AnsiCompareText(Category, ACategory) = 0 then
          Update;
end;

procedure TfmTinyHexer1Main._LShowProgress(const Value: integer);
begin
  ProgressStatus := Value;
end;

procedure TfmTinyHexer1Main.LoadFavourites;
var
  i: integer;
  k, j: int64;
  l: boolean;
  s: string;
begin
  i := LoadConfigInt(self, STR_INI_COUNT, 0,
    STR_INI_BOOKMARKS);
  with FBookmarkList do
  begin
    Clear;
    if i > 0 then
      for i := 0 to Pred(i) do
      begin
        s := LoadConfigString(self, 'Item' + IntToStr(i), '',
          STR_INI_BOOKMARKS);
        // the number may be wrong in an edited file
        if s = '' then
          Break;
        k := LoadConfigInt(self, 'Position' + IntToStr(i), 0,
          STR_INI_BOOKMARKS);
        j := LoadConfigInt(self, 'Selection' + IntToStr(i), 0,
          STR_INI_BOOKMARKS);
        if k < 0 then
        begin
          l := True;
          k := -k;
        end
        else
          l := False;
        l := LoadConfigBool(self, 'Chars' + IntToStr(i), l, STR_INI_BOOKMARKS);
        Add(s, k, j, l);
      end;
  end;
  UpdateFavourites;
end;

procedure TfmTinyHexer1Main.SaveFavourites;
var
  i: integer;
begin
  DeleteConfigSection(self, STR_INI_BOOKMARKS);
  SaveConfigInt(self, STR_INI_COUNT, FBookmarkList.Count,
    STR_INI_BOOKMARKS);
  with FBookmarkList do
    if Count > 0 then
      for i := 0 to Pred(Count) do
        with FBookmarkList[i] do
        begin
          SaveConfigString(self, 'Item' + IntToStr(i), Name,
            STR_INI_BOOKMARKS);
          SaveConfigInt(self, 'Position' + IntToStr(i),
            Position, STR_INI_BOOKMARKS);
          SaveConfigInt(self, 'Selection' + IntToStr(i),
            Selection, STR_INI_BOOKMARKS);
          SaveConfigInt(self, 'Chars' + IntToStr(i),
            Integer(Chars), STR_INI_BOOKMARKS);
        end;
end;

procedure TfmTinyHexer1Main.UpdateFavourites;
var
  objMn: TMenuItem;
  i: integer;
begin
  with mnBookmarks do
    while Count > 3 do
      Items[Pred(Count)].Free;
  with FBookmarkList do
    if Count > 0 then
      for i := 0 to Pred(Count) do
      begin
        objMn := TMenuItem.Create(self);
        with objMn do
        begin
          Name := '_FavouriteMenu___' + IntToStr(i);
          Caption := FBookmarkList[i].Name;
          Tag := i;
          if FBookmarkList[i].Chars then
            ImageIndex := IMAGE_BOOKMARK_CHARS
          else
            ImageIndex := IMAGE_BOOKMARK_HEX;
          mnBookMarks.Add(objMn);
          OnClick := FavouriteClick;
        end;
      end;
  // the separator above the list only when there is a list
  mnBookmarks.RethinkLines;
end;

const
  WINDOW_LIST_ITEM = '_WindowListMenu___';

{ the list of the open windows at the end of the window menu, built each time the
  menu opens (the lcl reports that as OnClick). the vcl had WindowMenu = mnWindow,
  so windows added the list itself; the lcl creates the mdi client without a
  window menu. }
procedure TfmTinyHexer1Main.mnWindowClick(Sender: TObject);
var
  i, n: integer;
  objMn: TMenuItem;
  f: TForm;
begin
  for i := Pred(mnWindow.Count) downto 0 do
    if Copy(mnWindow[i].Name, 1, Length(WINDOW_LIST_ITEM)) = WINDOW_LIST_ITEM then
      mnWindow[i].Free;
  n := 0;
  for i := 0 to Pred(tcWindows.Tabs.Count) do
    if tcWindows.Tabs.Objects[i] is TForm then
    begin
      f := TForm(tcWindows.Tabs.Objects[i]);
      Inc(n);
      objMn := TMenuItem.Create(self);
      objMn.Name := WINDOW_LIST_ITEM + IntToStr(n);
      if n < 10 then
        objMn.Caption := '&' + IntToStr(n) + ' ' + StringReplace(f.Caption, '&', '&&', [rfReplaceAll])
      else
        objMn.Caption := StringReplace(f.Caption, '&', '&&', [rfReplaceAll]);
      objMn.Tag := i;
      objMn.Checked := f = CurrentHChild;
      objMn.OnClick := WindowListClick;
      mnWindow.Add(objMn);
    end;
  mnWindow.RethinkLines;
end;

procedure TfmTinyHexer1Main.WindowListClick(Sender: TObject);
begin
  ShowWindowOfTab(TMenuItem(Sender).Tag);
end;

procedure TfmTinyHexer1Main.ShowWindowOfTab(i: Integer);
begin
  if (i < 0) or (i >= tcWindows.Tabs.Count) or not (tcWindows.Tabs.Objects[i] is TForm) then
    Exit;
  with TForm(tcWindows.Tabs.Objects[i]) do
    if IsWindow(Handle) then
    begin
      if WindowState = wsMinimized then
        WindowState := wsMaximized;
      BringToFront;
    end;
end;

procedure TfmTinyHexer1Main.FavouriteClick(Sender: TObject);
var
  rec: TTaggedInt64;
  ok: boolean;
  sReason: string;
begin
  with FBookmarkList[TMenuItem(Sender).Tag] do
  begin
    rec.Value := Position;
    ok := Chars;
    rec.Tag := Selection;
  end;
  if HasCurrentHChild then
    CurrentHEditor.InCharField := ok;
  PositionList_OnSelect(Sender, rec, True, ok, sReason);
end;

procedure TfmTinyHexer1Main.acBookmarkEditUpdate(Sender: TObject);
begin
  acBookmarkEdit.Enabled := Bool(FBookmarkList.Count)
end;

procedure TfmTinyHexer1Main.acBookmarkAddUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := True
end;

procedure TfmTinyHexer1Main.acBookmarkAddExecute(Sender: TObject);
var
  i: int64;
  s: string;
begin
  if HasCurrentHChild then
    with CurrentHEditor do
    begin
      i := Min(SelStart, SelEnd) + CurrentHChild.AbsoluteOffset;
      s := Number2String(i);
      if SelCount > 0 then
        s := s + ' - ' + Number2String(i + SelCount - 1);
      if ExtractScriptArg(s) or TextInputQuery(STR_QT_FAV, STR_Q_FAV, s) then
      begin
        FBookmarkList.Add(s, i, SelCount, InCharField);
        TAction(Sender).AddParameter(s);
        UpdateFavourites;
      end;
    end;
end;

procedure TfmTinyHexer1Main.acBookmarkEditExecute(Sender: TObject);
begin
  with TdlgEditBookmarks.Create(Application) do
  try
    SetBookmarks(FBookmarkList);
    if ShowModal = mrOK then
    begin
      GetBookmarks(FBookmarkList);
      UpdateFavourites;
    end;
  finally
    Free;
  end;
end;


procedure TfmTinyHexer1Main.LoadKeyboardMap;
var
  strMem: TMemoryStream;
begin
  strMem := TMemoryStream.Create;
  try
    LoadConfigData(self, strMem, STR_INI_KEYMAP);
    strMem.Position := 0;
    ReadKeyMap(strMem, FGlobalOpts.KeyMap);
  finally
    strMem.Free;
  end;
end;

procedure TfmTinyHexer1Main.SaveKeyboardMap;
var
  strMem: TMemoryStream;
begin
  strMem := TMemoryStream.Create;
  try
    WriteKeyMap(strMem, FGlobalOpts.KeyMap);
    strMem.Position := 0;
    SaveConfigData(self, strMem, STR_INI_KEYMAP);
  finally
    strMem.Free;
  end;
end;




procedure TfmTinyHexer1Main.EditorMapChar(Sender: TObject; var AChar: WideChar);
begin
  AChar := MapKey(FGlobalOpts.KeyMap, TTHHexEditorEx(Sender).InCharField, AChar);
end;

// the macro records the character the editor gets (after the key map), not the
// key typed
procedure TfmTinyHexer1Main.EditorDataChange(Sender: TObject; const APosition, ACount: Int64);
begin
  with TTHHexEditorEx(Sender).Parent as TfmChild do
    MacroDataChanged(Number, Caption, APosition, ACount);
end;

procedure TfmTinyHexer1Main.EditorTypedChar(Sender: TObject; const CharCode: Word);
begin
  if CharCode <> 8 then
  begin
    AddEditorMacroKey(CharCode);
    PostMessage(Handle, UM_KEYUPDATEMACROPOS, 0, 0);
  end;
end;

procedure TfmTinyHexer1Main.EditorKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key in [8]) and (Shift = []) then
  begin
    Key := Ord(MapKey(FGlobalOpts.KeyMap, TTHHexEditorEx(Sender).InCharField, WideChar(Key)));
    AddEditorMacroKey(Key);
    PostMessage(Handle, UM_KEYUPDATEMACROPOS, 0, 0);
  end
  // in insert mode it deletes with any shift key
  else if (Key = VK_BACK) and TTHHexEditorEx(Sender).InsertMode then
  begin
    AddEditorMacroKey(Key);
    PostMessage(Handle, UM_KEYUPDATEMACROPOS, 0, 0);
  end
  else if Key = VK_DELETE then
    PostMessage(Handle, UM_KEYUPDATEMACROPOS, Ord(not AddEditorDeleteKey(Shift)), 0);
end;


procedure TfmTinyHexer1Main.StopModules;
var
  i: Integer;
begin
  // the window lives on for a moment, the objects behind these do not
  for i := 0 to Pred(alMain.ActionCount) do
    if (alMain.Actions[i] is TModuleAction) or
      (alMain.Actions[i] is TModuleItemAction) then
    begin
      TAction(alMain.Actions[i]).OnUpdate := nil;
      TAction(alMain.Actions[i]).OnExecute := nil;
    end;
  Modules.Stop;
end;

procedure TfmTinyHexer1Main.Tell(AEvent: TModuleEvent; AEditor: TObject);
begin
  Modules.Tell(AEvent, AEditor as TCustomTHHexEditor);
end;

// the commands of the main menu in its order, for the shortcuts and the palette
function TfmTinyHexer1Main.MenuCommands: TMenuCommands;
var
  List: TMenuCommands;

  // a command may be in two menus
  function Find(A: TAction): Integer;
  begin
    for Result := 0 to High(List) do
      if List[Result].Action = A then
        Exit;
    Result := -1;
  end;

  procedure Recurse(Item: TMenuItem; const Menu: string; Shown: Boolean);
  var
    i: Integer;
    Path: string;
  begin
    Shown := Shown and Item.Visible;
    if Item.Action is TAction then
    begin
      i := Find(TAction(Item.Action));
      if i < 0 then
      begin
        i := Length(List);
        SetLength(List, i + 1);
        List[i].Action := TAction(Item.Action);
        List[i].Menu := Menu;
        List[i].Shown := False;
      end;
      List[i].Shown := List[i].Shown or Shown;
    end;
    Path := StripHotkey(Item.Caption);
    if Menu <> '' then
      Path := Menu + '/' + Path;
    for i := 0 to Item.Count - 1 do
      Recurse(Item.Items[i], Path, Shown);
  end;

var
  i: Integer;
begin
  List := nil;
  for i := 0 to MainMenu1.Items.Count - 1 do
    Recurse(MainMenu1.Items[i], '', True);
  Result := List;
end;

function TfmTinyHexer1Main.CreateHotKeyList: TStrings;
var
  C: TMenuCommand;
  p: PHotKeyRec;
begin
  Result := TStringList.Create;
  for C in MenuCommands do
    if not C.Action.NoShortcut then
    begin
      New(p);
      p^.a := C.Action;
      p^.s := C.Action.ShortCut;
      p^.Menu := C.Menu;
      p^.Command := StripHotkey(C.Action.Caption);
      Result.AddObject('', Pointer(p));
    end;
end;

{ the command palette }

function TfmTinyHexer1Main.PaletteItems: TPaletteItems;
var
  List: TPaletteItems;

  procedure Add(const Item: TPaletteItem);
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := Item;
  end;

  procedure AddAction(A: TAction; const Menu: string; InMenu: Boolean);
  var
    Item: TPaletteItem;
  begin
    // also gives the caption and the check mark of now
    A.Update;
    Item := Default(TPaletteItem);
    Item.Kind := pkCommand;
    Item.Name := StripHotkey(A.Caption);
    Item.Path := Menu;
    if A is TModuleItemAction then
      Item.Command := TModuleItemAction(A).Command
    else
      Item.Command := Copy(A.Name, 3, MaxInt);
    Item.Key := Item.Command;
    if Item.Key = '' then
      Item.Key := 'menu:' + Item.Name;
    Item.ShortCut := A.ShortCut;
    Item.CanChange := InMenu and not A.NoShortcut;
    Item.Enabled := A.Enabled;
    Item.Checked := A.Checked;
    Item.Target := A;
    Add(Item);
  end;

  procedure AddPages(Groups: TSettingsGroups; const Prefix: string);
  var
    P: TSettingsPageClass;
    Item: TPaletteItem;
  begin
    for P in SettingsPageClasses do
      if (P.Group in Groups) and P.Available then
      begin
        Item := Default(TPaletteItem);
        Item.Kind := pkPage;
        Item.Name := Prefix + P.Title;
        Item.Key := 'page:' + P.PageName;
        Item.Enabled := True;
        Item.Target := Pointer(P);
        Add(Item);
      end;
  end;

var
  C: TMenuCommand;
  Item: TPaletteItem;
  i: Integer;
begin
  List := nil;
  for C in MenuCommands do
    if C.Shown and C.Action.Visible and (C.Action <> acToolsCommandPalette) and
      not ((C.Action is TModuleItemAction) and TModuleItemAction(C.Action).IsContent) then
      AddAction(C.Action, C.Menu, True);
  AddAction(acFileOpenFolder, STR_PALETTE_TAB, False);
  AddAction(acFileCopyPath, STR_PALETTE_TAB, False);
  AddAction(acFileCopyName, STR_PALETTE_TAB, False);
  AddPages(PROGRAM_SETTINGS, STR_PALETTE_SETTINGS);
  AddPages(EDITOR_SETTINGS, STR_PALETTE_EDITOR);
  for i := 0 to tcWindows.Tabs.Count - 1 do
    if tcWindows.Tabs.Objects[i] is TForm then
    begin
      Item := Default(TPaletteItem);
      Item.Kind := pkFile;
      Item.Name := tcWindows.Tabs[i];
      Item.Path := TForm(tcWindows.Tabs.Objects[i]).Caption;
      if Item.Path = Item.Name then
        Item.Path := '';
      Item.Enabled := True;
      Item.Checked := tcWindows.Tabs.Objects[i] = CurrentHChild;
      Item.Target := tcWindows.Tabs.Objects[i];
      Add(Item);
    end;
  Result := List;
end;

const
  SECTION_PALETTE = 'Command palette';

function PaletteValue(const Workspace: string): string;
begin
  Result := 'Recent';
  if Workspace <> '' then
    Result := Result + ':' + Workspace;
end;

// A may be gone
function HasAction(List: TActionList; A: Pointer): Boolean;
var
  i: Integer;
begin
  for i := 0 to List.ActionCount - 1 do
    if Pointer(List.Actions[i]) = A then
      Exit(True);
  Result := False;
end;

procedure TfmTinyHexer1Main.LoadPaletteRecent;
begin
  // without settings it stays as long as the workspace
  if (FPaletteName <> FInstanceName) or not DEF_FORCENOSETTINGS then
    FPaletteRecent.Text := LoadConfigString(nil, PaletteValue(FInstanceName), '', SECTION_PALETTE);
  FPaletteName := FInstanceName;
end;

procedure TfmTinyHexer1Main.SavePaletteRecent;
begin
  SaveConfigString(nil, PaletteValue(FPaletteName), FPaletteRecent.Text, SECTION_PALETTE);
end;

procedure TfmTinyHexer1Main.acToolsCommandPaletteExecute(Sender: TObject);
var
  Items: TPaletteItems;
  Answer: TPaletteAnswer;
  Dlg: TdlgPalette;
  Place: TRect;
  i: Integer;
begin
  // those of a script are for this command only
  ClearScriptArgs;
  EnableMenuShortCuts(True);
  LoadPaletteRecent;
  Items := PaletteItems;
  Place := ClientRect;
  Place.TopLeft := ClientToScreen(Place.TopLeft);
  Place.BottomRight := ClientToScreen(Place.BottomRight);
  Dlg := TdlgPalette.CreatePalette(Items, FPaletteRecent);
  try
    Answer := Dlg.Execute(Place, i);
  finally
    Dlg.Free;
  end;
  case Answer of
    paRun:
      RunFromPalette(Items[i]);
    paShortcut:
      begin
        if not HasAction(alMain, Items[i].Target) then
          Exit;
        FGlobalOpts.ShowHotKey := TAction(Items[i].Target);
        try
          EditGlobalSettings(PAGE_SHORTCUTS);
        finally
          FGlobalOpts.ShowHotKey := nil;
        end;
      end;
  end;
end;

procedure TfmTinyHexer1Main.RunFromPalette(const Item: TPaletteItem);
var
  Page: TSettingsPageClass;
begin
  if Item.Key <> '' then
  begin
    PaletteRemember(FPaletteRecent, Item.Key);
    SavePaletteRecent;
  end;
  case Item.Kind of
    pkCommand:
      // a module may have made its menu anew meanwhile
      if HasAction(alMain, Item.Target) then
        with TAction(Item.Target) do
        begin
          Update;
          if Enabled then
            Execute;
        end;
    pkPage:
      begin
        Page := TSettingsPageClass(Item.Target);
        if Page.Group in EDITOR_SETTINGS then
          EditLook(Page.PageName)
        else
          EditGlobalSettings(Page.PageName);
      end;
    pkFile:
      ShowWindowOfTab(tcWindows.Tabs.IndexOfObject(TObject(Item.Target)));
  end;
end;

procedure TfmTinyHexer1Main.TakeHotKeys(List: TStrings);
var
  i: Integer;
begin
  for i := 0 to List.Count - 1 do
    with PHotKeyRec(List.Objects[i])^ do
    begin
      a.ShortCut := s;
      StoreShortcut(a);
    end;
end;

procedure TfmTinyHexer1Main.FreeHotKeyList(var sl: TStrings);
var
  i: integer;
begin
  for i := 0 to sl.Count - 1 do
    Dispose(PHotKeyRec(sl.Objects[i]));
  sl.Free;
end;

procedure TfmTinyHexer1Main.LoadShortCuts;
var
  i: integer;
begin
  LoadToolbar;
  with alMain do
    for i := 0 to Pred(ActionCount) do
      if Actions[i] is TAction then
      begin
        if TAction(Actions[i]).NoShortcut then
          Continue;
        with TAction(Actions[i]) do
        begin
          if not DefaultKnown then
            DefaultShortCut := ShortCut;
          DefaultKnown := True;
          ShortCut := LoadConfigInt(self, Copy(Name, 3, MaxInt),
            ShortCut, STR_INI_SHORTCUTS);
        end;
      end;
  FShortCutsLoaded := True;
  SuggestShortCuts;
end;

{ the shortcuts the entries of the modules ask for: not in place of a choice of
  the user, and not if another command has it }
procedure TfmTinyHexer1Main.SuggestShortCuts;

  function Current(A: TAction): TShortCut;
  var
    i: Integer;
  begin
    // it may be switched off for the moment
    i := FShortcutStorage.IndexOfAction(A);
    if i >= 0 then
      Result := FShortcutStorage.Items[i]^.s
    else
      Result := A.ShortCut;
  end;

  function IsFree(Key: TShortCut; Except_: TAction): Boolean;
  var
    i: Integer;
  begin
    for i := 0 to alMain.ActionCount - 1 do
      if (alMain.Actions[i] is TAction) and (alMain.Actions[i] <> Except_) and
        (Current(TAction(alMain.Actions[i])) = Key) then
        Exit(False);
    Result := True;
  end;

var
  i: Integer;
  A: TModuleItemAction;
begin
  if not FShortCutsLoaded then
    Exit;
  for i := 0 to alMain.ActionCount - 1 do
    if alMain.Actions[i] is TModuleItemAction then
    begin
      A := TModuleItemAction(alMain.Actions[i]);
      if (A.Suggested = 0) or A.NoShortcut then
        Continue;
      if IsFree(A.Suggested, A) then
        A.DefaultShortCut := A.Suggested
      else
      begin
        A.DefaultShortCut := 0;
        Log(llWarn, 'Module', Format(STR_SHORTCUT_TAKEN,
          [ShortCutToTextRaw(A.Suggested), A.Caption]));
      end;
      if LoadConfigInt(Self, Copy(A.Name, 3, MaxInt), -1, STR_INI_SHORTCUTS) = -1 then
        A.ShortCut := A.DefaultShortCut;
      // once: a later choice of the user is not in the settings yet
      A.Suggested := 0;
    end;
end;

procedure TfmTinyHexer1Main.SaveShortCuts;
var
  i: integer;
begin
  SaveToolbar;
  EnableMenuShortcuts(True);
  with alMain do
    for i := 0 to Pred(ActionCount) do
      if Actions[i] is TAction then
      begin
        if TAction(Actions[i]).NoShortcut then
          Continue;
        if Actions[i] is TModuleItemAction then
        begin
          KeepShortcut(TAction(Actions[i]));
          Continue;
        end;
        with TAction(Actions[i]) do
            SaveConfigInt(self, Copy(Name, 3, MaxInt), ShortCut,
              STR_INI_SHORTCUTS);
      end;
end;

procedure TfmTinyHexer1Main.acEditSelectUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHEditor.DataSize > 0
end;

procedure TfmTinyHexer1Main.acEditSelectExecute(Sender: TObject);
var
  i,
    j,
    LIntBase, LIntSize, LIntStart, LIntEnd: Int64;
  ti,
    tj: TPositionType;

  S1,
    S2: string;
  b: boolean;
begin
  if HasCurrentHChild then
    with CurrentHEditor do
    begin
      b := ExtractScriptArg(S1) and ExtractScriptArg(S2);
      with TdlgSelect.Create(Application) do
      try
        edCSelStart.Text := Number2String(Min(SelStart,
          SelEnd));
        edCSelEnd.Text := '+' + Number2String(SelCount);
        if b or (ShowModal = mrOK) then
        begin
          if not b then
          begin
            S1 := edCSelStart.Text;
            S2 := edCSelEnd.Text;
          end;
          GetPositionAndType64(S1, i, ti);
          GetPositionAndType64(S2, j, tj);
          LIntBase := CurrentHChild.AbsoluteOffset;
          LIntSize := DataSize;
          case ti of
            ptPlus: CurrentHChild.GotoPosition(i, soFromCurrent);
            ptMinus: CurrentHChild.GotoPosition(-i, soFromCurrent);
            ptFromEnd: CurrentHChild.GotoPosition(-i, soFromEnd);
          else
            CurrentHChild.GotoPosition(i, soFromBeginning)
          end;
          if CurrentHChild.IsDisk then
          begin
            // both positions are meant for the sectors loaded before
            LIntStart := CurrentHChild.AbsolutePosition;
            LIntEnd := LIntStart;
            case tj of
              ptPlus: if j <> 0 then
                  LIntEnd := LIntStart + j - 1;
              ptMinus: if j <> 0 then
                  LIntEnd := LIntStart - j + 1;
              ptFromEnd: LIntEnd := LIntBase + LIntSize - (j + 1);
            else
              LIntEnd := LIntBase + j;
            end;
            if ((tj in [ptPlus, ptMinus]) and (j = 0)) then
              // only the position
            else if CurrentHChild.ShowRange(Min(LIntStart, LIntEnd),
              Abs(LIntEnd - LIntStart) + 1) then
            begin
              SelStart := LIntStart - CurrentHChild.AbsoluteOffset;
              SelEnd := LIntEnd - CurrentHChild.AbsoluteOffset;
            end
            else
              // not in one view: the message of the editor
              SelEnd := LIntEnd - CurrentHChild.AbsoluteOffset;
          end
          else
          case tj of
            ptPlus: if j <> 0 then
                SelEnd := SelStart + j - 1;
            ptMinus: if j <> 0 then
                SelEnd := SelStart - j + 1;
            ptFromEnd: SelEnd := DataSize - (j + 1);
          else
            SelEnd := j;
          end;
          if ti = ptAbsolute then
            TAction(Sender).AddParameter(i)
          else
            TAction(Sender).AddParameter(S1);
          if tj = ptAbsolute then
            TAction(Sender).AddParameter(j)
          else
            TAction(Sender).AddParameter(S2);
        end;
      finally
        Free;
      end;
    end;
end;

procedure TfmTinyHexer1Main.acEditGotoUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHEditor.DataSize > 0
end;

function TfmTinyHexer1Main._NotifyLink(const Kind: TLinkNotify; const Value):
  integer;

  procedure RemoveSyncView(f: TfmChild);
  var
    i: integer;
  begin
    if Assigned(f) then
    begin
      f.DisableSyncView;
      for i := 0 to Pred(EditorChildCount) do
        with EditorChildren(i) do
          if IsSyncView(f) then
            DisableSyncView;
    end;
  end;

var
  cr: TCursor;
  tw: Integer;
begin
  Result := integer(True);
  case Kind of
    lnQueryCanClose: Result := integer(CheckCanClose(TfmChild(Value).Editor));
    lnFormShown:
      if ToolWindowOf(TObject(Value), tw) then
        FTools[tw].Action.Checked := TForm(Value).Visible;
    lnUpdateCat: UpdateActionCategory(PChar(@Value));
    lnFocusEditor:
      begin
        SetFocus;
        if HasCurrentHChild then
          CurrentHEditor.SetFocus;
      end;
    lnRepaintEditor: if HasCurrentHChild then
        CurrentHEditor.Invalidate;
    lnMDIIconChanged:
      begin
        TfmChild(Value).Perform(WM_MDIREFRESHMENU, 0, 0);
        DrawMenuBar(Handle);
        UpdateWindowTaskBar(TfmChild(Value), Kind);
      end;
    lnMDITitleChanged:
      begin
        UpdateWindowTaskBar(TfmChild(Value), Kind);
      end;
    lnMDIClosing:
      begin
        cr := Screen_WaitCursor;
        try
          if not GlobalAppClosing then
          begin
            SaveEditorSettings(TfmChild(Value));
            RemoveSyncView(TfmChild(Value));
            with TfmChild(Value).Editor do
            begin
              PopupMenu := nil;
              OffsetPopupMenu := nil;

              OnChange := nil;
              OnGetColor := nil;
              OnInvalidKey := nil;
              OnMapChar := nil;
              OnTypedChar := nil;
              OnDataChange := nil;
              TfmChild(Value).OnEditorKeyDown := nil;
              OnProgress := nil;
              OnSelectionChanged := nil;
              OnTopLeftChanged := nil;
              OnInvalidKeyUD := nil;
            end;
            UpdateStatusBar;
            UpdateWindowTaskBar(TfmChild(Value), Kind);
          end;
          Tell(meEditorClose, TfmChild(Value).Editor);
        finally
          Screen.Cursor := cr;
        end;
      end;
    lnMDIActivated:
      begin
        if TObject(Value) is TfmChild then
        begin
          Tell(meEditorActivated, TfmChild(Value).Editor);
          UpdateFindReplaceDialog;
          UpdateWindowTaskBar(TfmChild(Value), Kind);
        end;
        UpdateStatusBar(True);
      end;
    lnMDIFocused:
      begin
        EnableMenuShortcuts(True);
        UpdateStatusBar(True);
      end;
    lnNonModalActivated: EnableMenuShortcuts(False);
    lnFileChanged:
      begin
        if TObject(Value) is TfmChild then
        begin
          ChildFileChanged(TfmChild(Value));
        end;
      end;
  end;
end;

type
  TToolButton = class(comctrls.TToolButton);

// the lcl draws disabled tool buttons with the normal icons; the line icons
// look the same then. so the tool bar gets faded copies
procedure TfmTinyHexer1Main.RebuildDisabledImages;
begin
  if ilDisabled = nil then
    ilDisabled := TImageList.Create(Self);
  MakeDisabledImages(ilMain, ilDisabled);
  ToolBar1.DisabledImages := ilDisabled;
end;

procedure TfmTinyHexer1Main.LoadToolbar;
var
  sl: TStrings;
  i: integer;
  c: TComponent;
  b: TToolButton;
  bVis: boolean;

  { the lcl orders the buttons by their position: a new one goes behind the
    last, not to the front at Left 0 }
  procedure AppendButton(B: TToolButton);
  var
    Last: TControl;
  begin
    with ToolBar1 do
      if ButtonCount > 0 then
      begin
        Last := Buttons[Pred(ButtonCount)];
        B.Left := Last.Left + Last.Width;
      end;
    B.SetToolBar(ToolBar1);
  end;

begin
  RebuildDisabledImages;
  sl := TStringList.Create;
  bVis := False;
  try
    sl.Text := LoadConfigString(self, STR_INI_TB, STR_DEF_TB);
    with ToolBar1 do
      if ButtonCount > 0 then
        for i := Pred(ButtonCount) downto 0 do
          Buttons[i].Free;
    if sl.Count > 0 then
      for i := 0 to Pred(sl.Count) do
      begin
        if sl[i] <> '' then
        begin
          if sl[i][1] = '#' then
          begin
            // of a module
            b := TToolButton.Create(ToolBar1);
            c := FindComponent('ac' + Copy(sl[i], 2, MaxInt));
            if Assigned(c) then
              if not (c is TModuleItemAction) then
                c := nil;
            b.Action := c as TAction;
            b.Name := 'tbb' + Copy(sl[i], 2, MaxInt);
            AppendButton(b);
            b.Visible := Assigned(c) and (TAction(b.Action).ImageIndex <> -1);
            if b.Visible then
              bVis := True;
          end
          else
          begin
            c := FindComponent(sl[i]);
            if (c <> nil) and (c is TAction) and (TAction(c).Imageindex > -1)
              then
            begin
              b := TToolButton.Create(ToolBar1);
              b.Action := TAction(c);
              b.Name := 'tbb' + Copy(sl[i], 3, MaxInt);
              AppendButton(b);
              bVis := True;
            end
          end
        end
        else
        begin
          b := TToolButton.Create(ToolBar1);
          b.Style := tbsSeparator;
          AppendButton(b);
          b.Width := 8;
        end;
      end;
  finally
    sl.Free;
  end;
  FToolBarHasButtons := bVis;
  UpdateToolBarVisible;
end;


// how a button is stored; the items of the modules come and go
function ToolBarLine(Action: TBasicAction): string;
begin
  if Action is TModuleItemAction then
    Result := '#' + Copy(Action.Name, 3, MaxInt)
  else
    Result := Action.Name;
end;

function TfmTinyHexer1Main.ToolBarLines: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to ToolBar1.ButtonCount - 1 do
    with ToolBar1.Buttons[i] do
    begin
      if Action <> nil then
        Result := Result + ToolBarLine(Action)
      else if not (Style in [tbsSeparator, tbsDivider]) then
        Result := Result + '#' + Copy(Name, 4, MaxInt); // its item is not there now
      Result := Result + LineEnding;
    end;
end;

procedure TfmTinyHexer1Main.SaveToolbar;
begin
  SaveConfigString(self, STR_INI_TB, ToolBarLines);
end;

procedure TfmTinyHexer1Main.TakeToolBar(const Lines: string);
begin
  SaveConfigString(self, STR_INI_TB, Lines);
  LoadToolBar;
end;

// what can be on the tool bar
function TfmTinyHexer1Main.CreateToolBarActions: TStrings;
var
  i: Integer;
begin
  Result := TStringList.Create;
  for i := 0 to alMain.ActionCount - 1 do
    with alMain.Actions[i] as TAction do
      if (ImageIndex > -1) and Visible and not NoShortcut and (Name <> '') then
        Result.AddObject(ToolBarLine(alMain.Actions[i]), alMain.Actions[i]);
end;


procedure McpDropStatus(const FileName: string);
begin
  OwnDelete(SettingsDir + FileName);
end;

{ the file the bridge thmcp.exe reads: port and key of the running server,
  next to the settings; gone while no server runs }
procedure TfmTinyHexer1Main.McpWriteStatus;
var
  Me: TMcpInstance;
begin
  if SettingsDir = '' then
    Exit;
  try
    Me.Pid := GetCurrentProcessId;
    if Assigned(FMcp) and FMcp.Running then
    begin
      Me.Port := FMcp.Port;
      Me.Token := FMcp.Token;
      Me.Number := INSTANCE_NUMBER;
      Me.Name := FInstanceName;
      // in one step, so the bridge never reads half a file
      WriteFileAtomic(SettingsDir + McpStatusFile(Me.Pid), McpStatusJson(Me));
    end
    else
      McpDropStatus(McpStatusFile(Me.Pid));
  except
    // the server runs without the bridge
  end;
end;

// what an instance left behind that did not end properly
procedure McpCleanUp;
var
  L: TStringList;
  Other: TMcpInstance;
  s: string;
begin
  if SettingsDir = '' then
    Exit;
  try
    // files of the program, as reading and deleting them below
    L := OwnList(SettingsDir + MCP_STATUS_MASK);
    try
      for s in L do
      begin
        McpParseStatus(ReadTextFileUtf8(SettingsDir + s), Other);
        if (Other.Port = 0) or (McpPortOwner(Other.Port) <> Other.Pid) then
          McpDropStatus(s);
      end;
    finally
      L.Free;
    end;
  except
    // not readable now: the bridge does not take it either
  end;
end;

procedure TfmTinyHexer1Main.UMMcpApply(var Msg: TMessage);
begin
  McpApply;
end;

procedure TfmTinyHexer1Main.DialogWaits(const Text: string);
begin
  if Assigned(FMcp) then
    FMcp.DialogWaits(Text);
end;

procedure TfmTinyHexer1Main.McpApply;
var
  Port: Integer;
  Token: string;

  function OtherHasPort: Boolean;
  var
    Pid: Cardinal;
  begin
    Pid := McpPortOwner(Port);
    Result := (Pid <> GetCurrentProcessId) and McpIsTinyHexer(Pid);
  end;

begin
  // while a tool of the server itself waits for the program: the server
  // can be stopped only after this call has been answered
  if Assigned(FMcp) and FMcp.InRequest then
  begin
    PostMessage(Handle, UM_MCPAPPLY, 0, 0);
    Exit;
  end;
  FMcpError := '';
  ToolsOn.Names := LoadConfigString(self, MCP_KEY_SCRIPTS, '');
  // an instance with administrator rights would let every program of the user that has the
  // key read and write as administrator
  if IsElevated and (LoadConfigInt(self, MCP_KEY_ENABLED, 0) <> 0) then
    FMcpError := 'not available while Tiny Hexer runs as administrator';
  if (FMcpError <> '') or (LoadConfigInt(self, MCP_KEY_ENABLED, 0) = 0) then
  begin
    FreeAndNil(FMcp);
    McpWriteStatus;
    Exit;
  end;
  Port := LoadConfigInt(self, MCP_KEY_PORT, MCP_DEFAULT_PORT);
  Token := LoadConfigString(self, MCP_KEY_TOKEN, '');
  if Token = '' then
  begin
    Token := McpNewToken;
    SaveConfigString(self, MCP_KEY_TOKEN, Token);
  end;
  if Assigned(FMcp) and FMcp.Running and (FMcpPort = Port) and (FMcp.Token = Token) then
    Exit;
  McpCleanUp;
  FMcpPort := Port;
  if FMcp = nil then
    FMcp := TMcpServer.Create(TTHMcpTools.Create);
  // the first instance has the port of the settings, each other one a free one
  if (OtherHasPort or not FMcp.Start(Port, Token)) and
    not (OtherHasPort and FMcp.Start(0, Token)) then
  begin
    FMcpError := FMcp.LastError;
    FreeAndNil(FMcp);
  end;
  McpWriteStatus;
end;

function TfmTinyHexer1Main.McpOptions: TMcpOptions;
begin
  Result.Enabled := LoadConfigInt(self, MCP_KEY_ENABLED, 0) <> 0;
  Result.Port := LoadConfigInt(self, MCP_KEY_PORT, MCP_DEFAULT_PORT);
  Result.Token := LoadConfigString(self, MCP_KEY_TOKEN, '');
  Result.Scripts.Names := LoadConfigString(self, MCP_KEY_SCRIPTS, '');
  if Assigned(FMcp) and FMcp.Running then
  begin
    Result.Status := Format('Running: http://127.0.0.1:%d%s', [FMcp.Port, MCP_PATH]);
    if FMcp.Port <> FMcpPort then
      Result.Status := Result.Status + Format(' (another Tiny Hexer has port %d)', [FMcpPort]);
  end
  else if FMcpError <> '' then
    Result.Status := 'Not running: ' + FMcpError
  else
    Result.Status := 'Not running.';
end;

procedure TfmTinyHexer1Main.TakeMcp(const Value: TMcpOptions);
begin
  SaveConfigInt(self, MCP_KEY_ENABLED, Ord(Value.Enabled));
  SaveConfigInt(self, MCP_KEY_PORT, Value.Port);
  SaveConfigString(self, MCP_KEY_TOKEN, Value.Token);
  SaveConfigString(self, MCP_KEY_SCRIPTS, Value.Scripts.Names);
  McpApply;
  if Value.Enabled and (FMcpError <> '') then
    MsgDlg(mdError, 'The MCP server could not be started: ' + FMcpError, 0);
end;

{ the lcl tool bar draws a themed (rebar) background; the design wants it flat
  in the colour of the bar }
procedure TfmTinyHexer1Main.ToolBar1Paint(Sender: TObject);
begin
  ToolBar1.Canvas.Brush.Color := ToolBar1.Color;
  ToolBar1.Canvas.FillRect(ToolBar1.ClientRect);
end;

procedure TfmTinyHexer1Main.ToolBar1DblClick(Sender: TObject);
begin
  EditGlobalSettings(PAGE_TOOLBAR);
end;

procedure TfmTinyHexer1Main.acCompareShowDiffsUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
  begin
    with TAction(Sender) do
    begin
      Checked := CurrentHChild.HighlightDifferences;
      Enabled := CurrentHChild.HasDiffBits;
      if not Enabled then
        Checked := False;
    end;
  end
end;

procedure TfmTinyHexer1Main.acCompareShowDiffsExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHChild.HighlightDifferences := CheckParamBoolScriptArg(Sender,
      not CurrentHChild.HighlightDifferences);
end;

procedure TfmTinyHexer1Main.acCompareCompareFileUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := DataSize > 0
end;

procedure TfmTinyHexer1Main.acCompareCompareSelFileUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := SelCount > 0
end;

procedure TfmTinyHexer1Main.acCompareResetUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHChild.HasDiffBits
end;

procedure TfmTinyHexer1Main.acCompareResetExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    CurrentHChild.HasDiffBits := False;
  acCompareShowDiffs.Update;
end;

procedure TfmTinyHexer1Main.acCompareCompareFileExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      DoCompare(Sender, 0, DataSize);
end;

procedure TfmTinyHexer1Main.acCompareCompareSelFileExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      DoCompare(Sender, Min(SelStart, SelEnd), SelCount);
end;

procedure TfmTinyHexer1Main.acComparePreviousUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHChild.HasDiffBits
end;

procedure TfmTinyHexer1Main.acCompareNextUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHChild.HasDiffBits
end;

procedure TfmTinyHexer1Main.acCompareNextExecute(Sender: TObject);
var
  i, j, Count: Int64;
begin
  if HasCurrentHChild then
    with CurrentHEditor do
    begin
      // calculate the next block
      i := GetCursorPos;
      with CurrentHChild.GetDiff do
      begin
        // the data may be shorter than at the comparison
        Count := Min(Size, DataSize);
        while (Count > i) and (Bits[i]) do
          Inc(i);

        while (Count > i) and (not Bits[i]) do
          Inc(i);

        if Count <= i then
          raise Exception.CreateHelp(STR_MSG_NO_NEXT_DIFF, IDH_2005)
        else
        begin
          j := i;
          while (Count > j) and (Bits[j]) do
            Inc(j);
          SelStart := Max(j - 1, i);
          SelEnd := Min(j - 1, i);
        end;
      end;
    end;
end;

procedure TfmTinyHexer1Main.acComparePreviousExecute(Sender: TObject);
var
  i, j: Int64;
begin
  if HasCurrentHChild then
    with CurrentHEditor do
    begin
      // calculate the previous block
      i := GetCursorPos;
      with CurrentHChild.GetDiff do
      begin
        if i >= Size then
          i := Pred(Size)
        else
          while (i >= 0) and (Bits[i]) do
            Dec(i);

        while (i >= 0) and (not Bits[i]) do
          Dec(i);

        if (i < 0) then
          raise Exception.CreateHelp(STR_MSG_NO_PREV_DIFF, IDH_2006)
        else
        begin
          j := i;
          while (j >= 0) and (Bits[j]) do
            Dec(j);
          SelStart := Min(j + 1, i);
          SelEnd := Max(j + 1, i);
        end;
      end;
    end;
end;

function TfmTinyHexer1Main.AddPngResource(AInst: THandle; const ARes: string): Integer;
var
  rs: TResourceStream;
  png: TPortableNetworkGraphic;
begin
  Result := -1;
  try
    rs := TResourceStream.Create(AInst, ThemedResName(AInst, ARes), RT_RCDATA);
    png := TPortableNetworkGraphic.Create;
    try
      png.LoadFromStream(rs);
      Result := ilMain.Add(png, nil);
    finally
      png.Free;
      rs.Free;
    end;
  except
    Result := -1;
  end;
end;

procedure TfmTinyHexer1Main.LoadImages(const SRes: string);
var
  png: TPortableNetworkGraphic;
  rs: TResourceStream;
begin
  // the strip with the line icons (tools/iconbuild.py), with alpha
  FImageRes := SRes;
  rs := TResourceStream.Create(HInstance, ThemedResName(HInstance, SRes + '_PNG'), RT_RCDATA);
  png := TPortableNetworkGraphic.Create;
  try
    png.LoadFromStream(rs);
    ilMain.Clear;
    ilMain.AddSliced(png, png.Width div ilMain.Width, 1);
  finally
    png.Free;
    rs.Free;
  end;
end;

var
  _NextUntitled: integer = 1;

function TfmTinyHexer1Main.NewEditorWindow(const SFile: string;
  const ForceReadOnly: Boolean): TTHHexEditorEx;

  function NextUntitled: Integer;
  begin
    Result := _NextUntitled;
    Inc(_NextUntitled);
  end;

begin
  if (sFile <> '') and (not FileOrADSExists(sFile)) then
    raise EFOpenError.CreateFmt(STR_ERR_FILENOTFOUND, [SFile]);

  with TfmChild.Create(Application) do
  begin
    // delphi shows the child via Visible = True in the dfm; see TfmChild.CreateWnd
    RestoreDefaultBounds;
    // the colours of the design before the window is shown: a large file
    // paints (progress) before the editor's properties are set below, in the
    // default colours (white)
    Editor.PropertiesAsString := ThemeColors;
    // shown normal first, then maximized by the mdi client: with WindowState
    // wsMaximized before Show windows maximized the window, but the lcl then
    // put the normal bounds on it again (maximized flag, normal size)
    WindowState := wsNormal;
    Show;
    if FGlobalOpts.MaximizeNewChildren then
      SendMessage(Self.ClientHandle, WM_MDIMAXIMIZE, Handle, 0);
    Result := Editor;
    AssignGlobalOptionsTo(Result);
    Editor.InsertMode := FGlobalOpts.InitialInsertMode;
    if SFile <> '' then
    begin
      Result.OnProgress := EditorProgress;
      try
        Result.LoadFromFile(sFile);
        IconHandle := GetFileIconHandle(sFile);
      except
        Close;
        raise;
      end;
    end
    else
      Result.CreateEmptyFile(Format(STR_UNTITLED, [NextUntitled]));
    with Result do
    begin
      if ForceReadOnly then
        ReadOnlyFile := True;
      // fpc finds the protected Caption of the editor in this with block
      TfmChild(Result.Owner).Caption := Filename;
      Properties := ThemedProps(FEditor_PropertiesAsString);

      PopupMenu := pmHexer;
      OffsetPopupMenu := pmHexOffset;

      OnChange := EditorChange;
      OnGetColor := EditorGetColor;
      OnInvalidKey := EditorInvalidKey;
      OnInvalidKeyUD := EditorInvalidKeyUD;
      OnMapChar := Self.EditorMapChar;
      OnTypedChar := Self.EditorTypedChar;
      OnDataChange := Self.EditorDataChange;
      OnEditorKeyDown := self.EditorKeyDown;
      OnProgress := EditorProgress;
      OnSelectionChanged := self.EditorSelectionChanged;
      OnTopLeftChanged := self.EditorTopLeftChanged;
      UpdateGetOffsetText;
    end;
  end;
  UpdateStatusBar(True);
end;

procedure TfmTinyHexer1Main.EditorOptionsChanged(sOpts: string = '');
var
  i: integer;
  cr: TCursor;
begin
  cr := Screen_WaitCursor;
  try
    if sOpts = '' then
      sOpts := FEditor_PropertiesAsString;
    if EditorChildCount > 0 then
      for i := 0 to Pred(EditorChildCount) do
        EditorChildren(i).Properties := EditorReplaceColors(sOpts,
          ChildColors(EditorChildren(i)));
    SaveSettings;
  finally
    Screen.Cursor := cr;
  end;
end;

procedure TfmTinyHexer1Main.GlobalOptionsChanged;
var
  i: integer;
  cr: TCursor;
begin
  NotifyOfDialogs := FGlobalOpts.NotifyOfDialogs;
  if ShortFloats <> FGlobalOpts.ShortFloats then
  begin
    ShortFloats := FGlobalOpts.ShortFloats;
    Tell(meNumberFormat);
    if fmEditValueVisible then
      fmEditValue.UpdateData(True);
  end;
  cr := Screen_WaitCursor;
  try
    TH_UNDOAFTERSAVE := FGlobalOpts.UndoAfterSave;
    if EditorChildCount > 0 then
      for i := 0 to Pred(EditorChildCount) do
        AssignGlobalOptionsTo(EditorChildren(i).Editor);
    SaveSettings;
  finally
    Screen.Cursor := cr;
  end;
end;

procedure TfmTinyHexer1Main.AssignGlobalOptionsTo(E: TTHHexEditorEx);
var
  s: string;
begin
  with FGlobalOpts do
  begin
    E.OleDragDrop := OLEDragAndDrop;
    E.MaxUndo := MaxUndoBuffer;
    E.HexLowerCase := HexLowerChars;

    E.CreateBackup := CreateBackups;
    s := BackupFileExt;
    if Copy(s, 1, 1) <> '.' then
      s := '.' + s;
    E.BackupExtension := s;

    E.ClipboardAsHexText := ClipBoardTextIsHex;
    E.FlushClipboardAtShutDown := ClipboardIsPersistent;

    E.MaskChar := EscapeChar;
    E.MaskedChars := EscapedChars;
    E.ZoomOnWheel := ZoomOnWheel;
  end;
end;

procedure TfmTinyHexer1Main.acWindowTileHExecute(Sender: TObject);
begin
  // the lcl knows no TileMode, its Tile always tiles horizontally
  SendMessage(ClientHandle, WM_MDITILE, MDITILE_HORIZONTAL, 0);
end;

procedure TfmTinyHexer1Main.acWindowTileVExecute(Sender: TObject);
begin
  SendMessage(ClientHandle, WM_MDITILE, MDITILE_VERTICAL, 0);
end;

procedure TfmTinyHexer1Main.acWindowCascadeExecute(Sender: TObject);
begin
  Cascade;
end;

procedure TfmTinyHexer1Main.acWindowCascadeUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := EditorChildCount > 0;
end;

procedure TfmTinyHexer1Main.acWindowTileVUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := EditorChildCount > 0;
end;

procedure TfmTinyHexer1Main.acWindowTileHUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := EditorChildCount > 0;
end;

procedure TfmTinyHexer1Main.FormClose(Sender: TObject; var Action:
  TCloseAction);
begin
  GlobalAppClosing := True;
  AllowDropFiles := False;
  // a failed save must not keep the program from closing
  try
    SaveSettings;
  except
    on E: Exception do
      MsgDlg(mdError, Format(STR_SETTINGS_SAVE_FAILED, [SettingsDir + 'settings.json', E.Message]), 0);
  end;
  // force the structure viewer to cancel
  if TfmStructView.IsMade then
    fmStructView.Cancel;
  if FRunScripts then
    Tell(meEnding);
  Tell(meClosing)
end;

function TfmTinyHexer1Main.CheckIsFileOpen(const FName: string; out IsOpen:
  Boolean):
  Boolean;
var
  j: integer;
  fm: TfmChild;
begin
  Result := True;
  IsOpen := False;
  fm := FindChild(FName, False);
  if Assigned(fm) and fm.Editor.HasFile then
  begin
    if FOpenAnswer = ANSWER_COPY then
      j := mrYes
    else if FOpenAnswer = ANSWER_SWITCH then
      j := mrNo
    else
      j := MsgDlg(mdWarningYNC, Format(STR_MSG_ALREADY_OPEN, [FName]),
        IDH_2007);
    if j = mrCancel then
      Abort;
    Result := j = mrYes;
    if not Result then
    begin
      fm.BringToFront;
      CommandShowsWindow(fm);
    end
    else
      IsOpen := True;
  end;
end;

procedure TfmTinyHexer1Main.acFileCloseUpdate(Sender: TObject);
begin
  acFileClose.Enabled := EditorChildCount > 0;
end;

procedure TfmTinyHexer1Main.acFileCloseExecute(Sender: TObject);
var
  s: string;
  fm: TFmChild;
begin
  s := '';
  if ScriptArgGiven then
  begin
    ExtractScriptArg(s);
    fm := FindChild(s, False);
    if fm = nil then
      raise Exception.CreateFmt(STR_ERR_SCRIPT_WINDOW, [s]);
  end
  else
  begin
    // the place of the name may be empty, with an answer behind it
    ExtractScriptArg(s);
    fm := CurrentHChild;
  end;
  CloseAnswerBegin(Sender);
  try
    fm.Close;
  finally
    CloseAnswerEnd;
  end;
  Process_Messages;
end;

procedure TfmTinyHexer1Main.acFileCloseAllUpdate(Sender: TObject);
begin
  acFileCloseAll.Enabled := EditorChildCount > 0;
end;

procedure TfmTinyHexer1Main.acFileCloseAllExecute(Sender: TObject);
var
  i, n: integer;
begin
  CloseAnswerBegin(Sender);
  n := EditorChildCount;
  MacroCloseBegin;
  try
    for i := Pred(EditorChildCount) downto 0 do
      EditorChildren(i).Close;
    MacroCloseEnd('FileCloseAll', n);
  finally
    CloseAnswerEnd;
  end;
  // they are gone only after that, a script may go on with others
  Process_Messages;
end;

// the windows of the "close multiple" commands, in the order of the window bar
// (left/right need the bar; without it, all editor windows in mdi order)
procedure TfmTinyHexer1Main.acFileCloseMultipleUpdate(Sender: TObject);
var
  i, cur: integer;
begin
  if (Sender = acFileCloseAllLeft) or (Sender = acFileCloseAllRight) then
  begin
    cur := -1;
    if FWindowBar and tcWindows.Visible then
      cur := tcWindows.TabIndex;
    if Sender = acFileCloseAllLeft then
      TAction(Sender).Enabled := cur > 0
    else
      TAction(Sender).Enabled := (cur >= 0) and (cur < tcWindows.Tabs.Count - 1);
  end
  else
  begin
    i := EditorChildCount;
    if Sender = acFileCloseAllButActive then
      TAction(Sender).Enabled := i > 1
    else
      TAction(Sender).Enabled := i > 0;
  end;
end;

procedure TfmTinyHexer1Main.acFileCloseMultipleExecute(Sender: TObject);
var
  l: TList;
  i, cur: integer;
  f: TfmChild;
  act: TForm;
begin
  if Sender <> acFileCloseAllUnchanged then
    CloseAnswerBegin(Sender);
  l := TList.Create;
  try
    act := CurrentHChild;
    if (Sender = acFileCloseAllLeft) or (Sender = acFileCloseAllRight) then
    begin
      cur := tcWindows.TabIndex;
      for i := 0 to tcWindows.Tabs.Count - 1 do
        if ((Sender = acFileCloseAllLeft) and (i < cur)) or
          ((Sender = acFileCloseAllRight) and (i > cur)) then
          l.Add(tcWindows.Tabs.Objects[i]);
    end
    else
      for i := 0 to EditorChildCount - 1 do
      begin
        f := EditorChildren(i);
        if ((Sender = acFileCloseAllButActive) and (f <> act)) or
          ((Sender = acFileCloseAllButPinned) and (not f.Pinned)) or
          ((Sender = acFileCloseAllUnchanged) and (not f.Editor.Modified)) then
          l.Add(f);
      end;
    MacroCloseBegin;
    // a window may have closed others meanwhile (or the user cancelled)
    for i := l.Count - 1 downto 0 do
      for cur := 0 to EditorChildCount - 1 do
        if EditorChildren(cur) = TfmChild(l[i]) then
        begin
          TfmChild(l[i]).Close;
          Break;
        end;
    MacroCloseEnd(Copy(TAction(Sender).Name, 3, MaxInt), l.Count);
  finally
    l.Free;
    CloseAnswerEnd;
  end;
  Process_Messages;
end;

// close button of a tab: closed after the click, outside the tab control
procedure TfmTinyHexer1Main.tcWindowsCloseTab(Sender: TObject; TabIndex: Integer);
begin
  if (TabIndex >= 0) and (TabIndex < tcWindows.Tabs.Count) then
    Application.QueueAsyncCall(CloseTabAsync, PtrInt(tcWindows.Tabs.Objects[TabIndex]));
end;

procedure TfmTinyHexer1Main.CloseTabAsync(Data: PtrInt);
var
  f: TObject;
begin
  f := TObject(Data);
  if (tcWindows.Tabs.IndexOfObject(f) >= 0) and (f is TfmChild) then
    TfmChild(f).Close;
end;

function TfmTinyHexer1Main.tcWindowsIsPinned(TabIndex: Integer): Boolean;
begin
  Result := (TabIndex >= 0) and (TabIndex < tcWindows.Tabs.Count) and
    (tcWindows.Tabs.Objects[TabIndex] is TfmChild) and
    TfmChild(tcWindows.Tabs.Objects[TabIndex]).Pinned;
end;

function TfmTinyHexer1Main.CloseMultipleAction(Index: Integer): TAction;
begin
  case Index of
    0: Result := acFileCloseAllButActive;
    1: Result := acFileCloseAllButPinned;
    2: Result := acFileCloseAllLeft;
    3: Result := acFileCloseAllRight;
  else
    Result := acFileCloseAllUnchanged;
  end;
end;

// moves a tab to the end of its group: pinned tabs stand left of the others
procedure TfmTinyHexer1Main.MoveTabToGroup(TabIndex: Integer);
var
  i, n: integer;
  act: TObject;
begin
  act := nil;
  if tcWindows.TabIndex >= 0 then
    act := tcWindows.Tabs.Objects[tcWindows.TabIndex];
  n := 0;
  for i := 0 to tcWindows.Tabs.Count - 1 do
    if (i <> TabIndex) and tcWindowsIsPinned(i) then
      Inc(n);
  Inc(FTabsUpdating);
  try
    if n <> TabIndex then
      tcWindows.Tabs.Move(TabIndex, n);
    if act <> nil then
      tcWindows.TabIndex := tcWindows.Tabs.IndexOfObject(act);
  finally
    Dec(FTabsUpdating);
  end;
  FTabsRebuild := True;
end;

// pins or unpins a tab
procedure TfmTinyHexer1Main.tcWindowsPinTab(Sender: TObject; TabIndex: Integer);
var
  f: TfmChild;
begin
  if (TabIndex < 0) or (TabIndex >= tcWindows.Tabs.Count) or
    not (tcWindows.Tabs.Objects[TabIndex] is TfmChild) then
    Exit;
  f := TfmChild(tcWindows.Tabs.Objects[TabIndex]);
  SetPinned(f, not f.Pinned);
  AddMacroWindowLine(f.Number, f.Caption, '!CMD.WindowPinTab ' + BoolToStr(f.Pinned, '1', '0'));
end;

procedure TfmTinyHexer1Main.SetPinned(f: TfmChild; Value: Boolean);
var
  i: Integer;
begin
  if f.Pinned = Value then
    Exit;
  f.Pinned := Value;
  StorePin(f);
  // without the window bar there are no tabs
  i := tcWindows.Tabs.IndexOfObject(f);
  if i < 0 then
    Exit;
  MoveTabToGroup(i);
  if FTabsUpdating = 0 then
  begin
    FTabsRebuild := False;
    RebuildWindowTabs;
  end;
end;

// the text of a tab: the windows tab control reads "&" as a hotkey prefix
function TabText(f: TfmChild): string;
begin
  Result := StringReplace(f.TabCaption, '&', '&&', [rfReplaceAll]);
end;

// the file of a window, if it is a real file (no drive, no process, not untitled)
function RealFileOf(f: TfmChild): string;
begin
  Result := '';
  if Assigned(f) and f.Editor.HasFile and not (f.IsDisk or f.IsVirtual) then
    Result := f.Editor.Filename;
end;

// pinned files are kept in the settings, so they are pinned again on opening
procedure TfmTinyHexer1Main.StorePin(Child: TfmChild);
var
  fn: string;
  i: integer;
begin
  fn := RealFileOf(Child);
  if fn = '' then
    Exit;
  i := FPinnedFiles.IndexOf(fn);
  if Child.Pinned and (i < 0) then
  begin
    FPinnedFiles.Add(fn);
    while FPinnedFiles.Count > 200 do
      FPinnedFiles.Delete(0);
  end
  else if (not Child.Pinned) and (i >= 0) then
    FPinnedFiles.Delete(i)
  else
    Exit;
  SaveConfigString(self, 'PinnedTabs', FPinnedFiles.Text);
end;

procedure TfmTinyHexer1Main.ApplyStoredPin(Child: TfmChild);
var
  fn: string;
  i: integer;
begin
  fn := RealFileOf(Child);
  if (fn = '') or Child.Pinned or (FPinnedFiles.IndexOf(fn) < 0) then
    Exit;
  i := tcWindows.Tabs.IndexOfObject(Child);
  if i < 0 then
    Exit;
  Child.Pinned := True;
  MoveTabToGroup(i);
end;

procedure TfmTinyHexer1Main.acWindowPinTabUpdate(Sender: TObject);
var
  f: TfmChild;
begin
  f := CurrentHChild;
  acWindowPinTab.Enabled := Assigned(f) and FWindowBar and
    (tcWindows.Tabs.IndexOfObject(f) >= 0);
  if Assigned(f) and f.Pinned then
    acWindowPinTab.Caption := STR_TAB_UNPIN
  else
    acWindowPinTab.Caption := STR_TAB_PIN;
end;

procedure TfmTinyHexer1Main.acWindowPinTabExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    SetPinned(CurrentHChild, CheckParamBoolScriptArg(Sender, not CurrentHChild.Pinned));
end;

procedure TfmTinyHexer1Main.acFileOfWindowUpdate(Sender: TObject);
var
  f: TfmChild;
begin
  f := CurrentHChild;
  TAction(Sender).Enabled := RealFileOf(f) <> '';
end;

procedure TfmTinyHexer1Main.acFileOpenFolderExecute(Sender: TObject);
var
  fn: string;
begin
  if not HasCurrentHChild then
    Exit;
  fn := RealFileOf(CurrentHChild);
  if fn <> '' then
    ShowInExplorer(fn);
end;

procedure TfmTinyHexer1Main.acFileCopyPathExecute(Sender: TObject);
var
  fn: string;
begin
  if not HasCurrentHChild then
    Exit;
  fn := RealFileOf(CurrentHChild);
  if fn = '' then
    Exit;
  if Sender = acFileCopyName then
    fn := ExtractFileName(fn);
  SetClipText(fn); // lcl clipboard text is utf-8
end;

procedure TfmTinyHexer1Main.acWindowSortUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FWindowBar and (tcWindows.Tabs.Count > 1);
end;

// sorts the tabs, pinned and unpinned ones each among themselves; a second
// sort by the same key reverses the order
procedure TfmTinyHexer1Main.acWindowSortExecute(Sender: TObject);
var
  l: TList;
  i, j, n: integer;
  act: TObject;
  same: boolean;

  function Key(f: TfmChild): string;
  var
    fn: string;
    t: Longint;
  begin
    fn := RealFileOf(f);
    if fn = '' then
      fn := f.Caption;
    if Sender = acWindowSortPath then
      Result := AnsiLowerCase(fn)
    else if Sender = acWindowSortType then
      Result := AnsiLowerCase(ExtractFileExt(f.TabCaption)) + '|' +
        AnsiLowerCase(f.TabCaption)
    else if Sender = acWindowSortSize then
      Result := Format('%.20d', [f.Editor.DataSize])
    else if Sender = acWindowSortTime then
    begin
      t := -1;
      if RealFileOf(f) <> '' then
        t := FileAge(fn);
      Result := Format('%.12d', [Int64(t) + 1]);
    end
    else
      Result := AnsiLowerCase(f.TabCaption);
  end;

  function Less(a, b: TObject): boolean;
  begin
    // pinned tabs first, then by key
    if TfmChild(a).Pinned <> TfmChild(b).Pinned then
      Result := TfmChild(a).Pinned
    else
      Result := Key(TfmChild(a)) < Key(TfmChild(b));
  end;

begin
  n := tcWindows.Tabs.Count;
  if n < 2 then
    Exit;
  act := nil;
  if tcWindows.TabIndex >= 0 then
    act := tcWindows.Tabs.Objects[tcWindows.TabIndex];
  l := TList.Create;
  try
    for i := 0 to n - 1 do
      l.Add(tcWindows.Tabs.Objects[i]);
    // stable insertion sort
    for i := 1 to n - 1 do
    begin
      j := i;
      while (j > 0) and Less(TObject(l[j]), TObject(l[j - 1])) do
      begin
        l.Exchange(j, j - 1);
        Dec(j);
      end;
    end;
    same := True;
    for i := 0 to n - 1 do
      if l[i] <> Pointer(tcWindows.Tabs.Objects[i]) then
        same := False;
    if same then
    begin
      // already sorted: reverse each group
      i := 0;
      while (i < n) and TfmChild(l[i]).Pinned do
        Inc(i);
      for j := 0 to (i div 2) - 1 do
        l.Exchange(j, i - 1 - j);
      for j := 0 to ((n - i) div 2) - 1 do
        l.Exchange(i + j, n - 1 - j);
    end;
    Inc(FTabsUpdating);
    tcWindows.Tabs.BeginUpdate;
    try
      for i := 0 to n - 1 do
      begin
        j := tcWindows.Tabs.IndexOfObject(TObject(l[i]));
        if j <> i then
          tcWindows.Tabs.Move(j, i);
      end;
      if act <> nil then
        tcWindows.TabIndex := tcWindows.Tabs.IndexOfObject(act);
    finally
      tcWindows.Tabs.EndUpdate;
      Dec(FTabsUpdating);
    end;
  finally
    l.Free;
  end;
  RebuildWindowTabs;
end;

procedure TfmTinyHexer1Main.AddScriptArg(const s: string; const Omitted: boolean);
begin
  FScriptArgs.AddObject(s, TObject(PtrUInt(Ord(Omitted))));
end;

function TfmTinyHexer1Main.ScriptArgGiven: boolean;
begin
  Result := (FScriptArgs.Count > 0) and (FScriptArgs.Objects[0] = nil);
end;

// the next argument is a character set, without it Charset stays
procedure TfmTinyHexer1Main.CheckTextConvScriptArg(var Charset: TTHCharset);
var
  s: string;
begin
  if ExtractScriptArg(s) and (s <> '') and
    not CharsetOfArg(s, Charset) then
    raise Exception.CreateFmt(STR_ERR_SCRIPT_CHARSET, [s]);
end;

procedure TfmTinyHexer1Main.ClearScriptArgs;
begin
  FScriptArgs.Clear;
end;

function TfmTinyHexer1Main.ExtractScriptArg(var S: string): Boolean;
begin
  Result := FScriptArgs.Count > 0;
  if Result then
  begin
    S := FScriptArgs[0];
    FScriptArgs.Delete(0);
  end;
end;


function TfmTinyHexer1Main.CheckEditorAction(Sender: TObject): boolean;
begin
  Result := HasCurrentHChild;
  if (not Result) and (Sender is TAction) then
    TAction(Sender).Enabled := False;
end;

// the lcl takes WM_DROPFILES itself and passes the names on as OnDropFiles
procedure TfmTinyHexer1Main.FormDropFiles(Sender: TObject;
  const FileNames: array of string);
var
  i: integer;
  s: string;
  sl: TStrings;
begin
  sl := TStringList.Create;
  try
    for i := 0 to High(FileNames) do
    begin
      s := Trim(FileNames[i]);
      if s <> '' then
        sl.Add(s);
    end;
    if sl.Count > 0 then
      DoOpenFiles(sl, False);
  finally
    sl.Free;
  end;
end;

function TfmTinyHexer1Main.CheckBoolScriptArg(const Default: boolean): boolean;
var
  s1: string;
begin
  if not ExtractScriptArg(s1) or (not MyTryStrToBool(s1, Result)) then
    Result := Default;
end;

function TfmTinyHexer1Main.CheckParamBoolScriptArg(Sender: TObject; const Default: boolean): boolean;
var
  s1: string;
begin
  if not ExtractScriptArg(s1) or (not MyTryStrToBool(s1, Result)) then
    Result := Default;
  TAction(Sender).AddParameter(Result);
end;


procedure TfmTinyHexer1Main.ExecuteScript(const ScriptName, ScriptParams: string;
  Actor: TActorKind);
var
  Depth: Integer;
begin
  Depth := RunBegin(Actor, ExtractFileName(ScriptName));
  try
    DoExecuteScript(ScriptName, ScriptParams);
  finally
    RunEnd(Depth);
  end;
end;

procedure TfmTinyHexer1Main.ShowScriptWindow(const FileName: string);
var
  Key: string;
  i: Integer;
  F: TForm;
begin
  Key := Modules.ScriptWindowKey(FileName);
  // no window opens for an ai tool or /BATCH, they get the text
  if (Key <> '') and NoDialogs then
  begin
    MsgDlg(mdInfo, Format(STR_SCRIPT_WINDOW_CLOSED, [ExtractFileName(FileName)]), 0);
    Exit;
  end;
  if Key <> '' then
    for i := 0 to High(FTools) do
      if FTools[i].Window.Key = Key then
      begin
        FTools[i].Window.GetForm(F);
        ToolDock.ShowForm(F);
        FTools[i].Action.Checked := True;
        Exit;
      end;
  MsgDlg(mdInfo, Format(STR_SCRIPT_OWN_WINDOW, [ExtractFileName(FileName)]), 0);
end;

procedure TfmTinyHexer1Main.DoExecuteScript(const ScriptName, ScriptParams: string);
var
  Script: TScript;
  ch: THandle;
  cr: TCursor;
  E: TTHHexEditorEx;
  bUndo: boolean;
  bRec, bOk: boolean;
  opts: TScriptOptions;
  sErr, sFull: string;
begin
  opts := ScriptGetOptions(ScriptName, sErr);
  // while recording a macro the run is recorded as one call (see uMacro);
  // the name is expanded first, the script may change the current folder
  sFull := ExpandFileName(ScriptName);
  if opts.Window <> '' then
  begin
    bRec := BeginMacroScriptRun;
    bOk := False;
    try
      ShowScriptWindow(sFull);
      bOk := True;
    finally
      EndMacroScriptRun(bRec, bOk, sFull, ScriptParams);
    end;
  end
  else if opts.Target = SCRIPT_TYPE_STRUCTVIEW then
  begin
    bRec := BeginMacroScriptRun;
    bOk := False;
    try
      with fmStructView do
      begin
        // the window runs its script when it is shown: not the one before
        if not Visible then
        begin
          ClearScript;
          acToolsStructureViewer.Execute;
        end;
        try
          LoadScript(ScriptName, ScriptParams);
          bOk := True;
        except
          // its error is in the viewer; a script that has called it goes on
          on EAbort do;
        end;
      end;
    finally
      EndMacroScriptRun(bRec, bOk, sFull, ScriptParams);
    end;
  end
  else
  begin
    bRec := BeginMacroScriptRun;
    bOk := False;
    try
      bUndo := opts.Undo;
      if HasCurrentHChild then
      begin
        E := CurrentHEditor;
        ch := E.Handle;
        // a read-only view refuses the undo record already, but the script may
        // only read; writing is still refused there
        bUndo := bUndo and not E.ReadOnlyView;
        if bUndo then
          E.UndoBeginUpdate(STR_UNDO_SCRIPT);
      end
      else
      begin
        ch := 0;
        E := nil;
      end;
      cr := Screen_WaitCursor;
      Script := TScript.Create;
      try
        ClearScriptArgs;
        SetScriptEvents(Script);
        Script.LoadFromFile(ScriptName);
        try
          Script.Run(ScriptParams)
        except
          on X: Exception do
          begin
            LogFailure('Script', X, ExtractFileName(ScriptName));
            Script.RaiseScriptError;
          end;
        else
          Script.RaiseScriptError;
        end;
      finally
        Screen.Cursor := cr;
        Script.Free;
        if bUndo and (ch <> 0) and IsWindow(ch) and Assigned(E) then
          E.UndoEndUpdate;
        ClearScriptArgs;
        if HasCurrentHChild then
          CurrentHEditor.Invalidate;
        ProgressStatus := -1;
      end;
      bOk := True;
    finally
      EndMacroScriptRun(bRec, bOk, sFull, ScriptParams);
    end;
  end;
end;

procedure TfmTinyHexer1Main.Ext_Progress(Sender: TObject; Progress: Byte; var
  ACancel: Boolean);
begin
  ACancel := IsEscOrMenuPressed;
  if ACancel then
    ProgressStatus := -1
  else
  begin
    if Progress = 100 then
      ProgressStatus := -1
    else
      ProgressStatus := Progress;
  end;
end;

procedure TfmTinyHexer1Main.Ext_SectorChanging(Sender: TfmChild; var CanChange: boolean);
begin
  CanChange := True;
  // the user may not have been asked
  if FCloseAnswer = ANSWER_DISCARD then
    PermitCheck(ceEditorDiscard, Sender.Caption);
  with Sender do
  begin
    if IsDiskImage then
    begin
      CanChange := CheckCanClose(Editor);
      if CanChange then
        FSectorAnswer := CloseAnswer;
    end
    else if FCloseAnswer <> ANSWER_DISCARD then
      case MsgDlg(mdWarningYNC, Format(STR_WARNDISKWRITE_YNC, [SectorText, DiskName]), IDH_2018,
        mbCancel) of
        idYes:
          begin
            WriteSector;
            FSectorAnswer := ANSWER_SAVE;
          end;
        idNo: FSectorAnswer := ANSWER_DISCARD;
      else
        CanChange := False;
      end;
  end;
  FSectorKept := not CanChange;
end;

// the action a script means with CMD.<Name>, nil if there is none
function TfmTinyHexer1Main.CommandAction(Sender: TCustomPlugin;
  const Name: string): TComponent;
var
  Ref: TCmdRef;
  i: integer;
  f: TCustomForm;
begin
  Result := nil;
  Ref := CmdResolve(Name);
  case Ref.Kind of
    crkProgram:
      Result := FindComponent('ac' + Ref.Name);
    crkItem:
      Result := Ref.Item as TComponent;
    crkWindow:
    begin
      f := nil;
      for i := 0 to Pred(Screen.CustomFormCount) do
        // not a form of a script, which names it as it likes
        if (Screen.CustomForms[i] is TMTHForm) and
          SameText(Screen.CustomForms[i].Name, 'fm' + Ref.Window) then
          f := Screen.CustomForms[i];
      if f = nil then
        Sender.Error(STR_ERR_SCRIPT_CMD_WINDOW, Name, USER_ERROR_PRG_DISABLED);
      Result := f.FindComponent('ac' + Ref.Name);
    end;
  end;
end;

procedure TfmTinyHexer1Main.Plugin_Proc(Sender: TCustomPlugin; const Func:
  string; const Args: TPluginVars);
var
  i: integer;
  ac: TComponent;
  sCmd, OldCmd: string;
  OldWindow: Integer;
begin
  ClearScriptArgs;
  OldWindow := CommandWindowBegin;
  try
    sCmd := Trim(Func);
    for i := 0 to High(Args) do
      AddScriptArg(Sender.ExternalArg(sCmd, Args[i]), Args[i].Kind = vkNone);
    if Pos('CMD.', sCmd) = 1 then
    begin
      Delete(sCmd, 1, 4);
      ac := CommandAction(Sender, sCmd);
      if ac is TAction then
      begin
        TAction(ac).Update;
        if not TAction(ac).Enabled then
          Sender.Error(STR_ERR_SCRIPT_ENABLED, sCmd, USER_ERROR_PRG_DISABLED)
        else
        begin
          // a form of the command is not shown in ai scripts and /BATCH,
          // the DIALOG line names the command (ScriptNoDialog)
          OldCmd := SCRIPT_DIALOG_CMD;
          SCRIPT_DIALOG_CMD := '!CMD.' + sCmd;
          try
            TAction(ac).Execute;
          finally
            SCRIPT_DIALOG_CMD := OldCmd;
          end;
        end;
        Process_Messages;
      end
      else
        Sender.Error(STR_ERR_SCRIPT_PARAM, sCmd, USER_ERROR_PRG_EXT_COMMAND);
    end
    else
      Sender.Error(STR_ERR_SCRIPT_PARAM, sCmd, USER_ERROR_PRG_EXT_COMMAND);
  finally
    Sender.CommandWindow := CommandWindowEnd(OldWindow);
    ClearScriptArgs;
  end;
end;

procedure TfmTinyHexer1Main.acDiskOpenDriveExecute(Sender: TObject);
var
  diskInfo: TOpenDiskInfo;
  si: int64;
  ch: TFmChild;
  e, d: integer;
  i: integer;
  i64: int64;
  b: boolean;
  s: string;
begin
  b := ExtractScriptArg(s);
  si := 0;
  with TDlgOpenDisk.Create(Application,b) do
  try
    if (b and GetDisk(s, diskinfo)) or (ShowModal = mrOK) then
    begin
      diskInfo := GetSelected(si);
      if b and ExtractScriptArg(s) and
        TryStrToInt64(s, i64) then
        diskInfo.SectorsAtOnce := i64;
      if b and ExtractScriptArg(s) and
        TryStrToInt64(s, i64) then
        si := i64;
      if b and ExtractScriptArg(s) and
        TryStrToInt(s, i) then
        diskInfo.ReadOnly := i <> 0;
      // a script of an ai tool gets the drive read-only; the user can switch it off
      if AiActive then
        diskInfo.ReadOnly := True;
      ch := NewEditorWindow('', True).Parent as TfmChild;
      ch.OpenDisk(diskInfo, si);
      LoadEditorSettings(ch);
      ch.IconHandle := GetDiskIcon;
      Tell(meEditorOpened, ch.Editor);
      ilMain.GetIcon(IMG_DISK, ch.Icon);
      with TAction(Sender) do begin
        AddParameter(diskInfo.Device);
        AddParameter(diskInfo.SectorsAtOnce);
        AddParameter(si);
      end;
    end;
  finally
    Free;
  end;
end;

procedure TfmTinyHexer1Main.acDiskNextSectorUpdate(Sender: TObject);
begin
  acDiskNextSector.Enabled := HasCurrentHChild and
    CurrentHChild.HasNextSector
end;

procedure TfmTinyHexer1Main.acDiskPreviousSectorUpdate(Sender: TObject);
begin
  acDiskPreviousSector.Enabled := HasCurrentHChild and
    CurrentHChild.HasPreviousSector
end;

procedure TfmTinyHexer1Main.acDiskPreviousSectorExecute(Sender: TObject);
begin
  if HasCurrentHChild then
  begin
    CloseAnswerBegin(Sender);
    try
      CurrentHChild.PreviousSector;
      TakeSectorAnswer(Sender);
    finally
      CloseAnswerEnd;
    end;
  end;
end;

procedure TfmTinyHexer1Main.acDiskNextSectorExecute(Sender: TObject);
begin
  if HasCurrentHChild then
  begin
    CloseAnswerBegin(Sender);
    try
      CurrentHChild.NextSector;
      TakeSectorAnswer(Sender);
    finally
      CloseAnswerEnd;
    end;
  end;
end;

procedure TfmTinyHexer1Main.acDiskGotoSectorPositionUpdate(Sender: TObject);
begin
  acDiskGotoSectorPosition.Enabled := HasCurrentHChild and
    CurrentHChild.IsDisk
end;

procedure TfmTinyHexer1Main.acDiskLastSectorUpdate(Sender: TObject);
begin
  acDiskLastSector.Enabled := HasCurrentHChild and
    CurrentHChild.IsDisk
end;

procedure TfmTinyHexer1Main.acDiskFirstSectorUpdate(Sender: TObject);
begin
  acDiskFirstSector.Enabled := HasCurrentHChild and
    CurrentHChild.IsDisk
end;

procedure TfmTinyHexer1Main.acDiskFirstSectorExecute(Sender: TObject);
begin
  if HasCurrentHChild then
  begin
    CloseAnswerBegin(Sender);
    try
      CurrentHChild.CurrentSector := 0;
      TakeSectorAnswer(Sender);
    finally
      CloseAnswerEnd;
    end;
  end;
end;

procedure TfmTinyHexer1Main.acDiskLastSectorExecute(Sender: TObject);
begin
  if HasCurrentHChild then
  begin
    CloseAnswerBegin(Sender);
    try
      CurrentHChild.GotoLastPossibleSector;
      TakeSectorAnswer(Sender);
    finally
      CloseAnswerEnd;
    end;
  end;
end;


procedure TfmTinyHexer1Main.acDiskGotoSectorPositionExecute(Sender: TObject);
var
  LIntPos: Int64;
  LTPosition: TPositionType;
  s: string;
begin
  if (not HasCurrentHChild) or (not CurrentHChild.IsDisk) then
    Exit;
  with CurrentHChild do
    if (ExtractScriptArg(FDiskGoto) or CalcInputQuery(STR_QT_GOTOSECTORPOS,
      STR_Q_GOTOSECTORPOS, '!+->', FDiskGoto))
      and (FDiskGoto <> '') then
    try
      FCloseAnswer := ScriptAnswer([ANSWER_DISCARD, ANSWER_SAVE]);
      if Copy(FDiskGoto, 1, 1) = '!' then
      begin
        s := TrimLeft(Copy(FDiskGoto, 2, MaxInt));
        AbsolutePosition := CheckRadixToInt64(s);
        TAction(Sender).AddParameter(FDiskGoto);
      end
      else
      begin
        GetPositionAndType64(FDiskGoto, LIntPos, LTPosition);
        case LTPosition of
          ptMinus: CurrentSector := CurrentSector - LIntPos;
          ptPlus: CurrentSector := CurrentSector + LIntPos;
          ptFromEnd: CurrentSector := LastSector - LIntPos;
        else
          CurrentSector := LIntPos;
        end;
        if LTPosition = ptAbsolute then
          TAction(Sender).AddParameter(LIntPos)
        else
          TAction(Sender).AddParameter(FDiskGoto);
      end;
      if FCloseAnswer <> '' then
        TAction(Sender).AddParameter(FCloseAnswer);
      TakeSectorAnswer(Sender);
    finally
      CloseAnswerEnd;
    end;
end;

procedure TfmTinyHexer1Main.acDiskWriteSectorUpdate(Sender: TObject);
begin
  acDiskWriteSector.Enabled := HasCurrentHChild and CurrentHChild.CanWriteSector;
end;

procedure TfmTinyHexer1Main.acDiskWriteSectorExecute(Sender: TObject);
begin
  WarnWriteDiskSector(CurrentHChild);
end;

procedure TfmTinyHexer1Main.acHelpIndexExecute(Sender: TObject);
begin
  Help_Jump('index') // the browser shows no contents pane, so the index page
end;

function TFmTinyHexer1Main.SearchPrepare(Editor: TCustomTHHexEditor;
  HelpNumber: Integer;
  var Rec: TFindReplaceRec; var Child: TfmChild; var StrToFind: string;
  var ChrWildcard: Char): boolean;
var
  LEditor: TCustomTHHexEditor;

begin
  // the place where the search starts, for a macro
  MacroCheckCurrentEditor;
  // closing the dialog cancels only the search that runs then
  if HavedlgFindReplace then
    dlgFindReplace.Cancelled := False;
  Result := False;
  LEditor := Editor;
  if Assigned(Editor) then
  begin
    Child := Editor.Parent as TFmChild;
    Child.SetSearchUsingRegExp(False);
    with Editor, Rec do
    begin
      if BoolRegExp then
      begin
        BoolFindText := False;
        BoolUseWildcard := False;
      end
      else if not BoolFindText then
        // convert hex data to string
        StrHex2Bin_Check(StrTextToFind, StrDataToFind, SwapNibbles, False);

      if StrDataToFind <> '' then
      begin
        // the wildcard is a byte of the data to find, so it takes their conversion
        ChrWildcard := Prepare_FindWildcard(LEditor, StrWildCard,
          BoolIgnoreCase, FindCharset);

        if not BoolRegExp then
          StrToFind := Prepare_FindReplaceData(LEditor,
            StrDataToFind, BoolIgnoreCase, BoolFindText, FindCharset)
        else
          StrToFind := Child.PrepareRegExp(StrDataToFind, BoolIgnoreCase, FindCharset);

        Result := True;
        if BoolRegExp then
          Child.SetSearchUsingRegExp(True, FindCharset);
        Child.SetSearchUnit(BoolFindText or BoolRegExp, FindCharset);
      end;
    end;
  end;
end;

type
  // a search as uSearchRange needs it
  TEditorSearch = class
  private
    FChild: TfmChild;
    FRec: TFindReplaceRec;
    FPattern: string;
    FWildcard: Char;
  public
    Range: TRangeSearch;
    constructor Create(AChild: TfmChild; const ARec: TFindReplaceRec; const APattern: string;
      AWildcard: Char; AFirst, ALast: Int64);
    function Find(Start, Stop: Int64; out Len: Int64): Int64;
  end;

constructor TEditorSearch.Create(AChild: TfmChild; const ARec: TFindReplaceRec; const APattern: string;
  AWildcard: Char; AFirst, ALast: Int64);
begin
  inherited Create;
  FChild := AChild;
  FRec := ARec;
  FPattern := APattern;
  FWildcard := AWildcard;
  Range.Find := Find;
  Range.First := AFirst;
  Range.Last := ALast;
  Range.InOrder := ARec.BoolRegExp;
  // in utf-8 without case, or with a wildcard, a character has up to four bytes
  Range.MaxLen := Int64(4) * Length(APattern);
end;

function TEditorSearch.Find(Start, Stop: Int64; out Len: Int64): Int64;
begin
  Result := FChild.FindFrom(FPattern, Start, FRec.BoolIgnoreCase, FRec.BoolUseWildcard, FWildcard,
    FRec.BoolWildcardIsChar, Stop);
  Len := FChild.Editor.FoundLen;
end;

procedure TfmTinyHexer1Main.GetSearchRange(InSelection: Boolean; out First, Last: Int64; out Fresh: Boolean);
begin
  Fresh := False;
  with CurrentHEditor do
  begin
    First := 0;
    Last := DataSize - 1;
    if not InSelection then
      Exit;
    if FSearchPlace.HasRange and FSearchPlace.IsHere(CurrentHEditor, SelStart, SelCount) then
    begin
      First := FSearchPlace.First;
      Last := Min(Last, FSearchPlace.Last);
      Exit;
    end;
    if SelCount = 0 then
      raise Exception.Create(STR_SEARCH_NO_SELECTION);
    First := Min(SelStart, SelEnd);
    Last := Max(SelStart, SelEnd);
    Fresh := True;
  end;
end;

procedure TfmTinyHexer1Main.KeepSearchPlace(AHit: Int64; InSelection: Boolean; AFirst, ALast: Int64);
begin
  FSearchPlace.Editor := CurrentHEditor;
  FSearchPlace.SelStart := CurrentHEditor.SelStart;
  FSearchPlace.SelCount := CurrentHEditor.SelCount;
  FSearchPlace.Hit := AHit;
  FSearchPlace.HasRange := InSelection;
  FSearchPlace.First := AFirst;
  FSearchPlace.Last := ALast;
end;

function TfmTinyHexer1Main.SearchBefore: Int64;
begin
  with CurrentHEditor do
    if FSearchPlace.IsHere(CurrentHEditor, SelStart, SelCount) then
      Result := FSearchPlace.Hit
    else
      Result := Max(0, Min(SelStart, SelEnd));
end;

function TfmTinyHexer1Main.MoveSectors(Child: TfmChild; Backwards: Boolean): Boolean;
var
  Old, Step: Int64;
begin
  Old := Child.CurrentSector;
  Step := 1;
  // one of them again, for a hit at the border
  if Child.SectorsInView >= 3 then
    Step := Child.SectorsInView - 1;
  if Backwards then
    Child.CurrentSector := Max(0, Old - Step)
  else
    Child.CurrentSector := Old + Step;
  Result := Child.CurrentSector <> Old;
end;

procedure TfmTinyHexer1Main.ShowWrapped(Wrapped, Backwards: Boolean);
begin
  if Wrapped then
    if Backwards then
      HintStatus := STR_SEARCH_FROM_END
    else
      HintStatus := STR_SEARCH_FROM_START
  else if FSearchHint then
    HintStatus := '';
  FSearchHint := Wrapped;
end;

procedure TfmTinyHexer1Main.DoFind;
var
  LIntFound, LIntPos, LFirst, LLast, LLen, LAbsolute: Int64;
  LStrFind: string;
  LChrWildCard: Char;
  cr: TCursor;
  ch: TfmChild;
  LSearch: TEditorSearch;
  LFresh, LWrapped: Boolean;
begin
  FFindReplaceRec.ResFlags[3] := Integer(True);
  if not SearchPrepare(CurrentHEditor, IDH_2009, FFindReplaceRec, ch, LStrFind,
    LChrWildcard) then
    Exit;
  LSearch := nil;
  LWrapped := False;
  cr := Screen_WaitCursor;
  with CurrentHEditor, FFindReplaceRec do
  try
    GetSearchRange(BoolInSelection, LFirst, LLast, LFresh);
    if BoolBackwards then
    begin
      if LFresh then
        LIntPos := LLast + 1
      else
        LIntPos := SearchBefore;
    end
    else if LFresh then
      LIntPos := LFirst
    else if BoolRegExp and (SelCount > 0) then
      LIntPos := Max(SelStart, SelEnd) + 1
    else
    begin
      LIntPos := Max(0, GetCursorPos);
      // one character searched (a text is utf-8: "ä" has two bytes)
      if not BoolRegExp and (SearchCharCount(StrDataToFind, BoolFindText) = 1) and
        (SelCount = BytesPerUnit) then
        Inc(LIntPos, BytesPerUnit);
    end;
    LSearch := TEditorSearch.Create(ch, FFindReplaceRec, LStrFind, LChrWildcard, LFirst, LLast);
    repeat
      if IsEscOrMenuPressed or dlgFindReplace.Cancelled then
        Abort;
      LIntFound := LSearch.Range.Next(BoolBackwards, BoolWrap and not ch.IsDisk, LIntPos, LLen, LWrapped);
      if LIntFound >= 0 then
        Break;
      // if a disk has more sectors in this direction, ask whether to search on
      if BoolInSelection or not ch.IsDisk or
        (BoolBackwards and not ch.HasPreviousSector) or (not BoolBackwards and not ch.HasNextSector) then
        raise Exception.Create(STR_NOT_FOUND);
      if not FSearchAllSectors then
      begin
        case MsgDlg(mdConfirmYNA, IfThen(BoolBackwards, STR_MSG_NOTFOUNDPREVSECTOR, STR_MSG_NOTFOUNDNEXTSECTOR),
          IDH_2012) of
          mrNo: raise Exception.Create(STR_NOT_FOUND);
          mrYesToAll: FSearchAllSectors := True;
        end;
        Repaint;
        Update;
      end;
      FFindPrgAbs := True;
      LAbsolute := ch.AbsoluteOffset + LIntPos;
      if not MoveSectors(ch, BoolBackwards) then
        Abort;
      Process_Messages;
      LIntPos := 0;
      if BoolBackwards then
        LIntPos := Min(DataSize, LAbsolute - ch.AbsoluteOffset);
      LSearch.Range.Last := DataSize - 1;
    until False;
    SelStart := LIntFound + LLen - 1;
    CenterCursorPosition;
    SelEnd := LIntFound;
    KeepSearchPlace(LIntFound, BoolInSelection, LFirst, LLast);
    ResFlags[0] := Int64(PtrUInt(CurrentHEditor));
    ResFlags[1] := CurrentHEditor.SelStart;
    ResFlags[2] := CurrentHEditor.SelCount;
    ResFlags[3] := Integer(False);
  finally
    LSearch.Free;
    FFindPrgAbs := False;
    ProgressStatus := -1;
    Screen.Cursor := cr;
    ch.SetSearchUsingRegExp(False);
    UpdateFindReplaceDialog;
    ShowWrapped(LWrapped, FFindReplaceRec.BoolBackwards);
  end;
  AddFindReplaceMacro(CurrentHEditor, FFindReplaceRec, False, False);
end;

procedure TfmTinyHexer1Main.DoFindAllAndStore;
var
  LIntFound,
    LIntPos: Int64;
  LStrFind: string;
  LChrWildCard: Char;
  ch: TfmChild;
  cr: TCursor;
  b, LFresh: boolean;
  LFirst, LLast: Int64;
begin
  b := False;
  if not SearchPrepare(CurrentHEditor, IDH_2009, FFindStoreRec, ch, LStrFind,
    LChrWildcard) then
    Exit;
  GetSearchRange(FFindStoreRec.BoolInSelection, LFirst, LLast, LFresh);
  if fmPosList.CanSave and FOverwriteExistingListAsk then
  begin
    // ask to overwrite list
    case MsgDlg(mdConfirmYNC, STR_POL_FINDSTOREOVERWRITE, IDH_2013) of
      mrYes: FOverwriteExistingList := True;
      mrCancel: Abort;
    else
      FOverwriteExistingList := False;
    end;
  end;
  if FFindStoreRec.BoolInSelection then
    FSearchAllSectors := False
  else if ch.IsDisk and FSearchAllSectorsAsk then
  begin
    // ask for all sectors to search
    case MsgDlg(mdConfirmYNC, STR_MSG_WHOLEDISK, IDH_2014) of
      mrYes:
        begin
          ch.AbsolutePosition := 0;
          // cancelled at the question for changed sectors
          if ch.CurrentSector <> 0 then
            Abort;
          // other sectors are shown now, maybe more of them
          GetSearchRange(False, LFirst, LLast, LFresh);
          FSearchAllSectors := True;
          FFindPrgAbs := True;
        end;
      mrCancel: Abort;
    else
      FSearchAllSectors := False;
    end;
  end
  else
    FFindPrgAbs := FSearchAllSectors;

  cr := Screen_WaitCursor;
  fmPosList.BeginUpdate;
  with CurrentHEditor, FFindStoreRec do
  try
    LIntPos := LFirst;
    while not (IsEscOrMenuPressed or (Assigned(dlg) and dlg.Cancelled)) do
    begin
      LIntFound := ch.FindFrom(LStrFind, LIntPos, BoolIgnoreCase, BoolUseWildcard, LChrWildcard,
        BoolWildcardIsChar, LLast);
      if LIntFound = -1 then
      begin
        // if a disk with more than one sector is open and the last sector is
        // not shown yet, ask whether to search on
        if ch.IsDisk and FSearchAllSectors and ch.HasNextSector then
        begin
          if not MoveSectors(ch, False) then
            Break;
          Process_Messages;
          LIntPos := 0;
          LLast := DataSize - 1;
        end
        else
          Break;
      end
      else
      begin
        if FOverwriteExistingList then
        try
          if fmPosList.CanSave then
            fmPosList.Clear;
        finally
          FOverwriteExistingList := False;
          b := True;
        end;
        fmPosList.AddPosition(CurrentHChild.AbsoluteOffset + LIntFound, FoundLen);
        LIntPos := LIntFound + FoundLen;
      end;
    end;
  finally
    fmPosList.EndUpdate;
    FFindPrgAbs := False;
    ProgressStatus := -1;
    Screen.Cursor := cr;
  end;
  AddFindAllMacro(CurrentHEditor, FFindStoreRec, FSearchAllSectors, b);
end;

procedure TfmTinyHexer1Main.DoReplaceOne;
var
  cr: TCursor;
  LIntPos, LHit, LLen, LFirst, LLast, LOldSize: Int64;
  LStrFind, LStrReplace: string;
  ch: TfmChild;
  LSearch: TEditorSearch;
  LFresh, LWrapped: Boolean;
  LChrWildcard: Char;
begin
  if not SearchPrepare(CurrentHEditor, IDH_2010, FFindReplaceRec, ch, LStrFind,
    LChrWildcard) then
    Exit;
  FFindReplaceRec.ResFlags[3] := Integer(True);
  LSearch := nil;
  LWrapped := False;
  cr := Screen_WaitCursor;
  with CurrentHEditor, FFindReplaceRec do
  try
    if (not BoolReplaceText) and (StrTextToReplace <> '') then
      // convert hex data to string
      StrHex2Bin_Check(StrTextToReplace, StrDataToReplace, SwapNibbles, True);

    // the replace data keep the find tables of the editor
    LStrReplace := Prepare_FindReplaceData(CurrentHEditor, StrDataToReplace,
      False, BoolReplaceText, ReplaceCharset, False);

    // check length of data to find and data to replace depending on bytesperunit
    if (Length(LStrReplace) mod BytesPerUnit) <> 0 then
      raise Exception.CreateHelp(STR_ERR_BPU_REPLACETEXT, IDH_2011);

    GetSearchRange(BoolInSelection, LFirst, LLast, LFresh);
    LSearch := TEditorSearch.Create(ch, FFindReplaceRec, LStrFind, LChrWildcard, LFirst, LLast);
    LHit := -1;
    if LFresh and BoolBackwards then
      LIntPos := LLast + 1
    else if LFresh then
      LIntPos := LFirst
    else
    begin
      LIntPos := SearchBefore;
      // the hit that is selected, forwards it is the next one anyway
      if BoolBackwards and (SelCount > 0) then
      begin
        LHit := LSearch.Find(LIntPos, LIntPos + SelCount - 1, LLen);
        if (LHit <> LIntPos) or (LLen <> SelCount) then
          LHit := -1;
      end;
    end;
    if LHit < 0 then
      LHit := LSearch.Range.Next(BoolBackwards, BoolWrap and not ch.IsDisk, LIntPos, LLen, LWrapped);
    if LHit < 0 then
      raise Exception.Create(STR_NOT_FOUND);

    LOldSize := DataSize;
    if LStrReplace <> '' then
    begin
      Replace(PChar(LStrReplace), LHit, LLen, Length(LStrReplace), '', False);
      SelStart := LHit + Length(LStrReplace) - 1;
      SelEnd := LHit;
    end
    else
    begin
      Replace(nil, LHit, LLen, 0, '', False);
      if DataSize > 0 then
        SelStart := Min(LHit, DataSize - 1);
    end;
    KeepSearchPlace(LHit, BoolInSelection, LFirst, LLast + DataSize - LOldSize);
  finally
    LSearch.Free;
    Update;
    Screen.Cursor := cr;
    ShowWrapped(LWrapped, FFindReplaceRec.BoolBackwards);
  end;
  AddFindReplaceMacro(CurrentHEditor, FFindReplaceRec, True, False);
end;

procedure TfmTinyHexer1Main.DoCheckReplace;
begin
  MacroChangeBegin;
  try
    if FFindReplaceRec.BoolReplaceAll then
      DoReplaceAll
    else
      DoReplaceOne;
  finally
    MacroChangeEnd;
  end;
end;

procedure TfmTinyHexer1Main.DoReplaceAll;
var
  strF: TFileStream;
  ed: TTHHexEditorEx;
  lIntLast: Int64;
  tempN: string;
  // of the bookmarks, when all is replaced
  Marks: TTHMarkPositions;

  function _Replace(aBuffer: PChar; aPosition, aOldCount, aNewCount: Int64): Int64;

    procedure CreateFileStream;
    begin
      tempN := GetTempName;
      strF := TOwnFileStream.Create(tempN, fmCreate);
      Marks := ed.MarkPositions;
    end;

  var
    m: Integer;
  begin
    if ed.NoSizeChange then
    begin
      if aOldCount < aNewCount then
        aNewCount := aOldCount
      else
        aOldCount := aNewCount;
    end;
    if strF = nil then
      CreateFileStream;
    if lIntLast < (aPosition) then
      StreamWriteBuffer(strF, ed.GetFastPointer(lIntLast, aPosition - lIntLast)^, aPosition - lIntLast);
    Result := strF.Position ;
    for m := 0 to High(Marks) do
      Marks[m] := PositionAfter(Marks[m], Result, aOldCount, aNewCount);
    if aNewCount > 0 then
      StreamWriteBuffer(strF, aBuffer^, aNewCount);
    lIntLast := aPosition + aOldCount;
  end;

  procedure _EndReplace;
  var
    b: Byte;
  begin
    if strF <> nil then
    try
      if lIntLast < ed.DataSize then
        StreamWriteBuffer(strF, ed.GetFastPointer(lIntLast, ed.DataSize - lIntLast)^, ed.DataSize - lIntLast);
      CheckDataSize(strF.Size);
      ed.DataSize := strF.Size;
      if ed.DataSize > 0 then
      begin
        strF.Position := 0;
        strF.ReadBuffer(b, 1);
        ed.WriteBuffer(b, 0,1);
        strF.Position := 0;
        StreamReadBuffer(strF, ed.GetFastPointer(0, strF.Size)^, strF.Size);
      end;
      ed.PlaceMarks(Marks);
    finally
      strF.Free;
      OwnDelete(tempN);
    end;
  end;

var
  cr: TCursor;
  LIntPos,
    LIntDone,
    LIntPos2,
    LIntPosLast: Int64;

  LStrFind,
    LStrReplace: string;
  ch: TfmChild;


  LChrWildcard: Char;
  FOldChange: TNotifyEvent;
  lenrep: integer;
  prep: PChar;
  LFirst, LLast, LOldSize: Int64;
  LFresh: Boolean;

begin
  strF := nil;
  if not SearchPrepare(CurrentHEditor, IDH_2010, FFindReplaceRec, ch, LStrFind,
    LChrWildcard) then
    Exit;
  FFindReplaceRec.ResFlags[3] := Integer(True);
  cr := Screen_WaitCursor;
  ed := CurrentHEditor;
  lIntLast := 0;
  with ed, FFindReplaceRec do
  try
    if (not BoolReplaceText) and (StrTextToReplace <> '') then
      // convert hex data to string
      StrHex2Bin_Check(StrTextToReplace, StrDataToReplace, SwapNibbles, True);

    // the replace data keep the find tables of the editor
    LStrReplace := Prepare_FindReplaceData(CurrentHEditor, StrDataToReplace,
      False, BoolReplaceText, ReplaceCharset, False);

    GetSearchRange(BoolInSelection, LFirst, LLast, LFresh);
    LOldSize := DataSize;
    // not twice at the same time
    dlgFindReplace.btnReplaceAll.Enabled := False;
    UndoBeginUpdate(STR_UNDO_REPLACE_ALL);
    LIntPos := LFirst;
    FOldChange := OnChange;
    OnChange := nil;
    LIntPosLast := -1;
    lenrep := Length(LStrReplace);

    try
      LIntDone := 0;

      // check length of data to find and data to replace depending on bytesperunit
      if (lenrep mod BytesPerUnit) <> 0 then
        raise Exception.CreateHelp(STR_ERR_BPU_REPLACETEXT, IDH_2011);

      try
        prep := PChar(LStrReplace);
        try
          repeat
            LIntPos2 := ch.FindFrom(LStrFind, LIntPos, BoolIgnoreCase, BoolUseWildcard, LChrWildcard,
              BoolWildcardIsChar, LLast);

            if LIntPos2 = -1 then
              Break;

            LIntPosLast := _Replace(prep, LIntPos2, FoundLen, lenrep);
            LIntPos := LIntPos2 + FoundLen;

            Inc(LIntDone);


            if not Bool(LIntDone mod 200) then
              with StatusBar1 do
              begin
                ProgressStatus := Get_Percent(LIntPos2, DataSize);
                Update;
              end;
          until IsEscOrMenuPressed or dlgFindReplace.Cancelled;
        finally
          _EndReplace;
        end;

      finally
      end;

    finally
      OnChange := FOldChange;
      UndoEndUpdate;
    end;

    if LIntDone = 0 then
      raise Exception.Create(STR_NOT_FOUND)
    else
      if LIntPosLast <> -1 then
      begin
        if lenrep = 0 then
          Seek(LIntPosLast, soFromBeginning)
        else
        begin
          try
            SelStart := lenrep - 1 + LIntPosLast;
          except
            SelStart := DataSize -1;
          end;
          SelEnd := LIntPosLast;
        end;
        KeepSearchPlace(LIntPosLast, BoolInSelection, LFirst, LLast + DataSize - LOldSize);
      end;
    MsgDlg(mdInfo, Format(STR_NUM_REPLACED, [LIntDone]), IDH_NUM_REPLACED_MB);
  finally
    ProgressStatus := -1;
    Update;
    Screen.Cursor := cr;
    UpdateFindReplaceDialog;
  end;
  AddFindReplaceMacro(CurrentHEditor, FFindReplaceRec, True, True);
end;


procedure TfmTinyHexer1Main.FindButtonClick(Sender: TObject;
  var CanReplace: boolean);
begin
  CanReplace := False;
  with TdlgFindReplace(Sender) do
    GetFindOptions(FFindReplaceRec);
  DoFind;
  if HasCurrentHChild then
    with CurrentHEditor do
      CanReplace := (DataSize > 0) and (not ReadOnlyView)
end;

procedure TfmTinyHexer1Main.FindStoreButtonClick(Sender: TObject;
  var CanReplace: boolean);
begin
  CanReplace := False;
  with TdlgFindReplace(Sender) do
    GetFindOptions(FFindStoreRec);
  DoFindAllAndStore(TDlgFindReplace(Sender));
end;

procedure TfmTinyHexer1Main.SetNumber_Format(const Format: TNumberFormat);
begin
  uDataConv.SetNumber_Format(Format);
  if not (csDestroying in ComponentState) then
    Tell(meNumberFormat)
end;



procedure TfmTinyHexer1Main.acEditFindNextExecute(Sender: TObject);
begin
  DoFind;
end;

procedure TfmTinyHexer1Main.UpdateFindReplaceDialog;
begin
  if HavedlgFindReplace then
    dlgFindReplace.HitSelected(HasCurrentHChild and not CurrentHEditor.ReadOnlyView and
        (FFindReplaceRec.ResFlags[3] = 0) and
        (CurrentHEditor =
        Pointer(PtrUInt(FFindReplaceRec.ResFlags[0]))) and (CurrentHEditor.SelStart =
        FFindReplaceRec.ResFlags[1]) and (CurrentHEditor.SelCount =
        FFindReplaceRec.ResFlags[2]));
end;

procedure TfmTinyHexer1Main.ReplaceButtonClick(Sender: TObject);
begin
  with TdlgFindReplace(Sender) do
  begin
    // the text may be another one than that of the last search, or there was none
    GetFindOptions(FFindReplaceRec);
    GetReplaceOptions(FFindReplaceRec);
  end;
  DoCheckReplace;
end;

procedure TfmTinyHexer1Main.acToolsExecuteScriptExecute(Sender: TObject);
var
  s, s1: string;
begin
  if _LOpenDialog(STR_OPEN_SCRIPT_TITLE, STR_OPEN_SCRIPT_FILTER, s) then
  begin
    if not ExtractScriptArg(s1) then
      s1 := '';
    ExecuteScript(s, s1, akOwnScript);
    TAction(Sender).AddParameter(s);
    if s1 <> '' then
      TAction(Sender).AddParameter(s1);
  end;
end;

procedure TfmTinyHexer1Main.CollectCurrentDiffBlocks;

  function FindBitSet(pos: Int64; bIsSet: boolean): Int64;
  begin
    Result := pos;
    repeat
      if Result >= CurrentHEditor.DataSize then
      begin
        Result := -1;
        Break;
      end;
      if CurrentHChild.DiffBits[Result] = bIsSet then
        Break
      else
        Inc(Result);
    until False;
  end;

var
  startBlock, endBlock: Int64;
begin
  // still those of this comparison
  if (FDiffBlocksVersion = CurrentHChild.DiffVersion) and
    (FDiffBlocksSize = CurrentHEditor.DataSize) then
    Exit;
  FDiffBlocksVersion := CurrentHChild.DiffVersion;
  FDiffBlocksSize := CurrentHEditor.DataSize;
  FCurrentDiffBlocks.Clear;
  endblock := -1;
  with CurrentHChild, CurrentHEditor do
    if HasDiffBits and (DataSize > 0) then
      repeat
        startblock := FindBitSet(endblock + 1, True);
        if startblock > -1 then
        begin
          endblock := FindBitSet(startblock + 1, False);
          if endblock > -1 then
            FCurrentDiffBlocks.Add(IntToStr(startblock) + '=' +
              IntToStr(endblock - 1))
          else
          begin
            FCurrentDiffBlocks.Add(IntToStr(startblock) + '=' +
              IntToStr(DataSize - 1));
            startblock := -1;
          end;
        end;
      until startblock = -1;
end;

procedure TfmTinyHexer1Main.acViewNumberHexExecute(Sender: TObject);
begin
  SetNumber_Format(nfHex);
end;

procedure TfmTinyHexer1Main.acViewNumberDecExecute(Sender: TObject);
begin
  SetNumber_Format(nfDec);
end;

procedure TfmTinyHexer1Main.acViewNumberOctExecute(Sender: TObject);
begin
  SetNumber_Format(nfOct);
end;

procedure TfmTinyHexer1Main.acViewNumberOctUpdate(Sender: TObject);
begin
  TAction(Sender).Checked := Number_Format = nfOct;
end;

procedure TfmTinyHexer1Main.acViewNumberDecUpdate(Sender: TObject);
begin
  TAction(Sender).Checked := Number_Format = nfDec;
end;

procedure TfmTinyHexer1Main.acViewNumberHexUpdate(Sender: TObject);
begin
  TAction(Sender).Checked := Number_Format = nfHex;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetOctUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with TAction(Sender) do
    begin
      Enabled := True;
      Checked := CurrentHChild.OffsetFormat = nfOct;
    end;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetDecUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with TAction(Sender) do
    begin
      Enabled := True;
      Checked := CurrentHChild.OffsetFormat = nfDec;
    end;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetHexUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with TAction(Sender) do
    begin
      Enabled := True;
      Checked := CurrentHChild.OffsetFormat = nfHex;
    end;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetNoneUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with TAction(Sender) do
    begin
      Enabled := True;
      Checked := CurrentHChild.OffsetFormat = nfNone;
    end;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetOctExecute(Sender: TObject);
begin
  CurrentHChild.OffsetFormat := nfOct;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetDecExecute(Sender: TObject);
begin
  CurrentHChild.OffsetFormat := nfDec;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetHexExecute(Sender: TObject);
begin
  CurrentHChild.OffsetFormat := nfHex;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetNoneExecute(Sender: TObject);
begin
  CurrentHChild.OffsetFormat := nfNone;
end;



procedure TfmTinyHexer1Main.Plugin_CloseFile(Sender: TCustomPlugin; const
  Handle: THandle);
var
  s: string;
begin
  with FOpenFiles[Handle] do
    if ((_Access and GENERIC_WRITE) <> 0) and (_Type = ftClipBoard) then
    begin
      SetString(s, PChar(_Buffer.Memory), _Buffer.size);
      if Length(s) > 0 then
      begin
        _Writer.Put(_ClipFormat, s);
      end;
      _Writer.Free;
      _Buffer.Free;
    end
    else if _Type = ftStructureBrowser then
      fmStructView.CloseBrowser
    else if _Type in [ftBuffer, ftClipboard] then
      _Buffer.Free;
end;

procedure TfmTinyHexer1Main.Plugin_OpenFile(Sender: TCustomPlugin; const FName:
  string; const Disp: TPluginFileModes;
  var Handle: THandle);

  function GetAccess: Cardinal;
  begin
    Result := 0;
    if (pfmCreate in Disp) or (pfmWrite in Disp) then
      Result := GENERIC_WRITE;
    if (pfmRead in Disp) then
      Result := Result or GENERIC_READ;
  end;

const
  WINDOW_FILE = 'window:'; // and the number
var
  Writer: TClipWriter;
  E: TCustomTHHexEditor;
  ch: TfmChild;
  s: string;
begin
  try
    Handle := INVALID_HANDLE_VALUE;
    if (UpperCase(FName) = '::NEW') and (pfmCreate in Disp) then
    begin
      E := NewEditorWindow('', True);
      TTHHexEditorEx(E).InsertMode := True;
      Tell(meEditorOpened, E);
      SetLength(FOpenFiles, Length(FOpenFiles) + 1);
      Handle := Pred(Length(FOpenFiles));
      with FOpenFiles[Handle] do
      begin
        _Editor := E;
        _DPosition := 0;
        _Access := GetAccess;
        _Type := ftHexEditor;
      end;
    end
    else if (UpperCase(FName) = '::CURRENT') then
    begin
      E := CurrentHEditor;
      SetLength(FOpenFiles, Length(FOpenFiles) + 1);
      Handle := Pred(Length(FOpenFiles));
      with FOpenFiles[Handle] do
      begin
        _Editor := E;
        _DPosition := 0;
        _Access := GetAccess;
        _Type := ftHexEditor;
      end;
    end
    else if (UpperCase(FName) = '::EDITOR') then
    begin
      E := nil; // current editor
      SetLength(FOpenFiles, Length(FOpenFiles) + 1);
      Handle := Pred(Length(FOpenFiles));
      with FOpenFiles[Handle] do
      begin
        _Editor := E;
        _DPosition := 0;
        _Access := GetAccess;
        _Type := ftHexEditor;
      end;
    end
    else if (UpperCase(FName) = '::CLIPBOARD') then
    begin
      E := nil; // current editor
      Writer := nil;
      if GetAccess and GENERIC_WRITE <> 0 then
        Writer := TClipWriter.Create;
      s := '';
      if GetAccess and GENERIC_READ <> 0 then
      try
        s := ClipText; // lcl clipboard text is utf-8
      except
        Writer.Free;
        raise;
      end;
      SetLength(FOpenFiles, Length(FOpenFiles) + 1);
      Handle := Pred(Length(FOpenFiles));
      with FOpenFiles[Handle] do
      begin
        _Writer := Writer;
        _Editor := E;
        _Access := GetAccess;
        _Type := ftClipboard;
        _Buffer := TMemoryStream.Create;
        _ClipFormat := CF_TEXT;
        if (_Access and GENERIC_READ) <> 0 then
        begin
          _Buffer.Write(s[1], Length(s));
          _Buffer.Position := 0;
        end;
      end;
    end
    else if (UpperCase(FName) = '::BROWSER') then
    begin
      SetLength(FOpenFiles, Length(FOpenFiles) + 1);
      Handle := Pred(Length(FOpenFiles));
      with FOpenFiles[Handle] do
      begin
        _Editor := nil;
        _DPosition := 0;
        _Access := GetAccess;
        _Type := ftStructureBrowser;
      end;
      if TfmStructView.IsMade then
        fmStructView.OpenBrowser;
    end
    else if (UpperCase(FName) = '::BUFFER') then
    begin
      SetLength(FOpenFiles, Length(FOpenFiles) + 1);
      Handle := Pred(Length(FOpenFiles));
      with FOpenFiles[Handle] do
      begin
        _Editor := nil;
        _Access := GENERIC_READ or GENERIC_WRITE;
        _Type := ftBuffer;
        _Buffer := TMemoryStream.Create;
      end;
    end
    else
    begin
      s := Copy(Fname, 3, MaxInt);
      if AnsiStartsText(WINDOW_FILE, s) then
      begin
        E := nil;
        ch := WindowByNumber(StrToInt64Def(Copy(s, Length(WINDOW_FILE) + 1, MaxInt), 0));
        if ch <> nil then
          E := ch.Editor;
      end
      else
        E := FindChildEditor(s, False);
      if E = nil then
        Sender.Error(STR_ERR_SCRIPT_WINDOW, s, USER_ERROR_PRG_EDITOR);

      SetLength(FOpenFiles, Length(FOpenFiles) + 1);
      Handle := Pred(Length(FOpenFiles));
      with FOpenFiles[Handle] do
      begin
        _Editor := E;
        _DPosition := 0;
        _Access := GetAccess;
        _Type := ftHexEditor;
      end;
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on EClipboardBusy do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;

procedure TfmTinyHexer1Main.Plugin_ReadFile(Sender: TCustomPlugin; const Handle:
  THandle; var Buffer; const cSize: Cardinal; var cRead: Cardinal);
var
  Ed: TCustomTHHexEditor;
begin
  try
    with FOpenFiles[Handle] do
    begin
      if (_Access and GENERIC_READ) = 0 then
        cRead := 0
      else
      begin
        case _Type of
          ftBuffer, ftClipboard: cRead := _Buffer.Read(Buffer, cSize);
          ftStructureBrowser: Sender.Error(STR_ERR_BROWSERFILE,
              USER_ERROR_PRG_FILE_BROWSER);
          ftHexEditor:
            begin
              Ed := _Editor;
              if Ed = nil then
                Ed := CurrentHEditor;
              EditorFileRead(Sender, Ed, _DPosition, Buffer, cSize, cRead);
            end;
        end;
      end;
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;


procedure TfmTinyHexer1Main.Plugin_GetFileLineAt(Sender: TCustomPlugin; const
  Handle: THandle;
  const Offset: Int64; var sOffs, sHex: string; var sChars: widestring);
var
  e: TCustomTHHexEditor;
begin
  sOffs := '';
  sHex := '';
  sChars := '';
  try
    with FOpenFiles[Handle] do
    begin
      if ((_Access and GENERIC_READ) = GENERIC_READ) and (_Type = ftHexEditor)
        then
      begin
        e := _Editor;
        if e = nil then
          e := CurrentHEditor;
        if (not Assigned(e)) or (not (e is TTHHexEditorEx)) then
          Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
        if Offset = -1 then
        begin
          sOffs := e.RulerString;
          sHex := e.RulerCharString;
        end
        else
          DisplayRow(e as TTHHexEditorEx, Offset, sOffs, sHex, sChars);
      end
      else
        Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;

procedure TfmTinyHexer1Main.Plugin_GetFileColorsAt(Sender: TCustomPlugin;
  const Handle: THandle; const Offset, Start: Int64; const CharPane: boolean;
  var Fore, Back: cardinal);
var
  e: TCustomTHHexEditor;
begin
  try
    with FOpenFiles[Handle] do
    begin
      if ((_Access and GENERIC_READ) = GENERIC_READ) and (_Type = ftHexEditor)
        then
      begin
        e := _Editor;
        if e = nil then
          e := CurrentHEditor;
        if (not Assigned(e)) or (not (e is TTHHexEditorEx)) then
          Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
        DisplayColors(e as TTHHexEditorEx, Offset, Start, CharPane, Fore, Back);
      end
      else
        Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;


{ what a buffer grows by is zero, like in a file on disk }
procedure SizeBuffer(const ABuffer: TMemoryStream; const NewSize: Int64);
var
  Old: Int64;
begin
  if NewSize < 0 then
    raise ERangeError.CreateFmt(STR_ERR_FILE_SIZE, [NewSize]);
  Old := ABuffer.Size;
  ABuffer.Size := NewSize;
  if NewSize > Old then
    FillChar((PByte(ABuffer.Memory) + Old)^, NewSize - Old, 0);
end;

procedure TfmTinyHexer1Main.Plugin_SeekFile(Sender: TCustomPlugin; const Handle:
  THandle; const Offset: Int64; const View: Integer; var Position: Int64);
var
  Ed: TCustomTHHexEditor;
  i: int64;

  { a target before the start leaves the position as it is, like a file on disk }
  function Target(const Current, Size: Int64): Int64;
  begin
    case View of
      FILE_BEGIN: Result := Offset;
      FILE_CURRENT: Result := Current + Offset;
      FILE_END: Result := Size + Offset;
    else
      Result := Current;
    end;
    if Result < 0 then
      Result := Current;
  end;

begin
  try
    with FOpenFiles[Handle] do
    begin
      case _Type of
        ftStructureBrowser: Sender.Error(STR_ERR_BROWSERFILE,
            USER_ERROR_PRG_FILE_BROWSER);
        ftClipBoard, ftBuffer:
          begin
            i := Target(_Buffer.Position, _Buffer.Size);
            if i > _Buffer.Size then
              SizeBuffer(_Buffer, i);
            Position := _Buffer.Seek(i, soBeginning);
          end;
        ftHexEditor:
          begin
            Ed := _Editor;
            if Ed = nil then
              Ed := CurrentHEditor;
            if not Assigned(Ed) then
              Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
            with ED do
            begin
              i := Target(_DPosition, DataSize);
              if (i > DataSize) and (Bool(_Access and GENERIC_WRITE))
                then
                DataSize := i;
              _DPosition := i;
              Position := i;
            end;
          end;
      end;
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;

procedure TfmTinyHexer1Main.Plugin_SetFileSize(Sender: TCustomPlugin;
  const Handle: THandle; const NewSize: int64);
var
  Ed: TCustomTHHexEditor;
begin
  try
    with FOpenFiles[Handle] do
    begin
      if (_Access and GENERIC_WRITE) = 0 then
        Sender.Error(STR_ERR_READONLY, PLUGIN_ERROR_FILE_CANNOT_WRITE);
      case _Type of
        ftStructureBrowser: Sender.Error(STR_ERR_BROWSERFILE,
            USER_ERROR_PRG_FILE_BROWSER);
        ftClipBoard, ftBuffer:
          begin
            SizeBuffer(_Buffer, NewSize);
            _Buffer.Position := NewSize;
          end;
        ftHexEditor:
          begin
            Ed := _Editor;
            if Ed = nil then
              Ed := CurrentHEditor;
            // read-only view: no new size either
            EditorFileSetSize(Sender, Ed, _dPosition, NewSize);
          end;
      end;
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;

const
  // the properties of ::browser
  STRUCT_PROPS: array[0..6] of string = ('RAW', 'ACCEPTTAGS', 'LEFT', 'TOP', 'HEIGHT',
    'WIDTH', 'VISIBLE');
  // the properties of an editor that belong to its window
  WINDOW_PROPS: array[0..6] of string = ('ABSOLUTEPOSITION', 'PINNED', 'WINDOWPLACE',
    'MAXIMIZED', 'COLORSLIGHT', 'COLORSDARK', 'VIEWSETTINGS');
  // these only change what is seen
  VIEW_PROPS: array[0..6] of string = ('PINNED', 'WINDOWPLACE', 'MAXIMIZED', 'TOPPOSITION',
    'BOOKMARKS', 'COLORSLIGHT', 'COLORSDARK');

{ the properties of the structure viewer and VIEW_PROPS only change a window; the others stay
  unknown and are asked for ("Modified" of an editor can lose data) }
procedure TfmTinyHexer1Main.Plugin_FilePropEffect(Sender: TCustomPlugin;
  const Handle: THandle; const PropName: string; out Effects: TCmdEffects;
  out Target: string);
const
  TARGETS: array[TSFileType] of string = ('an editor', 'the clipboard',
    'the structure viewer', 'a buffer');
begin
  Effects := [];
  Target := TARGETS[FOpenFiles[Handle]._Type];
  if ((FOpenFiles[Handle]._Type = ftStructureBrowser) and
    (AnsiIndexText(PropName, STRUCT_PROPS) >= 0)) or
    ((FOpenFiles[Handle]._Type = ftHexEditor) and
    ((AnsiIndexText(PropName, VIEW_PROPS) >= 0) or (Modules.WithFileProp(PropName) <> nil))) then
    Effects := [ceUiControl]
  // the size of the data: like FILEWRITE there (an import into a new editor)
  else if SameText(PropName, 'SIZE') and (FOpenFiles[Handle]._Type = ftHexEditor) then
    Effects := [ceEditorWrite]
  else if SameText(PropName, 'SIZE') and (FOpenFiles[Handle]._Type = ftBuffer) then
    Effects := [ceCompute];
end;

procedure TfmTinyHexer1Main.Plugin_SetFileProp(Sender: TCustomPlugin;
  const Handle: THandle; const PropName: string; const Prop: TPluginVar);
var
  Ed: TCustomTHHexEditor;
  Child: TfmChild;
  Settings: string;
  Module: TModule;
begin
  try
    with FOpenFiles[Handle] do
    begin
      if PropName = 'CLIPBOARD' then
        _ClipFormat := Sender.OrdinalVarValue(Prop)
      else
        case _Type of
          ftStructureBrowser:
            case AnsiIndexText(PropName, STRUCT_PROPS) of
              0: fmStructView.RawMode := Sender.OrdinalVarValue(Prop) <> 0;
              1: fmStructView.AcceptTags := Sender.OrdinalVarValue(Prop) <> 0;
              2: fmStructView.Left := Sender.OrdinalVarValue(Prop);
              3: fmStructView.Top := Sender.OrdinalVarValue(Prop);
              4: fmStructView.ClientHeight := Sender.OrdinalVarValue(Prop);
              5: fmStructView.ClientWidth := Sender.OrdinalVarValue(Prop);
              6:
                if Sender.OrdinalVarValue(Prop) <> 0 then
                  ToolDock.ShowForm(fmStructView)
                else
                  fmStructView.Visible := False;
            else
              Sender.Error(STR_ERR_INVALIDPROP, PropName,
                PLUGIN_ERROR_PROPERTY);
            end;
          ftClipBoard, ftBuffer:
            begin
              Sender.Error(STR_ERR_INVALIDPROP, PropName, PLUGIN_ERROR_PROPERTY)
            end;
          ftHexEditor:
            begin
              Ed := _Editor;
              if Ed = nil then
                Ed := CurrentHEditor;
              if not Assigned(Ed) then
                Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
              Child := TfmChild(ED.Parent);
              case AnsiIndexText(PropName, WINDOW_PROPS) of
                0: Child.AbsolutePosition := Sender.OrdinalVarValue(Prop);
                1: SetPinned(Child, Sender.OrdinalVarValue(Prop) <> 0);
                2:
                  if not Child.SetPlaceText(Sender.TextVarValue(Prop)) then
                    Sender.Error(STR_UT_BAD_PROP_VALUE, PropName, PLUGIN_ERROR_PROPERTY);
                3: Child.SetAllMaximized(Sender.OrdinalVarValue(Prop) <> 0);
                4, 5: SetFileColors(Child, SameText(PropName, 'COLORSDARK'), Sender,
                  PropName, Prop);
                6:
                  begin
                    Settings := Sender.TextVarValue(Prop);
                    if Pos('OffsetIndex=', Settings) = 0 then
                      Sender.Error(STR_UT_BAD_PROP_VALUE, PropName, PLUGIN_ERROR_PROPERTY);
                    Child.Properties := EditorReplaceColors(Settings, ChildColors(Child));
                    Child.Editor.Invalidate;
                  end;
              else
                Module := Modules.WithFileProp(PropName);
                if Module = nil then
                  SetEditorProperty(Sender, ED, PropName, Prop)
                else if not Module.SetFileProp(PropName, ED, Sender.TextVarValue(Prop)) then
                  Sender.Error(STR_UT_BAD_PROP_VALUE, PropName, PLUGIN_ERROR_PROPERTY);
              end;
            end;
        end;
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;

procedure TfmTinyHexer1Main.Plugin_GetFileProp(Sender: TCustomPlugin;
  const Handle: THandle; const PropName: string; var Prop: TPluginVar);
var
  Ed: TCustomTHHexEditor;
  Module: TModule;

  procedure PutText(const S: string);
  begin
    Prop.Kind := vkText;
    Prop._Tag.HasTag := False;
    Prop.T_Value := S;
  end;

  procedure PutNumber(N: Int64);
  begin
    Prop.Kind := vkSigQWORD;
    Prop._Tag.HasTag := False;
    Prop.SQ_Value := N;
  end;

begin
  try
    with FOpenFiles[Handle] do
    begin
      if PropName = 'CLIPBOARD' then
      begin
        Prop.Kind := vkSigQWORD;
        Prop._Tag.HasTag := False;
        Prop.SQ_Value := 0;
        if _Type = ftClipBoard then
          Prop.SQ_Value := _ClipFormat;
      end
      else
        case _Type of
          ftStructureBrowser:
            begin
              case AnsiIndexText(PropName, STRUCT_PROPS) of
                0:
                  begin
                    Prop.Kind := vkByte;
                    Prop._Tag.HasTag := False;
                    if fmStructView.RawMode then
                      Prop.B_Value := 1
                    else
                      Prop.B_Value := 0;
                  end;
                1:
                  begin
                    Prop.Kind := vkByte;
                    Prop._Tag.HasTag := False;
                    if fmStructView.AcceptTags then
                      Prop.B_Value := 1
                    else
                      Prop.B_Value := 0;
                  end;
                2:
                  begin
                    Prop.Kind := vkSigQWORD;
                    Prop._Tag.HasTag := False;
                    Prop.SQ_Value := fmStructView.Left;
                  end;
                3:
                  begin
                    Prop.Kind := vkSigQWORD;
                    Prop._Tag.HasTag := False;
                    Prop.SQ_Value := fmStructView.Top;
                  end;
                4:
                  begin
                    Prop.Kind := vkSigQWORD;
                    Prop._Tag.HasTag := False;
                    Prop.SQ_Value := fmStructView.ClientHeight;
                  end;
                5:
                  begin
                    Prop.Kind := vkSigQWORD;
                    Prop._Tag.HasTag := False;
                    Prop.SQ_Value := fmStructView.ClientWidth;
                  end;
                6:
                  begin
                    Prop.Kind := vkByte;
                    Prop._Tag.HasTag := False;
                    if fmStructView.Visible then
                      Prop.B_Value := 1
                    else
                      Prop.B_Value := 0;
                  end;
              else
                Sender.Error(STR_ERR_INVALIDPROP, PropName,
                  PLUGIN_ERROR_PROPERTY);
              end;
            end;
          ftClipBoard, ftBuffer:
            begin
              // neither file, disk nor process, as a new window
              if AnsiSameText(PropName, 'SOURCEKIND') then
                PutText('')
              else
                Sender.Error(STR_ERR_INVALIDPROP, PropName, PLUGIN_ERROR_PROPERTY)
            end;
          ftHexEditor:
            begin
              Ed := _Editor;
              if Ed = nil then
                Ed := CurrentHEditor;
              if not Assigned(Ed) then
                Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
              case AnsiIndexText(PropName, ['ABSOLUTEPOSITION', 'ABSOLUTESIZE',
                'ABSOLUTEOFFSET', 'PINNED', 'WINDOWPLACE', 'MAXIMIZED', 'COLORSLIGHT',
                'COLORSDARK', 'SOURCEKIND', 'SOURCENAME', 'SOURCESTART', 'SOURCECOUNT',
                'SOURCESECTORSIZE', 'VIEWSETTINGS']) of
                13: PutText(EditorReplaceColors(TfmChild(ED.Parent).Properties, ''));
                6: PutText(TfmChild(ED.Parent).ColorsLight);
                7: PutText(TfmChild(ED.Parent).ColorsDark);
                8: PutText(TfmChild(ED.Parent).SourceKind);
                9: PutText(TfmChild(ED.Parent).SourceName);
                10: PutNumber(TfmChild(ED.Parent).SourceStart);
                11: PutNumber(TfmChild(ED.Parent).SourceCount);
                12: PutNumber(TfmChild(ED.Parent).SourceSectorSize);
                3:
                  begin
                    Prop.Kind := vkByte;
                    Prop._Tag.HasTag := False;
                    Prop.B_Value := Ord(TfmChild(ED.Parent).Pinned);
                  end;
                4:
                  begin
                    Prop.Kind := vkText;
                    Prop._Tag.HasTag := False;
                    Prop.T_Value := TfmChild(ED.Parent).PlaceText;
                  end;
                5:
                  begin
                    Prop.Kind := vkByte;
                    Prop._Tag.HasTag := False;
                    Prop.B_Value := Ord(TfmChild(ED.Parent).GetAllMaximized);
                  end;
                0:
                  begin
                    Prop.Kind := vkSigQWORD;
                    Prop._Tag.HasTag := True;
                    Prop._Tag.Len := 0;
                    Prop.SQ_Value := TfmChild(ED.Parent).AbsolutePosition;
                    Prop._Tag.Pos := Prop.SQ_Value;
                  end;
                1:
                  begin
                    Prop.Kind := vkSigQWORD;
                    Prop._Tag.HasTag := False;
                    Prop.SQ_Value := TfmChild(ED.Parent).AbsoluteSize;
                  end;
                2:
                  begin
                    Prop.Kind := vkSigQWORD;
                    Prop._Tag.HasTag := False;
                    Prop.SQ_Value := TfmChild(ED.Parent).AbsoluteOffset;
                  end;
              else
                Module := Modules.WithFileProp(PropName);
                if Module = nil then
                  GetEditorProperty(Sender, ED, Prop, PropName)
                else
                  PutText(Module.FileProp(PropName, ED));
              end;
            end;
        end;
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;

procedure TfmTinyHexer1Main.Plugin_WriteFile(Sender: TCustomPlugin; const
  Handle: THandle; const Buffer; const cSize: Cardinal; var cWritten: Cardinal);
var
  Ed: TCustomTHHexEditor;
begin
  try
    with FOpenFiles[Handle] do
    begin
      if (_Access and GENERIC_WRITE) = 0 then
        cWritten := 0
      else
      begin
        case _Type of
          ftStructureBrowser:
            with Sender do
            begin
              cWritten := cSize;
              if Sender is TScript then
                fmStructView.WriteVarToBrowser(TScript(Sender).WriteVar)
              else
                fmStructView.WriteBufferToBrowser(Buffer, cSize);
            end;
          ftClipBoard, ftBuffer: cWritten := _Buffer.Write(Buffer, cSize);
          ftHexEditor:
            begin
              Ed := _Editor;
              if Ed = nil then
                Ed := CurrentHEditor;
              // the protection of the window counts for scripts, too
              EditorFileWrite(Sender, Ed, _dPosition, Buffer, cSize, cWritten);
            end;
        end;
      end;
    end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;

procedure TfmTinyHexer1Main.Plugin_GetFileBuffer(Sender: TCustomPlugin; const Handle: THandle;
  var Buffer: Pointer; var Size: Int64);
var
  Ed: TCustomTHHexEditor;
begin
  try
    with FOpenFiles[Handle] do
      case _Type of
        ftClipboard,
        ftBuffer:
        begin
          Buffer := _Buffer.Memory;
          Size := _Buffer.Size;
        end;
        ftHexEditor:
        begin
          Ed := _Editor;
          if Ed = nil then
            Ed := CurrentHEditor;
          EditorFileGetBuffer(Sender, Ed, Buffer, Size);
        end
      else
        Sender.TypeMismatchError;
      end;
  except
    on E: EPlugin do
      raise;
    on EPermitDenied do
      raise;
    on E: Exception do
      raise EPlugin.Create_Error(E.Message, PLUGIN_ERROR_UNKNOWN,
        Sender.ErrorLine);
  end;
end;


procedure TfmTinyHexer1Main.UMKEYUPDATEMACROPOS(var Msg: TMessage);
begin
  UpdateKeyMacroPosition(Msg.WParam = 0);
end;


procedure TfmTinyHexer1Main.SetPluginEvents(Plugin: TCustomPlugin);
begin
  with Plugin do
  begin
    OnOpenFile := Plugin_OpenFile;
    OnCloseFile := Plugin_CloseFile;
    OnReadFile := Plugin_ReadFile;
    OnWriteFile := Plugin_WriteFile;
    OnSeekFile := Plugin_SeekFile;
    OnSetFileSize := Plugin_SetFileSize;
    OnSetFileProp := Plugin_SetFileProp;
    OnFilePropEffect := Plugin_FilePropEffect;
    OnGetFileProp := Plugin_GetFileProp;
    OnProgress := Ext_Progress;
    OnProc := Plugin_Proc;
    OnGetFileLineAt := Plugin_GetFileLineAt;
    OnGetFileColorsAt := Plugin_GetFileColorsAt;
    OnGetFileBuffer := Plugin_GetFileBuffer;

    ClearExtFuncs;
    AddHostFunc(Plugin, 'ASKFINDOPTIONS', PluginFunc_AskFindOptions);
    AddHostFunc(Plugin, 'CURRENTFILE', PluginFunc_CurrentFile, PluginSetVar_CurrentFile);
    AddHostFunc(Plugin, 'CURRENTWINDOW', PluginFunc_CurrentWindow, PluginSetVar_CurrentWindow);
    AddHostFunc(Plugin, 'WINDOWS', PluginFunc_Windows);
    AddHostFunc(Plugin, 'WINDOWTITLE', PluginFunc_WindowTitle);
    AddHostFunc(Plugin, 'COMPARE_COUNT', PluginFunc_Compare_Count);
    AddHostFunc(Plugin, 'COMPARE_START', PluginFunc_Compare_Start);
    AddHostFunc(Plugin, 'COMPARE_END', PluginFunc_Compare_End);
    AddHostFunc(Plugin, 'FILE_COUNT', PluginFunc_File_Count);
    AddHostFunc(Plugin, 'FILES', PluginFunc_Files);
    AddHostFunc(Plugin, 'POSITION_COUNT', PluginFunc_Position_Count);
    AddHostFunc(Plugin, 'POSITIONS', PluginFunc_Positions);
    AddHostFunc(Plugin, 'POSITION_DESC', PluginFunc_Positions_Desc, PluginSetVar_PositionsDesc);
    AddHostFunc(Plugin, 'POSITION_ADD', PluginFunc_Positions_Add);
    AddHostFunc(Plugin, 'POSITION_SELECTED', PluginFunc_Positions_Selected);
    AddHostFunc(Plugin, 'SELECTEDITORFILE', PluginFunc_SelectEditorFile);
    AddHostFunc(Plugin, 'NODIALOGS', PluginFunc_NoDialogs);
    AddHostFunc(Plugin, 'TEXTLINECOUNT', PluginFunc_TextLineCount);
    AddHostFunc(Plugin, 'TEXTLINE', PluginFunc_TextLine);
    AddHostFunc(Plugin, 'TEXTREPLACE', PluginFunc_TextReplace);
    AddHostFunc(Plugin, 'ASKSAVEFILENAME', PluginFunc_AskSaveFileName);
    AddHostFunc(Plugin, 'ASKOPENFILENAME', PluginFunc_AskOpenFileName);
    AddHostFunc(Plugin, 'INPUT', PluginFunc_InputQuery);
    AddHostFunc(Plugin, 'INPUTNUMBER', PluginFunc_NumberInputQuery);
    AddHostFunc(Plugin, 'GETTEMPFILENAME', PluginFunc_GetTempFileName);
    AddHostFunc(Plugin, 'ASKDIRECTORY', PluginFunc_AskDirectory);
    AddHostFunc(Plugin, 'INSTANCE_FIND', PluginFunc_Instance_Find);
    AddHostFunc(Plugin, 'INSTANCE_START', PluginFunc_Instance_Start);
    AddHostFunc(Plugin, 'INSTANCE_NAME', PluginFunc_Instance_Name,
      PluginSetVar_Instance_Name, [ceUiControl]);
    AddHostFunc(Plugin, 'ESCAPEHTML', PluginFunc_EscapeHtml);
    AddHostFunc(Plugin, 'BASE64ENCODE', PluginFunc_Base64Encode);
    AddHostFunc(Plugin, 'BASE64DECODE', PluginFunc_Base64Decode);
    AddHostFunc(Plugin, 'VIEWROW', PluginFunc_ViewRow);
    AddHostFunc(Plugin, 'NUMBERTEXT', PluginFunc_NumberText);
    AddHostFunc(Plugin, 'TOOLWINDOW_COUNT', PluginFunc_ToolWindow_Count);
    AddHostFunc(Plugin, 'TOOLWINDOWS', PluginFunc_ToolWindows);
    AddHostFunc(Plugin, 'TOOLWINDOW', PluginFunc_ToolWindow);
    AddHostFunc(Plugin, 'TOOLWINDOW_LAYOUT', PluginFunc_ToolWindow_Layout,
      PluginSetVar_ToolWindow_Layout, [ceUiControl]);
    AddHostFunc(Plugin, 'EDITOR_COLORS_LIGHT', PluginFunc_Colors_Light,
      PluginSetVar_Colors_Light, [ceUiControl]);
    AddHostFunc(Plugin, 'EDITOR_COLORS_DARK', PluginFunc_Colors_Dark,
      PluginSetVar_Colors_Dark, [ceUiControl]);
    Modules.AddFunctions(Plugin);
  end;
end;

// a number in the number format of the program
procedure TfmTinyHexer1Main.PluginFunc_NumberText(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  Res.T_Value := Number2String(Plugin.OrdinalVarValue(Args[0]));
end;

procedure TfmTinyHexer1Main.PluginFunc_AskOpenFileName(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  sTit, sFilt, sDef: string;
begin
  Res.Kind := vkText;
  ClearScriptArgs;
  sTit := STR_OPEN_ANY_TITLE;
  sFilt := STR_OPENSAVE_ANY_FILTER;
  sDef := '';
  if Length(Args) > 0 then
    sTit := Plugin.TextVarValue(Args[0]);
  if Length(Args) > 1 then
    sFilt := Plugin.TextVarValue(Args[1]);
  if Length(Args) > 2 then
    sDef := Plugin.TextVarValue(Args[2]);
  if sTit = '' then
    sTit := STR_OPEN_ANY_TITLE;
  if sFilt = '' then
    sFilt := STR_OPENSAVE_ANY_FILTER;
  if not _LOpenDialog(sTit, sFilt, Res.T_Value, False, sDef) then
    Abort;
  Process_Messages;
end;

procedure TfmTinyHexer1Main.PluginFunc_InputQuery(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  sTit, sPro, sVal: string;
begin
  ClearScriptArgs;
  sTit := STR_INPUT;
  sPro := STR_INPUT;
  sVal := '';
  if Length(Args) = 1 then
    sPro := Plugin.TextVarValue(Args[0])
  else
  begin
    if Length(Args) > 0 then
      sTit := Plugin.TextVarValue(Args[0]);
    if Length(Args) > 1 then
      sPro := Plugin.TextVarValue(Args[1]);
    if Length(Args) > 2 then
      sVal := Plugin.TextVarValue(Args[2]);
  end;
  if not TextInputQuery(sTit, sPro, sVal) then
    Abort;
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  Res.T_Value := sVal;
  Process_Messages;
end;

procedure TfmTinyHexer1Main.PluginFunc_NumberInputQuery(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  sTit, sPro, sVal: string;
  iVal: int64;
  bMinus: boolean;
begin
  ClearScriptArgs;
  sTit := STR_INPUT_NUMBER;
  sPro := STR_INPUT_NUMBER;
  iVal := 0;
  if Length(Args) = 1 then
    sPro := Plugin.TextVarValue(Args[0])
  else
  begin
    if Length(Args) > 0 then
      sTit := Plugin.TextVarValue(Args[0]);
    if Length(Args) > 1 then
      sPro := Plugin.TextVarValue(Args[1]);
    if Length(Args) > 2 then
      iVal := Plugin.OrdinalVarValue(Args[2]);
  end;
  sVal := Number2String(iVal);
  if not CalcInputQuery(sTit, sPro, '-', sVal) or (sVal = '') or (sVal = '-')
    then
    Abort;
  Res.Kind := vkSigQWord;
  bMinus := sVal[1] = '-';
  if bMinus then
    Delete(sVal, 1, 1);
  iVal := CheckRadixToInt64(sVal);
  if bMinus then
    iVal := -iVal;
  Res._Tag.HasTag := False;
  Res.SQ_Value := iVal;
  Process_Messages;
end;


procedure TfmTinyHexer1Main.PluginFunc_AskDirectory(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  sTit, sSel: string;
begin
  Res.Kind := vkText;
  ClearScriptArgs;
  sTit := '';
  sSel := '';
  if Length(Args) > 0 then
    sTit := Plugin.TextVarValue(Args[0]);
  if Length(Args) > 1 then
    sSel := Plugin.TextVarValue(Args[1]);
  if not L_SelectDirectory(sTit, sSel, Res.T_Value) then
    Abort;
  Process_Messages;
end;

procedure TfmTinyHexer1Main.PluginFunc_GetTempFileName(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res.T_Value := GetTempName;
end;

procedure TfmTinyHexer1Main.PluginFunc_EscapeHTML(Plugin: TCustomPlugin; const
  Args:
  TPluginVars; var Res: TPluginVar); // 1-3
var
  b, c: byte;
  s: string;
  w: widestring;
begin
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  if Length(Args) > 1 then
    b := Plugin.OrdinalVarValue(Args[1])
  else
    b := 0;
  if Length(Args) > 2 then
    c := Plugin.OrdinalVarValue(Args[2])
  else
    c := 0;
  s := Plugin.TextVarValue(Args[0]);
  if (b <> 0) then
  begin
    SetString(w, PWideChar(PChar(s)), Length(s) div 2);
    Res.T_Value := QuoteHTML(w, c <> 0);
  end
  else
    Res.T_Value := QuoteHTML(s, c <> 0)
end;


// part, position, bytes [, @styles TEXT]: a row as the active window shows it
procedure TfmTinyHexer1Main.PluginFunc_ViewRow(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  Part: TRowPart;
  Styles: string;
begin
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  if (Length(Args) > 3) and (Plugin.RefVarValue(Args[3])^.Kind <> vkText) then
    Plugin.TypeMismatchError;
  if not FindRowPart(Plugin.TextVarValue(Args[0]), Part) then
    raise Exception.CreateFmt(STR_VIEWROW_PART, [Plugin.TextVarValue(Args[0])]);
  if CurrentEditor = nil then
    raise Exception.Create(STR_ERR_EDIT_NOEDITOR);
  Styles := '';
  if Length(Args) > 3 then
    Styles := Args[3].R_Value^.T_Value;
  Res.T_Value := ViewRow(CurrentEditor, Part, Plugin.OrdinalVarValue(Args[1]),
    Plugin.OrdinalVarValue(Args[2]), Styles);
  if Length(Args) > 3 then
    Args[3].R_Value^.T_Value := Styles;
end;

// data [, url-safe]
procedure TfmTinyHexer1Main.PluginFunc_Base64Encode(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  Res.T_Value := Base64Encode(Plugin.TextVarValue(Args[0]),
    (Length(Args) > 1) and (Plugin.OrdinalVarValue(Args[1]) <> 0));
end;

// text [, @wrong LONGWORD]: without it a wrong character is an error
procedure TfmTinyHexer1Main.PluginFunc_Base64Decode(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  Data: string;
  Wrong: Integer;
begin
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  if (Length(Args) > 1) and (Plugin.RefVarValue(Args[1])^.Kind <> vkLongWord) then
    Plugin.TypeMismatchError;
  if not Base64Decode(Plugin.TextVarValue(Args[0]), Data, Wrong) and (Length(Args) < 2) then
    raise Exception.CreateFmt(STR_BASE64_WRONG, [Wrong]);
  if Length(Args) > 1 then
    Args[1].R_Value^.L_Value := Wrong;
  Res.T_Value := Data;
end;

procedure TfmTinyHexer1Main.PluginFunc_AskFindOptions(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
const
  REF_KINDS: array[1..6] of TPluginVarKind = (vkText, vkByte, vkByte, vkText, vkByte, vkByte);
var
  dlg: TdlgFindReplace;
  i: integer;
  opts: TFindReplaceRec;
begin
  Res.Kind := vkByte;
  ClearScriptArgs;

  // parameter: "title" TEXT , @searchfor TEXT, @istext BYTE,
  // @ignorecase BYTE, @wildcard TEXT [, @textmode BYTE [, @wildcardischar BYTE]]

  // check the parameters
  for i := 1 to High(Args) do
    if Plugin.RefVarValue(Args[i])^.Kind <> REF_KINDS[i] then
      Plugin.TypeMismatchError;

  // AI script or /BATCH: Cancel, the variables stay unchanged
  if ScriptNoDialog(Plugin.Var2Text(Args[0])) then
  begin
    Res.B_Value := 0;
    Exit;
  end;

  dlg := TdlgFindReplace.Create(Application);
  with dlg do
  try
    Name := 'dlgAskFindOptions';
    NoReplace(false);
    NoSearchOrder(False);
    Caption := Plugin.Var2Text(Args[0]);
    btnClose.Caption := 'Cancel';
    OnFindButtonClick := ModalOK;
    if ShowModal <> mrOK then
      Res.B_Value := 0
    else
    begin
      Res.B_Value := 1;
      GetFindOptions(opts);
      // parameter: "title" TEXT , @searchfor TEXT, @istext BYTE,
      // @ignorecase BYTE, @wildcard TEXT [, @textmode BYTE [, @wildcardischar BYTE]]
      Args[1].R_Value^.T_Value := opts.StrTextToFind;
      if opts.BoolRegExp then
        Args[2].R_Value^.B_Value := 2
      else
      begin
        if opts.BoolFindText then
          Args[2].R_Value^.B_Value := 1
        else
          Args[2].R_Value^.B_Value := 0;
      end;
      if opts.BoolIgnoreCase then
        Args[3].R_Value^.B_Value := 1
      else
        Args[3].R_Value^.B_Value := 0;
      if opts.BoolUseWildcard then
        Args[4].R_Value^.T_Value := opts.StrWildcard
      else
        Args[4].R_Value^.T_Value := '';
      if Length(Args) > 5 then
        Args[5].R_Value^.B_Value := ScriptCharset(CurrentHEditor, opts.FindCharset);
      if Length(Args) > 6 then
        Args[6].R_Value^.B_Value := Ord(opts.BoolWildcardIsChar);
    end;
  finally
    Free;
  end;
end;

procedure TfmTinyHexer1Main.PluginFunc_AskSaveFileName(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  sTit, sFilt, sExt, sDef: string;
begin
  Res.Kind := vkText;
  ClearScriptArgs;
  sTit := STR_SAVE_ANY_TITLE;
  sFilt := STR_OPENSAVE_ANY_FILTER;
  if Length(Args) > 0 then
    sTit := Plugin.TextVarValue(Args[0]);
  if Length(Args) > 1 then
    sFilt := Plugin.TextVarValue(Args[1]);
  if Length(Args) > 2 then
    sExt := Plugin.TextVarValue(Args[2])
  else
    sExt := '';
  if Length(Args) > 3 then
    sDef := Plugin.TextVarValue(Args[3])
  else
    sDef := '';
  if sTit = '' then
    sTit := STR_SAVE_ANY_TITLE;
  if sFilt = ''
  then
    sFilt := STR_OPENSAVE_ANY_FILTER;
  while (sExt <> '') and (sExt[1] = '.') do
    Delete(sExt, 1, 1);
  if not _LSaveDialogExt(sTit, sFilt, Res.T_Value, sDef, sExt) then
    Abort;
  Process_Messages;
end;

procedure TfmTinyHexer1Main.PluginFunc_Compare_Count(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkLongWord;
  Res.L_Value := 0;
  if HasCurrentHChild and CurrentHChild.HasDiffBits then
  begin
    CollectCurrentDiffBlocks;
    Res.L_Value := FCurrentDiffBlocks.Count;
  end;
end;

procedure TfmTinyHexer1Main.PluginFunc_File_Count(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkLongWord;
  Res.L_Value := EditorChildCount;
end;

procedure TfmTinyHexer1Main.PluginFunc_Compare_End(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  // blocks are stored as start=end
  if HasCurrentHChild then
    CollectCurrentDiffBlocks;
  SetPositionVar(Res, StrToInt64(FCurrentDiffBlocks.ValueFromIndex[Plugin.CountVarValue(Args[0])]))
end;

procedure TfmTinyHexer1Main.PluginFunc_Compare_Start(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  if HasCurrentHChild then
    CollectCurrentDiffBlocks;
  SetPositionVar(Res, StrToInt64(FCurrentDiffBlocks.Names[Plugin.CountVarValue(Args[0])]))
end;

// in the order of the window bar, if there is one; nil: no such window
function TfmTinyHexer1Main.BarChild(AIndex: Integer): TfmChild;
begin
  if (AIndex < 0) or (AIndex >= EditorChildCount) then
    Result := nil
  else if tcWindows.Tabs.Count = EditorChildCount then
    Result := TfmChild(tcWindows.Tabs.Objects[AIndex])
  else
    Result := EditorChildren(AIndex);
end;

procedure TfmTinyHexer1Main.PluginFunc_Files(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  ch: TfmChild;
begin
  ch := BarChild(Plugin.CountVarValue(Args[0]));
  Res.Kind := vkText;
  if ch <> nil then
    Res.T_Value := ch.Caption
  else
    Res.T_Value := '';
end;

procedure TfmTinyHexer1Main.PluginFunc_Windows(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
var
  ch: TfmChild;
begin
  ch := BarChild(Plugin.CountVarValue(Args[0]));
  Res.Kind := vkLongWord;
  if ch <> nil then
    Res.L_Value := ch.Number
  else
    Res.L_Value := 0;
end;

procedure TfmTinyHexer1Main.PluginFunc_WindowTitle(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
var
  ch: TfmChild;
begin
  ch := WindowByNumber(Plugin.OrdinalVarValue(Args[0]));
  Res.Kind := vkText;
  if ch <> nil then
    Res.T_Value := ch.Caption
  else
    Res.T_Value := '';
end;

procedure TfmTinyHexer1Main.PluginFunc_CurrentWindow(Plugin: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkLongWord;
  if HasCurrentHChild then
    Res.L_Value := CurrentHChild.Number
  else
    Res.L_Value := 0;
end;

procedure TfmTinyHexer1Main.PluginSetVar_CurrentWindow(Plugin: TCustomPlugin; const Value: TPluginVar);
var
  ch: TfmChild;
begin
  ch := WindowByNumber(Plugin.OrdinalVarValue(Value));
  if ch = nil then
    Plugin.Error(STR_ERR_SCRIPT_WINDOW, Plugin.TextVarValue(Value), USER_ERROR_PRG_EDITOR);
  ch.BringToFront;
  ch.SetFocus;
end;

function TfmTinyHexer1Main.ToolWindowName(T: Integer): string;
begin
  if FTools[T].Action is TModuleItemAction then
    Result := TModuleItemAction(FTools[T].Action).Command
  else
    Result := Copy(FTools[T].Action.Name, 3, MaxInt);
  // the name of its command was taken
  if Result = '' then
    Result := FTools[T].Window.Key;
end;

procedure TfmTinyHexer1Main.PluginFunc_ToolWindow_Count(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkLongWord;
  Res.L_Value := Length(FTools);
end;

procedure TfmTinyHexer1Main.PluginFunc_ToolWindows(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  i: Integer;
begin
  Res.Kind := vkText;
  i := Plugin.CountVarValue(Args[0]);
  if (i >= 0) and (i < Length(FTools)) then
    Res.T_Value := ToolWindowName(i)
  else
    Res.T_Value := '';
end;

{ the window with the focus of the program; also while another program is in
  front (an ai tool), it gets the focus back then }
function FocusedForm(Main: TForm): TCustomForm;
var
  F: HWND;
  C: TWinControl;
begin
  F := GetFocus;
  if F <> 0 then
    C := FindOwnerControl(F)
  else if Screen.ActiveCustomForm <> nil then
  begin
    C := Screen.ActiveCustomForm.ActiveControl;
    if C = nil then
      C := Screen.ActiveCustomForm;
  end
  else
    C := Main.ActiveControl;
  if C = nil then
    Result := nil
  else
    // a docked one, not the main window around it
    Result := GetParentForm(C, False);
end;

// TOOLWINDOW(name, property [, value]): only the settings can be set
procedure TfmTinyHexer1Main.PluginFunc_ToolWindow(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
const
  PLACES: array[TDockPlace] of string = ('floating', 'docked', 'autohide');
  SIDES: array[TDockSide] of string = ('left', 'top', 'right', 'bottom');
var
  Name, Prop: string;
  T: Integer;
  F: TForm;
  Place: TDockPlace;
  Side: TDockSide;
  Open: Boolean;
begin
  Name := Plugin.TextVarValue(Args[0]);
  Prop := LowerCase(Plugin.TextVarValue(Args[1]));
  T := High(FTools);
  while (T >= 0) and not SameText(ToolWindowName(T), Name) do
    Dec(T);
  if T < 0 then
    Plugin.Error(STR_ERR_SCRIPT_TOOLWINDOW, Name, USER_ERROR_PRG_EDITOR);
  if (Length(Args) > 2) and (Prop <> 'settings') then
    Plugin.Error(STR_ERR_INVALIDPROP, Prop, PLUGIN_ERROR_PROPERTY);
  // asking makes no window
  F := nil;
  if FTools[T].Window.IsForm() then
    FTools[T].Window.GetForm(F);
  Open := (F <> nil) and F.Visible;
  Place := dpFloating;
  Side := Low(TDockSide);
  if Open then
    Place := ToolDock.PlaceOf(F, Side);
  Res.Kind := vkText;
  Res.T_Value := '';
  if Prop = 'state' then
  begin
    if Open then
      Res.T_Value := PLACES[Place]
    else
      Res.T_Value := 'closed';
  end
  else if Prop = 'side' then
  begin
    if Open and (Place <> dpFloating) then
      Res.T_Value := SIDES[Side];
  end
  else if Prop = 'title' then
  begin
    if F <> nil then
      Res.T_Value := F.Caption
    else
      Res.T_Value := StripHotkey(FTools[T].Action.Caption);
  end
  else if Prop = 'front' then
    Res.T_Value := IntToStr(Ord(Open and ToolDock.IsShown(F)))
  else if Prop = 'active' then
    Res.T_Value := IntToStr(Ord(Open and (FocusedForm(Self) = F)))
  else if Prop = 'settings' then
  begin
    with FTools[T].Window do
      if Values <> '' then
      begin
        { also of a closed window: it reads them when it is made or shown }
        if Open then
          TMTHForm(F).SaveValues;
        if Length(Args) > 2 then
        begin
          PermitCheck(ceUiControl, 'a tool window');
          if not SetConfigText(ValueSection, Values, Plugin.TextVarValue(Args[2])) then
            Plugin.Error(STR_UT_BAD_PROP_VALUE, Prop, PLUGIN_ERROR_PROPERTY);
          if F <> nil then
            TMTHForm(F).LoadValues;
        end;
        Res.T_Value := ConfigText(ValueSection, Values);
      end
      else if (Length(Args) > 2) and (Plugin.TextVarValue(Args[2]) <> '') then
        Plugin.Error(STR_UT_BAD_PROP_VALUE, Prop, PLUGIN_ERROR_PROPERTY);
  end
  else if Prop = 'script' then
  begin
    if T = Ord(twStructView) then
      Res.T_Value := fmStructView.ScriptFileName;
  end
  else
    Plugin.Error(STR_ERR_INVALIDPROP, Prop, PLUGIN_ERROR_PROPERTY);
end;

procedure TfmTinyHexer1Main.PluginFunc_ToolWindow_Layout(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res.T_Value := ToolDock.SaveWindows;
end;

procedure TfmTinyHexer1Main.PluginSetVar_ToolWindow_Layout(Plugin: TCustomPlugin;
  const Value: TPluginVar);
var
  S: string;
begin
  S := Plugin.TextVarValue(Value);
  if not ToolDock.LoadWindows(S) then
    Plugin.Error(STR_ERR_SCRIPT_LAYOUT, S, USER_ERROR_PRG_EDITOR);
end;

procedure TfmTinyHexer1Main.PluginFunc_CurrentFile(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  if HasCurrentHChild then
    Res.T_Value := CurrentHChild.Caption
  else
    Res.T_Value := '';
end;

procedure TfmTinyHexer1Main.PluginSetVar_CurrentFile(Plugin: TCustomPlugin;
  const Value: TPluginVar);
var
  ac: TForm;
begin
  ac := FindChild(Plugin.TextVarValue(Value), True);
  if not Assigned(ac) then
    Plugin.Error(STR_ERR_SCRIPT_WINDOW,
      Plugin.TextVarValue(Value), USER_ERROR_PRG_EDITOR)
  else
  begin
    ac.BringToFront;
    ac.SetFocus;
  end;
end;

var
  slTextLineCount: TStrings = nil;
  sTextLineCount: string;

procedure TfmTinyHexer1Main.PluginFunc_TextLineCount(Plugin: TCustomPlugin; const
  Args:
  TPluginVars; var Res: TPluginVar); // 1
begin
  if not Assigned(slTextLineCount) then
    slTextLineCount := TStringList.Create;
  sTextLineCount := Plugin.TextVarValue(Args[0]);
  slTextLineCount.Text := sTextLineCount;
  Res.Kind := vkLongWord;
  Res._Tag.HasTag := False;
  Res.L_Value := slTextLineCount.Count;
end;

procedure TfmTinyHexer1Main.PluginFunc_TextLine(Plugin: TCustomPlugin; const
  Args:
  TPluginVars; var Res: TPluginVar); // 2
var
  s: string;
  i: integer;
begin
  s := Plugin.TextVarValue(Args[0]);
  if not Assigned(slTextLineCount) or (s <> sTextLineCount) then
    PluginFunc_TextLineCount(Plugin, Args, Res); // also sets slTextLineCount; its result is replaced below
  i := Plugin.CountVarValue(Args[1]);
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  if (i < 0) or (i >= slTextLineCount.Count) then
    Res.T_Value := ''
  else
    Res.T_Value := slTextLineCount[i];
end;

// string, old, new: all of them, upper and lower case differ
procedure TfmTinyHexer1Main.PluginFunc_TextReplace(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  Old: string;
begin
  Old := Plugin.TextVarValue(Args[1]);
  if Old = '' then
    raise Exception.Create(STR_TEXTREPLACE_EMPTY);
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  Res.T_Value := StringReplace(Plugin.TextVarValue(Args[0]), Old,
    Plugin.TextVarValue(Args[2]), [rfReplaceAll]);
end;

procedure TfmTinyHexer1Main.ParseCommandLine(sl: TStrings = nil);

  function GetParamCount: integer;
  begin
    if Assigned(sl) then
      Result := sl.Count
    else
      Result := ParamCount;
  end;

  function GetParamStr(Index: integer): string;
  begin
    if Assigned(sl) then
    try
      Result := sl[Index - 1]
    except
      Result := ''
    end
    else
      Result := ParamStr(Index);
  end;

const
  KINDS: array[Boolean] of TActorKind = (akForeignScript, akOwnScript);
var
  bOwn: Boolean;
  bClose,
    bEmpty,
    bInst2: boolean;
  bOpened: boolean;
  i: integer;
  ps, sa, sFull: string;
  E: TTHHexEditorEx;
begin
  (*
    /s script: run script
    /p file: print file
    /n: no empty window
    others: open file
  *)
  sa := '';
  bEmpty := True;
  bClose := False;
  bOpened := False;
  bInst2 := False;
  i := 1;
  while i <= GetParamCount do
  try
    ps := GetParamStr(i);
    if (ps = '</inst>') then
    begin
      bInst2 := True;
      Inc(i);
    end
    else if (UpperCase(ps) = '/N') then
    begin
      bEmpty := False;
      Inc(i);
    end
    else if (UpperCase(ps) = '/P') then
    begin
      ps := GetParamStr(i + 1);
      Inc(i, 2);
      if FileOrADSExists(ps) then
      begin
        bClose := not bInst2;
        E := NewEditorWindow('', False);
        with E do
        begin
          try
            LoadFromFile(ps);
            LoadEditorSettings(TfmChild(Parent));
            TfmChild(Parent).IconHandle := GetFileIconHandle(ps);
          except
            // no empty window stays
            ProgressStatus := -1;
            PostMessage(GetParent(E.Handle), WM_CLOSE, 0, 0);
            raise;
          end;
          ProgressStatus := -1;
        end;
        E.PrintOptions.Flags := E.PrintOptions.Flags
          - [pfSelectionOnly, pfCurrentViewOnly];
        Tell(meEditorOpened, E);
        try
          PrintPreview(E, not bInst2, LightColorsOf(E));
        finally
          if not bInst2 then
            PostMessage(GetParent(E.Handle), WM_CLOSE, 0, 0);
        end;
      end;
    end
    else if (UpperCase(ps) = '/NOED') or (UpperCase(ps) = '/NOEDITOR') then
    begin
      DEF_FORCENOEDITING := True;
      Inc(i);
    end
    else if (UpperCase(ps) = '/SP') then
    begin
      ps := GetParamStr(i + 1);
      if sa <> '' then
        sa := sa + ' ';
      sa := sa + ps;
      Inc(i, 2);
    end
    else if (UpperCase(ps) = '/S') then
    begin
      ps := GetParamStr(i + 1);
      Inc(i, 2);
      // a script from outside: asked for unless it is an own one (see ConfirmExternalScript)
      if FileExists(ps) and ConfirmExternalScript(ps, sFull, bOwn) then
        ExecuteScript(sFull, StringReplace(sa, '''', '"', [rfReplaceAll]),
          KINDS[bOwn]);
    end
    // read when the program starts. they come here from another instance, too: this
    // one keeps its settings
    else if (UpperCase(ps) = '/NEWINST') or (UpperCase(ps) = '/NOSETTINGS') or
      (UpperCase(ps) = '/U3') then
      Inc(i)
    else if (UpperCase(ps) = '/BATCH') then
      Inc(i, 2) // read in InitStuff
    else
    begin
      Inc(i, 1);
      if FileOrADSExists(ps) then
      begin
        bOpened := True;
        bEmpty := False;
        // the full name: the list of recent files keeps it
        DoOpenFile(ExpandFileName(ps));
      end;
    end;
  except
    // a batch ends with its first error (UMCheckStart), else the others are still opened
    if DEF_BATCHLOG <> '' then
      raise;
    Application.HandleException(Self);
  end;
  Process_Messages;
  if (DEF_BATCHLOG <> '') and (not bInst2) then
  begin
    // batch mode: done after the command line, no start script
    FRunScripts := False;
    PostMessage(Handle, WM_CLOSE, 0, 0);
  end
  else if bClose and (not bOpened) and (EditorChildCount = 0) and (not bInst2) then
  begin
    FRunScripts := False;
    Close
  end
  else if bEmpty and (EditorChildCount = 0) and (not bInst2) then
  begin
    if FGlobalOpts.NewWindowAtStartup then
    begin
      E := NewEditorWindow('', True);
      E.InsertMode := True;
      Tell(meEditorOpened, E);
    end;
  end
;
  UpdateStatusBar;
end;

procedure TfmTinyHexer1Main.UMCheckStart(var Msg: TMessage);
begin
  // started minimized: the lcl does not tell the state it starts with
  StateChanged(Self);
  if FFirst then
  try
    // check command line
    dlgFindReplaceOnFindButtonClick := FindButtonClick;
    dlgFindReplaceOnReplaceButtonClick := ReplaceButtonClick;
    fmPosList_OnPositionSelect := PositionList_OnSelect;
    // the tool windows before the command line: a script there may show and
    // hide them. a batch run needs only their places and those of the modules
    if DEF_BATCHLOG = '' then
      LoadHelperWindows
    else
    begin
      ToolDock.LoadLayout(LoadConfigString(self, 'DockLayout', ''));
      LoadModuleWindows;
    end;
    try
      ParseCommandLine;
    except
      // an error of a script from the command line (it does not even load)
      // leaves ParseCommandLine before batch mode asks to close: close here,
      // the error goes on to AppExcept and the batch log (exit code 1)
      if DEF_BATCHLOG <> '' then
      begin
        PostMessage(Handle, WM_CLOSE, 0, 0);
        raise;
      end;
      // the rest of the start is needed all the same
      Application.HandleException(Self);
    end;
    if DEF_BATCHLOG <> '' then
      LoadHelperWindows(False);
    OnDropFiles := FormDropFiles;
    AllowDropFiles := True;
    if FRunScripts then
      Tell(meStarted);
    // the shortcuts and the keyboard go to the window of the start (a file or
    // "Untitled1") like after any later activation, not to a tool window
    EnableMenuShortcuts(True);
    PostMessage(Handle, UM_FOCUSMAIN, 0, 0);
    // ai tools only for the window the user sees, not in batch mode
    if DEF_BATCHLOG = '' then
      McpApply;
    if SettingsBrokenMsg <> '' then
    begin
      MsgDlg(mdInfo, SettingsBrokenMsg, 0);
      SettingsBrokenMsg := '';
    end;
  finally
    FFirst := False;
  end;
end;

{ the keyboard to the editor of the active window after the start; without
  a window it stays in the mdi client, which passes the shortcuts on (uLclMdi) }
procedure TfmTinyHexer1Main.UMFocusMain(var Msg: TMessage);
begin
  if HasCurrentHChild and CurrentHEditor.CanFocus then
    CurrentHEditor.SetFocus;
end;

procedure TfmTinyHexer1Main.LoadHelperWindow(const Tool: TToolWindowInfo);
var
  f: TForm;
begin
  try
    if ((Tool.Window.Section = Name) and
      (LoadConfigInt(self, Tool.Window.Shown, 0) <> 0)) or
      ((Tool.Window.Section <> Name) and
      (LoadOptionInt(Tool.Window.Section, Tool.Window.Shown, 0) <> 0)) then
    begin
      Tool.Action.Checked := True;
      Tool.Window.GetForm(f);
      f.Visible := True;
      ShowWindow(f.Handle, SW_SHOW);
    end
    else
    begin
      Tool.Action.Checked := False;
      if Tool.Window.IsForm() then
      begin
        Tool.Window.GetForm(f);
        f.Visible := False;
        ShowWindow(f.Handle, SW_HIDE);
      end;
    end;
  except
  end;
end;

procedure TfmTinyHexer1Main.LoadModuleWindows;
var
  i: Integer;
begin
  for i := Ord(High(TToolWin)) + 1 to High(FTools) do
    LoadHelperWindow(FTools[i]);
end;

procedure TfmTinyHexer1Main.LoadHelperWindows(ReadLayout: Boolean);
var
  tw: TToolWin;

begin
  // the docked ones into their places first, the shown ones appear there
  if ReadLayout then
  begin
    ToolDock.LoadLayout(LoadConfigString(self, 'DockLayout', ''));
    LoadModuleWindows;
  end;
  for tw := Low(TToolWin) to High(TToolWin) do
    LoadHelperWindow(FTools[Ord(tw)]);
  ToolDock.RestoreDone;
end;

// a tool window docked by the layout at the start floats later where it
// floated last (its stored placement), not at its designed place
function TfmTinyHexer1Main.ToolStoredFloat(f: TForm; out R: TRect): Boolean;
begin
  Result := (f is TMTHForm) and TMTHForm(f).StoredRect(R);
end;

procedure TfmTinyHexer1Main.AddToolWindow(const AWindow: TToolWindow; AAction: TAction);
begin
  SetLength(FTools, Length(FTools) + 1);
  FTools[High(FTools)].Window := AWindow;
  FTools[High(FTools)].Action := AAction;
  ToolDock.RegisterForm(AWindow.Key, AWindow.GetForm);
end;

{ the own ones, in the order of TToolWin, which is also the one of the start
  (shown before ToolDock.RestoreDone) }
procedure TfmTinyHexer1Main.InitToolWindows;

  procedure Init(T: TToolWin; const AKey, AShown: string; AAction: TAction;
    AIsForm: TIsFormFunc; AGetForm: TDockGetForm; const AValues: string);
  var
    Win: TToolWindow;
  begin
    Assert(Length(FTools) = Ord(T));
    Win := Default(TToolWindow);
    Win.Key := AKey;
    Win.Section := Name;
    Win.Shown := AShown;
    // the name of the form
    Win.ValueSection := Copy(AKey, 2, MaxInt);
    Win.Values := AValues;
    Win.IsForm := AIsForm;
    Win.GetForm := AGetForm;
    AddToolWindow(Win, AAction);
  end;

begin
  Init(twStructView, 'TfmStructView', STR_INI_STRUCTVW, acToolsStructureViewer,
    TfmStructView.IsMade, TfmStructView.GetWindow, 'StartAtZero MatchingTypes');
  Init(twCalc, 'TdlgCalc', STR_INI_CALCULATOR, acToolsCalculator,
    TdlgCalc.IsMade, TdlgCalc.GetWindow, 'Radix Type');
  Init(twPosList, 'TfmPosList', STR_INI_POSLIST, acToolsPosList,
    TfmPosList.IsMade, TfmPosList.GetWindow, '');
  Init(twValueEditor, 'TfmEditValue', STR_INI_VALEDIT, acToolsValueEditor,
    TfmEditValue.IsMade, TfmEditValue.GetWindow, 'Type BE Base');
end;

function TfmTinyHexer1Main.ToolWindowOf(F: TObject; out T: Integer): Boolean;
var
  tw: Integer;
  f2: TForm;
begin
  T := 0;
  for tw := 0 to High(FTools) do
    if FTools[tw].Window.IsForm() then
    begin
      FTools[tw].Window.GetForm(f2);
      if f2 = F then
      begin
        T := tw;
        Exit(True);
      end;
    end;
  Result := False;
end;

function TfmTinyHexer1Main.ToggleToolWindow(T: Integer; Sender: TObject): Boolean;
var
  f: TForm;
begin
  FTools[T].Window.GetForm(f);
  if CheckParamBoolScriptArg(Sender, not f.Visible) then
    ToolDock.ShowForm(f)
  else
    f.Visible := False;
  FTools[T].Action.Checked := f.Visible;
  Result := f.Visible;
end;

procedure TfmTinyHexer1Main.ModuleWindowExecute(Sender: TObject);
var
  i: Integer;
  Show: Boolean;
  F: TForm;
begin
  for i := 0 to High(FTools) do
    if FTools[i].Action = Sender then
    begin
      if Assigned(FTools[i].Window.OnExecute) and (FScriptArgs.Count > 0) and
        not MyTryStrToBool(FScriptArgs[0], Show) then
      begin
        FTools[i].Window.GetForm(F);
        ToolDock.ShowForm(F);
        FTools[i].Action.Checked := True;
        FTools[i].Window.OnExecute(Sender);
      end
      else
        ToggleToolWindow(i, Sender);
      Exit;
    end;
end;

procedure TfmTinyHexer1Main.AddPositions(Editor: TTHHexEditorEx;
  const Offsets, Lengths: array of Int64);
var
  i: Integer;
  Base: Int64;
begin
  Base := 0;
  for i := 0 to EditorChildCount - 1 do
    if EditorChildren(i).Editor = Editor then
      Base := EditorChildren(i).AbsoluteOffset;
  fmPosList.Visible := True;
  acToolsPosList.Checked := True;
  fmPosList.BeginUpdate;
  try
    for i := 0 to High(Offsets) do
      fmPosList.AddPosition(Base + Offsets[i], Lengths[i]);
  finally
    fmPosList.EndUpdate;
  end;
end;

// mdi client like the vcl, see uLclMdi
var
  OldMainWndProc: LONG_PTR = 0;

// the lcl does not pass WM_COPYDATA to the form, so the main window gets the
// command line of another instance here
function MainCopyDataWndProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM): LRESULT; stdcall;
var
  ctl: TWinControl;
begin
  try
    ctl := nil;
    if (Msg = WM_COPYDATA) and (LParam <> 0) and
      (PCopyDataStruct(LParam)^.dwData = CD_SENDPARAMS) then
      ctl := FindControl(Wnd);
    if ctl is TfmTinyHexer1Main then
    begin
      Result := ID_SENDPARAMS;
      TfmTinyHexer1Main(ctl).ReceiveParams(PCopyDataStruct(LParam));
    end
    else
      Result := CallWindowProc(WNDPROC(OldMainWndProc), Wnd, Msg, WParam, LParam);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure TfmTinyHexer1Main.CreateWnd;
var
  r, c: TRect;
begin
  inherited CreateWnd;
  OldMainWndProc := SetWindowLongPtr(Handle, GWLP_WNDPROC,
    LONG_PTR(@MainCopyDataWndProc));
  // found by a second instance (see FindOtherMainWindow)
  SetProp(Handle, STR_GUID_MAINWND, SettingsMark);
  MDIClientLikeVCL(Handle, ClientHandle, ColorToRGB(THTheme.Window));
  InstallMdiMenuButtons(Handle, ClientHandle);
  // with poDefault windows chooses position and size (CW_USEDEFAULT), but
  // the lcl then sets the size from the form file; keep the choice of windows
  if Position = poDefault then
    if Windows.GetWindowRect(Handle, r) and Windows.GetClientRect(Handle, c) then
    begin
      Position := poDesigned;
      SetBounds(r.Left, r.Top, c.Right, c.Bottom);
    end;
end;

procedure TfmTinyHexer1Main.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  StrCopy(Params.WinClassName, STR_GUID_MAINWND);
end;

// the command line of another instance (current directory #0 command
// line). it is marked with </inst>, so /p does not close this instance, and
// relative file names are resolved against the directory of the sender
procedure TfmTinyHexer1Main.ReceiveParams(const AData: PCopyDataStruct);
var
  sData: string;
begin
  SetString(sData, PChar(AData^.lpData), AData^.cbData);
  ReplyMessage(ID_SENDPARAMS);
  if not ProgramBusy then
    RunParams(sData)
  else
  begin
    // a script runs or a dialog is open: after that (AppIdle)
    SetLength(FWaitingParams, Length(FWaitingParams) + 1);
    FWaitingParams[High(FWaitingParams)] := sData;
    Log(llInfo, 'Program', 'the command line of another instance waits, the program is busy');
  end;
end;

// may open dialogs, so it runs from the message loop, not in the idle event
procedure TfmTinyHexer1Main.RunWaitingParams(Data: PtrInt);
var
  s: string;
begin
  if (FWaitingParams = nil) or ProgramBusy then
    Exit;
  s := FWaitingParams[0];
  Delete(FWaitingParams, 0, 1);
  RunParams(s);
end;

procedure TfmTinyHexer1Main.RunParams(sData: string);
var
  sDir, sOldDir: string;
  i: integer;
  sl: TStrings;
begin
  i := Pos(#0, sData);
  if i = 0 then
    Exit;
  sDir := Copy(sData, 1, i - 1);
  sData := Copy(sData, i + 1, MaxInt);
  i := Pos(#0, sData);
  if i > 0 then
    SetLength(sData, i - 1);
  RestoreProgram;
  sl := TStringList.Create;
  try
    sl.QuoteChar := '"';
    sl.Delimiter := ' ';
    sl.StrictDelimiter := False;
    sl.DelimitedText := sData;
    if sl.Count > 0 then
      sl.Delete(0);
    sl.Insert(0, '</inst>');
    sOldDir := GetCurrentDir;
    if (sDir <> '') and DirectoryExists(sDir) then
      SetCurrentDir(sDir);
    try
      ParseCommandLine(sl);
    finally
      SetCurrentDir(sOldDir);
    end;
  finally
    sl.Free;
  end;
end;

procedure TfmTinyHexer1Main.WndProc(var Message: TMessage);
begin
  with Message do
    if Msg = UM_CHECKINSTANCE then
    begin
      Result := 0;
      if DEF_FORCENEWINST or (DEF_BATCHLOG <> '') then
        Exit;
      if (csDestroying in ComponentState) or ProgramBusy or
        (not Assigned(Screen.ActiveForm)) then
        Exit;
      if (wParam = GetMajorVersionInt) and (lParam = GetMinorVersionInt) then
        if (Screen.ActiveForm = self) or
          (Screen.ActiveForm is TfmChild) or
          (not (fsModal in Screen.ActiveForm.FormState)) then
          Result := ID_CHECKINSTANCE
    end
    else if Msg = UM_SETTINGSCHANGED then
    begin
      if not (csDestroying in ComponentState) then
        TakeSharedSettings;
    end
    else
      inherited;
end;


procedure TfmTinyHexer1Main.UMNumberFormatChanged(var Msg: TMessage);
begin
  StatusBar1.Invalidate;
end;

procedure TfmTinyHexer1Main.acProcessReadMemoryExecute(Sender: TObject);
var
  ch: TFmChild;
  Info: TMyProcessMemoryInfo;
  Proc, Address, Size, Chars: string;
begin
  if ExtractScriptArg(Proc) then
  begin
    if not ExtractScriptArg(Address) then
      Address := '';
    if not ExtractScriptArg(Size) then
      Size := '';
    if not ExtractScriptArg(Chars) then
      Chars := '';
    // no dialog instead: a script gets the reason
    Info := ProcessMemoryAt(Proc, Address, Size, StrToInt64Def(Chars, 0) <> 0);
  end
  else
    with TdlgOpenProcess.Create(Application) do
    try
      THHexEditor1.HexLowerCase := FGlobalOpts.HexLowerChars;
      if ShowModal <> mrOK then
        Exit;
      Info := GetSelected;
    finally
      Free;
    end;
  ch := NewEditorWindow('', True).Parent as TfmChild;
  ch.OpenProcessMemory(Info);
  LoadEditorSettings(ch);
  ch.IconHandle := GetVirtualIcon;
  Tell(meEditorOpened, ch.Editor);
  with TAction(Sender) do
  begin
    AddParameter(Info.szProc);
    AddParameter(Int64(PtrUInt(Info._BaseAddress)));
    AddParameter(Int64(Info._MaxBlockSize));
    AddParameter(Ord(Info.bIsUtf16));
  end;
end;

procedure TfmTinyHexer1Main.acProcessWriteMemoryUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHChild.IsVirtual and not CurrentHEditor.ReadOnlyView;
end;

procedure TfmTinyHexer1Main.acProcessWriteMemoryExecute(Sender: TObject);
begin
  DoWriteProcessMemory(CurrentHChild, False);
end;

procedure TfmTinyHexer1Main.acCompareCompareSelEditorUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (SelCount > 0) and
        (self.EditorChildCount
        > 1);
end;

procedure TfmTinyHexer1Main.acCompareCompareEditorUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (DataSize > 0) and (self.EditorChildCount
        >
        1);
end;

procedure TfmTinyHexer1Main.acCompareCompareEditorExecute(Sender: TObject);
var
  f: TfmChild;
begin
  if HasCurrentHChild then
    with CurrentHEditor do
    begin
      f := DoCompare(Sender, 0, DataSize, True);
      if Assigned(f) then
      begin
        ViewSynchronize(CurrentHChild, F, 0);
        f.Editor.Invalidate
      end;
    end;
end;

procedure TfmTinyHexer1Main.acCompareCompareSelEditorExecute(
  Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      DoCompare(Sender, Min(SelStart, SelEnd), SelCount, True);
end;

function TfmTinyHexer1Main.DoCompare(Sender: TObject; const AFrom, ACount: Int64;
      const ToEditor: boolean = False; CompareType: TNumberType = nil; CompareBigEndian: Boolean = False;
      CompareBias: Double = 0): TfmChild;
var
  s: string;
  fsm: TMemoryStream;
  fsf: TFileStream;
  P: PByteArray;
  sz: Int64;
  E: TCustomTHHexEditor;
  bdiff, bsmaller, bbigger, same: boolean;
  i, j, n: Int64;
  k: integer;
  max: Int64;
  cr: TCursor;
begin
  Result := nil;
  fsm := nil;
  if HasCurrentHChild then
    with CurrentHEditor do
    begin
      OnChange := nil;
      try
        if (ToEditor and SelectEditor(STR_CHOOSECOMPAREEDIT,
          E, CurrentHEditor)) or ((not ToEditor) and
          _LOpenDialog(STR_OPEN_COMPARE_TITLE,
          STR_OPENSAVE_ANY_FILTER, S)) then
        begin
          cr := Screen_WaitCursor;
          try
            TfmChild(Parent).HasDiffBits := False;
            if not ToEditor then
              fsm := TMemoryStream.Create
            else
            begin
              Result := TfmChild(E.Parent);
              Result.HasDiffBits := False;
            end;
            try
              if not ToEditor then
              begin
                // TMemoryStream.LoadFromFile reads with a 32 bit count
                fsf := TGateFileStream.Create(s, fmOpenRead or fmShareDenyWrite);
                try
                  fsm.Size := fsf.Size;
                  StreamReadBuffer(fsf, fsm.Memory^, fsf.Size);
                finally
                  fsf.Free;
                end;
                sz := fsm.Size;
                p := fsm.Memory;
              end
              else
              begin
                sz := E.DataSize;
                P := PByteArray(E.GetFastPointer(0,0));
                S := TfmChild(E.Parent).Caption; // not the title, which has " (readonly)"
              end;
              if Sender is TAction then
                TAction(Sender).AddParameter(s);
              // the part from AFrom on against the other data from their start
              bsmaller := sz < ACount;
              bbigger := sz > ACount;
              max := AFrom + Min(ACount, sz) - 1;

              CurrentHChild.CompareSize := DataSize;
              CurrentHChild.DiffBits[max - AFrom + 1] := False;
              if ToEditor then
              begin
                try
                  Result.CompareSize := E.DataSize;
                except
                end;
                try
                  Result.DiffBits[max + 1] := False;
                except
                end;
              end;
              bdiff := False;
              j := 0;
              i := AFrom;
              while i <= max do
              begin
                // the bytes behind the last whole number are compared one by one
                if (CompareType = nil) or (max - i + 1 < CompareType.Size) then
                begin
                  k := 1;
                  same := GetFastPointer(i, 1)^ = P[i - AFrom];
                end
                else
                begin
                  k := CompareType.Size;
                  same := CompareType.Similar(GetFastPointer(i, k), @P[i - AFrom],
                    CompareBigEndian, CompareBias);
                end;
                if not same then
                begin
                  bdiff := True;
                  for n := i to i + k - 1 do
                  begin
                    CurrentHChild.DiffBits[n] := True;
                    if ToEditor then
                      Result.DiffBits[n - AFrom] := True;
                  end;
                end;
                if (j mod 100) = 0 then
                  ProgressStatus := Get_Percent(i - AFrom, max - AFrom);
                Inc(j);
                Inc(i, k);
              end;
              if bdiff then
              begin
                CurrentHChild.HighlightDifferences := True;
                if ToEditor then
                  TfmChild(E.Parent).HighlightDifferences := True;
              end;

              if not bdiff then
              begin
                if bbigger then
                  MsgDlg(mdInfo, Format(STR_MSG_NO_DIFF_BIGGER, [s]), IDH_2001)
                else if bSmaller then
                  MsgDlg(mdInfo, Format(STR_MSG_NO_DIFF_SMALLER, [s]), IDH_2002)
                else
                  MsgDlg(mdInfo, STR_MSG_NO_DIFF, IDH_NO_DIFF_MB);
                CurrentHChild.HasDiffBits := False;
                if ToEditor then
                  TfmChild(E.Parent).HasDiffBits := False;
                if not (bBigger or bSmaller) then
                  Result := nil;
              end
              else
              begin
                if bbigger then
                  MsgDlg(mdInfo, Format(STR_MSG_COMPARE_BIGGER, [s]), IDH_2004)
                else if bSmaller then
                  MsgDlg(mdInfo, Format(STR_MSG_COMPARE_SMALLER, [s]), IDH_2003)
              end;

            finally
              if fsm <> nil then
                FreeAndNil(fsm);
            end;
          finally
            Screen.Cursor := cr;
          end;
        end;
      finally
        OnChange := EditorChange;
        Invalidate;
        ProgressStatus := 255;
      end;
    end;
end;

function TfmTinyHexer1Main.SelectEditor(const strPrompt: string;
  var E: TCustomTHHexEditor; const Skip: TCustomTHHexEditor): Boolean;
var
  S: string;
  i: integer;
begin
  if ExtractScriptArg(S) then
  begin
    E := FindChildEditor(s, False);
    if E = nil then
      raise
        EPlugin.Create_ErrorFmt(STR_ERR_SCRIPT_WINDOW, [s],
        USER_ERROR_PRG_EDITOR, -1)
    else
      Result := True;
  end
  else
  begin
    // check whether there are only 2 windows and skip <> nil
    if (EditorChildCount = 2) and (Skip <> nil) then
    begin
      if EditorChildren(0).Editor = Skip then
        E := EditorChildren(1).Editor
      else
        E := EditorChildren(0).Editor;
      Result := True;
      Exit;
    end;
    // AI script or /BATCH: Cancel, E stays unchanged
    if ScriptNoDialog(strPrompt) then
      Exit(False);
    // does not fit, collect all windows and show them
    with TdlgChooseWindow.Create(Application) do
    try
      with self do
        if Bool(EditorChildCount) then
          for i := 0 to Pred(EditorChildCount) do
            with EditorChildren(i) do
            begin
              if Editor <> Skip then
                AddChild(EditorChildren(i), False);
            end;
      Result := Execute(strPrompt);
      if Result then
        E := GetSelectedEditor;
    finally
      Free;
    end;
  end;
end;

// what the editor reported while the program was busy
procedure TfmTinyHexer1Main.CatchUpChanges;
begin
  if (FBusyChanged or FBusySelChanged) and not (csDestroying in ComponentState) then
  begin
    if CurrentHEditor <> nil then
    begin
      FForceChange := True;
      try
        if Assigned(CurrentHEditor.OnChange) and FBusyChanged then
        begin
          CurrentHEditor.OnChange(CurrentHEditor);
        end;
        if Assigned(CurrentHEditor.OnSelectionChanged) and (not FBusyChanged) and FBusySelChanged then
        begin
          CurrentHEditor.OnSelectionChanged(CurrentHEditor);
        end;
      finally
        FBusyChanged := False;
        FBusySelChanged := False;
        FForceChange := False;
      end;
    end;
  end;
end;

procedure TfmTinyHexer1Main.SetProgressStatus(const i: integer);
begin
  CatchUpChanges;
  // drawn by the status bar itself, flat in the colours of the design
  if i in [0..99] then
  begin
    StatusBar1.Progress := i;
    StatusBar1.Update;
  end
  else
    StatusBar1.Progress := -1;
end;

procedure TfmTinyHexer1Main.SetHintStatus(const s: string);
begin
  Status[stHint] := s;
  ProgressStatus := -1;
end;

procedure TfmTinyHexer1Main.FormActivate(Sender: TObject);
begin
  EnableMenuShortcuts(True);
end;

procedure TfmTinyHexer1Main.EnableMenuShortcuts(DoEnable: boolean);
var
  i: integer;
begin
  FShortCutsOff := not DoEnable;
  with alMain do
    if ActionCount > 0 then
      for i := 0 to Pred(ActionCount) do
        if DoEnable then
          RestoreShortCut(TAction(Actions[i]))
        else
          RemoveAndStoreShortcut(TAction(Actions[i]));
end;

const
  TBL_STATUS_INDEX: array[TStatusType] of Integer =
  (0, 1, 2, 3, 4, 6, 7, 9, 5,8);


procedure TfmTinyHexer1Main.SetStatusBarPanel(Index: TStatusType; const Value:
  string);
var
  w: integer;
begin
  // runs for every panel on every move of the cursor: an unchanged text
  // needs neither the measuring nor the bar
  if StatusBar1.Panels[TBL_STATUS_INDEX[Index]].Text = Value then
    Exit;
  // the lcl keeps the panel texts in utf-8
  StatusBar1.Panels[TBL_STATUS_INDEX[Index]].Text := Value;
  w := StatusBar1.Canvas.TextWidth(Value) + 16;
  with StatusBar1.Panels[TBL_STATUS_INDEX[Index]] do
  begin
    if (Width < w) or (Width > (w + 16)) then
      Width := w;
  end;
end;

procedure TfmTinyHexer1Main.acHelpVersionHistoryExecute(Sender: TObject);
begin
  Help_Jump('version')
end;

procedure TfmTinyHexer1Main.acHelpScriptReferenceExecute(Sender: TObject);
begin
  Help_Jump('mpthscript')
end;

procedure TfmTinyHexer1Main.acHelpLogExecute(Sender: TObject);
begin
  ShowLog;
end;

procedure TfmTinyHexer1Main.acToolsPosListExecute(Sender: TObject);
begin
  ToggleToolWindow(Ord(twPosList), Sender);
end;

procedure TfmTinyHexer1Main.acEditAddToPosListUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := fmPosListVisible;
end;

procedure TfmTinyHexer1Main.acEditAddToPosListExecute(Sender: TObject);
begin
  with CurrentHChild, CurrentHEditor do
    fmPosList.AddPosition(Min(SelStart, SelEnd) + AbsoluteOffset, SelCount);
end;

procedure TfmTinyHexer1Main.PositionList_OnSelect(Sender: TObject;
  const Pos: TTaggedInt64;
  const Mouse: boolean;
  var OK: boolean; var Reason: string);
var
  iStart: int64;
  iCount: int64;
begin
  OK := False;
  Reason := STR_POL_NOFILE;
  if HasCurrentHChild then
  begin
    if Pos.Tag = 0 then
    begin
      iStart := Pos.Value;
      iCount := 0;
    end
    else
    begin
      iStart := Pos.Value + Abs(Pos.Tag) - 1;
      iCount := -Abs(Pos.Tag);
    end;
    OK := CurrentHChild.AbsoluteSelection(iStart, iCount);
    if OK then
      Reason := ''
    else
      Reason := STR_POL_OUTSIDE;
    CurrentHEditor.CenterCursorPosition;
    if Mouse then
    begin
      SetFocus;

      if HasCurrentHChild then
        CurrentHEditor.SetFocus;
    end;
  end;
end;

{ also those switched off for the moment: the command of F1 may have opened a
  window already when windows asks for the help }
function TfmTinyHexer1Main.OwnsShortCut(Key: TShortCut): Boolean;
var
  i: Integer;
begin
  Result := inherited OwnsShortCut(Key);
  if FShortCutsOff and not Result then
    for i := 0 to FShortcutStorage.Count - 1 do
      if FShortcutStorage.Items[i]^.s = Key then
        Exit(True);
end;

procedure TfmTinyHexer1Main.RestoreShortCut(Action: TAction);
var
  i: integer;
begin
  i := FShortcutStorage.IndexOfAction(Action);
  if i > -1 then
    with FShortcutStorage.Items[i]^ do
      if s <> 0 then
        Action.ShortCut := s;
end;

procedure TfmTinyHexer1Main.RemoveAndStoreShortcut(Action: TAction);
begin
  if Action.ShortCut <> 0 then
  begin
    StoreShortCut(Action);
    Action.ShortCut := 0;
  end;
end;

procedure TfmTinyHexer1Main.StoreShortcut(Action: TAction);
var
  i: integer;
begin
  i := FShortcutStorage.IndexOfAction(Action);
  if i > -1 then
    FShortCutStorage.Delete(i);
  if Action.ShortCut <> 0 then
    FShortcutStorage.Add(Action, Action.ShortCut);
end;

{ TShortcutStorage }

function TShortcutStorage.Add(Action: TAction; Hotkey: TShortcut): integer;
var
  P: PHotkeyRec;
begin
  New(P);
  P^.a := Action;
  P^.s := HotKey;
  Result := inherited Add(P);
end;

function TShortcutStorage.GetItem(Index: integer): PHotKeyRec;
begin
  Result := inherited Items[Index];
end;

function TShortcutStorage.IndexOfAction(Action: TAction): integer;
begin
  if Count > 0 then
    for Result := 0 to Pred(Count) do
      if Items[Result].a = Action then
        Exit;
  Result := -1;
end;

procedure TShortcutStorage.Notify(Ptr: Pointer; Action: TListNotification);
begin
  inherited;
  if Action in [lnDeleted, lnExtracted] then
    Dispose(PHotkeyRec(Ptr));
end;

procedure TShortcutStorage.SetItem(Index: integer;
  const Value: PHotKeyRec);
begin
  inherited Items[Index] := Value;
end;

procedure TfmTinyHexer1Main.acEditFindStoreUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := DataSize > 0
end;

type
  TDlgFindStore = class(TdlgFindReplace);

procedure TfmTinyHexer1Main.acEditFindStoreExecute(Sender: TObject);
var
  b: boolean;
  i: integer;
  s1: string;
  dlg: TdlgFindStore;
begin
  if not HasCurrentHChild then
    Exit;
  FSearchAllSectors := False;
  FSearchAllSectorsAsk := True;
  FOverwriteExistingList := False;
  FOverwriteExistingListAsk := True;
  if ExtractScriptArg(S1) then
  begin
    Finalize(FFindStoreRec);
    FillChar(FFindStoreRec, sizeof(FFindStoreRec), 0);
    with FFindStoreRec do
    begin
      StrTextToFind := S1;
      StrDataToFind := S1;
      FindCharset := csAnsi;
      BoolIgnoreCase := CheckBoolScriptArg(BoolIgnoreCase);
      if ExtractScriptArg(S1) then
      begin
        try
          i := CheckRadixToInt(S1);
          case i of
            0:
              begin
                BoolFindText := False;
                BoolRegExp := False;
              end;
            2:
              begin
                BoolFindText := False;
                BoolRegExp := True;
              end;
          else
            BoolFindText := True;
            BoolRegExp := False;
          end;
        except
          if MyTryStrToBool(S1, b) then
          begin
            BoolFindText := b;
            BoolRegExp := False;
          end;
        end;
      end;
      if ExtractScriptArg(S1) and (S1 <> '') then
      begin
        FFindStoreRec.StrWildcard := s1;
        FFindStoreRec.BoolUseWildcard := True;
      end;
      if ExtractScriptArg(S1) then
      begin
        if MyTryStrToBool(S1, b) then
        begin
          FSearchAllSectors := b;
          FSearchAllSectorsAsk := False;
        end;
      end;
      if ExtractScriptArg(S1) then
      begin
        if MyTryStrToBool(S1, b) then
        begin
          FOverwriteExistingList := b;
          FOverwriteExistingListAsk := False;
        end;
      end;
      CheckTextConvScriptArg(FindCharset);
      BoolWildcardIsChar := CheckBoolScriptArg(False);
      BoolInSelection := CheckBoolScriptArg(False);
    end;
    if not fmPosListVisible then
      acToolsPosList.Execute;
    DoFindAllAndStore(nil);
  end
  else
  begin
    if not fmPosListVisible then
      acToolsPosList.Execute;
    dlg := TdlgFindStore.Create(Application);
    with dlg do
    try
      Name := 'dlgFindStore';
      NoReplace(false);
      NoSearchOrder(True);
      Caption := STR_FINDDLG_STORE;
      OnFindButtonClick := FindStoreButtonClick;
      // find the current selection
      with CurrentHEditor do
        if SelCount <> 0 then
          DataToFind := SelectionAsText;
      ShowModal;
    finally
      Free;
    end;
  end;
end;

procedure TfmTinyHexer1Main.PluginSetVar_PositionsDesc(Plugin: TCustomPlugin;
  const Value: TPluginVar);
begin
  fmPosList.Description := Plugin.TextVarValue(Value);
end;

procedure TfmTinyHexer1Main.PluginFunc_Position_Count(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkLongWord;
  Res.L_Value := fmPosList.Count;
end;

procedure TfmTinyHexer1Main.PluginFunc_Positions(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res._Tag.HasTag := True;
  Res.Kind := vkSigQWORD;
  Res.SQ_Value := fmPosList.Items[Plugin.CountVarValue(Args[0])].Value;
  Res._Tag.Len := fmPosList.Items[Plugin.CountVarValue(Args[0])].Tag;
  Res._Tag.Pos := Res.SQ_Value;
end;

procedure TfmTinyHexer1Main.PluginFunc_Positions_Desc(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkText;
  Res.T_Value := fmPosList.Description;
end;

procedure TfmTinyHexer1Main.PluginFunc_Positions_Add(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkSigQWORD;
  if Length(Args) = 1 then
    Res.SQ_Value := fmPosList.AddPosition(Plugin.OrdinalVarValue(Args[0]), 0)
  else
    Res.SQ_Value := fmPosList.AddPosition(Plugin.OrdinalVarValue(Args[0]),
      Plugin.OrdinalVarValue(Args[1]))
end;

procedure TfmTinyHexer1Main.PluginFunc_Positions_Selected(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkBYTE;
  if fmPosList.Selected[Plugin.CountVarValue(Args[0])] then
    Res.B_Value := 1
  else
    Res.B_Value := 0;
  if Length(Args) > 1 then
    fmPosList.Selected[Plugin.CountVarValue(Args[0])] :=
      Plugin.OrdinalVarValue(Args[1]) <> 0;
  if Length(Args) > 2 then
    // -1 is the focused one already
    if (Plugin.OrdinalVarValue(Args[2]) <> 0) and (Plugin.CountVarValue(Args[0]) >= 0) then
      with fmPosList.lvPositions do
        ItemFocused := Items[Plugin.CountVarValue(Args[0])]
end;

{ the file of a window was changed or deleted outside: offer to reload it, so
  that the next save does not silently overwrite the other change }
procedure TfmTinyHexer1Main.ChildFileChanged(C: TfmChild);
var
  Def: TMsgDlgBtn;
begin
  try
    C.DisableWatching;
    if not ProgramBusy then
      C.BringToFront;
    if not FileExists(C.Editor.FileName) then
    begin
      C.Editor.Modified := True;
      MsgDlg(mdInfo, Format(STR_FILEDELETED, [C.Caption]), IDH_2019);
      // made again meanwhile: that is a change, too
      if not FileExists(C.Editor.FileName) then
        Exit;
    end;
    // no reload under a running script: it works with the data it has
    if ProgramBusy then
    begin
      C.Editor.Modified := True;
      MsgDlg(mdInfo, Format(STR_FILECHANGED, [C.Caption]), IDH_2019);
      Exit;
    end;
    // without own changes reloading loses nothing
    if C.Editor.Modified then
      Def := mbNo
    else
      Def := mbYes;
    if MsgDlg(mdWarningYN, Format(STR_FILECHANGED_RELOAD, [C.Caption]), IDH_2019,
      Def) = mrYes then
    begin
      // not loaded: the editor still has the old data
      C.Editor.Modified := True;
      C.Editor.LoadFromFile(C.Editor.FileName);
      C.Editor.Modified := False;
    end
    else
      C.Editor.Modified := True;
    C.IconHandle := GetFileIconHandle(C.Editor.FileName);
  finally
    // for the next change, also after an error or if the file is gone
    C.EnableWatching;
    // Modified was set directly: the "*" of the status bar and the actions follow
    UpdateActions;
    UpdateStatusBar(True);
  end;
end;

procedure TfmTinyHexer1Main.acFileReloadUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHChild.CanReload;
end;

procedure TfmTinyHexer1Main.acFileReloadExecute(Sender: TObject);
begin
  with CurrentHEditor do
  begin
    if (not Modified) or (CheckBoolScriptArg(False) or (MsgDlg(mdWarningYN,
      Format(STR_MSG_CONFIRM_RELOAD, [CurrentHChild.Caption]), IDH_2015,
      mbNo) = mrYes)) then
    begin
      CurrentHChild.Reload;
      TAction(Sender).AddParameter(True);
    end;
  end;
end;

function TfmTinyHexer1Main.EditorChildCount: integer;
begin
  Result := HChildCount
end;

function TfmTinyHexer1Main.EditorChildren(const Index: integer): TfmChild;
begin
  Result := HChildren(Index);
end;


procedure TfmTinyHexer1Main.DoOpenFile(const sFile: string);
begin
  OpenEditor(sFile, False);
end;

function TfmTinyHexer1Main.OpenEditor(const sFile: string; bReadOnly: boolean): TTHHexEditorEx;
var
  E: TTHHexEditorEx;
  bIsOpen: Boolean;
  strF: TFileStream;
  Params: string;
begin
  Result := nil;
  bIsOpen := False;
  // a command records itself, and meanwhile these do nothing. without one the
  // file was dropped, or comes from another instance
  MacroCheckCurrentEditor;
  Params := ' ' + EscapeMacroParam(sFile);
  if not CheckIsFileOpen(sFile, bIsOpen) then
    AddMacroCommand('FileOpen', Params + ', 0, ' + EscapeMacroParam(ANSWER_SWITCH), CurrentHChild.Number)
  else
  begin
    try
      if not bIsOpen then
      begin
        E := NewEditorWindow(sFile, False);
        LoadEditorSettings(TfmChild(E.Parent));
      end
      else
      begin
        E := NewEditorWindow('', True);
        strF := TGateFileStream.Create(sFile, fmOpenRead or
          fmShareDenyNone);
        try
          E.LoadFromStream(strF);
        finally
          strF.Free;
        end;
      end;
      // read-only: the data cannot be changed (ReadOnlyFile only says that the
      // window is detached from its source)
      if bReadOnly then
        E.ReadOnlyView := True;
      Tell(meEditorOpened, E);
      if bIsOpen then
        Params := Params + ', 0, ' + EscapeMacroParam(ANSWER_COPY);
      AddMacroCommand('FileOpen', Params, TfmChild(E.Parent).Number);
      Result := E;
    finally
    end;
  end;
end;

procedure TfmTinyHexer1Main.DoOpenFiles(const sFiles: TStrings;
  RenewBar: boolean);
var
  i: integer;
  sErr: string;
  obj: TObject;
begin
  sErr := '';
  if Bool(sFiles.Count) then
  begin
    for i := 0 to Pred(sFiles.Count) do
    begin
      if IsEscOrMenuPressed then
        Break;
      if (Trim(sFiles[i]) <> '') then
      try
        DoOpenFile(sFiles[i]);
      except
        on E: EAbort do
          Abort
      else
        sErr := sErr + sFiles[i] + #13#10;
      end;
    end;
    if RenewBar then
      RenewWindowBar;
    if sErr <> '' then
    begin
      Process_Messages;
      if HasCurrentHChild then
      begin
        obj := CurrentHChild;
        NotifyLink(lnMDIActivated, obj);
        NotifyLink(lnMDIFocused, obj);
      end;
      raise Exception.CreateFmt(STR_ERR_OPENFILES, [sErr]);
    end;
  end;
end;

// Current: 0 for none, -1 for all, otherwise the number of the preselected one
function TfmTinyHexer1Main.SelectEditorNames(const ATitle, APrompt: string;
  AFiles: TStrings; AMulti: Boolean; ACurrent: Integer): string;
var
  iNumber: integer;
  f: TFmChild;
  bOk: boolean;
begin
  Result := '';
  with TDlgChooseWindow.Create(Application) do
  try
    MultiSelect := AMulti;
    bOk := False;
    if AFiles.Count > 0 then
      for iNumber := 0 to Pred(AFiles.Count) do
      begin
        f := FindChild(AFiles[iNumber], False);
        if Assigned(f) then
        begin
          bOK := True;
          AddChild(f, (ACurrent = -1) or (ACurrent = (iNumber + 1)));
        end;
      end
    else
    begin
      bOk := self.EditorChildCount > 0;
      if bOK then
        for iNumber := 0 to Pred(EditorChildCount) do
          AddChild(EditorChildren(iNumber), (ACurrent = -1));
    end;
    // log only when the dialog would really open
    if bOk and not ScriptNoDialog(ATitle + ' - ' + APrompt) then
      if Execute(APrompt, ATitle) then
        for iNumber := 0 to Pred(ItemCount) do
          if IsSelected(iNumber) then
            Result := Result + GetItem(iNumber) + #13#10;
  finally
    Free;
  end;
end;

procedure TfmTinyHexer1Main.PluginFunc_SelectEditorFile(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  sFiles: TStrings;
  bMulti: boolean;
  iCurrent: integer;
begin
  // title, prompt, [files], [multi], [currentsel|True|False]
  Res._Tag.HasTag := False;
  Res.Kind := vkTEXT;
  bMulti := False;
  iCurrent := 0;
  sFiles := TStringList.Create;
  try
    if Length(args) > 2 then
      sFiles.Text := Plugin.TextVarValue(Args[2]);
    if Length(args) > 3 then
      bMulti := Plugin.OrdinalVarValue(Args[3]) <> 0;
    if Length(Args) = 5 then
      iCurrent := Plugin.OrdinalVarValue(Args[4]);
    Res.T_Value := SelectEditorNames(Plugin.TextVarValue(Args[0]),
      Plugin.TextVarValue(Args[1]), sFiles, bMulti, iCurrent);
  finally
    sFiles.Free;
  end;
end;

// NODIALOGS([text]): 1 in AI scripts (run_script) and /BATCH, where dialogs
// count as Cancel; with a text it also writes a DIALOG line to the log
procedure TfmTinyHexer1Main.PluginFunc_NoDialogs(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkByte;
  if Length(Args) > 0 then
    Res.B_Value := Ord(ScriptNoDialog(Plugin.Var2Text(Args[0])))
  else
    Res.B_Value := Ord((DEF_BATCHLOG <> '') or (SCRIPT_LOG <> ''));
end;

procedure TfmTinyHexer1Main.StartLog;
var
  Bad: string;
begin
  { settings.json: LogFile 0/1, LogLevels
    'Mcp=INFO; Script=DEBUG; *=WARN', LogMaxSizeKB, LogMaxFiles }
  Bad := LogApplyLevels(LoadConfigString(nil, 'LogLevels', ''));
  // /NOSETTINGS (tests, probes) and no settings folder: no log file
  if (SettingsDir <> '') and not DEF_FORCENOSETTINGS and
    (LoadConfigInt(nil, 'LogFile', 1) <> 0) then
  begin
    LogFileName := SettingsDir + 'log' + PathDelim + 'tinyhexer.log';
    LogAddAppender(TLogFileAppender.Create(LogFileName,
      Max(16, LoadConfigInt(nil, 'LogMaxSizeKB', 1024)) * 1024,
      Max(0, LoadConfigInt(nil, 'LogMaxFiles', 3))));
  end;
  LogAddAppender(TLogDebugAppender.Create);
  // the recent entries for the log window and the MCP tool read_log
  LogRecent := TLogMemoryAppender.Create(2000);
  LogAddAppender(LogRecent);
  LogStartAsync;
  if Bad <> '' then
    Log(llWarn, 'App', 'LogLevels: not understood: ' + Bad);
end;

procedure TfmTinyHexer1Main.AppExcept(Sender: TObject; E: Exception);
var
  Msg: string;
begin
  // called inside the except block: the stack is the one of the raise
  LogException('App', E, 'unhandled');
  Msg := E.Message;
  if (Msg <> '') and not (Msg[Length(Msg)] in ['.', '!', '?', ':', ';', ',']) then
    Msg := Msg + '.';
  MsgDlg(mdError, Msg, E.HelpContext);
end;

const
  // the exit code for an error while another one was shown
  EXIT_ERROR_AGAIN = 3;

{ an error while AppExcept shows another one. the lcl ends the program behind
  this, with the exit code 0. no window here: the next error could come at once }
procedure TfmTinyHexer1Main.AppExceptAgain(Sender: TObject; E: Exception);
begin
  try
    LogException('App', E, 'while an error was shown');
    LogFlush;
  except
    // it ends with the code all the same
  end;
  Halt(EXIT_ERROR_AGAIN);
end;


function TfmTinyHexer1Main.L_GetVirtualIcon(ico: TIcon = nil): HIcon;
begin
  Result := 0;
  if Assigned(ico) then
    ilMain.GetIcon(IMG_MEMORY, ico)
  else
    Result := ImageList_GetIcon(ilMain.Handle, IMG_MEMORY, 0);
end;

function TfmTinyHexer1Main.L_GetDiskIcon(ico: TIcon = nil): HIcon;
begin
  Result := 0;
  if Assigned(ico) then
    ilMain.GetIcon(IMG_DISK, ico)
  else
    Result := ImageList_GetIcon(ilMain.Handle, IMG_DISK, 0);
end;

procedure TfmTinyHexer1Main.UpdateWindowTaskBar(Child: TfmChild;
  Kind: TLinkNotify);
var
  i, j: integer;
begin
  if not FWindowBar then
    Exit;
  Inc(FTabsUpdating);
  tcWindows.Tabs.BeginUpdate;
  try
    i := tcWindows.Tabs.IndexOfObject(Child);
    case Kind of
      lnMDIIconChanged:
        begin
          if i > -1 then
          begin
            if Child.WindowIconIndex = -1 then
              Child.WindowIconIndex := ilWindows.AddIcon(Child.WindowIcon)
            else
              ilWindows.ReplaceIcon(Child.WindowIconIndex, Child.WindowIcon);
            tcWindows.Tabs[i] := tcWindows.Tabs[i];
            // delphi redraws the tab with Tabs[i] := Tabs[i]; the lcl tab control
            // keeps the old image, see RebuildWindowTabs. not inside BeginUpdate:
            // there the lcl updates only the new tab, the others lose their icon
            FTabsRebuild := True;
          end;
        end;
      lnMDITitleChanged:
        begin
          if i > -1 then
          begin
            tcWindows.Tabs[i] := TabText(Child);
            ApplyStoredPin(Child);
          end;
        end;
      lnMDIClosing:
        begin
          if i > -1 then
          begin
            tcWindows.Tabs.Delete(i);
            // update icons;
            i := Child.WindowIconIndex;
            Child.WindowIconIndex := -1;
            if (i > -1) and (ilWindows.Count > i) then
            begin
              ilWindows.Delete(i);
              with tcWindows.Tabs do
                if Count > 0 then
                  for j := 0 to Pred(Count) do
                    if Objects[j] is TfmChild then
                      with TfmChild(Objects[j]) do
                      try
                        if WindowIconIndex > i then
                        begin
                          Dec(WindowIconIndex);
                          Strings[j] := Strings[j];
                        end;
                      except
                      end;
            end;
          end;
          if tcWindows.Tabs.Count < 1 then
            tcWindows.Hide;
        end;
      lnMDIActivated:
        begin
          if i = -1 then
          begin
            i := tcWindows.Tabs.AddObject(TabText(Child), Child);
            UpdateWindowTaskBar(Child, lnMDIIconChanged);
            ApplyStoredPin(Child);
            i := tcWindows.Tabs.IndexOfObject(Child);
          end;
          tcWindows.TabIndex := i;
          tcWindows.Visible := tcWindows.Tabs.Count > 0;
          if tcWindows.Top < ToolBar1.Top then
            tcWindows.Top := ToolBar1.Top + ToolBar1.Height;
        end;
    end;
  finally
    tcWindows.Tabs.EndUpdate;
    Dec(FTabsUpdating);
  end;
  if (FTabsUpdating = 0) and FTabsRebuild then
  begin
    FTabsRebuild := False;
    RebuildWindowTabs;
  end;
  tcWindows.HookTabs;
end;

// the lcl tab control does not show a replaced image of its image list; the
// list is set again, and the tab control does not draw meanwhile (else the tabs
// lose their icons and change their size for a moment)
procedure TfmTinyHexer1Main.RebuildWindowTabs;
begin
  if not tcWindows.HandleAllocated then
  begin
    tcWindows.Images := nil;
    tcWindows.Images := ilWindows;
    Exit;
  end;
  SendMessage(tcWindows.Handle, WM_SETREDRAW, 0, 0);
  try
    tcWindows.Images := nil;
    tcWindows.Images := ilWindows;
  finally
    SendMessage(tcWindows.Handle, WM_SETREDRAW, 1, 0);
    RedrawWindow(tcWindows.Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_ALLCHILDREN);
  end;
end;

procedure TfmTinyHexer1Main.tcWindowsChange(Sender: TObject);
var
  f: TForm;
begin
  if not FWindowBar then
    Exit;
  try
    f := TForm(tcWindows.Tabs.Objects[tcWindows.TabIndex]);
    if IsWindow(f.Handle) then
    begin
      if f.WindowState = wsMinimized then
        f.WindowState := wsMaximized;
      f.BringToFront;
    end;
  except
  end;
end;

procedure TfmTinyHexer1Main.tcWindowsGetImageIndex(Sender: TObject;
  TabIndex: Integer; var ImageIndex: Integer);
var
  f: TfmChild;
begin
  if not FWindowBar then
    Exit;
  try
    if TabIndex >= tcWindows.Tabs.Count then
      ImageIndex := -1
    else
    begin
      // a tab that is just added has no window yet
      f := TfmChild(tcWindows.Tabs.Objects[TabIndex]);
      if f = nil then
        ImageIndex := -1
      else if IsWindow(f.Handle) then
        ImageIndex := f.WindowIconIndex;
    end;
  except
    ImageIndex := -1;
  end;
end;

// own context menu of the tabs, like notepad++; the tab is activated first,
// the commands work on the active window
procedure TfmTinyHexer1Main.tcWindowsContextPopup(Sender: TObject;
  MousePos: TPoint; var Handled: Boolean);
var
  i: integer;
begin
  if not FWindowBar then
    Exit;
  Handled := True;
  i := tcWindows.IndexOfTabAt(MousePos.X, MousePos.Y);
  if (i < 0) or not (tcWindows.Tabs.Objects[i] is TfmChild) then
    Exit;
  if i <> tcWindows.TabIndex then
  begin
    tcWindows.TabIndex := i;
    tcWindowsChange(tcWindows);
  end;
  MousePos := tcWindows.ClientToScreen(MousePos);
  pmTabs.PopUp(MousePos.X, MousePos.Y);
end;

procedure TfmTinyHexer1Main.RenewWindowBar;
var
  i: integer;
begin
  if not FWindowBar then
    Exit;
  tcWindows.Tabs.Clear;
  ilWindows.Clear;
  if Bool(EditorChildCount) then
    for i := 0 to Pred(EditorChildCount) do
      if CurrentHChild <> EditorChildren(i) then
        with EditorChildren(i) do
        begin
          WindowIconIndex := -1;
          UpdateWindowTaskBar(EditorChildren(i), lnMDIActivated);
        end;
  if HasCurrentHChild then
    with CurrentHChild do
    begin
      WindowIconIndex := -1;
      UpdateWindowTaskBar(CurrentHChild, lnMDIActivated);
    end;
end;


procedure TfmTinyHexer1Main.UpdateToolBarVisible;
begin
  ToolBar1.Visible := FToolBar and FToolBarHasButtons;
  // a shown tool bar stays above the tab bar
  if ToolBar1.Visible and (tcWindows.Top < ToolBar1.Top) then
    tcWindows.Top := ToolBar1.Top + ToolBar1.Height;
end;

procedure TfmTinyHexer1Main.acViewToolBarUpdate(Sender: TObject);
begin
  acViewToolBar.Checked := FToolBar;
  acViewToolBar.Enabled := True;
end;

procedure TfmTinyHexer1Main.acViewToolBarExecute(Sender: TObject);
begin
  FToolBar := CheckParamBoolScriptArg(Sender, not FToolBar);
  acViewToolBar.Checked := FToolBar;
  UpdateToolBarVisible;
end;

procedure TfmTinyHexer1Main.acViewWindowBarUpdate(Sender: TObject);
begin
  acViewWindowBar.Checked := FWindowBar;
  acViewWindowBar.Enabled := True;
end;

procedure TfmTinyHexer1Main.acViewThemeExecute(Sender: TObject);
begin
  SetThemeMode(TTHThemeMode((Sender as TComponent).Tag));
end;

procedure TfmTinyHexer1Main.acViewThemeUpdate(Sender: TObject);
begin
  (Sender as TAction).Checked := Ord(THThemeMode) = (Sender as TComponent).Tag;
  (Sender as TAction).Enabled := True;
end;

{ windows was switched between light and dark: the system mode follows }
procedure TfmTinyHexer1Main.WMSettingChange(var Msg: TMessage);
begin
  inherited;
  if (Msg.LParam <> 0) and (StrIComp(PChar(Msg.LParam), 'ImmersiveColorSet') = 0) then
    SystemThemeChanged;
end;

procedure TfmTinyHexer1Main.acViewWindowBarExecute(Sender: TObject);
begin
  acViewWindowBar.Checked := CheckParamBoolScriptArg(Sender, not FWindowBar);
  if not acViewWindowBar.Checked then
  begin
    if FWindowBar then
    begin
      FWindowBar := False;
      tcWindows.Tabs.Clear;
      ilWindows.Clear;
      tcWindows.Hide;
    end;
  end
  else
  begin
    if not FWindowBar then
    begin
      FWindowBar := True;
      RenewWindowBar;
    end;
  end;
end;

procedure TfmTinyHexer1Main.acViewTranslationUTF16LEUpdate(Sender: TObject);
var
  s: string;
begin
  s := TH_UTF16LE;
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
    begin
      TAction(Sender).Checked := Charset = csUtf16LE;
      if not TAction(Sender).Checked then
      begin
        TAction(Sender).Enabled := ((BytesPerRow mod 2) = 0) and
          ((BytesPerColumn mod 2) = 0) and ((DataSize mod 2) = 0);
        if (DataSize mod 2) <> 0 then
          s := STR_MNU_UTF16_LE_DIS;
      end
      else
        TAction(Sender).Enabled := True;
    end;
  with TAction(Sender) do
    if not Checked then
      Caption := s;
end;

procedure TfmTinyHexer1Main.acViewTranslationUTF16BEUpdate(Sender: TObject);
var
  s: string;
begin
  s := TH_UTF16BE;
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
    begin
      TAction(Sender).Checked := Charset = csUtf16BE;
      if not TAction(Sender).Checked then
      begin
        TAction(Sender).Enabled := ((BytesPerRow mod 2) = 0) and
          ((BytesPerColumn mod 2) = 0) and ((DataSize mod 2) = 0);
        if (DataSize mod 2) <> 0 then
          s := STR_MNU_UTF16_BE_DIS;
      end
      else
        TAction(Sender).Enabled := True;
    end;
  with TAction(Sender) do
    if not Checked then
      Caption := s;
end;

procedure TfmTinyHexer1Main.acToolsEditorSettingsExecute(Sender: TObject);
var
  Page: string;
begin
  if not ExtractScriptArg(Page) then
    Page := '';
  EditLook(Page);
end;

procedure TfmTinyHexer1Main.EditLook(const Page: string);
var
  Look: TEditorLook;
  i: Integer;
begin
  if HasCurrentHChild then
  begin
    StartEditorLook(Look, CurrentHChild.Properties);
    Look.HasFile := True;
    Look.CanFixSize := not (CurrentHChild.IsVirtual or CurrentHChild.IsDisk);
    Look.CanApplyToAll := EditorChildCount > 1;
  end
  else
  begin
    StartEditorLook(Look, ThemedProps(FEditor_PropertiesAsString));
    Look.AsDefault := True;
  end;
  Look.HexLowerCase := FGlobalOpts.HexLowerChars;
  TEditorLookPage.Look := @Look;
  try
    if not EditEditorSettings(Page) or not Look.Changed then
      Exit;
  finally
    TEditorLookPage.Look := nil;
  end;
  if Look.HasFile then
    CurrentHChild.Properties := Look.Result;
  if Look.AsDefault then
    SetDefaultLook(Look.Result);
  // the file (or all open ones) keeps as its own colours in this design
  // those that differ from the colour set of the design
  if Look.HasFile then
    SetChildColors(CurrentHChild, Look.Result);
  if Look.ApplyToAll then
  begin
    for i := 0 to Pred(EditorChildCount) do
      SetChildColors(EditorChildren(i), Look.Result);
    EditorOptionsChanged(EditorReplaceColors(Look.Result, ''));
  end
  else if Look.AsDefault then
    ApplyThemeColors;
end;

{ for new files: the colours go to the colour set of the design shown, the
  other settings keep none }
procedure TfmTinyHexer1Main.SetDefaultLook(const Props: string);
begin
  if THThemeDark and (FOwnDarkColors <> '') then
    FOwnDarkColors := EditorMergeColors(FOwnDarkColors, Props)
  else if THThemeDark then
    FDarkColors := EditorMergeColors(FDarkColors, Props)
  else if FOwnLightColors <> '' then
    FOwnLightColors := EditorMergeColors(FOwnLightColors, Props)
  else
    FLightColors := EditorMergeColors(FLightColors, Props);
  SaveConfigString(self, 'EditorColorsLight', FLightColors);
  SaveConfigString(self, 'EditorColorsDark', FDarkColors);
  // the files that are not open get the new look, too, but keep what is not look
  DeleteConfigSection(self, STR_INI_EDITOR, ['|bm', '|cv']);
  FEditor_PropertiesAsString := EditorReplaceColors(Props, '');
end;

procedure tfmTinyHexer1Main.ViewSynchronize(F1, F2: TfmChild; const Offset:
  Int64);
var
  i: integer;
begin
  if FGlobalOpts.TileOnSynchronize then
  begin
    for i := 0 to Pred(EditorChildCount) do
      EditorChildren(i).Enabled := False;
    F1.Enabled := True;
    F2.Enabled := True;
    SendMessage(ClientHandle, WM_MDITILE, MDITILE_SKIPDISABLED or
      MDITILE_VERTICAL, 0);
    for i := 0 to Pred(EditorChildCount) do
      EditorChildren(i).Enabled := True;
  end;
  F1.EnableSyncView(F2, Offset);
  F2.EnableSyncView(F1, -Offset);
  if FGlobalOpts.TileOnSynchronize then
  begin
    F2.Perform(UM_GETACTIVE, 0, 0);
    F1.Perform(UM_GETACTIVE, 0, 0);
  end;
  F2.Editor.Invalidate;
end;

procedure TfmTinyHexer1Main.acViewSynchronizeUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with TAction(Sender) do
    begin
      if CurrentHChild.IsSyncView(nil) then
      begin
        Enabled := True;
        Checked := True;
      end
      else
      begin
        Checked := False;
        Enabled := self.EditorChildCount > 1;
      end;
    end;
end;

procedure TfmTinyHexer1Main.acViewSynchronizeExecute(Sender: TObject);
var
  b: boolean;
  i: integer;
  ofs: Int64;
  s: string;
  E: TCustomTHHexEditor;
begin
  if HasCurrentHChild then
  begin
    b := FScriptArgs.Count > 0;
    // disable
    if CurrentHChild.IsSyncView(nil) then
      CurrentHChild.DisableSyncView
    else
      b := True;
    if b then
    begin
      if FScriptArgs.Count > 0 then
      begin
        i := StrToIntDef(FScriptArgs[0], 7);
        if i = 0 then
        begin
          ExtractScriptArg(s);
          TAction(Sender).AddParameter(False);
          Exit;
        end;
      end;
      if SelectEditor(STR_CHOOSESYNCVIEW, E, CurrentHEditor) then
      begin
        s := IntToStr(E.GetCursorPos - CurrentHEditor.GetCursorPos);
        if ExtractScriptArg(s) or CalcInputQuery(STR_QT_SYNC, STR_Q_SYNC, '-', s)
          then
        begin
          ofs := StrToInt64Def(s, 0);
          ViewSynchronize(CurrentHChild, TfmChild(E.Parent), -ofs);
          TAction(Sender).AddParameter(TfmChild(E.Parent).Caption);
          TAction(Sender).AddParameter(ofs);
        end;
      end
    end
    else
      TAction(Sender).AddParameter(False);
  end;
end;

// @ext

procedure TfmTinyHexer1Main.acMacroRecordPauseExecute(Sender: TObject);
var
  b: boolean;
begin
  b := CheckParamBoolScriptArg(Sender, not IsMacroPaused);
  if b then
    PauseMacro
  else
    ResumeMacro;
  TAction(Sender).Checked := b;
end;
procedure TfmTinyHexer1Main.acMacroRecordPauseUpdate(Sender: TObject);
begin
    with TAction(Sender) do
      Enabled := IsMacroRecording;
end;


procedure TfmTinyHexer1Main.acMacroRecordStopExecute(Sender: TObject);
var
  mac: TStrings;
  s: string;
  Save: TGateSave;
  WasPaused: Boolean;
begin
  WasPaused := IsMacroPaused;
  mac := TStringList.Create;
  try
    // the recording ends when the macro is saved, or is not wanted
    GetMacro(mac);
    if Bool(mac.count) then
    begin
      PauseMacro;
      if _LSaveDialog(STR_SAVE_SCRIPT_TITLE, STR_SAVE_SCRIPT_FILTER,s) then
      begin
        Save := TGateSave.Create(s);
        try
          mac.SaveToStream(Save.Stream);
          Save.Commit('');
        finally
          Save.Free;
        end;
      end
      else if MsgDlg(mdWarningYN, STR_MACRO_DISCARD, 0, mbNo) <> mrYes then
        Exit;
    end;
    StopMacro(mac);
    acMacroRecordPause.Checked := False;
  finally
    mac.Free;
    if not WasPaused then
      ResumeMacro;
  end;
end;
procedure TfmTinyHexer1Main.acMacroRecordStopUpdate(Sender: TObject);
begin
    with TAction(Sender) do
      Enabled := IsMacroRecording;
end;


procedure TfmTinyHexer1Main.acMacroRecordStartExecute(Sender: TObject);
begin
  acMacroRecordPause.Checked := False;
  StartMacro(Sender = acMacroRecordRelative);
end;
procedure TfmTinyHexer1Main.acMacroRecordStartUpdate(Sender: TObject);
begin
    with TAction(Sender) do
      Enabled := not IsMacroRecording;
end;

type
  TResImg = record
    Name: string;
    Index: integer;
    { a line icon: the module and resource, for the other theme }
    Inst: THandle;
    Png: string;
  end;
var
  ResImg: array of TResImg = nil;

{ the theme was switched: the line icons of the tool bar and of the modules
  are replaced by those of the other theme, at the same places }
procedure TfmTinyHexer1Main.ReloadThemeIcons;

  procedure ReplaceFrom(AInst: THandle; const ARes: string; First: Integer);
  var
    rs: TResourceStream;
    png: TPortableNetworkGraphic;
    tmp: TImageList;
    bmp: TBitmap;
    i: Integer;
  begin
    rs := TResourceStream.Create(AInst, ThemedResName(AInst, ARes), RT_RCDATA);
    png := TPortableNetworkGraphic.Create;
    tmp := TImageList.Create(nil);
    bmp := TBitmap.Create;
    try
      png.LoadFromStream(rs);
      tmp.Width := ilMain.Width;
      tmp.Height := ilMain.Height;
      tmp.AddSliced(png, Max(1, png.Width div ilMain.Width), 1);
      for i := 0 to Pred(tmp.Count) do
        if First + i < ilMain.Count then
        begin
          tmp.GetBitmap(i, bmp);
          ilMain.Replace(First + i, bmp, nil);
        end;
    finally
      bmp.Free;
      tmp.Free;
      png.Free;
      rs.Free;
    end;
  end;

var
  i: Integer;
begin
  try
    if FImageRes <> '' then
      ReplaceFrom(HInstance, FImageRes + '_PNG', 0);
    for i := 0 to Pred(Length(ResImg)) do
      if ResImg[i].Png <> '' then
        ReplaceFrom(ResImg[i].Inst, ResImg[i].Png, ResImg[i].Index);
  except
    // an icon that cannot be loaded keeps its old look
  end;
  RebuildDisabledImages;
  ToolBar1.Invalidate;
end;

procedure TfmTinyHexer1Main.ThemeChanged;
begin
  ThemeMainParts;
  // the hex views take the colours of the theme
  ApplyThemeColors;
  // the windows of the modules follow
  Tell(meTheme);
end;

{ the light colours (printing) }
function TfmTinyHexer1Main.DesignColors(Dark: Boolean): string;
begin
  if Dark then
    Result := StrUtils.IfThen(FOwnDarkColors <> '', FOwnDarkColors, FDarkColors)
  else
    Result := StrUtils.IfThen(FOwnLightColors <> '', FOwnLightColors, FLightColors);
end;

procedure TfmTinyHexer1Main.SetOwnColors(Dark: Boolean; Plugin: TCustomPlugin;
  const Value: TPluginVar);
var
  S: string;
begin
  S := Plugin.TextVarValue(Value);
  if S <> '' then
  begin
    if EditorMergeColors('', S) = '' then
      Plugin.Error(STR_ERR_SCRIPT_COLORS, USER_ERROR_PRG_EDITOR);
    if Dark then
      S := EditorMergeColors(FDarkColors, S)
    else
      S := EditorMergeColors(FLightColors, S);
  end;
  if Dark then
    FOwnDarkColors := S
  else
    FOwnLightColors := S;
  ApplyThemeColors;
end;

procedure TfmTinyHexer1Main.PluginFunc_Colors_Light(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res.T_Value := DesignColors(False);
end;

procedure TfmTinyHexer1Main.PluginSetVar_Colors_Light(Plugin: TCustomPlugin;
  const Value: TPluginVar);
begin
  SetOwnColors(False, Plugin, Value);
end;

// at the front of the title, so that the task bar shows it
function InstanceNameOf(const Value: string): string;
const
  MAX_NAME = 80;
var
  i: Integer;
begin
  Result := Value;
  for i := 1 to Length(Result) do
    if Result[i] < ' ' then
      Result[i] := ' ';
  Result := Trim(UTF8Copy(Trim(Result), 1, MAX_NAME));
end;

procedure TfmTinyHexer1Main.SetInstanceName(const Value: string);
begin
  FInstanceName := InstanceNameOf(Value);
  if FInstanceName = '' then
    Caption := STR_CAPTION
  else
    Caption := FInstanceName + ' - ' + STR_CAPTION;
  if IsElevated then
    Caption := Caption + STR_TITLE_ADMIN;
  if Assigned(FMcp) then
    McpWriteStatus;
end;

procedure TfmTinyHexer1Main.PluginFunc_Instance_Find(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  s: string;
  Wnd: HWND;
begin
  s := InstanceNameOf(Plugin.TextVarValue(Args[0]));
  Wnd := 0;
  if s <> '' then
    Wnd := FindInstance(s + ' - ' + STR_CAPTION);
  Res.Kind := vkByte;
  Res.B_Value := Ord(Wnd <> 0);
  if (Wnd <> 0) and (Length(Args) > 1) and (Plugin.CountVarValue(Args[1]) <> 0) then
  begin
    if IsIconic(Wnd) then
      ShowWindowAsync(Wnd, SW_RESTORE);
    SetForegroundWindow(Wnd);
  end;
end;

procedure TfmTinyHexer1Main.PluginFunc_Instance_Start(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
var
  s: string;
begin
  s := '';
  if Length(Args) > 0 then
    s := Plugin.TextVarValue(Args[0]);
  Res.Kind := vkByte;
  Res.B_Value := Ord(StartInstance(s));
end;

procedure TfmTinyHexer1Main.PluginFunc_Instance_Name(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res.T_Value := FInstanceName;
end;

procedure TfmTinyHexer1Main.PluginSetVar_Instance_Name(Plugin: TCustomPlugin;
  const Value: TPluginVar);
begin
  SetInstanceName(Plugin.TextVarValue(Value));
end;

procedure TfmTinyHexer1Main.PluginFunc_Colors_Dark(Plugin: TCustomPlugin;
  const Args: TPluginVars; var Res: TPluginVar);
begin
  Res.Kind := vkText;
  Res.T_Value := DesignColors(True);
end;

procedure TfmTinyHexer1Main.PluginSetVar_Colors_Dark(Plugin: TCustomPlugin;
  const Value: TPluginVar);
begin
  SetOwnColors(True, Plugin, Value);
end;

{ the own colours of a file, '' for none }
procedure TfmTinyHexer1Main.SetFileColors(AChild: TfmChild; Dark: Boolean;
  Plugin: TCustomPlugin; const PropName: string; const Value: TPluginVar);
var
  S: string;
begin
  S := Plugin.TextVarValue(Value);
  if (S <> '') and (EditorMergeColors('', S) = '') then
    Plugin.Error(STR_UT_BAD_PROP_VALUE, PropName, PLUGIN_ERROR_PROPERTY);
  S := EditorMergeColors('', S);
  if Dark then
    AChild.ColorsDark := S
  else
    AChild.ColorsLight := S;
  AChild.Editor.PropertiesAsString := ChildColors(AChild);
  AChild.Editor.Invalidate;
end;

function TfmTinyHexer1Main.LightColors: string;
begin
  Result := DesignColors(False);
end;

{ the colour set of the design shown }
function TfmTinyHexer1Main.ThemeColors: string;
begin
  Result := DesignColors(THThemeDark);
end;

{ the colours of a file in the design shown: its own over those of the design }
function TfmTinyHexer1Main.ChildColors(AChild: TfmChild): string;
begin
  if THThemeDark then
    Result := EditorMergeColors(DesignColors(True), AChild.ColorsDark)
  else
    Result := EditorMergeColors(DesignColors(False), AChild.ColorsLight);
end;

{ Colors as the own colours of a file in the design shown }
procedure TfmTinyHexer1Main.SetChildColors(AChild: TfmChild; const Colors: string);
begin
  if THThemeDark then
    AChild.ColorsDark := EditorColorDiff(Colors, DesignColors(True))
  else
    AChild.ColorsLight := EditorColorDiff(Colors, DesignColors(False));
end;

{ the light colours of a file, for printing }
function TfmTinyHexer1Main.LightColorsOf(E: TTHHexEditorEx): string;
begin
  Result := DesignColors(False);
  if Assigned(E) and (E.Parent is TfmChild) then
    Result := EditorMergeColors(Result, TfmChild(E.Parent).ColorsLight);
end;

function TfmTinyHexer1Main.ThemedProps(const Props: string): string;
begin
  Result := EditorReplaceColors(Props, ThemeColors);
end;

{ only the colours, straight to the editors: the child would add its defaults
  for the missing settings (fill byte) }
procedure TfmTinyHexer1Main.ApplyThemeColors;
var
  i: Integer;
begin
  for i := 0 to Pred(EditorChildCount) do
    with EditorChildren(i).Editor do
    begin
      PropertiesAsString := ChildColors(EditorChildren(i));
      Invalidate;
    end;
end;

{ the parts of the main window that keep their own colours: the tool bar
  and its icons, the tab bar, the work area (background and class brush) }
procedure TfmTinyHexer1Main.ThemeMainParts;
begin
  ToolBar1.Color := THTheme.Window;
  tcWindows.Color := THTheme.Window;
  if HandleAllocated and (ClientHandle <> 0) then
    MDIClientSetBack(ClientHandle, ColorToRGB(THTheme.Window));
  if FIconsDark <> THThemeDark then
  begin
    FIconsDark := THThemeDark;
    ReloadThemeIcons;
  end;
  ToolBar1.Invalidate;
end;

// the menu item of the command Name or the menu mn<Name>, nil without
function TfmTinyHexer1Main.FindCommandItem(Name: string): TMenuItem;
var
  c: TComponent;
  i: integer;
  Ref: TCmdRef;
begin
  if Name = MENU_CONTEXT then
    Exit(pmHexer.Items);
  Result := nil;
  c := nil;
  Ref := CmdResolve(Name);
  case Ref.Kind of
    crkProgram:
      c := FindComponent('ac' + Name);
    crkItem:
      c := Ref.Item as TComponent;
  end;
  if c = nil then
  begin
    c := FindComponent('mn' + Name);
    if c is TMenuItem then
    begin
      Result := TMenuItem(c);
      TMenuItem(c).Visible := True;
    end;
    Exit;
  end
  else
  begin
    // find menu item for that action
    for i := 0 to Pred(ComponentCount) do
      if Components[i] is TMenuItem then
        with TMenuItem(Components[i]) do
          if Action = c then
          begin
            Result := TMenuItem(Self.Components[i]);
            System.Break;
          end;
  end;
end;

// AItem next to or into the item of ABeside, which is the result
function TfmTinyHexer1Main.PlaceMenuItem(AItem: TMenuItem; const ABeside: string;
  APlace: TMenuPlace): TMenuItem;
begin
  Result := FindCommandItem(ABeside);
  if Result = nil then
  begin
    AItem.Free;
    raise Exception.CreateFmt('no menu item %s', [ABeside]);
  end;
  case APlace of
    mpAbove: Result.Parent.Insert(Result.MenuIndex, AItem);
    mpBelow: Result.Parent.Insert(Result.MenuIndex + 1, AItem);
    mpSubTop: Result.Insert(0, AItem);
    mpSubBottom: Result.Add(AItem);
  end;
end;

// the image kept under AKey, -1 without
function ImageOfKey(const AKey: string): Integer;
var
  i: Integer;
begin
  for i := 0 to High(ResImg) do
    if ResImg[i].Name = AKey then
      Exit(ResImg[i].Index);
  Result := -1;
end;

// a line icon that follows the theme; -1 without
function TfmTinyHexer1Main.AddThemedImage(AInst: THandle;
  const AKey, ARes: string): Integer;
begin
  Result := ImageOfKey(AKey);
  if Result >= 0 then
    Exit;
  Result := AddPngResource(AInst, ARes);
  if Result < 0 then
    Exit;
  SetLength(ResImg, Succ(Length(ResImg)));
  with ResImg[High(ResImg)] do
  begin
    Name := AKey;
    Index := Result;
    Inst := AInst;
    Png := ARes;
  end;
end;

{ the small icon of a program: "file" or "file,index"; "internal,index" is one of
  the images of this program. -1 without }
function TfmTinyHexer1Main.AddFileImage(const AKey, AFile: string): Integer;
var
  Index: Integer;
  FileName: string;
  Bmp: TBitmap;
begin
  Result := ImageOfKey(AKey);
  if (Result >= 0) or (AFile = '') then
    Exit;
  SplitIconName(AFile, FileName, Index);
  if FileName = 'internal' then
  begin
    if (Index >= 0) and (Index < ilMain.Count) then
      Result := Index;
    Exit;
  end;
  Bmp := TBitmap.Create;
  try
    if LoadFileIcon(AFile, Bmp) then
      Result := ilMain.AddMasked(Bmp, Bmp.Canvas.Pixels[0, 0]);
  finally
    Bmp.Free;
  end;
  if Result < 0 then
    Exit;
  SetLength(ResImg, Length(ResImg) + 1);
  ResImg[High(ResImg)] := Default(TResImg);
  ResImg[High(ResImg)].Name := AKey;
  ResImg[High(ResImg)].Index := Result;
end;

procedure TfmTinyHexer1Main.AddCommand(const Cmd: TModuleCommand);
var
  Item: TMenuItem;
  Act: TModuleAction;
  Near: TMenuItem;
begin
  Item := nil;
  Near := nil;
  if Cmd.Beside <> '' then
  begin
    Item := TMenuItem.Create(Self);
    Near := PlaceMenuItem(Item, Cmd.Beside, Cmd.Place);
  end;
  Act := TModuleAction.Create(Self);
  Act.Name := 'ac' + Cmd.Name;
  Act.ActionList := alMain;
  if (Near <> nil) and (Near.Action is TAction) then
    Act.Category := TAction(Near.Action).Category;
  Act.Caption := Cmd.Caption;
  Act.Hint := Cmd.Hint;
  if FindResource(HInstance, PChar(Cmd.Name + '_PNG'), RT_RCDATA) <> 0 then
    Act.ImageIndex := AddThemedImage(HInstance, 'module/' + Cmd.Name,
      Cmd.Name + '_PNG');
  Act.OnUpdate := Cmd.OnUpdate;
  Act.OnExecute := Cmd.OnExecute;
  Act.NoMacroAction := Cmd.NoMacro;
  if Item <> nil then
  begin
    Item.Name := 'mn' + Cmd.Name;
    Item.Action := Act;
  end;
end;

procedure TfmTinyHexer1Main.AddWindow(const Cmd: TModuleCommand;
  const Window: TToolWindow);
var
  C: TModuleCommand;
begin
  C := Cmd;
  C.OnExecute := ModuleWindowExecute;
  AddCommand(C);
  AddToolWindow(Window, FindComponent('ac' + C.Name) as TAction);
end;

procedure TfmTinyHexer1Main.SetHighlighter(Owner: TObject; const Proc: THighlightProc);
var
  i: Integer;
begin
  for i := High(FHighlighters) downto 0 do
    if FHighlighters[i].Owner = Owner then
      Delete(FHighlighters, i, 1);
  if Assigned(Proc) then
  begin
    SetLength(FHighlighters, Length(FHighlighters) + 1);
    FHighlighters[High(FHighlighters)].Owner := Owner;
    FHighlighters[High(FHighlighters)].Proc := Proc;
  end;
  for i := 0 to EditorChildCount - 1 do
    EditorChildren(i).Editor.Invalidate;
end;

procedure TfmTinyHexer1Main.AddLine(const Beside: string; Place: TMenuPlace);
var
  Item: TMenuItem;
begin
  Item := TMenuItem.Create(Self);
  Item.Caption := cLineCaption;
  PlaceMenuItem(Item, Beside, Place);
end;

{ TModuleItemAction }

function TModuleItemAction.GetMacroName: string;
begin
  Result := Command;
end;

// menus are removed also from within a menu command ("configure
// tools..." rebuilds the tool list). TMenuItem.Click of the lcl still uses menu
// item and action after executing (delphi too, but the freed memory still held
// the old values). so detach them at once and free them later
procedure ReleaseMenuPart(c: TComponent);
begin
  c.Name := '';
  if c is TMenuItem then
  begin
    if TMenuItem(c).Parent <> nil then
      TMenuItem(c).Parent.Remove(TMenuItem(c));
  end
  else if c is TContainedAction then
  begin
    if c is TModuleItemAction then
      CmdItemNames.Remove(c);
    TContainedAction(c).ActionList := nil;
  end;
  Application.ReleaseComponent(c);
end;

// in the settings, for an entry that goes and may come back
procedure TfmTinyHexer1Main.KeepShortcut(Action: TAction);
var
  i: Integer;
begin
  // it may be switched off for the moment
  RestoreShortcut(Action);
  i := FShortcutStorage.IndexOfAction(Action);
  if i >= 0 then
    FShortcutStorage.Delete(i);
  if Action.ShortCut = Action.DefaultShortCut then
    DeleteConfig(Self, STR_INI_SHORTCUTS, Copy(Action.Name, 3, MaxInt))
  else
    SaveConfigInt(Self, Copy(Action.Name, 3, MaxInt), Action.ShortCut,
      STR_INI_SHORTCUTS);
end;

// the button stays, hidden, until an entry with this name comes back
procedure TfmTinyHexer1Main.DetachToolButton(const AName: string);
var
  C: TComponent;
begin
  C := ToolBar1.FindComponent('tbb' + AName);
  if C is TToolButton then
  begin
    TToolButton(C).Action := nil;
    TToolButton(C).Hide;
  end;
end;

procedure TfmTinyHexer1Main.AddMenu(const Name, Caption, Beside: string;
  Place: TMenuPlace);
var
  Item: TMenuItem;
begin
  Item := TMenuItem.Create(Self);
  Item.Caption := Caption;
  PlaceMenuItem(Item, Beside, Place);
  Item.Name := 'mn' + Name;
end;

procedure TfmTinyHexer1Main.ShowItem(const Name: string; Value: Boolean);
var
  C: TComponent;
begin
  C := FindComponent('ac' + Name);
  if C is TAction then
  begin
    TAction(C).Visible := Value;
    TAction(C).Enabled := Value;
  end
  else
    (FindComponent('mn' + Name) as TMenuItem).Visible := Value;
  RethinkAllLines(MainMenu1.Items);
end;

procedure TfmTinyHexer1Main.SetItems(const List, Beside: string;
  Place: TMenuPlace; const Items: array of TModuleItem);
var
  C: TComponent;
  Near, Into, Item: TMenuItem;
  Act: TModuleItemAction;
  i, Index: Integer;
  F: TForm;
  Gone, Key: string; // keys of tool windows, | around each
begin
  Gone := '|';
  for i := High(FTools) downto 0 do
    if (FTools[i].Action is TModuleItemAction) and
      (TModuleItemAction(FTools[i].Action).List = List) then
    begin
      Gone := Gone + FTools[i].Window.Key + '|';
      Delete(FTools, i, 1);
    end;
  for i := ComponentCount - 1 downto 0 do
  begin
    C := Components[i];
    if (C is TModuleMenuItem) and (TModuleMenuItem(C).List = List) then
      ReleaseMenuPart(C)
    else if (C is TModuleItemAction) and (TModuleItemAction(C).List = List) then
    begin
      if not TModuleItemAction(C).NoShortcut then
      begin
        KeepShortcut(TAction(C));
        DetachToolButton(Copy(C.Name, 3, MaxInt));
      end;
      ReleaseMenuPart(C);
    end;
  end;
  Near := FindCommandItem(Beside);
  if Near = nil then
    raise Exception.CreateFmt('no menu item %s', [Beside]);
  if Place in [mpAbove, mpBelow] then
    Into := Near.Parent
  else
    Into := Near;
  case Place of
    mpAbove: Index := Near.MenuIndex;
    mpBelow: Index := Near.MenuIndex + 1;
    mpSubTop: Index := 0;
  else
    Index := Near.Count;
  end;
  for i := 0 to High(Items) do
  begin
    Item := TModuleMenuItem.Create(Self);
    TModuleMenuItem(Item).List := List;
    Item.Caption := Items[i].Caption;
    Into.Insert(Index + i, Item);
    if Item.IsLine then
      Continue;
    Act := TModuleItemAction.Create(Self);
    Act.List := List;
    Act.NoShortcut := Items[i].Key = '';
    Act.NoMacroAction := Items[i].NoMacro;
    Act.IsContent := Items[i].IsContent;
    if not Act.NoShortcut then
      Act.Name := 'ac' + Items[i].Key;
    if Items[i].Info.Name <> '' then
      if CmdItemNames.IsFree(Items[i].Info.Name) then
      begin
        Act.Command := Items[i].Info.Name;
        CmdItemNames.Add(Act, Items[i].Info);
      end
      else
        Log(llWarn, 'Module', Format(STR_CMD_NAME_TAKEN, [Items[i].Info.Name]));
    Act.ActionList := alMain;
    Act.Caption := Items[i].Caption;
    Act.Hint := Items[i].Hint;
    Act.Tag := Items[i].Tag;
    if Items[i].Icon <> '' then
      Act.ImageIndex := AddFileImage('icon/' + Items[i].Icon, Items[i].Icon)
    else if Items[i].Image <> '' then
      Act.ImageIndex := AddThemedImage(HInstance, 'module/' + Items[i].Image,
        Items[i].Image + '_PNG');
    if Items[i].Window.Key <> '' then
    begin
      Act.OnExecute := ModuleWindowExecute;
      Gone := StringReplace(Gone, '|' + Items[i].Window.Key + '|', '|', []);
      AddToolWindow(Items[i].Window, Act);
      if Items[i].Window.IsForm() then
      begin
        Items[i].Window.GetForm(F);
        Act.Checked := F.Visible;
      end
      else if not ToolDock.LayoutPending then
        LoadHelperWindow(FTools[High(FTools)]);
    end
    else
      Act.OnExecute := Items[i].OnExecute;
    Item.Action := Act;
    if not Act.NoShortcut then
    begin
      Act.DefaultKnown := True;
      Act.Suggested := Items[i].ShortCut;
      Act.ShortCut := LoadConfigInt(Self, Items[i].Key, 0, STR_INI_SHORTCUTS);
      C := ToolBar1.FindComponent('tbb' + Items[i].Key);
      if C is TToolButton then
      begin
        TToolButton(C).Action := Act;
        TToolButton(C).Visible := True;
      end;
    end;
  end;
  for Key in Gone.Split(['|'], TStringSplitOptions.ExcludeEmpty) do
    ToolDock.UnregisterForm(Key);
  SuggestShortCuts;
  if FShortCutsOff then
    EnableMenuShortcuts(False);
  RethinkAllLines(MainMenu1.Items);
end;

function TfmTinyHexer1Main.CurrentEditor: TTHHexEditorEx;
begin
  if HasCurrentHChild then
    Result := CurrentHEditor
  else
    Result := nil;
end;

function TfmTinyHexer1Main.EditorAt(Index: Integer): TTHHexEditorEx;
begin
  Result := EditorChildren(Index).Editor;
end;

function TfmTinyHexer1Main.EditorName(Index: Integer): string;
begin
  Result := EditorChildren(Index).Caption;
end;

procedure TfmTinyHexer1Main.ActivateEditor(Index: Integer);
begin
  with EditorChildren(Index) do
  begin
    BringToFront;
    SetFocus;
  end;
end;

function TfmTinyHexer1Main.ShowEditor(Editor: TObject): Boolean;
var
  i: Integer;
begin
  for i := 0 to EditorChildCount - 1 do
    if EditorAt(i) = Editor then
    begin
      ActivateEditor(i);
      Exit(True);
    end;
  Result := False;
end;

function TfmTinyHexer1Main.NewEditor: TTHHexEditorEx;
begin
  Result := NewEditorWindow('', True);
  Tell(meEditorOpened, Result);
end;

procedure TfmTinyHexer1Main.CloseEditor(Editor: TTHHexEditorEx);
begin
  (Editor.Parent as TfmChild).Close;
  Process_Messages;
end;

{ like the menu command with a file, which is recorded in a macro }
procedure TfmTinyHexer1Main.RunWithFile(Action: uMacro.TAction; const FileName: string);
begin
  ClearScriptArgs;
  AddScriptArg(FileName, False);
  try
    Action.Execute;
  finally
    ClearScriptArgs;
  end;
end;

procedure TfmTinyHexer1Main.RunFileOpen(const FileName: string);
begin
  RunWithFile(acFileOpen, FileName);
end;

procedure TfmTinyHexer1Main.SaveCurrentAs(const FileName: string);
begin
  RunWithFile(acFileSaveAs, FileName);
end;

procedure TfmTinyHexer1Main.RenameCurrent(const FileName: string);
begin
  if not HasCurrentHChild then
    Exit;
  CurrentHEditor._FileName := FileName;
  CurrentHChild.Caption := FileName;
  CurrentHChild.IconHandle := GetFileIconHandle(FileName);
  CurrentHEditor.Changed;
end;

{ False: there is none, or it was not saved. a file without changes needs nothing }
function TfmTinyHexer1Main.SaveCurrent: Boolean;
begin
  Result := HasCurrentHChild;
  if not Result then
    Exit;
  if CurrentHChild.IsDisk or CurrentHChild.IsVirtual then
  begin
    if CurrentHEditor.Modified then
      acFileSave.Execute;
    Result := not CurrentHEditor.Modified;
  end
  else if CurrentHEditor.Modified or not CurrentHEditor.HasFile then
    Result := SaveFile(CurrentHEditor, False);
end;

procedure TfmTinyHexer1Main.OpenFiles(Files: TStrings);
begin
  DoOpenFiles(Files, False);
end;

procedure TfmTinyHexer1Main.ChooseEditors(const Title, Prompt: string;
  Names: TStrings);
begin
  Names.Text := SelectEditorNames(Title, Prompt, Names, True, -1);
end;

function TfmTinyHexer1Main.AskOpenName(const Title, Filter: string;
  out Name: string; const Start: string): Boolean;
begin
  Result := _LOpenDialog(Title, Filter, Name, False, Start);
end;

function TfmTinyHexer1Main.AskSaveName(const Title, Filter, Ext: string;
  out Name: string): Boolean;
begin
  Result := _LSaveDialogExt(Title, Filter, Name, '', Ext);
end;

procedure TfmTinyHexer1Main.RunScript(const FileName, Params: string);
begin
  ExecuteScript(FileName, Params, akOwnScript);
end;

function TfmTinyHexer1Main.FindChildEditor(const ACaption: string; UseWildCard: boolean):
  TCustomTHHexEditor;
var
  fm: TFmChild;
begin
  fm := FindChild(ACaption, UseWildcard);
  if Assigned(fm) then
    Result := fm.Editor
  else
    Result := nil;
end;


function TfmTinyHexer1Main.FindChild(const ACaption: string; UseWildCard: boolean): TfmChild;
var
  i: integer;
begin
  Result := nil;
  if Bool(EditorChildCount) then
    for i := 0 to Pred(EditorChildCount) do
      if AnsiCompareFileName(ACaption, EditorChildren(i).Caption) = 0 then
      begin
        Result := EditorChildren(i);
        Break;
      end;
  if (Result = nil) and UseWildCard and Bool(EditorChildCount) then
    for i := 0 to Pred(EditorChildCount) do
      if MatchesMask(EditorChildren(i).Caption, ACaption) then
      begin
        Result := EditorChildren(i);
        Break;
      end;
end;

procedure TfmTinyHexer1Main.acFileInsertPartialFileUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := not (ReadOnlyView or NoSizeChange)
end;

procedure TfmTinyHexer1Main.acFileInsertPartialFileExecute(
  Sender: TObject);
var
  str: string;
  strM: TProgressMemoryStream;
  strF: TFileStream;
  start,
    count: Int64;

  S1,
    S2, S3: string;
  b: boolean;
  cr: TCursor;
begin
  if _LOpenDialog(STR_OPEN_INSERTPARTIAL_TITLE, STR_OPENSAVE_ANY_FILTER, str)
    then
  begin
    b := ExtractScriptArg(S1) and ExtractScriptArg(S2);
    with TdlgInsertPartialFile.Create(Application) do
    try
      S3 := LoadConfigString(self, 'Part:' + str + ':Start',
        Number2String(0), STR_INI_LOAD);
      edCStart.Text := S3;
      S3 := LoadConfigString(self, 'Part:' + str + ':End',
        '+' + Number2String(GetFileSize(str)), STR_INI_LOAD);
      edCEnd.Text := S3;
      if b or (ShowModal = mrOK) then
      begin
        if not b then
        begin
          S1 := edCStart.Text;
          S2 := edCEnd.Text;
        end;
        FilePart(S1, S2, GetFileSize(str), start, count);
        strF := TGateFileStream.Create(str, fmOpenRead or fmShareDenyNone);
        cr := Screen_WaitCursor;
        try
          strF.Position := start;
          strM := TProgressMemoryStream.Create;
          try
            strM.CopyFrom(strF, count);
            CurrentHEditor.PasteData(strM.Memory, strM.Size,
              STR_UNDO_INSERTFILE);
          finally
            strM.Free;
          end;
        finally
          Screen.Cursor := cr;
          strF.Free;
        end;
        TAction(Sender).AddParameter(str);
        TAction(Sender).AddParameter(S1);
        TAction(Sender).AddParameter(S2);
        SaveConfigString(self, STR_SAVE_PASTEOVERFILE_TITLE +
          STR_OPENSAVE_ANY_FILTER, str, STR_INI_LOAD);
        SaveConfigString(self, 'Part:' + str + ':Start',
          S1, STR_INI_LOAD);
        SaveConfigString(self, 'Part:' + str + ':End',
          S2, STR_INI_LOAD);
        SaveConfigString(self, 'Part:' + str + ':Start',
          S1, STR_INI_SAVE);
      end;
    finally
      Free;
    end;
  end;
end;

procedure TfmTinyHexer1Main.acFilePasteOverFileUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    TAction(Sender).Enabled := CurrentHEditor.DataSize > 0;
end;

procedure TfmTinyHexer1Main.acFilePasteOverFileExecute(Sender: TObject);
var
  strFile: string;
  strFrom: string;
  strSel: string;
  bParam: boolean;
  i: integer;
  bSelOnly: boolean;
  s: string;
  iStart: Int64;
  ilStart, ilCount: Int64;
  fs: TProgressFileStream;
  cr: TCursor;
begin
  if _LOpenDialog(STR_SAVE_PASTEOVERFILE_TITLE, STR_OPENSAVE_ANY_FILTER,
    strFile) then
  begin
    bSelOnly := False;
    bParam := ExtractScriptArg(strFrom);
    if bParam then
    begin
      bSelOnly := CurrentHEditor.SelCount <> 0;
      if ExtractScriptArg(strSel) then
      begin
        if TryStrToInt(strSel, i) then
          bSelOnly := i <> 0;
      end;
    end;

    with TdlgPasteOverFile.Create(Application) do
    try
      s := LoadConfigString(self, 'Part:' + strFile + ':Start',
        Number2String(0), STR_INI_SAVE);
      edCStart.Text := s;
      edFileName.Text := strFile;
      cbSelectedOnly.Checked := CurrentHEditor.SelCount <> 0;
      cbSelectedOnly.Enabled := CurrentHEditor.SelCount <> 0;
      if bParam or (ShowModal = mrOK) then
      begin
        if not bParam then
        begin
          strFrom := edCStart.Text;
          bSelOnly := cbSelectedOnly.Checked;
        end;
        iStart := FilePosition(strFrom, GetFileSize(strFile));

        if bSelOnly then
        begin
          with CurrentHEditor do
          begin
            ilStart := Min(SelStart, SelEnd);
            ilCount := Abs(SelCount);
          end;
        end
        else
        begin
          ilStart := 0;
          ilCount := CurrentHEditor.DataSize;
        end;

        cr := Screen_WaitCursor;
        fs := TProgressFileStream.Create(strFile, fmOpenWrite);
        try
          fs.Position := iStart;
          fs.WriteBuffer(CurrentHEditor.GetFastPointer(ilStart, ilCount)^, ilCount);
        finally
          Screen.Cursor := cr;
          fs.Free;
        end;
        TAction(Sender).AddParameter(strFile);
        TAction(Sender).AddParameter(strFrom);
        TAction(Sender).AddParameter(bSelOnly);
        SaveConfigString(self, 'Part:' + strFile + ':Start',
          strFrom, STR_INI_SAVE);
      end;
    finally
      Free;
    end;
  end;
end;

procedure TfmTinyHexer1Main.acToolsCalculatorExecute(Sender: TObject);
begin
  ToggleToolWindow(Ord(twCalc), Sender);
end;

procedure TfmTinyHexer1Main.acDiskOpenFileAsDriveExecute(
  Sender: TObject);
var
  diskInfo: TOpenDiskInfo;
  si: int64;
  ch: TFmChild;
  e, d: integer;
  i64: int64;
  s: string;
  b: boolean;
  i: integer;
begin
  b := ExtractScriptArg(s);
  si := 0;
  with TDlgOpenDiskImage.Create(Application) do
  try
    if (b and CalcDiskImage(s, diskinfo)) or (ShowModal = mrOK) then
    begin
      diskInfo := GetDiskImage(si);
      if b and ExtractScriptArg(s) and
        TryStrToInt64(s, i64) then
        diskInfo.SectorsAtOnce := i64;
      if b and ExtractScriptArg(s) and
        TryStrToInt64(s, i64) then
        si := i64;
      if b and ExtractScriptArg(s) and
        TryStrToInt64(s, i64) then
      begin
        diskinfo.BytesPerSector := i64;
        CalcLastSector(diskInfo);
      end;
      if b and ExtractScriptArg(s) and
        TryStrToInt(s, i) then
        diskInfo.ReadOnly := i <> 0;
      // a script of an ai tool gets the image read-only; the user can switch it off
      if AiActive then
        diskInfo.ReadOnly := True;
      ch := NewEditorWindow('', True).Parent as TfmChild;
      ch.OpenDiskImage(diskInfo, si);
      LoadEditorSettings(ch);
      ch.IconHandle := GetDiskIcon;
      Tell(meEditorOpened, ch.Editor);
      ilMain.GetIcon(IMG_DISK, ch.Icon);
      TAction(Sender).AddParameter(diskInfo.Device);
      TAction(Sender).AddParameter(diskInfo.SectorsAtOnce);
      TAction(Sender).AddParameter(si);
      TAction(Sender).AddParameter(diskInfo.BytesPerSector);
    end;
  finally
    Free;
  end;
end;

procedure TfmTinyHexer1Main.acEditUndoClearBufferUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor, TAction(Sender) do
      Enabled := CanUndo;
end;

procedure TfmTinyHexer1Main.acEditUndoClearBufferExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    if CheckBoolScriptArg(False) or
      (MsgDlg(mdConfirmYN, STR_MSG_CLEAR_UNDO, IDH_2016, mbNo) = mrYes) then
    begin
      CurrentHEditor.ResetUndo;
      TAction(Sender).AddParameter(True);
    end;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetAbsoluteUpdate(
  Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHChild, TAction(Sender) do
    begin
      Enabled := IsDisk or IsVirtual;
      Checked := Enabled and ShowAbsoluteOffset;
    end;
end;

procedure TfmTinyHexer1Main.acViewEditorOffsetAbsoluteExecute(
  Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHChild do
      if IsDisk or IsVirtual then
        ShowAbsoluteOffset :=
          CheckParamBoolScriptArg(Sender,  not ShowAbsoluteOffset);
end;

procedure TfmTinyHexer1Main.acViewPositionFromEOFUpdate(Sender: TObject);
begin
  acViewPositionFromEOF.Checked := FGlobalOpts.PosDisplayFromEOF;
  TAction(Sender).Enabled := True;
end;

procedure TfmTinyHexer1Main.acViewPositionFromEOFExecute(Sender: TObject);
begin
  FGlobalOpts.PosDisplayFromEOF := CheckParamBoolScriptArg(Sender,  not
    FGlobalOpts.PosDisplayFromEOF);
  UpdateStatusBar;
end;







procedure TfmTinyHexer1Main.StatusBar1ContextPopup(Sender: TObject;
  MousePos: TPoint; var Handled: Boolean);

  function StatusPos(X: Integer): TStatusType;

    function _Left(i: integer): integer;
    var
      j: integer;
    begin
      Result := 0;
      if i > 0 then
        for j := 0 to Pred(i) do
          Result := Result+StatusBar1.Panels[j].Width;
    end;

    function _Right(i: integer): integer;
    begin
      Result := _Left(i)+StatusBar1.Panels[i].Width;
    end;

  var
    i, j: integer;
  begin
    j := -1;
    with StatusBar1.Panels do
      for i := 0 to Pred(Count) do
        if (X >= _Left(i)) and ( X <= _Right(i)) then
        begin
          j := i;
          Break;
        end;
    for Result := Low(TStatusType) to High(TStatusType) do
      if TBL_STATUS_INDEX[Result] = j then
        Exit;
    Result := stHint; // a panel without context menu
  end;

begin
  FCurStat := StatusPos(MousePos.X);
  case FCurStat of
    stSize: StatusBar1.PopupMenu := pmStatusSize;
    stPosition, stSelection: StatusBar1.PopupMenu := pmStatusPosSel;
    stInsOVW: StatusBar1.PopupMenu := pmStatusInsOVW;
    stTranslation: StatusBar1.PopupMenu := pmStatusTranslation;
    stRecording: StatusBar1.PopupMenu := pmStatusRecording;
  else
    Handled := True;
  end;
end;

procedure TfmTinyHexer1Main.acViewToggleInsertModeUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
    begin
      TAction(Sender).Enabled := IsInsertModePossible;
      TAction(Sender).Checked := InsertMode;
    end;
end;

procedure TfmTinyHexer1Main.acViewToggleInsertModeExecute(Sender: TObject);
begin
  if HasCurrentHChild then
    with CurrentHEditor do
      InsertMode := CheckParamBoolScriptArg(Sender, not InsertMode);

end;

procedure TfmTinyHexer1Main.acCompareCompareSimilarityExecute(Sender: TObject);
var
  bSelOnly: boolean;
  bBigEndian: boolean;
  T, Stored: TNumberType;
  TypeNo: Int64;
  Bias: TFloat80;
  b: boolean;
  s, sP: string;
  AFrom, aCount: Int64;
  f: TfmChild;
begin
  (*
    file, data type, bias, selonly, bigendian
  *)
  b := False;
  bSelOnly := False;
  bBigEndian := False;
  T := nil;
  Bias := 0.0;
  if not ExtractScriptArg(sP) then
    sP := '';
  if ExtractScriptArg(s) then
  begin
    T := CompareTypeFromArg(s);
    if (T <> nil) and ExtractScriptArg(s) then
    begin
      try
        Bias := StrToFloat(s);
      except
        try
          Bias := ExprStrToFloat(s);
        except
          Bias := 0;
        end;
      end;
      if Bias <> 0 then
      begin
        b := True;
        bSelOnly := CheckBoolScriptArg(False);
        bBigEndian := CheckBoolScriptArg(False);
      end;
    end;
  end;
  ClearScriptArgs;
  if sP <> '' then
    AddScriptArg(sP);
  if not b then
  begin
    Stored := CompareTypeFromArg(LoadConfigString(self, 'TypeId', '', 'SimCmp'));
    if Stored <> nil then
      T := Stored;
    bBigEndian := LoadConfigBool(self, 'Big Endian', bBigEndian, 'SimCmp');
    bSelOnly := LoadConfigBool(self, 'SelOnly', bSelOnly, 'SimCmp');
    try
      Bias := StrToFloat(LoadConfigString(self, 'Bias', '0', 'SimCmp'));
    except
      try
        Bias := ExprStrToFloat(LoadConfigString(self, 'Bias', '0', 'SimCmp'));
      except
      end;
    end;
  end;
  if b or SelectSimilarityComparisonOptions(CurrentHEditor.SelCount <> 0, T, Bias, bSelOnly, bBigEndian) then
  begin
    // call docompare here
    with CurrentHEditor do
    begin
      if bSelOnly then
      begin
        AFrom := Min(SelStart, SelEnd);
        ACount := SelCount;
      end
      else
      begin
        AFrom := 0;
        ACount := DataSize;
      end;
      f := DoCompare(Sender, AFrom, ACount, True, T, bBigEndian, F80ToDouble(Bias));
      if Assigned(f) then
      begin
        SaveConfigString(self, 'TypeId', T.Id, 'SimCmp');
        SaveConfigInt(self, 'Big Endian', Integer(bBigEndian), 'SimCmp');
        SaveConfigInt(self, 'SelOnly', Integer(bSelOnly), 'SimCmp');
        try
          SaveConfigString(self, 'Bias', ExprFloatToStr(Bias), 'SimCmp');
        except
        end;
        ViewSynchronize(CurrentHChild, F, 0);
        f.Editor.Invalidate
      end;
    end;
    if TryStrToInt64(CompareTypeToArg(T), TypeNo) then
      TAction(Sender).AddParameter(TypeNo)
    else
      TAction(Sender).AddParameter(T.Id);
    try
      TAction(Sender).AddParameter(Bias);
    except
      TAction(Sender).AddParameter(0);
    end;
    TAction(Sender).AddParameter(bSelOnly);
    TAction(Sender).AddParameter(bBigEndian);
  end;
end;

procedure TfmTinyHexer1Main.acCompareCompareSimilarityUpdate(Sender: TObject);
begin
  if CheckEditorAction(Sender) then
    with CurrentHEditor do
      TAction(Sender).Enabled := (DataSize > 0) and (self.EditorChildCount
        >
        1);
end;


procedure TfmTinyHexer1Main.CopyasDecimal1Click(Sender: TObject);
var
  s: string;
begin
  s := StatusBar1.Panels[TBL_STATUS_INDEX[FCurStat]].Text;
  if Pos(':',s)>1 then
    s := Trim(Copy(s, Pos(':',s)+1,MaxInt));
  SetClipText(s);
end;






initialization

finalization
  FreeAndNil(slTextLineCount);

end.




