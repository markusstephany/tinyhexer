(*
  Tiny Hexer - TTHHexEditor, displays and edits binary data in hexadecimal notation
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Credits:
  - John Hamm
  - Christophe Le Corfec for introducing the EBCDIC format and the nice idea about
    half byte insert/delete
  - Philippe Chessa for his suggestions about AsText, AsHex and better support for
    the french keyboard layout
  - Daniel Jensen for octal offset display and the INS-key recognition stuff
  - Shmuel Zeigerman for introducing more flexible offset display formats
  - Vaf for reporting missing delver.inc and suggesting OnChange
  - Eugene Tarasov for reporting that setting the BytesPerColumn value to 4 at design
    time didn't work
  - FuseBurner for BytesPerUnit/RulerBytesPerUnit related suggestions
  - Motzi for SyncView/ShowPositionIfNotFocused related suggestions
  - Martin Hsiao for bcb compatibility and reporting some bugs when moving cursor beyond eof
  - Miyu for delphi 7 defines
  - Nils Hoyer for bcb testing, his help on creating a BCB6 package and standard actions support
  - Skamnitsly S.V for reporting a bug when doubleclicking the ruler bar
  - Pete Fraser for reporting problems with array properties under BCB
  - Andrew Novikov for bug reports and suggestions
  - Al for bug reports
  - Dieter Köhler for reporting the delphi vcl related CanFocus bug
  - Piotr Likus for reporting a cardinal<->integer related bug in the Undo method
  - Marc Girod for bug reports
  - Gerd Schwartz for reporting a bug with printing headers/footers that contain long texts
    (THHexEditorEx only)
  - Bogdan Ureche for reporting an integer overflow when moving the cursor over a large selection
  - Heybirder for reporting that delphi 6 has not TStringList.ValueFromIndex property
  - Magnus Flysjö for his Delphi2006 package and the updated MPDELVER.INC file
*)

unit THHexEditor;

{$MODE DELPHI}
{$ASMMODE INTEL}
{$R *.res}

interface

uses
  Windows, Messages, SysUtils, Classes, Contnrs, Graphics, Controls, Forms,
  LMessages, LCLType, Menus,
THCustomGrid, THAccessible, THCharTables, THCharsets;

type
  TGridCoord = THCustomGrid.TGridCoord;

const
  // block size in file i/o
  TH_FILEIO_BLOCKSIZE = $F000;

  // this message is posted to the hex editor when it should update the caret position
  CM_INTUPDATECARET = CM_BASE + $100;

  // this message is posted when an OnSelectionChange event is to be fired
  CM_SELECTIONCHANGED = CM_BASE + $101;

type
  // custom Exception class
  ETHHexEditor = class(Exception);

const
  // largest amount of data the editor can hold: it keeps all data in one
  // memory block, in practice the free memory is the limit
  THMaxDataSize = High(PtrInt);
  // largest amount of data for clipboard formats with a 32 bit size (the
  // regedit format, the own format for smaller data)
  THMaxClipDataSize = High(Integer);

// raises ETHHexEditor if ASize bytes cannot be held by the editor
procedure CheckDataSize(const ASize: Int64);

type

  (* bookmark record:
     defined by pressing SHIFT+CTRL+[0..9], goto bookmark by pressing CTRL+[0..9]

     - mPosition: file position
     - mInCharField: cursor in character pane (True) or hex number pane
  *)
  TTHBookMark = record
    mPosition: Int64;
    mInCharField: boolean;
  end;

  // array of bookmarks, representing keys 0..9
  TTHBookMarks = array[0..9] of TTHBookMark;
  TTHMarkPositions = array[0..9] of Int64;

  (* look of the editor's caret:
     - ckFull: full block
     - ckLeft: left line
     - ckBottom: bottom line
     - ckAuto: left line if InsertMode, full block if overwrite,
               bottom line if ReadOnlyView
  *)
  TTHCaretKind = (ckFull,
    ckLeft,
    ckBottom,
    ckAuto
    );

  (* action indicator used in OnProgress event handler:
    - pkLoad:  loading data
    - pkSave:  saving data
    - pkFind:  finding
  *)
  TTHProgressKind = (pkLoad,
    pkSave, pkFind
    );

  (* progress event handler, used in OnProgress

       - ProgressType: loading, saving or finding (see TTHProgressKind)
       - aName: name of file to be load from/saved to
       - Percent: current progress (0..100)
       - Cancel: if set to true, the load/save procedure will abort (no meaning in Find* methods)
  *)
  TTHProgressEvent = procedure(Sender: TObject;
    const ProgressType: TTHProgressKind;
    const aName: TFileName;
    const Percent: byte;
    var Cancel: boolean) of object;

  (* retrieve the "line number" to display by the application

       - Number: the number to convert to text
       - OffsetText: the resulting text output
  *)
  TTHGetOffsetTextEvent = procedure(Sender: TObject;
    const Number: int64;
    var OffsetText: string) of object;

  (* handler for custom search routines

     - Pattern: the data to find
     - PatLength: length of the data to find
     - SearchFrom: first search position
     - SearchUntil: last search position
     - IgnoreCase: treat upper and lower case as equal
     - Wildcard: Wildcard character (only used by FindWithWildcard)
     - FoundPos: result, set to -1 if data was not found
  *)
  TTHFindEvent = procedure(Sender: TObject;
    const Pattern: PChar; const PatLength: integer;
    const SearchFrom, SearchUntil: Int64;
    const IgnoreCase: boolean;
    const Wildcard: Char;
    var FoundPos: Int64) of object;

  // precompiled converted character table types for faster data search
  PTHFindTable = ^TTHFindTable;
  TTHFindTable = array[#0..#255] of Char;
  // the data to find are a utf-16 text: its characters are compared, not the bytes
  TTHFindWide = (fwNone, fwLittleEndian, fwBigEndian, fwUtf8);

  // flags internally used in the undo storage
  TTHUndoFlag = (
    // kind of undo storage
    ufKindBytesChanged,
    ufKindByteRemoved,
    ufKindInsertBuffer,
    ufKindReplace,
    ufKindAppendBuffer,
    ufKindNibbleInsert,
    ufKindNibbleDelete,
    ufKindConvert,
    ufKindSelection, // store a selection
    ufKindCombined,
    ufKindAllData, // store current data and size for complete undo
    // additional information
    ufFlagByte1Changed,
    ufFlagByte2Changed,
    ufFlagModified,
    ufFlag2ndByteCol,
    ufFlagInCharField,
    ufFlagHasSelection,
    ufFlagInsertMode,
    ufFlagHasDescription
    );

  // set of undo flags
  TTHUndoFlags = set of TTHUndoFlag;

type
  { the colours of the hex view, one per role. the order is that of the
    colour lines of LightEditorColors/DarkEditorColors (THHexEditorEx), not
    the order of TH_PUBLIC_PROPS; the stored colour sets depend on it }
  TTHEditorColorRole = (ecFont, ecBackground, ecActiveFieldBackground, ecChangedText,
    ecChangedBackground, ecCursorFrame, ecNonFocusCursorFrame, ecOffset, ecOffsetBackground,
    ecCurrentOffset, ecCurrentOffsetBackground, ecEvenColumn, ecOddColumn, ecGrid,
    ecValueEditFore, ecValueEditBack, ecCompareFore, ecCompareBack);
  TTHEditorColorTable = array[TTHEditorColorRole] of TColor;

const
  { the colours of the hex view in the two designs; fixed values, never
    system colours (the theme engine maps those in the dark design). the
    literals are BGR, the comments give RGB }
  EDITOR_COLORS_LIGHT: TTHEditorColorTable = (
    $00000000,   // font                      #000000
    $00FFFFFF,   // background                #FFFFFF
    $00FFFFFF,   // active field background   #FFFFFF
    $00000080,   // changed text              #800000
    $00A8FFFF,   // changed background        #FFFFA8
    $00800000,   // cursor frame              #000080
    $00FFFF00,   // non focus cursor frame    #00FFFF
    $00000000,   // offset                    #000000
    $00F0F0F0,   // offset background         #F0F0F0
    $00FFFFFF,   // current offset            #FFFFFF
    $00A0A0A0,   // current offset background #A0A0A0
    $00800000,   // even column               #000080
    $00FF0000,   // odd column                #0000FF
    $00F0F0F0,   // grid                      #F0F0F0
    $00000000,   // value edit fore           #000000
    $0000FFFF,   // value edit back           #FFFF00
    $00000000,   // compare fore              #000000
    $00C0DCC0);  // compare back              #C0DCC0
  EDITOR_COLORS_DARK: TTHEditorColorTable = (
    $00E0E0E0,   // font                      #E0E0E0
    $001F1F1F,   // background                #1F1F1F
    $001F1F1F,   // active field background   #1F1F1F
    $00A499FF,   // changed text              #FF99A4
    $00262744,   // changed background        #442726
    $00FFC24C,   // cursor frame              #4CC2FF
    $008A7A2A,   // non focus cursor frame    #2A7A8A
    $00A6A6A6,   // offset                    #A6A6A6
    $00262626,   // offset background         #262626
    $00FFFFFF,   // current offset            #FFFFFF
    $009E5A00,   // current offset background #005A9E
    $00D4D4D4,   // even column               #D4D4D4
    $00FFB66C,   // odd column                #6CB6FF
    $00383838,   // grid                      #383838
    $00FFFFFF,   // value edit fore           #FFFFFF
    $00005B6B,   // value edit back           #6B5B00
    $00FFFFFF,   // compare fore              #FFFFFF
    $003A5E2E);  // compare back              #2E5E3A

{ the colours of the hex view in the dark (True) or the light design }
function EditorColorTable(Dark: Boolean): TTHEditorColorTable;

type
  // persistent color storage (contains the colors in hex editors)
  TTHColors = class(TPersistent)
  private
    FParent: TControl;
    FOffset: TColor;
    FOddColumn: TColor;
    FEvenColumn: TColor;
    FCursorFrame: TColor;
    FNonFocusCursorFrame: TColor;
    FBackground: TColor;
    FChangedText: TColor;
    FChangedBackground: TColor;
    FCurrentOffsetBackground: TColor;
    FOffsetBackground: TColor;
    FActiveFieldBackground: TColor;
    FCurrentOffset: TColor;
    FGrid: TColor;
    FValueEditFore: TColor;
    FValueEditBack: TColor;
    FCompareFore: TColor;
    FCompareBack: TColor;
    procedure SetCustomColor(const Index: Integer; const Value: TColor);
    procedure SetOffsetBackground(const Value: TColor);
    procedure SetCurrentOffset(const Value: TColor);
    procedure SetParent(const Value: TControl);
    procedure SetGrid(const Value: TColor);
    procedure SetBackground(const Value: TColor);
    procedure SetChangedBackground(const Value: TColor);
    procedure SetChangedText(const Value: TColor);
    procedure SetCursorFrame(const Value: TColor);
    procedure SetEvenColumn(const Value: TColor);
    procedure SetOddColumn(const Value: TColor);
    procedure SetOffset(const Value: TColor);
    procedure SetActiveFieldBackground(const Value: TColor);
    procedure SetCurrentOffsetBackground(const Value: TColor);
    procedure SetNonFocusCursorFrame(const Value: TColor);
  public
    constructor Create(Parent: TControl);
    procedure Assign(Source: TPersistent); override;
    // parent hex editor control
    property Parent: TControl read FParent write SetParent;
  published
    // background color
    property Background: TColor read FBackground write SetBackground;
    // background color of modified bytes (in overwrite mode)
    property ChangedBackground: TColor read FChangedBackground write
      SetChangedBackground;
    // foreground color of modified bytes (in overwrite mode)
    property ChangedText: TColor read FChangedText write SetChangedText;
    // color of the cursor and position frame in the second pane
    property CursorFrame: TColor read FCursorFrame write SetCursorFrame;
    // foreground color of the line offsets
    property Offset: TColor read FOffset write SetOffset;
    // foreground color of odd columns
    property OddColumn: TColor read FOddColumn write SetOddColumn;
    // foreground color of even columns
    property EvenColumn: TColor read FEvenColumn write SetEvenColumn;
    // background color of the current line in the offset pane (gutter)
    property CurrentOffsetBackground: TColor read FCurrentOffsetBackground write
      SetCurrentOffsetBackground;
    // background color of the offset pane (gutter)
    property OffsetBackground: TColor read FOffsetBackground write
      SetOffsetBackground;
    // foreground color of the current line in the offset pane (gutter)
    property CurrentOffset: TColor read FCurrentOffset write SetCurrentOffset;
    // pen color of the grid
    property Grid: TColor read FGrid write SetGrid;
    // color of a cursor frame in a non-focused editor
    property NonFocusCursorFrame: TColor read FNonFocusCursorFrame write
      SetNonFocusCursorFrame;
    // background color of the active field (hex/chars)
    property ActiveFieldBackground: TColor read FActiveFieldBackground write
      SetActiveFieldBackground;
    property ValueEditFore: TColor index 1 read FValueEditFore write SetCustomColor;
    property ValueEditBack: TColor index 2 read FValueEditBack write SetCustomColor;
    property CompareFore: TColor index 3 read FCompareFore write SetCustomColor;
    property CompareBack: TColor index 4 read FCompareBack write SetCustomColor;
  end;

  // stream class for internal storage/undo
  TTHMemoryStream = class(TMemoryStream)
  private
    function PointerAt(const APosition, ACount: Int64): Pointer;
  protected
    function Realloc(var NewCapacity: PtrInt): Pointer; override;
  public
    // gets the memory for ASize bytes without changing the size
    procedure Reserve(const ASize: Int64);
    function GetAddress(const Index, Count: Int64): PByte;
    procedure ReadBufferAt(var Buffer; const APosition, ACount: Int64);
    procedure WriteBufferAt(const Buffer; const APosition, ACount: Int64);
    procedure Move(const AFromPos, AToPos, ACount: Int64);
    procedure Translate(FromSet, ToSet: TTHCharset; const
      APosition, ACount: Int64);
    function GetAsHex(const APosition, ACount: Int64; const SwapNibbles:
      Boolean): string;
  end;

  // one bit per data byte with a 64 bit index (the modified bytes); setting
  // a bit behind the end enlarges the array, reading behind the end gives False
  TTHBitArray = class
  private
    FWords: array of QWord;
    FSize: Int64;
    procedure SetSize(const Value: Int64);
    function GetBit(const Index: Int64): Boolean;
    procedure SetBit(const Index: Int64; const Value: Boolean);
  public
    property Size: Int64 read FSize write SetSize;
    property Bits[const Index: Int64]: Boolean read GetBit write SetBit; default;
  end;

  // undo storage implementation
  TTHUndoStorage = class;

  // offset format flags
  TTHOffsetFormatFlag = (offCalcWidth,
    // calculate minwidth depending on data size (width field = '-')
    offCalcRow,
    // calculate _BytesPerUnit depending on bytes per row (=real line numbers)
    offCalcColumn, // the same for bytes per column (= column numbers)
    offBytesPerUnit // use BytesPerUnit property
    );

  // set of the above flags
  TTHOffsetFormatFlags = set of TTHOffsetFormatFlag;

  // offset format record
  TTHOffsetFormat = record
    Format: string; // format as string
    Prefix,
      Suffix: string; // split format
    MinWidth: integer; // min length of value (zero padded on the left)
    Flags: // auto calculation flags
    TTHOffsetFormatFlags;
    Radix, // radix (base) of display (2..16)
    _BytesPerUnit: byte; // length of one unit (1 Byte...BytesPerRow Bytes)
  end;

  TCustomTHHexEditor = class;

  TTHGetColorEvent = procedure(Sender: TCustomTHHexEditor; var Fore, Back:
    TColor; var Bold: boolean) of object;

  // protected ancestor of the hex editor components
  TTHVar = record
    Name: string;
    IsInt: boolean;
    IVal: int64;
    TVal: string;
  end;

  TInvalidKeyUDEvent = procedure(Sender: TObject; const IsUpKey: boolean) of object;
  // a typed character, as character code of WM_CHAR (see OnTypedChar)
  TTHTypedCharEvent = procedure(Sender: TObject; const CharCode: Word) of object;
  // the data change: ACount bytes from APosition on, as many as there were or will be
  TTHDataChangeEvent = procedure(Sender: TObject; const APosition, ACount: Int64) of object;
  // a key on its way to the editor (see OnMapChar)
  TTHMapCharEvent = procedure(Sender: TObject; var AChar: WideChar) of object;

  TTHVars = array of TTHVar;

  TCustomTHHexEditor = class(TTHCustomGrid)
  private
    FColWidths: array of integer;
    FIsViewSyncing: boolean;
    FIntLastHexCol: integer;
    FFindTable,
      FFindTableI: TTHFindTable;
    FFindWide: TTHFindWide;
    FFoundLen: Int64;
    FIsMaxOffset: boolean;
    FFindProgress: boolean;
    FBlockSize: Integer;
    FSepCharBlocks: boolean;
    FOnGetOffsetText: TTHGetOffsetTextEvent;
    FFixedFileSize: boolean;
    FCharWidth,
      FCharHeight: integer;
    FTextAscent: integer;
    FBookmarkImageList: TImageList;
    FInsertModeOn: boolean;
    FCaretBitmap: HBITMAP;
    FColors: TTHColors;
    FBytesPerRow: integer;
    FOffSetDisplayWidth: integer;
    FBytesPerRowDup: integer;
    FDataStorage: TTHMemoryStream;
    FSwapNibbles: integer;
    FFocusFrame: boolean;
    FIsFileReadonly: boolean;
    FBytesPerCol: integer;
    FPosInCharField,
      FLastPosInCharField: boolean;
    FFileName: string;
    FModifiedBytes: TTHBitArray;
    FBookmarks: TTHBookMarks;
    FSelStart,
      FSelPosition,
      FSelEnd: Int64;
    FSelBeginPosition: Int64;
    FCharset: TTHCharset;
    FCaretKind: TTHCaretKind;
    FReplaceUnprintableCharsBy: char;
    FAllowInsertMode: boolean;
    FWantTabs: boolean;
    FReadOnlyView: boolean;
    FHideSelection: boolean;
    FGraySelOnLostFocus: boolean;
    FOnProgress: TTHProgressEvent;
    FMouseDownAt: TPoint;
    FShowDrag: boolean;
    FDropCol: integer;
    FDropRow: Int64;
    FOnInvalidKey,
      FOnTopLeftChanged: TNotifyEvent;
    FOnInvalidKeyUD: TInvalidKeyUDEvent;
    FOnTypedChar: TTHTypedCharEvent;
    FOnDataChange: TTHDataChangeEvent;
    FOnMapChar: TTHMapCharEvent;
    // first half of a typed character beyond U+FFFF, 0 if none waits
    FHighSurrogate: Word;
    FAutoBytesPerRow: boolean;
    FSetAutoBytesPerRow: boolean;
    FDrawGridLines: boolean;
    FDrawGutter3D: boolean;
    FGutterWidth: integer;
    FOffsetFormat: TTHOffsetFormat;
    FSelectionPossible: boolean;
    // while the editor changes its size and moves the cursor for it, the selection
    // stays (see SelectCell)
    FGridResizing: integer;
    FBookmarkBitmap: TBitmap;
    FCursorList: array of integer;
    FHasCustomBMP: boolean;
    FStreamFileName: string;
    FHasFile: boolean;
    FMaxUndo: integer;
    FHexChars: array[0..15] of char;
    FHexLowerCase: boolean;
    FOnChange: TNotifyEvent;
    FOnReadOnlyChanged: TNotifyEvent;
    FShowRuler: boolean;
    FBytesPerUnit: Integer;
    FRulerBytesPerUnit: Integer;
    FOnSelectionChanged: TNotifyEvent;
    FSelectionChangedCount: Integer;
    FShowPositionIfNotFocused: Boolean;
    FOffsetHandler: Boolean;
    FUsedRulerBytesPerUnit: Integer;
    FIsSelecting: boolean;
    FMouseUpCanResetSel: boolean;
    FUndoStorage: TTHUndoStorage;
    FMaskedChars: TSysCharSet;
    FOnGetColor: TTHGetColorEvent;
{$IFDEF FAT}
    FVars: TTHVars;
    FVarNames: string;
    FVarOffset: int64;
{$ENDIF}
    FOnBookmarkChanged: TNotifyEvent;
    FOnWildcardFind: TTHFindEvent;
    FOnFind: TTHFindEvent;
    FSetDataSizeFillByte: Byte;
    FRulerNumberBase: byte;
    property Color;
    procedure WriteToFile(const Filename: string);
    procedure RecalcBytesPerRow;
    function IsFileSizeFixed: boolean;
    procedure InternalErase(const KeyWasBackspace: boolean; const UndoDesc:
      string = '');
    procedure SetReadOnlyView(const Value: boolean);
    procedure SetCaretKind(const Value: TTHCaretKind);
    procedure SetFocusFrame(const Value: boolean);
    procedure SetBytesPerColumn(const Value: integer);
    procedure SetSwapNibbles(const Value: boolean);
    function GetSwapNibbles: boolean;
    function GetBytesPerColumn: integer;
    procedure SetOffsetDisplayWidth;
    procedure SetColors(const Value: TTHColors);
    procedure SetReadOnlyFile(const Value: boolean);
    procedure SetCharset(Value: TTHCharset);
    function GetCharsetId: Integer;
    procedure SetCharsetId(const Value: Integer);
    procedure SetModified(const Value: boolean);
    procedure SetChanged(DataPos: Int64; const Value: boolean);
    procedure SetFixedFileSize(const Value: boolean);
    procedure SetAllowInsertMode(const Value: boolean);
    function GetInsertMode: boolean;
    procedure SetWantTabs(const Value: boolean);
    procedure SetHideSelection(const Value: boolean);
    procedure SetGraySelectionIfNotFocused(const Value: boolean);
    function CalcColCount: integer;
    function GetLastCharCol: integer;
    function GetPropColCount: integer;
    function GetPropRowCount: Int64;
    function GetMouseOverSelection: boolean;
    function CursorOverSelection(const X, Y: integer): boolean;
    function MouseOverFixed(const X, Y: integer): boolean;
    // OldCount bytes at APos become NewCount bytes
    procedure AdjustBookmarks(const APos, OldCount, NewCount: Int64);
    procedure IntSetCaretPos(const X, Y, ACol: integer);
    procedure TruncMaxPosition(var DataPos: Int64);
    procedure SetSelection(DataPos, StartPos, EndPos: Int64);
    function GetCurrentValue: integer;
    procedure SetInsertMode(const Value: boolean);
    function GetModified: boolean;
    procedure SetBytesPerRow(const Value: integer);
    procedure SetMaskChar(const Value: char);
    procedure SetAsText(const Value: string);
    procedure SetAsHex(const Value: string);
    function GetAsText: string;
    function GetAsHex: string;
    procedure WMTimer(var Msg: TWMTimer); message WM_TIMER;
    // show or hide caret depending on row/col in view
    procedure CheckSetCaret;
    // get the row according to the given buffer position
    function GetRow(const DataPos: Int64): Int64;
    // invalid key pressed
    procedure WrongKey;
    procedure WrongUpKey;
    procedure WrongDownKey;
    // create an inverting caret bitmap
    procedure CreateCaretGlyph;
    // get start of selection
    function GetSelStart: Int64;
    // get end of selection
    function GetSelEnd: Int64;
    // get selection count
    function GetSelCount: Int64;
    // set selection start
    procedure SetSelStart(aValue: Int64);
    // set selection end
    procedure SetSelEnd(aValue: Int64);
    procedure SetSelCount(aValue: Int64);
    // position the caret in the given field
    procedure SetInCharField(const Value: boolean);
    // is the caret in the char field ?
    function GetInCharField: boolean;
    // insert a buffer (internal)
    procedure InternalInsertBuffer(Buffer: PChar; const Size, Position:
      Int64);
    // append some data (int)
    procedure InternalAppendBuffer(Buffer: PChar; const Size: Int64);
    // store the caret properties
    procedure InternalGetCurSel(var StartPos, EndPos: Int64; var ACol: integer;
      var ARow: Int64);
    // delete data
    procedure InternalDelete(StartPos, EndPos: Int64; ACol: integer; ARow: Int64);
    // delete one half byte
    function InternalDeleteNibble(const Pos: Int64;
      const HighNibble: boolean): boolean;
    // insert half byte
    function InternalInsertNibble(const Pos: Int64; const HighNibble:
      boolean): boolean;
    // used by nibble functions
    function CreateShift4BitStream(const StartPos: Int64; var FName:
      TFileName): TFileStream;
    // convert a given amount of data from ansi to something different and vice versa
    procedure InternalConvertRange(const aFrom, aTo: Int64; aFromSet,
      aToSet: TTHCharset);
    // move data in buffer to a different position
    procedure MoveFileMem(const aFrom, aTo, aCount: Int64);
    function GetBookmark(Index: byte): TTHBookMark;
    procedure SetBookmark(Index: byte; const Value: TTHBookMark);
    procedure SetBookmarkVals(const Index: byte; const Position: Int64; const
      InCharField: boolean);
    procedure SetDrawGridLines(const Value: boolean);
    procedure SetGutterWidth(const Value: integer);
    // images have changed
    procedure BookmarkBitmapChanged(Sender: TObject);
    procedure DrawQuickMark(const ARect: TRect; Index: Integer; InCharField: Boolean);
    procedure SetBookmarkBitmap(const Value: TBitmap);
{$IFDEF FAT}
    procedure SetTVar(const VarName, VarValue: string);
    function GetTVar(const VarName: string): string;
    procedure SetIVar(const VarName: string; const VarValue: int64);
    function GetIVar(const VarName: string): int64;
    function GetIsTVar(const VarName: string): Boolean;
    function GetIsIVar(const VarName: string): Boolean;
    procedure SetVarOffset(const Value: int64);
    function GetVarsAsString: string;
    procedure SetVarsAsString(const Value: string);
{$ENDIF}
    // frees the data, or the undo storage
    procedure FreeStorage(FreeUndo: boolean = False);
    function GetCanUndo: boolean;
    function GetCanRedo: boolean;
    function GetUndoDescription: string;
    function GetOffsetFormat: string;
    procedure SetOffsetFormat(const Value: string);
    // generate offset format
    procedure GenerateOffsetFormat(Value: string);
    procedure SetHexLowerCase(const Value: boolean);
    procedure SetDrawGutter3D(const Value: boolean);
    procedure SetShowRuler(const Value: boolean);
    procedure SetBytesPerUnit(const Value: integer);
    procedure SetRulerString;
    procedure CheckSelectUnit(var AStart, AEnd: Int64);
    procedure SetRulerBytesPerUnit(const Value: integer);
    procedure SetShowPositionIfNotFocused(const Value: Boolean);
    function GetDataAt(Index: Int64): Byte;
    procedure SetDataAt(Index: Int64; const Value: Byte);
    // why the data cannot be shown as utf-16, empty: it can
    function Utf16Refusal: string;
    // moves only the cursor, the selection stays
    procedure MoveCellTo(const ACol, ARow: Integer);
    procedure SetAutoBytesPerRow(const Value: Boolean);
    function GetPositionAtCursor(const ACol: integer; const ARow: Int64): Int64;
    function GetIsCharFieldCol(const ACol: integer): Boolean;
    procedure SetDataSize(const Value: Int64);
    procedure SetBlockSize(const Value: Integer);
    procedure SetSepCharBlocks(const Value: boolean);
    procedure SetFindProgress(const Value: boolean);
    procedure SetRulerNumberBase(const Value: byte);
    procedure SetMaskedChars(const Value: TSysCharSet);
  protected
    FRulerString: string;
    FRulerCharString: string;
    FDrawDataPosition: Int64;
    FDrawDataPositionIsHex: boolean;
    // used by TTHHexEditorEx for internal drag 'n' drop
    FFixedFileSizeOverride: boolean;
    // used by TTHHexEditorEx for internal undo changing
    FModified: boolean;
    function DoMouseWheelDown(Shift: TShiftState; MousePos: TPoint): boolean;
      override;
    function DoMouseWheelUp(Shift: TShiftState; MousePos: TPoint): boolean;
      override;
    // actually used bytes per unit
    property UsedRulerBytesPerUnit: Integer read FUsedRulerBytesPerUnit;
    // True: cells are currently to be selected
    property IsSelecting: boolean read FIsSelecting;
    // True: MouseUp resets selection
    property MouseUpCanResetSel: boolean read FMouseUpCanResetSel write
      FMouseUpCanResetSel;
    // memory stream which contains the undo/redo data
    property UndoStorage: TTHUndoStorage read FUndoStorage;
    // stream that contains the data
    property DataStorage: TTHMemoryStream read FDataStorage;
    // fire OnSelectionChange
    procedure SelectionChanged; virtual;
    // set a new selection
    procedure NewSelection(SelFrom, SelTo: Int64);
    // get the current mouse position
    function CheckMouseCoord(var X, Y: integer): TGridCoord;
    function SelectToEdge(const AMouse: TPoint): Boolean;
    // assure the value is a multiple of FBytesPerUnit
    procedure CheckUnit(var AValue: Int64);
    // returns the drop file position after a drag'n'drop operation
    function DropPosition: Int64;
    // copy a stream to a second one and fire the OnProgress handler
    procedure Stream2Stream(strFrom, strTo: TStream; const Operation:
      TTHProgressKind; const Count: Int64 = -1);
    (* allows descendants to take special action if contents are to be saved
     to the file from where the data was load *)
    procedure PrepareOverwriteDiskFile; virtual;
    (* the name of the backup to make when the data are saved over the file
      they came from ('' = none); SaveToFile makes it while replacing the file *)
    function BackupFileFor(const AFileName: string): string;
    procedure CheckNotOwnFile(const AFileName: string);
    // store the current Cursor and set it to crHourGlass (see also OldCursor)
    procedure WaitCursor;
    // reset the Cursor to the previous value (see also WaitCursor)
    procedure OldCursor;
    procedure Paint; override;
    // view changed
    procedure TopLeftChanged; override;
    // adjust cell widths/heights depending on font, offset format, bytes per row/column...
    procedure AdjustMetrics;
    // get the size of the contained data
    function GetDataSize: Int64;
    // calculate the grid sizes
    procedure CalcSizes;
    // select one cell
    function SelectCell(ACol: longint; ARow: Int64): boolean; override;
    // get the data position depending on col and row
    function GetPosAtCursor(const aCol: integer; const aRow: Int64): Int64;
    // vice versa
    function GetCursorAtPos(const aPos: Int64; const aChars: boolean):
      TGridCoord;
    // get the column of the other field (hex<->char)
    function GetOtherFieldCol(const aCol: integer): integer;
    // get the column of the other field (hex<->char)
    function GetOtherFieldColCheck(const aCol: integer): integer;
    // can the cell be selected ?
    function CheckSelectCell(aCol: integer; aRow: Int64): boolean;
    // char message handler, a typed character
    procedure WMChar(var Msg: TWMChar); message WM_CHAR;
    // enter one character, typed or from TypeChar
    procedure EnterChar(var Msg: TWMChar);
    // both halves of a character beyond U+FFFF
    procedure EnterSurrogates(const AHigh, ALow: Word);
    procedure EnterBytes(AChar: string);
    // OnMapChar, False if the character is dropped
    function MapChar(var AChar: WideChar): Boolean;
    // the ansi byte of a character for the current view, False if it has none or
    // if the oem view takes the character itself
    function CharToKeyByte(const AChar: WideChar; out AByte: Byte): Boolean;
    // one message of a typed or played character, ANotify: OnTypedChar
    procedure TakeChar(var Msg: TWMChar; const ANotify: Boolean);
    // left arrow and backspace, from KeyDown and TypeChar
    procedure KeyLeftOrBack(const Key: Word; const Shift: TShiftState);
    procedure WMImeChar(var Msg: TWMChar); message WM_IME_CHAR;
    // characters above #255 bypass the lcl's ansi conversion
    procedure UTF8KeyPress(var UTF8Key: TUTF8Char); override;
    // shortcuts before KeyDown like in the vcl
    procedure CNKeyDown(var Message: TLMKeyDown); message CN_KEYDOWN;
    // ascii keys mapped to a byte from $80 on
    procedure CNChar(var Message: TLMKeyUp); message CN_CHAR;
    // posted message to update the caret position
    procedure CMINTUPDATECARET(var Msg: TMessage); message CM_INTUPDATECARET;
    // posted message to fire an OnSelectionChanged event
    procedure CMSelectionChanged(var Msg: TMessage); message
      CM_SELECTIONCHANGED;
    // for shortcuts
    procedure WMGetDlgCode(var Msg: TWMGetDlgCode); message WM_GETDLGCODE;
    // readjust grid sizes after font has changed
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    // change a byte at the given position
    procedure IntChangeByte(const aOldByte, aNewByte: byte;
      aPos: Int64; aCol: integer; aRow: Int64; const UndoDesc: string = '');
    // change two bytes at the given position
    procedure IntChangeWideChar(const aOldChar, aNewChar: WideChar; aPos: Int64;
      aCol: integer; aRow: Int64; const UndoDesc: string = '');
    procedure KeyDown(var Key: word; Shift: TShiftState); override;
    // has this byte been modified ?
    function HasChanged(aPos: Int64): boolean;
    // make a selection
    procedure Select(const aCurCol: integer; const aCurRow: Int64;
      const aNewCol: integer; const aNewRow: Int64);
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y:
      integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
      override;
    { before every change of the data, also those that CreateUndo does not see.
      an exception here refuses the change }
    procedure BeforeChange; virtual;
    procedure CheckReadOnlyView;
    // is undo record creation possible?
    function CanCreateUndo(const aKind: TTHUndoFlag; const aCount, aReplCount:
      Int64): Boolean; virtual;
    procedure Loaded; override;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure CreateWnd; override;
    procedure WMSetFocus(var Msg: TWMSetFocus); message WM_SETFOCUS;
    procedure WMKillFocus(var Msg: TWMKillFocus); message WM_KILLFOCUS;
    procedure WMVScroll(var Msg: TWMVScroll); message WM_VSCROLL;
    // the fully visible rows from TopRow
    function GetVCLVisibleRowCount: Integer;
    procedure WMHScroll(var Msg: TWMHScroll); message WM_HSCROLL;
    procedure Resize; override;
    // True if a bitmap of its own is set in BookmarkBitmap
    function HasCustomBookmarkBitmap: boolean;
    // automatically calculate BytesPerRow depending on the width of the editor
    property AutoBytesPerRow: boolean read FAutoBytesPerRow write SetAutoBytesPerRow default False;
    // number of bytes to show in each row
    property BytesPerRow: integer read FBytesPerRow write SetBytesPerRow;
    // if set to True, the find* routines also fire OnProgress events (default is False)
    property FindProgress: boolean read FFindProgress write SetFindProgress
      default False;
    // number of bytes to show in each column
    property BytesPerColumn: integer read GetBytesPerColumn write
      SetBytesPerColumn default 2;
    (* offset display ("line numbers") format, in the form
       [r|c|<HEXNUM>%][-|<HEXNUM>!]<HEXNUM>:[Prefix]|[Suffix]
       (<HEXNUM> means a number in hexadecimal format (without prefix/suffix))
       - first field (up to the percent sign):

       sets the "bytes per unit field" of the offset display format
       if it's set to 1, each row offset displays the data position in bytes
       if it's set to 2, each row offset displays the data position in words
       if it's set to 4, each row offset displays the data position in dwords
       if it's set to "r", each row offset displays the current row number (1st row=0,
       see also BytesPerRow)
       if it's set to "c", each row offset displays the current column number (1st column=0,
       see also BytesPerColumn)
       if this field is omitted, bytes per unit is set to the value of the
       RulerBytesPerUnit property

       - second field (up to the exclamation mark):

       sets the minimum width of the number part, if the number is shorter, it will be padded
       by '0' chars at the left
       if this field reads -!, the minimum width is automatically set to the longest number
       that can appear in the editor (the data's size)
       if this field is omitted, the minimum width is set to 1

       - third field (up to the colon):

       sets the radix (base) of the offset format in hex notation
       set this to '10' (without quotes) for hexadecimal offset display, set it to '08' for
       octal and to '0a' for decimal offset display
       this field cannot be omitted, but the whole format string may be blank to avoid the display of
       offset identifiers

       - fourth field (up to the pipe ('|') char):

       the prefix that is put in front of the "number" string (e.g. '0x' or '$' to show that numbers are in hex format)
       this field may be omitted (but not the pipe char!)

       - fifth (and last) field:

       the suffix to put after the "number string" (e.g. 'h' to show hex numbers)
       this field may be omitted
    *)
    property OffsetFormat: string read GetOffsetFormat write SetOffsetFormat;

    (* if this handler is assigned, the OffsetFormat is not used to
       create "line numbers", but the application tells the editor how to format the offset text
    *)
    property OnGetOffsetText: TTHGetOffsetTextEvent read FOnGetOffsetText write
      FOnGetOffsetText;

    (* how many bytes form one block in a row? blocks are separated by a one character wide blank.
       -1 means no block separation (see also SeparateBlocksInCharField) *)
    property BytesPerBlock: Integer read FBlockSize write SetBlockSize default
      -1;

    (* if BytesPerBlock is used, this property tells the editor whether it should
       separate blocks of bytes in the character pane too or not *)
    property SeparateBlocksInCharField: boolean read FSepCharBlocks write
      SetSepCharBlocks default True;

    // look of the editor's caret (see TTHCaretKind)
    property CaretKind: TTHCaretKind read FCaretKind write SetCaretKind default
      ckAuto;
    // colors to display (see TTHColors)
    property Colors: TTHColors read FColors write SetColors;
    (* if FocusFrame is set to True, the current caret position will be displayed in the
       second field (hex - characters) as a dotted focus frame, if set to False, it will
       be shown as an ordinary rectangle
    *)
    property FocusFrame: boolean read FFocusFrame write SetFocusFrame;
    (* if SwapNibbles is set to True, the hex pane will show all bytes in the order
       lower 4 bits-higher 4 bits (i.e. the value 192 dec = C0 hex will be drawn as
       0C). if set to False, hex values will be displayed in usual order. this
       setting also affects hex data input and hex-string conversions
    *)
    // replace MaskedChars with the following character in the character pane
    property MaskChar: char read FReplaceUnprintableCharsBy write SetMaskChar
      stored False;
    (* if set to True, the data size is readonly, e.g. no data may be appended, deleted
       or inserted, just overwriting is allowed. this also affects InsertMode.
    *)
    (* if set to False, switching between overwrite and insert mode is not allowed
       (see also InsertMode and NoSizeChange)
    *)
    property AllowInsertMode: boolean read FAllowInsertMode write
      SetAllowInsertMode default True;
    (* if set to True, the Tab key is used to switch the caret between hex and character pane.
       if set to False, the Tab key can be used to switch between controls. then the
       combination CTRL+T is used to switch the panes
    *)
    property WantTabs: boolean read FWantTabs write SetWantTabs default True;
    // hide the current selection when the hex editor loses focus (see also GraySelectionIfNotFocused)
    property HideSelection: boolean read FHideSelection write SetHideSelection
      default False;
    (* if set to True and HideSelection is False, then the current selection will be
       grayed when the hex editor loses focus (the values from the Colors property will
       be converted to grayscale colors)
    *)
    property GraySelectionIfNotFocused: boolean read FGraySelOnLostFocus write
      SetGraySelectionIfNotFocused default False;
    (* this event is called in LoadFromFile, SaveToFile, Find and
       FindWithWildcard routines, so a progress indicator may be updated
       (see also TTHProgressEvent, FindProgress)
    *)
    property OnProgress: TTHProgressEvent read FOnProgress write
      FOnProgress;
    (* this event is fired if an invalid character has been typed (like non-hex characters
       in the hex pane)
    *)
    property OnInvalidKey: TNotifyEvent read FOnInvalidKey write FOnInvalidKey;
    // this event is fired if the first visible row or column have been changed (e.g. on scrolling)
    property OnTopLeftChanged: TNotifyEvent read FOnTopLeftChanged write
      FOnTopLeftChanged;
    // returns the current selection in hex format ('00010203...') as string, uses SwapNibbles
    function GetSelectionAsHex: string;
    (* replace the current selection by a string containing data in hex format ('00 01 02 03' or similar),
      uses SwapNibbles
    *)
    procedure SetSelectionAsHex(const s: string);
    // returns a string containing the currently selected data
    function GetSelectionAsText: string;
    // replaces the currently selected data with the string's contents
    procedure SetSelectionAsText(const s: string);
    // if set to True, a grid is drawn
    property DrawGridLines: boolean read FDrawGridLines write SetDrawGridLines;
    // width of the offset display gutter, if set to -1, automatically adjust the gutter's width
    property GutterWidth: integer read FGutterWidth write SetGutterWidth default
      -1;
    (* bitmap containing 20 10x10 pixels pictures for bookmarks (they are displayed in the offset
      gutter), the first ten pictures represent the bookmarks 0..9, if they are set in the
      hexpane, the last 10 pics are shown if bookmarks are set in the character pane (see also
      TTHBookMark)
    *)
    property BookmarkBitmap: TBitmap read FBookmarkBitmap write SetBookmarkBitmap
      stored HasCustomBookmarkBitmap;
    // maximum memory that is used for undo storage (in bytes, approximately)
    property MaxUndo: integer read FMaxUndo write FMaxUndo default 1024 * 1024;
    (* insert mode (typed characters are inserted at the current position) or
       overwrite mode (typed characters replace values at the current position), see also
       AllowInsertMode, NoSizeChange and ReadOnlyView
    *)
    property InsertMode: boolean read GetInsertMode write SetInsertMode default
      False;
    // if set to True, hex data and hex offsets are displayed in lower case
    property HexLowerCase: boolean read FHexLowerCase write SetHexLowerCase
      default False;
    // this event is called on every data change (load/empty/undo/redo)
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    // ReadOnlyView or ReadOnlyFile has been set to another value
    property OnReadOnlyChanged: TNotifyEvent read FOnReadOnlyChanged write FOnReadOnlyChanged;
    // if set to True, a 3d line is drawn at the right of the offset gutter
    property DrawGutter3D: boolean read FDrawGutter3D write SetDrawGutter3D
      default True;
    // if set to True, a ruler is shown above the first row
    property ShowRuler: boolean read FShowRuler write SetShowRuler default
      False;
    (* number base (i.e. radix) for the ruler display (2-16), tells the component
       which number format to use when drawing the ruler
    *)
    property RulerNumberBase: byte read FRulerNumberBase write SetRulerNumberBase
      default 16;
    (* setting this property changes the way how mouse/keyboard selection
       works:
       e.g. if set to two, two bytes will be treated as a unit, that means you
       cannot select a single byte, only two, four, six... bytes can be selected.
       also drag/drop and clipboard pasting is affected (data size
       is always a multiple of BytesPerUnit). See also RulerBytesPerUnit
    *)
    property BytesPerUnit: integer read FBytesPerUnit write SetBytesPerUnit
      default 1;
    (* setting this property affects the offset/ruler drawing:
       e.g. if set to two, two bytes will be treated as a unit, that means the
       offset and ruler values will step by one each two bytes.
       if this property is set to -1, it will use the value of the
       BytesPerUnit property
    *)
    property RulerBytesPerUnit: integer read FRulerBytesPerUnit write
      SetRulerBytesPerUnit default -1;
    // mark the current position even if the editor is not focused
    property ShowPositionIfNotFocused: Boolean read FShowPositionIfNotFocused
      write SetShowPositionIfNotFocused default False;
    // this event is fired when the selection/caret position has changed
    property OnSelectionChanged: TNotifyEvent read FOnSelectionChanged write
      FOnSelectionChanged;
    property OnGetColor: TTHGetColorEvent read FOnGetColor write FOnGetColor;
    // fire OnBookmarkChanged
    procedure BookmarkChanged; virtual;
    // does nothing, GetRowHeights gives the heights
    procedure SetRowHeights(Index: Int64; Value: Integer); override;
    function GetRowHeights(Index: Int64): Integer; override;
    procedure SetColWidths(Index: Longint; Value: Integer); override;
    function GetColWidths(Index: Longint): Integer; override;
    procedure DoSetCellWidth(const Index: integer; Value: integer);
    procedure DefineProperties(Filer: TFiler); override;
    procedure ReadMaskChar(Reader: TReader);
    procedure ReadMaskChar_I(Reader: TReader);
    procedure WriteMaskChar_I(Writer: TWriter);
  public
    // if set to True, the data can not be edited, just cursor movement is allowed ("Hex Viewer"
    // mode); public, so that writes of scripts can respect it
    property ReadOnlyView: boolean read FReadOnlyView write SetReadOnlyView
      default False;
    { the colours of the current design (EditorColorTable), light or dark, for
      editors that do not get the colours of the settings (previews in
      dialogs); call it again after a switch of the design }
    procedure UseThemeColors;
    { Font.Color and all colours of Colors from the table }
    procedure SetColorTable(const T: TTHEditorColorTable);
    property SwapNibbles: boolean read GetSwapNibbles write SetSwapNibbles
      default False;
    // feeds a character to the editor as if it was typed (used by scripts);
    // a backspace is executed directly, no OnTypedChar/OnKeyDown is fired
    procedure TypeChar(var Msg: TWMChar);
    // the ruler texts of the hex and the character pane
    property RulerString: string read FRulerString;
    property RulerCharString: string read FRulerCharString;
    // fires OnChange
    procedure Changed; virtual;
    // add an undo to the undo buffer
    procedure CreateUndo(const aKind: TTHUndoFlag; const aPos, aCount,
      aReplCount: Int64; const sDesc: string = '');
    property _FileName: string write FFileName;
    (* the character set of the data: how the character pane shows them and what typing
       there writes. one with two bytes for a character sets BytesPerUnit to 2;
       BytesPerRow, BytesPerColumn and the data size must be a multiple of two then
    *)
    property Charset: TTHCharset read FCharset write SetCharset;
    // the same as a number, to store it
    property CharsetId: Integer read GetCharsetId write SetCharsetId
      default CHARSET_ANSI;
    property NoSizeChange: boolean read FFixedFileSize write SetFixedFileSize
      default False;
    function IsInsertModePossible: boolean;
    // return the memory address at the given stream position after checking boundaries
    function GetFastPointer(const Index, Count: Int64): PByte;
    constructor Create(aOwner: TComponent); override;
    destructor Destroy; override;
    // these characters are masked in the character pane using MaskChar
    property MaskedChars: TSysCharSet read FMaskedChars write SetMaskedChars;
    (* during OnDrawCell event handlers, this property tells the data position currently
       being drawn (-1, if offset or ruler are drawn)
    *)
    property DrawDataPosition: Int64 read FDrawDataPosition write FDrawDataPosition;

    function CanFocus: Boolean; override;
    property OnInvalidKeyUD: TInvalidKeyUDEvent read FOnInvalidKeyUD write FOnInvalidKeyUD;
    (* this event is fired for every typed character before the editor takes it
       (after OnKeyPress where there is one; also when the character is then
       refused, but not for MaskedChars; one beyond U+FFFF gives its two halves), with the
       character code that TypeChar takes to type it again. TypeChar itself does
       not fire it. used for the macro recording
    *)
    property OnTypedChar: TTHTypedCharEvent read FOnTypedChar write FOnTypedChar;
    // before every change that can be undone, whoever makes it
    property OnDataChange: TTHDataChangeEvent read FOnDataChange write FOnDataChange;
    // a typed character (no backspace, none beyond U+FFFF, not from TypeChar) can be
    // replaced by another one here, #0 drops it. OnTypedChar gets the new one
    property OnMapChar: TTHMapCharEvent read FOnMapChar write FOnMapChar;
    property DrawDataPositionIsHex: boolean read FDrawDataPositionIsHex;
    (* this property is valid only in the OnGetOffsetText event. if True,
       the component asks for the string of the highest possible offset, if False,
       a row's offset text is queried
    *)
    property IsMaxOffset: boolean read FIsMaxOffset;
    // seek behind the last position if InsertMode = True, goto last position otherwise
    procedure SeekToEOF;
    // moves only the cursor, the selection stays. DataSize: behind the end,
    // in insert mode only
    procedure MoveCursorTo(APos: Int64);
    // the hex digit of the byte the cursor is on, the selection stays
    procedure SetSecondDigit(const ASecond: Boolean);
    // GetCursorPos, but DataSize if the cursor is behind the end
    function CursorPosOrEnd: Int64;
    // the cursor is on the second digit of a byte in the hex field
    function OnSecondDigit: Boolean;
    (* synchronize another TCustomTHHexEditor view (top, left, selection),
       the optional SyncOffset parameter may be used for a different viewpoint
    *)
    procedure SyncView(Source: TCustomTHHexEditor; SyncOffset: Int64 = 0);
    // return the offset of the first displayed data
    function DisplayStart: Int64;
    // the first byte of the first visible row, 0 if there are no data
    function GetTopPosition: Int64;
    // scrolls to the row of this byte, as far as there are rows; the cursor stays
    procedure SetTopPosition(const Value: Int64);
    // return the offset of the last displayed data
    function DisplayEnd: Int64;
    // is the given position part of the selection?
    function IsSelected(const APosition: Int64): boolean;
    // calculate a data position from a col/row pair
    property PositionAtCursor[const ACol: integer; const ARow: Int64]: Int64 read
    GetPositionAtCursor;
    // is the given col in the hex or the character pane?
    property IsCharFieldCol[const ACol: integer]: Boolean read
    GetIsCharFieldCol;
    // this byte value is used to fill the data when setting DataSize
    // enlarges the stream
    property SetDataSizeFillByte: Byte read FSetDataSizeFillByte write
      FSetDataSizeFillByte;
    // has data been load from/saved to a file (or is the filename valid)
    property HasFile: boolean read FHasFile write FHasFile;
    (* each call to UndoBeginUpdate increments an internal counter that prevents using
       undo storage and also disables undo functionality (see also UndoEndUpdate)
    *)
    function UndoBeginUpdate: integer; virtual;
    (* each call to UndoEndUpdate decrements an internal counter that prevents using
       undo storage and also disables undo functionality. the return value is the value
       of this counter. if the counter is reset to zero, undo creation is permitted again
       (see also UndoBeginUpdate)
    *)
    function UndoEndUpdate: integer; virtual;
    // remove selection state from all data
    procedure ResetSelection(const aDraw: boolean);
    // see GetSelectionAsHex and SetSelectionAsHex
    property SelectionAsHex: string read GetSelectionAsHex write
      SetSelectionAsHex;
    // see GetSelectionAsText and SetSelectionAsText
    property SelectionAsText: string read GetSelectionAsText write
      SetSelectionAsText;
    (* precompiled character comparison table for custom find routines, see also
     FindTableI, OnFind, OnWildcardFind, case sensitive
    *)
    property FindTable: TTHFindTable read FFindTable;
    (* precompiled character comparison table for custom find routines, see also
     FindTable, OnFind, OnWildcardFind, case insensitive
    *)
    property FindTableI: TTHFindTable read FFindTableI;
    procedure SetFindTables(const ATable, ATableI: TTHFindTable; const AWide: TTHFindWide = fwNone);
    // Find/FindWithWildcard on a utf-16 text; WholeChar: Wildcard is a character of the
    // ansi code page and stands for a character, else a byte that stands for a byte
    function FindWide(aBuffer: PChar; aCount: integer; const aStart, aEnd: Int64;
      const IgnoreCase, UseWildcard: Boolean; const Wildcard: Char; const WholeChar: Boolean): Int64;
    function FindUtf8(aBuffer: PChar; aCount: Integer; const aStart, aEnd: Int64;
      const IgnoreCase, UseWildcard: Boolean; const Wildcard: Char; const WholeChar: Boolean): Int64;
    // the bytes of what Find/FindWithWildcard has found; an OnFind of its own can set it
    property FoundLen: Int64 read FFoundLen write FFoundLen;
{$IFDEF FAT}
    property TVar[const AName: string]: string read GetTVar write SetTVar;
    property IVar[const AName: string]: int64 read GetIVar write SetIVar;
    property IsTVar[const AName: string]: Boolean read GetIsTVar;
    property IsIVar[const AName: string]: Boolean read GetIsIVar;
    property VarOffset: int64 read FVarOffset write SetVarOffset;
    property VarsAsString: string read GetVarsAsString write SetVarsAsString;
{$ENDIF}
    // implement your custom Find routine by assigning a method to this handler,
    // see also OnWildcardFind
    property OnFind: TTHFindEvent read FOnFind write FOnFind;
    // implement your custom FindWithWildcard routine by assigning a method
    // to this handler, see also OnFind
    property OnWildcardFind: TTHFindEvent read FOnWildcardFind
      write FOnWildcardFind;
    (* returns the given position as it would be drawn in the offset gutter,
      see also OffsetFormat
    *)
    function GetOffsetString(const Position: Int64): string; virtual;
    // returns the height of one row in pixels
    function RowHeight: integer;
    // free the undo storage (discard all possible undo steps)
    procedure ResetUndo; virtual;
    // before the address of the data is given away: nobody tells if they are changed
    procedure PrepareForeignWrite; virtual;
    // set the current position (like TStream.Seek)
    function Seek(const aOffset: Int64; const aOrigin: integer): Int64;
    (* searches for text or data in the data buffer, returns the find position (-1, if data have not been found):
       - aBuffer: data to search for
       - aCount: size of data in aBuffer
       - aStart: start search at this position
       - aEnd: searches up to this position
       - IgnoreCase: if True, lowercase and uppercase characters are treated as if they were equal
       - SearchText: if True, the current Translation is taken into account when searching textual data
       NOTE: call PrepareFindReplaceData before the first Find call
    *)
    function Find(aBuffer: PChar; aCount: integer; const aStart, aEnd: Int64;
      const IgnoreCase: boolean): Int64;
    (* searches for text or data in the data buffer using a wildcard character
       returns the find position (-1, if data have not been found):
       - aBuffer: data to search for
       - aCount: size of data in aBuffer
       - aStart: start search at this position
       - aEnd: searches up to this position
       - IgnoreCase: if True, lowercase and uppercase characters are treated as if they were equal
       - SearchText: if True, the current Translation is taken into account when searching textual data
       - Wildcard: this byte is a placeholder for any byte
       - WholeChar: Wildcard is a character and a placeholder for any character
         (differs only in a text with more than one byte per character)
       NOTE: call PrepareFindReplaceData before the first FindWithWildcard call
    *)
    function FindWithWildcard(aBuffer: PChar; aCount: integer; const aStart,
      aEnd: Int64;
      const IgnoreCase: boolean; const Wildcard: char; const WholeChar: Boolean = False): Int64;
    (* the bytes to find or to replace with, see FindReplaceBytes; also
       makes the compare tables for Find and FindWithWildcard *)
    function PrepareFindReplaceData(StrData: string; const IgnoreCase, IsText:
      boolean): string;
    // read data into a buffer
    procedure ReadBuffer(var Buffer; const Index, Count: Int64);
    // write a buffer to the file data
    procedure WriteBuffer(const Buffer; const Index, Count: Int64); virtual;
    // delete the currently selected data
    procedure DeleteSelection(const UndoDesc: string = '');
    // load the contents of a stream into the data buffer
    procedure LoadFromStream(Strm: TStream); reintroduce;
    // load the contents of a file into the data buffer
    procedure LoadFromFile(const Filename: string); reintroduce;
    // save the contents of the data buffer into a stream
    procedure SaveToStream(Strm: TStream); reintroduce;
    // save the contents of the data buffer to a file
    { the backup to make when the data are saved to AFileName and that file
      exists, '' for none. does not look at the disk }
    function BackupName(const AFileName: string): string; virtual;
    procedure SaveToFile(const Filename: string); reintroduce;
    // writes the data to another file. name, changes and undo stay as they are
    procedure SaveCopy(const AFileName: string);
    // the same with a range of bytes
    procedure SaveRangeCopy(const AFileName: string; const APosition, ACount: Int64);
    // save a range of bytes to a stream
    procedure SaveRangeToStream(Strm: TStream; const APosition, ACount:
      Int64);
    // undo the last modification, multiple undos are possible
    function Undo: boolean;
    // do the last undone step again, multiple redos are possible
    function Redo: boolean;
    // empty the data buffer and set the filename (e.g. "Untitled")
    procedure CreateEmptyFile(const TempName: string);
    // insert some data at the specified position into the data buffer
    procedure InsertBuffer(aBuffer: PChar; const aSize, aPos: Int64; const
      UndoDesc: string = ''; const MoveCursor: Boolean = True);
    // append some data at the end of the data buffer
    procedure AppendBuffer(aBuffer: PChar; const aSize: Int64; const UndoDesc:
      string = ''; const MoveCursor: Boolean = True);
    // replace the currently selected data with some other data
    procedure ReplaceSelection(aBuffer: PChar; aSize: Int64; const UndoDesc:
      string = ''; const MoveCursor: Boolean = True);
    // replace some amount of data
    function Replace(aBuffer: PChar; aPosition, aOldCount, aNewCount: Int64;
      const UndoDesc:
      string = ''; const MoveCursor: Boolean = False): Int64;
    // get the current data position (depending on the cursor/caret)
    function GetCursorPos: Int64;
    // delete 4 bits (=half byte = nibble) from the data buffer (see also InsertNibble)
    function DeleteNibble(const aPos: Int64; const HighNibble: boolean; const
      UndoDesc: string = ''): boolean;
    // insert 4 bits (0000) into the data buffer (see also DeleteNibble)
    function InsertNibble(const aPos: Int64; const HighNibble: boolean; const
      UndoDesc: string = ''): boolean;
    // convert a part of the data buffer's content from one character table to a different one
    procedure ConvertRange(const aFrom, aTo: Int64; aFromSet,
      aToSet: TTHCharset; const UndoDesc: string = '');
    (* returns the data position of the top left cell and also whether the caret is in the
       character pane, see also SetTopLeftPosition
    *)
    (* set top left cell to the given data position and also whether the caret is in the
       character pane (see also GetTopLeftPosition)
    *)
    (* show a drop position marker on the cell at the given mouse cursor position
      (see also HideDragCell)
    *)
    function ShowDragCell(const X, Y: integer): Int64;
    // hide the drop position marker (see also ShowDragCell)
    procedure HideDragCell;
    // combine two or more changes, so Undo will discard them at once
    procedure CombineUndo(const aCount: integer; const sDesc: string = '');
    // the same for the two changes of a move: ACount bytes went from AFrom to ATo
    procedure CombineMove(const AFrom, ATo, ACount: Int64; const sDesc: string);
    function MarkPositions: TTHMarkPositions;
    // where the bookmarks will be after such a move
    function MarksMoved(const AFrom, ATo, ACount: Int64): TTHMarkPositions;
    procedure PlaceMarks(const Positions: TTHMarkPositions);
    // the character that is shown for a byte in the current translation
    function ShownChar(const aByte: Byte): WideChar;
    (* what the character pane shows at a position (with two bytes for a character: at the
       first one). Follows: the byte belongs to the utf-8 character before it, a dot
       that is drawn in PaleColor *)
    function CellText(const APos: Int64; out Follows: Boolean): UnicodeString;
    // retrieve or set the selection start
    property SelStart: Int64 read GetSelStart write SetSelStart;
    // retrieve or set the selection end
    property SelEnd: Int64 read GetSelEnd write SetSelEnd;
    // retrieve or set the size of the selected data
    property SelCount: Int64 read GetSelCount write SetSelCount;
    // is Undo possible?
    property CanUndo: boolean read GetCanUndo;
    // is Redo possible?
    property CanRedo: boolean read GetCanRedo;
    // is the caret in the character or the hex pane ?
    property InCharField: boolean read GetInCharField write SetInCharField;
    // description of the next Undo action
    property UndoDescription: string read GetUndoDescription;
    // if True, the currently loaded file cannot be overwritten
    property ReadOnlyFile: boolean read FIsFileReadonly write SetReadOnlyFile;
    // if True, changes have been made to the data buffer content
    property Modified: boolean read GetModified write SetModified;
    // retrieves or stores the amount of data in the data buffer
    // when enlarging the data stream, the SetDataSizeFillByte property
    // tells which value to use to fill the new data
    property DataSize: Int64 read GetDataSize write SetDataSize;
    // the bytes of the data buffer
    property Data[Index: Int64]: Byte read GetDataAt write SetDataAt;
    // retrieve or set the data as string
    property AsText: string read GetAsText write SetAsText;
    // retrieve or set the data as hex formatted string (00 01 02 03...)
    property AsHex: string read GetAsHex write SetAsHex;
    // name of the file that has been loaded into the data buffer
    property Filename: string read FFileName;
    // retrieve or set bookmarks programmatically (see also TTHBookMark)
    property Bookmark[Index: byte]: TTHBookMark read GetBookmark write
    SetBookmark;
    // has the byte at the given position been modified ? (only in overwrite mode)
    property ByteChanged[index: Int64]: boolean read HasChanged write
    SetChanged;
    // retrieves the number of columns (grid columns)
    property ColCountRO: integer read GetPropColCount;
    // retrieves the number of rows (grid rows)
    property RowCountRO: Int64 read GetPropRowCount;
    // returns True if the mouse cursor is positioned over selected data
    property MouseOverSelection: boolean read GetMouseOverSelection;
    // get the data value at the current caret position, returns -1 if an error occurred
    property CurrentValue: integer read GetCurrentValue;
    // select all data
    procedure SelectAll;
    // retrieves the number of visible columns
    property VisibleColCount;
    // the fully visible rows from TopRow
    property VisibleRowCount: Integer read GetVCLVisibleRowCount;
    // the control's canvas
    property Canvas;
    // current column (grid column)
    property Col;
    // first visible column
    property LeftCol;
    // current row (grid row)
    property Row;
    // first visible row (grid row)
    property TopRow;
    // this event is fired when a bookmark is added/modified/removed
    property OnBookmarkChanged: TNotifyEvent read FOnBookmarkChanged write
      FOnBookmarkChanged;
    // call this procedure to navigate to a bookmarked position
    function GotoBookmark(const Index: integer): boolean;
    // call this function if the external offset formatting changed (see OnGetOffsetText)
    procedure UpdateGetOffsetText;
    // center the current position vertically
    procedure CenterCursorPosition;
  end;

  // published hex editor component
  TTHHexEditor = class(TCustomTHHexEditor)
  published
    property Align;
    property Anchors;
    property BorderSpacing;
    property BiDiMode;
    property BorderStyle;
    property Constraints;
    property DragCursor;
    property DragKind;
    property DragMode;
    property Enabled;
    property Font;
    property OnClick;
    property OnDblClick;
    property OnDragDrop;
    property OnDragOver;
    property OnEndDock;
    property OnEndDrag;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
    property OnKeyUp;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnMouseWheel;
    property OnMouseWheelDown;
    property OnMouseWheelUp;
    property OnStartDock;
    property OnStartDrag;
    property ParentBiDiMode;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ScrollBars;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
    property BytesPerRow;
    property BytesPerColumn;
    property AutoBytesPerRow;
    property CharsetId;
    property OffsetFormat;
    property CaretKind;
    property Colors;
    property FocusFrame;
    property SwapNibbles;
    property MaskChar;
    property NoSizeChange;
    property AllowInsertMode;
    property DrawGridLines;
    property WantTabs;
    property ReadOnlyView;
    property HideSelection;
    property GraySelectionIfNotFocused;
    property GutterWidth;
    property BookmarkBitmap;
    property MaxUndo;
    property InsertMode;
    property HexLowerCase;
    property OnProgress;
    property OnInvalidKey;
    property OnTopLeftChanged;
    property OnChange;
    property OnReadOnlyChanged;
    property DrawGutter3D;
    property ShowRuler;
    property BytesPerUnit;
    property RulerBytesPerUnit;
    property ShowPositionIfNotFocused;
    property OnSelectionChanged;
    property OnGetColor;
    property OnBookmarkChanged;
    property OnGetOffsetText;
    property BytesPerBlock;
    property SeparateBlocksInCharField;
    property FindProgress;
    property RulerNumberBase;
  end;

  // undo storage record
  PTHUndoRec = ^TTHUndoRec;
  TTHUndoRec = packed record
    DataLen: Int64;
    Flags: TTHUndoFlags;
    CurPos: Int64;
    Pos, Count, ReplCount: Int64;
    // a move (ufKindCombined with ReplCount > 0): where the bytes came from
    MovedFrom: Int64;
    CurCharset: TTHCharset;
    CurBPU: Integer;
    // the positions of the bookmarks before the change
    Marks: TTHMarkPositions;
    // and behind the last change of a bracket, otherwise -1
    EndMarks: TTHMarkPositions;
    Buffer: byte;
  end;

  // one step that can be done again
  TTHRedoStep = class
  private
    FRec, // the data after the step
      FUndo: PTHUndoRec; // its undo record
    FRecSize,
      FUndoSize: Int64;
    FUndoDesc: string;
    // the steps of a combined step, the first one to do again is the last item
    FChildren: TObjectList;
  public
    destructor Destroy; override;
    function MemSize: Int64;
    // the data were saved: these states differ from the file now. Current: the
    // step starts at the saved state
    procedure MakeModified(const Current: Boolean);
  end;

  PUndoSelRec = ^TUndoSelRec;
  TUndoSelRec = packed record
    SelStart,
      SelEnd,
      SelPos: Int64;
  end;

  // what a step keeps besides the data: cursor, selection, view
  TTHUndoView = record
    Flags: TTHUndoFlags;
    CurPos: Int64;
    Charset: TTHCharset;
    BPU: Integer;
    Sel: TUndoSelRec;
  end;

  // implements undo/redo
  TTHUndoStorage = class(TMemoryStream)
  private
    FCount,
      FUpdateCount: integer;
    FEditor: TCustomTHHexEditor;
    FDescription: string;
    // the undone steps, the next one to do again is the last item
    FRedo,
      // where an undone step goes: FRedo or the children of a combined step
      FRedoTarget: TObjectList;
    // the step being undone gets the record that RemoveLastUndo takes away
    FRedoStep: TTHRedoStep;
    FKeepSteps: Boolean;
    // for the next record of a move, see CombineMove
    FMovedFrom: Int64;
    // the view at the beginning of the bracket, its step may be made later
    FBracketView: TTHUndoView;
    FInBracketStep: Boolean;
    function CurrentView: TTHUndoView;
    procedure DropBrokenSteps;
    procedure SetCount(const Value: integer);
    procedure ResetRedo;
    procedure LimitRedo;
    procedure CreateRedo(const Rec: TTHUndoRec);
    procedure FillRedoStep(const Rec: TTHUndoRec);
    procedure RedoStep(const Step: TTHRedoStep);
    function GetUndoKind(const Flags: TTHUndoFlags): TTHUndoFlag;
    procedure AddSelection(const APos, ACount: Int64);
    function ReadUndoRecord(var aUR: TTHUndoRec; var SDescription: string):
      TTHUndoFlag;
    function GetLastUndoKind: TTHUndoFlag;
    procedure MakeAllUndosModified;
  public
    constructor Create(AEditor: TCustomTHHexEditor);
    destructor Destroy; override;
    procedure SetSize(const NewSize: Int64); override;
    procedure CreateUndo(aKind: TTHUndoFlag; APosition, ACount, AReplaceCount:
      Int64; const SDescription: string = '');
    function CanUndo: boolean;
    function CanRedo: boolean;
    function Redo: boolean;
    function Undo: boolean;
    function BeginUpdate: integer;
    function EndUpdate: integer;
    procedure Reset(AResetRedo: boolean = True);
    // a bracket begins: its step, if there will be one, shows this view again
    procedure KeepBracketView;
    // the data before the first change in the bracket
    procedure CreateBracketStep(const SDescription: string);
    // the bracket ends: its step gets to know where the bookmarks are now
    procedure FinishBracketStep;
    procedure RemoveLastUndo;
    // the change of the record is undone: a bookmark that was not set since then
    // is back where it was
    procedure RestoreBookmarks(const Rec: TTHUndoRec; const OldCount, NewCount: Int64);
    procedure RestoreBracketBookmarks(const Rec: TTHUndoRec);
    // shows the data as when the record was made
    procedure RestoreView(const Rec: TTHUndoRec);
    property Count: integer read FCount write SetCount;
    property UpdateCount: integer read FUpdateCount;
    // no step is dropped for MaxUndo: between the parts of a combined step
    property KeepSteps: Boolean read FKeepSteps write FKeepSteps;
    property Description: string read FDescription;
    property UndoKind: TTHUndoFlag read GetLastUndoKind;
  end;

// public utility functions

// where the byte at P is after OldCount bytes at APos became NewCount bytes. a
// removed byte: the first one behind the change
function PositionAfter(const P, APos, OldCount, NewCount: Int64): Int64;

(* translate a hexadecimal data representation ("a000 cc45 d3 42"...) to binary data
 (see SwapNibbles for the meaning of the SwapNibbles value). aTo may be aFrom
*)
function ConvertHexToBin(aFrom, aTo: PChar; const aCount: Int64; const
  SwapNibbles: boolean; var BytesTranslated: Int64): PChar;

// an odd number of hex digits: ConvertHexToBin drops the last one
function HasHalfByte(const aHex: string): boolean;

(* translate binary data to its hex representation (see ConvertHexToBin),
   (see SwapNibbles for the meaning of the SwapNibbles value)
*)
function ConvertBinToHex(aFrom, aTo: PChar; const aCount: Int64; const
  SwapNibbles: boolean): PChar;

// check whether the given key (VK_...) is currently down
function IsKeyDown(aKey: integer): boolean;

// get a unique filename in the temporary directory
function GetTempName: string;

(* translate an integer to a radix (base) coded string, e.g.
  - IntToRadix(100,16) converts into a hexadecimal (number) string
  - IntToRadix(100,2) converts into a string consisting only of 0 and 1
  - IntToRadix(100,8) converts into an octal string

  hint: Radix must be in the range of 2..16*)
function IntToRadix(Value: integer; Radix: byte): string;
function IntToRadix64(Value: int64; Radix: byte): string;
// translate an integer to a radix coded string and left fill with 0 (see also IntToRadix)
function IntToRadixLen(Value: integer; Radix, Len: byte): string;
function IntToRadixLen64(Value: int64; Radix, Len: byte): string;
(* translate a radix coded number string into an integer, e.g.
  - RadixToInt('0f', 16) => 15
  - RadixToInt('755', 8) => 493
*)
function RadixToInt(Value: string; Radix: byte): integer;
function RadixToInt64(Value: string; Radix: byte): int64;

(* 64 bit unsigned integer arithmetics *)

// addition of two unsigned int64 values, returns false on an overflow
function TryAddU64(const Addend1, Addend2: int64;
  var Val: int64): boolean;
// subtraction of two unsigned int64 values, returns false on an underflow
function TrySubtractU64(const Minuend, Subtrahend: int64;
  var Val: int64): boolean;

(* try to find the correct radix (based on prefix/suffix) and return the number, known
   prefixes/suffixes are:
   0x<number>, 0X<number>, $<number>, <number>h, <number>H: radix 16
   o<number>, O<number>, <number>o, <number>O: radix 8
   %<number>, <number>%: radix 2
   otherwise: radix 10
*)
function CheckRadixToInt(Value: string): integer;
function CheckRadixToInt64(Value: string): int64;

// AFore paler on ABack, for the dots of the bytes that belong to the character before them
function PaleColor(AFore, ABack: TColor): TColor;
function FadeToGray(aColor: TColor): TColor;

(* the bytes to find or to replace with: a text (utf-8) as bytes of the character set,
  other data as given.
  IgnoreCase: in lower case, other data byte by byte as in MakeFindTables.
  '' stays ''
*)
function FindReplaceBytes(StrData: string; const IgnoreCase, IsText: Boolean;
  Charset: TTHCharset): string;
// how Find compares a text in this character set
function FindWideOf(Charset: TTHCharset): TTHFindWide;
// the compare tables of Find/FindWithWildcard for the character set: data byte -> the
// byte compared with the bytes to find (Table: as is, TableI: in lower case)
procedure MakeFindTables(Charset: TTHCharset; out Table,
  TableI: TTHFindTable);

// returns the lower of the two numbers
function Min(a1, a2: integer): integer; overload;
function Min(a1, a2: Int64): Int64; overload;
// returns the higher of the two numbers
function Max(a1, a2: integer): integer; overload;
function Max(a1, a2: Int64): Int64; overload;

var
  TH_GetTempFileName: function: string = nil;
  TH_UndoAfterSave: boolean = False;

const
  (* standard offset formats *)

  // standard offset format: hex, auto min width, prefixed by 0x
  THOffsetHex = '-!10:0x|';
implementation

uses
  CommCtrl, RTLConsts, SysConst, ImgList, THDrawUtils, THGdi, THThemeCore, THAnsiText,
  THFileGate;

function EditorColorTable(Dark: Boolean): TTHEditorColorTable;
begin
  if Dark then
    Result := EDITOR_COLORS_DARK
  else
    Result := EDITOR_COLORS_LIGHT;
end;

procedure TCustomTHHexEditor.UseThemeColors;
begin
  SetColorTable(EditorColorTable(THThemeDark));
end;

procedure TCustomTHHexEditor.SetColorTable(const T: TTHEditorColorTable);
begin
  Font.Color := T[ecFont];
  Colors.Background := T[ecBackground];
  Colors.ActiveFieldBackground := T[ecActiveFieldBackground];
  Colors.ChangedText := T[ecChangedText];
  Colors.ChangedBackground := T[ecChangedBackground];
  Colors.CursorFrame := T[ecCursorFrame];
  Colors.NonFocusCursorFrame := T[ecNonFocusCursorFrame];
  Colors.Offset := T[ecOffset];
  Colors.OffsetBackground := T[ecOffsetBackground];
  Colors.CurrentOffset := T[ecCurrentOffset];
  Colors.CurrentOffsetBackground := T[ecCurrentOffsetBackground];
  Colors.EvenColumn := T[ecEvenColumn];
  Colors.OddColumn := T[ecOddColumn];
  Colors.Grid := T[ecGrid];
  Colors.ValueEditFore := T[ecValueEditFore];
  Colors.ValueEditBack := T[ecValueEditBack];
  Colors.CompareFore := T[ecCompareFore];
  Colors.CompareBack := T[ecCompareBack];
end;

resourcestring

  // undo descriptions
  UNDO_BYTESCHANGED = 'Change byte(s)';
  UNDO_REMOVED = 'Remove data';
  UNDO_INSERT = 'Insert buffer';
  UNDO_REPLACE = 'Replace';
  UNDO_APPEND = 'Append buffer';
  UNDO_INSNIBBLE = 'Insert nibble';
  UNDO_DELNIBBLE = 'Delete nibble';
  UNDO_CONVERT = 'Convert';
  UNDO_SELECTION = 'Cursor movement';
  UNDO_COMBINED = 'Multiple modification';
  UNDO_ALLDATA = 'All data saved';
  UNDO_NOUNDO = 'No undo';

  // error messages
  ERR_FILE_READONLY = 'Cannot save readonly file %s.';
  ERR_COPY_ITSELF = '%s is the file of this window, a copy needs another name.';
  ERR_INVALID_BOOKMARK = 'Invalid bookmark index';
  ERR_INVALID_SELSTART = 'Invalid selection start';
  ERR_INVALID_SELEND = 'Invalid selection end';
  ERR_INVALID_BYTESPERLINE = 'Invalid bytes per line argument';
  ERR_INVALID_BYTESPERCOL = 'Invalid bytes per column argument';
  ERR_INVALID_BOOKMARKBMP = 'Invalid bookmark bitmap (must be 10 x 200 px)';
  ERR_CANCELLED = 'Operation cancelled';
  ERR_MISSING_FORMATCHAR = 'Missing char in offset format: %s';
  ERR_INVALID_FORMATRADIX =
    'Invalid radix in offset format (%xh), allowed: 02h..10h';
  ERR_INVALID_RADIXCHAR =
    'Invalid character %s, cannot convert using radix %xh';
  ERR_INVALID_BPU = 'Invalid bytes per unit value %d, allowed: 1,2,4,8';
  ERR_INVALID_BPU_U = 'BytesPerUnit must be set to 2 in UTF-16 mode';
  ERR_INVALID_RBPU =
    'Invalid ruler bytes per unit value %d, allowed: -1,1,2,4,8';
  ERR_DATA_BOUNDS = 'Data position/length out of data bounds';
  ERR_ODD_FILESIZE_UTF16 = 'Cannot use UTF-16 mode with odd-sized files';

  ERR_FIXED_FILESIZE = 'Cannot change fixed filesize';
  ERR_DATA_TOO_LARGE = 'The data is too large (%d bytes). Tiny Hexer can edit up to %d bytes.';
  ERR_DATA_SIZE_INVALID = 'Invalid data size (%d bytes).';
  ERR_NOUNDO = 'Cannot update undo storage';
  ERR_READONLYBUFFER = 'Buffer is readonly';

  // new, empty file
  UNNAMED_FILE = 'Untitled';

procedure CheckDataSize(const ASize: Int64);
begin
  if ASize < 0 then
    raise ETHHexEditor.CreateFmt(ERR_DATA_SIZE_INVALID, [ASize]);
  if ASize > THMaxDataSize then
    raise ETHHexEditor.CreateFmt(ERR_DATA_TOO_LARGE, [ASize, Int64(THMaxDataSize)]);
end;

const
  // shown for a byte that belongs to the utf-8 character before it
  FOLLOWING_BYTE = #$00B7;

  // fixed cols/rows
  GRID_FIXED = 2;

  // valid hex characters
  HEX_LOWER = '0123456789abcdef';
  HEX_UPPER = '0123456789ABCDEF';
  HEX_ALLCHARS = HEX_LOWER + HEX_UPPER;

function _GetUndoDesc(Flag: TTHUndoFlag): string;
begin
  Result := '';
  case Flag of
    ufKindBytesChanged: Result :=UNDO_BYTESCHANGED;
    ufKindByteRemoved: Result :=UNDO_REMOVED;
    ufKindInsertBuffer: Result :=UNDO_INSERT;
    ufKindReplace: Result :=UNDO_REPLACE;
    ufKindAppendBuffer: Result :=UNDO_APPEND;
    ufKindNibbleInsert: Result :=UNDO_INSNIBBLE;
    ufKindNibbleDelete: Result :=UNDO_DELNIBBLE;
    ufKindConvert: Result :=UNDO_CONVERT;
    ufKindSelection: Result :=UNDO_SELECTION;
    ufKindCombined: Result :=UNDO_COMBINED;
    ufKindAllData: Result :=UNDO_ALLDATA;
  end;
end;

// invert the given color

function Invert(Color: TColor): TColor;
begin
  Result := ColorToRGB(Color) xor $00FFFFFF;
end;

function FindReplaceBytes(StrData: string; const IgnoreCase, IsText: Boolean;
  Charset: TTHCharset): string;
var
  LWStrTemp, LWStrGiven: UnicodeString;
  LIntLoop: Integer;
  LByt: Byte;
begin
  Result := '';
  if StrData = '' then
    Exit;
  if IsText then
  begin
    // a text is utf-8: lower case, then the bytes of the data are made from it
    LWStrGiven := UTF8Decode(StrData);
    if IgnoreCase then
      StrData := AnsiLowerCase(StrData);
    LWStrTemp := UTF8Decode(StrData);
    // a capital whose small letter is not in the character set stays, as in MakeFindTables
    if (not Charset.AllChars) and (Length(LWStrGiven) = Length(LWStrTemp)) then
      for LIntLoop := 1 to Length(LWStrTemp) do
        if not Charset.CharToByte(LWStrTemp[LIntLoop], LByt) then
          LWStrTemp[LIntLoop] := LWStrGiven[LIntLoop];
    Exit(Charset.TextToBytes(LWStrTemp));
  end;
  if IgnoreCase then
  begin
    UniqueString(StrData);
    for LIntLoop := 1 to Length(StrData) do
      StrData[LIntLoop] := Char(Charset.ByteInCase(Ord(StrData[LIntLoop]), False));
  end;
  Result := StrData;
end;

function FindWideOf(Charset: TTHCharset): TTHFindWide;
begin
  if Charset.MultiByte then
    Result := fwUtf8
  else if not Charset.Wide then
    Result := fwNone
  else if Charset.BigEndian then
    Result := fwBigEndian
  else
    Result := fwLittleEndian;
end;

procedure MakeFindTables(Charset: TTHCharset; out Table,
  TableI: TTHFindTable);
var
  LChrTbl: Char;
begin
  for LChrTbl := #0 to #255 do
  begin
    Table[LChrTbl] := LChrTbl;
    TableI[LChrTbl] := Char(Charset.ByteInCase(Ord(LChrTbl), False));
  end;
end;

(* helper functions *)

// get a temporary file name

function GetTempName: string;
begin
  Result := TH_GetTempFileName;
end;

// is that key pressed ?

function IsKeyDown(aKey: integer): boolean;
begin
  Result := (GetKeyState(aKey) and (not 1)) <> 0;
end;

// return the lesser value

function Min(a1, a2: integer): integer;
begin
  if a1 < a2 then
    Result := a1
  else
    Result := a2;
end;

// return the bigger value

function Max(a1, a2: integer): integer;
begin
  if a1 > a2 then
    Result := a1
  else
    Result := a2;
end;

function Min(a1, a2: Int64): Int64;
begin
  if a1 < a2 then
    Result := a1
  else
    Result := a2;
end;

function Max(a1, a2: Int64): Int64;
begin
  if a1 > a2 then
    Result := a1
  else
    Result := a2;
end;

// cast x,y to grid coord

// convert '00 01 02...' to binary data

function ConvertHexToBin(aFrom, aTo: PChar; const aCount: Int64;
  const SwapNibbles: boolean; var BytesTranslated: Int64): PChar;
var
  LBoolHi: boolean;
  LIntLoop: PtrInt; // indexes memory
  LBytCurrent: byte;
  LChrCurrent: char;
begin
  Result := aTo;
  BytesTranslated := 0;
  LBoolHi := True;
  LBytCurrent := 0;
  for LIntLoop := 0 to Pred(aCount) do
    if Pos(aFrom[LIntLoop], HEX_ALLCHARS) <> 0 then
    begin
      LChrCurrent := UpCase(aFrom[LIntLoop]);
      if LBoolHi then
        LBytCurrent := ((Pos(LChrCurrent, HEX_UPPER) - 1) * 16)
      else
        LBytCurrent := LBytCurrent or ((Pos(LChrCurrent, HEX_UPPER) - 1));

      LBoolHi := not LBoolHi;
      if LBoolHi then
      begin
        if SwapNibbles then
          aTo[BytesTranslated] := char(((LBytCurrent and 15) * 16) or
            ((LBytCurrent and $F0) shr 4))
        else
          aTo[BytesTranslated] := char(LBytCurrent);

        Inc(BytesTranslated);
      end;
    end;
end;

function HasHalfByte(const aHex: string): boolean;
var
  c: char;
begin
  Result := False;
  for c in aHex do
    if c in ['0'..'9', 'A'..'F', 'a'..'f'] then
      Result := not Result;
end;

// convert binary data to '00 01 02...'

function ConvertBinToHex(aFrom, aTo: PChar; const aCount: Int64;
  const SwapNibbles: boolean): PChar;
var
  LIntLoop: PtrInt; // indexes memory
  LByteCurrent: byte;
  LIntLoop2: Int64;
begin
  Result := aTo;
  LIntLoop2 := 0;
  for LIntLoop := 0 to Pred(aCount) do
  begin
    LByteCurrent := Ord(aFrom[LIntLoop]);
    if SwapNibbles then
    begin
      aTo[LIntLoop2] := UpCase(HEX_UPPER[(LByteCurrent and 15) + 1]);
      aTo[LIntLoop2 + 1] := UpCase(HEX_UPPER[(LByteCurrent shr 4) + 1])
    end
    else
    begin
      aTo[LIntLoop2 + 1] := UpCase(HEX_UPPER[(LByteCurrent and 15) + 1]);
      aTo[LIntLoop2] := UpCase(HEX_UPPER[(LByteCurrent shr 4) + 1])
    end;

    Inc(LIntLoop2, 2);
  end;
  aTO[LIntLoop2] := #0;
end;

// translate an integer to a radix coded string

function IntToRadix(Value: integer; Radix: byte): string;
begin
  Result := IntToRadixLen(Value, Radix, 0);
end;

function IntToRadix64(Value: int64; Radix: byte): string;
begin
  Result := IntToRadixLen64(Value, Radix, 0);
end;

// translate an integer to a radix coded string and left fill with 0

function IntToRadixLen(Value: integer; Radix, Len: byte): string;
begin
  // the 32 bit value without sign: -1 is FFFFFFFF
  Result := IntToRadixLen64(Int64(Cardinal(Value)), Radix, Len);
end;

// unsigned 64 bit integer routines

function UDiv64(I1, I2: Int64): int64;
begin
  Result := int64(QWord(I1) div QWord(I2));
end;

function UMod64(I1, I2: Int64): int64;
begin
  Result := int64(QWord(I1) mod QWord(I2));
end;

{$PUSH}{$Q-}{$R-}
function TryAddU64(const Addend1, Addend2: int64;
  var Val: int64): boolean;
begin
  Val := int64(QWord(Addend1) + QWord(Addend2));
  Result := QWord(Val) >= QWord(Addend1);
end;

function TrySubtractU64(const Minuend, Subtrahend: int64;
  var Val: int64): boolean;
begin
  Val := int64(QWord(Minuend) - QWord(Subtrahend));
  Result := QWord(Minuend) >= QWord(Subtrahend);
end;
{$POP}

function IntToRadixLen64(Value: int64; Radix, Len: byte): string;
begin
  Result := '';
  repeat
    Result := HEX_UPPER[UMod64(Value, Radix) + 1] + Result;
    Value := UDiv64(Value, Radix);
  until Value = 0;
  while Length(Result) < Len do
    Result := '0' + Result;
end;

// translate a radix coded string into an integer

{$PUSH}{$R-}
function RadixToInt(Value: string; Radix: byte): integer;
begin
  // the lower 32 bits: FFFFFFFF is -1
  Result := Integer(RadixToInt64(Value, Radix));
end;
{$POP}

function RadixToInt64(Value: string; Radix: byte): int64;
begin
  Result := 0;
  Value := UpperCase(Value);
  while Value <> '' do
  begin
    if not (Pos(Value[1], HEX_UPPER) in [1..Radix]) then
      raise ETHHexEditor.CreateFmt(ERR_INVALID_RADIXCHAR, [Value[1], Radix]);
    Result := Result * Radix + cardinal(Pos(Value[1], HEX_UPPER) - 1);
    Delete(Value, 1, 1);
  end;
end;

(* try to find the correct radix (based on prefix/suffix) and return the number, known
   prefixes/suffixes are:
   0x<number>, 0X<number>, $<number>, <number>h, <number>H: radix 16
   o<number>, O<number>, <number>o, <number>O: radix 8 (a leading 0 alone is not octal)
   %<number>, <number>%: radix 2
   otherwise: radix 10
*)

{$PUSH}{$R-}
function CheckRadixToInt(Value: string): integer;
var
  U: string;
begin
  // with a radix the lower 32 bits count; a decimal number must fit (StrToInt)
  U := UpperCase(Value);
  if (Copy(U, 1, 2) = '0X') or (Copy(U, 1, 1) = '$') or (Copy(U, 1, 1) = 'O') or
    (Copy(U, 1, 1) = '%') or ((U <> '') and (U[Length(U)] in ['H', 'O', '%'])) then
    Result := Integer(CheckRadixToInt64(Value))
  else
    Result := StrToInt(Value);
end;
{$POP}

function CheckRadixToInt64(Value: string): int64;
begin
  // hex
  if UpperCase(Copy(Value, 1, 2)) = '0X' then
    Result := RadixToInt64(Copy(Value, 3, MaxInt), 16)
  else if Copy(Value, 1, 1) = '$' then
    Result := RadixToInt64(Copy(Value, 2, MaxInt), 16)
  else if UpperCase(Copy(Value, Length(Value), 1)) = 'H' then
    Result := RadixToInt64(Copy(Value, 1, Length(Value) - 1), 16)
  else if UpperCase(Copy(Value, Length(Value), 1)) = 'O' then
    Result := RadixToInt64(Copy(Value, 1, Length(Value) - 1), 8)
  else if UpperCase(Copy(Value, 1, 1)) = 'O' then
    Result := RadixToInt64(Copy(Value, 2, MaxInt), 8)
  else if UpperCase(Copy(Value, Length(Value), 1)) = '%' then
    Result := RadixToInt64(Copy(Value, 1, Length(Value) - 1), 2)
  else if UpperCase(Copy(Value, 1, 1)) = '%' then
    Result := RadixToInt64(Copy(Value, 2, MaxInt), 2)
  else
    // decimal
    Result := StrToInt64(Value)
end;

function PaleColor(AFore, ABack: TColor): TColor;
begin
  Result := TColor(BlendRgb(ColorToRGB(ABack), ColorToRGB(AFore), 0.45));
end;

function FadeToGray(aColor: TColor): TColor;
var
  LBytGray: byte;
begin
  aColor := ColorToRGB(aColor);
  LBytGray := HiByte(GetRValue(aColor) * 74 + GetGValue(aColor) * 146 +
    GetBValue(aColor) * 36);
  Result := RGB(LBytGray, LBytGray, LBytGray);
end;

(* TCustomTHHexEditor *)

constructor TCustomTHHexEditor.Create(aOwner: TComponent);
var
  LIntLoop: integer;
begin
  // before the grid asks for its sizes
  FCharset := csAnsi;
  inherited Create(aOwner);
  FIsViewSyncing := False;
  FSetAutoBytesPerRow := False;
  FSetDataSizeFillByte := 0;
  FMaskedChars := [#0..#31];
  FAutoBytesPerRow := False;
  FRulerNumberBase := 16;
  FOffsetHandler := False;
  FOnFind := nil;
  FOnWildcardFind := nil;
  FFindProgress := False;
  FBlockSize := -1;
  FSepCharBlocks := True;
  FSelectionChangedCount := 0;
  FBytesPerUnit := 1;
  FRulerBytesPerUnit := -1;
  FUsedRulerBytesPerUnit := 1;
  FShowPositionIfNotFocused := False;
  FShowRuler := False;
  FDrawGutter3D := True;
  FHexLowerCase := True;
  SetHexLowerCase(False);
  DoubleBuffered := True;
  FBookmarkBitmap := TBitmap.Create;
  FCursorList := nil;
  FHasCustomBMP := False;
  FStreamFileName := '';
  FHasFile := False;
  FMaxUndo := 1024 * 1024;
  FPosInCharField := False;
  FLastPosInCharField := True;

  FGutterWidth := -1;
  GenerateOffsetFormat(THOffsetHex);
  FSelectionPossible := True;
  FBookmarkImageList := TImageList.Create(self);
  FBookmarkImageList.DrawingStyle := dsTransparent;
  FBookmarkImageList.BkColor := clBlack;
  FBookmarkImageList.Width := 10;
  FBookmarkImageList.Height := 10;

  FColWidths := nil;
{$IFDEF FAT}
  FVars := nil;
  FVarNames := '';
  FVarOffset := 0;
{$ENDIF}
  FOnInvalidKeyUD := nil;

  FColors := TTHColors.Create(Self);
  FDrawGridLines := False;

  ParentColor := False;
  FDataStorage := TTHMemoryStream.Create;
  FUndoStorage := TTHUndoStorage.Create(self);

  Color := FColors.Background;

  FCharWidth := -1;
  FOffSetDisplayWidth := -1;
  FBytesPerRow := 16;
  FCaretKind := ckAuto;
  FFocusFrame := True;
  FSwapNibbles := 0;
  FFileName := '---';

  Font.Name := 'Courier New';
  Font.Size := 11;
  BorderStyle := bsSingle;
  FBytesPerCol := 4;
  Cursor := crIBeam;
  FModifiedBytes := TTHBitArray.Create;
  for LIntLoop := Low(FBookmarks) to High(FBookmarks) do
    FBookmarks[LIntLoop].mPosition := -1;
  SetSelection(-1, -1, -1);
  FIsSelecting := False;
  ResetUndo;
  DefaultColWidth := 0;
  DefaultRowHeight := 0;
  RowHeights[0] := 0;
  RowHeights[1] := 0;
  ColCount := CalcColCount;
  RowCount := GRID_FIXED + 1;
  FModified := False;
  FIsFileReadonly := True;
  FBytesPerRowDup := 2 * FBytesPerRow;
  FIntLastHexCol := (GRID_FIXED + FBytesPerRowDup - 1);
  FReplaceUnprintableCharsBy := '.';
  FCaretBitmap := 0;
  FFixedFileSize := False;
  FFixedFileSizeOverride := False;
  FAllowInsertMode := True;
  FInsertModeOn := False;
  FWantTabs := True;
  FReadOnlyView := False;
  FHideSelection := False;
  FGraySelOnLostFocus := False;
  FOnProgress := nil;
  FShowDrag := False;
  FSelBeginPosition := -1;
  FBookmarkBitmap.OnChange := BookmarkBitmapChanged;
  FBookmarkBitmap.LoadFromResourceName(HINSTANCE, 'BOOKMARKICONS');
  SetRulerString;
  ControlStyle := ControlStyle + [csNeedsBorderPaint];
end;

destructor TCustomTHHexEditor.Destroy;
begin
  FColWidths := nil;
{$IFDEF FAT}
  Finalize(FVars);
  FVars := nil;
  FVarNames := '';
{$ENDIF}
  FCursorList := nil;
  FBookmarkBitmap.OnChange := nil;
  FreeStorage;
  FreeStorage(True);
  FUndoStorage.Free;
  FDataStorage.Free;
  FModifiedBytes.Free;
  FColors.Free;
  if FCaretBitmap <> 0 then
    DeleteObject(FCaretBitmap);
  FBookmarkImageList.Free;
  FBookmarkBitmap.Free;
  inherited Destroy;
end;

procedure TCustomTHHexEditor.AdjustMetrics;
var
  LIntLoop: integer;
  LIntChWidth: integer;
  LTm: Windows.TTextMetric;
begin
  Canvas.Font.Assign(Font);
  FCharWidth := Canvas.TextWidth('w');
  // data cells are drawn on the baseline of the normal font: a bold font
  // may have another ascent and would else stand one pixel higher or lower
  GetTextMetrics(Canvas.Handle, LTm);
  FTextAscent := LTm.tmAscent;

  SetOffsetDisplayWidth;
  DoSetCellWidth(1, 6);

  for LIntLoop := 0 to FBytesPerRowDup do
  begin
    if LIntLoop = Pred(FBytesPerRowDup) then
      LIntChWidth := FCharWidth * 2
    else
    begin
      LIntChWidth := FCharWidth;
      if (((LIntLoop + GRID_FIXED) mod FBytesPerCol) = 1) then
        Inc(LIntChWidth, FCharWidth);
      if (FBlockSize > 1) and (((LIntLoop + GRID_FIXED) mod (FBlockSize * 2)) =
        1) then
        Inc(LIntChWidth, FCharWidth);
    end;
    DoSetCellWidth(LIntLoop + GRID_FIXED, LIntChWidth);
  end;

  if FCharset.Wide then
    LIntLoop := Pred(FBytesPerRow div 2)
  else
    LIntLoop := Pred(FBytesPerRow);
  for LIntLoop := 0 to LIntLoop do
  begin
    if (FUsedRulerBytesPerUnit > 1) and ((LIntLoop mod FUsedRulerBytesPerUnit)
      = Pred(FUsedRulerBytesPerUnit)) and (not FCharset.Wide) then
      LIntChWidth := (FCharWidth * 3 div 2) + 1
    else
      LIntChWidth := FCharWidth + 1;
    if not FCharset.Wide then
    begin
      if (FBlockSize > 1) and FSepCharBlocks and ((LIntLoop mod FBlockSize) =
        Pred(FBlockSize)) then
        Inc(LIntChWidth, FCharWidth);
    end
    else
    begin
      if (FBlockSize > 1) and FSepCharBlocks and ((LIntLoop mod (FBlockSize div
        2)) = Pred(FBlockSize div 2)) then
        Inc(LIntChWidth, FCharWidth);
    end;
    DoSetCellWidth(LIntLoop + GRID_FIXED + FBytesPerRowDup + 1, LIntChWidth);
  end;

  DoSetCellWidth(GetLastCharCol, (FCharWidth * 2) + 1);

  FCharHeight := Canvas.TextHeight('yY') + 2;
  DefaultRowHeight := FCharHeight;
  RowHeights[1] := 0;
  if FShowRuler then
    RowHeights[0] := DefaultRowHeight + 3
  else
    RowHeights[0] := 0;
  CheckSetCaret;
end;

function TCustomTHHexEditor.GetDataSize: Int64;
begin
  Result := FDataStorage.Size;
end;

procedure TCustomTHHexEditor.CreateEmptyFile;
begin
  FreeStorage;
  if TempName = '' then
    FFileName := UNNAMED_FILE
  else
    FFileName := TempName;
  ResetUndo;
  ResetSelection(False);
  FModifiedBytes.Size := 0;
  CalcSizes;
  FModified := False;
  FIsFileReadonly := True;
  FHasFile := False;
  MoveColRow(GRID_FIXED, GRID_FIXED, True, True);
  Changed;
end;

procedure TCustomTHHexEditor.SaveToStream(Strm: TStream);
begin
  WaitCursor;
  try
    FDataStorage.Position := 0;
    Stream2Stream(FDataStorage, Strm, pkSave);
  finally
    Invalidate;
    OldCursor;
  end;
end;

procedure TCustomTHHexEditor.SaveRangeToStream(Strm: TStream; const APosition,
  ACount: Int64);
begin
  WaitCursor;
  try
    FDataStorage.Position := APosition;
    Stream2Stream(FDataStorage, Strm, pkSave, ACount);
  finally
    Invalidate;
    OldCursor;
  end;
end;

function TCustomTHHexEditor.BackupName(const AFileName: string): string;
begin
  Result := '';
end;

function TCustomTHHexEditor.BackupFileFor(const AFileName: string): string;
begin
  Result := '';
  if FileExists(AFileName) then
    Result := BackupName(AFileName);
end;

(* through a temporary file (TGateSave), so a cancelled or failed save leaves
  the old file as it was. alternate data streams (name:stream) are written in
  place, devices are refused *)
procedure TCustomTHHexEditor.WriteToFile(const Filename: string);
var
  LfstFile: TFileStream;
  LSave: TGateSave;
  LBoolSame, LBoolInPlace: Boolean;
begin
  LBoolSame := (FFileName <> '') and SameFileName(FFileName, FileName);
  LBoolInPlace := WrittenInPlace(FileName);
  if LBoolInPlace then
  begin
    if LBoolSame then
      PrepareOverwriteDiskFile;
    LfstFile := TGateFileStream.Create(FileName, fmCreate);
    try
      FStreamFileName := FileName;
      SaveToStream(LfstFile);
    finally
      FStreamFileName := '';
      LfstFile.Free;
    end;
  end
  else
  begin
    if LBoolSame and FIsFileReadonly then
      raise EFOpenError.CreateFmt(ERR_FILE_READONLY, [FileName]);
    LSave := TGateSave.Create(FileName, BackupName(FileName));
    try
      FStreamFileName := FileName;
      try
        SaveToStream(LSave.Stream);
      finally
        FStreamFileName := '';
      end;
      try
        // BackupFileFor decides (own file with changes, another file overwritten)
        LSave.Commit(BackupFileFor(FileName));
      except
        on Ex: EFileGate do
          raise ETHHexEditor.Create(Ex.Message);
      end;
    finally
      LSave.Free;
    end;
  end;
end;

procedure TCustomTHHexEditor.SaveCopy(const AFileName: string);
begin
  CheckNotOwnFile(AFileName);
  WriteToFile(AFileName);
end;

procedure TCustomTHHexEditor.CheckNotOwnFile(const AFileName: string);
begin
  if (FFileName <> '') and SameFileName(ExpandFileName(FFileName), ExpandFileName(AFileName)) then
    raise ETHHexEditor.CreateFmt(ERR_COPY_ITSELF, [AFileName]);
end;

procedure TCustomTHHexEditor.SaveRangeCopy(const AFileName: string; const APosition, ACount: Int64);
var
  LSave: TGateSave;
  LBackup: string;
begin
  CheckNotOwnFile(AFileName);
  // a stream has none, as when all data are saved
  LBackup := '';
  if not WrittenInPlace(AFileName) then
    LBackup := BackupFileFor(AFileName);
  LSave := TGateSave.Create(AFileName, LBackup);
  try
    SaveRangeToStream(LSave.Stream, APosition, ACount);
    LSave.Commit(LBackup);
  finally
    LSave.Free;
  end;
end;

procedure TCustomTHHexEditor.SaveToFile(const Filename: string);
begin
  WriteToFile(Filename);
  FHasFile := True;
  FModifiedBytes.Size := 0;
  FModified := False;
  FIsFileReadonly := False;
  FFileName := Filename;
  FDataStorage.Position := 0;
  if not TH_UndoAfterSave then
    ResetUndo
  else
    FUndoStorage.MakeAllUndosModified;
end;

procedure TCustomTHHexEditor.LoadFromStream(Strm: TStream);
begin
  CheckDataSize(Strm.Size);
  // an editor made at run time (no Loaded) still has the '---' mark; the
  // window made during the load (CalcSizes) would then empty the editor again
  // and make the file read only (CreateWnd)
  if FFileName = '---' then
    FFileName := UNNAMED_FILE;
  BeforeChange;
  try
    FreeStorage;
    CalcSizes;
    WaitCursor;
    try
      try
        Strm.Position := 0;
        FDataStorage.Size := Strm.Size;
        FDataStorage.Position := 0;

        Stream2Stream(Strm, FDataStorage, pkLoad);

        FDataStorage.Position := 0;
      finally
        with FUndoStorage do
          if UpdateCount < 1 then
            Reset;
        FModifiedBytes.Size := 0;
        CalcSizes;
        FModified := False;
        FIsSelecting := False;
        MoveColRow(GRID_FIXED, GRID_FIXED, True, True);
        Changed;
      end;
    finally
      OldCursor;
    end;
  except
    FreeStorage;
    FreeStorage(True);
    FHasFile := False;
    raise;
  end;
end;

procedure TCustomTHHexEditor.LoadFromFile(const Filename: string);
var
  LfstFile: TFileStream;
  LBoolReadonly: Boolean;
begin
  LfstFile := GateOpenRead(FileName, LBoolReadonly);
  try
    FIsFileReadonly := LBoolReadonly;
    FStreamFileName := FileName;
    try
      LoadFromStream(LfstFile);
    except
      FHasFile := False;
      raise;
    end;
    FFileName := FileName;
    FHasFile := True;
  finally
    FStreamFileName := '';
    LfstFile.Free;
  end;
end;

procedure TCustomTHHexEditor.CalcSizes;
var
  LIntRows: Int64;
begin
  if FModifiedBytes.Size > DataSize then
    FModifiedBytes.Size := DataSize;
  // the data got shorter: a selection must not reach behind the end
  if Max(FSelStart, FSelEnd) >= Max(DataSize, 0) then
    ResetSelection(False);

  Inc(FGridResizing); // see FGridResizing
  try
  if DataSize < 1 then
  begin
    RowCount := GRID_FIXED + 1;
    ColCount := CalcColCount;
    FixedCols := GRID_FIXED;
  end
  else
  begin
    LIntRows := (DataSize + (FBytesPerRow - 1)) div FBytesPerRow;
    if ((DataSize mod FBytesPerRow) = 0) and InsertMode then
      INC(LIntRows);
    RowCount := LIntRows + GRID_FIXED;

    ColCount := CalcColCount;
    FixedCols := GRID_FIXED;
  end;
  FixedRows := GRID_FIXED;
  finally
    Dec(FGridResizing);
  end;
  AdjustMetrics;
end;

function TCustomTHHexEditor.CellText(const APos: Int64; out Follows: Boolean): UnicodeString;
const
  // bytes of the longest character but one
  MORE = 3;
var
  Buf: array[0..2 * MORE] of Byte;
  C: WideChar;
  First: Int64;
  Here, Count, i, Len: Integer;
  Code: Cardinal;
begin
  Follows := False;
  if FCharset.Wide then
  begin
    C := #0;
    ReadBuffer(C, APos, Min(2, DataSize - APos));
    if FCharset.BigEndian then
      SwapWideChar(C);
    if (C < #256) and (Char(C) in FMaskedChars) then
      C := WideChar(FReplaceUnprintableCharsBy);
    Exit(C);
  end;
  if not FCharset.MultiByte or (Data[APos] < $80) then
    Exit(ShownChar(Data[APos]));
  // the character may begin before
  First := APos - MORE;
  if First < 0 then
    First := 0;
  Here := APos - First;
  Count := Min(Here + MORE + 1, DataSize - First);
  ReadBuffer(Buf, First, Count);
  i := Here;
  while (i > 0) and (Buf[i] and $C0 = $80) do
    Dec(i);
  Len := Utf8CharAt(@Buf[i], Count - i, Code);
  Follows := (Len > Here - i) and (i < Here);
  if Follows then
    Result := FOLLOWING_BYTE
  else if (Len > 0) and (i = Here) then
    Result := CodeToText(Code)
  else
    Result := WideChar(FReplaceUnprintableCharsBy);
end;

function TCustomTHHexEditor.ShownChar(const aByte: Byte): WideChar;
begin
  Result := FCharset.ByteToChar(aByte);
  if (aByte > 127) and not FCharset.ShowsHighBytes then
    Result := WideChar(FReplaceUnprintableCharsBy)
  else if (FReplaceUnprintableCharsBy <> #0) and (Ord(Result) < 256) and
    (Char(Ord(Result)) in FMaskedChars) then
    Result := WideChar(FReplaceUnprintableCharsBy);
end;

// get the position of the drag'n'drop marker

function TCustomTHHexEditor.DropPosition: Int64;
var
  LBoolInCharField: boolean;
begin
  Result := -1;
  LBoolInCharField := FPosInCharField;
  try
    if FShowDrag then
    begin
      Result := GetPosAtCursor(FDropCol, FDropRow);
      CheckUnit(Result);
    end;
  finally
    FPosInCharField := LBoolInCharField;
  end;
end;

procedure TCustomTHHexEditor.Stream2Stream(strFrom, strTo: TStream;
  const Operation: TTHProgressKind; const Count: Int64 = -1);
var
  LBytProgress, LBytLastProgress: byte;
  LIntRemain, LIntCount: Int64;
  LIntRead: integer;
  LBoolCancel: boolean;
  LStrFile: string;

  LBytBuffer: array[0..TH_FILEIO_BLOCKSIZE - 1] of byte;
begin
  LIntCount := Count;
  if LIntCount = -1 then
    LIntCount := strFrom.Size - strFrom.Position;

  LIntRemain := LIntCount;
  LBoolCancel := False;
  LBytLastProgress := 255;
  LStrFile := FStreamFileName;
  if LStrFile = '' then
    LStrFile := FFileName;

  while LIntRemain > 0 do
  begin
    LBytProgress := Round(((LIntCount - LIntRemain) / LIntCount) * 100);
    if (LBytProgress <> LBytLastProgress) or (LIntRemain <=
      TH_FILEIO_BLOCKSIZE) then
    begin
      if LIntRemain <= TH_FILEIO_BLOCKSIZE then
        LBytLastProgress := 100
      else
        LBytLastProgress := LBytProgress;
      if Assigned(FOnProgress) then
      begin
        FOnProgress(self, Operation, LStrFile, LBytLastProgress,
          LBoolCancel);
        if LBoolCancel then
          raise ETHHexEditor.Create(ERR_CANCELLED);
      end
    end;

    // at most one block
    LIntRead := integer(Min(LIntRemain, TH_FILEIO_BLOCKSIZE));
    strFrom.ReadBuffer(LBytBuffer, LIntRead);
    strTo.WriteBuffer(LBytBuffer, LIntRead);
    Dec(LIntRemain, LIntRead);
  end;
end;

function TCustomTHHexEditor.SelectCell(ACol: longint; ARow: Int64): boolean;
var
  LRctCellRect: TRect;
  LIntNewPosition, LIntPrevPosition: Int64;
  LBoolToEnd: Boolean;
begin
  // there is no storage yet while the control is created
  Result := True;
  if not Assigned(FDataStorage) then
    Exit;
  if DataSize > 0 then
    Result := CheckSelectCell(aCol, aRow)
  else
  begin
    if not ((aCol = GRID_FIXED) or (aCol = Max(GetOtherFieldColCheck(GRID_FIXED)
      , GRID_FIXED)) and (aRow = GRID_FIXED)) then
      Result := False
    else
    begin
      LRctCellRect := CellRect(aCol, aRow);
      if LRctCellRect.Left + LRctCellRect.Bottom = 0 then
        IntSetCaretPos(-50, -50, -1)
      else
        IntSetCaretPos(LRctCellRect.Left, LRctCellRect.Top, aCol);
      Result := True;
      Exit;
    end;
  end;

  if Result then
  begin
    if (aCol <> Col) or (aRow <> Row) then
      Invalidate;

    if FIsSelecting then
    begin
      LIntNewPosition := GetPosAtCursor(aCol, aRow);
      LIntPrevPosition := GetPosAtCursor(Col, Row);
      if FSelBeginPosition = -1 then
        FSelBeginPosition := LIntPrevPosition;
      if not InsertMode then
      begin
        CheckSelectUnit(FSelBeginPosition, LIntNewPosition);
        NewSelection(FSelBeginPosition, LIntNewPosition);
      end
      else
      begin
        // the data may end with a part of a unit
        if FSelBeginPosition > LIntNewPosition then
        begin
          LBoolToEnd := FSelBeginPosition >= DataSize;
          if not LBoolToEnd then
            CheckUnit(FSelBeginPosition);
          CheckUnit(LIntNewPosition);
          if FSelBeginPosition = LIntNewPosition then
          begin
            ResetSelection(True);
            FSelBeginPosition := LIntNewPosition;
            FIsSelecting := True;
          end
          else if LBoolToEnd then
            NewSelection(DataSize - 1, LIntNewPosition)
          else
            NewSelection(FSelBeginPosition - FBytesPerUnit, LIntNewPosition);
        end
        else if FSelBeginPosition < LIntNewPosition then
        begin
          LBoolToEnd := LIntNewPosition >= DataSize;
          CheckUnit(FSelBeginPosition);
          if not LBoolToEnd then
            CheckUnit(LIntNewPosition);
          if FSelBeginPosition = LIntNewPosition then
          begin
            ResetSelection(True);
            FSelBeginPosition := LIntNewPosition;
            FIsSelecting := True;
          end
          else if LBoolToEnd then
            NewSelection(FSelBeginPosition, DataSize - 1)
          else
            NewSelection(FSelBeginPosition, LIntNewPosition - FBytesPerUnit);
        end
        else
        begin
          ResetSelection(True);
          FSelBeginPosition := LIntNewPosition;
          FIsSelecting := True;
        end
      end;
    end
    else if FGridResizing = 0 then
      ResetSelection(True);

    // set the caret again
    LRctCellRect := CellRect(aCol, aRow);
    if LRctCellRect.Left + LRctCellRect.Bottom = 0 then
      IntSetCaretPos(-50, -50, -1)
    else
      IntSetCaretPos(LRctCellRect.Left, LRctCellRect.Top, aCol);
    SelectionChanged;
  end;
end;

// get the file position from the cursor position

function TCustomTHHexEditor.GetPosAtCursor(const aCol: integer; const aRow: Int64): Int64;
begin
  FPosInCharField := (aCol > (GRID_FIXED + FBytesPerRowDup));
  if FPosInCharField then
  begin
    Result := aCol - ((GRID_FIXED + 1) + FBytesPerRowDup);
    if FCharset.Wide then
      Result := Result * 2;
  end
  else
    Result := (aCol - GRID_FIXED) div 2;

  Result := Result + ((aRow - GRID_FIXED) * FBytesPerRow);
  if Result < 0 then
    Result := 0;
end;

function TCustomTHHexEditor.GetRow(const DataPos: Int64): Int64;
begin
  Result := (DataPos div FBytesPerRow) + GRID_FIXED;
end;

function TCustomTHHexEditor.GetCursorAtPos(const aPos: Int64;
  const aChars: boolean): TGridCoord;
var
  LIntCol: integer;
begin
  if aPos < 0 then
  begin
    Result.y := GRID_FIXED;
    Result.x := GRID_FIXED;
    Exit;
  end;

  Result.y := GetRow(aPos);
  LIntCol := integer(aPos mod FBytesPerRow);

  if aChars then
  begin
    if FCharset.Wide then
      Result.x := (LIntCol div 2) + (GRID_FIXED + 1) + FBytesPerRowDup
    else
      Result.x := LIntCol + (GRID_FIXED + 1 + FBytesPerRowDup)
  end
  else
    Result.x := (LIntCol * 2) + GRID_FIXED;
end;

function TCustomTHHexEditor.GetOtherFieldCol(const aCol: integer): integer;
var
  LIntCol: integer;
begin
  FPosInCharField := (aCol > (GRID_FIXED + FBytesPerRowDup));
  if FPosInCharField then
  begin
    LIntCol := (aCol - (GRID_FIXED + 1 + FBytesPerRowDup));
    if FCharset.Wide then
      Result := (LIntCol * 4) + GRID_FIXED
    else
      Result := (LIntCol * 2) + GRID_FIXED;
  end
  else
  begin
    if FCharset.Wide then
      LIntCol := ((aCol - GRID_FIXED) div 4)
    else
      LIntCol := ((aCol - GRID_FIXED) div 2);
    Result := LIntCol + (GRID_FIXED + 1 + FBytesPerRowDup);
  end;
end;

function TCustomTHHexEditor.GetOtherFieldColCheck(const aCol: integer): integer;
var
  LIntCol: integer;
begin
  if aCol > (GRID_FIXED + FBytesPerRowDup) then
  begin
    LIntCol := (aCol - (GRID_FIXED + 1 + FBytesPerRowDup));
    if FCharset.Wide then
      Result := (LIntCol * 4) + GRID_FIXED
    else
      Result := (LIntCol * 2) + GRID_FIXED;
  end
  else
  begin
    if FCharset.Wide then
      LIntCol := ((aCol - GRID_FIXED) div 4)
    else
      LIntCol := ((aCol - GRID_FIXED) div 2);
    Result := LIntCol + (GRID_FIXED + 1 + FBytesPerRowDup);
  end;
end;

function TCustomTHHexEditor.CheckSelectCell(aCol: integer; aRow: Int64): boolean;
var
  LgrcEndCoords: TGridCoord;
  LIntPos: Int64;
begin
  Result := inherited SelectCell(aCol, aRow);

  if not FSelectionPossible then
    Exit;

  try
    FSelectionPossible := False;

    if Result then
    begin
      // check for the left mouse button or shift, else reset the selection
      // SelectCell also comes while selecting with the mouse and when the size
      // changes (see FGridResizing)
      if not (IsKeyDown(VK_SHIFT) or IsKeyDown(VK_LBUTTON) or (FGridState = gsSelecting)) and
        (FGridResizing = 0) then
        ResetSelection(True);

      // check whether beyond the file size
      LIntPos := GetPosAtCursor(aCol, aRow);
      if (LIntPos >= DataSize) and not (InsertMode and (LIntPos = DataSize) and
        (FPosInCharField or ((aCol mod 2) = 0))) then
      begin
        if (not InsertMode) then
          LgrcEndCoords := GetCursorAtPos(DataSize - 1, InCharField)
        else
          LgrcEndCoords := GetCursorAtPos(DataSize, InCharField);

        MoveColRow(LgrcEndCoords.x, LgrcEndCoords.y, True, True);
        Result := False;
      end
      else if aCol = (GRID_FIXED + FBytesPerRowDup) then
      begin
        Result := False;
        if IsKeyDown(VK_LBUTTON) then
        begin
          aCol := aCol - 1;
          aCol := Max(GRID_FIXED, aCol);
          MoveColRow(aCol, aRow, True, True);
          Exit;
        end;
      end;
    end;

  finally
    FSelectionPossible := True;
  end;
end;

procedure TCustomTHHexEditor.WMImeChar(var Msg: TWMChar);
begin
  WMChar(Msg);
end;

function TCustomTHHexEditor.MapChar(var AChar: WideChar): Boolean;
begin
  if Assigned(FOnMapChar) then
    FOnMapChar(Self, AChar);
  Result := AChar <> #0;
end;

function TCustomTHHexEditor.CharToKeyByte(const AChar: WideChar; out AByte: Byte): Boolean;
var
  LBytView: Byte;
begin
  Result := WideCharToAnsiByte(AChar, AByte) and
    ((AnsiByteToWide(AnsiChar(AByte)) = AChar) or FCharset.AllChars or (FCharset = csAnsi) or
    not FCharset.CharToByte(AChar, LBytView));
end;

// the lcl passes a typed character beyond ascii to WM_CHAR not as the
// character itself, and sends no KeyPress for it once the key is taken here.
// the key map (OnMapChar) comes first. as in the vcl, OnKeyPress gets the character
// of the ansi code page then, and WMChar the result. KeyPress is called
// directly: the parent forms already saw the key in DoUTF8KeyPress; a form's
// OnKeyPress (KeyPreview) is not called, none uses it.
// a key that OnKeyPress changed, or that is typed in a view with one byte for a
// character, goes on as AnsiByteToTypedChar gives it: in those views the character of the byte
// only when EnterChar gets the same byte from it, else the raw byte; in the
// utf-16 view the character of the byte.
// a character that the view has and the ansi code page not goes on as it is
procedure TCustomTHHexEditor.UTF8KeyPress(var UTF8Key: TUTF8Char);
var
  LStrW: UnicodeString;
  LChrW: WideChar;
  LMsg: TWMChar;
  LBytAnsi: Byte;
  LChrKey: Char;
begin
  inherited UTF8KeyPress(UTF8Key);
  if Length(UTF8Key) < 2 then
    Exit;
  LStrW := UTF8Decode(UTF8Key);
  if Length(LStrW) <> 1 then
    Exit;
  UTF8Key := '';
  LChrW := LStrW[1];
  if not MapChar(LChrW) then
    Exit;
  FillChar(LMsg, SizeOf(LMsg), 0);
  LMsg.Msg := WM_CHAR;
  LMsg.CharCode := Ord(LChrW);
  if CharToKeyByte(LChrW, LBytAnsi) then
  begin
    LChrKey := Char(LBytAnsi);
    KeyPress(LChrKey);
    if LChrKey = #0 then
      Exit;
    // UTF-16 mode and key unchanged: the full character goes on. otherwise
    // the ansi byte after OnKeyPress is typed, so that the data get what
    // OnKeyPress saw (best fit, code pages other than 1252)
    if not (FCharset.AllChars and (LChrKey = Char(LBytAnsi))) then
      LMsg.CharCode := AnsiByteToTypedChar(Ord(LChrKey), FCharset.AllChars);
  end;
  // no ansi byte: no OnKeyPress; WMChar types it in UTF-16 mode or as byte of the
  // view, else WrongKey
  WMChar(LMsg);
end;

// the vcl lets the menus and actions of the forms check a key before
// KeyDown, the lcl does it after KeyDown. without this, ctrl+z/x/c/v would run here
// and again in the main form's actions (undo would take back two steps)
procedure TCustomTHHexEditor.CNKeyDown(var Message: TLMKeyDown);
var
  LParent: TWinControl;
begin
  if not (csDesigning in ComponentState) then
  begin
    if Assigned(PopupMenu) and PopupMenu.IsShortCut(Message) then
    begin
      Message.Result := 1;
      Exit;
    end;
    LParent := Parent;
    while Assigned(LParent) do
    begin
      if (LParent is TCustomForm) and TCustomForm(LParent).IsShortcut(Message) then
      begin
        Message.Result := 1;
        Exit;
      end;
      LParent := LParent.Parent;
    end;
    if Assigned(Application) and Application.IsShortcut(Message) then
    begin
      Message.Result := 1;
      Exit;
    end;
  end;
  inherited;
end;

// the lcl sends only ascii keys as CN_CHAR and puts a byte changed by OnKeyPress
// into CharCode, else the key map (OnMapChar) follows here. the win32 widget set
// takes a changed CharCode as WParam of LM_CHAR (win32callback.inc), so such a key
// gets the same code here as a key beyond ascii in UTF8KeyPress. a key
// swallowed by KeyPreview or #0 has Result 1 and is left alone
procedure TCustomTHHexEditor.CNChar(var Message: TLMKeyUp);
var
  LChrW: WideChar;
  LByt: Byte;
begin
  inherited;
  if (Message.Result <> 0) or (Message.CharCode = VK_BACK) then
    Exit;
  if Message.CharCode < $80 then
  begin
    LChrW := WideChar(Message.CharCode);
    if not MapChar(LChrW) then
    begin
      Message.CharCode := 0;
      Message.Result := 1;
      Exit;
    end;
    Message.CharCode := Ord(LChrW);
    if FCharset.AllChars or (LChrW < #$80) or not CharToKeyByte(LChrW, LByt) then
      Exit;
    Message.CharCode := LByt;
  end;
  if Message.CharCode <= $FF then
    Message.CharCode := AnsiByteToTypedChar(Message.CharCode, FCharset.AllChars);
end;

procedure TCustomTHHexEditor.TypeChar(var Msg: TWMChar);
begin
  if Msg.CharCode = VK_BACK then
  begin
    // as KeyDown without modifiers, but without OnKeyDown (the main form
    // records keys there) and without the shortcuts of the forms
    if not InsertMode then
      ResetSelection(True);
    KeyLeftOrBack(VK_BACK, []);
  end
  else
    TakeChar(Msg, False);
end;

procedure TCustomTHHexEditor.WMChar(var Msg: TWMChar);
begin
  TakeChar(Msg, True);
end;

procedure TCustomTHHexEditor.TakeChar(var Msg: TWMChar; const ANotify: Boolean);
var
  LWrdHigh: Word;
begin
  LWrdHigh := FHighSurrogate;
  FHighSurrogate := 0;
  case Msg.CharCode of
    $D800..$DBFF:
      FHighSurrogate := Msg.CharCode;
    $DC00..$DFFF:
      if LWrdHigh <> 0 then
      begin
        if ANotify and Assigned(FOnTypedChar) then
        begin
          FOnTypedChar(Self, LWrdHigh);
          FOnTypedChar(Self, Msg.CharCode);
        end;
        EnterSurrogates(LWrdHigh, Msg.CharCode);
      end;
  else
    // EnterChar does not take the masked ones: ctrl+z with nothing to undo gives #26
    if ANotify and Assigned(FOnTypedChar) and not (Char(WideChar(Msg.CharCode)) in FMaskedChars) then
      FOnTypedChar(Self, Msg.CharCode);
    EnterChar(Msg);
  end;
end;

procedure TCustomTHHexEditor.EnterSurrogates(const AHigh, ALow: Word);
var
  LMsg: TWMChar;
begin
  if FReadOnlyView then
    Exit;
  if FCharset.MultiByte and FPosInCharField then
  begin
    EnterBytes(FCharset.TextToBytes(UnicodeString(WideChar(AHigh)) + WideChar(ALow)));
    Exit;
  end;
  // both or none: only the views with all characters have it, and overwriting needs the place
  if not (FCharset.Wide and FPosInCharField) or
    (not InsertMode and (GetPosAtCursor(Col, Row) + 4 > DataSize)) then
  begin
    WrongKey;
    Exit;
  end;
  FillChar(LMsg, SizeOf(LMsg), 0);
  LMsg.Msg := WM_CHAR;
  LMsg.CharCode := AHigh;
  EnterChar(LMsg);
  LMsg.CharCode := ALow;
  EnterChar(LMsg);
end;

// a typed character of a set with several bytes for some: overwriting takes as many
// bytes as it has, never a part of them, and the size of the data stays
procedure TCustomTHHexEditor.EnterBytes(AChar: string);
var
  LIntPos: Int64;
  LStrOld: string;
  LWrdKey: Word;
  LIntLoop: Integer;
begin
  LIntPos := GetPosAtCursor(Col, Row);
  if InsertMode then
  begin
    while Length(AChar) mod FBytesPerUnit <> 0 do
      AChar := AChar + #0;
    if SelCount > 0 then
      ReplaceSelection(PChar(AChar), Length(AChar), '', False)
    else
    begin
      if LIntPos >= DataSize then
        AppendBuffer(PChar(AChar), Length(AChar))
      else
        InsertBuffer(PChar(AChar), Length(AChar), LIntPos, '', False);
      FIsSelecting := False;
    end;
  end
  else
  begin
    if LIntPos + Length(AChar) > DataSize then
    begin
      WrongKey;
      Exit;
    end;
    ResetSelection(True);
    SetLength(LStrOld, Length(AChar));
    ReadBuffer(LStrOld[1], LIntPos, Length(LStrOld));
    if LStrOld <> AChar then
    begin
      CreateUndo(ufKindBytesChanged, LIntPos, Length(AChar), 0, '');
      WriteBuffer(AChar[1], LIntPos, Length(AChar));
      for LIntLoop := 1 to Length(AChar) do
        if AChar[LIntLoop] <> LStrOld[LIntLoop] then
          FModifiedBytes.Bits[LIntPos + LIntLoop - 1] := True;
      Invalidate;
      Changed;
    end;
  end;
  for LIntLoop := 1 to Length(AChar) do
  begin
    LWrdKey := VK_RIGHT;
    KeyDown(LWrdKey, []);
  end;
end;

procedure TCustomTHHexEditor.EnterChar(var Msg: TWMChar);
var
  LIntPos: Int64;
  LChrCharW: Widechar;
  LBytOldData, LBytNewData: byte;
  LArrNewData: packed array[0..7] of byte;
  LWChrNewData: WideChar absolute LArrNewData;
  LgrcPosition: TGridCoord;
  LWChrOldData: WideChar;
  LWrdKey: Word;
begin
  LChrCharW := WideChar(Msg.CharCode);

  if FReadOnlyView or (Char(LChrCharW) in FMaskedChars) then
    Exit;

  LIntPos := GetPosAtCursor(Col, Row);
  if (LIntPos >= DataSize) and not InsertMode then
    Exit;

  if not FPosInCharField then
  begin
    // hex input, only 0..9, a..f allowed
    if Pos(LChrCharW, HEX_ALLCHARS) <> 0 then
    begin
      LChrCharW := WideChar(UpCase(Char(LChrCharW)));

      if not InsertMode then
        ResetSelection(True);

      LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
      // get the value of the byte in the file (OldByte)
      if DataSize > LIntPos then
        LBytOldData := Data[LIntPos]
      else
        LBytOldData := 0;

      if (LgrcPosition.x = (Col - FSwapNibbles)) or (SelCount <> 0) then
        LBytNewData := LBytOldData and 15 + ((Pos(LChrCharW, HEX_UPPER) - 1) * 16)
      else
        LBytNewData := (LBytOldData and $F0) + (Pos(LChrCharW, HEX_UPPER) - 1);

      FillChar(LArrNewData, sizeof(LArrNewData), #0);
      if InsertMode and ((((Col - GRID_FIXED) mod (FBytesPerUnit * 2)) = 0) or
        (SelCount > 0)) then
      begin
        if FSwapNibbles = 0 then
          LBytNewData := LBytNewData and $F0
        else
          LBytNewData := LBytNewData and $0F;
        LArrNewData[0] := LBytNewData;

        if DataSize = 0 then
          AppendBuffer(PChar(@LArrNewData), FBytesPerUnit, '', False)
        else if SelCount = 0 then
        begin
          InsertBuffer(PChar(@LArrNewData), FBytesPerUnit, LIntPos, '', False);
        end
        else
          ReplaceSelection(PChar(@LArrNewData), FBytesPerUnit, '', False);
      end
      else
      begin
        if LIntPos >= DataSize then
          Exit;
        IntChangeByte(LBytOldData, LBytNewData, LIntPos, Col, Row);
      end;
      FIsSelecting := False;

      LWrdKey := VK_RIGHT;
      KeyDown(LWrdKey, []);
    end
    else
      WrongKey
  end
  else
  begin
    // character input, all characters allowed. a code below 256 is a byte of the
    // ansi code page
    if FCharset.MultiByte then
    begin
      EnterBytes(FCharset.TextToBytes(LChrCharW));
      Exit;
    end;
    if not FCharset.Wide then
    begin
      if FCharset = csAnsi then
      begin
        if not TypedCharToAnsiByte(Ord(LChrCharW), LBytNewData) then
          LBytNewData := 0;
      end
      else
      begin
        if Ord(LChrCharW) < 256 then
          LChrCharW := AnsiByteToWide(AnsiChar(Ord(LChrCharW)));
        if ((Ord(LChrCharW) > 127) and not FCharset.ShowsHighBytes) or
          not FCharset.CharToByte(LChrCharW, LBytNewData) then
          LBytNewData := 0;
      end;
      LChrCharW := WideChar(LBytNewData);
    end;

    if (Char(LChrCharW) in FMaskedChars) then
    begin
      WrongKey;
      Exit;
    end;

    // half a character at the end of the data: no place to write a whole one
    if FCharset.Wide and not InsertMode and (LIntPos + 2 > DataSize) then
    begin
      WrongKey;
      Exit;
    end;

    if not InsertMode then
      ResetSelection(True);

    LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);

    FillChar(LArrNewData, sizeof(LArrNewData), #0);
    if not FCharset.Wide then
      LArrNewData[0] := Ord(LChrCharW)
    else
    begin
      LWChrNewData := LChrCharW;
      if FCharset.BigEndian then
        SwapWideChar(LWChrNewData);
    end;
    if (DataSize = 0) or (DataSize = LIntPos) then
      LBytOldData := 0
    else
      LBytOldData := Data[LIntPos];
    if FCharset.Wide then
    begin
      if (DataSize = 0) or (DataSize = LIntPos) or (DataSize = (LIntPos + 1))
        then
        LWChrOldData := #0
      else
        ReadBuffer(LWChrOldData, LIntPos, 2);
    end;

    if InsertMode then
    begin
      if SelCount > 0 then
        ReplaceSelection(PChar(@LArrNewData), FBytesPerUnit, '', False)
      else
      begin
        if LIntPos = DataSize then
          AppendBuffer(PChar(@LArrNewData), FBytesPerUnit)
        else
        begin
          if (LIntPos mod FBytesPerUnit) = 0 then
            InsertBuffer(PChar(@LArrNewData), FBytesPerUnit, LIntPos, '', False)
          else
            IntChangeByte(LBytOldData, LArrNewData[0], LIntPos, Col, Row)
        end;
        FIsSelecting := False;
      end;
    end
    else
    begin
      if FCharset.Wide then
        IntChangeWideChar(LWChrOldData, LWChrNewData, LIntPos, Col, Row)
      else
        IntChangeByte(LBytOldData, Ord(LChrCharW), LIntPos, Col, Row);
    end;

    LWrdKey := VK_RIGHT;
    KeyDown(LWrdKey, []);
  end;
end;

procedure TCustomTHHexEditor.IntChangeByte(const aOldByte, aNewByte: byte; aPos:
  Int64; aCol: integer; aRow: Int64; const UndoDesc: string = '');
begin
  if aOldByte = aNewByte then
    Exit;

  CreateUndo(ufKindBytesChanged, aPos, 1, 0, UndoDesc);

  Data[aPos] := aNewByte;

  if not InsertMode then
    FModifiedBytes.Bits[aPos] := True;

  Invalidate;
  Changed;
end;

procedure TCustomTHHexEditor.IntChangeWideChar(const aOldChar, aNewChar:
  WideChar; aPos: Int64; aCol: integer; aRow: Int64; const UndoDesc: string);
var
  LBArrOld: packed array[0..1] of Byte absolute aOldChar;
  LBArrNew: packed array[0..1] of Byte absolute aNewChar;
begin
  if aOldChar = aNewChar then
    Exit;

  CreateUndo(ufKindBytesChanged, aPos, 2, 0, UndoDesc);

  WriteBuffer(aNewChar, aPos, 2);

  if not InsertMode then
  begin
    FModifiedBytes.Bits[aPos] := LBArrOld[0] <> LBArrNew[0];
    FModifiedBytes.Bits[aPos + 1] := LBArrOld[1] <> LBArrNew[1];
  end;

  Invalidate;
  Changed;
end;

// left arrow and backspace: backspace erases in insert mode, else both move left
procedure TCustomTHHexEditor.KeyLeftOrBack(const Key: Word;
  const Shift: TShiftState);
var
  LIntCol: integer;
  LgrcPosition: TGridCoord;
  LIntPos: Int64;
begin
  if (InsertMode and (not FReadOnlyView)) and (Key = VK_BACK) then
  begin
    if SelCount > 0 then
      DeleteSelection
    else
      InternalErase(True);
  end
  else if (not (ssCTRL in Shift)) then
  begin
    if FIsSelecting or (FCharset.Wide and FPosInCharField) then
      LIntPos := GetPosAtCursor(Col, Row) - FBytesPerUnit
    else
      LIntPos := GetPosAtCursor(Col, Row) - 1;
    if FPosInCharField then
    begin
      if LIntPos < 0 then
        LIntPos := 0;
      LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
      MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);
    end
    else
    begin
      if FIsSelecting then
      begin
        CheckUnit(LIntPos);
        LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
        MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);
      end
      else
      begin
        LIntPos := LIntPos + 1;
        LgrcPosition := GetCursorAtPos(LIntPos, False);
        if LgrcPosition.x < Col then
          MoveColRow(Col - 1, Row, True, True)
        else
        begin
          LIntPos := LIntPos - 1;
          if LIntPos >= 0 then
          begin
            LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
            MoveColRow(LgrcPosition.x + 1, LgrcPosition.y, True, True);
          end;
        end
      end;
    end;
  end
  else
  begin
    if Key = VK_LEFT then
    begin
      LIntCol := GRID_FIXED;
      MoveColRow(LIntCol, Row, True, True);
    end;
  end;
end;

procedure TCustomTHHexEditor.KeyDown(var Key: word; Shift: TShiftState);
var
  LIntCol: integer;
  LgrcPosition: TGridCoord;
  LIntRow: Int64;
  LIntPos: Int64;
begin
  if Assigned(OnKeyDown) then
    OnKeyDown(self, Key, Shift);

  // reset selection if no shift key is pressed (except of SHIFT-Key)
  if not ((Shift <> []) or (KEY = VK_SHIFT)) then
    if not InsertMode then
      ResetSelection(True);

  case Key of

    VK_PRIOR:
      begin
        if ssCtrl in Shift then
        begin
          // go to the first visible line
          LIntRow := TopRow;
          LIntCol := Col;
          if LIntRow > -1 then
          begin
            MoveColRow(LIntCol, LIntRow, True, True);
          end;
        end
        else
        begin
          // scroll up one page
          LIntRow := Max(GRID_FIXED, Row - VisibleRowCount + 1);
          TopRow := Max(GRID_FIXED, TopRow - VisibleRowCount + 1);
          LIntCol := Col;
          if LIntRow > -1 then
          begin
            MoveColRow(LIntCol, LIntRow, True, True);
          end;
        end;
      end;

    VK_NEXT:
      begin
        if ssCtrl in Shift then
        begin
          // go to the Last visible line
          LIntRow := Min(RowCount - 1, TopRow + VisibleRowCount - 1);
          LIntCol := Col;
          if LIntRow > 0 then
          begin
            MoveColRow(LIntCol, LIntRow, True, True);
          end;
        end
        else
        begin
          // scroll down one page
          LIntRow := Min(RowCount - 1, Row + VisibleRowCount - 1);
          TopRow := Min(Max(GRID_FIXED, RowCount - VisibleRowCount),
            TopRow + VisibleRowCount - 1);
          LIntCol := Col;
          if LIntRow > 0 then
          begin
            MoveColRow(LIntCol, LIntRow, True, True);
          end;
        end;
      end;

    VK_HOME:
      begin
        InCharField;
        if (ssCtrl in Shift) then
        begin // ctrl+home
          if not FPosInCharField then
            MoveColRow(GRID_FIXED, GRID_FIXED, True, True)
          else
            MoveColRow(Max(GRID_FIXED, GetOtherFieldCol(GRID_FIXED)),
              GRID_FIXED, True, True);
        end
        else
        begin // start of the row
          if not FPosInCharField then
            MoveColRow(GRID_FIXED, Row, True, True)
          else
            MoveColRow(Max(GRID_FIXED, GetOtherFieldCol(GRID_FIXED)),
              Row, True, True);
        end;
      end;

    VK_END:
      begin
        InCharField;
        if (ssCtrl in Shift) then
        begin // ctrl+end
          if (not InsertMode) then
            LgrcPosition := GetCursorAtPos(DataSize - 1, FPosInCharField)
          else
            LgrcPosition := GetCursorAtPos(DataSize, FPosInCharField);
          MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True)
        end
        else
        begin // end of the row
          if not FPosInCharField then
          begin
            LIntPos := GetPosAtCursor(GRID_FIXED, Row + 1) - 1;
            TruncMaxPosition(LIntPos);
            LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
            MoveColRow(LgrcPosition.x + 1, LgrcPosition.y, True, True)
          end
          else
          begin
            LIntPos := GetPosAtCursor(GRID_FIXED, Row + 1) - 1;
            TruncMaxPosition(LIntPos);
            LgrcPosition := GetCursorAtPos(LIntPos, True);
            MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);
          end
        end;
      end;

    VK_LEFT, VK_BACK: KeyLeftOrBack(Key, Shift);

    VK_RIGHT:
      begin
        if (not (ssCTRL in Shift)) then
        begin
          if FIsSelecting or (FCharset.Wide and FPosInCharField) then
            LIntPos := GetPosAtCursor(Col, Row) + FBytesPerUnit
          else
            LIntPos := GetPosAtCursor(Col, Row) + 1;
          if FPosInCharField then
          begin
            TruncMaxPosition(LIntPos);
            LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
            MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);
          end
          else
          begin
            if FIsSelecting then
            begin
              CheckUnit(LIntPos);
              TruncMaxPosition(LIntPos);
              LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
              MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);
            end
            else
            begin
              LIntPos := LIntPos - 1;
              LgrcPosition := GetCursorAtPos(LIntPos, False);
              if (LgrcPosition.x = Col) and not (LIntPos = DataSize) then
                MoveColRow(Col + 1, Row, True, True)
              else
              begin
                LIntPos := LIntPos + 1;
                if (LIntPos < DataSize) or ((LIntPos = DataSize) and InsertMode)
                  then
                begin
                  LgrcPosition := GetCursorAtPos(LIntPos, FPosInCharField);
                  MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);
                end;
              end
            end;
          end;
        end
        else
        begin
          LIntCol := GetLastCharCol;
          MoveColRow(LIntCol, Row, True, True);
        end;
      end;

    VK_DOWN:
      begin
        if (not (ssCTRL in Shift)) then
        begin
          LIntRow := Row + 1;

          LIntCol := Col;
          if LIntRow < RowCount then
          begin
            MoveColRow(LIntCol, LIntRow, True, True);
          end
          else
            WrongDownKey
        end;
      end;

    VK_UP:
      begin
        if (not (ssCTRL in Shift)) then
        begin
          LIntRow := Row - 1;
          LIntCol := Col;
          if LIntRow >= GRID_FIXED then
          begin
            MoveColRow(LIntCol, LIntRow, True, True);
          end
          else
            WrongUpKey
        end;
      end;

    Word('T'): if (ssCtrl in Shift) then
      begin
        Col := Max(GRID_FIXED, GetOtherFieldCol(Col));
      end;

    VK_TAB: if ((Shift = []) or (Shift = [ssShift])) then
      begin // tab key
        Col := Max(GRID_FIXED, GetOtherFieldCol(Col));
      end;

    // quick marks 1..9; windows keeps ctrl+shift+0 for itself (input language),
    // so mark 0 is not offered on the keyboard at all
    Word('1')..Word('9'): if ssCtrl in Shift then
      begin
        if ssShift in Shift then
        begin
          LIntPos := GetPosAtCursor(Col, Row);
          SetBookmarkVals(Key - Ord('0'), LIntPos, FPosInCharField);
        end
        else
        begin
          GotoBookmark(Key - Ord('0'));
        end;
      end;

    VK_SHIFT: if (Shift = [ssShift]) or (Shift = [ssShift, ssCtrl]) then
      begin // start selecting
        FIsSelecting := True;
      end;

    VK_DELETE: if (not FReadOnlyView) then
      begin
        if (SelCount > 0) and (InsertMode or (Shift = [ssCtrl])) then
          DeleteSelection
        else if InsertMode or (Shift = [ssCtrl]) then
          InternalErase(False)
      end;

    VK_INSERT: if (Shift = []) then InsertMode := not InsertMode;
  end;
end;

function TCustomTHHexEditor.HasChanged(aPos: Int64): boolean;
begin
  Result := False;
  if InsertMode then
    Exit;

  if FModifiedBytes.Size > aPos then
    Result := FModifiedBytes.Bits[aPos];
end;

function TCustomTHHexEditor.IsSelected(const APosition: Int64): boolean;
begin
  Result := False;
  if (FSelPosition <> -1) and (APosition >= FSelStart) and (APosition <= FSelEnd)
    then
  begin
    Result := True
  end;
end;

procedure TCustomTHHexEditor.NewSelection(SelFrom, SelTo: Int64);
begin
  CheckSelectUnit(SelFrom, SelTo);
  SetSelection(SelFrom, Min(SelFrom, SelTo), Max(SelFrom, SelTo));
  Invalidate;
  SelectionChanged;
end;

function TCustomTHHexEditor.GetOffsetFormat: string;
begin
  Result := FOffsetFormat.Format;
end;

procedure TCustomTHHexEditor.SetOffsetFormat(const Value: string);
begin
  if Value <> FOffsetFormat.Format then
  try
    GenerateOffsetFormat(Value);
    SetOffsetDisplayWidth;
    Invalidate;
  except
    GenerateOffsetFormat(FOffsetFormat.Format);
    raise;
  end;
end;

procedure TCustomTHHexEditor.SetHexLowerCase(const Value: boolean);
begin
  if FHexLowerCase <> Value then
  begin
    FHexLowerCase := Value;
    if Value then
      Move(HEX_LOWER[1], FHexChars, sizeof(FHexChars))
    else
      Move(HEX_UPPER[1], FHexChars, sizeof(FHexChars));
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.GenerateOffsetFormat(Value: string);
var
  LIntTemp: integer;
  LStrTemp: string;
begin
  with FOffsetFormat do
  begin
    Flags := [];
    LStrTemp := Value;
    // format: [r|c|<HEXNUM>%][-|<HEXNUM>!]<HEXNUM>:[Prefix]|[Suffix]
    if LStrTemp <> '' then
    begin
      // bytes per unit
      if UpperCase(Copy(LStrTemp, 1, 2)) = 'R%' then
      begin
        Flags := Flags + [offCalcRow];
        Delete(LStrTemp, 1, 2);
        _BytesPerUnit := BytesPerRow;
      end
      else if UpperCase(Copy(LStrTemp, 1, 2)) = 'C%' then
      begin
        Flags := Flags + [offCalcColumn];
        Delete(LStrTemp, 1, 2);
        _BytesPerUnit := BytesPerColumn;
      end
      else
      begin
        LIntTemp := 1;
        while (LIntTemp <= Length(LStrTemp)) and
          (LStrTemp[LIntTemp] in ['0'..'9', 'A'..'F', 'a'..'f']) do
          Inc(LIntTemp);
        if Copy(LStrTemp, LIntTemp, 1) = '%' then
        begin
          if LIntTemp = 1 then
          begin
            Flags := Flags + [offBytesPerUnit];
            _BytesPerUnit := FUsedRulerBytesPerUnit;
            Delete(LStrTemp, 1, 1)
          end
          else
          begin
            _BytesPerUnit := RadixToInt(Copy(LStrTemp, 1, LIntTemp - 1), 16);
            Delete(LStrTemp, 1, LIntTemp);
          end;
        end
        else
        begin
          Flags := Flags + [offBytesPerUnit];
          _BytesPerUnit := FUsedRulerBytesPerUnit;
        end;
      end;
      if not (_BytesPerUnit in [1, 2, 4, 8]) then
        raise ETHHexEditor.CreateFmt(ERR_INVALID_BPU, [_BytesPerUnit]);
      // auto calc width
      if Copy(LStrTemp, 1, 2) = '-!' then
      begin
        Flags := Flags + [offCalcWidth];
        Delete(LStrTemp, 1, 2);
        MinWidth := 1;
      end
      else
      begin
        LIntTemp := 1;
        while (LIntTemp <= Length(LStrTemp)) and
          (LStrTemp[LIntTemp] in ['0'..'9', 'A'..'F', 'a'..'f']) do
          Inc(LIntTemp);
        if Copy(LStrTemp, LIntTemp, 1) = '!' then
        begin
          // width field
          if LIntTemp = 1 then
          begin
            MinWidth := 1;
            Delete(LStrTemp, 1, 1)
          end
          else
          begin
            MinWidth := RadixToInt(Copy(LStrTemp, 1, LIntTemp - 1), 16);
            Delete(LStrTemp, 1, LIntTemp);
          end;
        end
        else
          MinWidth := 1;
      end;

      // radix
      LIntTemp := 1;
      while (LIntTemp <= Length(LStrTemp)) and (LStrTemp[LIntTemp] in ['0'..'9',
        'A'..'F', 'a'..'f']) do
        Inc(LIntTemp);

      if LIntTemp = 1 then
        raise ETHHexEditor.CreateFmt(ERR_MISSING_FORMATCHAR, ['number radix']);

      if Copy(LStrTemp, LIntTemp, 1) <> ':' then
        raise ETHHexEditor.CreateFmt(ERR_MISSING_FORMATCHAR, [':']);

      Radix := RadixToInt(Copy(LStrTemp, 1, LIntTemp - 1), 16);
      if not (Radix in [2..16]) then
        raise ETHHexEditor.CreateFmt(ERR_INVALID_FORMATRADIX, [Radix]);

      Delete(LStrTemp, 1, LIntTemp);

      // prefix, suffix
      LIntTemp := Pos('|', LStrTemp);
      if LIntTemp = 0 then
        raise ETHHexEditor.CreateFmt(ERR_MISSING_FORMATCHAR, ['|']);

      Prefix := Copy(LStrTemp, 1, LIntTemp - 1);
      Suffix := Copy(LStrTemp, LIntTemp + 1, MaxInt);
    end;
    Format := Value;
  end;
end;

procedure TCustomTHHexEditor.Select(const aCurCol: integer; const aCurRow: Int64;
  const aNewCol: integer; const aNewRow: Int64);
var
  LIntOldStart,
  LIntNewStart,
    LIntNewEnd: Int64;
begin
  LIntNewStart := GetPosAtCursor(aNewCol, aNewRow);
  if FSelPosition = -1 then
  begin
    LIntOldStart := LIntNewStart;
    LIntNewEnd := GetPosAtCursor(aCurCol, aCurRow);
    NewSelection(LIntNewEnd, LIntOldStart);
  end
  else
    NewSelection(FSelPosition, LIntNewStart);
end;

procedure TCustomTHHexEditor.ResetSelection(const aDraw: boolean);
var
  LIntOldStart: Int64;
begin
  FIsSelecting := False;
  LIntOldStart := FSelStart;
  SetSelection(-1, -1, -1);
  FSelBeginPosition := -1;

  if aDraw and ((LIntOldStart > -1) or (LIntOldStart > -1)) then
    Invalidate;
end;

procedure TCustomTHHexEditor.MouseDown(Button: TMouseButton; Shift: TShiftState;
  X, Y: integer);
var
  LgrcDummy: TGridCoord;
  lboolInherited: boolean;
begin
  FIsSelecting := False;
  FMouseUpCanResetSel := False;
  FMouseDownAt := Classes.Point(X, Y);

  if Button = mbLeft then
    LgrcDummy := CheckMouseCoord(X, Y);

  // do not change selection when clicking ruler or offset panel.
  if (not MouseOverSelection) and (not MouseOverFixed(x, y)) then
  begin
    lBoolInherited := True;
    // the grid fires the double click in its MouseDown, before the
    // selection is checked below
    inherited MouseDown(Button, Shift, x, y);
  end
  else
  begin
    lboolInherited := False;
    // but set focus if possible
    if not (csDesigning in ComponentState) and
      (CanFocus or (GetParentForm(Self) = nil)) then
      SetFocus;
  end;

  if (GetParentForm(self) <> nil) then
    if (GetParentForm(self).ActiveControl = self) then
      if GetParentForm(self) <> Screen.ActiveForm then
        if HandleAllocated then
          Windows.SetFocus(self.Handle);

  if (Button = mbLeft) and (not MouseOverSelection) and
    (LgrcDummy.X >= GRID_FIXED) and (LgrcDummy.Y >= GRID_FIXED) then
  begin
    ResetSelection(True);
    if not (ssDouble in Shift) then
      FIsSelecting := True;
  end;

  if (Button = mbLeft) and MouseOverSelection then
  begin
    FMouseUpCanResetSel := True;
  end;

  if (not lBoolInherited) and (Assigned(OnMouseDown)) and Focused then
    OnMouseDown(self, Button, Shift, X, Y);
end;

procedure TCustomTHHexEditor.InternalGetCurSel(var StartPos, EndPos: Int64;
  var ACol: integer; var ARow: Int64);
begin
  if FSelPosition = -1 then
  begin
    StartPos := GetPosAtCursor(Col, Row);
    EndPos := StartPos + 1;
    aCol := Col;
    aRow := Row;
  end
  else
  begin
    StartPos := FSelStart;
    EndPos := FSelEnd + 1;
    with GetCursorAtPos(FSelStart, InCharField) do
    begin
      aCOL := X;
      aROW := Y;
    end;
  end;

  if FModifiedBytes.Size > StartPos then
    FModifiedBytes.Size := StartPos;
end;

function TCustomTHHexEditor.CreateShift4BitStream(const StartPos: Int64; var
  FName: TFileName): TFileStream;
var
  LByt1,
    LByt2: byte;
  LBytBuffer: array[0..511] of byte;
  LIntLoop,
    LIntRead: integer;
begin
  Result := nil;
  if StartPos >= DataSize then
    Exit;

  FName := GetTempName;
  Result := TOwnFileStream.Create(FName, fmCreate);
  Result.Position := 0;
  FDataStorage.Position := StartPos;
  LByt1 := 0;
  while FDataStorage.Position < DataSize do
  begin
    FillChar(LBytBuffer[0], 512, 0);
    LIntRead := FDataStorage.Read(LBytBuffer[0], 512);
    for LIntLoop := 0 to Pred(LIntRead) do
    begin
      LByt2 := LBytBuffer[LIntLoop] and 15;
      LBytBuffer[LIntLoop] := (LBytBuffer[LIntLoop] shr 4) or (LByt1 shl 4);
      LByt1 := LByt2;
    end;
    Result.WriteBuffer(LBytBuffer[0], LIntRead);
  end;
  Result.Position := 0;
end;

function TCustomTHHexEditor.InternalInsertNibble(const Pos: Int64; const
  HighNibble: boolean): boolean;
var
  LfstNibbleStream: TFileStream;
  LStrFName: TFileName;
  LIntOldSize: Int64;
  LByteFirst,
    LByteLast: byte;
begin
  Result := False;

  if DataSize = 0 then
    Exit;

  LIntOldSize := FDataStorage.Size;

  WaitCursor;
  try
    // first move all remaining bits
    LByteFirst := Data[Pos];
    LByteLast := Data[Pred(DataSize)];

    LfstNibbleStream := CreateShift4BitStream(Pos, LStrFName);
    with LfstNibbleStream do
    try
      FDataStorage.Position := Pos;
      FDataStorage.CopyFrom(LfstNibbleStream, LfstNibbleStream.Size);
    finally
      Free;
      OwnDelete(LStrFName);
    end;

    if HighNibble then
      LByteFirst := LByteFirst shr 4
    else
      LByteFirst := LByteFirst and 240;
    Data[Pos] := LByteFirst;
    FDataStorage.Size := LIntOldSize + 1;
    Data[Pred(DataSize)] := LByteLast shl 4;
    Result := True;
  finally
    OldCursor;
  end;
end;

function TCustomTHHexEditor.InsertNibble(const aPos: Int64; const HighNibble:
  boolean; const UndoDesc: string = ''): boolean;
const
  L_BytAppend: byte = 0;
begin
  Result := False;

  if DataSize < 1 then
  begin
    ResetSelection(False);
    AppendBuffer(PChar(@L_BytAppend), 1);
    Result := True;
    Exit;
  end;

  if (aPos >= DataSize) or (aPos < 0) then
    Exit;

  CreateUndo(ufKindNibbleInsert, aPos, 0, 0, UndoDesc);

  ResetSelection(False);
  Result := InternalInsertNibble(aPos, HighNibble);

  if Result and (FModifiedBytes.Size >= (aPos)) then
    FModifiedBytes.Size := aPos;

  CalcSizes;
  Changed;
end;

function TCustomTHHexEditor.InternalDeleteNibble(const Pos: Int64; const
  HighNibble: boolean): boolean;
var
  LfstNibbleStream: TFileStream;
  LStrFName: TFileName;
  LIntOldSize: Int64;
  LByt1: byte;
begin
  Result := False;
  if DataSize = 0 then
    Exit;

  LIntOldSize := FDataStorage.Size;
  WaitCursor;
  try
    // first move all remaining bits
    LByt1 := Data[Pos];

    LfstNibbleStream := CreateShift4BitStream(Pos, LStrFName);
    with LfstNibbleStream do
    try
      // the last byte has no other one behind it. CopyFrom would take a count
      // of 0 as all
      if Size > 1 then
      begin
        FDataStorage.Position := Pos;
        Position := 1;
        FDataStorage.CopyFrom(LfstNibbleStream, Size - 1);
      end
      else if not HighNibble then
        Data[Pos] := LByt1 shr 4;
    finally
      Free;
      OwnDelete(LStrFName);
    end;

    if not HighNibble then
      Data[Pos] := (LByt1 and 240) or (Data[Pos] and 15);

    Result := True;
    FDataStorage.Size := LIntOldSize;
    Data[Pred(DataSize)] := Data[Pred(DataSize)] shl 4;
  finally
    OldCursor;
  end;
end;

function TCustomTHHexEditor.DeleteNibble(const aPos: Int64; const HighNibble:
  boolean; const UndoDesc: string = ''): boolean;
begin
  Result := False;

  if (aPos >= DataSize) or (aPos < 0) then
    Exit;

  CreateUndo(ufKindNibbleDelete, aPos, 0, 0, UndoDesc);

  ResetSelection(False);
  Result := InternalDeleteNibble(aPos, HighNibble);

  if Result and (FModifiedBytes.Size >= (aPos)) then
    FModifiedBytes.Size := aPos;

  CalcSizes;
  Changed;
end;

procedure TCustomTHHexEditor.InternalConvertRange(const aFrom, aTo: Int64;
  aFromSet, aToSet: TTHCharset);
var
  LIntSize: Int64;
begin
  LIntSize := (aTo - aFrom) + 1;
  WaitCursor;
  try
    FDataStorage.Translate(aFromSet, aToSet, aFrom, LIntSize);
  finally
    OldCursor;
  end;
end;

procedure TCustomTHHexEditor.ConvertRange(const aFrom, aTo: Int64; aFromSet,
  aToSet: TTHCharset; const UndoDesc: string = '');
begin
  if aFrom > aTo then
    Exit;

  if aFromSet = aToSet then
    Exit;

  if (aTo >= DataSize) or (aFrom < 0) then
    Exit;

  CreateUndo(ufKindConvert, aFrom, (aTo - aFrom) + 1, 0, UndoDesc);

  InternalConvertRange(aFrom, aTo, aFromSet, aToSet);

  Invalidate;
  Changed;
end;

procedure TCustomTHHexEditor.InternalDelete(StartPos, EndPos: Int64; ACol: integer;
  ARow: Int64);
var
  LgrdEndPos: TGridCoord;
  LIntNewCol: integer;
begin
  if EndPos <= (DataSize - 1) then
    MoveFileMem(EndPos, StartPos, DataSize - EndPos);

  FDataStorage.Size := DataSize - (EndPos - StartPos);
  EndPos := GetPosAtCursor(aCol, aRow);

  if DataSize < 1 then
  begin
    LIntNewCol := GRID_FIXED;
    if FPosInCharField then
      LIntNewCol := Max(GRID_FIXED, GetOtherFieldColCheck(LIntNewCol));
    MoveColRow(LIntNewCol, GRID_FIXED, True, True)
  end
  else if EndPos >= DataSize then
  begin
    if InsertMode then
      LgrdEndPos := GetCursorAtPos(DataSize, FPosInCharField)
    else
      LgrdEndPos := GetCursorAtPos(DataSize - 1, FPosInCharField);
    MoveColRow(LgrdEndPos.x, LgrdEndPos.y, True, True);
  end
  else if ACol > -1 then
    MoveColRow(aCol, aRow, True, True);

  CalcSizes;
  ResetSelection(False);

  Invalidate;
end;

procedure TCustomTHHexEditor.DeleteSelection(const UndoDesc: string = '');
var
  LIntSelStart,
    LIntSelEnd: Int64;
  LIntCol: integer;
  LIntRow: Int64;
begin
  InternalGetCurSel(LIntSelStart, LIntSelEnd, LIntCol, LIntRow);
  CreateUndo(ufKindByteRemoved, LIntSelStart, LIntSelEnd - LIntSelStart,
    0, UndoDesc);

  InternalDelete(LIntSelStart, LIntSelEnd, LIntCol, LIntRow);
  Changed;
end;

procedure TCustomTHHexEditor.CreateUndo(const aKind: TTHUndoFlag; const aPos,
  aCount, aReplCount: Int64; const sDesc: string = '');
begin
  CheckReadOnlyView;
  if CanCreateUndo(aKind, aCount, aReplCount) then
  begin
    // too much data has to fail here: afterwards there would be an undo step
    // for a change that was not made
    case aKind of
      ufKindInsertBuffer, ufKindAppendBuffer:
        FDataStorage.Reserve(DataSize + aCount);
      ufKindReplace:
        FDataStorage.Reserve(DataSize + aCount - aReplCount);
    end;
    BeforeChange;
    if FUndoStorage.UpdateCount = 0 then
      FUndoStorage.CreateUndo(aKind, aPos, aCount, aReplCount, sDesc);
    // the step has the old positions
    case aKind of
      ufKindByteRemoved:
        AdjustBookmarks(aPos, aCount, 0);
      ufKindInsertBuffer:
        AdjustBookmarks(aPos, 0, aCount);
      ufKindReplace:
        AdjustBookmarks(aPos, aReplCount, aCount);
    end;
    FModified := True;
    if Assigned(FOnDataChange) then
      FOnDataChange(Self, aPos, Max(aCount, aReplCount));
  end
  else
    raise ETHHexEditor.Create(ERR_NOUNDO);
end;

procedure TCustomTHHexEditor.CheckReadOnlyView;
begin
  if FReadOnlyView then
    raise ETHHexEditor.Create(ERR_READONLYBUFFER);
end;

procedure TCustomTHHexEditor.BeforeChange;
begin
end;

procedure TCustomTHHexEditor.PrepareForeignWrite;
begin
end;

procedure TCustomTHHexEditor.ResetUndo;
begin
  FUndoStorage.Reset;
end;

function TCustomTHHexEditor.GetCanUndo: boolean;
begin
  Result := (not FReadOnlyView) and FUndoStorage.CanUndo;
end;

function TCustomTHHexEditor.GetCanRedo: boolean;
begin
  Result := (not FReadOnlyView) and FUndoStorage.CanRedo;
end;

function TCustomTHHexEditor.GetUndoDescription: string;
begin
  if not (csDestroying in ComponentState) then
  begin
    with FUndoStorage do
      if CanUndo then
        Result := Description
      else
        Result := UNDO_NOUNDO;
  end
  else
    Result := UNDO_NOUNDO;
end;

function TCustomTHHexEditor.GetSelStart: Int64;
begin
  if FSelPosition = -1 then
  begin
    Result := GetPosAtCursor(Col, Row);
  end
  else
    Result := FSelPosition;
end;

function TCustomTHHexEditor.GetSelEnd: Int64;
begin
  if FSelPosition = -1 then
    Result := GetPosAtCursor(Col, Row)
  else
  begin
    Result := FSelEnd;
    if FSelPosition = FSelEnd then
      Result := FSelStart;
  end;
end;

procedure TCustomTHHexEditor.SetSelStart(aValue: Int64);
begin
  if (aValue < 0) or (aValue >= DataSize) then
    raise ETHHexEditor.Create(ERR_INVALID_SELSTART)
  else
  begin
    ResetSelection(True);
    with GetCursorAtPos(aValue, InCharField) do
      MoveColRow(X, Y, True, True);
  end;
end;

procedure TCustomTHHexEditor.SetSelEnd(aValue: Int64);
begin
  if (aValue < -1) or (aValue >= DataSize) then
    raise ETHHexEditor.Create(ERR_INVALID_SELEND)
  else
  begin
    ResetSelection(True);
    if aValue > -1 then
    begin
      with GetCursorAtPos(aValue, InCharField) do
        Select(Col, Row, X, Y);
      SelectionChanged;
    end;
  end;
end;

procedure TCustomTHHexEditor.SetSelCount(aValue: Int64);
begin
  SetSelEnd(Min(SelStart+aValue-1, DataSize-1));
end;

procedure TCustomTHHexEditor.SetInCharField(const Value: boolean);
begin
  if InCharField = Value then
    Exit;
  if DataSize < 1 then
    // only the first column of a field can be selected there
    with GetCursorAtPos(0, Value) do
      MoveColRow(X, Y, True, True)
  else
    MoveColRow(GetOtherFieldCol(Col), Row, True, True);
end;

function TCustomTHHexEditor.GetInCharField: boolean;
begin
  // an empty file has both fields too
  GetPosAtCursor(Col, Row);
  Result := FPosInCharField;
end;

procedure TCustomTHHexEditor.Loaded;
begin
  inherited;
  CreateEmptyFile(UNNAMED_FILE);
end;

// for a screen reader: a text field with the byte at the cursor as its value
procedure TCustomTHHexEditor.AccDescribe(Part: Integer; var Info: TTHAccInfo);
var
  P: Int64;
  B: Byte;
  C: UnicodeString;
  Follows: Boolean;
begin
  Info.Role := ROLE_SYSTEM_TEXT;
  if ReadOnlyView then
    Info.State := STATE_SYSTEM_READONLY;
  if DataSize < 1 then
    Exit;
  P := GetCursorPos;
  B := Data[P];
  Info.Value := UnicodeString(GetOffsetString(P) + ': ' + IntToHex(B, 2));
  if FCharset.Wide then
    Exit;
  C := CellText(P, Follows);
  if not Follows and (C > ' ') then
    Info.Value := Info.Value + ' ' + C;
end;

// the lcl gives no surrogate halves to the control (DoMsgChar in
// win32callback.inc keeps them for the default window procedure)
function SurrogateProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM; Id: UINT_PTR;
  Data: DWORD_PTR): LRESULT; stdcall;
begin
  if (Msg = WM_CHAR) and (WP >= $D800) and (WP <= $DFFF) then
  begin
    Result := 0;
    try
      TCustomTHHexEditor(Data).Perform(WM_CHAR, WP, LP);
    except
      Application.HandleException(TCustomTHHexEditor(Data));
    end;
    Exit;
  end;
  if Msg = WM_NCDESTROY then
    RemoveWindowSubclass(Wnd, SUBCLASSPROC(@SurrogateProc), Id);
  Result := DefSubclassProc(Wnd, Msg, WP, LP);
end;

procedure TCustomTHHexEditor.CreateWnd;
begin
  inherited;
  // here, so that a recreated window (docking) gets it again
  SetWindowSubclass(Handle, SUBCLASSPROC(@SurrogateProc), 1, DWORD_PTR(Self));
  MakeAccessible(Self, AccDescribe);
  if (csDesigning in ComponentState) or (FFileName = '---') then
    CreateEmptyFile(UNNAMED_FILE);
  // the lcl recreates the window (e.g. in ShowModal), a posted selection
  // change is lost with the old window, and the counter would block all others
  if FSelectionChangedCount <> 0 then
    PostMessage(Handle, CM_SELECTIONCHANGED, 0, 0);
end;

procedure TCustomTHHexEditor.WMSetFocus(var Msg: TWMSetFocus);
begin
  inherited;
  CreateCaretGlyph;
  CheckSetCaret;
  Invalidate;
end;

procedure TCustomTHHexEditor.WMKillFocus(var Msg: TWMKillFocus);
begin
  inherited;
  HideCaret(Handle);
  DestroyCaret();
  FIsSelecting := False;
  Invalidate;
end;

procedure TCustomTHHexEditor.CMINTUPDATECARET(var Msg: TMessage);
begin
  if Msg.WParam = 7 then
  begin
    CheckSetCaret;
  end;
end;

function TCustomTHHexEditor.GetCharsetId: Integer;
begin
  Result := FCharset.Id;
end;

procedure TCustomTHHexEditor.SetCharsetId(const Value: Integer);
var
  LobjCharset: TTHCharset;
begin
  // an unknown one (stored by another version) changes nothing
  LobjCharset := CharsetById(Value);
  if LobjCharset <> nil then
    Charset := LobjCharset;
end;

procedure TCustomTHHexEditor.SetModified(const Value: boolean);
begin
  FModified := Value;
  if not Value then
  begin
    ResetUndo;
    FModifiedBytes.Size := 0;
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetBytesPerRow(const Value: integer);
var
  LIntPos,
    LIntSelPos,
    LIntSelStart,
    LIntSelEnd: Int64;
  LBoolInCharField,
    LBool2ndCol: boolean;
begin
  if FAutoBytesPerRow and (not FSetAutoBytesPerRow) then
    Exit;
  if ((Value < 1) or (Value > 256)) or
    (FCharset.Wide and ((Value mod 2) <> 0)) then
    raise ETHHexEditor.Create(ERR_INVALID_BYTESPERLINE)
  else if FBytesPerRow <> Value then
  begin
    with FOffsetFormat do
      if offCalcRow in Flags then
        _BytesPerUnit := Value;
    LIntSelPos := FSelPosition;
    LIntSelStart := FSelStart;
    LIntSelEnd := FSelEnd;
    LIntPos := GetPosAtCursor(Col, Row);
    LBoolInCharField := FPosInCharField;
    LBool2ndCol := GetCursorAtPos(LIntPos, LBoolInCharField).x <> Col;
    FBytesPerRow := Value;
    FBytesPerRowDup := Value * 2;
    FIntLastHexCol := (GRID_FIXED + FBytesPerRowDup - 1);
    SetRulerString;
    CalcSizes;
    TruncMaxPosition(LIntPos);
    LIntPos := Max(0, LIntPos);

    with GetCursorAtPos(LIntPos, LBoolInCharField) do
    begin
      if LBool2ndCol then
        Inc(x);

      MoveColRow(x, y, True, True);
    end;

    SetSelection(LIntSelPos, LIntSelStart, LIntSelEnd);
  end;
end;

procedure TCustomTHHexEditor.InternalAppendBuffer(Buffer: PChar; const Size:
  Int64);
var
  LIntSize: Int64;
begin
  if DataSize = 0 then
  begin
    FDataStorage.Position := 0;
    FModifiedBytes.Size := 0;
  end;

  LIntSize := DataSize;
  FDataStorage.Size := LIntSize + Size;
  WriteBuffer(Buffer^, LIntSize, Size);
  CalcSizes;
end;

procedure TCustomTHHexEditor.InternalInsertBuffer(Buffer: PChar; const Size,
  Position: Int64);
var
  LIntSize: Int64;
begin
  if DataSize = 0 then
  begin
    FDataStorage.Position := 0;
    FModifiedBytes.Size := 0;
  end;

  LIntSize := DataSize;
  FDataStorage.Size := LIntSize + Size;
  if Position < LIntSize then
    // only if not beyond the end of the stream, then make room
    MoveFileMem(Position, Position + Size, DataSize - Position - Size);

  if Buffer <> nil then
    WriteBuffer(Buffer^, Position, Size);
  CalcSizes;
end;

procedure TCustomTHHexEditor.InsertBuffer(aBuffer: PChar; const aSize, aPos:
  Int64; const UndoDesc: string = ''; const MoveCursor: Boolean = True);
begin
  CreateUndo(ufKindInsertBuffer, aPos, aSize, 0, UndoDesc);

  InternalInsertBuffer(aBuffer, aSize, aPos);

  if FModifiedBytes.Size >= (aPos) then
    FModifiedBytes.Size := aPos;

  if Enabled then
  begin
    SetSelection(aPos, aPos, aPos + aSize - 1);
    if MoveCursor then
    begin
      with GetCursorAtPos(FSelEnd, InCharField) do
        MoveColRow(x, y, True, True);
      SetSelection(aPos, aPos, aPos + aSize - 1);
    end;
    Invalidate;
  end;
  Changed;
end;

procedure TCustomTHHexEditor.AppendBuffer(aBuffer: PChar; const aSize: Int64;
  const UndoDesc: string = ''; const MoveCursor: Boolean = True);
var
  LIntSize: Int64;
begin
  if (not Assigned(aBuffer)) or (aSize = 0) then
    Exit;

  CreateUndo(ufKindAppendBuffer, DataSize, aSize, 0, UndoDesc);

  if FModifiedBytes.Size >= (DataSize) then
    FModifiedBytes.Size := DataSize;

  LIntSize := DataSize;
  InternalAppendBuffer(aBuffer, aSize);

  if MoveCursor then
    with GetCursorAtPos(LIntSize, InCharField) do
      MoveColRow(x, y, True, True);
  SetSelection(LIntSize, LIntSize, LIntSize + aSize - 1);
  Invalidate;
  Changed;
end;

procedure TCustomTHHexEditor.ReplaceSelection(aBuffer: PChar; aSize: Int64;
  const UndoDesc: string = ''; const MoveCursor: Boolean = True);
var
  LIntStart,
    LIntEnd: Int64;
  LIntCol: integer;
  LIntRow: Int64;
  LBoolInCharField: boolean;
begin
  // calculate the selection
  LBoolInCharField := GetInCharField;
  if FSelPosition = -1 then
    InsertBuffer(aBuffer, aSize, SelStart, UndoDesc, MoveCursor)
  else
  begin
    if IsFileSizeFixed then
    begin
      if aSize > SelCount then
        aSize := SelCount
      else if SelCount > aSize then
      begin
        // not SelEnd: it selects whole units, the size would change
        LIntStart := Min(SelStart, SelEnd);
        SetSelection(LIntStart, LIntStart, LIntStart + aSize - 1);
      end;
    end;

    CreateUndo(ufKindReplace, FSelStart, aSize, SelCount, UndoDesc);

    // first delete the current selection
    InternalGetCurSel(LIntStart, LIntEnd, LIntCol, LIntRow);
    InternalDelete(LIntStart, LIntEnd, LIntCol, LIntRow);
    InternalInsertBuffer(aBuffer, aSize, LIntStart);
    if FModifiedBytes.Size >= LIntStart then
      FModifiedBytes.Size := Max(0, LIntStart);

    if MoveCursor then
    begin
      with GetCursorAtPos(LIntStart + aSize - 1, LBoolInCharField) do
        MoveColRow(x, y, True, True);
      SetSelection(LIntStart + aSize - 1, LIntStart, LIntStart + aSize - 1);
    end;
    Invalidate;
    Changed;
  end;
end;

procedure TCustomTHHexEditor.SetChanged(DataPos: Int64; const Value: boolean);
begin
  if InsertMode then
    FModifiedBytes.Size := 0;

  if not Value then
    if FModifiedBytes.Size <= DataPos then
      Exit;

  FModifiedBytes[DataPos] := Value;
end;

procedure TCustomTHHexEditor.MoveFileMem(const aFrom, aTo, aCount: Int64);
begin
  FDataStorage.Move(aFrom, aTo, aCount);
end;

function TCustomTHHexEditor.GetCursorPos: Int64;
begin
  Result := GetPosAtCursor(Col, Row);
  if Result < 0 then
    Result := 0;

  if Result > Max(0, DataSize - 1) then
    Result := Max(0, DataSize - 1)
end;

function TCustomTHHexEditor.GetSelCount: Int64;
begin
  if FSelPosition = -1 then
    Result := 0
  else
    Result := Max(FSelStart, FSelEnd) - Min(FSelStart, FSelEnd) + 1;
end;

procedure TCustomTHHexEditor.SetReadOnlyFile(const Value: boolean);
begin
  if Value and (not FIsFileReadonly) then
  begin
    FIsFileReadonly := True;
    if Assigned(FOnReadOnlyChanged) then
      FOnReadOnlyChanged(Self);
  end;
end;

// the fully visible rows from TopRow, at most up to the last row
function TCustomTHHexEditor.GetVCLVisibleRowCount: Integer;
begin
  // at most ScrollPageRows
  Result := integer(Max(0, Min(ScrollPageRows, RowCount - TopRow)));
end;

procedure TCustomTHHexEditor.WMVScroll(var Msg: TWMVScroll);
begin
  inherited;
  CheckSetCaret;
end;

procedure TCustomTHHexEditor.WMHScroll(var Msg: TWMHScroll);
begin
  inherited;
  CheckSetCaret;
end;

procedure TCustomTHHexEditor.CreateCaretGlyph;
var
  LDC: HDC;
  LOld: HGDIOBJ;
  LRect: TRect;

  procedure FillWhite(const R: TRect);
  begin
    LRect := R;
    FillRect(LDC, LRect, GetStockObject(WHITE_BRUSH));
  end;

begin
  DestroyCaret();
  // the caret is a monochrome windows bitmap: white pixels invert the text,
  // black ones leave it. not a TBitmap: the lcl keeps it selected into its
  // canvas, so windows could not draw it as caret
  if FCaretBitmap <> 0 then
    DeleteObject(FCaretBitmap);
  FCaretBitmap := CreateBitmap(FCharWidth, FCharHeight - 2, 1, 1, nil);
  LDC := CreateCompatibleDC(0);
  try
    LOld := SelectObject(LDC, FCaretBitmap);
    LRect := Rect(0, 0, FCharWidth, FCharHeight - 2);
    FillRect(LDC, LRect, GetStockObject(BLACK_BRUSH));
    case FCaretKind of
      ckFull: FillWhite(Rect(0, 0, FCharWidth, FCharHeight - 2));
      ckLeft: FillWhite(Rect(0, 0, 2, FCharHeight - 2));
      ckBottom: FillWhite(Rect(0, FCharHeight - 4, FCharWidth, FCharHeight - 2));
      ckAuto:
        if FReadOnlyView then
          FillWhite(Rect(0, FCharHeight - 4, FCharWidth, FCharHeight - 2))
        else if FInsertModeOn then
          FillWhite(Rect(0, 0, 2, FCharHeight - 2))
        else
          FillWhite(Rect(0, 0, FCharWidth, FCharHeight - 2));
    end;
    SelectObject(LDC, LOld);
  finally
    DeleteDC(LDC);
  end;
  CreateCaret(Handle, FCaretBitmap, 0, 0);
  ShowCaret(Handle);
end;

procedure TCustomTHHexEditor.SetBytesPerColumn(const Value: integer);
begin
  if ((Value < 1) or (Value > 256)) or
    (FCharset.Wide and ((Value mod 2) <> 0)) then
    raise ETHHexEditor.Create(ERR_INVALID_BYTESPERCOL)
  else if FBytesPerCol <> (Value * 2) then
  begin
    with FOffsetFormat do
      if offCalcColumn in Flags then
        _BytesPerUnit := Value;
    FBytesPerCol := Value * 2;
    AdjustMetrics;
    SetRulerString;
    Invalidate;
  end;
end;

function TCustomTHHexEditor.GetBytesPerColumn: integer;
begin
  Result := FBytesPerCol div 2;
end;

function TCustomTHHexEditor.PrepareFindReplaceData(StrData: string; const
  IgnoreCase, IsText: boolean): string;
begin
  // an empty search leaves the tables as they are
  if StrData = '' then
    Exit('');
  Result := FindReplaceBytes(StrData, IgnoreCase, IsText, FCharset);
  MakeFindTables(FCharset, FFindTable, FFindTableI);
  FFindWide := fwNone;
  if IsText then
    FFindWide := FindWideOf(FCharset);
end;

function TCustomTHHexEditor.FindWide(aBuffer: PChar; aCount: integer; const aStart, aEnd: Int64;
  const IgnoreCase, UseWildcard: Boolean; const Wildcard: Char; const WholeChar: Boolean): Int64;
const
  PROGRESS_STEP = 1 shl 20;
var
  Pat: array of Word;
  Any: array of (anNone, anLow, anHigh, anAll); // the bytes the wildcard stands for
  P: PByte;
  Last, Pos: Int64;
  i, Lo, Hi: Integer;
  Dummy: Boolean;

  function CharAt(ABytes: PByte): Word;
  begin
    Result := ABytes[Lo] or (Word(ABytes[Hi]) shl 8);
    if IgnoreCase then
      Result := LowerCode(Result);
  end;

  // half a character has no lower case, it is compared as a byte
  function ByteFits(Offset: Integer): Boolean;
  var
    C: Char;
  begin
    C := Char(P[Offset]);
    Result := (C = aBuffer[Offset]) or (IgnoreCase and (FFindTableI[C] = aBuffer[Offset]));
  end;

  function Fits(Index: Integer): Boolean;
  begin
    case Any[Index] of
      anNone: Result := CharAt(P + Index * 2) = Pat[Index];
      anLow: Result := ByteFits(Index * 2 + Hi);
      anHigh: Result := ByteFits(Index * 2 + Lo);
    else
      Result := True;
    end;
  end;

begin
  Result := -1;
  Last := Min(aEnd, DataSize - 1) - aCount + 1;
  if (aCount < 2) or (aStart < 0) or (aStart > Last) then
    Exit;
  Lo := Ord(FFindWide = fwBigEndian);
  Hi := 1 - Lo;
  SetLength(Pat, aCount div 2);
  SetLength(Any, Length(Pat));
  for i := 0 to High(Pat) do
  begin
    Pat[i] := CharAt(PByte(aBuffer) + i * 2);
    Any[i] := anNone;
    if UseWildcard then
      if WholeChar then
      begin
        if Byte(aBuffer[i * 2 + Lo]) or (Word(Byte(aBuffer[i * 2 + Hi])) shl 8) = Ord(AnsiByteToWide(Wildcard)) then
          Any[i] := anAll;
      end
      else
      begin
        if aBuffer[i * 2 + Lo] = Wildcard then
          Any[i] := anLow;
        if aBuffer[i * 2 + Hi] = Wildcard then
          if Any[i] = anLow then
            Any[i] := anAll
          else
            Any[i] := anHigh;
      end;
  end;
  P := PByte(GetFastPointer(aStart, Last - aStart + aCount));
  for Pos := aStart to Last do
  begin
    i := 0;
    while (i < Length(Pat)) and Fits(i) do
      Inc(i);
    if i = Length(Pat) then
      Exit(Pos);
    Inc(P);
    if FFindProgress and Assigned(FOnProgress) and (Pos mod PROGRESS_STEP = 0) then
      FOnProgress(Self, pkFind, FFileName, Round(Pos / DataSize * 100), Dummy);
  end;
end;

// a text in utf-8: whole characters are compared, the one found may have another number
// of bytes (FoundLen)
function TCustomTHHexEditor.FindUtf8(aBuffer: PChar; aCount: Integer; const aStart, aEnd: Int64;
  const IgnoreCase, UseWildcard: Boolean; const Wildcard: Char; const WholeChar: Boolean): Int64;
const
  PROGRESS_STEP = 1 shl 20;
type
  TPart = record
    Kind: (pkCode, pkAnyChar, pkByte, pkAnyByte);
    Code: Cardinal;
  end;
var
  Parts: array of TPart;
  // the bytes a hit can begin with
  Begins: array[Byte] of Boolean;
  P: PByte;
  Last, Pos, Left: Int64;
  i, k, Len: Integer;
  Code, WildCode: Cardinal;
  Dummy, Split: Boolean;
  Part: TPart;

  function InCase(ACode: Cardinal): Cardinal;
  begin
    Result := ACode;
    if IgnoreCase then
      Result := LowerCode(ACode);
  end;

  // the bytes of the part at AData, 0 if it is not there
  function PartAt(const APart: TPart; AData: PByte; const ACount: Int64): Integer;
  var
    C: Cardinal;
  begin
    case APart.Kind of
      pkCode, pkAnyChar:
        begin
          Result := Utf8CharAt(AData, ACount, C);
          if (Result > 0) and (APart.Kind = pkCode) and (InCase(C) <> APart.Code) then
            Result := 0;
        end;
      pkByte: Result := Ord((ACount > 0) and (AData^ = APart.Code));
    else
      Result := Ord(ACount > 0);
    end;
  end;

begin
  Result := -1;
  Last := Min(aEnd, DataSize - 1);
  if (aCount < 1) or (aStart < 0) or (aStart > Last) then
    Exit;
  Parts := nil;
  WildCode := InCase(Ord(AnsiByteToWide(Wildcard)));
  i := 0;
  while i < aCount do
  begin
    Len := Utf8CharAt(PByte(aBuffer) + i, aCount - i, Code);
    Split := Len = 0;
    if Split then
      Len := 1;
    Part.Kind := pkCode;
    Part.Code := InCase(Code);
    if UseWildcard then
      if WholeChar then
      begin
        if Part.Code = WildCode then
          Part.Kind := pkAnyChar;
      end
      else
        // it stands for a byte, also for one within a character
        for k := i to i + Len - 1 do
          Split := Split or (aBuffer[k] = Wildcard);
    if not Split then
      Insert(Part, Parts, Length(Parts))
    else
      for k := i to i + Len - 1 do
      begin
        Part.Kind := pkByte;
        if UseWildcard and (aBuffer[k] = Wildcard) then
          Part.Kind := pkAnyByte;
        Part.Code := Ord(aBuffer[k]);
        Insert(Part, Parts, Length(Parts));
      end;
    Inc(i, Len);
  end;
  for i := 0 to 255 do
    Begins[i] := Parts[0].Kind in [pkAnyChar, pkAnyByte];
  if Parts[0].Kind = pkByte then
    Begins[Parts[0].Code] := True
  else if Parts[0].Kind = pkCode then
  begin
    Begins[Ord(csUtf8.TextToBytes(CodeToText(Parts[0].Code))[1])] := True;
    if IgnoreCase then
      for i := 0 to High(Word) do
        if LowerCode(i) = Parts[0].Code then
          Begins[Ord(csUtf8.TextToBytes(WideChar(i))[1])] := True;
  end;
  P := PByte(GetFastPointer(aStart, Last - aStart + 1));
  for Pos := aStart to Last do
  begin
    if Begins[P^] then
    begin
      Left := Last - Pos + 1;
      i := 0;
      k := 0;
      while i < Length(Parts) do
      begin
        Len := PartAt(Parts[i], P + k, Left - k);
        if Len = 0 then
          Break;
        Inc(k, Len);
        Inc(i);
      end;
      if i = Length(Parts) then
      begin
        FFoundLen := k;
        Exit(Pos);
      end;
    end;
    Inc(P);
    if FFindProgress and Assigned(FOnProgress) and (Pos mod PROGRESS_STEP = 0) then
      FOnProgress(Self, pkFind, FFileName, Round(Pos / DataSize * 100), Dummy);
  end;
end;

function TCustomTHHexEditor.Find(aBuffer: PChar; aCount: integer; const aStart,
  aEnd: Int64; const IgnoreCase: boolean): Int64;
var
  LBoolDummy: Boolean;
  LChrCurrent: char;
  LIntCurPos,
    LIntFound,
    LIntEnd: Int64;
  LIntLoop: integer;
  cLoop,
    cInc: Int64;
  LPTblFind: PTHFindTable;
begin
  FFoundLen := aCount;
  if IgnoreCase and (FFindWide = fwUtf8) then
    Exit(FindUtf8(aBuffer, aCount, aStart, aEnd, True, False, #0, False));
  if IgnoreCase and (FFindWide <> fwNone) then
    Exit(FindWide(aBuffer, aCount, aStart, aEnd, True, False, #0, False));
  if Assigned(FOnFind) then
    FOnFind(self, aBuffer, aCount, aStart, aEnd, IgnoreCase, #0, Result)
  else
  begin
    Result := -1;
    LIntEnd := aEnd;
    cLoop := 0;
    if LIntEnd >= DataSize then
      LIntEnd := DataSize - 1;

    if aCount < 1 then
      Exit;

    if aStart + aCount > (LIntEnd + 1) then
      Exit; // the rest of the data is shorter than what is searched for

    if IgnoreCase then
      LPTblFind := @FFindTableI
    else
      LPTblFind := @FFindTable;

    cInc := DataSize div 500;

    WaitCursor;
    try

      LIntCurPos := aStart;
      LIntLoop := 0;
      LIntFound := LIntCurPos + 1;

      repeat
        if FFindProgress and Assigned(FOnProgress) then
        begin
          Inc(cLoop);
          // cInc is 0 for less than 500 bytes
          if (cInc = 0) or ((cLoop mod cInc) = 0) then
            FOnProgress(self, pkFind, FFileName, Round((LIntCurpos / DataSize) *
              100), LBoolDummy);
        end;

        if LIntCurPos > LIntEnd then
          Exit;

        LChrCurrent := LPTblFind^[char(Data[LIntCurPos])];

        if (LChrCurrent = aBuffer[LIntLoop]) then
        begin
          if LIntLoop = (aCount - 1) then
          begin
            Result := LIntCurPos - aCount + 1;
            Exit;
          end
          else
          begin
            if LIntLoop = 0 then
              LIntFound := LIntCurPos + 1;
            Inc(LIntCurPos);
            Inc(LIntLoop);
          end;
        end
        else
        begin
          LIntCurPos := LIntFound;
          LIntLoop := 0;
          LIntFound := LIntCurPos + 1;
        end;
      until False;

    finally
      OldCursor;
    end;
  end;
end;

function TCustomTHHexEditor.FindWithWildcard(aBuffer: PChar;
  aCount: integer; const aStart, aEnd: Int64; const IgnoreCase: boolean;
  const Wildcard: char; const WholeChar: Boolean): Int64;
var
  LBoolDummy: boolean;
  LChrCurrent: char;
  LIntCurPos,
    LIntFound,
    LIntEnd: Int64;
  LIntLoop: integer;
  bFound: boolean;
  cLoop,
    cInc: Int64;
  LPTblFind: PTHFindTable;
begin
  FFoundLen := aCount;
  if (FFindWide = fwUtf8) and (IgnoreCase or WholeChar) then
    Exit(FindUtf8(aBuffer, aCount, aStart, aEnd, IgnoreCase, True, Wildcard, WholeChar));
  if (FFindWide <> fwNone) and (IgnoreCase or WholeChar) then
    Exit(FindWide(aBuffer, aCount, aStart, aEnd, IgnoreCase, True, Wildcard, WholeChar));
  if Assigned(FOnWildcardFind) then
    FOnWildcardFind(self, aBuffer, aCount, aStart, aEnd, IgnoreCase, Wildcard,
      Result)
  else
  begin
    Result := -1;
    LIntEnd := aEnd;
    cLoop := 0;
    if LIntEnd >= DataSize then
      LIntEnd := DataSize - 1;

    if aCount < 1 then
      Exit;

    if aStart + aCount > (LIntEnd + 1) then
      Exit; // the rest of the data is shorter than what is searched for

    if IgnoreCase then
      LPTblFind := @FFindTableI
    else
      LPTblFind := @FFindTable;

    cInc := DataSize div 500;

    WaitCursor;
    try
      LIntCurPos := aStart;
      LIntLoop := 0;
      LIntFound := LIntCurPos + 1;

      repeat
        if FFindProgress and Assigned(FOnProgress) then
        begin
          Inc(cLoop);
          // cInc is 0 for less than 500 bytes
          if (cInc = 0) or ((cLoop mod cInc) = 0) then
            FOnProgress(self, pkFind, FFileName, Round((LIntCurpos / DataSize) *
              100), LBoolDummy);
        end;

        if LIntCurPos > LIntEnd then
          Exit;

        bFound := aBuffer[LIntLoop] = WildCard;
        if not bFound then
        begin
          LChrCurrent := LPTblFind^[char(Data[LIntCurPos])];
          bFound := (LChrCurrent = aBuffer[LIntLoop]);
        end;

        if bFound then
        begin
          if LIntLoop = (aCount - 1) then
          begin
            Result := LIntCurPos - aCount + 1;
            Exit;
          end
          else
          begin
            if LIntLoop = 0 then
              LIntFound := LIntCurPos + 1;
            Inc(LIntCurPos);
            Inc(LIntLoop);
          end;
        end
        else
        begin
          LIntCurPos := LIntFound;
          LIntLoop := 0;
          LIntFound := LIntCurPos + 1;
        end;
      until False;

    finally
      OldCursor;
    end;
  end;
end;

procedure TCustomTHHexEditor.SetOffsetDisplayWidth;
var
  s: string;
begin
  if Assigned(FOnGetOffsetText) and (not FOffsetHandler) then
  begin
    FOffsetHandler := True;
    try
      FIsMaxOffset := True;
      FOnGetOffsetText(self, (RowCount - 3) * FBytesPerRow, s);
    finally
      FOffsetHandler := False;
    end;
    FOffsetDisplayWidth := Length(s) + 1;
  end
  else
  begin
    with FOffsetFormat do
      if offCalcWidth in Flags then
        MinWidth := Length(IntToRadix64(((RowCount - 3) * FBytesPerRow) div
          _BytesPerUnit, Radix));

    FOffSetDisplayWidth := Length(GetOffsetString((RowCount - 3) * FBytesPerRow))
      + 1;
  end;
  if FGutterWidth = -1 then
    DoSetCellWidth(0, FOffSetDisplayWidth * FCharWidth + 20 + 1)
  else
    DoSetCellWidth(0, FGutterWidth);
end;

function TCustomTHHexEditor.Seek(const aOffset: Int64; const aOrigin: integer): Int64;
var
  LIntPos: Int64;
begin
  Result := -1;
  LIntPos := GetCursorPos;
  case aOrigin of
    soFromBeginning: LIntPos := aOffset;
    soFromCurrent: LIntPos := GetCursorPos + aOffset;
    soFromEnd: LIntPos := DataSize + aOffset - 1;
  end;

  if DataSize < 1 then
    Exit;

  LIntPos := Min(Max(0, LIntPos), DataSize - 1);

  SelStart := LIntPos;
  Result := LIntPos;
end;

procedure TCustomTHHexEditor.SetSwapNibbles(const Value: boolean);
begin
  if integer(Value) <> FSwapNibbles then
  begin
    FSwapNibbles := integer(Value);
    Invalidate;
  end;
end;

function TCustomTHHexEditor.GetSwapNibbles: boolean;
begin
  Result := boolean(FSwapNibbles);
end;

procedure TCustomTHHexEditor.SetColors(const Value: TTHColors);
begin
  FColors.Assign(Value);
end;

procedure TCustomTHHexEditor.SetCaretKind(const Value: TTHCaretKind);
begin
  if FCaretKind <> Value then
  begin
    FCaretKind := Value;
    if Focused then
    begin
      CreateCaretGlyph;
      IntSetCaretPos(-50, -50, -1);
      Invalidate;
    end;
  end;
end;

procedure TCustomTHHexEditor.SetFocusFrame(const Value: boolean);
begin
  if FFocusFrame <> Value then
  begin
    FFocusFrame := Value;
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetMaskChar(const Value: char);
begin
  if FReplaceUnprintableCharsBy <> Value then
  begin
    FReplaceUnprintableCharsBy := Value;
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetAsText(const Value: string);
var
  LStr: string;
begin
  if DataSize > 0 then
  begin
    // select all
    SelStart := 0;
    SelEnd := DataSize - 1;
  end;
  // as bytes of the character set (thanks to Philippe Chessa)
  LStr := FCharset.TextToBytes(AnsiBytesToWide(Value));
  ReplaceSelection(PChar(LStr), Length(LStr));
end;

procedure TCustomTHHexEditor.SetAsHex(const Value: string);
var
  LpszBuffer: PChar;
  LIntAmount: Int64;
begin
  if DataSize > 0 then
  begin
    // select all
    SelStart := 0;
    SelEnd := DataSize - 1;
  end;

  GetMem(LpszBuffer, Length(Value));
  try
    ConvertHexToBin(@Value[1], LpszBuffer, Length(Value), SwapNibbles,
      LIntAmount);
    ReplaceSelection(LpszBuffer, LIntAmount);
  finally
    FreeMem(LpszBuffer);
  end;
end;

function TCustomTHHexEditor.GetAsText: string;
begin
  if DataSize < 1 then
    Result := ''
  else
  begin
    SetLength(Result, DataSize);
    ReadBuffer(Result[1], 0, DataSize);
  end;
end;

function TCustomTHHexEditor.GetAsHex: string;
begin
  Result := FDataStorage.GetAsHex(0, DataSize, SwapNibbles)
end;

function TCustomTHHexEditor.GetSelectionAsHex: string;
begin
  if (DataSize < 1) or (SelCount < 1) then
    Result := ''
  else
    Result := FDataStorage.GetAsHex(Min(SelStart, SelEnd), SelCount,
      SwapNibbles);
end;

function TCustomTHHexEditor.GetInsertMode: boolean;
begin
  Result := FInsertModeOn and IsInsertModePossible;
end;

procedure TCustomTHHexEditor.SetAllowInsertMode(const Value: boolean);
begin
  if not Value then
  begin
    if FInsertModeOn then
      InsertMode := False;
  end;
  FAllowInsertMode := Value;
end;

procedure TCustomTHHexEditor.SetFixedFileSize(const Value: boolean);
begin
  if Value <> FFixedFileSize then
  begin
    if Value then
      InsertMode := False;
    FFixedFileSize := Value;
  end;
end;

procedure TCustomTHHexEditor.InternalErase(const KeyWasBackspace: boolean; const
  UndoDesc: string = '');
var
  LIntPos: Int64;
  LIntSavePos: Int64;
  LIntCount: integer;
begin
  LIntPos := GetCursorPos div FBytesPerUnit * FBytesPerUnit;
  LIntCount := FBytesPerUnit;
  LIntSavePos := LIntPos;
  if KeyWasBackspace then
  begin // Delete previous byte(s)
    if InsertMode and (SelCount = 0) then
    begin
      LIntPos := GetPosAtCursor(Col, Row);
      if (LIntPos = DataSize) and ((DataSize mod FBytesPerUnit) <> 0) then
        LIntCount := 1
      else
      begin
        LIntPos := LIntPos div FBytesPerUnit * FBytesPerUnit;
        LIntCount := FBytesPerUnit;
      end;
    end;

    if LIntPos = 0 then
      Exit; // Can't delete at offset -1

    CreateUndo(ufKindByteRemoved, LIntPos - LIntCount, LIntCount,
      0, UndoDesc);

    InternalDelete(LIntPos - LIntCount, LIntPos, Col, Row);
    if LIntSavePos = LIntPos then
      Seek(LIntPos - LIntCount, soFromBeginning) // Move caret
    else
    begin
      if (Col + 1) <= GetLastCharCol then
        Col := Col + 1;
    end;
    Changed;
  end
  else
  begin // Delete next byte
    if LIntPos >= DataSize then
      Exit; // Cant delete at EOF
    while (LIntPos + LIntCount) > DataSize do
      Dec(LIntCount);
    CreateUndo(ufKindByteRemoved, LIntPos, LIntCount, 0, UndoDesc);
    InternalDelete(LIntPos, LIntPos + LIntCount, Col, Row);
    Changed;
  end;
end;

procedure TCustomTHHexEditor.WMGetDlgCode(var Msg: TWMGetDlgCode);
begin
  inherited;
  Msg.Result := Msg.Result or DLGC_WANTARROWS or DLGC_WANTCHARS or
    DLGC_WANTALLKEYS;
  if FWantTabs then
    Msg.Result := Msg.Result or DLGC_WANTTAB
  else
    Msg.Result := Msg.Result and not DLGC_WANTTAB;
end;

procedure TCustomTHHexEditor.CMFontChanged(var Message: TMessage);
begin
  inherited;
  if HandleAllocated then
  begin
    AdjustMetrics;
    if Focused then
    begin
      CreateCaretGlyph;
    end;
  end;
end;

procedure TCustomTHHexEditor.SetWantTabs(const Value: boolean);
begin
  FWantTabs := Value;
end;

procedure TCustomTHHexEditor.SetReadOnlyView(const Value: boolean);
begin
  if FReadOnlyView = Value then
    Exit;
  FReadOnlyView := Value;
  if (FCaretKind = ckAuto) and Focused then
    CreateCaretGlyph;
  if Assigned(FOnReadOnlyChanged) then
    FOnReadOnlyChanged(Self);
end;

procedure TCustomTHHexEditor.SetHideSelection(const Value: boolean);
begin
  if FHideSelection <> Value then
  begin
    FHideSelection := Value;
    if (not Focused) and (GetSelCount > 0) then
      Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetGraySelectionIfNotFocused(const Value: boolean);
begin
  if FGraySelOnLostFocus <> Value then
  begin
    FGraySelOnLostFocus := Value;
    if (not Focused) and (GetSelCount > 0) and (not FHideSelection) then
      Invalidate;
  end;
end;

function TCustomTHHexEditor.CalcColCount: integer;
begin
  if FCharset.Wide then
    Result := (FBytesPerRow * 2) + (FBytesPerRow div 2) + 1 + GRID_FIXED
  else
    Result := FBytesPerRow * 3 + 1 + GRID_FIXED;
end;

function TCustomTHHexEditor.GetLastCharCol: integer;
begin
  Result := ColCount - 1;
end;

function TCustomTHHexEditor.GetPropColCount: integer;
begin
  Result := inherited ColCount;
end;

function TCustomTHHexEditor.GetPropRowCount: Int64;
begin
  Result := inherited RowCount;
end;

function TCustomTHHexEditor.ShowDragCell(const X, Y: integer): Int64;
var
  LIntDragPos: Int64;
  LIntMouseX: integer;
  LIntMouseY: Int64;
begin
  with MouseCoord(X, Y) do
  begin
    LIntMouseX := X;
    LIntMouseY := Y;
    if X < GRID_FIXED then
      X := GRID_FIXED;
    if Y >= RowCount then
      Y := RowCount - 1;
    if Y < GRID_FIXED then
      Y := GRID_FIXED;
    LIntDragPos := GetPosAtCursor(X, Y)
  end;

  if LIntDragPos < 0 then
    LIntDragPos := 0;
  if LIntDragPos > DataSize then
    LIntDragPos := DataSize;
  if IsSelected(LIntDragPos) then
    LIntDragPos := Min(SelStart, SelEnd);
  CheckUnit(LIntDragPos);
  Result := LIntDragPos;
  FShowDrag := True;

  if (LIntMouseY <= TopRow) and (LIntMouseY > GRID_FIXED) then
  begin
    // scroll up
    TopRow := TopRow - 1;
  end
  else if (LIntMouseY >= (TopRow + VisibleRowCount - 1)) and (LIntMouseY <
    Pred(RowCount)) then
  begin
    // scroll down
    TopRow := TopRow + 1;
  end;

  if (LIntMouseX <= LeftCol) and (LIntMouseX > GRID_FIXED) then
  begin
    // scroll left
    LeftCol := LeftCol - 1;
  end
  else if (LIntMouseX >= (LeftCol + VisibleColCount - 1)) and
    (LIntMouseX < GetLastCharCol) then
  begin
    // scroll right
    LeftCol := LeftCol + 1;
  end;

  with GetCursorAtPos(LIntDragPos, FPosInCharField) do
  begin
    if (x = FDropCol) and (y = FDropRow) then
      Exit;
    FDropCol := x;
    FDropRow := y;
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.HideDragCell;
begin
  FShowDrag := False;
  Invalidate;
end;

procedure TCustomTHHexEditor.CombineUndo(const aCount: integer; const sDesc:
  string = '');
begin
  CreateUndo(ufKindCombined, 0, aCount, 0, sDesc);
end;

procedure TCustomTHHexEditor.CombineMove(const AFrom, ATo, ACount: Int64;
  const sDesc: string);
begin
  FUndoStorage.FMovedFrom := AFrom;
  CreateUndo(ufKindCombined, ATo, 2, ACount, sDesc);
end;

function TCustomTHHexEditor.GetMouseOverSelection: boolean;
var
  LPntMouse: TPoint;
begin
  Windows.GetCursorPos(LPntMouse);
  LPntMouse := ScreenToClient(LPntMouse);
  Result := CursorOverSelection(LPntMouse.x, LPntMouse.y);
end;

function TCustomTHHexEditor.CursorOverSelection(const X, Y: integer): boolean;
var
  LIntPos: Int64;
  LBoolInCharField: boolean;
begin
  Result := False;
  if (SelCount = 0) or (DataSize = 0) then
    Exit;

  LBoolInCharField := FPosInCharField;
  with MouseCoord(x, y) do
  begin
    if (x < GRID_FIXED) or (y < GRID_FIXED) then
      Exit;

    LIntPos := GetPosAtCursor(X, Y);
    FPosInCharField := (LBoolInCharField);
    if (LIntPos < 0) or (LIntPos >= DataSize) then
      Exit;
  end;

  Result := IsSelected(LIntPos);
end;

function TCustomTHHexEditor.MouseOverFixed(const X, Y: integer): boolean;
begin
  with MouseCoord(x, y) do
    Result := (x < GRID_FIXED) or (y < GRID_FIXED);
end;

procedure TCustomTHHexEditor.MouseMove(Shift: TShiftState; X, Y: integer);
var
  LptMouse: TPoint;
begin
  LptMouse := Classes.Point(X, Y);
  if Shift = [ssLeft] then
    CheckMouseCoord(X, Y);

  inherited MouseMove(Shift, x, y);
  SelectToEdge(LptMouse);

  // a click may move a bit, it is not dragging yet
  if (Abs(LptMouse.X - FMouseDownAt.X) >= Mouse.DragThreshold) or
    (Abs(LptMouse.Y - FMouseDownAt.Y) >= Mouse.DragThreshold) then
    FMouseUpCanResetSel := False;

  if (Shift = []) and (CursorOverSelection(X, Y) or MouseOverFixed(X, Y)) then
    Cursor := crArrow
  else
    Cursor := crIBeam;
end;

procedure TCustomTHHexEditor.WMTimer(var Msg: TWMTimer);
var
  LptMouse: TPoint;
begin
  // also with the mouse beyond the last row or column
  if not StillSelecting or not GetMouse(LptMouse) or not SelectToEdge(LptMouse) then
    TimedScroll;
end;

{ selecting with the mouse beyond the rows or columns, where the first or last of
  them is visible: above and below up to the start and the end of the data, left
  and right up to the start and the end of the row. False: nothing to do here }
function TCustomTHHexEditor.SelectToEdge(const AMouse: TPoint): Boolean;
var
  LColumns, LRows: TTHCellLayout;
  LIntPos: Int64;
begin
  Result := False;
  if (FGridState <> gsSelecting) or not FIsSelecting or (DataSize = 0) then
    Exit;
  CalcLayout(LColumns, LRows);
  if (AMouse.Y >= LRows.LastFullEnd) and (LRows.LastFull >= RowCount - 1) then
    LIntPos := DataSize
  else if (AMouse.Y < LRows.FixedEnd) and (TopRow <= GRID_FIXED) then
    LIntPos := 0
  else if (AMouse.Y < LRows.FixedEnd) or (AMouse.Y >= LRows.LastFullEnd) then
    Exit
  else
  begin
    LIntPos := (MouseCoord(0, AMouse.Y).Y - GRID_FIXED) * FBytesPerRow;
    if (AMouse.X >= LColumns.LastFullEnd) and (LColumns.LastFull >= ColCount - 1) then
      Inc(LIntPos, FBytesPerRow)
    else if (AMouse.X >= LColumns.FixedEnd) or (LeftCol > GRID_FIXED) then
      Exit;
  end;
  Result := True;
  // the cursor is behind the last selected byte, or on it
  if not InsertMode and (LIntPos > 0) and ((AMouse.X >= LColumns.LastFullEnd) or (LIntPos >= DataSize)) then
    Dec(LIntPos);
  TruncMaxPosition(LIntPos);
  // not scrolled to the cursor: it may be in the row below the mouse
  with GetCursorAtPos(LIntPos, InCharField) do
    if (X <> Col) or (Y <> Row) then
      MoveColRow(X, Y, False, False);
end;

function TCustomTHHexEditor.CheckMouseCoord(var X, Y: integer): TGridCoord;
var
  LRctCell: TRect;
begin
  Result := MouseCoord(X, Y);
  // -1: beside the cells, there is nothing to correct
  if FInsertModeOn and (Result.X >= 0) then
  begin
    // use the following cell if the mouse is over the second half of the cell
    LRctCell := CellRect(Result.X, Result.Y);
    if (LRctCell.Left + (FCharWidth div 2)) <= X then
    begin
      if (Result.X <> GetLastCharCol) and (Result.X <> FBytesPerRowDup + GRID_FIXED - 1) then
      begin
        X := LRctCell.Right + 1;
        Inc(Result.X);
        LRctCell := CellRect(Result.X, Result.Y);
      end;
    end;
    if (Result.X = GetLastCharCol) then
    begin
      if (X - LRctCell.Left) > (FCharWidth div 2) then
      begin
        Y := Y + RowHeight;
        Result.Y := Result.Y + 1;
        Result.X := FBytesPerRowDup + 1 + GRID_FIXED;
        X := CellRect(Result.X, Result.Y - 1).Left;
      end;
    end
    else if Result.X = (FBytesPerRowDup + GRID_FIXED - 1) then
    begin
      if (X - LRctCell.Left) > (FCharWidth div 2) then
      begin
        Y := Y + RowHeight;
        Result.Y := Result.Y + 1;
        Result.X := GRID_FIXED;
        X := CellRect(Result.X, Result.Y - 1).Left;
      end;
    end;
  end;
end;

procedure TCustomTHHexEditor.MouseUp(Button: TMouseButton; Shift: TShiftState;
  X, Y: integer);
begin
  CheckMouseCoord(X, Y);
  inherited MouseUp(Button, Shift, X, Y);
  if FMouseUpCanResetSel then
  begin
    FMouseUpCanResetSel := False;
    ResetSelection(True);
    with MouseCoord(x, y) do
      MoveColRow(x, y, True, True);
  end;
  if FShowDrag then
    HideDragCell;
end;

function PositionAfter(const P, APos, OldCount, NewCount: Int64): Int64;
begin
  if P < APos then
    Result := P
  else if P >= APos + OldCount then
    Result := P + NewCount - OldCount
  else
    Result := Min(P, APos + NewCount);
end;

procedure TCustomTHHexEditor.AdjustBookmarks(const APos, OldCount, NewCount: Int64);
var
  i: Integer;
  P: Int64;
  IsChanged: Boolean;
begin
  IsChanged := False;
  for i := 0 to High(FBookmarks) do
  begin
    P := PositionAfter(FBookmarks[i].mPosition, APos, OldCount, NewCount);
    IsChanged := IsChanged or (P <> FBookmarks[i].mPosition);
    FBookmarks[i].mPosition := P;
  end;
  if IsChanged then
    BookmarkChanged;
end;

function TCustomTHHexEditor.MarkPositions: TTHMarkPositions;
var
  i: Integer;
begin
  for i := 0 to High(Result) do
    Result[i] := FBookmarks[i].mPosition;
end;

function TCustomTHHexEditor.MarksMoved(const AFrom, ATo, ACount: Int64): TTHMarkPositions;
var
  i: Integer;
  P: Int64;
begin
  for i := 0 to High(Result) do
  begin
    P := FBookmarks[i].mPosition;
    if (P >= AFrom) and (P < AFrom + ACount) then
      P := P - AFrom + ATo
    else
    begin
      if P >= AFrom + ACount then
        Dec(P, ACount);
      if P >= ATo then
        Inc(P, ACount);
    end;
    Result[i] := P;
  end;
end;

procedure TCustomTHHexEditor.PlaceMarks(const Positions: TTHMarkPositions);
var
  i: Integer;
begin
  for i := 0 to High(Positions) do
    FBookmarks[i].mPosition := Positions[i];
  BookmarkChanged;
end;

procedure TCustomTHHexEditor.IntSetCaretPos(const X, Y, aCol: integer);
begin
  if Focused then
  begin
    if aCol <> -1 then
    begin
      FPosInCharField := (aCol > (GRID_FIXED + FBytesPerRowDup));
      if FLastPosInCharField <> FPosInCharField then
      begin
        FLastPosInCharField := FPosInCharField;
        Invalidate;
      end;
    end;
    SetCaretPos(X, Y);
  end;
end;

procedure TCustomTHHexEditor.TruncMaxPosition(var DataPos: Int64);
begin
  if DataPos >= DataSize then
  begin
    DataPos := DataSize - 1;
    if InsertMode then
      DataPos := DataSize;
  end;
end;

function TCustomTHHexEditor.GetCurrentValue: integer;
var
  LIntPos: Int64;
begin
  Result := -1;
  LIntPos := GetPosAtCursor(Col, Row);
  if (LIntPos >= DataSize) or (LIntPos < 0) then
    Exit;
  Result := Data[LIntPos]
end;

procedure TCustomTHHexEditor.SetInsertMode(const Value: boolean);
var
  LIntPos: Int64;
begin
  if Value = FInsertModeOn then
    Exit;
  if IsInsertModePossible then
  begin
    FInsertModeOn := Value;
    if (FCaretKind = ckAuto) and Focused then
      CreateCaretGlyph;
    if DataSize < 1 then
      Exit;
    if not FInsertModeOn then
    begin
      if ((DataSize mod FBytesPerRow) = 0) and (DataSize > 0) then
        RowCount := RowCount - 1;
      LIntPos := GetPosAtCursor(Col, Row);
      if LIntPos = DataSize then
        SelStart := DataSize - 1;
    end
    else
    begin
      if ((DataSize mod FBytesPerRow) = 0) and (DataSize > 0) then
        RowCount := RowCount + 1;
    end;
    FModifiedBytes.Size := 0;
    Invalidate;
  end;
end;

function TCustomTHHexEditor.GetModified: boolean;
begin
  Result := FModified and ((DataSize > 0) or GateExists(FileName));
end;

procedure TCustomTHHexEditor.SetSelection(DataPos, StartPos, EndPos:
  Int64);
begin
  FSelEnd := Max(-1, Min(EndPos, DataSize - 1));
  FSelPosition := Max(-1, Min(DataPos, DataSize - 1));
  FSelStart := Max(-1, Min(StartPos, DataSize - 1));
end;

procedure TCustomTHHexEditor.RecalcBytesPerRow;

  function CalcWidths(BPR: integer): integer;
  var
    LIntCnt: integer;
  begin
    Result := 0;
    for LIntCnt := 0 to BPR * 2 do
    begin
      if LIntCnt = Pred(BPR * 2) then
        Inc(Result,FCharWidth * 2)
      else
      begin
        Inc(Result, FCharWidth);
        if ((LIntCnt mod FBytesPerCol) = 1) then
          Inc(Result, FCharWidth);
        if (FBlockSize > 1) and ((LIntCnt mod (FBlockSize * 2)) = 1) then
          Inc(Result, FCharWidth);
      end;
    end;
    if FCharset.Wide then
      LIntCnt := Pred(BPR div 2)
    else
      LIntCnt := Pred(BPR);
    for LIntCnt := 0 to LIntCnt do
    begin
      if (FUsedRulerBytesPerUnit > 1) and ((LIntCnt mod FUsedRulerBytesPerUnit)
        = Pred(FUsedRulerBytesPerUnit)) and (not FCharset.Wide) then
        Inc(Result, (FCharWidth * 3 div 2) + 1)
      else
        Inc(Result, FCharWidth + 1);
      if not FCharset.Wide then
      begin
        if (FBlockSize > 1) and FSepCharBlocks and ((LIntCnt mod FBlockSize) =
          Pred(FBlockSize)) then
          Inc(Result, FCharWidth);
      end
      else
      begin
        if (FBlockSize > 1) and FSepCharBlocks and ((LIntCnt mod (FBlockSize div
          2)) = Pred(FBlockSize div 2)) then
          Inc(Result, FCharWidth);
      end;
    end;
  end;

var
  LIntWidth1, LIntWidth2, LIntBPR: integer;
begin
  FSetAutoBytesPerRow := True;
  try
    try
      LIntWidth1 := ClientWidth - ColWidths[0] - ColWidths[1] -8;
      LIntBPR := 2;
      repeat
        LIntWidth2 := CalcWidths(LIntBPR + 2);
        if LIntWidth2 > LIntWidth1 then
        begin
          BytesPerRow := LIntBPR;
          Break;
        end;
        Inc(LIntBPR,2);
        if LIntBPR >= 256 then
        begin
          BytesPerRow := LIntBPR;
          Break;
        end;
      until False;
    except
    end;
  finally
    FSetAutoBytesPerRow := False;
  end;
end;

procedure TCustomTHHexEditor.SetAutoBytesPerRow(const Value: Boolean);
begin
  if Value <> FAutoBytesPerRow then
  begin
    FAutoBytesPerRow := Value;
    if Value then
      RecalcBytesPerRow;
  end;
end;

procedure TCustomTHHexEditor.Resize;
begin
  if FAutoBytesPerRow then
    RecalcBytesPerRow;
  // there may be no window yet
  if HandleAllocated then
  PostMessage(Handle, CM_INTUPDATECARET, 7, 7);
  inherited;
end;

procedure TCustomTHHexEditor.WrongKey;
begin
  if Assigned(FOnInvalidKey) then
    FOnInvalidKey(self);
end;

procedure TCustomTHHexEditor.WrongUpKey;
begin
  if Assigned(FOnInvalidKeyUD) then
    FOnInvalidKeyUD(self, True);
end;
procedure TCustomTHHexEditor.WrongDownKey;
begin
  if Assigned(FOnInvalidKeyUD) then
    FOnInvalidKeyUD(self, False);
end;

procedure TCustomTHHexEditor.TopLeftChanged;
begin
  CheckSetCaret;
  if Assigned(FOnTopLeftChanged) then
    FOnTopLeftChanged(self);
end;

function TCustomTHHexEditor.GetOffsetString(const Position: Int64): string;
begin
  Result := '';
  if Assigned(FOnGetOffsetText) and (not FOffsetHandler) then
  begin
    FOffsetHandler := True;
    try
      FIsMaxOffset := False;
      FOnGetOffsetText(self, Position, Result)
    finally
      FOffsetHandler := False;
    end;
  end
  else
  begin
    with FOffsetFormat do
    begin
      if Format <> '' then
      begin
        if (MinWidth <> 0) or (Position <> 0) then
        begin
          if FHexLowercase then
            Result := LowerCase(IntToRadixLen64(Position div _BytesPerUnit, Radix,
              MinWidth))
          else
            Result := Uppercase(IntToRadixLen64(Position div _BytesPerUnit, Radix,
              MinWidth));
        end;
        Result := Prefix + Result + Suffix;
      end;
    end;
  end;
end;

function TCustomTHHexEditor.RowHeight: integer;
begin
  Result := DefaultRowHeight;
end;

function TCustomTHHexEditor.GetBookmark(Index: byte): TTHBookMark;
begin
  if Index > 9 then
    raise ETHHexEditor.Create(ERR_INVALID_BOOKMARK);

  Result := FBookmarks[Index];
end;

procedure TCustomTHHexEditor.SetBookmark(Index: byte; const Value:
  TTHBookMark);
begin
  SetBookmarkVals(Index, Value.mPosition, Value.mInCharField);
end;

procedure TCustomTHHexEditor.SetBookmarkVals(const Index: byte; const Position:
  Int64; const InCharField: boolean);
begin
  if Index > 9 then
    raise ETHHexEditor.Create(ERR_INVALID_BOOKMARK);

  if (FBookmarks[Index].mPosition <> Position) or
    (FBookmarks[Index].mInCharField <> InCharField) then
  begin
    FBookmarks[Index].mPosition := Position;
    FBookmarks[Index].mInCharField := InCharField;
    Invalidate;
  end
  else
  begin
    FBookmarks[Index].mPosition := -1;
    FBookmarks[Index].mInCharField := InCharField;
    Invalidate;
  end;
  BookmarkChanged;
end;

type
  TestColor = TColor;

{ the lines of the 3d gutter; in the dark theme one thin line }
function GutterShadow: TColor;
begin
  Result := THTheme.GutterShadow;
end;

function GutterHighlight: TColor;
begin
  Result := THTheme.GutterHighlight;
end;

procedure TCustomTHHexEditor.Paint;
type
  TKindOfCell = (kocData, kocRuler, kocOffset, kocEmpty);
var
  LColumns, LRows: TTHCellLayout;
  LIntCurCol: longint;
  LIntCurRow: Int64;
  LRctWhere: TRect;
  LBoolOddCol: boolean;
  LBoolChanged: boolean;
  LIntDataPos, LIntDataSize: Int64;
  LWStrOutput: WideString;
  LColTextColor, LColTextBackColor, LColBackColor: TColor;
  LIntPenWidthSave: integer;
  LrecSize: TSize;
  LBold: boolean;
  LFollows: boolean;
  LStyle: TFontStyles;
  LBoolFocused: boolean;
  LRect2: TRect;
  LIntLastCol: integer;

  // get the width of a wide text
  function GetTextWidthW: Integer;
  begin
    GetTextExtentPoint32W(Canvas.Handle, PWideChar(LWStrOutput),
      Length(LWStrOutput), LrecSize);
    Result := LRecSize.cx;
  end;

  // render an offset/ruler/fixed cell
  procedure _TextOut;
  begin
    with Canvas, LRctWhere do
    begin
      Brush.Color := TestColor(LColBackColor);
      Font.Color := LColTextColor;
      SetBKColor(Handle, ColorToRGB(TestColor(LColTextBackColor)));
      LRect2 := LRctWhere;
      LRect2.Right := Left + FCharWidth;
        FillRect(LRctWhere);
        if LIntCurCol = 0 then
          ExtTextOutW(Handle, Right - GetTextWidthW - 4, Top,
            ETO_CLIPPED or ETO_OPAQUE, @LRctWhere, PWideChar(LWStrOutput),
            Length(LWStrOutput), nil)
        else
          ExtTextOutW(Handle, Left, Top,
            ETO_CLIPPED or ETO_OPAQUE, @LRect2, PWideChar(LWStrOutput),
            Length(LWStrOutput), nil);
    end;
  end;

  // render a data cell
  procedure _TextOutData;
  begin
    with Canvas, LRctWhere do
    begin
      Brush.Color := TestColor(LColBackColor);
      Font.Color := LColTextColor;
      SetBKColor(Handle, ColorToRGB(TestColor(LColTextBackColor)));
      LRect2 := LRctWhere;
      LRect2.Right := Left + FCharWidth;
        FillRect(LRctWhere);
        SetTextAlign(Handle, TA_LEFT or TA_BASELINE);
        ExtTextOutW(Handle, Left, Top + FTextAscent,
          ETO_CLIPPED or ETO_OPAQUE, @LRect2, PWideChar(LWStrOutput),
          Length(LWStrOutput), nil);
        SetTextAlign(Handle, TA_LEFT or TA_TOP);
      Font.Style := LStyle;
      if FShowDrag and (LIntCurCol = FDropCol) and (LIntCurRow = FDropRow) then
      begin
        LIntPenWidthSave := Pen.Width;
        try
          Pen.Width := 2;
          Pen.Color := LColTextColor;
          MoveTo(Left + 1, Top + 1);
          LineTo(Left + 1, Bottom - 1)
        finally
          Pen.Width := LIntPenWidthSave;
        end;
      end
    end;
  end;

  // draw an offset cell
  procedure DrawOffsetCell;
  var
    LIntLoop: integer;
  begin
    if (LIntCurRow = Row) then
    begin
      LColBackColor := FColors.CurrentOffsetBackground;
      LColTextColor := FColors.CurrentOffset;
    end
    else
    begin
      LColBackColor := FColors.OffsetBackground;
      LColTextColor := Colors.Offset;
    end;
    LColTextBackColor := LColBackColor;

    (* output the text *)
    LWStrOutput := GetOffsetString((LIntCurRow - GRID_FIXED) * FBytesPerRow);
    _TextOut;

    (* check for a bookmark *)
    for LIntLoop := 0 to 9 do
      with FBookmarks[lIntLoop] do
        if (mPosition > -1) and ((mPosition div FBytesPerRow) = (LIntCurRow -
          GRID_FIXED)) then
          with LRctWhere do
            if FHasCustomBMP then
              FBookmarkImageList.Draw(Canvas, Left + 3, ((Bottom - Top - 10) div 2)
                + Top, lIntLoop + (10 * integer(mInCharField)))
            else
              DrawQuickMark(LRctWhere, lIntLoop, mInCharField);
  end;

  // draw a ruler cell
  procedure DrawRulerCell;
  begin
    if LIntCurCol <> (GRID_FIXED + FBytesPerRowDup) then
    begin
      if LIntCurCol > (GRID_FIXED + FBytesPerRowDup) then
      begin
        LIntDataPos := (LIntCurCol - (GRID_FIXED + FBytesPerRowDup + 1));
        LWStrOutput := FRulerCharString[LIntDataPos + 1];
      end
      else
        LWStrOutput := FRulerString[LIntCurCol - GRID_FIXED + 1];
    end
    else
      LWStrOutput := '  ';
    LColBackColor := FColors.OffsetBackground;
    if Col = LIntCurCol then
    begin
      LColTextBackColor := FColors.CurrentOffsetBackground;
      LColTextColor := FColors.CurrentOffset;
    end
    else
    begin
      LColTextBackColor := FColors.OffsetBackground;
      LColTextColor := FColors.Offset;
    end;
    _TextOut;
  end;

  // draw a hex/char cell
  procedure DrawDataCell(const bIsCharCell, bIsCurrentField: boolean);
  begin
    LIntDataPos := GetPosAtCursor(LIntCurCol, LIntCurRow);
    FDrawDataPosition := LIntDataPos;
    FDrawDataPositionIsHex := not FPosInCharField;

    // set the color
    if bIsCurrentField and (LIntCurCol < LIntLastCol) and
      (LIntCurCol <> FIntLastHexCol) then
      LColBackColor := FColors.FActiveFieldBackground
    else
      LColBackColor := FColors.FBackground;

    // do not paint if there is no data (an empty file has no position: -1)
    if (LIntDataPos >= 0) and (LIntDataPos < LIntDataSize) then
    begin
      LFollows := False;
      if not bIsCharCell then
      begin // hex field
        if ((LIntCurCol - GRID_FIXED) mod 2) = FSwapNibbles then
          LWStrOutput := FHexChars[Data[LIntDataPos] shr 4]
        else
          LWStrOutput := FHexChars[Data[LIntDataPos] and 15]
      end
      else
      begin
        LWStrOutput := CellText(LIntDataPos, LFollows);
      end;

      // test whether the byte has changed
      LBoolChanged := (HasChanged(LIntDataPos)) or ((FCharset.Wide and
        bIsCharCell) and HasChanged(LIntDataPos + 1));
      LBoolOddCol := (((LIntCurCol - GRID_FIXED) div FBytesPerCol) mod 2) = 0;

      if LBoolChanged then
      begin
        LColTextColor := FColors.FChangedText;
        LColTextBackColor := FColors.FChangedBackground;
      end
      else
      begin
        if bIsCurrentField then
          LColTextBackColor := FColors.FActiveFieldBackground
        else
          LColTextBackColor := FColors.FBackground;

        if not FPosInCharField then
        begin
          if LBoolOddCol then
            LColTextColor := Colors.FOddColumn
          else
            LColTextColor := Colors.FEvenColumn;
        end
        else
          LColTextColor := Font.Color;
      end;

      if Assigned(FOnGetColor) then
      begin
        LBold := False;
        FOnGetColor(self, LColTextColor, LColTextBackColor, LBold);
        if LBold then
          Canvas.Font.Style := Canvas.Font.Style + [fsBold];
        if (LIntCurCol < LIntLastCol) and (LIntCurCol <> FIntLastHexCol) then
          LColBackColor := LColTextBackColor;
      end;
      if (FSelPosition <> -1) and IsSelected(LIntDataPos) then
      begin
        if (not FHideSelection) or LBoolFocused then
        begin
          if (LIntCurCol < LIntLastCol) and (LIntCurCol <> FIntLastHexCol)
            and (LIntDataPos <> Max(FSelStart, FSelEnd)) then
            LColBackColor := Invert(LColBackColor);
          LColTextBackColor := Invert(LColTextBackColor);
          LColTextColor := Invert(LColTextColor);

          if FGraySelOnLostFocus and (not LBoolFocused) then
          begin
            LColTextBackColor := FadeToGray(LColTextBackColor);
            LColTextColor := FadeToGray(LColTextColor);
          end;
        end;
      end;

      if LFollows then
        LColTextColor := PaleColor(LColTextColor, LColTextBackColor);
      _TextOutData
    end
    else
    begin
      // a cell behind the data: in the background colour, else the window
      // colour of the grid shows (white in the dark design)
      Canvas.Brush.Color := TestColor(LColBackColor);
      Canvas.FillRect(LRctWhere);
    end;

    // focus frame on the other side
    if LBoolFocused then
    begin
      if not FPosInCharField then
      begin
        if (LIntCurRow = Row) then
        begin
          if not FCharset.Wide then
          begin
            if GetOtherFieldColCheck(Col) = (LIntCurCol - 1) then
              with LRctWhere do
                if FFocusFrame then
                  Canvas.DrawFocusRect(Rect(
                    CellRect(LIntCurCol-1, LIntCurRow).Left,
                    Top, Left + FCharWidth, Bottom - 1))
                else
                begin
                  Canvas.Pen.Color := FColors.CursorFrame;
                  Canvas.Brush.Style := bsClear;
                  Canvas.Rectangle(CellRect(LIntCurCol-1, LIntCurRow).Left, Top,
                    Left + FCharWidth, Bottom - 1);
                end;
          end
          else if GetOtherFieldColCheck(Col) = (LIntCurCol - 3) then
            with LRctWhere do
              if FFocusFrame then
                Canvas.DrawFocusRect(Rect(
                  CellRect(LIntCurCol-3, LIntCurRow).Left, Top,
                  Left + FCharWidth, Bottom - 1))
              else
              begin
                Canvas.Pen.Color := FColors.CursorFrame;
                Canvas.Brush.Style := bsClear;
                Canvas.Rectangle(CellRect(LIntCurCol-3, LIntCurRow).Left, Top,
                  Left + FCharWidth, Bottom - 1);
              end;
        end;
      end
      else
      begin
        if (LIntCurRow = Row) and (GetOtherFieldColCheck(Col) = LIntCurCol) then
        begin
          with LRctWhere do
            if FFocusFrame then
              Canvas.DrawFocusRect(Rect(Left, Top, Left + FCharWidth, Bottom -
                1))
            else
            begin
              Canvas.Pen.Color := FColors.CursorFrame;
              Canvas.Brush.Style := bsClear;
              Canvas.Rectangle(Left, Top, Left + FCharWidth, Bottom - 1);
            end;
        end;
      end;
    end
    else
    begin
      // possibly draw a mark at the current position when not focused
      if FShowPositionIfNotFocused and (LIntCurRow = Row) and (Col = LIntCurCol)
        then
      begin
        with LRctWhere do
          if FFocusFrame then
            Canvas.DrawFocusRect(Rect(Left, Top, Left + FCharWidth, Bottom - 1))
          else
          begin
            Canvas.Pen.Color := FColors.NonFocusCursorFrame;
            Canvas.Brush.Style := bsClear;
            Canvas.Rectangle(Left, Top, Left + FCharWidth, Bottom - 1);
          end;
      end;
    end;

    if FDrawGridLines and (LIntCurCol = LIntLastCol) then
      with Canvas, LRctWhere do
      begin
        Pen.Color := FColors.FGrid;
        MoveTo(Right - 1, Top);
        LineTo(Right - 1, Bottom - 1);
      end;

  end;

  // the cell LIntCurCol/LIntCurRow in LRctWhere
  procedure DrawOneCell(AKind: TKindOfCell);
  begin
    case AKind of
      kocData:
        begin
          if LIntCurCol < (GRID_FIXED + FBytesPerRowDup) then
            DrawDataCell(False, not FLastPosInCharField)
          else if LIntCurCol > (GRID_FIXED + FBytesPerRowDup) then
            DrawDataCell(True, FLastPosInCharField)
          else
          begin
            // the gap between hex and char field: in the background
            // colour, not the window's (white in the dark theme)
            Canvas.Brush.Color := TestColor(FColors.Background);
            Canvas.FillRect(LRctWhere);
          end;
          if (LIntCurCol = GRID_FIXED + FBytesPerRowDup) and FDrawGridLines then
            with Canvas do
            begin
              Pen.Color := FColors.FGrid;
              MoveTo(LRctWhere.Left, LRctWhere.Top);
              LineTo(LRctWhere.Left, LRctWhere.Bottom - 1);
            end;

          if FDrawGridLines then
            with Canvas do
            begin
              Pen.Color := FColors.FGrid;
              MoveTo(LRctWhere.Left, LRctWhere.Bottom - 1);
              LineTo(LRctWhere.Right, LRctWhere.Bottom - 1);
            end;
        end;
      kocEmpty:
        begin
          FDrawDataPosition := -1;
          LColTextBackColor := FColors.OffsetBackground;
          LColTextColor := FColors.Offset;
          LWStrOutput := '';
          _TextOut;
        end;
      kocRuler:
        begin
          FDrawDataPosition := -1;
          DrawRulerCell;
        end;
      kocOffset:
        begin
          FDrawDataPosition := -1;
          if LIntCurCol = 1 then
          begin
            // the gap before the hex field, like the gap above
            Canvas.Brush.Color := TestColor(FColors.Background);
            Canvas.FillRect(LRctWhere);
            if FDrawGridLines then
              with Canvas do
              begin
                Pen.Color := FColors.FGrid;
                MoveTo(LRctWhere.Left, LRctWhere.Bottom - 1);
                LineTo(LRctWhere.Right, LRctWhere.Bottom - 1);
              end;
          end
          else
            DrawOffsetCell;
        end;
    end;
  end;

  // the visible cells of one part of the window, the first one at ALeft/ATop
  procedure DrawCells(AKind: TKindOfCell; AFirstCol, ALastCol, ALeft: Integer;
    AFirstRow, ALastRow: Int64; ATop: Integer);
  var
    LX, LY, LWidth, LHeight: Integer;
  begin
    LY := ATop;
    LIntCurRow := AFirstRow;
    while (LIntCurRow <= ALastRow) and (LY < LRows.AreaEnd) do
    begin
      LHeight := RowHeights[LIntCurRow];
      LX := ALeft;
      LIntCurCol := AFirstCol;
      while (LIntCurCol <= ALastCol) and (LX < LColumns.AreaEnd) do
      begin
        LWidth := ColWidths[LIntCurCol];
        if LWidth > 0 then
        begin
          LRctWhere := Rect(LX, LY, LX + LWidth, LY + LHeight);
          DrawOneCell(AKind);
          Inc(LX, LWidth);
        end;
        Inc(LIntCurCol);
      end;
      Inc(LY, LHeight);
      Inc(LIntCurRow);
    end;
  end;

var
  LIntTop: integer;
begin
  LStyle := Canvas.Font.Style;
  try
  CalcLayout(LColumns, LRows);
  LBoolFocused := Focused;
  LIntDataSize := DataSize;
  LIntLastCol := GetLastCharCol;
  if FShowRuler then
  begin
    DrawCells(kocEmpty, 0, FixedCols - 1, 0, 0, FixedRows - 1, 0);
    DrawCells(kocRuler, LeftCol, LIntLastCol, LColumns.FixedEnd, 0, FixedRows - 1, 0);
  end;
  DrawCells(kocOffset, 0, FixedCols - 1, 0, TopRow, RowCount - 1, LRows.FixedEnd);
  DrawCells(kocData, LeftCol, LIntLastCol, LColumns.FixedEnd, TopRow, RowCount - 1, LRows.FixedEnd);

  // paint unoccupied space on the right
  if LColumns.CellsEnd < LColumns.AreaEnd then
  begin
    Canvas.Brush.Color := TestColor(Color);
    Canvas.FillRect(Rect(LColumns.CellsEnd, 0, LColumns.AreaEnd,
      LRows.CellsEnd));

    // fixed (ruler)
    Canvas.Brush.Color := TestColor(FColors.OffsetBackground);
    Canvas.FillRect(Rect(LColumns.CellsEnd, 0, LColumns.AreaEnd, RowHeights[0]
      + RowHeights[1]));
  end;

  // paint unoccupied space on bottom
  if LRows.CellsEnd < LRows.AreaEnd then
  begin
    // hex + chars, from the column of the bevel on: without the 3d gutter
    // nothing else paints it
    Canvas.Brush.Color := TestColor(Color);
    Canvas.FillRect(Rect(ColWidths[0], LRows.CellsEnd, LColumns.AreaEnd,
      LRows.AreaEnd));

    // fixed (position gutter)
    Canvas.Brush.Color := TestColor(FColors.OffsetBackground);
    Canvas.FillRect(Rect(0, LRows.CellsEnd, ColWidths[0],
      LRows.AreaEnd));
  end;

  LIntTop := RowHeights[0] + RowHeights[1];

  // draw bevel on the right of the offset gutter
  if (ColWidths[0] <> 0) then
  begin
    if FDrawGutter3D then
    begin
      Canvas.MoveTo(ColWidths[0], LIntTop);
      Canvas.Pen.Color := TestColor(GutterShadow);
      Canvas.LineTo(ColWidths[0], LRows.AreaEnd);
      Canvas.MoveTo(ColWidths[0] - 1, LIntTop);
      Canvas.Pen.Color := TestColor(GutterHighlight);
      Canvas.LineTo(ColWidths[0] - 1, LRows.AreaEnd);
    end
    else if FDrawGridLines then
    begin
      Canvas.MoveTo(ColWidths[0] - 1, LIntTop);
      Canvas.Pen.Color := TestColor(FColors.Grid);
      Canvas.LineTo(ColWidths[0] - 1, LRows.AreaEnd);
    end;
  end;

  if (FShowRuler) then
  begin
    if FDrawGutter3D then
    begin
      Canvas.MoveTo(ColWidths[0] - 1, LIntTop - 1);
      Canvas.Pen.Color := TestColor(GutterShadow);
      Canvas.LineTo(LColumns.AreaEnd, LIntTop - 1);
      Canvas.MoveTo(ColWidths[0] - 1, LIntTop - 2);
      Canvas.Pen.Color := TestColor(GutterHighlight);
      Canvas.LineTo(LColumns.AreaEnd, LIntTop - 2);
    end
    else if FDrawGridLines then
    begin
      Canvas.MoveTo(ColWidths[0] - 1, LIntTop - 1);
      Canvas.Pen.Color := TestColor(FColors.Grid);
      Canvas.LineTo(LColumns.AreaEnd, LIntTop - 1);
    end;
  end;
  finally
    Canvas.Font.Style := LStyle;
  end;
end;

procedure TCustomTHHexEditor.SetSelectionAsHex(const s: string);
var
  LStrData: string;
  LIntAmount: Int64;
begin
  if s <> '' then
  begin
    SetLength(LStrData, Length(s));
    ConvertHexToBin(@s[1], @LStrData[1], Length(s), SwapNibbles, LIntAmount);
    SetLength(LStrData, LIntAmount);
    SetSelectionAsText(LStrData);
  end;
end;

function TCustomTHHexEditor.GetSelectionAsText: string;
begin
  if (DataSize < 1) or (SelCount < 1) then
    Result := ''
  else
  begin
    SetLength(Result, SelCount);
    FDataStorage.ReadBufferAt(Result[1], Min(SelStart, SelEnd), SelCount);
  end;
end;

procedure TCustomTHHexEditor.SetSelectionAsText(const s: string);
begin
  if s <> '' then
    ReplaceSelection(@s[1], Length(s));
end;

procedure TCustomTHHexEditor.SetDrawGridLines(const Value: boolean);
begin
  if Value <> FDrawGridLines then
  begin
    FDrawGridLines := Value;
    Invalidate;
  end;
end;

function TCustomTHHexEditor.UndoBeginUpdate: integer;
begin
  Result := FUndoStorage.BeginUpdate;
end;

function TCustomTHHexEditor.UndoEndUpdate: integer;
begin
  Result := FUndoStorage.EndUpdate;
end;

function TCustomTHHexEditor.Undo: boolean;
begin
  Result := FUndoStorage.Undo;
end;

function TCustomTHHexEditor.Redo: boolean;
begin
  Result := FUndoStorage.Redo;
end;

procedure TCustomTHHexEditor.SetGutterWidth(const Value: integer);
begin
  if FGutterWidth <> Value then
  begin
    FGutterWidth := Value;
    SetOffsetDisplayWidth;
    Invalidate;
  end;
end;

{ a quick mark in the offset column, as a breakpoint: a filled accent circle
  with the number for the hex field, a ring for the char field }
procedure TCustomTHHexEditor.DrawQuickMark(const ARect: TRect; Index: Integer;
  InCharField: Boolean);
var
  LIntD, LIntX, LIntY: Integer;
  LColBack: TColor;
  LStr: string;
  LFont: TFont;
begin
  LIntD := ARect.Bottom - ARect.Top - 4;
  if LIntD > 14 then
    LIntD := 14;
  if LIntD < 8 then
    Exit;
  LColBack := Canvas.Brush.Color;
  LIntX := ARect.Left + 3;
  LIntY := ARect.Top + (ARect.Bottom - ARect.Top - LIntD) div 2;
  if InCharField then
    DrawSmoothCircle(Canvas, LIntX, LIntY, LIntD, THTheme.AccFill, LColBack, 2)
  else
    DrawSmoothCircle(Canvas, LIntX, LIntY, LIntD, THTheme.AccFill, LColBack);
  LStr := IntToStr(Index);
  LFont := TFont.Create;
  try
    LFont.Assign(Canvas.Font);
    Canvas.Font.Name := 'Segoe UI';
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Height := -(LIntD - 3);
    if InCharField then
      Canvas.Font.Color := THTheme.AccFill
    else
      Canvas.Font.Color := THTheme.AccText;
    SetBkMode(Canvas.Handle, TRANSPARENT);
    Canvas.Brush.Style := bsClear;
    Canvas.TextOut(LIntX + (LIntD - Canvas.TextWidth(LStr) + 1) div 2,
      LIntY + (LIntD - Canvas.TextHeight(LStr)) div 2, LStr);
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := LColBack;
    Canvas.Font.Assign(LFont);
  finally
    LFont.Free;
  end;
end;

procedure TCustomTHHexEditor.BookmarkBitmapChanged(Sender: TObject);
var
  LBmp: TBitmap;
  LIntLoop: Integer;
  LColMask: TColor;
begin
  // the strip holds 20 images of 10 x 10 (0..9 in the hex field, 0..9 in the
  // char field). it is cut here: the lcl would scale a wide bitmap into one image
  FBookmarkImageList.Clear;
  if (FBookmarkBitmap.Width < 10) or (FBookmarkBitmap.Height < 10) then
    Exit;
  LColMask := FBookmarkBitmap.Canvas.Pixels[0, 0];
  LBmp := TBitmap.Create;
  try
    LBmp.SetSize(10, 10);
    for LIntLoop := 0 to Pred(FBookmarkBitmap.Width div 10) do
    begin
      LBmp.Canvas.CopyRect(Rect(0, 0, 10, 10), FBookmarkBitmap.Canvas,
        Rect(LIntLoop * 10, 0, LIntLoop * 10 + 10, 10));
      FBookmarkImageList.AddMasked(LBmp, LColMask);
    end;
  finally
    LBmp.Free;
  end;
  if HandleAllocated then
    Invalidate;
end;

procedure TCustomTHHexEditor.SetBookmarkBitmap(const Value: TBitmap);
begin
  if Value = nil then
    FBookmarkBitmap.LoadFromResourceName(HINSTANCE, 'BOOKMARKICONS')
  else
  begin
    if (Value.Width <> 200) or (Value.Height <> 10) then
      raise ETHHexEditor.Create(ERR_INVALID_BOOKMARKBMP);
    FBookmarkBitmap.Assign(Value);
  end;
  FHasCustomBMP := Value <> nil;
end;

procedure TCustomTHHexEditor.SelectAll;
var
  LgrcPosition: TGridCoord;
begin
  if DataSize > 0 then
  begin
    // set the position to the end
    if (not InsertMode) then
      LgrcPosition := GetCursorAtPos(DataSize - 1, InCharField)
    else
      LgrcPosition := GetCursorAtPos(DataSize, InCharField);
    MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);

    // select all
    NewSelection(0, Pred(DataSize));
  end;
end;

procedure TCustomTHHexEditor.FreeStorage(FreeUndo: boolean = False);
begin
  if not FreeUndo then
    FDataStorage.Size := 0
  else
    FUndoStorage.Size := 0;
end;

procedure TCustomTHHexEditor.OldCursor;
begin
  if Length(FCursorList) > 0 then
  begin
    Cursor := FCursorList[Pred(Length(FCursorList))];
    SetLength(FCursorList, PRed(Length(FCursorList)));
  end;
end;

procedure TCustomTHHexEditor.WaitCursor;
begin
  SetLength(FCursorList, Succ(Length(FCursorList)));
  FCursorList[Pred(Length(FCursorList))] := Cursor;
  Cursor := crHourGlass;
end;

function TCustomTHHexEditor.HasCustomBookmarkBitmap: boolean;
begin
  Result := FHasCustomBMP;
end;

procedure TCustomTHHexEditor.PrepareOverwriteDiskFile;
begin
  if FIsFileReadonly then
    raise EFOpenError.CreateFmt(ERR_FILE_READONLY, [FileName]);
end;

procedure TCustomTHHexEditor.Changed;
begin
  if Assigned(FOnChange) then
    FOnChange(self);
  SelectionChanged;
end;

procedure TCustomTHHexEditor.SetDrawGutter3D(const Value: boolean);
begin
  if FDrawGutter3D <> Value then
  begin
    FDrawGutter3D := Value;
    Repaint;
  end;
end;

procedure TCustomTHHexEditor.SetShowRuler(const Value: boolean);
begin
  if (FShowRuler <> Value) or (csLoading in ComponentState) then
  begin
    FShowRuler := Value;
    AdjustMetrics;
  end;
end;

function TCustomTHHexEditor.DisplayEnd: Int64;
begin
  if DataSize < 1 then
    Result := -1
  else
    Result := Min((DataSize - 1), (DisplayStart - 1) + (VisibleRowCount *
      BytesPerRow));
end;

function TCustomTHHexEditor.DisplayStart: Int64;
begin
  if DataSize < 1 then
    Result := -1
  else
    Result := GetPosAtCursor(GRID_FIXED, TopRow);
end;

function TCustomTHHexEditor.GetTopPosition: Int64;
begin
  Result := Int64(TopRow - GRID_FIXED) * FBytesPerRow;
end;

procedure TCustomTHHexEditor.SetTopPosition(const Value: Int64);
begin
  TopRow := Max(GRID_FIXED, Min(RowCount - VisibleRowCount, GetRow(Max(0, Value))));
end;

procedure TCustomTHHexEditor.SetBytesPerUnit(const Value: integer);
begin
  if FBytesPerUnit <> Value then
  begin
    if FCharset.Wide and (Value <> 2) then
      raise ETHHexEditor.Create(ERR_INVALID_BPU_U);
    if not (Value in [1, 2, 4, 8]) then
      raise ETHHexEditor.CreateFmt(ERR_INVALID_BPU, [Value]);
    FBytesPerUnit := Value;
    if FRulerBytesPerUnit = -1 then
      FUsedRulerBytesPerUnit := Value;
    with FOffsetFormat do
      if offBytesPerUnit in Flags then
        _BytesPerUnit := FUsedRulerBytesPerUnit;
    AdjustMetrics;
    SetRulerString;
    if (SelCount mod FBytesPerUnit) <> 0 then
      ResetSelection(False);
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetRulerString;
var
  intLoop, intLen: Integer;
  sLoop: string;
begin
  FRulerString := '';
  intLen := 2 * FUsedRulerBytesPerUnit;
  for intLoop := 0 to Pred(FBytesPerRow div FUsedRulerBytesPerUnit) do
  begin
    sLoop := IntToRadixLen(intLoop, FRulerNumberBase, intLen);
    if Length(sLoop) > intLen then
      Delete(sLoop, 1, Length(sLoop) - intLen);
    FRulerString := FRulerString + sLoop;
  end;
  // the rest of the row that is not a whole unit stays empty
  FRulerString := FRulerString + StringOfChar(' ', FBytesPerRowDup - Length(FRulerString));
  if FHexLowerCase then
    FRulerString := LowerCase(FRulerString)
  else
    FRulerString := UpperCase(FRulerString);
  FRulerCharString := '';
  if FCharset.Wide then
    intLen := FUsedRulerBytesPerUnit div 2
  else
    intLen := FUsedRulerBytesPerUnit;
  for intLoop := 0 to Pred(FBytesPerRow div FUsedRulerBytesPerUnit) do
  begin
    sLoop := IntToRadix(intLoop, FRulerNumberBase);
    if Length(sLoop) > intLen then
      Delete(sLoop, 1, Length(sLoop) - intLen)
    else
      while Length(sLoop) < intLen do
        sLoop := ' ' + sLoop;
    FRulerCharString := FRulerCharString + sLoop;
  end;
  intLen := FBytesPerRow;
  if FCharset.Wide then
    intLen := intLen div 2;
  FRulerCharString := FRulerCharString + StringOfChar(' ', intLen - Length(FRulerCharString));
  if FHexLowerCase then
    FRulerCharString := LowerCase(FRulerCharString)
  else
    FRulerCharString := UpperCase(FRulerCharString);
end;

procedure TCustomTHHexEditor.CheckSelectUnit(var AStart, AEnd: Int64);
begin
  // assure that the selection covers a whole unit
  if AStart <= AEnd then
  begin
    CheckUnit(AStart);
    CheckUnit(AEnd);
    Inc(AEnd, FBytesPerUnit - 1);
    if (AEnd >= DataSize) then
      AEnd := Pred(DataSize);
  end
  else
  begin
    CheckUnit(AEnd);
    CheckUnit(AStart);
    Inc(AStart, FBytesPerUnit - 1);
    if (AStart >= DataSize) then
      AStart := Pred(DataSize);
  end;
end;

// make sure the value is a multiple of FBytesPerUnit

procedure TCustomTHHexEditor.CheckUnit(var AValue: Int64);
begin
  AValue := AValue div FBytesPerUnit * FBytesPerUnit;
end;

procedure TCustomTHHexEditor.SelectionChanged;
begin
  if not (csLoading in ComponentState) then
  begin
    Inc(FSelectionChangedCount);
    if FSelectionChangedCount = 1 then
      PostMessage(Handle, CM_SELECTIONCHANGED, 0, 0);
  end;
end;

procedure TCustomTHHexEditor.SyncView(Source: TCustomTHHexEditor;
  SyncOffset: Int64 = 0);
var
  curPos, SelS, SelE: Int64;
  coord: TGridCoord;
begin
  if FIsViewSyncing or Source.FIsViewSyncing then
    Exit;
  FIsViewSyncing := True;
  try
    if (Source.BytesPerRow = BytesPerRow) and (Source.BytesPerColumn =
      BytesPerColumn) and (Source.BytesPerUnit = BytesPerUnit) and
      (Source.GetCursorPos < DataSize) and (SyncOffset = 0) then
    begin
      TopRow := Source.TopRow;
      LeftCol := Source.LeftCol;
      MoveColRow(Source.Col, Source.Row, True, False);
    end
    else
    begin
      // get the current view
      curPos := Source.GetCursorPos;
      coord := Source.GetCursorAtPos(curPos, Source.InCharField);
      with Source.CellRect(coord.X, coord.Y) do
        if Left + Bottom = 0 then
        begin
          curPos := Source.GetPositionAtCursor(Source.LeftCol, Source.TopRow) +
            SyncOffset;
          if curPos >= DataSize then
            curPos := Pred(DataSize);
          if curPos < 0 then
            curPos := 0;
          coord := GetCursorAtPos(curPos, Source.InCharField);
          LeftCol := Source.LeftCol;
          TopRow := coord.Y;
          Col := coord.X;
        end
        else
        begin
          // use this value if visible, left/top otherwise (when wheeling or scrolling)
          curPos := curPos + SyncOffset;
          if curPos >= DataSize then
            curPos := Pred(DataSize);
          if curPos < 0 then
            curPos := 0;
          coord := GetCursorAtPos(curPos, Source.InCharField);
          LeftCol := Source.LeftCol;
          MoveColRow(coord.X, coord.Y, True, True);
        end;
    end;
    if (Source.SelCount = 0) then
    begin
      if (SelCount <> 0) then
        ResetSelection(True)
    end
    else
    begin
      SelS := Source.FSelStart + SyncOffset;
      SelE := Source.FSelEnd + SyncOffset;
      if SelE >= DataSize then
        SelE := DataSize - 1;
      if SelS >= DataSize then
        SelS := DataSize - 1;
      if SelE < 0 then
        SelE := 0;
      if SelS < 0 then
        SelS := 0;
      NewSelection(SelS, SelE);
    end;
  finally
    FIsViewSyncing := False;
  end;
end;

procedure TCustomTHHexEditor.CMSelectionChanged(var Msg: TMessage);
begin
  AccChanged(Self, EVENT_OBJECT_VALUECHANGE);
  if (FSelectionChangedCount <> 0) and Assigned(FOnSelectionChanged) then
  try
    FOnSelectionChanged(self);
  finally
    FSelectionChangedCount := 0;
  end;
end;

procedure TCustomTHHexEditor.SetRulerBytesPerUnit(const Value: integer);
begin
  if FRulerBytesPerUnit <> Value then
  begin
    if (not (Value in [1, 2, 4, 8])) and (Value <> -1) then
      raise ETHHexEditor.CreateFmt(ERR_INVALID_RBPU, [Value]);
    FRulerBytesPerUnit := Value;
    if Value = -1 then
      FUsedRulerBytesPerUnit := FBytesPerUnit
    else
      FUsedRulerBytesPerUnit := Value;
    with FOffsetFormat do
      if offBytesPerUnit in Flags then
        _BytesPerUnit := FUsedRulerBytesPerUnit;
    AdjustMetrics;
    SetRulerString;
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetShowPositionIfNotFocused(const Value: Boolean);
begin
  if FShowPositionIfNotFocused <> Value then
  begin
    FShowPositionIfNotFocused := Value;
    Invalidate;
  end;
end;

function TCustomTHHexEditor.GetDataAt(Index: Int64): Byte;
begin
{$R-}
  Result := GetFastPointer(Index,1)^;
end;

procedure TCustomTHHexEditor.SetDataAt(Index: Int64; const Value: Byte);
var
  P: PByte;
begin
  P := GetFastPointer(Index, 1);
  BeforeChange;
  P^ := Value;
  Changed;
end;

procedure TCustomTHHexEditor.ReadBuffer(var Buffer; const Index, Count:
  Int64);
begin
  Move(GetFastPointer(Index, Count)^, Buffer, Count);
end;

procedure TCustomTHHexEditor.WriteBuffer(const Buffer; const Index, Count:
  Int64);
var
  P: PByte;
begin
  // refused before there is a step
  P := GetFastPointer(Index, Count);
  BeforeChange;
  Move(Buffer, P^, Count);
  Changed;
end;

// fire OnBookmarkChanged

procedure TCustomTHHexEditor.BookmarkChanged;
begin
  if Assigned(FOnBookmarkChanged) then
    FOnBookmarkChanged(self);
end;

procedure TCustomTHHexEditor.DoSetCellWidth(const Index: integer;
  Value: integer);
begin
  ColWidths[Index] := Value;
  CheckSetCaret;
end;

function TCustomTHHexEditor.Utf16Refusal: string;
begin
  if (BytesPerRow mod 2) <> 0 then
    Result := ERR_INVALID_BYTESPERLINE
  else if (BytesPerColumn mod 2) <> 0 then
    Result := ERR_INVALID_BYTESPERCOL
  else if (DataSize mod 2) <> 0 then
    Result := ERR_ODD_FILESIZE_UTF16
  else
    Result := '';
end;

procedure TCustomTHHexEditor.SetCharset(Value: TTHCharset);
var
  Refusal: string;
  WideChanged: Boolean;
begin
  if FCharset = Value then
    Exit;
  WideChanged := FCharset.Wide <> Value.Wide;
  if WideChanged and Value.Wide then
  begin
    Refusal := Utf16Refusal;
    if Refusal <> '' then
      raise ETHHexEditor.Create(Refusal);
  end;
  FCharset := Value;
  if WideChanged then
  begin
    Inc(FGridResizing); // see FGridResizing
    try
      ColCount := CalcColCount;
    finally
      Dec(FGridResizing);
    end;
    BytesPerUnit := FCharset.UnitSize;
    CalcSizes;
    SetRulerString;
  end
  else if FCharset.MultiByte then
    BytesPerUnit := 1;
  Invalidate;
end;

function TCustomTHHexEditor.GetPositionAtCursor(const ACol: integer;
  const ARow: Int64): Int64;
var
  LBoolInCharField: Boolean;
begin
  LBoolInCharField := FPosInCharField;
  try
    Result := GetPosAtCursor(ACol, ARow);
  finally
    FPosInCharField := (LBoolInCharField);
  end;
end;

function TCustomTHHexEditor.GetIsCharFieldCol(
  const ACol: integer): Boolean;
begin
  Result := ACol > (GRID_FIXED + FBytesPerRowDup);
end;

function TCustomTHHexEditor.IsFileSizeFixed: boolean;
begin
  if FFixedFileSizeOverride then
    Result := False
  else
    Result := FFixedFileSize;
end;

function TCustomTHHexEditor.IsInsertModePossible: boolean;
begin
  Result := (not IsFileSizeFixed) and FAllowInsertMode and (not FReadOnlyView)
end;

function TCustomTHHexEditor.Replace(aBuffer: PChar; aPosition, aOldCount,
  aNewCount: Int64;
  const UndoDesc: string = ''; const MoveCursor: Boolean = False): Int64;
var
  LBoolInCharField: boolean;
  LIntSize: Int64;
begin
  LIntSize := DataSize;
  // calculate the selection
  LBoolInCharField := GetInCharField;
  if LIntSize - APosition < aOldCount then
  begin
    if aNewCount = aOldCount then
      aNewCount := LIntSize - APosition;
    aOldCount := LIntSize - APosition;
  end;
  if IsFileSizeFixed then
  begin
    if aOldCount < aNewCount then
      aNewCount := aOldCount
    else
      aOldCount := aNewCount;
  end;

  CreateUndo(ufKindReplace, APosition, aNewCount, aOldCount, UndoDesc);

  if (not MoveCursor) and (FUndoStorage.FUpdateCount = 0) then
    FUndoStorage.AddSelection(APosition, aOldCount);

  if aOldCount = aNewCount then
    WriteBuffer(aBuffer^, APosition, aOldCount)
  else
    if aOldCount > aNewCount then
    begin
      InternalDelete(APosition, APosition + (aOldCount - aNewCount), Col, Row);
      WriteBuffer(aBuffer^, APosition, aNewCount)
    end
    else
    begin
      InternalInsertBuffer(nil, aNewCount-aOldCount, APosition);
      WriteBuffer(aBuffer^, APosition, aNewCount)
    end;
  Result := aNewCount;
  if FModifiedBytes.Size >= APosition then
    FModifiedBytes.Size := Max(0, APosition);

  if MoveCursor then
  begin
    with GetCursorAtPos(APosition, LBoolInCharField) do
      MoveColRow(x, y, True, True);
  end;
  Invalidate;
  Changed;
end;

function TCustomTHHexEditor.GetRowHeights(Index: Int64): Integer;
begin
  case Index of
    1: Result := 0;
    0: if FShowRuler then
        Result := DefaultRowHeight + 3
      else
        Result := 0;
  else
    Result := DefaultRowHeight;
  end;
end;

procedure TCustomTHHexEditor.SetRowHeights(Index: Int64; Value: Integer);
begin
  // GetRowHeights gives the heights
end;

function TCustomTHHexEditor.GetColWidths(Index: Integer): Integer;
begin
  if Length(FColWidths) <= Index then
    Result := DefaultColWidth
  else
    Result := FColWidths[Index];
end;

procedure TCustomTHHexEditor.SetColWidths(Index, Value: Integer);
var
  i: integer;
begin
  if Length(FColWidths) <= Index then
  begin
    i := Length(FColWidths);
    SetLength(FColWidths, Index + 1);
    for i := i to Index - 1 do
      FColWidths[i] := DefaultColWidth;
  end;
  FColWidths[Index] := Value;
end;

function TCustomTHHexEditor.GotoBookmark(const Index: integer): boolean;
var
  LIntRow: Int64;
  LgrcPosition: TGridCoord;
begin
  Result := False;
  if FBookmarks[Index].mPosition > -1 then
  begin
    ResetSelection(True);
    LIntRow := FBookmarks[Index].mPosition;
    // behind removed bytes at the end; it stays there for undo
    if (LIntRow = DataSize) and (DataSize > 0) and not InsertMode then
      Dec(LIntRow);
    if (LIntRow < DataSize) or ((LIntRow = DataSize) and InsertMode) then
    begin
      LgrcPosition := GetCursorAtPos(LIntRow, FBookmarks[Index].mInCharField);
      MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True);
      Result := True;
    end
    else
      SetBookmarkVals(Index, -1, False);
  end;
end;

procedure TCustomTHHexEditor.UpdateGetOffsetText;
begin
  SetOffsetDisplayWidth;
  Invalidate;
  CheckSetCaret;
end;

function TCustomTHHexEditor.GetFastPointer(const Index, Count: Int64): PByte;
begin
  Result := FDataStorage.GetAddress(Index, Count);
end;

procedure TCustomTHHexEditor.MoveCursorTo(APos: Int64);
begin
  if (APos < 0) or (APos > DataSize) then
    raise ETHHexEditor.Create(ERR_INVALID_SELSTART);
  if DataSize = 0 then
    Exit;
  if (APos = DataSize) and not InsertMode then
    Dec(APos);
  with GetCursorAtPos(APos, InCharField) do
    MoveCellTo(X, Y);
end;

procedure TCustomTHHexEditor.MoveCellTo(const ACol, ARow: Integer);
var
  From, First, Last: Int64;
begin
  From := FSelPosition;
  First := FSelStart;
  Last := FSelEnd;
  MoveColRow(ACol, ARow, True, True);
  if From <> -1 then
  begin
    SetSelection(From, First, Last);
    SelectionChanged;
  end;
end;

procedure TCustomTHHexEditor.SetSecondDigit(const ASecond: Boolean);
begin
  // no digit behind the end and in the character field
  if (DataSize = 0) or InCharField or (GetPosAtCursor(Col, Row) >= DataSize) or
    (ASecond = OnSecondDigit) then
    Exit;
  if ASecond then
    MoveCellTo(Col + 1, Row)
  else
    MoveCellTo(Col - 1, Row);
end;

function TCustomTHHexEditor.OnSecondDigit: Boolean;
begin
  Result := (DataSize > 0) and not InCharField and Odd(Col - GRID_FIXED);
end;

function TCustomTHHexEditor.CursorPosOrEnd: Int64;
begin
  if InsertMode and (GetPosAtCursor(Col, Row) >= DataSize) then
    Result := DataSize
  else
    Result := GetCursorPos;
end;

procedure TCustomTHHexEditor.SeekToEOF;
var
  LgrcPosition: TGridCoord;
begin
  InCharField;
  if (not InsertMode) then
    LgrcPosition := GetCursorAtPos(DataSize - 1, FPosInCharField)
  else
    LgrcPosition := GetCursorAtPos(DataSize, FPosInCharField);
  MoveColRow(LgrcPosition.x, LgrcPosition.y, True, True)
end;

function TCustomTHHexEditor.CanCreateUndo(const aKind: TTHUndoFlag; const
  aCount,
  aReplCount: Int64): Boolean;
begin
  Result := False;
  if DataSize > 0 then
    Result := True;

  if not Result then
    if (aKind in [ufKindInsertBuffer, ufKindAppendBuffer, ufKindAllData]) or
      ((aKind = ufKindReplace) and (aReplCount = 0)) then
      Result := True;

  // check for NoSizeChange
  if IsFileSizeFixed and Result then
    if (aKind in [ufKindByteRemoved, ufKindInsertBuffer, ufKindAppendBuffer,
      ufKindNibbleInsert,
        ufKindNibbleDelete]) or
      ((aKind = ufKindReplace) and (aCount <> aReplCount)) then
      Result := False;

  if (not Result) and ((aKind = ufKindCombined) and (FUndoStorage.Count >=
    aCount)) then
    Result := True;

end;

procedure TCustomTHHexEditor.SetDataSize(const Value: Int64);
var
  iPos: Int64;
  iSize: Int64;
begin
  iSize := DataSize;
  if Value < 0 then
    raise ETHHexEditor.Create(ERR_DATA_BOUNDS);
  if Value <> iSize then
  begin
    iPos := GetCursorPos;

    // with a fixed size the data can only be emptied, or an empty file filled
    if (Value <> 0) and (iSize <> 0) and IsFileSizeFixed then
      raise ETHHexEditor.Create(ERR_FIXED_FILESIZE);

    FFixedFileSizeOverride := True;
    try
      if Value < iSize then
        // create a 'bytes deleted' undo
        CreateUndo(ufKindByteRemoved, Value, DataSize - Value, 0)
      else
        // create a 'append buffer' undo
        CreateUndo(ufKindAppendBuffer, DataSize, Value - DataSize, 0);
      FDataStorage.Size := Value;
      if Value > iSize then
        // fill the new data block
        FillChar(GetFastPointer(iSize, Value-iSize)^, Value - iSize, FSetDataSizeFillByte);
      FModified := True;
      CalcSizes;
      if (iPos > DataSize) or (not InsertMode and (iPos = DataSize)) then
      begin
        ResetSelection(True);
        if (DataSize = 0) and (not InsertMode) then
        begin
          with GetCursorAtPos(0, InCharField) do
            MoveColRow(X, Y, True, True);
        end
        else
          SeekToEOF;
      end;
    finally
      FFixedFileSizeOverride := False;
    end;
  end;
end;

procedure TCustomTHHexEditor.SetBlockSize(const Value: Integer);
begin
  if FBlockSize <> Value then
  begin
    FBlockSize := Value;
    AdjustMetrics;
  end;
end;

procedure TCustomTHHexEditor.SetSepCharBlocks(const Value: boolean);
begin
  if FSepCharBlocks <> Value then
  begin
    FSepCharBlocks := Value;
    if Value and (FBlockSize > 1) then
      AdjustMetrics;
  end;
end;

procedure TCustomTHHexEditor.SetFindProgress(const Value: boolean);
begin
  FFindProgress := Value;
end;

procedure TCustomTHHexEditor.DefineProperties(Filer: TFiler);
begin
  inherited;
  Filer.DefineProperty('MaskChar', ReadMaskChar, nil, False);
  Filer.DefineProperty('MaskChar_AsInteger', ReadMaskChar_I, WriteMaskChar_I,
    FReplaceUnprintableCharsBy <> '.');
end;

procedure TCustomTHHexEditor.ReadMaskChar(Reader: TReader);
var
  s: string;
begin
  s := Reader.ReadString;
  if Length(s) <> 1 then
    FReplaceUnprintableCharsBy := '.'
  else
  try
    FReplaceUnprintableCharsBy := s[1];
  except
    FReplaceUnprintableCharsBy := '.';
  end;
end;

procedure TCustomTHHexEditor.ReadMaskChar_I(Reader: TReader);
begin
  try
    Byte(FReplaceUnprintableCharsBy) := Reader.ReadInteger;
  except
    FReplaceUnprintableCharsBy := '.';
  end;
end;

procedure TCustomTHHexEditor.WriteMaskChar_I(Writer: TWriter);
begin
  Writer.WriteInteger(Byte(FReplaceUnprintableCharsBy));
end;

function TCustomTHHexEditor.DoMouseWheelDown(Shift: TShiftState;
  MousePos: TPoint): boolean;
begin
  if Shift <> [] then
    Result := inherited DoMouseWheelDown(Shift, MousePos)
  else
  begin
    // scroll down one page
    TopRow := Min(Max(GRID_FIXED, RowCount - VisibleRowCount),
      TopRow + VisibleRowCount - 1);
    CheckSetCaret;
    Result := True;
  end;
end;

function TCustomTHHexEditor.DoMouseWheelUp(Shift: TShiftState;
  MousePos: TPoint): boolean;
begin
  if Shift <> [] then
    Result := inherited DoMouseWheelUp(Shift, MousePos)
  else
  begin
    // scroll up one page
    TopRow := Max(GRID_FIXED, TopRow - VisibleRowCount + 1);
    CheckSetCaret;
    Result := True;
  end;
end;

procedure TCustomTHHexEditor.CheckSetCaret;
begin
  with CellRect(Col, Row) do
  begin
    if Left + Bottom = 0 then
      IntSetCaretPos(-50, -50, -1)
    else
      IntSetCaretPos(Left, Top, Col);
  end;
end;

function TCustomTHHexEditor.CanFocus: Boolean;
var
  Form: TCustomForm;
begin
  Result := inherited CanFocus;
  if Result and not (csDesigning in ComponentState) then
  begin
    Form := GetParentForm(Self);
    Result := (not Assigned(Form)) or (Form.Enabled and Form.Visible);
  end;
end;

procedure TCustomTHHexEditor.SetRulerNumberBase(const Value: byte);
begin
  if FRulerNumberBase <> Value then
  begin
    // force number that can be represented using '0'-'9','A'-'F'
    if not (Value in [2..16]) then
      FRulerNumberBase := 16
    else
      FRulerNumberBase := Value;
    SetRulerString;
    if FShowRuler then
      Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetMaskedChars(const Value: TSysCharSet);
begin
  if FMaskedChars <> Value then
  begin
    FMaskedChars := Value;
    Invalidate;
  end;
end;

procedure TCustomTHHexEditor.SetFindTables(const ATable, ATableI: TTHFindTable;
  const AWide: TTHFindWide);
begin
  FFindTable := ATable;
  FFindTableI := ATableI;
  FFindWide := AWide;
end;

{$IFDEF FAT}
function VarIndexOfName(const F: TTHVars; const Names, Name: string): integer;
var
  j: integer;
begin
  Result := -1;
  if Pos(#0 + AnsiUpperCase(Name) + #0, Names) > 0 then
  begin
    if Length(F) > 0 then
      for j := 0 to Pred(Length(F)) do
        if AnsiCompareText(F[j].Name, Name) = 0 then
        begin
          Result := j;
          Break;
        end;
  end;
end;

procedure SetVarNames(const F: TTHVars; var Names: string);
var
  i: integer;
begin
  Names := '';
  if Length(F) > 0 then
    for i := 0 to Pred(Length(F)) do
      Names := Names + #0 + AnsiUpperCase(F[i].Name) + #0;
end;

function TCustomTHHexEditor.GetIVar(const VarName: string): int64;
var
  i: integer;
begin
  Result := 0;
  i := VarIndexOfName(FVars, FVarNames, VarName);
  if (i > -1) and FVars[i].IsInt then
    Result := FVars[i].IVal;
end;

function TCustomTHHexEditor.GetTVar(const VarName: string): string;
var
  i: integer;
begin
  Result := '';
  i := VarIndexOfName(FVars, FVarNames, VarName);
  if (i > -1) and (not FVars[i].IsInt) then
    Result := FVars[i].TVal;
end;

procedure TCustomTHHexEditor.SetIVar(const VarName: string;
  const VarValue: int64);
var
  i: integer;
begin
  if VarName = '' then
    Exit;
  i := VarIndexOfName(FVars, FVarNames, VarName);
  if i = -1 then
  begin
    i := Length(FVars);
    SetLength(FVars, Succ(Length(FVars)));
  end;
  with FVars[i] do
  begin
    Name := VarName;
    TVal := '';
    IsInt := True;
    IVal := VarValue;
  end;
  SetVarNames(FVars, FVarNames);
end;

procedure TCustomTHHexEditor.SetTVar(const VarName, VarValue: string);
var
  i: integer;
begin
  if VarName = '' then
    Exit;
  i := VarIndexOfName(FVars, FVarNames, VarName);
  if i = -1 then
  begin
    i := Length(FVars);
    SetLength(FVars, Succ(Length(FVars)));
  end;
  with FVars[i] do
  begin
    Name := VarName;
    IVal := 0;
    IsInt := False;
    TVal := VarValue;
  end;
  SetVarNames(FVars, FVarNames);
end;

function TCustomTHHexEditor.GetIsIVar(const VarName: string): Boolean;
var
  i: integer;
begin
  i := VarIndexOfName(FVars, FVarNames, VarName);
  Result := (i > -1) and (FVars[i].IsInt);
end;

function TCustomTHHexEditor.GetIsTVar(const VarName: string): Boolean;
var
  i: integer;
begin
  i := VarIndexOfName(FVars, FVarNames, VarName);
  Result := (i > -1) and (not FVars[i].IsInt);
end;

procedure TCustomTHHexEditor.SetVarOffset(const Value: int64);
begin
  if Value <> FVarOffset then
  begin
    FVarOffset := Value;
    SetOffsetDisplayWidth;
  end;
end;

function TCustomTHHexEditor.GetVarsAsString: string;
var
  i: integer;
begin
  Result := '';
  if Bool(Length(FVars)) then
    for i := 0 to Pred(Length(FVars)) do
      with FVars[i] do
        if IsInt then
          Result := Result + Name + '=I' + IntToStr(IVal) + #13#10
        else
          Result := Result + Name + '=A' + TVal + #13#10;
  if FVarOffset <> 0 then
    Result := Result + 'OFFSET=I' + IntToStr(FVarOffset);
end;

procedure TCustomTHHexEditor.SetVarsAsString(const Value: string);
var
  i: integer;
  sl: TStrings;
  iOffs, i64: int64;
  sN, sV, sV1: string;
begin
  iOffs := 0;
  Finalize(FVars);
  FVars := nil;
  sl := TStringList.Create;
  try
    sl.Text := Value;
    if Bool(sl.Count) then
      for i := 0 to Pred(sl.Count) do
      begin
        sN := sl.Names[i];
        sv := sl.ValueFromIndex[i];
        sV1 := Copy(sv, 2, MaxInt);
        if sv <> '' then
          case sv[1] of
            'I':
              begin
                if TryStrToInt64(sV1, i64) then
                begin
                  if UpperCase(sN) = 'OFFSET' then
                    iOffs := i64
                  else
                    SetIVar(sN, i64);
                end;
              end;
            'A': SetTVar(UpperCase(sN), sV1);
          end;
      end;
  finally
    sl.Free;
  end;
  SetVarOffset(iOffs);
end;
{$ENDIF}

procedure TCustomTHHexEditor.CenterCursorPosition;
var
  iPos: Int64;
begin
  iPos := GetCursorPos;
  iPos := (iPos div FBytesPerRow) + GRID_FIXED;
  TopRow := Max(GRID_FIXED, Min(iPos - (VisibleRowCount div 2), RowCount-VisibleRowCount));
end;

{ TTHColors }

procedure TTHColors.Assign(Source: TPersistent);
begin
  if Source is TTHColors then
    with Source as TTHColors do
    begin
      self.Background := Background;
      self.ChangedText := ChangedText;
      self.CursorFrame := CursorFrame;
      self.NonFocusCursorFrame := NonFocusCursorFrame;
      self.Offset := Offset;
      self.OddColumn := OddColumn;
      self.EvenColumn := EvenColumn;
      self.ChangedBackground := ChangedBackground;
      self.CurrentOffsetBackground := CurrentOffsetBackground;
      self.CurrentOffset := CurrentOffset;
      self.OffsetBackground := OffsetBackground;
      self.ActiveFieldBackground := ActiveFieldBackground;
      self.Grid := Grid;
      self.ValueEditFore := ValueEditFore;
      self.ValueEditBack := ValueEditBack;
      self.CompareFore := CompareFore;
      self.CompareBack := CompareBack;
    end;
end;

constructor TTHColors.Create(Parent: TControl);
begin
  inherited Create;
  // the light design; fixed values, no system colours
  FBackground := EDITOR_COLORS_LIGHT[ecBackground];
  FActiveFieldBackground := EDITOR_COLORS_LIGHT[ecActiveFieldBackground];
  FChangedText := EDITOR_COLORS_LIGHT[ecChangedText];
  FCursorFrame := EDITOR_COLORS_LIGHT[ecCursorFrame];
  FNonFocusCursorFrame := EDITOR_COLORS_LIGHT[ecNonFocusCursorFrame];
  FOffset := EDITOR_COLORS_LIGHT[ecOffset];
  FOddColumn := EDITOR_COLORS_LIGHT[ecOddColumn];
  FEvenColumn := EDITOR_COLORS_LIGHT[ecEvenColumn];
  FChangedBackground := EDITOR_COLORS_LIGHT[ecChangedBackground];
  FCurrentOffsetBackground := EDITOR_COLORS_LIGHT[ecCurrentOffsetBackground];
  FCurrentOffset := EDITOR_COLORS_LIGHT[ecCurrentOffset];
  FOffsetBackground := EDITOR_COLORS_LIGHT[ecOffsetBackground];
  FGrid := EDITOR_COLORS_LIGHT[ecGrid];
  FParent := Parent;
  FValueEditFore := EDITOR_COLORS_LIGHT[ecValueEditFore];
  FValueEditBack := EDITOR_COLORS_LIGHT[ecValueEditBack];
  FCompareFore := EDITOR_COLORS_LIGHT[ecCompareFore];
  FCompareBack := EDITOR_COLORS_LIGHT[ecCompareBack];
end;

procedure TTHColors.SetCustomColor(const Index: Integer; const Value: TColor);
var
  b: boolean;
begin
  b := False;
  case Index of
    1: if Value <> FValueEditFore then begin FValueEditFore := Value; b := True; end;
    2: if Value <> FValueEditBack then begin FValueEditBack := Value; b := True; end;
    3: if Value <> FCompareFore then begin FCompareFore := Value; b := True; end;
    4: if Value <> FCompareBack then begin FCompareBack := Value; b := True; end;
  end;
  if b and Assigned(FParent) then
    FParent.Invalidate;
end;

procedure TTHColors.SetBackground(const Value: TColor);
begin
  if FBackground <> Value then
  begin
    FBackground := Value;
    if Assigned(fParent) then
    begin
      TCustomTHHexEditor(FParent).Color := Value;
      fParent.Invalidate;
    end;
  end;
end;

procedure TTHColors.SetChangedBackground(const Value: TColor);
begin
  if FChangedBackground <> Value then
  begin
    FChangedBackground := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetCurrentOffsetBackground(const Value: TColor);
begin
  if FCurrentOffsetBackground <> Value then
  begin
    FCurrentOffsetBackground := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetNonFocusCursorFrame(const Value: TColor);
begin
  if FNonFocusCursorFrame <> Value then
  begin
    FNonFocusCursorFrame := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetChangedText(const Value: TColor);
begin
  if FChangedText <> Value then
  begin
    FChangedText := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetCursorFrame(const Value: TColor);
begin
  if FCursorFrame <> Value then
  begin
    FCursorFrame := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetEvenColumn(const Value: TColor);
begin
  if FEvenColumn <> Value then
  begin
    FEvenColumn := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetOddColumn(const Value: TColor);
begin
  if FOddColumn <> Value then
  begin
    FOddColumn := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetOffset(const Value: TColor);
begin
  if FOffset <> Value then
  begin
    FOffset := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetOffsetBackground(const Value: TColor);
begin
  if FOffsetBackground <> Value then
  begin
    FOffsetBackground := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetCurrentOffset(const Value: TColor);
begin
  if FCurrentOffset <> Value then
  begin
    FCurrentOffset := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetParent(const Value: TControl);
begin
  FParent := Value;
  Assign(self);
end;

procedure TTHColors.SetGrid(const Value: TColor);
begin
  if FGrid <> Value then
  begin
    FGrid := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

procedure TTHColors.SetActiveFieldBackground(const Value: TColor);
begin
  if FActiveFieldBackground <> Value then
  begin
    FActiveFieldBackground := Value;
    if Assigned(fParent) then
      fParent.Invalidate;
  end;
end;

const
  // each undo record ends with its total length
  UNDO_TAIL = SizeOf(Int64);

  // memory for the steps to do again if the undo storage has no limit. a step
  // may hold all data of the file, the undo record of it only some bytes
  REDO_LIMIT = 256 * 1024 * 1024;

{ TTHRedoStep }

destructor TTHRedoStep.Destroy;
begin
  FreeMem(FRec);
  FreeMem(FUndo);
  FChildren.Free;
  inherited;
end;

function TTHRedoStep.MemSize: Int64;
var
  i: Integer;
begin
  Result := FRecSize + FUndoSize;
  if Assigned(FChildren) then
    for i := 0 to FChildren.Count - 1 do
      Inc(Result, TTHRedoStep(FChildren[i]).MemSize);
end;

procedure TTHRedoStep.MakeModified(const Current: Boolean);
var
  i: Integer;
begin
  if Assigned(FRec) then
    Include(FRec^.Flags, ufFlagModified);
  if Assigned(FUndo) and not Current then
    Include(FUndo^.Flags, ufFlagModified);
  if Assigned(FChildren) then
    for i := 0 to FChildren.Count - 1 do
      TTHRedoStep(FChildren[i]).MakeModified(Current and (i = FChildren.Count - 1));
end;

{ TTHUndoStorage }

constructor TTHUndoStorage.Create(AEditor: TCustomTHHexEditor);
begin
  inherited Create;
  FEditor := AEditor;
  FRedo := TObjectList.Create(True);
  FRedoTarget := FRedo;
  Reset;
end;

destructor TTHUndoStorage.Destroy;
begin
  Reset;
  FreeAndNil(FRedo);
  inherited;
end;

function TTHUndoStorage.BeginUpdate: integer;
begin
  Inc(FUpdateCount);
  Result := FUpdateCount;
end;

function TTHUndoStorage.CanUndo: boolean;
begin
  Result := (FCount > 0) and (FUpdateCount < 1) and (Size > 0);
end;


// at most MaxBytes bytes of an utf-8 text, not cut within a character
// (undo descriptions are stored as shortstring)
function CutUTF8Bytes(const S: string; MaxBytes: Integer): string;
var
  i: Integer;
begin
  if Length(S) <= MaxBytes then
    Exit(S);
  i := MaxBytes + 1;
  while (i > 1) and ((Ord(S[i]) and $C0) = $80) do
    Dec(i);
  Result := Copy(S, 1, i - 1);
end;

// a combined step whose first parts were dropped would undo only the others: it
// goes too, with its other parts
procedure TTHUndoStorage.DropBrokenSteps;
var
  P, Cut: Int64;
  Steps, Records, CutRecords: Integer;
  Rec: PTHUndoRec;
begin
  P := 0;
  Cut := 0;
  Steps := 0;
  Records := 0;
  CutRecords := 0;
  while P + SizeOf(TTHUndoRec) <= Size do
  begin
    Rec := PTHUndoRec(PByte(Memory) + P);
    Inc(P, Rec^.DataLen);
    Inc(Records);
    if GetUndoKind(Rec^.Flags) <> ufKindCombined then
      Inc(Steps)
    else if Rec^.Count <= Steps then
      Dec(Steps, Rec^.Count - 1)
    else
    begin
      Cut := P;
      CutRecords := Records;
      Steps := 0;
    end;
  end;
  if Cut > 0 then
  begin
    Move((PByte(Memory) + Cut)^, Memory^, Size - Cut);
    Size := Size - Cut;
    FCount := Max(0, FCount - CutRecords);
  end;
end;

function TTHUndoStorage.CurrentView: TTHUndoView;
begin
  Result.Flags := [];
  Result.CurPos := FEditor.GetPosAtCursor(FEditor.Col, FEditor.Row);
  if not FEditor.FPosInCharField then
    with FEditor.GetCursorAtPos(Result.CurPos, FEditor.FPosInCharField) do
      if (FEditor.Col - x) <> 0 then
        Include(Result.Flags, ufFlag2ndByteCol);
  if FEditor.FPosInCharField then
    Include(Result.Flags, ufFlagInCharField);
  if FEditor.FInsertModeOn then
    Include(Result.Flags, ufFlagInsertMode);
  if FEditor.FSelPosition > -1 then
    Include(Result.Flags, ufFlagHasSelection);
  Result.Charset := FEditor.FCharset;
  Result.BPU := FEditor.BytesPerUnit;
  Result.Sel.SelStart := FEditor.FSelStart;
  Result.Sel.SelEnd := FEditor.FSelEnd;
  Result.Sel.SelPos := FEditor.FSelPosition;
end;

procedure TTHUndoStorage.KeepBracketView;
begin
  FBracketView := CurrentView;
end;

procedure TTHUndoStorage.CreateBracketStep(const SDescription: string);
var
  Old: Integer;
begin
  Old := FUpdateCount;
  FUpdateCount := 0;
  FInBracketStep := True;
  try
    CreateUndo(ufKindAllData, 0, 0, 0, SDescription);
  finally
    FInBracketStep := False;
    FUpdateCount := Old;
  end;
end;

procedure TTHUndoStorage.FinishBracketStep;
var
  LIntRecOffs: Int64;
begin
  if Size < SizeOf(TTHUndoRec) then
    Exit;
  Position := Size - UNDO_TAIL;
  Read(LIntRecOffs, UNDO_TAIL);
  PTHUndoRec(PByte(Memory) + Size - LIntRecOffs)^.EndMarks := FEditor.MarkPositions;
end;

procedure TTHUndoStorage.CreateUndo(aKind: TTHUndoFlag; APosition, ACount,
  AReplaceCount: Int64; const SDescription: string);
var
  urPos: Int64;
  View: TTHUndoView;

  function PUndoRec: PTHUndoRec;
  begin
    Result := PTHUndoRec(@(PChar(Memory)[urPos]))
  end;

  procedure NewFillBuffer(ASize: Int64);
  var
    i: Int64;
    m: Integer;
  begin
    i := Position;
    urPos := i;

    Size := Size + sizeof(TTHUndoRec) + ASize;

    FillChar(PUndoRec^, SizeOf(TTHUndoRec) + ASize, 0);
    with PUndoRec^ do
    begin
      Flags := [aKind] + View.Flags;
      CurPos := View.CurPos;
      Pos := aPosition;
      Count := aCount;
      ReplCount := aReplaceCount;
      CurCharset := View.Charset;
      CurBPU := View.BPU;
      Marks := FEditor.MarkPositions;
      for m := 0 to High(EndMarks) do
        EndMarks[m] := -1;
      if FEditor.FModified then
        Include(Flags, ufFlagModified);
      if SDescription <> '' then
        Include(Flags, ufFlagHasDescription);
    end;
  end;

  procedure DeleteOldestUndoRec;
  var
    LintRecSize: Int64;
  begin
    begin
      if Size < SizeOf(LIntRecSize) then
      begin
        Size := 0;
        FCount := 0;
      end
      else
      begin
        Seek(0, soBeginning);
        // the first field of the record (DataLen)
        Read(LIntRecSize, SizeOf(LIntRecSize));
        if LIntRecSize < sizeof(TTHUndoRec) then
        begin
          Size := 0;
          FCount := 0;
        end
        else
        begin
          Move(PChar(Memory)[LIntRecSize], Memory^, Size - LIntRecSize);
          Size := Size - LIntRecSize;
          if FCount > 0 then
            Dec(FCount);
        end;
      end;
    end;
  end;

  procedure UpdateUndoRecord(Length: Int64 = 0);
  var
    LRecSelection: TUndoSelRec;
    i: integer;
  begin
    PUndoRec^.DataLen := SizeOf(TTHUndoRec) + Length + UNDO_TAIL;
    if ufFlagHasSelection in PUndoRec^.Flags then
      Inc(PUndoRec^.DataLen, sizeof(TUndoSelRec));
    if ufFlagHasDescription in PUndoRec^.Flags then
      Inc(PUndoRec^.DataLen, system.Length(SDescription) + sizeof(i));

    Position := Size;
    if ufFlagHasDescription in PUndoRec^.Flags then
    begin
      write(Sdescription[1], system.Length(SDescription));
      i := system.Length(sDescription);
      write(i, sizeof(i));
      Length := Length + i + sizeof(i);
    end;

    if ufFlagHasSelection in PUndoRec^.Flags then
    begin
      LRecSelection := View.Sel;
      Write(LRecSelection, sizeof(LRecSelection));
      Length := Length + sizeof(LRecSelection);
    end;

    Length := SizeOf(TTHUndoRec) + UNDO_TAIL + Length;
    Write(Length, UNDO_TAIL);
  end;

  { the bytes to be kept have to be there: asked first, a refused step leaves
    everything as it is }
  procedure CheckBytes;
  begin
    case aKind of
      ufKindBytesChanged, ufKindByteRemoved, ufKindConvert:
        FEditor.GetFastPointer(APosition, ACount);
      ufKindReplace:
        FEditor.GetFastPointer(APosition, AReplaceCount);
      ufKindNibbleInsert, ufKindNibbleDelete:
        FEditor.GetFastPointer(APosition, 1);
    end;
  end;

var
  LPtrBytes: PByteArray;
  LSStDesc: shortstring;
  LIntOldSize: Int64;
  LIntOldCount: Integer;
  LStrOldDesc: string;
begin
  if FUpdateCount < 1 then
  begin
    CheckBytes;
    if FInBracketStep then
      View := FBracketView
    else
      View := CurrentView;
    ResetRedo;
    LStrOldDesc := FDescription;

    if sDescription <> '' then
      FDescription := sDescription
    else
      FDescription := _GetUndoDesc(aKind);

    if (FEditor.FMaxUndo > 0) and (Size > FEditor.FMaxUndo) and (not FKeepSteps) and
      (aKind <> ufKindCombined) then
    begin
      while (FCount > 0) and (Size > FEditor.FMaxUndo) do
        DeleteOldestUndoRec;
      DropBrokenSteps;
    end;

    Position := Size;
    LIntOldSize := Size;
    LIntOldCount := FCount;

    Inc(FCount);

    try
      case aKind of
        ufKindBytesChanged:
          begin
            NewFillBuffer(aCount - 1);
            LPtrBytes := PByteArray(@PUndoRec.Buffer);
            FEditor.ReadBuffer(LPtrBytes^, aPosition, aCount);
            if FEditor.HasChanged(aPosition) then
              Include(PUndoRec.Flags, ufFlagByte1Changed);
            if (aCount = 2) and FEditor.HasChanged(aPosition + 1) then
              Include(PUndoRec.Flags, ufFlagByte2Changed);
            UpdateUndoRecord(aCount - 1);
          end;
        ufKindByteRemoved:
          begin
            NewFillBuffer(aCount - 1);
            LPtrBytes := PByteArray(@PUndoRec.Buffer);
            FEditor.ReadBuffer(LPtrBytes^, aPosition, aCount);
            UpdateUndoRecord(aCount - 1);
          end;
        ufKindInsertBuffer:
          begin
            NewFillBuffer(0);
            UpdateUndoRecord;
          end;
        ufKindReplace:
          begin
            // nothing replaced, only inserted: the byte in the record stays unused
            NewFillBuffer(Max(0, aReplaceCount - 1));
            LPtrBytes := PByteArray(@PUndoRec.Buffer);
            FEditor.ReadBuffer(LPtrBytes^, aPosition, aReplaceCount);
            UpdateUndoRecord(Max(0, aReplaceCount - 1));
          end;
        ufKindAppendBuffer:
          begin
            NewFillBuffer(0);
            UpdateUndoRecord;
          end;
        ufKindNibbleInsert:
          begin
            NewFillBuffer(0);
            PUndoRec.Buffer := FEditor.Data[aPosition];
            if FEditor.HasChanged(aPosition) then
              Include(PUndoRec.Flags, ufFlagByte1Changed);
            UpdateUndoRecord;
          end;
        ufKindNibbleDelete:
          begin
            NewFillBuffer(0);
            PUndoRec.Buffer := FEditor.Data[aPosition];
            if FEditor.HasChanged(aPosition) then
              Include(PUndoRec.Flags, ufFlagByte1Changed);
            UpdateUndoRecord;
          end;
        ufKindConvert:
          begin
            NewFillBuffer(aCount - 1);
            LPtrBytes := PByteArray(@PUndoRec.Buffer);
            FEditor.ReadBuffer(LPtrBytes^, aPosition, aCount);
            UpdateUndoRecord(aCount - 1);
          end;
        ufKindSelection:
          begin
            NewFillBuffer(0);
            PUndoRec^.CurPos := APosition;
            UpdateUndoRecord;
            AddSelection(APosition, ACount);
          end;
        ufKindAllData:
          begin
            aCount := FEditor.DataSize;
            if aCount = 0 then
              NewFillBuffer(0)
            else
              NewFillBuffer(aCount - 1);
            LPtrBytes := PByteArray(@PUndoRec.Buffer);
            if aCount > 0 then
              FEditor.ReadBuffer(LPtrBytes^, 0, aCount);
            if aCount = 0 then
              UpdateUndoRecord
            else
              UpdateUndoRecord(aCount - 1);
          end;
        ufKindCombined:
          begin
            LSStDesc := CutUTF8Bytes(sDescription, 255);
            NewFillBuffer(Length(LSStDesc));
            PUndoRec.Buffer := Byte(aCount);
            PUndoRec.MovedFrom := FMovedFrom;
            if FEditor.HasChanged(aPosition) then
              Include(PUndoRec.Flags, ufFlagByte1Changed);
            Move(LSStDesc[0], PUndoRec^.Buffer, Length(LSStDesc) + 1);
            UpdateUndoRecord(Length(LSStDesc));
          end;
      end;
    except
      // no memory: half a record would make the steps before it useless
      Size := LIntOldSize;
      FCount := LIntOldCount;
      FDescription := LStrOldDesc;
      raise;
    end;
  end;
end;

function TTHUndoStorage.EndUpdate: integer;
begin
  Dec(FUpdateCount);
  if FUpdateCount < 0 then
    FUpdateCount := 0;
  Result := FUpdateCount;
end;

function TTHUndoStorage.Undo: boolean;

  procedure PopulateUndo(const aBuffer: TTHUndoRec);
  var
    LRecSel: TUndoSelRec;
  begin
    with FEditor.GetCursorAtPos(aBuffer.CurPos, ufFlagInCharField in
      aBuffer.Flags) do
    begin
      if not (ufFlagInCharField in aBuffer.Flags) then
        if FEditor.DataSize > 0 then
          if ufFlag2ndByteCol in aBuffer.Flags then
            x := x + 1;

      FEditor.MoveColRow(x, y, True, True);
    end;
    FEditor.FModified := ufFlagModified in aBuffer.Flags;
    FEditor.InsertMode := (ufFlagInsertMode in aBuffer.Flags);
    if ufFlagHasSelection in aBuffer.Flags then
    begin
      Position := Size - UNDO_TAIL - sizeof(LRecSel);
      Read(LRecSel, sizeof(LRecSel));
      with LRecSel do
      begin
        if SelEnd = -1 then
          FEditor.Seek(SelStart, FILE_BEGIN)
        else
          FEditor.SetSelection(SelPos, SelStart, SelEnd);
      end;
    end;
    RestoreView(aBuffer);
    FEditor.Invalidate;
    FEditor.Changed;
  end;

var
  LEnumUndo: TTHUndoFlag;
  LRecUndo: TTHUndoRec;
  LIntLoop: integer;
  s: string;
  LLstRedo: TObjectList;
  LObjStep: TTHRedoStep;
  LMarks: TTHMarkPositions;
begin
  Result := False;
  if not CanUndo then
  begin
    Reset(False);
    Exit;
  end;

  if Size >= sizeof(TTHUndoRec) then
  begin
    // read the last entry
    LEnumUndo := ReadUndoRecord(LRecUndo, s);
    // create the redo step
    CreateRedo(LRecUndo);
    case LEnumUndo of
      ufKindBytesChanged:
        begin
          FEditor.WriteBuffer(PChar(Memory)[Position - 1], LRecUndo.Pos,
            LRecUndo.Count);
          FEditor.SetChanged(LRecUndo.Pos, ufFlagByte1Changed in
            LRecUndo.Flags);
          if LRecUndo.Count = 2 then
            FEditor.SetChanged(LRecUndo.Pos + 1, ufFlagByte2Changed in
              LRecUndo.Flags);
          PopulateUndo(LRecUndo);
          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindByteRemoved:
        begin
          FEditor.InternalInsertBuffer(Pointer(PByte(Memory) + Position - 1),
            LRecUndo.Count, LRecUndo.Pos);
          PopulateUndo(LRecUndo);
          RestoreBookmarks(LRecUndo, LRecUndo.Count, 0);
          if FEditor.FModifiedBytes.Size >= LRecUndo.Pos then
            FEditor.FModifiedBytes.Size := LRecUndo.Pos;
          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindInsertBuffer:
        begin
          FEditor.InternalDelete(LRecUndo.Pos, LRecUndo.Pos + LRecUndo.Count,
            -1, 0);
          PopulateUndo(LRecUndo);
          RestoreBookmarks(LRecUndo, 0, LRecUndo.Count);
          if FEditor.FModifiedBytes.Size >= LRecUndo.Pos then
            FEditor.FModifiedBytes.Size := LRecUndo.Pos;
          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindSelection:
        begin
          PopulateUndo(LRecUndo);
          RemoveLastUndo;
        end;
      ufKindAllData:
        begin
          FEditor.FDataStorage.Size := LRecUndo.Count;
          FEditor.FDataStorage.WriteBufferAt(Pointer(PByte(Memory) + Position
            - 1)^, 0,
            LRecUndo.Count);
          FEditor.CalcSizes;
          PopulateUndo(LRecUndo);
          RestoreBracketBookmarks(LRecUndo);
          RemoveLastUndo;
        end;
      ufKindReplace:
        begin
          FEditor.InternalDelete(LRecUndo.Pos, LRecUndo.Pos + LRecUndo.Count,
            -1, 0);
          FEditor.InternalInsertBuffer(Pointer(PByte(Memory) + Position - 1),
            LRecUndo.ReplCount, LRecUndo.Pos);
          PopulateUndo(LRecUndo);
          RestoreBookmarks(LRecUndo, LRecUndo.ReplCount, LRecUndo.Count);
          if FEditor.FModifiedBytes.Size >= LRecUndo.Pos then
            // not Max(0, LRecUndo.Pos - 1), which might lead to an integer overflow
          begin
            if LRecUndo.Pos > 0 then
              FEditor.FModifiedBytes.Size := LRecUndo.Pos - 1
            else
              FEditor.FModifiedBytes.Size := 0;
          end;

          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindAppendBuffer:
        begin
          FEditor.Col := GRID_FIXED;
          FEditor.FDataStorage.Size := LRecUndo.Pos;
          FEditor.CalcSizes;
          if FEditor.FModifiedBytes.Size >= LRecUndo.Pos then
            FEditor.FModifiedBytes.Size := LRecUndo.Pos;
          PopulateUndo(LRecUndo);
          FEditor.AdjustBookmarks(LRecUndo.Pos, LRecUndo.Count, 0);
          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindNibbleInsert:
        begin
          FEditor.InternalDeleteNibble(LRecUndo.Pos, False);
          FEditor.Data[LRecUndo.Pos] := LRecUndo.Buffer;
          FEditor.SetChanged(LRecUndo.Pos, ufFlagByte1Changed in
            LRecUndo.Flags);
          PopulateUndo(LRecUndo);
          if FEditor.FModifiedBytes.Size >= LRecUndo.Pos then
            FEditor.FModifiedBytes.Size := LRecUndo.Pos;
          FEditor.FDataStorage.Size := FEditor.FDataStorage.Size - 1;
          FEditor.CalcSizes;
          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindNibbleDelete:
        begin
          FEditor.InternalInsertNibble(LRecUndo.Pos, False);
          FEditor.Data[LRecUndo.Pos] := LRecUndo.Buffer;
          FEditor.SetChanged(LRecUndo.Pos, ufFlagByte1Changed in
            LRecUndo.Flags);
          PopulateUndo(LRecUndo);
          if FEditor.FModifiedBytes.Size >= LRecUndo.Pos then
            FEditor.FModifiedBytes.Size := LRecUndo.Pos;
          FEditor.FDataStorage.Size := FEditor.FDataStorage.Size - 1;
          FEditor.CalcSizes;
          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindConvert:
        begin
          FEditor.WriteBuffer(PChar(Memory)[Position - 1], LRecUndo.Pos,
            LRecUndo.Count);
          PopulateUndo(LRecUndo);
          if FEditor.FModifiedBytes.Size >= LRecUndo.Pos then
            FEditor.FModifiedBytes.Size := LRecUndo.Pos;
          FEditor.Invalidate;
          RemoveLastUndo;
        end;
      ufKindCombined:
        begin
          // the number of combined undo records
          LIntLoop := integer(LRecUndo.Count);
          LMarks := FEditor.MarksMoved(LRecUndo.Pos, LRecUndo.MovedFrom,
            LRecUndo.ReplCount);
          RemoveLastUndo;
          // their steps go into the one of the combined record
          LLstRedo := FRedoTarget;
          LObjStep := FRedoStep;
          LObjStep.FChildren := TObjectList.Create(True);
          FRedoTarget := LObjStep.FChildren;
          try
            for LIntLoop := 1 to LIntLoop do
              Self.Undo; // fpc takes the bare function name for the result
          except
            // only some of them are undone: what can be redone fits no more
            FRedoTarget := FRedo;
            ResetRedo;
            raise;
          end;
          FRedoTarget := LLstRedo;
          FRedoStep := LObjStep;
          // the two steps lose where the bookmarks were in the moved block
          if LRecUndo.ReplCount > 0 then
            FEditor.PlaceMarks(LMarks);
        end;
    end;
    FRedoStep := nil;
    if FRedoTarget = FRedo then
      LimitRedo;
    // a step was undone
    Result := True;
  end
  else
    Reset;
end;

procedure TTHUndoStorage.RestoreBookmarks(const Rec: TTHUndoRec; const OldCount,
  NewCount: Int64);
var
  i: Integer;
begin
  for i := 0 to High(Rec.Marks) do
    with FEditor.FBookmarks[i] do
      if (Rec.Marks[i] >= 0) and
        (mPosition = PositionAfter(Rec.Marks[i], Rec.Pos, OldCount, NewCount)) then
        mPosition := Rec.Marks[i]
      else
        mPosition := PositionAfter(mPosition, Rec.Pos, NewCount, OldCount);
  FEditor.BookmarkChanged;
end;

procedure TTHUndoStorage.RestoreBracketBookmarks(const Rec: TTHUndoRec);
var
  i: Integer;
begin
  for i := 0 to High(Rec.Marks) do
    with FEditor.FBookmarks[i] do
      if (Rec.EndMarks[i] >= 0) and (Rec.Marks[i] >= 0) and (mPosition = Rec.EndMarks[i]) then
        mPosition := Rec.Marks[i]
      else
        mPosition := Min(mPosition, FEditor.DataSize);
  FEditor.BookmarkChanged;
end;

procedure TTHUndoStorage.RestoreView(const Rec: TTHUndoRec);
begin
  // data written while characters had two bytes may have an odd size, and the
  // bytes per row may have changed since: then the current view stays
  if Rec.CurCharset.Wide and (not FEditor.FCharset.Wide) and (FEditor.Utf16Refusal <> '') then
    Exit;
  FEditor.Charset := Rec.CurCharset;
  FEditor.BytesPerUnit := Rec.CurBPU;
end;

procedure TTHUndoStorage.RemoveLastUndo;
var
  LRecUndo: TTHUndoRec;
  LSStDesc: shortstring;
  LIntRecOffs: Int64;
begin
  if Size < sizeof(TTHUndoRec) then
    Reset(False)
  else
  begin
    Position := Size - UNDO_TAIL;
    Read(LIntRecOffs, UNDO_TAIL);
    // restore record in case of a redo
    if Assigned(FRedoStep) then
      with FRedoStep do
      begin
        ReAllocMem(FUndo, LIntRecOffs);
        // TStream.Read takes a 32 bit count: copy directly, records may be > 2 GB
        Move(PByte(Self.Memory)[Self.Size - LIntRecOffs], FUndo^, LIntRecOffs);
        FUndoSize := LIntRecOffs;
        FUndoDesc := FDescription;
      end;

    // delete last undo record
    SetSize(Max(0, Size - LIntRecOffs));
    if FCount > 0 then
      Dec(FCount);
    if Size < sizeof(TTHUndoRec) then
    begin
      Reset(False);
    end
    else
    begin
      if ReadUndoRecord(LRecUndo, FDescription) <> ufKindCombined then
      begin
        if FDescription = '' then
          FDescription := _GetUndoDesc(GetUndoKind(LRecUndo.Flags))
      end
      else
      begin
        if LRecUndo.Buffer = 0 then
          LSStDesc := ''
        else
        begin
          Read(LSStDesc[1], LRecUndo.Buffer);
          LSStDesc[0] := char(LRecUndo.Buffer);
        end;
        if LSStDesc = '' then
          FDescription := _GetUndoDesc(GetUndoKind(LRecUndo.Flags))
        else
          FDescription := LSStDesc;
      end;
    end;
  end;
end;

procedure TTHUndoStorage.SetSize(const NewSize: Int64);
begin
  inherited;
  if NewSize < sizeof(TTHUndoRec) then
    FCount := 0;
end;

procedure TTHUndoStorage.Reset(AResetRedo: boolean = True);
begin
  Size := 0;
  FCount := 0;
  FDescription := '';
  if AResetRedo then
    ResetRedo;
end;

procedure TTHUndoStorage.SetCount(const Value: integer);
begin
  FCount := Value;
  if FCount < 1 then
    Reset(False);
end;

function TTHUndoStorage.CanRedo: boolean;
begin
  Result := (FRedo.Count > 0) and (FUpdateCount < 1);
end;

function TTHUndoStorage.Redo: boolean;
var
  Step: TTHRedoStep;
begin
  Result := CanRedo;
  if Result then
  begin
    // the steps before it stay
    Step := TTHRedoStep(FRedo.Extract(FRedo.Last));
    try
      RedoStep(Step);
    finally
      Step.Free;
    end;
    FEditor.Changed;
  end;
end;

procedure TTHUndoStorage.RedoStep(const Step: TTHRedoStep);
var
  FRedoPointer: PTHUndoRec;
  i: Integer;

  // the step can be undone again
  procedure RestoreUndoRecord;
  var
    LIntOldSize: Int64;
  begin
    if Assigned(Step.FUndo) then
    begin
      // TStream.Write takes a 32 bit count: grow and copy directly
      LIntOldSize := Size;
      Size := LIntOldSize + Step.FUndoSize;
      Move(Step.FUndo^, PByte(Memory)[LIntOldSize], Step.FUndoSize);
      Seek(0, soEnd);
      Inc(FCount);
    end;
    FDescription := Step.FUndoDesc;
  end;

  procedure SetEditorStateFromRedoRec(const _2Bytes: Boolean = False);
  begin
    with FRedoPointer^ do
    begin
      Move(PChar(FRedoPointer)[FRedoPointer^.DataLen], FEditor.FBookmarks,
        sizeof(TTHBookMarks));

      with FEditor.GetCursorAtPos(CurPos, ufFlagInCharField in Flags) do
      begin
        if not (ufFlagInCharField in Flags) then
          if FEditor.DataSize > 0 then
            if ufFlag2ndByteCol in Flags then
              x := x + 1;

        FEditor.MoveColRow(x, y, True, True);
      end;
      FEditor.FModified := ufFlagModified in Flags;
      FEditor.InsertMode := (ufFlagInsertMode in Flags);

      with PUndoSelRec(@(PChar(FRedoPointer)[FRedoPointer^.DataLen +
        sizeof(TTHBookMarks)]))^ do
        FEditor.SetSelection(SelPos, SelStart, SelEnd);

      RestoreView(FRedoPointer^);

      FEditor.InCharField := ufFlagInCharField in Flags;

      FEditor.SetChanged(Pos, ufFlagByte1Changed in Flags);
      if _2Bytes then
        FEditor.SetChanged(Pos + 1, ufFlagByte2Changed in Flags);

      RestoreUndoRecord;

      FEditor.Invalidate;
      FEditor.BookmarkChanged;
    end;
  end;

begin
  if Assigned(Step.FChildren) then
  begin
    for i := Step.FChildren.Count - 1 downto 0 do
      RedoStep(TTHRedoStep(Step.FChildren[i]));
    RestoreUndoRecord;
  end
  else
  begin
    FRedoPointer := Step.FRec;
    case GetUndoKind(FRedoPointer^.Flags) of
      ufKindBytesChanged:
        begin
          FEditor.WriteBuffer(FRedoPointer^.Buffer,
            FRedoPointer^.Pos, FRedoPointer^.Count);
          SetEditorStateFromRedoRec(FRedoPointer^.Count = 2);
        end;
      ufKindByteRemoved:
        begin
          FEditor.InternalDelete(FRedoPointer^.Pos,
            FRedoPointer^.Pos + FRedoPointer^.Count, -1, 0);
          SetEditorStateFromRedoRec;
        end;
      ufKindInsertBuffer:
        begin
          FEditor.InternalInsertBuffer(PChar(@(FRedoPointer^.Buffer)),
            FRedoPointer^.Count, FRedoPointer^.Pos);
          SetEditorStateFromRedoRec;
        end;
      ufKindSelection:
        begin
          SetEditorStateFromRedoRec;
        end;
      ufKindAllData:
        begin
          FEditor.FDataStorage.Size := FRedoPointer^.Count;
          FEditor.FDataStorage.WriteBufferAt(FRedoPointer^.Buffer, 0,
            FRedoPointer^.Count);
          FEditor.CalcSizes;
          SetEditorStateFromRedoRec;
        end;
      ufKindReplace:
        begin
          FEditor.InternalDelete(FRedoPointer^.Pos,
            FRedoPointer^.Pos + FRedoPointer^.ReplCount, -1, 0);
          FEditor.InternalInsertBuffer(PChar(@(FRedoPointer^.Buffer)),
            FRedoPointer^.Count, FRedoPointer^.Pos);
          SetEditorStateFromRedoRec;
        end;
      ufKindConvert:
        begin
          FEditor.InternalDelete(FRedoPointer^.Pos,
            FRedoPointer^.Pos + FRedoPointer^.Count, -1, 0);
          FEditor.InternalInsertBuffer(PChar(@(FRedoPointer^.Buffer)),
            FRedoPointer^.Count, FRedoPointer^.Pos);
          SetEditorStateFromRedoRec;
        end;
      ufKindAppendBuffer:
        begin
          FEditor.InternalAppendBuffer(PChar(@(FRedoPointer^.Buffer)),
            FRedoPointer^.Count);
          SetEditorStateFromRedoRec;
        end;
      ufKindNibbleInsert,
        ufKindNibbleDelete:
        begin
          FEditor.FDataStorage.Size := FRedoPointer^.Count;
          FEditor.FDataStorage.WriteBufferAt(FRedoPointer^.Buffer, 0,
            FRedoPointer^.Count);
          FEditor.CalcSizes;
          SetEditorStateFromRedoRec;
        end;
    end;
  end;
end;

procedure TTHUndoStorage.ResetRedo;
begin
  FRedo.Clear;
  FRedoStep := nil;
end;

// drop the steps farthest away, never the next one
// the oldest steps go first; the newest always stays, even if it alone is larger
// than the limit: what was just undone can be redone
procedure TTHUndoStorage.LimitRedo;
var
  Limit, Sum: Int64;
  i, j: Integer;
begin
  Limit := FEditor.FMaxUndo;
  if Limit <= 0 then
    Limit := REDO_LIMIT;
  Sum := 0;
  for i := FRedo.Count - 1 downto 0 do
  begin
    Inc(Sum, TTHRedoStep(FRedo[i]).MemSize);
    if (Sum > Limit) and (i < FRedo.Count - 1) then
    begin
      // FRedo[i] and all before it
      for j := i downto 0 do
        FRedo.Delete(j);
      Break;
    end;
  end;
end;

procedure TTHUndoStorage.CreateRedo(const Rec: TTHUndoRec);
begin
  FRedoStep := TTHRedoStep.Create;
  FRedoTarget.Add(FRedoStep);
  try
    FillRedoStep(Rec);
  except
    // no memory: nothing is undone yet, and a step without data cannot be redone
    FRedoTarget.Remove(FRedoStep);
    FRedoStep := nil;
    raise;
  end;
end;

procedure TTHUndoStorage.FillRedoStep(const Rec: TTHUndoRec);
var
  LIntDataSize: Int64;
  FRedoPointer: PTHUndoRec;

  procedure AllocRedoPointer;
  begin
    FRedoStep.FRecSize := sizeof(TTHUndoRec) + sizeof(TTHBookMarks) +
      sizeof(TUndoSelRec) + LIntDataSize;
    GetMem(FRedoPointer, FRedoStep.FRecSize);
    FRedoStep.FRec := FRedoPointer;
    FRedoPointer^.Flags := [GetUndoKind(Rec.Flags)];
    FRedoPointer^.DataLen := sizeof(TTHUndoRec) + LIntDataSize;
  end;

  procedure FinishRedoPointer;
  begin
    with FRedoPointer^ do
    begin
      CurPos := FEditor.GetPosAtCursor(FEditor.Col, FEditor.Row);
      if not FEditor.FPosInCharField then
        with FEditor.GetCursorAtPos(CurPos, FEditor.FPosInCharField) do
          if (FEditor.Col - x) <> 0 then
            Include(Flags, ufFlag2ndByteCol);
      if FEditor.FPosInCharField then
        Include(Flags, ufFlagInCharField);
      if FEditor.FInsertModeOn then
        Include(Flags, ufFlagInsertMode);
      Pos := Rec.pos;
      Count := Rec.Count;
      ReplCount := Rec.ReplCount;
      CurCharset := FEditor.FCharset;
      CurBPU := FEditor.BytesPerUnit;
      if FEditor.FModified then
        Include(Flags, ufFlagModified);
    end;
    Move(FEditor.FBookmarks, PChar(FRedoPointer)[FRedoPointer^.DataLen],
      sizeof(TTHBookMarks));
    with PUndoSelRec(@(PChar(FRedoPointer)[FRedoPointer^.DataLen +
      sizeof(TTHBookMarks)]))^ do
    begin
      SelStart := FEditor.FSelStart;
      SelPos := FEditor.FSelPosition;
      SelEnd := FEditor.FSelEnd;
    end;
  end;
begin
  // simple redo, store bookmarks, selection, insertmode, col, row, charfield...
  // and bytes to save

  case GetUndoKind(Rec.Flags) of
    ufKindBytesChanged:
      begin
        LIntDataSize := Rec.Count - 1;
        AllocRedoPointer;
        if FEditor.HasChanged(Rec.Pos) then
          Include(FRedoPointer^.Flags, ufFlagByte1Changed);
        if Rec.Count = 2 then
          if FEditor.HasChanged(Rec.Pos + 1) then
            Include(FRedoPointer^.Flags, ufFlagByte2Changed);
        FEditor.ReadBuffer(FRedoPointer^.Buffer, Rec.Pos, Rec.Count);
        FinishRedoPointer;
      end;
    ufKindByteRemoved:
      begin
        LIntDataSize := 0;
        AllocRedoPointer;
        FinishRedoPointer;
      end;
    ufKindInsertBuffer,
      ufKindReplace,
      ufKindConvert:
      begin
        LIntDataSize := Rec.Count;
        AllocRedoPointer;
        FEditor.ReadBuffer(FRedoPointer^.Buffer, Rec.Pos, Rec.Count);
        FinishRedoPointer;
      end;
    ufKindSelection:
      begin
        LIntDataSize := 0;
        AllocRedoPointer;
        FinishRedoPointer;
      end;
    ufKindAllData:
      begin
        LIntDataSize := FEditor.DataSize;
        AllocRedoPointer;
        FEditor.ReadBuffer(FRedoPointer^.Buffer, 0, FEditor.DataSize);
        FinishRedoPointer;
        FRedoPointer^.Count := FEditor.DataSize;
      end;
    ufKindAppendBuffer:
      begin
        LIntDataSize := FEditor.DataSize - Rec.Pos;
        AllocRedoPointer;
        FEditor.ReadBuffer(FRedoPointer^.Buffer, Rec.Pos, FEditor.DataSize -
          Rec.Pos);
        FinishRedoPointer;
      end;
    ufKindNibbleInsert,
      ufKindNibbleDelete:
      begin
        LIntDataSize := FEditor.DataSize;
        AllocRedoPointer;
        FEditor.ReadBuffer(FRedoPointer^.Buffer, 0, FEditor.DataSize);
        FinishRedoPointer;
        FRedoPointer^.Count := LIntDataSize;
      end;
  end;
end;

function TTHUndoStorage.GetUndoKind(const Flags: TTHUndoFlags): TTHUndoFlag;
begin
  for Result := ufKindBytesChanged to ufKindAllData do
    if Result in Flags then
      Break;
end;

procedure TTHUndoStorage.MakeAllUndosModified;
var
  LIntRecOffs, iPos: Int64;
  aUR: TTHUndoRec;
  i: Integer;
begin
  for i := 0 to FRedo.Count - 1 do
    TTHRedoStep(FRedo[i]).MakeModified(i = FRedo.Count - 1);
  if size < sizeof(TTHUndoRec) then
    exit;
  Position := Size - UNDO_TAIL;

  repeat
    Read(LIntRecOffs, UNDO_TAIL);
    Seek(-LIntRecOffs, soCurrent);
    iPos := Position;
    Read(aUR, SizeOf(TTHUndoRec));
    if not (ufFlagModified in aUr.Flags)  then
    begin
      aUr.Flags := aUr.Flags + [ufFlagModified];
      Seek(-sizeof(TTHUndoRec), soCurrent);
      WriteBuffer(aUr, sizeof(TTHUndoRec));
    end;
    if iPos < UNDO_TAIL then
      Break;
    Position := iPos - UNDO_TAIL;
  until Position <= 0;
end;

procedure TTHUndoStorage.AddSelection(const APos, ACount: Int64);
var
  P: PTHUndoRec;
  PSel: PUndoSelRec;
  LIntRecOffset: Int64;
begin
  if CanUndo then
  begin
    Position := Size - UNDO_TAIL;
    Read(LIntRecOffset, UNDO_TAIL);
    Seek(-LIntRecOffset, soCurrent);
    P := Pointer(PByte(Memory) + Position);
    if not (ufFlagHasSelection in P^.Flags) then
    begin
      Size := Size + SizeOf(TUndoSelRec);
      P := Pointer(PByte(Memory) + Position);
      Include(P^.Flags, ufFlagHasSelection);
      Inc(P^.DataLen, sizeof(TUndoSelRec));
      Inc(LIntRecOffset, sizeof(TUndoSelRec));
      Seek(-UNDO_TAIL, soEnd);
      WriteBuffer(LIntRecOffset, UNDO_TAIL);
    end;
    P^.CurPos := APos;
    PSel := Pointer(PByte(Memory) + size - UNDO_TAIL - sizeof(TUndoSelRec));
    PSel^.SelStart := APos;
    if aCount = 0 then
      PSel^.SelEnd := -1
    else
      PSel^.SelEnd := APos + Acount - 1;
    PSel^.SelPos := PSel^.SelStart;
  end;
end;

function TTHUndoStorage.ReadUndoRecord(
  var aUR: TTHUndoRec; var SDescription: string): TTHUndoFlag;
var
  LIntRecOffs: Int64;
  LIntDescLen: integer;
  LIntPos: Int64;
begin
  Position := Size - UNDO_TAIL;
  Read(LIntRecOffs, UNDO_TAIL);
  Seek(-LIntRecOffs, soCurrent);
  Read(aUR, SizeOf(TTHUndoRec));
  Result := GetUndoKind(aUr.Flags);
  if ufFlagHasDescription in aUr.Flags then
  begin
    LIntPos := Position;
    try
      Position := size - UNDO_TAIL - sizeof(LIntDescLen);
      if ufFlagHasSelection in aUr.Flags then
        Seek(-sizeof(TUndoSelRec), soCurrent);
      Read(LIntDescLen, sizeof(LIntDescLen));
      Seek(-(LIntDescLen + sizeof(LIntDescLen)), soCurrent);
      SetLength(SDescription, LIntDescLen);
      Read(SDescription[1], LIntDescLen);
    finally
      Position := LIntPos;
    end;
  end
  else
    SDescription := '';
end;

function TTHUndoStorage.GetLastUndoKind: TTHUndoFlag;
var
  recUndo: TTHUndoRec;
  s: string;
begin
  Result := ReadUndoRecord(recUndo, s);
end;

{ TTHMemoryStream }

procedure TTHMemoryStream.Reserve(const ASize: Int64);
begin
  if ASize > Capacity then
    Capacity := ASize;
end;

function TTHMemoryStream.GetAddress(const Index, Count: Int64): PByte;
begin
  if (Index < 0) or ((Index+Count) > Size) then
    raise ETHHexEditor.Create(ERR_DATA_BOUNDS);
  Result := PByte(Memory) + Index;
end;

function TTHMemoryStream.GetAsHex(const APosition, ACount: Int64;
  const SwapNibbles: Boolean): string;
begin
  SetLength(Result, ACount * 2);
  if ACount > 0 then
    ConvertBinToHex(PointerAt(APosition, ACount), @Result[1], ACount, SwapNibbles);
end;

procedure TTHMemoryStream.Move(const AFromPos, AToPos, ACount: Int64);
begin
  // not MoveMemory: its length has 32 bits only
  System.Move(PointerAt(AFromPos, ACount)^, PointerAt(AToPos, ACount)^, ACount);
end;

function TTHMemoryStream.PointerAt(const APosition, ACount: Int64): Pointer;
begin
  Result := GetAddress(APosition, ACount);
end;

procedure TTHMemoryStream.ReadBufferAt(var Buffer; const APosition,
  ACount: Int64);
begin
  System.Move(GetAddress(APosition, ACount)^, Buffer, ACount);
end;

const
  MemoryDelta = $8000;

function TTHMemoryStream.Realloc(var NewCapacity: PtrInt): Pointer;
begin
  CheckDataSize(NewCapacity);
  // small steps: TMemoryStream grows by a quarter, too much for large files
  NewCapacity := Align(NewCapacity, MemoryDelta);
  Result := Memory;
  if NewCapacity <> Capacity then
    ReallocMem(Result, NewCapacity);
end;

procedure TTHMemoryStream.Translate(FromSet, ToSet: TTHCharset;
  const APosition, ACount: Int64);
begin
  if ACount > 0 then
    TranslateBytes(FromSet, ToSet, PointerAt(APosition, ACount), ACount);
end;

procedure TTHMemoryStream.WriteBufferAt(const Buffer; const APosition,
  ACount: Int64);
begin
  System.Move(Buffer, GetAddress(APosition, ACount)^, ACount);
end;

{ TTHBitArray }

procedure TTHBitArray.SetSize(const Value: Int64);
var
  LIntWords, LIntOld, LIntLoop: PtrInt;
begin
  if Value = FSize then
    Exit;
  if Value <= 0 then
  begin
    FWords := nil;
    FSize := 0;
    Exit;
  end;
  LIntWords := PtrInt((Value + 63) shr 6); // the words are held in memory
  LIntOld := Length(FWords);
  SetLength(FWords, LIntWords);
  // new words start empty
  for LIntLoop := LIntOld to LIntWords - 1 do
    FWords[LIntLoop] := 0;
  // bits behind the new end are cleared, so growing again finds them empty
  if (Value < FSize) and ((Value and 63) <> 0) then
    FWords[LIntWords - 1] := FWords[LIntWords - 1] and
      ((QWord(1) shl (Value and 63)) - 1);
  FSize := Value;
end;

function TTHBitArray.GetBit(const Index: Int64): Boolean;
begin
  if (Index < 0) or (Index >= FSize) then
    Result := False
  else
    Result := (FWords[Index shr 6] and (QWord(1) shl (Index and 63))) <> 0;
end;

procedure TTHBitArray.SetBit(const Index: Int64; const Value: Boolean);
begin
  if Index < 0 then
    Exit;
  if Index >= FSize then
    SetSize(Index + 1);
  if Value then
    FWords[Index shr 6] := FWords[Index shr 6] or (QWord(1) shl (Index and 63))
  else
    FWords[Index shr 6] := FWords[Index shr 6] and not (QWord(1) shl (Index and 63));
end;

end.
