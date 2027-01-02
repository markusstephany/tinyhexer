(*
  Tiny Hexer - TTHHexEditorEx, TTHHexEditor with clipboard, drag and drop and printing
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
  - Bogdan Ureche for reporting an integer overflow when moving the cursor over a large selection
  - Heybirder for reporting that delphi 6 has not TStringList.ValueFromIndex property
  - Magnus Flysjö for his Delphi2006 package and the updated MPDELVER.INC file
*)

// the names of the clipboard formats are not translated

unit THHexEditorEx;

{$MODE DELPHI}
{$ASMMODE INTEL}

interface

uses
  Windows, Messages, SysUtils, Classes, Controls, Forms,
  THHexEditor, THCharsets, ActiveX, Graphics, Printers,LclMetafile, // TMetaFile
 
  clipbrd,
  ShlObj, Menus, THClipGate;

type
  TTHPublicProps = array[0..71] of string;

const
  TH_PUBLIC_PROPS: TTHPublicProps = (
    'ShowRuler',
    'DrawGutter3D',
    'CreateBackup',
    'BackupExtension',
    'OleDragDrop',
    'ClipboardAsHexText',
    'FlushClipboardAtShutDown',
    'SupportsOtherClipFormats',
    'UseEditorFontForPrinting',
    'ZoomOnWheel',
    'BytesPerRow',
    'BytesPerColumn',
    'CharsetId',
    'OffsetFormat',
    'CaretKind',
    'FocusFrame',
    'SwapNibbles',
    'MaskChar',
    'NoSizeChange',
    'AllowInsertMode',
    'DrawGridLines',
    'ReadOnlyView',
    'HideSelection',
    'GraySelectionIfNotFocused',
    'GutterWidth',
    'MaxUndo',
    'InsertMode',
    'HexLowerCase',
    'Colors.Background',
    'Colors.ChangedBackground',
    'Colors.ChangedText',
    'Colors.CursorFrame',
    'Colors.NonFocusCursorFrame',
    'Colors.Offset',
    'Colors.OddColumn',
    'Colors.EvenColumn',
    'Colors.CurrentOffsetBackground',
    'Colors.OffsetBackGround',
    'Colors.CurrentOffset',
    'Colors.ActiveFieldBackground',
    'Colors.Grid',
    'PrintFont.Charset',
    'PrintFont.Color',
    'PrintFont.Name',
    'PrintFont.Size',
    'PrintFont.Style',
    'PrintOptions.MarginLeft',
    'PrintOptions.MarginTop',
    'PrintOptions.MarginRight',
    'PrintOptions.MarginBottom',
    'PrintOptions.PageHeader',
    'PrintOptions.PageFooter',
    'PrintOptions.Flags',
    'Font.Charset',
    'Font.Color',
    'Font.Name',
    'Font.Size',
    'Font.Style',
    'BytesPerUnit',
    'RulerBytesPerUnit',
    'ShowPositionIfNotFocused',
    '', // not used
    '', // not used
    'BytesPerBlock',
    'SeparateBlocksInCharField',
    'FindProgress',
    'RulerNumberBase',
    'Colors.ValueEditFore',
    'Colors.ValueEditBack',
    'Colors.CompareFore',
    'Colors.CompareBack',
    'AutoBytesPerRow'
    );
const
    THPROP_ShowRuler=                                 0;
    THPROP_DrawGutter3D=                              1;
    THPROP_CreateBackup=                              2;
    THPROP_BackupExtension=                           3;
    THPROP_OleDragDrop=                               4;
    THPROP_ClipboardAsHexText=                        5;
    THPROP_FlushClipboardAtShutDown=                  6;
    THPROP_SupportsOtherClipFormats=                  7;
    THPROP_UseEditorFontForPrinting=                  8;
    THPROP_ZoomOnWheel=                               9;
    THPROP_BytesPerRow=                              10;
    THPROP_BytesPerColumn=                           11;
    THPROP_CharsetId=                                12;
    THPROP_OffsetFormat=                             13;
    THPROP_CaretKind=                                14;
    THPROP_FocusFrame=                               15;
    THPROP_SwapNibbles=                              16;
    THPROP_MaskChar=                                 17;
    THPROP_NoSizeChange=                             18;
    THPROP_AllowInsertMode=                          19;
    THPROP_DrawGridLines=                            20;
    THPROP_ReadOnlyView=                             21;
    THPROP_HideSelection=                            22;
    THPROP_GraySelectionIfNotFocused=                23;
    THPROP_GutterWidth=                              24;
    THPROP_MaxUndo=                                  25;
    THPROP_InsertMode=                               26;
    THPROP_HexLowerCase=                             27;
    THPROP_Colors_Background=                        28;
    THPROP_Colors_ChangedBackground=                 29;
    THPROP_Colors_ChangedText=                       30;
    THPROP_Colors_CursorFrame=                       31;
    THPROP_Colors_NonFocusCursorFrame=               32;
    THPROP_Colors_Offset=                            33;
    THPROP_Colors_OddColumn=                         34;
    THPROP_Colors_EvenColumn=                        35;
    THPROP_Colors_CurrentOffsetBackground=           36;
    THPROP_Colors_OffsetBackGround=                  37;
    THPROP_Colors_CurrentOffset=                     38;
    THPROP_Colors_ActiveFieldBackground=             39;
    THPROP_Colors_Grid=                              40;
    THPROP_PrintFont_Charset=                        41;
    THPROP_PrintFont_Color=                          42;
    THPROP_PrintFont_Name=                           43;
    THPROP_PrintFont_Size=                           44;
    THPROP_PrintFont_Style=                          45;
    THPROP_PrintOptions_MarginLeft=                  46;
    THPROP_PrintOptions_MarginTop=                   47;
    THPROP_PrintOptions_MarginRight=                 48;
    THPROP_PrintOptions_MarginBottom=                49;
    THPROP_PrintOptions_PageHeader=                  50;
    THPROP_PrintOptions_PageFooter=                  51;
    THPROP_PrintOptions_Flags=                       52;
    THPROP_Font_Charset=                             53;
    THPROP_Font_Color=                               54;
    THPROP_Font_Name=                                55;
    THPROP_Font_Size=                                56;
    THPROP_Font_Style=                               57;
    THPROP_BytesPerUnit=                             58;
    THPROP_RulerBytesPerUnit=                        59;
    THPROP_ShowPositionIfNotFocused=                 60;
    THPROP_BytesPerBlock=                            63;
    THPROP_SeparateBlocksInCharField=                64;
    THPROP_FindProgress=                             65;
    THPROP_RulerNumberBase=                          66;
    THPROP_Colors_ValueEditFore=                     67;
    THPROP_Colors_ValueEditBack=                     68;
    THPROP_Colors_CompareFore=                       69;
    THPROP_Colors_CompareBack=                       70;
    THPROP_AutoBytesPerRow=                          71;

  { the property (index in TH_PUBLIC_PROPS) of each colour role }
  EDITOR_COLOR_PROPS: array[TTHEditorColorRole] of Integer = (THPROP_Font_Color,
    THPROP_Colors_Background, THPROP_Colors_ActiveFieldBackground, THPROP_Colors_ChangedText,
    THPROP_Colors_ChangedBackground, THPROP_Colors_CursorFrame,
    THPROP_Colors_NonFocusCursorFrame, THPROP_Colors_Offset, THPROP_Colors_OffsetBackGround,
    THPROP_Colors_CurrentOffset, THPROP_Colors_CurrentOffsetBackground,
    THPROP_Colors_EvenColumn, THPROP_Colors_OddColumn, THPROP_Colors_Grid,
    THPROP_Colors_ValueEditFore, THPROP_Colors_ValueEditBack, THPROP_Colors_CompareFore,
    THPROP_Colors_CompareBack);

type
  // is data dropped or pasted
  TTHOLEOperation = (oleDrop, oleClipboard);

  // available clipboard / IDataObject formats
  TClipFormats = array of TClipFormat;

  // ole drop handler class
  TTHDropTarget = class;

  // persistent print options
  TTHPrintOptions = class;

  (* print option flags:
    - pfSelectionOnly: only print data currently selected
    - pfSelectionBold: render the current selection using either a bold font or inverted colors (if pfSelectionOnly isn't set)
    - pfMonochrome: don't use colors, print/preview black on white
    - pfUseBackgroundColor: fill the margin rect with the editor's background color (if pfMonochrome isn't set)
    - pfCurrentViewOnly: just print the data currently displayed
    - pfIncludeRuler: draw the ruler at every page's top
  *)
  TTHPrintFlag = (pfSelectionOnly, pfSelectionBold, pfMonochrome,
    pfUseBackgroundColor, pfCurrentViewOnly, pfIncludeRuler);
  TTHPrintFlags = set of TTHPrintFlag;

  // print header/footer
  TTHPrintHeaders = array[0..1] of string;

  (* this event is called when PropertiesAsString is read or written. TTHHexEditorEx
    has a fixed list of properties that can be read/written using PropertiesAsString.
    you can exclude some of the properties by setting IsPublic to False.
  *)
  TTHQueryPublicPropertyEvent = procedure(Sender: TObject; const PropertyIndex:
    integer;
    var IsPublic: boolean) of object;

  // enhanced hex editor
  TTHHexEditorEx = class(TCustomTHHexEditor)
  private
    FCreateBackups: boolean;
    FEditShortCuts: boolean;
    FBackupFileExt: string;
    FOleDragDrop: boolean;
    FDropTarget: TTHDropTarget;
    FOleFormat: array[TTHOLEOperation] of TClipFormat;
    FOleDragging, FOleStartDrag: boolean;
    FOleDragX, FOleDragY: integer;
    FOleWasTarget: boolean;
    FPrintOptions: TTHPrintOptions;
    FPrintColors: string;
    FPrintPages: integer;
    FPrintFont: TFont;
    FUseEditorFontForPrinting: boolean;
    FClipboardAsHexText: boolean;
    FClipData: IDataObject;
    FClipTry: Integer;                // of the paste command, see ClipRetry
    FFlushClipboardAtShutDown: boolean;
    FSupportsOtherClipFormats: boolean;
    FOffsetPopupMenu: TPopupMenu;
    FZoomOnWheel: boolean;
    FPaintUpdateCounter: integer;
    FOnQueryPublicProperty: TTHQueryPublicPropertyEvent;
    FHasDoubleClicked: boolean;
    FBookmarksNoChange: boolean;
    FCreateUndoOnUndoUpdate: boolean;
    // the bracket (UndoBeginUpdate): its step is not made yet, is made and the
    // data were changed since
    FStepPending, FStepMade, FStepChanged: Boolean;
    FStepDescription: string;
    procedure MakeBracketStep;
    procedure SetOleDragDrop(const Value: boolean);
    // the paste command may come, see ClipPeek; without waiting
    function PasteState(out AData: IDataObject): TClipFound;
    // the same, but waits while another program has the clipboard open
    function WaitPasteState(out AData: IDataObject): TClipFound;
    function OLEHasSupportedFormat(const dataObj: IDataObject;
      const Formats: array of TClipFormat; var Format: TClipFormat; out Busy: Boolean): boolean;
    function GetMyOLEFormats: TClipFormats;
    procedure WMDestroy(var Message: TWMDestroy); message WM_DESTROY;
    procedure SetPrintOptions(const Value: TTHPrintOptions);
    function PrintToCanvas(ACanvas: TCanvas; const APage: integer;
      const AMargins: TRect): integer;
    function PrinterMarginRect: TRect;
    procedure SetPrintFont(const Value: TFont);
    procedure SetOffsetPopupMenu(const Value: TPopupMenu);
    function GetOffsetPopupMenu: TPopupMenu;
    function GetBookmarksAsString: string;
    procedure SetBookMarksAsString(Value: string);
  protected
    // the selected data for another program; lives longer than the editor
    function CopyObject: IDataObject;
    procedure BeforeChange; override;
    function GetPropertiesAsString: string; virtual;
    procedure SetPropertiesAsString(const Value: string); virtual;
    function IsPropPublic(Prop: integer): boolean;
    procedure Notification(AComponent: TComponent; Operation: TOperation);
      override;
    // OffsetPopupMenu over the offset column and the ruler
    procedure DoContextPopup(MousePos: TPoint; var Handled: boolean); override;
    // the shortcuts of the editor, see EditShortCuts
    procedure KeyDown(var Key: word; Shift: TShiftState); override;
    // overwrite mouse wheel for zooming
    function DoMouseWheelDown(Shift: TShiftState; MousePos: TPoint): boolean;
      override;
    // overwrite mouse wheel for zooming
    function DoMouseWheelUp(Shift: TShiftState; MousePos: TPoint): boolean;
      override;
    // create backups in savefile
    procedure PrepareOverwriteDiskFile; override;
    // overwrite mouse handling for ole drag and drop
    procedure MouseMove(Shift: TShiftState; X, Y: integer); override;
    // overwrite mouse handling for ole drag and drop
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
      override;
    // overwrite mouse handling for ole drag and drop
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y:
      integer);
      override;
    // reset drop target's HWND
    procedure CreateWnd; override;
    // supported dnd/clipboard data available?
    function SupportsOLEData(const dataObj: IDataObject; const grfKeyState:
      longint; const pt: TPoint; var dwEffect: longint; const Operation:
      TTHOLEOperation): HRESULT;
    // insert ole-dropped data
    function InsertOLEData(const dataObj: IDataObject; const grfKeyState:
      longint; const pt: TPoint; var dwEffect: longint; const Operation:
      TTHOLEOperation): HRESULT;
    // one undo step; APos: before the selection is taken away
    procedure MoveSelection(AData: PChar; const ACount: Int64; APos: Int64);
    // modify drageffect depending on key states and data format
    function ModifyOLEDropEffect(const grfKeyState: longint; const pt: TPoint;
      var dwEffect: longint): HRESULT;
    procedure Paint; override;
    // doubleclick handler for unit selection
    procedure DblClick; override;
    // override to avoid much updates when using setbookmarksasstring
    procedure BookmarkChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function BackupName(const AFileName: string): string; override;
    procedure WriteBuffer(const Buffer; const Index, Count: Int64); override;

    (* if set to True (default is False), an undo record is automatically created before the
      first change between UndoBegin- and UndoEndUpdate *)
    property CreateUndoOnUndoUpdate: boolean read FCreateUndoOnUndoUpdate write
      FCreateUndoOnUndoUpdate;
    (* each call to BeginUpdate increments an internal counter that prevents from repainting
       (see also EndUpdate)
    *)
    function BeginUpdate: integer;
    (* each call to EndUpdate decrements an internal counter that prevents from repainting.
       the return value is the value of this counter. if the counter is reset to zero,
       repainting is permitted again (see also BeginUpdate)
    *)
    function EndUpdate: integer;
    (* each call to UndoBeginUpdate increments an internal counter that prevents using
       undo storage and also disables undo functionality (see also UndoEndUpdate)
    *)
    function UndoBeginUpdate(const StrUndoDesc: string = ''): integer;
      reintroduce;
    (* each call to UndoEndUpdate decrements an internal counter that prevents using
       undo storage and also disables undo functionality. the return value is the value
       of this counter. if the counter is reset to zero, undo creation is permitted again
       (see also UndoBeginUpdate)
    *)
    function UndoEndUpdate: integer; override;
    procedure ResetUndo; override;
    procedure PrepareForeignWrite; override;
    // create an undo for a range of bytes
    procedure CreateRangeUndo(const aStart, aCount: Int64; sDesc: string);
    // is pasting from clipboard possible?
    function CanPaste: boolean;
    // is copying to clipboard possible?
    function CanCopy: boolean;
    // is cutting to clipboard possible?
    function CanCut: boolean;
    // copy selection to clipboard
    function CBCopy: boolean;
    // cut selection to clipboard
    function CBCut: boolean;
    // paste clipboard's contents over current selection
    function CBPaste: boolean;
    // do we own the clipboard data?
    function OwnsClipBoard: boolean;
    // flush or empty the clipboard (if we own the IDataObject)
    procedure ReleaseClipboard(const Flush: boolean);
    // save to file (overwrite)
    procedure Save;
    (* creates a TMetaFile object and renders the specified page
       on its canvas. Freeing of the TMetaFile is up to the caller!
    *)
    function PrintPreview(const Page: integer): TMetaFile;
    (* print the given page to the default printer.
      Printer.BeginDoc, Printer.NewPage and Printer.EndDoc must be issued by the caller!
    *)
    procedure Print(const Page: integer);
    // get the number of pages to print
    function PrintNumPages: integer;
    // paste data (in clipboardmanner: check current selection and so on)
    procedure PasteData(P: Pointer; const ACount: Int64; const UndoDesc: string
      = '');
    // get/set bookmarks as text (for storing in registry, ini-file)
    // sets all bookmarks; False: no such text, nothing is changed
    function TryBookmarks(const Value: string): Boolean;
    property BookMarksAsString: string read GetBookmarksAsString write
      SetBookMarksAsString;
    // get/set properties as text (for storing in registry, ini-file)
    property PropertiesAsString: string read GetPropertiesAsString write
      SetPropertiesAsString;
  published
    // ctrl+a/c/x/v/z and ctrl+shift+z are handled by the editor; False
    // leaves them to the shortcuts of the program, which can be changed
    property EditShortCuts: boolean read FEditShortCuts write FEditShortCuts default True;
    // create a backup on save ? (see also BackupExtension)
    property CreateBackup: boolean read FCreateBackups write FCreateBackups
      default True;
    // add this extension to the file if making backups, see CreateBackup
    property BackupExtension: string read FBackupFileExt write FBackupFileExt;
    (* if set To True, OLE drag and drop will be used automatically when dragging starts
       or supported OLE data has been dropped on the hex editor
    *)
    property OleDragDrop: boolean read FOleDragDrop write SetOleDragDrop default
      False;
    // if set to True, CF_TEXT on the clipboard will be treated as hex formatted text
    property ClipboardAsHexText: boolean read FClipboardAsHexText write
      FClipboardAsHexText default False;
    // flush or empty clipboard at shutdown
    property FlushClipboardAtShutDown: boolean read FFlushClipboardAtShutDown
      write FFlushClipboardAtShutDown default False;
    // do we support other formats than CF_THHEXEDITOR and CF_HDROP?
    property SupportsOtherClipFormats: boolean read FSupportsOtherClipFormats
      write FSupportsOtherClipFormats default True;
    // print/preview options, see TTHPrintOptions
    { colours for printing and the print preview, in the form of the colour
      lines of PropertiesAsString (EditorColorPart); empty, or the background
      colour printed (pfUseBackgroundColor): the colours of the editor. So
      the dark design is not put on white paper }
    property PrintColors: string read FPrintColors write FPrintColors;
    property PrintOptions: TTHPrintOptions read FPrintOptions write
      SetPrintOptions;
    // print using this font
    property PrintFont: TFont read FPrintFont write SetPrintFont;
    // if set to True, the editor's font will be used for printing
    property UseEditorFontForPrinting: boolean read FUseEditorFontForPrinting
      write FUseEditorFontForPrinting default True;
    (* if this property is assigned to a TPopupMenu, it will be shown on right clicking
      the offset display pane. then the normal PopupMenu will open on right
      clicking the character and hex pane.
    *)
    property OffsetPopupMenu: TPopupMenu read GetOffsetPopupMenu write
      SetOffsetPopupMenu;
    // auto-zoom on mouse wheel?
    property ZoomOnWheel: boolean read FZoomOnWheel write FZoomOnWheel default
      True;
    (* this event is called when PropertiesAsString is read or written.
       (see TTHQueryPublicPropertyEvent)
    *)
    property OnQueryPublicProperty: TTHQueryPublicPropertyEvent read
      FOnQueryPublicProperty write FOnQueryPublicProperty;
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
    property OnKeyPress;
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

    property AutoBytesPerRow;
    property BytesPerRow;
    property BytesPerColumn;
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
    property OnReadOnlyChanged;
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

  // ole drop target class
  TTHDropTarget = class(TInterfacedObject, IDropTarget)
  private
    FEditor: TTHHexEditorEx;
    FEditorHandle: THandle;
    FActive: boolean;
    FNoSupport: boolean; // what is dragged in cannot be dropped here
    procedure SetActive(const Value: boolean);
    function Refused: boolean;
  public
    constructor Create(Editor: TTHHexEditorEx);
    // the end of the editor; the object lives until its last reference is
    // gone, others (ole) may still have one
    procedure Detach;
    // grfKeyState and dwEffect are DWORD in the ActiveX unit of fpc (longint in delphi)
    function DragEnter(const dataObj: IDataObject; grfKeyState: longword; pt:
      TPoint; var dwEffect: longword): HResult; stdcall;
    function DragOver(grfKeyState: longword; pt: TPoint; var dwEffect: longword):
      HResult; stdcall;
    function DragLeave: HResult; stdcall;
    function Drop(const dataObj: IDataObject; grfKeyState: longword; pt: TPoint;
      var dwEffect: longword): HResult; stdcall;
    property Active: boolean read FActive write SetActive;
  end;

  // print / preview options
  TTHPrintOptions = class(TPersistent)
  private
    FMargins: TRect;
    FHeaders: TTHPrintHeaders;
    FFlags: TTHPrintFlags;
    function GetHeader(const Index: integer): string;
    function GetMargin(const Index: integer): integer;
    procedure SetHeader(const Index: integer; const Value: string);
    procedure SetMargin(const Index, Value: integer);
  public
    constructor Create;
    procedure Assign(Source: TPersistent); override;
  published
    // left margin in Millimeters
    property MarginLeft: integer index 1 read GetMargin write SetMargin;
    // top margin in Millimeters
    property MarginTop: integer index 2 read GetMargin write SetMargin;
    // right margin in Millimeters
    property MarginRight: integer index 3 read GetMargin write SetMargin;
    // bottom margin in Millimeters
    property MarginBottom: integer index 4 read GetMargin write SetMargin;
    (* this line will be rendered on top of the printed page, some characters have special meanings:
       - the string may contain three parts separated by a "|" (pipe) character (left|center|right)
       - each part knows some special variables:

       %f: substituted with the filename part of the editor's filename
       %F: substituted with the expanded name of the editor's filename
       %p: substituted with the number of the current page
       %P: substituted with the number of pages
       %t: substituted with the current time
       %d: substituted with the current date
       %>: substituted with the long description of the editor's current Translation
       %<: substituted with the short description of the editor's current Translation

    *)
    property PageHeader: string index 0 read GetHeader write SetHeader;
    // this line will be rendered on the bottom of the printed page (see PageHeader)
    property PageFooter: string index 1 read GetHeader write SetHeader;
    (* printing flags:
      - pfSelectionOnly: only print data currently selected
      - pfSelectionBold: render the current selection using either a bold font or inverted colors (if pfSelectionOnly isn't set)
      - pfMonochrome: don't use colors, print/preview black on white
      - pfUseBackgroundColor: fill the margin rect with the editor's background color (if pfMonochrome isn't set)
      - pfCurrentViewOnly: just print the data currently displayed
    *)
    property Flags: TTHPrintFlags read FFlags write FFlags;
  end;

procedure THSetHexClipboardData(Data: Pointer; DataSize: integer; ScrapFileName:
      string; TextAsHex, SwapNibbles: boolean);

  // default print margins
const
  TH_DEF_PRINT_MARGINS: TRect = (Left: 20; Top: 15; Right: 25; Bottom: 25);

function GetTHHexEditorClipboardData(var sData: string): boolean;

{ the colour lines (Colors.*) of a property string of the editor }
function EditorColorPart(const Props: string): string;

{ Props with its colour lines replaced by those in Colors }
function EditorReplaceColors(const Props, Colors: string): string;

{ the colour lines (PropertiesAsString) of a colour table, in the order of
  the roles }
function EditorColorLines(const T: TTHEditorColorTable): string;

{ the colours of the hex view in the dark theme, as colour lines }
function DarkEditorColors: string;

{ the colours of the hex view in the light theme, as colour lines; fixed
  values, no system colours (the theme engine maps those in the dark theme) }
function LightEditorColors: string;

{ the colour lines of Base, those in Over put over them; system colours in
  Over are left out (they follow the theme engine, not the colour set) }
function EditorMergeColors(const Base, Over: string): string;

{ the colour lines of Colors that differ from those of Base (the own colours
  of a file over the colour set of a design) }
function EditorColorDiff(const Colors, Base: string): string;

var
  { paste without asking when several formats fit: the one the dialog
    offers first (batch mode, nobody to ask) }
  ClipFormatNoDialog: Boolean = False;

type
  { asks which of several formats is pasted. Names: what can be chosen, a text
    has an object; Index: the one offered, then the chosen one; HexText: read
    a text as hex text }
  TSelectClipFormat = function(Names: TStrings; var Index: Integer; var HexText: Boolean): Boolean;

var
  // the dialog for it (fdlgPasteFormat); without one as with ClipFormatNoDialog
  SelectClipFormatDialog: TSelectClipFormat = nil;

var
  // dragged data may not change any editor for now, e.g. while a macro is recorded
  DataDragLocked: function: Boolean = nil;

// something is left of it at the end of a file name; a dot before it may be missing
function IsBackupExtension(const AExt: string): Boolean;

implementation

uses
  ShellAPI, ComObj, TypInfo, StrUtils, RTLConsts, Variants, LazUTF8, // utf-8 for the lcl canvas
  THStreamIO, THAnsiText, THAccessible, THFileGate;

function DragLocked: Boolean;
begin
  Result := Assigned(DataDragLocked) and DataDragLocked();
end;


const
  // Clipbrd of the lcl hides these names with functions that return
  // other values (CF_Text = CF_UNICODETEXT); meant are the windows constants
  CF_TEXT = Windows.CF_TEXT;
  CF_BITMAP = Windows.CF_BITMAP;
  CF_METAFILEPICT = Windows.CF_METAFILEPICT;

resourcestring

  // error messages
  ERR_NOFILE = 'No filename specified';
  ERR_INVALID_PAGE = 'Invalid page index';
  ERR_PRINTING_FAILED = 'Printing failed';
  ERR_CB_HALF_BYTE = 'The hex text in the clipboard has an odd number of hexadecimal digits.';
  ERR_BACKUP_DELETE = 'Cannot delete previous backup %s. (%s)';
  ERR_BACKUP_CREATE = 'Cannot create backup %s. (%s)';

  // additional undo descriptions
  UNDO_PASTECB = 'Paste from clipboard';
  UNDO_CUTCB = 'Cut to clipboard';
  UNDO_DROPPED = 'Data dropped';
  UNDO_MOVED = 'Data moved';

  // when data dropped to explorer, give it this filename; first %s filename w/o ext, (second %s original file ext)
  STR_SCRAPFILE = 'Dump of %s.bin';

const
  // registered name of the own clipboard format. it must stay the same: through it
  // data are exchanged with other versions
  TH_CF = 'TMPHexeditorEx Clipboard Format';

  // predefined clipboard format names
  STR_CF_TEXT = 'Text';
  STR_CF_BITMAP = 'Bitmap Picture';
  STR_CF_METAFILEPICT = 'Metafile Picture';
  STR_CF_SYLK = 'Microsoft Symbolic Link (SYLK) data';
  STR_CF_DIF = 'Software Arts'' Data Interchange Format';
  STR_CF_TIFF = 'Tagged Image File Format (TIFF) Picture';
  STR_CF_OEMTEXT = 'OEM Text';
  STR_CF_DIB = 'Device Independent Bitmap Picture';
  STR_CF_PALETTE = 'Color Palete';
  STR_CF_PENDATA = 'Pen Data';
  STR_CF_RIFF = 'RIFF Audio Data';
  STR_CF_WAVE = 'Wave Audio';
  STR_CF_UNICODETEXT = 'Unicode Text';
  STR_CF_ENHMETAFILE = 'Enhanced Metafile Picture';
  STR_CF_HDROP = 'File List';
  STR_CF_LOCALE = 'Text Locale';

type
  // my clipboard data struct
  PClipData = ^TClipData;
  TClipData = packed record
    Signature: DWORD;
    Version: DWORD;
    Size: integer;
    Data: array[0..0] of char;
  end;

  // the same for data over 2 GB (version CLIP_VER64)
  PClipData64 = ^TClipData64;
  TClipData64 = packed record
    Signature: DWORD;
    Version: DWORD;
    Size: Int64;
    Data: array[0..0] of char;
  end;

  PRegEditHexData = ^TRegEditHexData;
  TRegEditHexData = packed record
    Size: integer;
    Data: array[0..0] of char;
  end;

const
  // signature of own format clipboard data
  CLIP_SIG = $4854504D; // MPTH;
  // version of own format clipboard data
  CLIP_VER = $00010001;
  // version of own format clipboard data over 2 GB (64 bit size); smaller data
  // keep the old version, so older versions can still paste them
  CLIP_VER64 = $00020001;

  // initial file extension of backups
  BACKUP_EXT = '.bak';

  // not so predefined common/known clipboard format names
  CFSTR_LOGICALPERFORMEDDROPEFFECT = 'Logical Performed DropEffect';
  CFSTR_REGEDIT_HEXDATA = 'RegEdit_HexData';
  CFSTR_HTML = 'HTML Format';

var
  // custom/ shell CF format
  CF_THHEXEDITOR,
    CF_FILECONTENTS,
    CF_PERFORMEDDROPEFFECT,
    CF_LOGICALPERFORMEDDROPEFFECT,
    CF_FILEDESCRIPTOR,
    CF_FILEDESCRIPTORW,
    CF_HTML,
    CF_REGEDIT_HEXDATA: TClipFormat;

type
  // private idataobject format enumerator
  TFormatEnum = class
  private
    FFormats: array of TFormatETC;
    FBusy: Boolean;
  public
    constructor Create(const dataObject: IDataObject);
    { waits while another program has the clipboard open, see ClipRetry }
    constructor CreateWait(const dataObject: IDataObject; var ATry: Integer);
    destructor Destroy; override;
    function HasFormat(const cfFormat: TClipFormat): boolean;
    function GetFormatETC(const cfFormat: TClipFormat): TFormatETC;
    // the clipboard was open elsewhere, the formats are not known
    property Busy: Boolean read FBusy;
  end;

const
  // number of clip formats that we can provide
  MY_SUPPORTED_FORMATS = 7;
  // a text with more bytes is not left on the clipboard as unicode, see ReleaseClipboard
  MAX_UNICODE_AT_END = 16 * 1024 * 1024;

type
  // ole "public" format enumerator for own data
  // the ole interfaces of fpc take longword/ULONG where delphi has longint
  TTHEnumFormatETC = class(TInterfacedObject, IEnumFormatETC)
  private
    FFormats: packed array[0..MY_SUPPORTED_FORMATS - 1] of TFormatETC;
    FIndex, FCount: integer;
    FNoUnicode: Boolean;
  public
    constructor Create(ANoUnicode: Boolean);
    function Next(celt: longword; out elt: TFormatEtc; pceltFetched: PULong): HResult;
      stdcall;
    function Skip(celt: longword): HResult; stdcall;
    function Reset: HResult; stdcall;
    function Clone(out Enum: IEnumFormatEtc): HResult; stdcall;
  end;

  // ole drop source
  TTHDropSource = class(TInterfacedObject, IDropSource)
  public
    function QueryContinueDrag(fEscapePressed: BOOL; grfKeyState: longword):
      HResult; stdcall;
    function GiveFeedback(dwEffect: longword): HResult; stdcall;
  end;

  // ole data container
  TTHDataObject = class(TInterfacedObject, IDataObject)
  private
    FData: Pointer;
    FDataSize: Int64;
    FFileName: string;
    FHasDropEffect: boolean;
    FDropEffect: cardinal;
    FTextAsHex: boolean;
    FSwapNibbles: boolean;
    FCharset: TTHCharset;
    // no CF_UNICODETEXT: windows makes one of CF_TEXT when it is asked for
    FNoUnicode: Boolean;
    function UnicodeEnd: Int64;
    function UnicodeIsLarge: Boolean;
    function UnicodeText(out AMem: HGLOBAL): HResult;
  public
    // ACharset: what the text is made with, the one of the character pane
    constructor Create(Data: Pointer; DataSize: Int64; ScrapFileName:
      string; TextAsHex, SwapNibbles: boolean; ACharset: TTHCharset);
    constructor CreateFromStream(Stream: TStream; Position, DataSize: Int64;
      ScrapFileName: string; TextAsHex, SwapNibbles: boolean; ACharset: TTHCharset);
    procedure BeforeDestruction; override;
    function GetData(const formatetcIn: TFormatEtc; out medium: TStgMedium):
      HResult; stdcall;
    function GetDataHere(const formatetc: TFormatEtc; out medium: TStgMedium):
      HResult; stdcall;
    function QueryGetData(const formatetc: TFormatEtc): HResult; stdcall;
    function GetCanonicalFormatEtc(const formatetc: TFormatEtc; out
      formatetcOut: TFormatEtc): HResult; stdcall;
    function SetData(const formatetc: TFormatEtc; var medium: TStgMedium;
      fRelease: BOOL): HResult; stdcall;
    function EnumFormatEtc(dwDirection: longword; out enumFormatEtc:
      IEnumFormatEtc): HResult; stdcall;
    function DAdvise(const formatetc: TFormatEtc; advf: longword; const advSink:
      IAdviseSink; out dwConnection: longword): HResult; stdcall;
    function DUnadvise(dwConnection: longword): HResult; stdcall;
    function EnumDAdvise(out enumAdvise: IEnumStatData): HResult; stdcall;
  end;

  // draw hex on canvas
  TTHCanvasPrinter = class(TObject)
  private
    FMargins: TRect;
    FHeaders,
      FPrintHeaders: TTHPrintHeaders;
    FLinesPerPage: integer;
    FFlags: TTHPrintFlags;
    FPages: integer;
    FEditor: TTHHexEditorEx;
    FCanvas: TCanvas;
    // the colours on paper: those of the editor, or its PrintColors
    FColors: TTHColors;
    FOwnColors: Boolean;
    FFontColor: TColor;
    function GetLinesPerPage: integer;
    function BuildHeader(const S: string; const Page: integer): string;
  protected
    function DrawOrCalc(const JustCalc: boolean; const Page: integer): integer;
  public
    constructor Create(AEditor: TTHHexEditorEx; ACanvas: TCanvas; AFlags:
      TTHPrintFlags; AMargins: TRect; AHeaders: TTHPrintHeaders);
    destructor Destroy; override;
    procedure ReadPrintColors(const Lines: string);
    procedure Draw(const Page: integer);
    property LinesPerPage: integer read GetLinesPerPage;
    property Pages: integer read FPages;
  end;

var
  // most recent selected clip format
  LAST_USED_CF: integer = -1;

  // returns the stgmedium struct for a given idataobject/format specification

function GetIDataObjectData(const dataObj: IDataObject; const Format:
  TClipFormat; out Medium: TStgMedium; var ATry: Integer): HRESULT;
var
  LobjEnum: TFormatEnum;
begin
  LobjEnum := TFormatEnum.CreateWait(dataObj, ATry);
  try
    if not LobjEnum.HasFormat(Format) then
      Exit(E_FAIL);
    Result := dataObj.GetData(LobjEnum.GetFormatETC(Format), Medium);
    while ClipIsBusy(Result) do
    begin
      ClipRetry(ATry);
      Result := dataObj.GetData(LobjEnum.GetFormatETC(Format), Medium);
    end;
  finally
    LobjEnum.Free;
  end;
end;

// where the pixels begin in a bitmap without file header (header, masks,
// colours); 0: damaged
function DibPixelOffset(const PData: Pointer; const DataSize: Int64): Int64;
var
  Colours: Int64;
begin
  Result := 0;
  if DataSize < SizeOf(TBitmapCoreHeader) then
    Exit;
  if PBitmapCoreHeader(PData)^.bcSize = SizeOf(TBitmapCoreHeader) then
  begin
    Result := SizeOf(TBitmapCoreHeader);
    if PBitmapCoreHeader(PData)^.bcBitCount <= 8 then
      Inc(Result, (Int64(1) shl PBitmapCoreHeader(PData)^.bcBitCount) * SizeOf(TRGBTriple));
  end
  else if DataSize >= SizeOf(TBitmapInfoHeader) then
    with PBitmapInfoHeader(PData)^ do
    begin
      if biSize < SizeOf(TBitmapInfoHeader) then
        Exit;
      Result := biSize;
      // later headers have the masks inside
      if biSize = SizeOf(TBitmapInfoHeader) then
        case biCompression of
          BI_BITFIELDS: Inc(Result, 3 * SizeOf(DWORD));
          6 {BI_ALPHABITFIELDS}: Inc(Result, 4 * SizeOf(DWORD));
        end;
      Colours := biClrUsed;
      if (Colours = 0) and (biBitCount in [1..8]) then
        Colours := Int64(1) shl biBitCount;
      Inc(Result, Colours * SizeOf(TRGBQuad));
    end;
  if Result > DataSize then
    Result := 0;
end;

function GetSomeData(const PData: Pointer; const HGlobal: THandle; Format:
  TClipFormat; const DataSize: Int64; const UnicodeBigEndian: Boolean):
  string;
var
  LWStrTemp: widestring;
  LRecBmpHeader: TBitmapFileheader;
  LRecPalette: TMaxLogPalette;
  LIntTemp: Int64;
  LIntPixels: Int64;
  LbmpTemp: TBitmap;
  LmefTemp: TMetaFile;
  LmstData: TMemoryStream;
  LIntLoop: PtrInt;
begin
  Result := '';

  // to use case..of (cf_html is not a constant)
  if Format = CF_HTML then
    Format := CF_TEXT;

  // the size fields come from other programs: never read past the global memory
  if Format = CF_THHEXEDITOR then
  begin
    if DataSize >= SizeOf(TClipData) - 1 then
      with PClipData(PData)^ do
        if (Signature = CLIP_SIG) and (Version = CLIP_VER) then
        begin
          if (Size >= 0) and (Int64(Size) <= DataSize - (SizeOf(TClipData) - 1)) then
            SetString(Result, Data, Size);
        end
        else if (Signature = CLIP_SIG) and (Version = CLIP_VER64) and
          (DataSize >= SizeOf(TClipData64) - 1) then
          with PClipData64(PData)^ do
            if (Size >= 0) and (Size <= DataSize - (SizeOf(TClipData64) - 1)) then
              SetString(Result, Data, Size);
  end
  else if Format = CF_REGEDIT_HEXDATA then
  begin
    if DataSize >= SizeOf(TRegEditHexData) - 1 then
      with PRegEditHexData(PData)^ do
        if (Size >= 0) and (Int64(Size) <= DataSize - (SizeOf(TRegEditHexData) - 1)) then
          SetString(Result, Data, Size);
  end
  else
    case Format of
      CF_TEXT,
        CF_OEMTEXT:
          begin
            // up to the zero byte, but not past the memory
            LIntTemp := IndexByte(PByte(PData)^, DataSize, 0);
            if LIntTemp < 0 then
              LIntTemp := DataSize;
            SetString(Result, PChar(PData), LIntTemp);
          end;
      CF_UNICODETEXT:
        begin
          // up to the zero character, but not past the memory
          LIntTemp := IndexWord(PWord(PData)^, DataSize div 2, 0);
          if LIntTemp < 0 then
            LIntTemp := DataSize div 2;
          SetString(LWStrTemp, PWideChar(PData), LIntTemp);
          if UnicodeBigEndian then
          begin
            for LIntLoop := 1 to Length(LWstrTemp) do
              SwapWideChar(LWstrTemp[LIntLoop]);
          end;
{$WARNINGS OFF}
          // don't convert, get wide data as is
          SetString(Result, PChar(LWStrTemp), Length(LWStrTemp) *
            (sizeof(widechar) div sizeof(char)));
{$WARNINGS ON}
        end;
      CF_LOCALE:
        begin
          // locale id , word pointed to by the global handle
          if DataSize < sizeof(word) then
            Exit;
          SetLength(Result, sizeof(word));
          Move(PWord(PData)^, Result[1], sizeof(word));
        end;
      CF_DIB:
        begin
          // stored as bitmap without header, so prefix a bmp header
          LIntPixels := DibPixelOffset(PData, DataSize);
          if LIntPixels = 0 then
            Exit;
          FillChar(LRecBMPHeader, sizeof(LRecBMPHeader), #0);
          LRecBMPHeader.bfType := $4D42; // BM
          LRecBMPHeader.bfSize := DWORD(sizeof(LRecBMPHeader) + DataSize);
          LRecBMPHeader.bfOffBits := DWORD(sizeof(LRecBMPHeader) + LIntPixels);
          SetLength(Result, sizeof(LRecBMPHeader) + DataSize);
          Move(LRecBMPHeader, Result[1], sizeof(LRecBmpHeader));
          Move(PData^, Result[1 + sizeof(LRecBMPHeader)], DataSize);
        end;
      CF_PALETTE:
        begin
          // copy palette entries
          LIntTemp := 0;
          if (GetObject(HGlobal, sizeof(LIntTemp), @LIntTemp) <> 0) and (LIntTemp
            > 0) then
          begin
            // TMaxLogPalette holds 256 entries
            if LIntTemp > 256 then
              LIntTemp := 256;
            with LRecPalette do
            begin
              palVersion := $0300;
              palNumEntries := LIntTemp;
              GetPaletteEntries(HGlobal, 0, LIntTemp, palPalEntry);
            end;
            SetLength(Result, sizeof(TLogPalette) + ((LintTemp - 1) *
              sizeof(TPaletteEntry)));
            Move(LRecPalette, Result[1], Length(Result));
          end;
        end;
      CF_BITMAP:
        begin
          // data not stored in global mem, but as a bitmap handle
          LbmpTemp := TBitmap.Create;
          try
            LbmpTemp.Handle := CopyImage(HGlobal, IMAGE_BITMAP, 0, 0,
              LR_COPYRETURNORG);
            LmstData := TMemoryStream.Create;
            try
              LbmpTemp.SaveToStream(LmstData);
              SetString(Result, PChar(LmstData.Memory), LmstData.Size);
            finally
              LmstData.Free;
            end;
          finally
            LbmpTemp.Free;
          end;
        end;
      CF_METAFILEPICT:
        begin
          // global mem contains mf struct
          if DataSize < sizeof(TMetafilePict) then
            Exit;
          LIntTemp := GetMetaFileBitsEx(PMetafilePict(PData)^.hMF, 0, nil);
          if LIntTemp > 0 then
          begin
            SetLength(Result, LIntTemp);
            GetMetaFileBitsEx(PMetafilePict(PData)^.hMF, LIntTemp, @Result[1]);
          end;
        end;
      CF_ENHMETAFILE:
        begin
          // emf handle
          LmefTemp := TMetaFile.Create;
          try
            LmefTemp.Handle := CopyEnhMetafile(HGlobal, nil);
            LmstData := TMemoryStream.Create;
            try
              LmefTemp.SaveToStream(LmstData);
              SetString(Result, PChar(LmstData.Memory), LmstData.Size);
            finally
              LmstData.Free;
            end;
          finally
            LmefTemp.Free;
          end;
        end;
    else
      // format not yet known
      SetString(Result, PChar(PData), DataSize);
    end;
end;

function ClipFormatName(Format: TClipFormat): string;
var
  LszBuffer: array[0..511] of char;
begin
  case Format of
    CF_TEXT: Result := STR_CF_TEXT;
    CF_BITMAP: Result := STR_CF_BITMAP;
    CF_METAFILEPICT: Result := STR_CF_METAFILEPICT;
    CF_SYLK: Result := STR_CF_SYLK;
    CF_DIF: Result := STR_CF_DIF;
    CF_TIFF: Result := STR_CF_TIFF;
    CF_OEMTEXT: Result := STR_CF_OEMTEXT;
    CF_DIB: Result := STR_CF_DIB;
    CF_PALETTE: Result := STR_CF_PALETTE;
    CF_PENDATA: Result := STR_CF_PENDATA;
    CF_RIFF: Result := STR_CF_RIFF;
    CF_WAVE: Result := STR_CF_WAVE;
    CF_UNICODETEXT: Result := STR_CF_UNICODETEXT;
    CF_ENHMETAFILE: Result := STR_CF_ENHMETAFILE;
    CF_HDROP: Result := STR_CF_HDROP;
    CF_LOCALE: Result := STR_CF_LOCALE;
  else
    SetString(Result, LszBuffer, GetClipboardFormatName(Format, LszBuffer, sizeof(LszBuffer)));
    Result := Trim(Result);
  end;
  if Result = '' then
    Result := '(' + IntToRadix(Format, 10) + ')';
end;

// select a format out of an array of available formats

function SelectClipFormat(const Formats: array of TClipFormat; var Format:
  TClipFormat; var TextIsHexData: boolean): boolean;
var
  Names: TStringList;
  i, Index: Integer;
  HexText: Boolean;
begin
  Names := TStringList.Create;
  try
    Index := 0;
    for i := 0 to High(Formats) do
    begin
      Names.AddObject(ClipFormatName(Formats[i]),
        TObject(PtrUInt(Ord((Formats[i] = CF_TEXT) or (Formats[i] = CF_OEMTEXT)))));
      if Formats[i] = LAST_USED_CF then
        Index := i;
    end;
    HexText := TextIsHexData;
    Result := SelectClipFormatDialog(Names, Index, HexText);
    if not Result then
      Exit;
    Format := Formats[Index];
    if Names.Objects[Index] <> nil then
      TextIsHexData := HexText;
    LAST_USED_CF := Format;
  finally
    Names.Free;
  end;
end;

// query a data object's supported formats and check if we can "paste" them

function QueryOLEFormat(const SupportedFormats: array of TClipFormat; const
  dataObj: IDataObject; var Format: TClipFormat; var TextIsHexData: boolean;
  var ATry: Integer): boolean;
var
  LWrdFormats: array of TClipFormat;
  LIntLoop: integer;
  LobjEnum: TFormatEnum;
begin
  Result := False;
  LWrdFormats := nil;
  LobjEnum := TFormatEnum.CreateWait(dataObj, ATry);
  try
    // enum all available formats
    if Length(SupportedFormats) > 0 then
    begin
      for LIntLoop := Low(SupportedFormats) to High(SupportedFormats) do
        if LObjEnum.HasFormat(SupportedFormats[LIntLoop]) then
        begin
          SetLength(LWrdFormats, Succ(Length(LWrdFormats)));
          LWrdFormats[Pred(Length(LWrdFormats))] := SupportedFormats[LIntLoop];
        end;
      case Length(LWrdFormats) of
        0: Exit;
        1:
          begin
            Format := LWrdFormats[0];
            Result := True;
            Exit;
          end;
      else
        if ClipFormatNoDialog or not Assigned(SelectClipFormatDialog) then
        begin
          // what the dialog offers first, as if confirmed
          Format := LWrdFormats[0];
          TextIsHexData := False;
          Result := True;
        end
        else
          // show a dialog for data format selection
          Result := SelectClipFormat(LWrdFormats, Format, TextIsHexData);
      end;
    end;
  finally
    LObjEnum.Free;
    LWrdFormats := nil;
  end;
end;

{ TTHHexEditorEx }

constructor TTHHexEditorEx.Create(AOwner: TComponent);
begin
  inherited;
  FEditShortCuts := True;
  FCreateUndoOnUndoUpdate := False;
  FBookmarksNoChange := False;
  FHasDoubleClicked := False;
  FPaintUpdateCounter := 0;
  FClipData := nil;
  FZoomOnWheel := True;
  FCreateBackups := True;
  FBackupFileExt := BACKUP_EXT;
  FOleDragDrop := False;
  FOleStartDrag := False;
  FOleDragging := False;
  FClipboardAsHexText := False;
  FFlushClipboardAtShutDown := False;
  FSupportsOtherClipFormats := True;
  FPrintOptions := TTHPrintOptions.Create;
  FPrintFont := TFont.Create;
  FPrintFont.Assign(Font);
  FUseEditorFontForPrinting := True;
  FOffsetPopupMenu := nil;
  if not (csDesigning in ComponentState) then
    FDropTarget := TTHDropTarget.Create(self); // not at design time
end;

destructor TTHHexEditorEx.Destroy;
begin
  // empty or flush clipboard
  ReleaseClipboard(FFlushClipboardAtShutDown);
  FPrintOptions.Free;
  FPrintFont.Free;
  if FDropTarget <> nil then
  begin
    FDropTarget.Detach;
    FDropTarget := nil;
  end;
  inherited;
end;

// cb copy possible

function TTHHexEditorEx.CanCopy: boolean;
begin
  Result := (DataSize > 0) and (SelCount > 0);
end;

// cb cut possible

function TTHHexEditorEx.CanCut: boolean;
begin
  Result := CanCopy and not (ReadOnlyView or NoSizeChange);
end;

// cb paste possible

function TTHHexEditorEx.CanPaste: boolean;
var
  LifData: IDataObject;
begin
  // busy: this cannot be seen now, the command waits for it
  Result := PasteState(LifData) <> cfNothing;
end;

function TTHHexEditorEx.PasteState(out AData: IDataObject): TClipFound;
var
  LIntEffect: integer;
  LHrsSupport: HRESULT;
begin
  AData := nil;
  if ReadOnlyView or (NoSizeChange and (DataSize <= 0)) then
    Exit(cfNothing);
  Result := ClipPeek(AData);
  if Result <> cfObject then
    Exit;
  LIntEffect := DROPEFFECT_COPY;
  LHrsSupport := SupportsOLEData(AData, 0, Point(0, 0), LIntEffect, oleClipboard);
  if ClipIsBusy(LHrsSupport) then
    Result := cfBusy
  else if LHrsSupport <> S_OK then
    Result := cfNothing;
end;

function TTHHexEditorEx.WaitPasteState(out AData: IDataObject): TClipFound;
begin
  Result := PasteState(AData);
  while Result = cfBusy do
  begin
    ClipRetry(FClipTry);
    Result := PasteState(AData);
  end;
end;

function TTHHexEditorEx.CopyObject: IDataObject;
begin
  Result := TTHDataObject.CreateFromStream(DataStorage, Min(SelStart, SelEnd), SelCount,
    ExtractFileName(FileName), FClipboardAsHexText, SwapNibbles, Charset);
end;

// copy to clipboard

function TTHHexEditorEx.CBCopy: boolean;
begin
  Result := CanCopy;
  if Result then
  begin
    WaitCursor;
    try
      FClipData := CopyObject;
      SetClipObject(FClipData);
    finally
      OldCursor;
    end;
  end;
end;

// cut to clipboard

function TTHHexEditorEx.CBCut: boolean;
begin
  Result := CanCut and CBCopy;
  if Result then
  begin
    WaitCursor;
    try
      DeleteSelection(UNDO_CUTCB);
    finally
      OldCursor;
    end;
  end;
end;

// paste from clipboard

function TTHHexEditorEx.CBPaste: boolean;
var
  LifData: IDataObject;
  LIntEffect: integer;
begin
  LIntEffect := DROPEFFECT_COPY;
  FClipTry := 0;
  // for nothing to paste the gate asks no question
  if WaitPasteState(LifData) <> cfObject then
    Exit(False);
  ClipGate(cuRead);
  // its question may have taken a while
  Result := (WaitPasteState(LifData) = cfObject) and
    Succeeded(InsertOLEData(LifData, 0, Point(0, 0), LIntEffect, oleClipboard));
end;

// create an undo for a range of bytes

procedure TTHHexEditorEx.CreateRangeUndo(const aStart, aCount: Int64;
  sDesc: string);
var
  bMod: boolean;
begin
  bMod := FModified;
  try
    if aCount < 1 then
      CreateUndo(ufKindAllData, 0, 0, 0, sDesc)
    else
      CreateUndo(ufKindReplace, aStart, aCount, aCount, sDesc);
  finally
    FModified := bMod;
  end;
end;

function TTHHexEditorEx.BeginUpdate: integer;
begin
  Inc(FPaintUpdateCounter);
  Result := FPaintUpdateCounter;
end;

function TTHHexEditorEx.EndUpdate: integer;
begin
  Dec(FPaintUpdateCounter);
  if FPaintUpdateCounter < 0 then
    FPaintUpdateCounter := 0;
  if FPaintUpdateCounter = 0 then
    Invalidate;
  Result := FPaintUpdateCounter;
end;

// mouse wheel overriding for zooming (font size) if CTRL/SHIFT is pressed,
// or bytes per line changing if CTRL pressed

function TTHHexEditorEx.DoMouseWheelDown(Shift: TShiftState; MousePos: TPoint):
  boolean;
begin
  if FZoomOnWheel and (Shift = [ssCtrl]) and (BytesPerRow > 1 + Ord(Charset.Wide)) then
  begin
    Result := True;
    // two bytes for a character: an odd number is refused
    BytesPerRow := BytesPerRow - 1 - Ord(Charset.Wide);
    Invalidate;
  end
  else if FZoomOnWheel and (Shift = [ssShift, ssCtrl]) and (Font.Size > 2) then
  begin
    Result := True;
    Font.Size := Font.Size - 1;
  end
  else
    Result := inherited DoMouseWheelDown(Shift, MousePos);
end;

function TTHHexEditorEx.DoMouseWheelUp(Shift: TShiftState; MousePos: TPoint):
  boolean;
begin
  if FZoomOnWheel and (Shift = [ssCtrl]) and (BytesPerRow < 256 - Ord(Charset.Wide)) then
  begin
    Result := True;
    BytesPerRow := BytesPerRow + 1 + Ord(Charset.Wide);
    Invalidate;
  end
  else if FZoomOnWheel and (Shift = [ssShift, ssCtrl]) then
  begin
    Result := True;
    Font.Size := Font.Size + 1;
  end
  else
    Result := inherited DoMouseWheelUp(Shift, MousePos);
end;

// overwrite key handling

procedure TTHHexEditorEx.KeyDown(var Key: word; Shift: TShiftState);
begin
  inherited;
  if not FEditShortCuts then
    Exit;
  case Key of
    // CTRL+A: select all
    Ord('A'): if Shift = [ssCtrl] then
      begin
        SelectAll;
      end;

    // CTRL+C: copy to clipboard
    Ord('C'): if (Shift = [ssCtrl]) and CanCopy then
      begin
        CBCopy;
      end;

    // CTRL+X: cut to clipboard
    Ord('X'): if (Shift = [ssCtrl]) and CanCut then
      begin
        CBCut;
      end;

    // CTRL+V: paste from clipboard
    Ord('V'): if (Shift = [ssCtrl]) and CanPaste then
      begin
        CBPaste;
      end;

    // CTRL+Z/CTRL+SHIFT+Z: undo, redo
    Ord('Z'):
      begin
        // undo
        if (Shift = [ssCtrl]) and CanUndo then
        begin
          Undo;
        end
          // redo
        else if (Shift = [ssShift, ssCtrl]) and CanRedo then
        begin
          Redo;
        end
      end;
  end;
end;

// handle backup creation

procedure TTHHexEditorEx.PrepareOverwriteDiskFile;
var
  LStrBackup: string;
begin
  inherited;

  if (FCreateBackups and Modified) and GateExists(FileName) then
  begin
    LStrBackup := BackupName(FileName);
    if GateExists(LStrBackup) and not GateDelete(LStrBackup) then
      raise ETHHexEditor.CreateFmt(ERR_BACKUP_DELETE,
        [LStrBackup, SysErrorMessage(GetLastError)]);
    if not GateMoveToBackup(FileName, LStrBackup) then
      raise ETHHexEditor.CreateFmt(ERR_BACKUP_CREATE,
        [LStrBackup, SysErrorMessage(GetLastError)]);
  end;
end;

function IsBackupExtension(const AExt: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 1 to Length(AExt) do
    if AExt[i] in [#0..#31, '\', '/', ':', '*', '?', '"', '<', '>', '|'] then
      Exit(False)
    // windows drops dots and spaces at the end of a name
    else if not (AExt[i] in ['.', ' ']) then
      Result := True;
end;

function TTHHexEditorEx.BackupName(const AFileName: string): string;
var
  LStrExt: string;
begin
  LStrExt := FBackupFileExt;
  // the backup would be the file itself
  if not IsBackupExtension(LStrExt) then
    LStrExt := BACKUP_EXT;
  // the own file only when there are changes; another file that is
  // overwritten always (save as over an existing file)
  if FCreateBackups and
    (Modified or not SameFileName(AFileName, FileName)) then
    Result := AFileName + LStrExt
  else
    Result := '';
end;

procedure TTHHexEditorEx.Save;
begin
  if not HasFile then
    raise ETHHexEditor.Create(ERR_NOFILE);
  SaveToFile(FileName);
end;

// prepare ole dragging

procedure TTHHexEditorEx.MouseDown(Button: TMouseButton; Shift: TShiftState; X,
  Y: integer);
begin
  inherited;
  if FOleDragDrop and (Button = mbLeft) and MouseOverSelection and (not
    IsSelecting) then
  begin
    FOleStartDrag := True;
    FOleDragging := False;
    FOleDragX := X;
    FOleDragY := Y;
  end
end;

// check and eventually do ole dragging

procedure TTHHexEditorEx.MouseMove(Shift: TShiftState; X, Y: integer);
var
  LHrsOperation: HRESULT;
  LIntEffect: integer;
  LifData: IDataObject;
  LobjData: TTHDataObject;
begin
  inherited;

  if FOleDragDrop and (ssLeft in Shift) and (not FOleDragging) and FOleStartDrag
    and MouseOverSelection and (not IsSelecting) and ((Abs(X - FOleDragX) >=
    Mouse.DragThreshold) or (Abs(Y - FOleDragY) >= Mouse.DragThreshold)) then
  begin
    FOleStartDrag := False;
    FOleDragging := True;
    FoleWasTarget := False;
    // start ole dragging
    try
      LifData := CopyObject;
      LobjData := LifData as TTHDataObject;
      // locked: only copying to another program
      if not (ReadOnlyView or DragLocked) then
        LHrsOperation := DoDragDrop(LobjData, TTHDropSource.Create,
          DROPEFFECT_COPY or DROPEFFECT_MOVE, LPDWORD(@LIntEffect)) // fpc wants a pointer
      else
        LHrsOperation := DoDragDrop(LobjData, TTHDropSource.Create,
          DROPEFFECT_COPY, LPDWORD(@LIntEffect)); // fpc wants a pointer
      // the effect told through IDataObject.SetData counts
      if LObjData.FHasDropEffect then
        LIntEffect := LObjData.FDropEffect;
      // unexpected result
      if (LHrsOperation <> DRAGDROP_S_CANCEL) and (LHrsOperation <>
        DRAGDROP_S_DROP) then
        OLECheck(LHrsOperation)
      else if (LHrsOperation = DRAGDROP_S_DROP) and (LIntEffect =
        DROPEFFECT_MOVE) then
      begin
        // dragged to an other window; if dragged to me, MoveSelection did all
        if not FOleWasTarget then
          DeleteSelection;
      end;
    finally
      FOleDragging := False;
      FOleWasTarget := False;
      HideDragCell;
    end;
  end;
end;

// cancel dragging and flags

procedure TTHHexEditorEx.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y:
  integer);
begin
  if FHasDoubleClicked then
  begin
    MouseUpCanResetSel := False;
    FHasDoubleClicked := False;
  end;
  inherited;
  if FOleDragging then
  begin
    FOleDragging := False;
    FOleStartDrag := False;
  end;
end;

// don't allow ole dnd at design time or while loading

procedure TTHHexEditorEx.SetOleDragDrop(const Value: boolean);
begin
  if Value <> FOleDragDrop then
  begin
    FOleDragDrop := Value;
    if ComponentState * [csLoading, csDesigning] = [] then
      FDropTarget.Active := Value;
  end;
end;

// if ole dnd allowed, set new window handle in the drop target

procedure TTHHexEditorEx.CreateWnd;
begin
  inherited;
  if not (csDesigning in ComponentState) then
  begin
    FDropTarget.Active := FOleDragDrop;
  end;
end;

// the selection dragged to another place: deleted there, its data inserted here

procedure TTHHexEditorEx.MoveSelection(AData: PChar; const ACount: Int64; APos: Int64);
var
  From: Int64;
  Marks: TTHMarkPositions;
begin
  FFixedFileSizeOverride := True;
  try
    From := Min(SelStart, SelEnd);
    if APos > From then
      Dec(APos, SelCount);
    APos := Min(APos, DataSize - SelCount);
    Marks := MarksMoved(From, APos, SelCount);
    DeleteSelection;
    UndoStorage.KeepSteps := True;
    if APos >= DataSize then
      AppendBuffer(AData, ACount, UNDO_DROPPED)
    else
      InsertBuffer(AData, ACount, APos, UNDO_DROPPED);
    PlaceMarks(Marks);
    CombineMove(From, APos, ACount, UNDO_MOVED);
  finally
    UndoStorage.KeepSteps := False;
    FFixedFileSizeOverride := False;
  end;
end;

// a name can be longer than MAX_PATH
function DroppedFileName(Drop: HDROP; Index: Integer): string;
var
  W: UnicodeString;
begin
  SetLength(W, DragQueryFileW(Drop, Index, nil, 0));
  if W <> '' then
    DragQueryFileW(Drop, Index, PWideChar(W), Length(W) + 1);
  Result := UTF8Encode(W);
end;

// insert idataobject data

function TTHHexEditorEx.InsertOLEData(const dataObj: IDataObject; const
  grfKeyState: longint; const pt: TPoint; var dwEffect: longint; const
  Operation:
  TTHOLEOperation): HRESULT;
var
  LRecStg: TStgMedium;
  LStrData: string;
  LIntData, LIntPos, LIntRoom: Int64;
  LIntLoop: integer;
  LStrFile: string;
  LfstFile: TFileStream;
  LPtrLock: Pointer;
  LIntGlobalSize: Int64;
begin
  Result := E_FAIL;
  LStrData := '';
  LIntData := 0;
  WaitCursor;
  try
    // a main format, or one of the others the clipboard offers
    if ((FOLEFormat[Operation] = CF_THHEXEDITOR) or (FOLEFormat[Operation] =
      CF_HDROP)) or QueryOLEFormat(GetMyOLEFormats, dataObj,
      FOLEFormat[Operation], FClipboardAsHexText, FClipTry) then
    begin
      // convert the data depending on the format
      case FOLEFormat[Operation] of
        CF_HDROP: if Succeeded(GetIDataObjectData(dataObj,
            FOLEFormat[Operation], LRecStg, FClipTry)) then
          try
            // link: -> put all filenames
            // copy: -> copy contents of first file
            LIntLoop := DragQueryFileW(LRecStg.hGlobal, cardinal(-1), nil, 0);
            if LintLoop > 0 then
            begin
              for LIntLoop := 0 to Pred(LIntLoop) do
              begin
                LStrFile := DroppedFileName(LRecStg.hGlobal, LIntLoop);
                Result := S_OK;
                if dwEffect = DROPEFFECT_LINK then
                begin
                  LStrData := LStrData + LStrFile + #0;
                  LIntData := Length(LStrData);
                end
                else
                begin
                  Result := E_FAIL;
                  LfstFile := TGateFileStream.Create(LStrFile, fmOpenRead or
                    fmShareDenyNone);
                  try
                    CheckDataSize(LfstFile.Size);
                    SetLength(LStrData, LfstFile.Size);
                    StreamReadBuffer(LfstFile, Pointer(LStrData)^, Length(LStrData));
                    Result := S_OK;
                    LIntData := Length(LStrData);
                    Break; // just 1st file
                  finally
                    LfstFile.Free;
                  end;
                end;
              end;
            end;
          finally
            ReleaseStgMedium(LRecStg);
          end;
      else
        // format other than CF_HDROP (=files dropped), retrieve data
        if Succeeded(GetIDataObjectData(dataObj, FOLEFormat[Operation], LRecStg, FClipTry))
          then
        try
          if LRecStg.tymed in [TYMED_HGLOBAL, TYMED_MFPICT] then
          begin
            LPtrLock := GlobalLock(LRecStg.hGlobal);
            LIntGlobalSize := GlobalSize(LRecStg.hGlobal);
          end
          else
          begin
            LPtrLock := nil;
            LIntGlobalSize := 0;
          end;
          try
            LStrData := GetSomeData(LPtrLock, LRecStg.hGlobal,
              FOLEFormat[Operation], LIntGlobalSize, Charset.BigEndian);
            if LStrData <> '' then
            begin
              LIntData := Length(LStrData);
              if (FOLEFormat[Operation] in [CF_TEXT, CF_OEMTEXT]) and (Operation
                = oleClipboard) and FClipBoardAsHexText then
              begin
                // convert hex text to data
                if HasHalfByte(LStrData) then
                  raise ETHHexEditor.Create(ERR_CB_HALF_BYTE);
                UniqueString(LStrData);
                ConvertHexToBin(PChar(LStrData), PChar(LStrData), Length(LStrData),
                  SwapNibbles, LIntData);
                SetLength(LStrData, LIntData);
              end;
              Result := S_OK;
            end;
          finally
            if Assigned(LPtrLock) then
              GlobalUnlock(LRecStg.hGlobal);
          end;
        finally
          ReleaseStgMedium(LRecStg);
        end
      end;

      // the data of this program are complete: a selection at the end of the data
      // need not be whole units. others are cut to whole units
      if (FOLEFormat[Operation] <> CF_THHEXEDITOR) and not ((Operation = oleDrop) and FOleDragging) then
        CheckUnit(LIntData);

      if (LStrData <> '') and (LIntData > 0) then
      begin
        // insert the data
        case Operation of
          oleDrop:
            begin
              LIntPos := DropPosition;
              if LIntPos < 0 then
                Result := E_FAIL
              else
              begin
                if FOleDragging and (dwEffect = DROPEFFECT_MOVE) then
                begin
                  // dragged to me: MouseMove does not delete the selection
                  FOleWasTarget := True;
                  MoveSelection(PChar(LStrData), LIntData, LIntPos);
                end
                else
                begin
                  // the source of a move deletes its data: only if all find room here
                  if dwEffect = DROPEFFECT_MOVE then
                  begin
                    LIntRoom := LIntData;
                    if NoSizeChange then
                      if (SelCount > 0) and IsSelected(LIntPos) then
                        LIntRoom := SelCount
                      else
                        LIntRoom := DataSize - LIntPos;
                    if Length(LStrData) > LIntRoom then
                      dwEffect := DROPEFFECT_COPY;
                  end;
                  if LIntPos >= DataSize then
                  begin
                    if not NoSizeChange then
                      Appendbuffer(@LStrData[1], LIntData, UNDO_DROPPED)
                    else
                      Result := E_FAIL;
                  end
                  else
                  begin
                    if not NoSizeChange then
                    begin
                      if IsSelected(LIntPos) then
                        ReplaceSelection(@LStrData[1], LIntData, UNDO_DROPPED)
                      else
                        InsertBuffer(@LStrData[1], LIntData, LIntPos,
                          UNDO_DROPPED)
                    end
                    else
                    begin
                      if (SelCount = 0) or (not IsSelected(LIntPos)) then
                        Replace(@LStrData[1], LIntPos, LIntData, LIntData,
                          UNDO_DROPPED)
                      else
                        ReplaceSelection(@LStrData[1], LIntData, UNDO_DROPPED)
                    end;
                  end;
                end;
              end;
            end;
          oleClipboard: PasteData(PChar(LStrData), LIntData, UNDO_PASTECB);
        end;
      end
      else
        Result := E_FAIL;
    end;

  finally
    LStrData := '';
    OldCursor;
  end;
  if Result <> S_OK then
    dwEffect := DROPEFFECT_NONE;
end;

// do we support one of the provided idataobject formats? CLIPBRD_E_CANT_OPEN:
// another program has the clipboard open

function TTHHexEditorEx.SupportsOLEData(const dataObj: IDataObject; const
  grfKeyState: integer; const pt: TPoint; var dwEffect: integer; const
  Operation:
  TTHOLEOperation): HRESULT;
var
  LBoolBusy: Boolean;
begin
  Result := S_FALSE;
  LBoolBusy := False;
  if (not ReadOnlyView) and OLEHasSupportedFormat(dataObj, GetMyOLEFormats,
    FOLEFormat[Operation], LBoolBusy) then
    Result := S_OK
  else if LBoolBusy then
    Exit(CLIPBRD_E_CANT_OPEN);
  if FOLEFormat[Operation] = CF_HDROP then
    if dwEffect = DROPEFFECT_MOVE then
      dwEffect := DROPEFFECT_LINK;
end;

function TTHHexEditorEx.OLEHasSupportedFormat(const dataObj: IDataObject; const
  Formats: array of TClipFormat; var Format: TClipFormat; out Busy: Boolean): boolean;
var
  LIntLoop: integer;
  LObjEnum: TFormatEnum;
begin
  Result := False;
  LObjEnum := TFormatEnum.Create(dataObj);
  Busy := LObjEnum.Busy;
  try
    if Length(Formats) > 0 then
      for LIntLoop := Low(Formats) to High(Formats) do
        if LObjEnum.HasFormat(Formats[LIntLoop]) then
        begin
          Format := Formats[LIntLoop];
          Result := True;
          Break;
        end;
  finally
    LObjEnum.Free;
  end;
end;

// modify effect (move/copy/link) depending on key state and data format

function TTHHexEditorEx.ModifyOLEDropEffect(const grfKeyState: integer; const
  pt: TPoint; var dwEffect: integer): HRESULT;
begin
  Result := S_OK;
  if FOleDragging then
  begin
    if ReadOnlyView then
      dwEffect := DROPEFFECT_COPY
    else
    begin
      if Bool(grfKeyState and MK_CONTROL) then
        dwEffect := DROPEFFECT_COPY
      else
        dwEffect := DROPEFFECT_MOVE;
    end;
  end
  else
  begin
    if Bool(grfKeyState and MK_SHIFT) and (not ReadOnlyView) then
      dwEffect := DROPEFFECT_MOVE
    else
      dwEffect := DROPEFFECT_COPY;

    if FOLEFormat[oleDrop] = CF_HDROP then
      if dwEffect = DROPEFFECT_MOVE then
        dwEffect := DROPEFFECT_LINK;
  end;
end;

// return a clipformat array with all supported formats

function TTHHexEditorEx.GetMyOLEFormats: TClipFormats;
begin
  Result := nil;
  if FSupportsOtherClipFormats then
    SetLength(Result, 16)
  else
    SetLength(Result, 2);
  Result[0] := CF_THHEXEDITOR;
  Result[1] := CF_HDROP;
  if FSupportsOtherClipFormats then
  begin
    Result[2] := CF_TEXT;
    Result[3] := CF_UNICODETEXT;
    Result[4] := CF_BITMAP;
    Result[5] := CF_PALETTE;
    Result[6] := CF_METAFILEPICT;
    Result[7] := CF_TIFF;
    Result[8] := CF_OEMTEXT;
    Result[9] := CF_DIB;
    Result[10] := CF_RIFF;
    Result[11] := CF_WAVE;
    Result[12] := CF_ENHMETAFILE;
    Result[13] := CF_LOCALE;
    Result[14] := CF_REGEDIT_HEXDATA;
    Result[15] := CF_HTML;
  end;
end;

// reset droptarget helper interface on window destruction

procedure TTHHexEditorEx.WMDestroy(var Message: TWMDestroy);
begin
  inherited;
  // nil: the window goes in the destructor
  if (FDropTarget <> nil) and (ComponentState * [csLoading, csDesigning] = []) then
    FDropTarget.Active := False;
end;

// set new printing options

procedure TTHHexEditorEx.SetPrintOptions(const Value: TTHPrintOptions);
begin
  FPrintOptions.Assign(Value);
end;

// internal: draw the specified page to a canvas using the given margins and options

function TTHHexEditorEx.PrintToCanvas(ACanvas: TCanvas; const APage: integer;
  const AMargins: TRect): integer;
var
  LObjPrinter: TTHCanvasPrinter;
  LSetFlags: TTHPrintFlags;
begin
  if APage < 0 then
    raise ETHHexEditor.Create(ERR_INVALID_PAGE);
  WaitCursor;
  LSetFlags := FPrintOptions.Flags;
  try
    if SelCount = 0 then
      Exclude(LSetFlags, pfSelectionOnly);
    LObjPrinter := TTHCanvasPrinter.Create(self, ACanvas, LSetFlags, AMargins,
      FPrintOptions.FHeaders);
    try
      Result := LObjPrinter.Pages;
      if APage > Result then
        raise ETHHexEditor.Create(ERR_INVALID_PAGE);
      if APage > 0 then
        if LObjPrinter.DrawOrCalc(False, APage) < 1 then
          raise ETHHexEditor.Create(ERR_PRINTING_FAILED);
    finally
      LObjPrinter.Free;
    end;
  finally
    OldCursor;
  end;
end;

// create a metafile with the selected page as a print preview

function TTHHexEditorEx.PrintPreview(const Page: integer): TMetaFile;
var
  LcnvMeta: TMetaFileCanvas;
  LIntHeight, LIntWidth: integer;
begin
  LIntWidth := Printer.PageWidth { the lcl printer has no Handle };
  LIntHeight := Printer.PageHeight { the lcl printer has no Handle };
  Result := TMetaFile.Create;
  with Result do
  begin
    Width := LIntWidth;
    Height := LIntHeight;
    LcnvMeta := TMetaFileCanvas.Create(Result, 0);
    with LcnvMeta do
    try
      if FUseEditorFontForPrinting then
        Font.Assign(self.Font)
      else
        Font.Assign(self.FPrintFont);
      SetMapMode(Handle, MM_ANISOTROPIC);
      SetWindowExtEx(Handle, LIntWidth, LIntHeight, nil);
      SetViewPortExtEx(Handle, LIntWidth, LIntHeight, nil);
      Font.Size := Round(Font.Size * Printer.YDPI { the lcl printer has no Handle } /
        Screen.PixelsPerInch);
      Brush.Style := bsSolid;
      Brush.Color := clWhite;
      FillRect(Rect(0, 0, LIntWidth, LIntHeight));
      FPrintPages := PrintToCanvas(LcnvMeta, Page, PrinterMarginRect);
    finally
      Free;
    end;
  end;
end;

// print the given page

procedure TTHHexEditorEx.Print(const Page: integer);
var
  LmtfTemp: TMetaFile;
begin
  if Page < 1 then
    raise ETHHexEditor.Create(ERR_INVALID_PAGE);
  LmtfTemp := PrintPreview(Page);
  with LmtfTemp do
  try
    Printer.Canvas.StretchDraw(Rect(0, 0, Printer.PageWidth,
      Printer.PageHeight), LmtfTemp);
  finally
    Free;
  end;
end;

// calculate margins from margins in print options

function TTHHexEditorEx.PrinterMarginRect: TRect;
var
  LIntLogX, LIntLogY, LIntPhysWidth, LIntPhysHeight: integer;
begin
  Result := FPrintOptions.FMargins;
  LIntLogX := Printer.XDPI { the lcl printer has no Handle };
  // pixels per inch in x dir
  LIntLogY := Printer.YDPI { the lcl printer has no Handle };
  // pixels per inch in Y dir
  LIntPhysWidth := Printer.PageWidth;
  LIntPhysHeight := Printer.PageHeight;
  Result.Left := Round(Result.Left / 25.4 * LIntLogX);
  Result.Top := Round(Result.Top / 25.4 * LIntLogY);
  Result.Right := LIntPhysWidth - Round(Result.Right / 25.4 * LIntLogX);
  Result.Bottom := LIntPhysHeight - Round(Result.Bottom / 25.4 * LIntLogY);
end;

// calculate page count

function TTHHexEditorEx.PrintNumPages: integer;
begin
  PrintPreview(0).Free;
  Result := FPrintPages;
end;

// empty or flush ole contents in clipboard that have been stored by this instance

procedure TTHHexEditorEx.ReleaseClipboard(const Flush: boolean);
var
  LobjData: TTHDataObject;
begin
  if not OwnsClipboard then
    Exit;
  LobjData := FClipData as TTHDataObject;
  // what is left behind exists in all formats at once
  if Flush and LobjData.UnicodeIsLarge then
  begin
    LobjData.FNoUnicode := True;
    ClipRelease(Flush, FClipData);
  end
  else
    ClipRelease(Flush);
end;

// is there data on the clipboard created by us?

function TTHHexEditorEx.OwnsClipBoard: boolean;
begin
  Result := OleIsCurrentClipBoard(FClipData) = S_OK;
end;

procedure TTHHexEditorEx.SetPrintFont(const Value: TFont);
begin
  FPrintFont.Assign(Value);
  FUseEditorFontForPrinting := False;
end;

procedure TTHHexEditorEx.DoContextPopup(MousePos: TPoint; var Handled: boolean);
begin
  inherited;
  if (not Handled) and (Assigned(FOffsetPopupMenu)) then
  begin
    // is mouse over offset col
    with MousePos do
      if ((X > -1) and (X < (ColWidths[0] + ColWidths[1]))) or ((Y > -1) and (Y
        < (RowHeights[0] + RowHeights[1]))) then
      begin
        // in fixed range
        if FOffsetPopupMenu.AutoPopup then
        begin
          Handled := True;
          FOffsetPopupMenu.PopupComponent := Self;
          MousePos := ClientToScreen(MousePos);
          if InvalidPoint(MousePos) then
            MousePos := ClientToScreen(Point(0, 0));
          FOffsetPopupMenu.Popup(MousePos.X, MousePos.Y);
        end;
      end;
  end
end;

procedure TTHHexEditorEx.SetOffsetPopupMenu(const Value: TPopupMenu);
begin
  FOffsetPopupMenu := Value;
  if Assigned(Value) then
    with Value do
    begin
      FreeNotification(self);
    end;
end;

function TTHHexEditorEx.GetOffsetPopupMenu: TPopupMenu;
begin
  Result := FOffsetPopupMenu;
end;

procedure TTHHexEditorEx.Notification(AComponent: TComponent; Operation:
  TOperation);
begin
  inherited;
  if AComponent = FOffsetPopupMenu then
    if Operation = opRemove then
      OffsetPopupMenu := nil;
end;

procedure TTHHexEditorEx.MakeBracketStep;
begin
  if (UndoStorage.UpdateCount < 1) or not FStepPending then
    Exit;
  UndoStorage.CreateBracketStep(FStepDescription);
  FStepPending := False;
  FStepMade := True;
  FStepChanged := False;
end;

procedure TTHHexEditorEx.BeforeChange;
begin
  inherited;
  MakeBracketStep;
  FStepChanged := True;
end;

procedure TTHHexEditorEx.PrepareForeignWrite;
begin
  MakeBracketStep;
end;

procedure TTHHexEditorEx.ResetUndo;
begin
  inherited;
  // in a bracket: the next change begins a new step, with what is there now
  if (UndoStorage.UpdateCount > 0) and FCreateUndoOnUndoUpdate then
  begin
    FStepPending := True;
    FStepMade := False;
    UndoStorage.KeepBracketView;
  end;
end;

{ the bookmarks as text, for the settings and for scripts: "key:position" with
  a comma between them, a "c" at the end if it is in the character pane, e.g.
  "0:16,3:4096c"; '' if none is set }
function TTHHexEditorEx.GetBookmarksAsString: string;
var
  i: Integer;
begin
  Result := '';
  for i := Low(TTHBookMarks) to High(TTHBookMarks) do
    with BookMark[i] do
      if mPosition >= 0 then
      begin
        if Result <> '' then
          Result := Result + ',';
        Result := Result + IntToStr(i) + ':' + IntToStr(mPosition);
        if mInCharField then
          Result := Result + 'c';
      end;
end;

function TTHHexEditorEx.TryBookmarks(const Value: string): Boolean;
var
  i, Key: Integer;
  P: Int64;
  Part, Num: string;
  Marks: TTHBookMarks;
  Parts: TStringArray;
begin
  Result := False;
  for i := Low(Marks) to High(Marks) do
  begin
    Marks[i].mPosition := -1;
    Marks[i].mInCharField := False;
  end;
  Parts := nil;
  if Trim(Value) <> '' then
    Parts := Value.Split([',']);
  for i := 0 to High(Parts) do
  begin
    Part := Trim(Parts[i]);
    Key := Pos(':', Part) - 1;
    if (Key <> 1) or not (Part[1] in ['0'..'9']) then
      Exit;
    Num := Copy(Part, 3, MaxInt);
    Key := Ord(Part[1]) - Ord('0');
    Marks[Key].mInCharField := (Num <> '') and (Num[Length(Num)] in ['c', 'C']);
    if Marks[Key].mInCharField then
      SetLength(Num, Length(Num) - 1);
    if (Num = '') or not (Num[1] in ['0'..'9']) or not TryStrToInt64(Num, P) then
      Exit;
    Marks[Key].mPosition := P;
  end;
  Result := True;
  BeginUpdate;
  FBookmarksNoChange := True;
  try
    for i := Low(Marks) to High(Marks) do
      // the same place again would remove the bookmark
      if (Bookmark[i].mPosition <> Marks[i].mPosition) or
        ((Marks[i].mPosition >= 0) and
        (Bookmark[i].mInCharField <> Marks[i].mInCharField)) then
        Bookmark[i] := Marks[i];
  finally
    EndUpdate;
    FBookmarksNoChange := False;
    BookmarkChanged;
  end;
end;

procedure TTHHexEditorEx.SetBookMarksAsString(Value: string);
begin
  // anything else sets none
  if not TryBookmarks(Value) then
    TryBookmarks('');
end;

function TTHHexEditorEx.IsPropPublic(Prop: integer): boolean;
begin
  Result := (Prop in [Low(TH_PUBLIC_PROPS)..High(TH_PUBLIC_PROPS)]) and (TH_PUBLIC_PROPS[Prop] <> '');
  if Result and Assigned(FOnQueryPublicProperty) then
    FOnQueryPublicProperty(self, Prop, Result);
end;

function IsColorLine(const Line: string): Boolean;
var
  i: Integer;
begin
  i := StrToIntDef(Copy(Line, 2, Pos('=', Line) - 2), -1);
  Result := (Copy(Line, 1, 1) = '#') and (i >= Low(TH_PUBLIC_PROPS))
    and (i <= High(TH_PUBLIC_PROPS)) and (AnsiStartsText('Colors.', TH_PUBLIC_PROPS[i])
    or SameText(TH_PUBLIC_PROPS[i], 'Font.Color'));
end;

function EditorColorPart(const Props: string): string;
var
  sl: TStringList;
  i: Integer;
begin
  sl := TStringList.Create;
  try
    sl.Text := Props;
    for i := Pred(sl.Count) downto 0 do
      if not IsColorLine(sl[i]) then
        sl.Delete(i);
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

function EditorReplaceColors(const Props, Colors: string): string;
var
  sl, cl: TStringList;
  i: Integer;
begin
  sl := TStringList.Create;
  cl := TStringList.Create;
  try
    sl.Text := Props;
    for i := Pred(sl.Count) downto 0 do
      if IsColorLine(sl[i]) then
        sl.Delete(i);
    cl.Text := Colors;
    for i := 0 to Pred(cl.Count) do
      if IsColorLine(cl[i]) then
        sl.Add(cl[i]);
    Result := sl.Text;
  finally
    cl.Free;
    sl.Free;
  end;
end;

function EditorColorLines(const T: TTHEditorColorTable): string;
var
  r: TTHEditorColorRole;
begin
  Result := '';
  for r := Low(TTHEditorColorRole) to High(TTHEditorColorRole) do
    Result := Result + '#' + IntToStr(EDITOR_COLOR_PROPS[r]) + '=' + IntToStr(Integer(T[r])) +
      LineEnding;
end;

function LightEditorColors: string;
begin
  Result := EditorColorLines(EDITOR_COLORS_LIGHT);
end;

function EditorMergeColors(const Base, Over: string): string;
var
  sl, ol: TStringList;
  i, j: Integer;
  n: string;
begin
  sl := TStringList.Create;
  ol := TStringList.Create;
  try
    sl.Text := EditorColorPart(Base);
    ol.Text := EditorColorPart(Over);
    for i := 0 to Pred(ol.Count) do
    begin
      n := ol.Names[i];
      // a system colour (clWindow and the like) is negative
      if StrToInt64Def(ol.ValueFromIndex[i], -1) < 0 then
        Continue;
      j := sl.IndexOfName(n);
      if j >= 0 then
        sl[j] := ol[i]
      else
        sl.Add(ol[i]);
    end;
    Result := sl.Text;
  finally
    ol.Free;
    sl.Free;
  end;
end;

function EditorColorDiff(const Colors, Base: string): string;
var
  cl, bl: TStringList;
  i: Integer;
begin
  Result := '';
  cl := TStringList.Create;
  bl := TStringList.Create;
  try
    cl.Text := EditorMergeColors('', Colors);
    bl.Text := EditorColorPart(Base);
    for i := 0 to Pred(cl.Count) do
      if bl.Values[cl.Names[i]] <> cl.ValueFromIndex[i] then
        Result := Result + cl[i] + LineEnding;
  finally
    bl.Free;
    cl.Free;
  end;
end;

function DarkEditorColors: string;
begin
  Result := EditorColorLines(EDITOR_COLORS_DARK);
end;

function TTHHexEditorEx.GetPropertiesAsString: string;
var
  sl: TStrings;

  procedure Recurse(Ref: TObject; const Prefix: string);
  var
    LPtrProps: PPropList;
    LIntCount, i1: integer;
  begin
    if Ref = nil then
      Exit;
    LIntCount := GetPropList(Ref, LPTrProps);
    if LIntCount > 0 then
    try
      for LIntCount := 0 to Pred(LIntCount) do
        with LPtrProps^[LIntCount]^ do
          if PropType^.Kind = tkClass then
            Recurse(GetObjectProp(Ref, Name), Prefix + Name + '.')
          else
          begin
            i1 := AnsiIndexText(Prefix+Name, TH_PUBLIC_PROPS);
            if IsPropPublic(i1) then
              sl.Add('#'+IntToStr(i1) + '=' +string(GetPropValue(Ref, Name, False)));
          end;

    finally
      FreeMem(LPtrProps);
    end;
  end;
begin
  sl := TStringList.Create;
  try
    Recurse(self, '');
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

// SetPropValue takes names of enumerations and sets from a text, but not their
// numbers; GetPropertiesAsString writes the numbers
procedure SetPropertyFromText(AObject: TObject; const AName, AText: string);
var
  LPtrInfo: PPropInfo;
  LIntNumber: Int64;
  LBlnValid: Boolean;
begin
  LPtrInfo := FindPropInfo(AObject, AName);
  if (LPtrInfo^.PropType^.Kind in [tkEnumeration, tkBool, tkSet]) and TryStrToInt64(AText, LIntNumber) then
  begin
    if LPtrInfo^.PropType^.Kind = tkSet then
      LBlnValid := (LIntNumber >= 0) and
        (LIntNumber shr Succ(GetTypeData(GetTypeData(LPtrInfo^.PropType)^.CompType)^.MaxValue) = 0)
    else
      LBlnValid := (LIntNumber >= GetTypeData(LPtrInfo^.PropType)^.MinValue) and
        (LIntNumber <= GetTypeData(LPtrInfo^.PropType)^.MaxValue);
    if not LBlnValid then
      raise EPropertyError.CreateFmt('%s: invalid value "%s"', [AName, AText]);
    SetOrdProp(AObject, LPtrInfo, LIntNumber);
  end
  else
    SetPropValue(AObject, AName, AText);
end;

procedure TTHHexEditorEx.SetPropertiesAsString(const Value: string);
var
  LStrData: TStrings;
  LIntLoop, LIntDot: integer;
  LStrProp, LStrVal: string;
  LObjProp: TObject;
  i1: integer;
begin
  BeginUpdate;
  try
    LStrData := TStringList.Create;
    with LStrData do
    try
      Text := Value;
      if Count > 0 then
        for LIntLoop := 0 to Pred(Count) do
        begin
          i1 := StrToIntDef(Copy(Names[LIntLoop],2,MaxInt),-1);
          if IsPropPublic(i1) then
          begin
            LStrProp := TH_PUBLIC_PROPS[i1];
            LStrVal := ValueFromIndex[LIntLoop];
            LObjProp := self;
            repeat
              LIntDot := Pos('.', LStrProp);
              if LIntDot > 0 then
              begin
                LObjProp := GetObjectProp(LObjProp, Copy(LStrProp, 1, LIntDot -
                  1));
                System.Delete(LStrProp, 1, LIntDot);
              end;
            until LIntDot = 0;
            if Assigned(LObjProp) then
              SetPropertyFromText(LObjProp, LStrProp, LStrVal);
          end;
        end;
    finally
      Free;
    end;
  finally
    EndUpdate;
  end;
end;

procedure TTHHexEditorEx.Paint;
begin
  if FPaintUpdateCounter < 1 then
    inherited;
end;

procedure TTHHexEditorEx.DblClick;
var
  LptMouse: TPoint;
  LIntPos: Int64;
begin
  // get the position where the mouse is
  Windows.GetCursorPos(LptMouse);
  LptMouse := ScreenToClient(LptMouse);
  with CheckMouseCoord(LptMouse.X, LptMouse.Y) do
    LIntPos := GetPosAtCursor(X, Y);
  if (LIntPos > -1) and (LIntPos < DataSize) then
  begin
    NewSelection(LIntPos, LIntPos);
    FHasDoubleClicked := True;
    MouseUpCanResetSel := False;
  end;
  inherited;
end;

procedure TTHHexEditorEx.PasteData(P: Pointer; const ACount: Int64;
  const UndoDesc: string);
var
  LgrcCoords: TGridCoord;
  LIntPos: Int64;
begin
  // assure that we are positioned at the beginning of a unit
  LIntPos := 0;
  if SelCount = 0 then
  begin
    LIntPos := GetPosAtCursor(Col, Row);
    if (LIntpos mod BytesPerUnit) <> 0 then
    begin
      while (LIntPos mod BytesPerUnit) <> 0 do
        Dec(LIntPos);
      LGrcCoords := GetCursorAtPos(LIntPos, InCharField);
      with LGrcCoords do
      begin
        Col := X;
        Row := Y;
      end;
    end;
  end;
  if (SelCount = 0) and NoSizeChange then
  begin
    SelStart := LIntPos;
    SelEnd := Min(DataSize - 1, LIntPos + ACount - 1);
  end;
  ReplaceSelection(P, ACount, UndoDesc);
end;

procedure TTHHexEditorEx.BookmarkChanged;
begin
  if not FBookmarksNoChange then
    inherited;
end;

function TTHHexEditorEx.UndoBeginUpdate(const StrUndoDesc: string = ''):
  integer;
begin
  if (UndoStorage.UpdateCount < 1) and
    (FCreateUndoOnUndoUpdate or (StrUndoDesc <> '')) then
  begin
    CheckReadOnlyView;
    FCreateUndoOnUndoUpdate := True;
    FStepDescription := StrUndoDesc;
    FStepPending := True;
    FStepMade := False;
    UndoStorage.KeepBracketView;
  end;
  Result := inherited UndoBeginUpdate;
end;

function TTHHexEditorEx.UndoEndUpdate: integer;
begin
  Result := inherited UndoEndUpdate;
  if Result > 0 then
    Exit;
  FStepPending := False;
  // made by PrepareForeignWrite, and no change was told
  if FStepMade then
    if FStepChanged then
      UndoStorage.FinishBracketStep
    else
      UndoStorage.RemoveLastUndo;
  FStepMade := False;
end;

procedure TTHHexEditorEx.WriteBuffer(const Buffer; const Index,
  Count: Int64);
begin
  inherited;
  FModified := True;
end;

{ TTHDropTarget }

constructor TTHDropTarget.Create(Editor: TTHHexEditorEx);
begin
  inherited Create;
  FEditor := Editor;
  FEditorHandle := 0;
  FActive := False;
  _AddRef; // the reference of the editor, see Detach
end;

procedure TTHDropTarget.Detach;
begin
  try
    Active := False;
  finally
    FEditor := nil;
    _Release;
  end;
end;

// no editor any more, a script runs in it or a macro is recorded
function TTHDropTarget.Refused: boolean;
begin
  if FEditor = nil then
    Exit(True);
  Result := (FEditor.HandleAllocated and Assigned(InputLocked) and InputLocked(FEditor.Handle)) or DragLocked;
  if Result then
    FEditor.HideDragCell;
end;

// do we support data format? if yes, set desired drop effect

function TTHDropTarget.DragEnter(const dataObj: IDataObject; grfKeyState:
  longword; pt: TPoint; var dwEffect: longword): HResult;
begin
  // called by windows (ole): no exception may leave here. what cannot be
  // dropped is S_OK with DROPEFFECT_NONE: after another result ole keeps its
  // reference to this object
  FNoSupport := False;
  try
    if Refused then
    begin
      dwEffect := DROPEFFECT_NONE;
      Exit(S_OK);
    end;
    Result := FEditor.SupportsOLEData(dataObj, grfKeyState, pt, longint(dwEffect) { see TTHDropTarget },
      oleDrop);
    if Result = S_OK then
    begin
      Result := FEditor.ModifyOLEDropEffect(grfKeyState, pt, longint(dwEffect) { see TTHDropTarget });
      if Result = S_OK then
      begin
        pt := FEditor.ScreenToClient(pt);
        FEditor.ShowDragCell(pt.X, pt.Y)
      end;
    end
    else
    begin
      FNoSupport := True;
      dwEffect := DROPEFFECT_NONE;
      Result := S_OK;
    end;
  except
    dwEffect := DROPEFFECT_NONE;
    Result := E_UNEXPECTED;
  end;
end;

// dragged out of window

function TTHDropTarget.DragLeave: HResult;
begin
  Result := S_OK;
  FNoSupport := False;
  if FEditor <> nil then
    FEditor.HideDragCell;
end;

// dragging over window

function TTHDropTarget.DragOver(grfKeyState: longword; pt: TPoint; var dwEffect:
  longword): HResult;
begin
  try
    if Refused then
    begin
      dwEffect := DROPEFFECT_NONE;
      Exit(S_OK);
    end;
    if FNoSupport then
    begin
      dwEffect := DROPEFFECT_NONE;
      Exit(S_OK);
    end;
    Result := FEditor.ModifyOLEDropEffect(grfKeyState, pt, longint(dwEffect) { see TTHDropTarget });
    if Result = S_OK then
    begin
      pt := FEditor.ScreenToClient(pt);
      FEditor.ShowDragCell(pt.X, pt.Y)
    end
    else
    begin
      dwEffect := DROPEFFECT_NONE;
      FEditor.HideDragCell;
    end;
  except
    dwEffect := DROPEFFECT_NONE;
    Result := E_UNEXPECTED;
  end;
end;

function TTHDropTarget.Drop(const dataObj: IDataObject; grfKeyState: longword;
  pt: TPoint; var dwEffect: longword): HResult;
begin
  try
    if Refused then
    begin
      dwEffect := DROPEFFECT_NONE;
      Exit(S_OK);
    end;
    Result := FEditor.SupportsOLEData(dataObj, grfKeyState, pt, longint(dwEffect) { see TTHDropTarget },
      oleDrop);
    if Result = S_OK then
    begin
      Result := FEditor.ModifyOLEDropEffect(grfKeyState, pt, longint(dwEffect) { see TTHDropTarget });
      if Result = S_OK then
      try
        Result := FEditor.InsertOLEData(dataObj, grfKeyState, pt, longint(dwEffect) { see TTHDropTarget },
          oleDrop);
      except
        Result := E_FAIL;
        ShowException(ExceptObject, ExceptAddr);
      end;
    end
    else
    begin
      dwEffect := DROPEFFECT_NONE;
      Result := S_OK;
    end;
  finally
    FNoSupport := False;
    if FEditor <> nil then
      FEditor.HideDragCell;
  end;
end;

// retrieve window handle from associated hex editor and (de)activate drop target

procedure TTHDropTarget.SetActive(const Value: boolean);
begin
  if FActive <> Value then
  begin
    FActive := Value;
    if not Value then
    begin
      OleCheck(RevokeDragDrop(FEditorHandle));
      OleCheck(CoLockObjectExternal(self, False, True));
    end
    else
    begin
      FEditorHandle := FEditor.Handle;
      OleCheck(RegisterDragDrop(FEditor.Handle, self));
      OleCheck(CoLockObjectExternal(self, True, False));
    end;
  end;
end;

{ TFormatEnum }

constructor TFormatEnum.Create(const dataObject: IDataObject);
var
  LRecFormat: TFormatETC;
  LifEnum: IEnumFormatETC;
  LHrsEnum: HRESULT;
begin
  FFormats := nil;
  LHrsEnum := dataObject.EnumFormatEtc(DATADIR_GET, LifEnum);
  FBusy := ClipIsBusy(LHrsEnum);
  if Succeeded(LHrsEnum) then
  begin
    while LifEnum.Next(1, LRecFormat, nil) = S_OK do
    begin
      SetLength(FFormats, Succ(Length(FFormats)));
      FFormats[Pred(Length(FFormats))] := LRecFormat;
    end;
  end;
end;

constructor TFormatEnum.CreateWait(const dataObject: IDataObject; var ATry: Integer);
begin
  Create(dataObject);
  while FBusy do
  begin
    ClipRetry(ATry);
    Create(dataObject);
  end;
end;

destructor TFormatEnum.Destroy;
begin
  FFormats := nil;
  inherited;
end;

// return the desired formatetc struct

function TFormatEnum.GetFormatETC(const cfFormat: TClipFormat): TFormatETC;
var
  LBoolOK: boolean;
  LIntLoop: integer;
begin
  LBoolOK := False;
  if Length(FFormats) > 0 then
    for LIntLoop := 0 to Pred(Length(FFormats)) do
      if FFormats[LIntLoop].cfFormat = cfFormat then
      begin
        LBoolOK := True;
        Result := FFormats[LIntLoop];
        Break;
      end;
  if not LBoolOK then
    FillChar(Result, sizeof(Result), #$FF);
end;

// is the desired format available?

function TFormatEnum.HasFormat(const cfFormat: TClipFormat): boolean;
var
  LIntLoop: integer;
begin
  Result := False;
  if Length(FFormats) > 0 then
    for LIntLoop := 0 to Pred(Length(FFormats)) do
      if FFormats[LIntLoop].cfFormat = cfFormat then
      begin
        Result := True;
        Break;
      end;
end;

{ TTHEnumFormatETC }

constructor TTHEnumFormatETC.Create(ANoUnicode: Boolean);
begin
  inherited Create;
  FNoUnicode := ANoUnicode;
  FIndex := 0;
  with FFormats[0] do
  begin
    cfFormat := CF_THHEXEDITOR;
    ptd := nil;
    dwAspect := DVASPECT_CONTENT;
    lindex := -1;
    tymed := TYMED_HGLOBAL;
  end;
  // before the raw bytes: a program takes the first one that it knows
  with FFormats[1] do
  begin
    cfFormat := CF_UNICODETEXT;
    ptd := nil;
    dwAspect := DVASPECT_CONTENT;
    lindex := -1;
    tymed := TYMED_HGLOBAL;
  end;
  with FFormats[2] do
  begin
    cfFormat := CF_TEXT;
    ptd := nil;
    dwAspect := DVASPECT_CONTENT;
    lindex := -1;
    tymed := TYMED_HGLOBAL;
  end;
  with FFormats[3] do
  begin
    cfFormat := CF_FILEDESCRIPTOR;
    ptd := nil;
    dwAspect := DVASPECT_CONTENT;
    lindex := -1;
    tymed := TYMED_HGLOBAL;
  end;
  with FFormats[4] do
  begin
    cfFormat := CF_FILECONTENTS;
    ptd := nil;
    dwAspect := DVASPECT_CONTENT;
    lindex := -1;
    tymed := TYMED_HGLOBAL;
  end;
  with FFormats[5] do
  begin
    cfFormat := CF_REGEDIT_HEXDATA;
    ptd := nil;
    dwAspect := DVASPECT_CONTENT;
    lindex := -1;
    tymed := TYMED_HGLOBAL;
  end;
  with FFormats[6] do
  begin
    cfFormat := CF_FILEDESCRIPTORW;
    ptd := nil;
    dwAspect := DVASPECT_CONTENT;
    lindex := -1;
    tymed := TYMED_HGLOBAL;
  end;
  FCount := MY_SUPPORTED_FORMATS;
  if ANoUnicode then
  begin
    Move(FFormats[2], FFormats[1], (FCount - 2) * SizeOf(TFormatETC));
    Dec(FCount);
  end;
end;

// clone myself

function TTHEnumFormatETC.Clone(out Enum: IEnumFormatEtc): HResult;
var
  LEnum: TTHEnumFormatETC;
begin
  LEnum := TTHEnumFormatETC.Create(FNoUnicode);
  LEnum.FIndex := FIndex;
  Enum := LEnum;
  Result := S_OK;
end;

// iterate over all format records

function TTHEnumFormatETC.Next(celt: longword; out elt: TFormatEtc; pceltFetched: PULong):
  HResult;
var
  LIntLoop: integer;
  LRecOut: packed array[0..MY_SUPPORTED_FORMATS - 1] of TFormatETC absolute elt;
begin
  LIntLoop := 0;
  while (LIntLoop < celt) and (FIndex < FCount) do
  begin
    LRecOut[LIntLoop] := FFormats[FIndex];
    Inc(FIndex);
    Inc(LIntLoop);
  end;

  if pceltFetched <> nil then
    pceltFetched^ := LIntLoop;

  if LIntLoop = celt then
    Result := S_OK
  else
    Result := S_FALSE;
end;

// reset iteration

function TTHEnumFormatETC.Reset: HResult;
begin
  FIndex := 0;
  Result := S_OK;
end;

// skip entries

function TTHEnumFormatETC.Skip(celt: longword): HResult;
begin
  if (celt < FCount - FIndex) then
  begin
    FIndex := FIndex + celt;
    Result := S_OK;
  end
  else
    Result := S_FALSE;
end;

{ TTHDropSource }

// use default ole dnd cursors

function TTHDropSource.GiveFeedback(dwEffect: longword): HResult;
begin
  case dwEffect and 7 of
    DROPEFFECT_NONE,
      DROPEFFECT_COPY,
      DROPEFFECT_MOVE: Result := DRAGDROP_S_USEDEFAULTCURSORS;
  else
    Result := E_INVALIDARG;
  end;
end;

// standard behaviour

function TTHDropSource.QueryContinueDrag(fEscapePressed: BOOL; grfKeyState:
  longword): HResult;
begin
  if fEscapePressed then
    Result := DRAGDROP_S_CANCEL
  else if (grfKeyState and MK_LBUTTON) = 0 then
    Result := DRAGDROP_S_DROP
  else
    Result := S_OK;
end;

{ TTHDataObject }

constructor TTHDataObject.Create(Data: Pointer; DataSize: Int64;
  ScrapFileName: string; TextAsHex, SwapNibbles: boolean; ACharset: TTHCharset);
begin
  inherited Create;
  FCharset := ACharset;
  FData := nil;
  FHasDropEffect := False;
  FTextAsHex := TextAsHex;
  FSwapNibbles := SwapNibbles;
  if Assigned(Data) and (DataSize > 0) then
  begin
    FDataSize := DataSize;
    FFileName := Format(STR_SCRAPFILE,
      [ChangeFileExt(ExtractFileName(ScrapFileName), ''),
      ExtractFileExt(ScrapFileName)]);
    GetMem(FData, DataSize);
    Move(Data^, FData^, FDataSize);
  end;
end;

constructor TTHDataObject.CreateFromStream(Stream: TStream; Position, DataSize:
  Int64; ScrapFileName: string; TextAsHex, SwapNibbles: boolean; ACharset: TTHCharset);
begin
  inherited Create;
  FCharset := ACharset;
  FData := nil;
  FHasDropEffect := False;
  FTextAsHex := TextAsHex;
  FSwapNibbles := SwapNibbles;
  if Assigned(Stream) and (DataSize > 0) then
  begin
    FDataSize := DataSize;
    FFileName := Format(STR_SCRAPFILE,
      [ChangeFileExt(ExtractFileName(ScrapFileName), ''),
      ExtractFileExt(ScrapFileName)]);
    GetMem(FData, DataSize);
    Stream.Position := Position;
    StreamReadBuffer(Stream, FData^, FDataSize);
  end;
end;

// destructor hook

procedure TTHDataObject.BeforeDestruction;
begin
  if Assigned(FData) and (FDataSize > 0) then
    FreeMem(FData);
  FData := nil;
  FDataSize := 0;
  inherited;
end;

// advise not supported

function TTHDataObject.DAdvise(const formatetc: TFormatEtc; advf: longword; const
  advSink: IAdviseSink; out dwConnection: longword): HResult;
begin
  Result := OLE_E_ADVISENOTSUPPORTED;
end;

function TTHDataObject.DUnadvise(dwConnection: longword): HResult;
begin
  Result := OLE_E_ADVISENOTSUPPORTED;
end;

function TTHDataObject.EnumDAdvise(out enumAdvise: IEnumStatData): HResult;
begin
  Result := OLE_E_ADVISENOTSUPPORTED;
end;

// create a formatetc enumerator, only for getdata

function TTHDataObject.EnumFormatEtc(dwDirection: longword; out enumFormatEtc:
  IEnumFormatEtc): HResult;
begin
  enumFormatETC := nil;
  if dwDirection = DATADIR_GET then
  begin
    enumFormatETC := TTHEnumFormatETC.Create(FNoUnicode);
    Result := S_OK;
  end
  else
    Result := E_NOTIMPL;
end;

// always same format

function TTHDataObject.GetCanonicalFormatEtc(const formatetc: TFormatEtc; out
  formatetcOut: TFormatEtc): HResult;
begin
  formatetcOut := formatetc;
  formatetcOut.ptd := nil;
  Result := DATA_S_SAMEFORMATETC;
end;

// the bytes of the text, up to its first zero character

function TTHDataObject.UnicodeEnd: Int64;
begin
  if FTextAsHex then
    Exit(FDataSize);
  if FCharset.Wide then
  begin
    Result := IndexWord(PWord(FData)^, FDataSize div 2, 0);
    if Result < 0 then
      Result := FDataSize div 2;
    Result := Result * 2;
  end
  else
  begin
    Result := IndexByte(PByte(FData)^, FDataSize, 0);
    if Result < 0 then
      Result := FDataSize;
  end;
end;

function TTHDataObject.UnicodeIsLarge: Boolean;
begin
  Result := UnicodeEnd > MAX_UNICODE_AT_END;
end;

// the text as the character pane shows it, or the same hex digits as in CF_TEXT.
// made in parts, without a second copy of large data

function TTHDataObject.UnicodeText(out AMem: HGLOBAL): HResult;
const
  PART = 1024 * 1024;
var
  LIntCount, LIntPos, LIntPart, LIntBack, LIntChars: Int64;
  LPtrText: PWideChar;
  LPtrHex: PChar;
  LStrPart: RawByteString;
  LStrWide: UnicodeString;
  LNewMem: HGLOBAL;
begin
  LIntCount := UnicodeEnd;
  // no set has more characters than bytes
  LIntChars := LIntCount;
  if FTextAsHex then
    LIntChars := 2 * LIntCount;
  AMem := GlobalAlloc(GMEM_MOVEABLE, (LIntChars + 1) * SizeOf(WideChar));
  if AMem = 0 then
    Exit(E_OUTOFMEMORY);
  Result := S_OK;
  LPtrText := GlobalLock(AMem);
  try
    try
      if FTextAsHex then
      begin
        // the digits at the end of the memory, then widened from its begin
        LPtrHex := PChar(LPtrText) + LIntChars + 1;
        ConvertBinToHex(FData, LPtrHex, LIntCount, FSwapNibbles);
        for LIntPos := 0 to LIntChars - 1 do
          LPtrText[LIntPos] := WideChar(Ord(LPtrHex[LIntPos]));
      end
      else
      begin
        LIntChars := 0;
        LIntPos := 0;
        while LIntPos < LIntCount do
        begin
          LIntPart := Min(LIntCount - LIntPos, Int64(PART));
          if (LIntPos + LIntPart < LIntCount) and not FCharset.Wide then
          begin
            // not within a character: behind a byte that is never a part of one
            LIntBack := 0;
            while (LIntBack < 4096) and (PByte(FData)[LIntPos + LIntPart - LIntBack - 1] >= $30) do
              Inc(LIntBack);
            if LIntBack = 4096 then
            begin
              // at least not within one of utf-8
              LIntBack := 0;
              while (LIntBack < 3) and (PByte(FData)[LIntPos + LIntPart - LIntBack] and $C0 = $80) do
                Inc(LIntBack);
            end;
            Dec(LIntPart, LIntBack);
          end;
          SetString(LStrPart, PAnsiChar(FData) + LIntPos, LIntPart);
          LStrWide := FCharset.BytesToText(LStrPart);
          Move(PWideChar(LStrWide)^, LPtrText[LIntChars], Length(LStrWide) * SizeOf(WideChar));
          Inc(LIntChars, Length(LStrWide));
          Inc(LIntPos, LIntPart);
        end;
      end;
      LPtrText[LIntChars] := #0;
    finally
      GlobalUnlock(AMem);
    end;
  except
    Result := E_OUTOFMEMORY;
    GlobalFree(AMem);
    AMem := 0;
    Exit;
  end;
  // fewer characters than bytes
  if LIntChars < LIntCount then
  begin
    LNewMem := GlobalReAlloc(AMem, (LIntChars + 1) * SizeOf(WideChar), GMEM_MOVEABLE);
    if LNewMem <> 0 then
      AMem := LNewMem;
  end;
end;

// render and return data depending on the desired format

function TTHDataObject.GetData(const formatetcIn: TFormatEtc; out medium:
  TStgMedium): HResult;
var
  LIntDataSize: Int64;
  LPtrLocal: PClipData;
  LPtrRegData: PRegEditHexData;
  LRecSysTime: TSystemTime;
  LStrName: UnicodeString;
  LStrAnsi: RawByteString;
begin
  FillChar(medium, sizeof(medium), #0);
  Result := QueryGetData(formatetcIn);
  if (Result = S_OK) and (formatetcIn.cfFormat = CF_UNICODETEXT) then
  begin
    Result := UnicodeText(medium.hGlobal);
    if Result = S_OK then
      medium.tymed := TYMED_HGLOBAL;
  end
  else if Result = S_OK then
  begin
    if formatetcIn.cfFormat = CF_THHEXEDITOR then
    begin
      if FDataSize > THMaxClipDataSize then
        LIntDataSize := sizeof(TClipData64) - 1 + FDataSize
      else
        LIntDataSize := sizeof(TClipData) - 1 + FDataSize;
    end
    else
    if formatetcIn.cfFormat = CF_REGEDIT_HEXDATA then
      LIntDataSize := sizeof(TRegEditHexData) - 1 + FDataSize
    else if formatetcIn.cfFormat = CF_TEXT then
    begin
      if not FTextAsHex then
      begin
        // up to the first zero byte, but never past the data
        LIntDataSize := IndexByte(PByte(FData)^, FDataSize, 0);
        if LIntDataSize < 0 then
          LIntDataSize := FDataSize;
        Inc(LIntDataSize);
      end
      else
        LIntDataSize := (FDataSize * 2) + 1;
    end
    else if formatetcIn.cfFormat = CF_FILEDESCRIPTOR then
      LIntDataSize := sizeof(TFileGroupDescriptorA)
    else if formatetcIn.cfFormat = CF_FILEDESCRIPTORW then
      LIntDataSize := sizeof(TFileGroupDescriptorW)
    else
      LIntDataSize := FDataSize;
    medium.hGlobal := GlobalAlloc(GMEM_SHARE or GMEM_MOVEABLE or GMEM_ZEROINIT,
      LIntDataSize);
    if medium.hGlobal = 0 then
      Result := E_OUTOFMEMORY
    else
    begin
      LPtrLocal := GlobalLock(medium.hGlobal);
      try
        try
          medium.tymed := TYMED_HGLOBAL;
          if formatetcIn.cfFormat = CF_TEXT then
          begin
            if FTextAsHex then
              ConvertBinToHex(FData, PChar(LPtrLocal), FDataSize, FSwapNibbles)
            else
              Move(FData^, LPtrLocal^, LIntDataSize - 1);
            PChar(LPtrLocal)[LIntDataSize - 1] := #0;
          end
          else if formatetcIn.cfFormat = CF_THHEXEDITOR then
          begin
            if FDataSize > THMaxClipDataSize then
              with PClipData64(LPtrLocal)^ do
              begin
                Signature := CLIP_SIG;
                Version := CLIP_VER64;
                Size := FDataSize;
                Move(FData^, Data, FDataSize);
              end
            else
            begin
              LPtrLocal^.Signature := CLIP_SIG;
              LPtrLocal^.Version := CLIP_VER;
              LPtrLocal^.Size := integer(FDataSize);
              Move(FData^, LPtrLocal^.Data, FDataSize);
            end;
          end
          else if formatetcIn.cfFormat = CF_REGEDIT_HEXDATA then
          begin
            Pointer(LPtrRegData) := Pointer(LPtrLocal);
            LPtrRegData^.Size := integer(FDataSize);
            Move(FData^, LPtrRegData^.Data, FDataSize);
          end
          else if formatetcIn.cfFormat = CF_FILEDESCRIPTOR then
          begin
            with PFileGroupDescriptorA(LPtrLocal)^ do
            begin
              cItems := 1;
              with fgd[0] do
              begin
                dwFlags := FD_FILESIZE or FD_WRITESTIME;
                nFileSizeLow := DWORD(FDataSize);
                nFileSizeHigh := DWORD(FDataSize shr 32);
                GetSystemTime(LRecSysTime);
                SystemTimeToFileTime(LRecSysTime, ftLastWriteTime);
                // the memory is zeroed
                LStrAnsi := WideToAnsiFileName(UTF8Decode(FFileName), MAX_PATH - 1);
                Move(PAnsiChar(LStrAnsi)^, cFileName, Length(LStrAnsi));
              end;
            end;
          end
          else if formatetcIn.cfFormat = CF_FILEDESCRIPTORW then
          begin
            with PFileGroupDescriptorW(LPtrLocal)^ do
            begin
              cItems := 1;
              with fgd[0] do
              begin
                dwFlags := FD_FILESIZE or FD_WRITESTIME;
                nFileSizeLow := DWORD(FDataSize);
                nFileSizeHigh := DWORD(FDataSize shr 32);
                GetSystemTime(LRecSysTime);
                SystemTimeToFileTime(LRecSysTime, ftLastWriteTime);
                LStrName := UTF8Decode(FFileName);
                Move(PWideChar(LStrName)^, cFileName,
                  Min(Length(LStrName), MAX_PATH - 1) * SizeOf(WideChar));
              end;
            end;
          end
          else
          begin
            Move(FData^, LPtrLocal^, LIntDataSize);
          end;
        except
          Result := E_OUTOFMEMORY;
          GlobalFree(medium.hGlobal);
          medium.hGlobal := 0;
        end;
      finally
        GlobalUnlock(medium.hGlobal);
      end;
    end;
  end;
end;

// not supported, only GetData

function TTHDataObject.GetDataHere(const formatetc: TFormatEtc;
  out medium: TStgMedium): HResult;
begin
  Result := DV_E_FORMATETC;
end;

// do we support the desired format?

function TTHDataObject.QueryGetData(const formatetc: TFormatEtc): HResult;
begin
  Result := DV_E_FORMATETC;
  with formatetc do
  begin
    if dwAspect <> DVASPECT_CONTENT then
      Result := DV_E_DVASPECT
    else if not Bool(tymed and TYMED_HGLOBAL)
      { multiple tymeds may be queried (e.g. from explorer, wordpad) }then
      Result := DV_E_TYMED
    else if (lindex <> -1) and ((cfFormat <> CF_FILECONTENTS) and (Lindex <> 0))
      then
      Result := DV_E_LINDEX
    else if (cfFormat = CF_THHEXEDITOR) or (cfFormat = CF_TEXT) or
      (cfFormat = CF_FILEDESCRIPTOR) or (cfFormat = CF_FILEDESCRIPTORW) or
      (cfFormat = CF_FILECONTENTS) then
      Result := S_OK
    else if cfFormat = CF_UNICODETEXT then
    begin
      if not FNoUnicode then
        Result := S_OK;
    end
    else if cfFormat = CF_REGEDIT_HEXDATA then
    begin
      // this format holds a 32 bit size
      if FDataSize <= THMaxClipDataSize then
        Result := S_OK;
    end;
  end;
end;

// check for dropeffect calls (dodragdrop not always return the real effect)

function TTHDataObject.SetData(const formatetc: TFormatEtc; var medium:
  TStgMedium; fRelease: BOOL): HResult;
var
  LPtrEffect: PDWORD;
begin
  Result := E_NOTIMPL;
  if ((formatetc.cfFormat = CF_PERFORMEDDROPEFFECT) or (formatetc.cfFormat =
    CF_LOGICALPERFORMEDDROPEFFECT)) and (medium.tymed = TYMED_HGLOBAL) then
  begin
    Result := S_OK;
    // check drop effect
    LPtrEffect := GlobalLock(medium.hGlobal);
    try
      FHasDropEffect := True;
      FDropEffect := LPtrEffect^;
    finally
      GlobalUnLock(medium.hGlobal);
    end;
  end;
  if fRelease then
    ReleaseStgMedium(medium);
end;

{ TTHCanvasPrinter }

constructor TTHCanvasPrinter.Create(AEditor: TTHHexEditorEx; ACanvas: TCanvas;
  AFlags: TTHPrintFlags; AMargins: TRect; AHeaders: TTHPrintHeaders);
begin
  inherited Create;
  FMargins := AMargins;
  FCanvas := ACanvas;
  FFlags := AFlags;
  FEditor := AEditor;
  FColors := AEditor.Colors;
  FFontColor := AEditor.Font.Color;
  // with the background colour on paper the page shows the editor as it is
  // (also dark): the colours of the editor
  if (AEditor.PrintColors <> '') and not (pfUseBackgroundColor in AFlags) then
    ReadPrintColors(AEditor.PrintColors);
  FHeaders[0] := AHeaders[0];
  FHeaders[1] := AHeaders[1];
  GetLinesPerPage;
end;

destructor TTHCanvasPrinter.Destroy;
begin
  if FOwnColors then
    FColors.Free;
  inherited Destroy;
end;

procedure TTHCanvasPrinter.ReadPrintColors(const Lines: string);
var
  sl: TStringList;
  i, n: Integer;
  Prop: string;
  Fnt: TFont;
begin
  FColors := TTHColors.Create(nil);
  FOwnColors := True;
  FColors.Assign(FEditor.Colors);
  sl := TStringList.Create;
  Fnt := TFont.Create;
  try
    Fnt.Color := FFontColor;
    sl.Text := Lines;
    for i := 0 to Pred(sl.Count) do
    begin
      n := StrToIntDef(Copy(sl.Names[i], 2, MaxInt), -1);
      if (n < Low(TH_PUBLIC_PROPS)) or (n > High(TH_PUBLIC_PROPS)) then
        Continue;
      Prop := TH_PUBLIC_PROPS[n];
      if AnsiStartsText('Colors.', Prop) then
        SetPropertyFromText(FColors, Copy(Prop, 8, MaxInt), sl.ValueFromIndex[i])
      else if SameText(Prop, 'Font.Color') then
        SetPropertyFromText(Fnt, 'Color', sl.ValueFromIndex[i]);
    end;
    FFontColor := Fnt.Color;
  finally
    Fnt.Free;
    sl.Free;
  end;
end;

// replace the % variables

function TTHCanvasPrinter.BuildHeader(const S: string; const Page: integer):
  string;
var
  LIntLoop: integer;
begin
  Result := '';
  LIntLoop := 1;
  while LIntLoop <= Length(S) do
  begin
    if (S[LIntLoop] = '%') and (LIntLoop < Length(S)) then
    begin
      Inc(LIntLoop);
      case S[LIntLoop] of
        'f': Result := Result + ExtractFileName(FEditor.Filename);
        'F': Result := Result + FEditor.Filename;
        'p': Result := Result + IntToRadix(Page, 10);
        'P': Result := Result + IntToRadix(FPages, 10);
        't': Result := Result + TimeToStr(now);
        'd': Result := Result + DateToStr(now);
        '>':
          begin
            Result := Result + FEditor.Charset.Name;
          end;
        '<':
          begin
            Result := Result + FEditor.Charset.ShortName;
          end
      else
        Result := Result + '%' + S[LIntLoop];
      end;
    end
    else
      Result := Result + S[LIntLoop];
    Inc(LIntLoop);
  end;
end;

// calculate and draw page

procedure TTHCanvasPrinter.Draw(const Page: integer);
begin
  DrawOrCalc(False, Page);
end;

type
  // text and color attributes per character
  TCellAttribute = record
    Back: TColor;
    Fore: TColor;
    Bold: boolean;
    BoldForce: boolean;
    // the second half of a character beyond U+FFFF
    Tail: WideChar;
  end;

  TCellAttributes = array of TCellAttribute;

  TTextWithAttr = record
    Text: WideString;
    Attributes: TCellAttributes;
  end;

  // calculate lines per page and/or draw page

function TTHCanvasPrinter.DrawOrCalc(const JustCalc: boolean; const Page:
  integer): integer;

  // return one line of data
  function GetOneLine(CurPosition, EndPosition: Int64; const MinLen: integer):
      TTextWithAttr;

    // add spacer
    procedure AddSpacer(UseDefAttr: boolean = False);
    begin
      Result.Text := Result.Text + ' ';
      SetLength(Result.Attributes, Length(Result.Attributes) + 1);
      if UseDefAttr or (Length(Result.Attributes) = 1) then
        with Result.Attributes[Length(Result.Attributes) - 1] do
        begin
          Bold := False;
          BoldForce:= False;
          Fore := FFontColor;
          Back := FColors.Background;
        end
      else
        Result.Attributes[Length(Result.Attributes) - 1] :=
          Result.Attributes[Length(Result.Attributes) - 2];
      Result.Attributes[Length(Result.Attributes) - 1].Tail := #0;
    end;

    // get hex representation of data (or empty if > datasize)
    function GetByteHex(CurPosition, EndPosition: Int64): string;
    begin
      if CurPosition > EndPosition then
        Result := '  '
      else
      begin
        if FEditor.HexLowerCase then
          Result := LowerCase(IntToRadixLen(FEditor.Data[CurPosition], 16, 2))
        else
          Result := UpperCase(IntToRadixLen(FEditor.Data[CurPosition], 16, 2));
        if FEditor.SwapNibbles and (Length(Result) = 2) then
          Result := Result[2] + Result[1];
      end;
    end;
  var
    LIntLoop,
      LIntLoopAttr: integer;
    LStrPart: string;
    LFollows: Boolean;
    LStrCell: UnicodeString;
    lBold: boolean;
    lOdd: boolean;
    lFore,
      lBack: TColor;
  begin
    Application.ProcessMessages;
    LStrPart := FEditor.GetOffsetString(CurPosition);

    if LStrPart <> '' then
    begin
      LStrPart := StringOfChar(' ', MinLen - Length(LStrPart)) + LStrPart;
      if (not (pfUseBackgroundColor in FFlags)) or (pfMonochrome in FFlags) then
        LStrPart := LStrPart + ':';
      LStrPart := LStrPart + ' ';
    end;

    Result.Text := LStrPart;
    SetLength(Result.Attributes, Length(Result.Text));
    lBold := (FEditor.Row - FEditor.FixedRows) = (CurPosition div
      FEditor.BytesPerRow);
    for lIntLoop := 1 to Length(Result.Text) do
      with Result.Attributes[lIntLoop - 1] do
      begin
        Bold := lBold;
          BoldForce:= False;
        if (lIntLoop = Length(Result.Text)) or (not (pfUseBackgroundColor in
          FFlags)) then
        begin
          if (lIntLoop = Length(Result.Text)) and (pfUseBackgroundColor in
            FFlags) then
            Bold := False;
          Fore := FFontColor;
          Back := FColors.Background;
        end
        else
        begin
          if lBold then
          begin
            if (pfUseBackgroundColor in FFlags) and not (pfMonochrome in FFlags)
              then
              Bold := False;
            Fore := FColors.CurrentOffset;
            Back := FColors.CurrentOffsetBackground;
          end
          else
          begin
            Fore := FColors.Offset;
            Back := FColors.OffsetBackground;
          end;
        end;
      end;

    LFore := FColors.OddColumn;
    if FEditor.InCharField then
      LBack := FColors.Background
    else
      lBack := FColors.ActiveFieldBackground;
    lOdd := True;
    for LIntLoop := 1 to FEditor.BytesPerRow do
    begin
      LStrPart := GetByteHex(CurPosition - 1 + LIntLoop, EndPosition);
      Result.Text := Result.Text + LStrPart;
      LIntLoopAttr := Length(Result.Attributes);
      SetLength(Result.Attributes, Length(Result.Attributes) +
        Length(LStrPart));

      for LIntLoopAttr := LIntLoopAttr to Pred(Length(Result.Attributes)) do
        with Result.Attributes[LIntLoopAttr] do
        begin
          Bold := FEditor.IsSelected(CurPosition - 1 + LIntLoop);
          Fore := LFore;
          Back := LBack;
          if FEditor.ByteChanged[CurPosition - 1 + LIntLoop] then
          begin
            Fore := FColors.ChangedText;
            Back := FColors.ChangedBackGround;
          end;
          if Assigned(FEditor.OnGetColor) then
          begin
            FEditor.FDrawDataPosition := CurPosition - 1 + LIntLoop;
            FEditor.FDrawDataPositionIsHex := True;
            FEditor.OnGetColor(FEditor, Fore, Back, BoldForce);
          end;
        end;

      if LIntLoop < FEditor.BytesPerRow then
      begin

        if (FEditor.BytesPerBlock > 1) and ((LIntLoop mod FEditor.BytesPerBlock)
          = 0) then
          AddSpacer;

        if (LIntLoop mod FEditor.BytesPerColumn) = 0 then
        begin
          AddSpacer;
          lOdd := not lOdd;
          if lOdd then
          begin
            LFore := FColors.OddColumn;
            if FEditor.InCharField then
              LBack := FColors.Background
            else
              lBack := FColors.ActiveFieldBackground;
          end
          else
          begin
            LFore := FColors.EvenColumn;
            if FEditor.InCharField then
              LBack := FColors.Background
            else
              lBack := FColors.ActiveFieldBackground;
          end;
        end;
      end;
    end;

    AddSpacer(True);
    AddSpacer(True);

    if not FEditor.Charset.Wide then
    begin
      for LIntLoop := 1 to FEditor.BytesPerRow do
      begin
        LStrCell := '';
        LFollows := False;
        if (CurPosition + LIntLoop - 1) > EndPosition then
          Result.Text := Result.Text + ' '
        else
        begin
          LStrCell := FEditor.CellText(CurPosition + LIntLoop - 1, LFollows);
          Result.Text := Result.Text + LStrCell[1];
        end;

        SetLength(Result.Attributes, Length(Result.Attributes) + 1);

        with Result.Attributes[Pred(Length(Result.Attributes))] do
        begin
          if Length(LStrCell) > 1 then
            Tail := LStrCell[2];
          Bold := FEditor.IsSelected(CurPosition - 1 + LIntLoop);
          if FEditor.ByteChanged[CurPosition - 1 + LIntLoop] then
          begin
            Fore := FColors.ChangedText;
            Back := FColors.ChangedBackGround;
          end
          else
          begin
            Fore := FFontColor;
            if not FEditor.InCharField then
              Back := FColors.Background
            else
              Back := FColors.ActiveFieldBackground;
          end;
          if Assigned(FEditor.OnGetColor) then
          begin
            FEditor.FDrawDataPosition := CurPosition - 1 + LIntLoop;
            FEditor.FDrawDataPositionIsHex := False;
            FEditor.OnGetColor(FEditor, Fore, Back, BoldForce);
          end;
          if LFollows then
            Fore := PaleColor(Fore, Back);
        end;

        if LIntLoop < FEditor.BytesPerRow then
        begin
          if (FEditor.BytesPerBlock > 1) and FEditor.SeparateBlocksInCharField and
            ((LIntLoop mod FEditor.BytesPerBlock) = 0) then
            AddSpacer;

          if (FEditor.UsedRulerBytesPerUnit <> 1) and
            ((LIntLoop mod FEditor.UsedRulerBytesPerUnit) = 0) then
            AddSpacer;
        end;
      end;
    end
    else
      for LIntLoop := 0 to Pred(FEditor.BytesPerRow) div 2 do
      begin
        if (CurPosition + (LIntLoop * 2)) > EndPosition then
          Result.Text := Result.Text + ' '
        else
          Result.Text := Result.Text + FEditor.CellText(CurPosition + (LIntLoop * 2), LFollows);

        SetLength(Result.Attributes, Length(Result.Attributes) + 1);

        with Result.Attributes[Pred(Length(Result.Attributes))] do
        begin
          Bold := FEditor.IsSelected(CurPosition + (LIntLoop * 2));
          if FEditor.ByteChanged[CurPosition + (LIntLoop * 2)] or
            FEditor.ByteChanged[(CurPosition + (LIntLoop * 2)) + 1] then
          begin
            Fore := FColors.ChangedText;
            Back := FColors.ChangedBackGround;
          end
          else
          begin
            Fore := FFontColor;
            if not FEditor.InCharField then
              Back := FColors.Background
            else
              Back := FColors.ActiveFieldBackground;
          end;
          if Assigned(FEditor.OnGetColor) then
          begin
            FEditor.FDrawDataPosition := CurPosition + LIntLoop * 2;
            FEditor.FDrawDataPositionIsHex := False;
            FEditor.OnGetColor(FEditor, Fore, Back, BoldForce);
          end;
        end;

        if LIntLoop < FEditor.BytesPerRow then
        begin
          if (FEditor.BytesPerBlock > 1) and FEditor.SeparateBlocksInCharField
            and
            (((LIntLoop + 1) mod (FEditor.BytesPerBlock div 2)) = 0) then
            AddSpacer;

          if (FEditor.UsedRulerBytesPerUnit <> 2) and (((LIntLoop * 2) mod
            FEditor.UsedRulerBytesPerUnit) = 0) then
            AddSpacer;
        end;
      end;
  end;

  // return ruler line
  function GetRulerLine(MinLen: integer): TTextWithAttr;

    // add spacer
    procedure AddSpacer;
    begin
      Result.Text := Result.Text + ' ';
      SetLength(Result.Attributes, Length(Result.Attributes) + 1);
      with Result.Attributes[Length(Result.Attributes) - 1] do
      begin
        Bold := False;
          BoldForce:= False;
        Fore := FColors.Offset;
        Back := FColors.OffsetBackground;
      end
    end;

  var
    LIntLoop: integer;
    LStrPart: string;
    lBold: boolean;
  begin
    Application.ProcessMessages;

    if MinLen > 0 then
    begin
      LStrPart := StringOfChar(' ', MinLen);
      if (not (pfUseBackgroundColor in FFlags)) or (pfMonochrome in FFlags) then
        LStrPart := LStrPart + ' ';
      LStrPart := LStrPart + ' ';
    end;

    Result.Text := LStrPart;
    SetLength(Result.Attributes, Length(Result.Text));
    for lIntLoop := 1 to Length(Result.Text) do
      with Result.Attributes[lIntLoop - 1] do
      begin
        Fore := FColors.Offset;
        Back := FColors.OffsetBackGround;
      end;

    for lIntLoop := 1 to Length(FEditor.FRulerString) do
    begin
      Result.Text := Result.Text + FEditor.FRulerString[lIntLoop];
      SetLength(Result.Attributes, Succ(Length(Result.Attributes)));
      lBold := (FEditor.Col - 1) = lIntLoop;
      with Result.Attributes[Pred(Length(Result.Attributes))] do
      begin
        Bold := lBold;
          BoldForce:= False;
        if (lIntLoop = Length(Result.Text)) or (not (pfUseBackgroundColor in
          FFlags)) then
        begin
          if (lIntLoop = Length(Result.Text)) and (pfUseBackgroundColor in
            FFlags) then
            Bold := False;
          Fore := FFontColor;
          Back := FColors.Background;
        end
        else
        begin
          if lBold then
          begin
            if (pfUseBackgroundColor in FFlags) and not (pfMonochrome in FFlags)
              then
              Bold := False;
            Fore := FColors.CurrentOffset;
            Back := FColors.CurrentOffsetBackground;
          end
          else
          begin
            Fore := FColors.Offset;
            Back := FColors.OffsetBackground;
          end;
        end;
      end;
      if lIntLoop <> Length(FEditor.FRulerString) then
      begin
        if (FEditor.BytesPerBlock > 1) and ((LIntLoop mod (FEditor.BytesPerBlock *
          2)) = 0) then
          AddSpacer;
        if (LIntLoop mod (FEditor.BytesPerColumn * 2)) = 0 then
          AddSpacer;
      end;
    end;

    AddSpacer; AddSpacer;

    for lIntLoop := 1 to Length(FEditor.FRulerCharString) do
    begin
      Result.Text := Result.Text + FEditor.FRulerCharString[lIntLoop];
      SetLength(Result.Attributes, Succ(Length(Result.Attributes)));
      lBold := (FEditor.Col - 2 - (FEditor.BytesPerRow * 2)) = lIntLoop;
      with Result.Attributes[Pred(Length(Result.Attributes))] do
      begin
        Bold := lBold;
          BoldForce:= False;
        if (lIntLoop = Length(Result.Text)) or (not (pfUseBackgroundColor in
          FFlags)) then
        begin
          if (lIntLoop = Length(Result.Text)) and (pfUseBackgroundColor in
            FFlags) then
            Bold := False;
          Fore := FFontColor;
          Back := FColors.Background;
        end
        else
        begin
          if lBold then
          begin
            if (pfUseBackgroundColor in FFlags) and not (pfMonochrome in FFlags)
              then
              Bold := False;
            Fore := FColors.CurrentOffset;
            Back := FColors.CurrentOffsetBackground;
          end
          else
          begin
            Fore := FColors.Offset;
            Back := FColors.OffsetBackground;
          end;
        end;
      end;
      if lIntLoop <> Length(FEditor.FRulerCharString) then
      begin
        if not FEditor.Charset.Wide then
        begin
          if (FEditor.BytesPerBlock > 1) and FEditor.SeparateBlocksInCharField and
            ((LIntLoop mod FEditor.BytesPerBlock) = 0) then
            AddSpacer;

          if (FEditor.UsedRulerBytesPerUnit <> 1) and
            ((LIntLoop mod FEditor.UsedRulerBytesPerUnit) = 0) then
            AddSpacer;
        end
        else
        begin
          if (FEditor.BytesPerBlock > 1) and FEditor.SeparateBlocksInCharField
            and
            ((LIntLoop mod (FEditor.BytesPerBlock div 2)) = 0) then
            AddSpacer;

          if (FEditor.UsedRulerBytesPerUnit <> 2) and ((((LIntLoop-1) * 2) mod
            FEditor.UsedRulerBytesPerUnit) = 0) then
            AddSpacer;
        end;
      end;
    end;
  end;

  // render a header to the canvas
  procedure DrawHeader(const LeftPos, Y, RightPos: integer; StrText: string);
  var
    LStrLeft, LStrCenter, LStrRight: string;
    LIntPipe, LIntOldBKMode, LIntOldAlign: integer;
    LIntGap, LIntFree, LIntW: integer;
    LIntRect: TRect;
  begin
    LStrLeft := '';
    LStrCenter := '';
    LStrRight := '';
    LIntPipe := Pos('|', StrText);
    if LIntPipe > 0 then
    begin
      LStrLeft := Copy(StrText, 1, LIntPipe - 1);
      Delete(StrText, 1, LIntPipe);
      LIntPipe := Pos('|', StrText);
      if LIntPipe > 0 then
      begin
        LStrCenter := Copy(StrText, 1, LIntPipe - 1);
        Delete(StrText, 1, LIntPipe);
        if StrText <> '' then
          LStrRight := StrText;
      end
      else
        LStrCenter := StrText;
    end
    else
      LStrLeft := StrText;

    LIntOldAlign := GetTextAlign(FCanvas.Handle);
    LIntOldBKMode := GetBKMode(FCanvas.Handle);
    try
      SetBKMode(FCanvas.Handle, TRANSPARENT);
      LIntRect := Rect(LeftPos, Y, RightPos, Y+FCanvas.TextHeight('Yy'));
      if LStrRight <> '' then
      begin
        SetTextAlign(FCanvas.Handle, TA_TOP or TA_RIGHT);
        ExtTextOutW(FCanvas.Handle, RightPos, Y, ETO_CLIPPED,
          @LIntRect, PWideChar(UnicodeString(LStrRight)), Length(UnicodeString(LStrRight)), nil);
      end;
      // the right part keeps its place, center and left part are shortened, so
      // that a long file name does not run into it
      LIntGap := FCanvas.TextWidth('  ');
      LIntFree := RightPos;
      if LStrRight <> '' then
        LIntFree := RightPos - FCanvas.TextWidth(LStrRight) - LIntGap;
      if LStrCenter <> '' then
      begin
        SetTextAlign(FCanvas.Handle, TA_TOP or TA_LEFT);
        LIntW := FCanvas.TextWidth(LStrCenter);
        LIntRect.Left := LeftPos + ((RightPos - LeftPos - LIntW) div 2);
        if LIntRect.Left + LIntW > LIntFree then
          LIntRect.Left := LIntFree - LIntW;
        if LIntRect.Left < LeftPos then
          LIntRect.Left := LeftPos;
        LIntRect.Right := LIntFree;
        DrawTextW(FCanvas.Handle, PWideChar(UnicodeString(LStrCenter)), -1, LIntRect,
          DT_LEFT or DT_TOP or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
        LIntFree := LIntRect.Left - LIntGap;
      end;
      if (LStrLeft <> '') and (LIntFree > LeftPos) then
      begin
        SetTextAlign(FCanvas.Handle, TA_TOP or TA_LEFT);
        LIntRect.Left := LeftPos;
        LIntRect.Right := LIntFree;
        DrawTextW(FCanvas.Handle, PWideChar(UnicodeString(LStrLeft)), -1, LIntRect,
          DT_LEFT or DT_TOP or DT_SINGLELINE or DT_NOPREFIX or DT_PATH_ELLIPSIS);
      end;
    finally
      SetTextAlign(FCanvas.Handle, LIntOldAlign);
      SetBKMode(FCanvas.Handle, LIntOldBKMode);
    end;
  end;
var
  LfntTemp: TFont;
  LRecTextAttr: TTextWithAttr;
  LStrCell: UnicodeString;
  LIntWidth,
    LIntHeight,
    LIntLeft,
    LIntY,
    LIntMaxY: integer;
  LIntDataPos,
    LIntDataEnd,
    LIntDataStart: Int64;
  LclrFSave: TColor;
  LclrBSave: TColor;
  LfstSave: TFontStyles;
  LIntLoop: integer;
  LIntMinWidth: integer;
  LRectOut: TRect;
begin
  FPrintHeaders[0] := BuildHeader(FHeaders[0], Page);
  FPrintHeaders[1] := BuildHeader(FHeaders[1], Page);
  Result := -1;
  if (not Assigned(FEditor)) or (FEditor.DataSize < 1) then
    Exit;

  LIntMinWidth := Length(FEditor.GetOffsetString(FEditor.DataSize));

  if (not JustCalc) and (FLinesPerPage < 1) then
    Exit;

  if (pfSelectionOnly in FFlags) and (FEditor.SelCount > 0) then
  begin
    LIntDataEnd := FEditor.SelEnd;
    LIntDataStart := FEditor.SelStart;
    if LIntDataStart > LIntDataEnd then
    begin
      LIntDataStart := FEditor.SelEnd;
      LIntDataEnd := FEditor.SelStart;
    end;
  end
  else
  begin
    if (pfCurrentViewOnly in FFlags) then
    begin
      LIntDataStart := FEditor.DisplayStart;
      LIntDataEnd := FEditor.DisplayEnd;
    end
    else
    begin
      LIntDataStart := 0;
      LIntDataEnd := Pred(FEditor.DataSize);
    end;
  end;

  if not (JustCalc) then
    LIntDataStart := LIntDataStart + (Int64(Page - 1) * (fLinesPerPage *
      FEditor.BytesPerRow));

  if LIntDataStart > LIntDataEnd then
    Exit;

  Result := 0;
// calculate the length of a line
  LRecTextAttr := GetOneLine(LIntDataStart, LIntDataEnd, LIntMinWidth);
  LfntTemp := TFont.Create;
  LfntTemp.Assign(FCanvas.Font);
  try
    if (pfMonochrome in FFlags) or (not (pfUseBackgroundColor in FFlags))
      then
      FCanvas.Brush.Color := clWhite
    else
      FCanvas.Brush.Color := FColors.Background;
    FCanvas.Brush.Style := bsSolid;
    if (pfMonochrome in FFlags) then
      FCanvas.Font.Color := clBlack
    else
      FCanvas.Font.Color := FFontColor;
    if not JustCalc then
      FCanvas.FillRect(FMargins);
    LIntWidth := FCanvas.TextWidth(UTF16ToUTF8(LRecTextAttr.Text)); // the lcl measures utf-8
    while (LIntWidth > (FMargins.Right - FMargins.Left)) and
      (FCanvas.Font.Size
      > 1) do
    begin
      FCanvas.Font.Size := FCanvas.Font.Size - 1;
      LIntWidth := FCanvas.TextWidth(UTF16ToUTF8(LRecTextAttr.Text));
    end;

    LIntHeight := FCanvas.TextHeight(UTF16ToUTF8(LRecTextAttr.Text));

    LIntDataPos := LIntDataStart;
    LIntY := FMargins.Top;
    LIntMaxY := FMargins.Bottom;
    FPrintHeaders[0] := BuildHeader(FHeaders[0], Page);
    FPrintHeaders[1] := BuildHeader(FHeaders[1], Page);
    if FPrintHeaders[0] <> '' then
    begin
      if not JustCalc then
      begin
        DrawHeader(FMargins.Left, LIntY, FMargins.Right, FPrintHeaders[0]);
        FCanvas.MoveTo(FMargins.Left, LIntY + LIntHeight);
        FCanvas.LineTo(FMargins.Right, LIntY + LIntHeight);
      end;
      LIntY := LIntY + LIntHeight + LIntHeight;
    end;

    if FPrintHeaders[1] <> '' then
      LIntMaxY := LIntMaxY - LIntHeight;

    if (pfIncludeRuler in FFlags) and FEditor.ShowRuler then
    begin
      if not JustCalc then
      begin
        LRecTextAttr := GetRulerLine(LIntMinWidth);

        LclrFSave := FCanvas.Font.Color;
        LclrBSave := FCanvas.Brush.Color;
        LfstSave := FCanvas.Font.Style;
        LIntLeft := FMargins.Left;
        for LIntLoop := 1 to Length(LRecTextAttr.Text) do
        begin
          if not (pfMonochrome in FFlags) then
          begin
            FCanvas.Font.Color := LRecTextAttr.Attributes[LIntLoop -
              1].Fore;
            if pfUseBackgroundColor in FFlags then
              FCanvas.Brush.Color := LRecTextAttr.Attributes[LIntLoop -
                1].Back
            else
              if LRecTextAttr.Attributes[LIntLoop - 1].Fore = clWhite then
                FCanvas.Font.Color := clBlack;
          end;

          if FFlags * [pfSelectionBold, pfSelectionOnly] = [pfSelectionBold]
            then
          begin
            if FFlags * [pfMonochrome, pfUseBackgroundColor] =
              [pfUseBackGroundColor] then
            begin
              FCanvas.Font.Style := [];
              if LRecTextAttr.Attributes[LIntLoop - 1].Bold then
              begin
                FCanvas.Font.Color := ColorToRGB(FCanvas.Font.Color) xor
                  $FFFFFF;
                FCanvas.Brush.Color := ColorToRGB(FCanvas.Brush.Color) xor
                  $FFFFFF;
              end;
              if LRecTextAttr.Attributes[LIntLoop - 1].BoldForce then
                FCanvas.Font.Style := [fsBold];
            end
            else
            begin
              if LRecTextAttr.Attributes[LIntLoop - 1].Bold  or LRecTextAttr.Attributes[LIntLoop - 1].BoldForce  then
                FCanvas.Font.Style := [fsBold]
              else
                FCanvas.Font.Style := [];
            end;
          end;

          LRectOut := Rect(LIntLeft, LIntY, LIntLeft +
            FCanvas.TextWidth('w'),
            LIntY + LIntHeight);
          if (not (pfUseBackgroundColor in FFlags)) or (pfMonochrome in
            FFlags) then
            LRectOut.Bottom := LIntY + (LIntHeight * 3 div 2);
          LStrCell := LRecTextAttr.Text[LIntLoop];
          if LRecTextAttr.Attributes[LIntLoop - 1].Tail <> #0 then
            LStrCell := LStrCell + LRecTextAttr.Attributes[LIntLoop - 1].Tail;
          ExtTextOutW(FCanvas.Handle, LIntLeft, LIntY, ETO_CLIPPED or ETO_OPAQUE, @LRectOut,
            PWideChar(LStrCell), Length(LStrCell), nil);
          if (not (pfUseBackgroundColor in FFlags)) or (pfMonochrome in
            FFlags) then
          begin
            FCanvas.MoveTo(LRectOut.Left, LIntY + LIntHeight + 1);
            FCanvas.LineTo(LRectOut.Right + 1, LIntY + LIntHeight + 1);
          end;
          LIntLeft := LRectOut.Right;
        end;
        FCanvas.Font.Color := LclrFSave;
        FCanvas.Brush.Color := LclrBSave;
        FCanvas.Font.Style := LfstSave;

        LRecTextAttr := GetOneLine(LIntDataStart, LIntDataEnd,
          LIntMinWidth);
      end;
      if (not (pfUseBackgroundColor in FFlags)) or (pfMonochrome in FFlags)
        then
        LIntY := LIntY + (LIntHeight * 3 div 2)
      else
        LIntY := LIntY + LIntHeight;
    end;

    while (LIntHeight + LIntY) <= LIntMaxY do
    begin
      if not JustCalc then
      begin
        LclrFSave := FCanvas.Font.Color;
        LclrBSave := FCanvas.Brush.Color;
        LfstSave := FCanvas.Font.Style;
        LIntLeft := FMargins.Left;
        for LIntLoop := 1 to Length(LRecTextAttr.Text) do
        begin
          if not (pfMonochrome in FFlags) then
          begin
            FCanvas.Font.Color := LRecTextAttr.Attributes[LIntLoop -
              1].Fore;
            if pfUseBackgroundColor in FFlags then
              FCanvas.Brush.Color := LRecTextAttr.Attributes[LIntLoop -
                1].Back
            else
              if LRecTextAttr.Attributes[LIntLoop - 1].Fore = clWhite then
                FCanvas.Font.Color := clBlack;
          end;

          if FFlags * [pfSelectionBold, pfSelectionOnly] = [pfSelectionBold]
            then
          begin
            if FFlags * [pfMonochrome, pfUseBackgroundColor] =
              [pfUseBackGroundColor] then
            begin
              FCanvas.Font.Style := [];
              if LRecTextAttr.Attributes[LIntLoop - 1].Bold then
              begin
                FCanvas.Font.Color := ColorToRGB(FCanvas.Font.Color) xor
                  $FFFFFF;
                FCanvas.Brush.Color := ColorToRGB(FCanvas.Brush.Color) xor
                  $FFFFFF;
              end;
              if LRecTextAttr.Attributes[LIntLoop - 1].BoldForce then
                FCanvas.Font.Style := [fsBold];
            end
            else
            begin
              if (LRecTextAttr.Attributes[LIntLoop - 1].Bold)  or LRecTextAttr.Attributes[LIntLoop - 1].BoldForce then
                FCanvas.Font.Style := [fsBold]
              else
                FCanvas.Font.Style := [];
            end;
          end;

          LRectOut := Rect(LIntLeft, LIntY, LIntLeft +
            FCanvas.TextWidth('w'),
            LIntY + LIntHeight);
          LStrCell := LRecTextAttr.Text[LIntLoop];
          if LRecTextAttr.Attributes[LIntLoop - 1].Tail <> #0 then
            LStrCell := LStrCell + LRecTextAttr.Attributes[LIntLoop - 1].Tail;
          ExtTextOutW(FCanvas.Handle, LIntLeft, LIntY, ETO_CLIPPED or ETO_OPAQUE, @LRectOut,
            PWideChar(LStrCell), Length(LStrCell), nil);
          LIntLeft := LRectOut.Right;
        end;
        FCanvas.Font.Color := LclrFSave;
        FCanvas.Brush.Color := LclrBSave;
        FCanvas.Font.Style := LfstSave;
      end;
      Inc(Result);
      LIntDataPos := LIntDataPos + FEditor.BytesPerRow;
      if LIntDataPos > LIntDataEnd then
      begin
        Break;
      end;
      if not JustCalc then
        LRecTextAttr := GetOneLine(LIntDataPos, LIntDataEnd, LIntMinWidth);
      LIntY := LIntY + LIntHeight;
    end;

    if FPrintHeaders[1] <> '' then
      if not JustCalc then
      begin
        DrawHeader(FMargins.Left, FMargins.Bottom - LIntHeight,
          FMargins.Right,
          FPrintHeaders[1]);
        FCanvas.MoveTo(FMargins.Left, FMargins.Bottom - LIntHeight);
        FCanvas.LineTo(FMargins.Right, FMargins.Bottom - LIntHeight);
      end;

  finally
    FCanvas.Font.Assign(LfntTemp);
    LfntTemp.Free;
  end;
end;

// count number of lines per page (as well as number of pages)

function TTHCanvasPrinter.GetLinesPerPage: integer;
var
  LIntSize: Int64;
  LSetTempFlags: TTHPrintFlags;
begin
  LSetTempFlags := FFlags;
  Exclude(FFlags, pfSelectionOnly);
  try
    Result := DrawOrCalc(True, 1);
  finally
    FFlags := LSetTempFlags;
  end;
  FLinesPerPage := Result;
  if pfSelectionOnly in FFlags then
    LIntSize := Abs(FEditor.SelStart - FEditor.SelEnd)
  else if pfCurrentViewOnly in FFlags then
  begin
    LIntSize := Abs(FEditor.DisplayEnd - FEditor.DisplayStart);
  end
  else
    LIntSize := FEditor.DataSize;

  while (LIntSize mod FEditor.BytesPerRow) <> 0 do
    Inc(LIntSize);
  LIntSize := LIntSize div FEditor.BytesPerRow;
  while (LIntSize mod FLinesPerPage) <> 0 do
    Inc(LIntSize);
  // the number of pages fits into an integer
  FPages := integer(LIntSize div FLinesPerPage);
end;

{ TTHPrintOptions }

constructor TTHPrintOptions.Create;
begin
  inherited;
  FMargins := TH_DEF_PRINT_MARGINS;
  FFlags := [pfMonochrome, pfSelectionBold];
end;

// copy props

procedure TTHPrintOptions.Assign(Source: TPersistent);
begin
  inherited;
  if Source is TTHPrintOptions then
    with TTHPrintOptions(Source) do
    begin
      self.FMargins := FMargins;
      self.FHeaders := FHeaders;
      self.FFlags := FFlags;
    end;
end;

// header/footer

function TTHPrintOptions.GetHeader(const Index: integer): string;
begin
  Result := FHeaders[Index];
end;

// margin (mm)

function TTHPrintOptions.GetMargin(const Index: integer): integer;
begin
  case Index of
    1: Result := FMargins.Left;
    2: Result := FMargins.Top;
    3: Result := FMargins.Right;
  else
    Result := FMargins.Bottom;
  end;
end;

// set header/footer

procedure TTHPrintOptions.SetHeader(const Index: integer; const Value:
  string);
begin
  FHeaders[Index] := Value;
end;

// set margin (mm)

procedure TTHPrintOptions.SetMargin(const Index, Value: integer);
begin
  case Index of
    1: FMargins.Left := Value;
    2: FMargins.Top := Value;
    3: FMargins.Right := Value;
  else
    FMargins.Bottom := Value;
  end;
end;

procedure THSetHexClipboardData(Data: Pointer; DataSize: integer; ScrapFileName:
      string; TextAsHex, SwapNibbles: boolean);
begin
  SetClipObject(TTHDataObject.Create(Data, DataSize, ScrapFileName,
      TextAsHex, SwapNibbles, csAnsi));
end;

function GetTHHexEditorClipboardData(var sData: string): boolean;
var
  s: RawByteString;
begin
  sData := '';
  Result := False;
  // the size field comes from another program; version 2 (over 2 GB) is not searched
  if ClipData(CF_THHEXEDITOR, s) and (Length(s) >= SizeOf(TClipData) - 1) then
    with PClipData(PChar(s))^ do
      if (Signature = CLIP_SIG) and (Version = CLIP_VER) and (Size >= 0) and
        (Int64(Size) <= Int64(Length(s)) - (SizeOf(TClipData) - 1)) then
      begin
        SetString(sData, PChar(@Data), Size);
        Result := True;
      end;
end;

const
  // the ShlObj unit of fpc lacks these (values like in delphi)
  CFSTR_FILECONTENTS = 'FileContents';
  CFSTR_FILEDESCRIPTOR = 'FileGroupDescriptor';
  CFSTR_FILEDESCRIPTORW = 'FileGroupDescriptorW';
  CFSTR_PERFORMEDDROPEFFECT = 'Performed DropEffect';

initialization
// register clip formats
OleInitialize(nil);
CF_THHEXEDITOR := RegisterClipboardFormat(PChar(TH_CF));
CF_REGEDIT_HEXDATA := RegisterClipboardFormat(CFSTR_REGEDIT_HEXDATA);
CF_HTML := RegisterClipboardFormat(CFSTR_HTML);
CF_FILECONTENTS := RegisterClipboardFormat(CFSTR_FILECONTENTS);
CF_FILEDESCRIPTOR := RegisterClipboardFormat(CFSTR_FILEDESCRIPTOR);
CF_FILEDESCRIPTORW := RegisterClipboardFormat(CFSTR_FILEDESCRIPTORW);
CF_PERFORMEDDROPEFFECT := RegisterClipboardFormat(CFSTR_PERFORMEDDROPEFFECT);
CF_LOGICALPERFORMEDDROPEFFECT :=
  RegisterClipboardFormat(CFSTR_LOGICALPERFORMEDDROPEFFECT);

finalization
  OleUninitialize;
end.

