(*
  Tiny Hexer - editor window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit ffmChild;

{$MODE DELPHI}

interface

uses
  uMTHForm, Windows, Messages, SysUtils, Classes, Graphics, Controls,
  Forms, uByteSearch, uUtils, uDataConv,
  Dialogs, THHexEditor, THHexEditorEx, THCharsets, fDlgOpenDisk,
  fDlgOpenProcess, THCustomGrid, uRegExpSearch, commctrl, ExtCtrls, uFileWatch, LMessages;

type
  TfmChild = class;

  TOnSectorChanging = procedure(Sender: TfmChild; var CanChange: boolean) of object;

  TfmChild = class(TMTHForm)
    Editor: TTHHexEditorEx;
    procedure FormActivate(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure EditorGetOffsetText(Sender: TObject; const Number: Int64;
      var OffsetText: string);
    procedure EditorKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
  private
{$IFDEF TESTCORE}
  public // tests/orig reach the helpers of the form
{$ENDIF}
    FWinIcon: TIcon;
   FEditorKeyDown: TKeyEvent;
   FChangeVersion: int64;
   FWatchTimer: TTimer; // checks the file each second
   FCurrentFileWatchRec: TFileWatchRec;
    FOnSectorChanging: TOnSectorChanging;
    FCaption: string;
    FSyncView: TfmChild;
    FDoHilite: boolean;
    FSyncOfs: Int64;
    FOffsetFormat: TNumberFormat;
    FRegExpr: TByteRegExp;
    FRecentRegExp: string;
    FDiff: TTHBitArray;
    FDiffVersion: Int64;
    FDiskInfo: TOpenDiskInfo;
    FMemoryInfo: TMyProcessMemoryInfo;
    FCurrentSectorOfs: Int64;
    FOldCurrentSectorOfs: int64;
    FCompareSize: Int64;
    FNumber: Integer;
    FIsDisk: Boolean;
    FIsVirtual: Boolean;
    FIsDiskImage: Boolean;
    // sectors or memory that cannot be written back
    FSourceProtected: Boolean;
    FLoading: Boolean;
    FShowAbsoluteOffset: boolean;
    FSearch: TByteSearch;
    FSearchStart: PtrUInt;
    FSearchSize: Int64;
    FSearchUnit: Integer;
    FOldReadOnlyView: boolean;
    FOldInsertMode: boolean;
    FSectorsInView: Cardinal;
    // W: the one used, never nil
    FRegExpCharset, FRegExpCharsetW: TTHCharset;
    // the active mdi child, whatever has the focus: the only place that sets
    // CurrentHChild
    procedure BecomeCurrent;
    procedure UMGetActive(var Msg: TMessage); message UM_GETACTIVE;
    procedure WMSysCommand(var Msg: TWMSysCommand); message WM_SYSCOMMAND;
    procedure LoadDiskSector;
    procedure LoadProcessMemory;
    procedure CheckProcess(const Msg: string);
    function GetDiffBits(const Index: Int64): Boolean;
    procedure SetDiffBits(const Index: Int64; const Value: Boolean);
    procedure DiffChanged;
    procedure OpenSectors(const Info: TOpenDiskInfo; const Sector: int64;
      const Image: Boolean);
    procedure CheckSector(const Value: int64);
    procedure SetHasDiffBits(const Value: Boolean);
    function GetHasDiffBits: Boolean;
    function GetDiskBool(const Index: Integer): Boolean;
    function GetLastSector: int64;
    procedure SetCurrentSector(const Value: int64);
    function GetVMemBaseAddress: PtrUInt;
    function GetVMemProcess: string;
    procedure EditorFindHandler(Sender: TObject;
      const Pattern: PChar; const PatLength: integer;
      const SearchFrom, SearchUntil: Int64;
      const IgnoreCase: boolean;
      const Wildcard: Char;
      var FoundPos: Int64);
    procedure EditorFindHandlerRE(Sender: TObject;
      const Pattern: PChar; const PatLength: integer;
      const SearchFrom, SearchUntil: Int64;
      const IgnoreCase: boolean;
      const Wildcard: Char;
      var FoundPos: Int64);
    procedure SearchProgress(ACurrent: PChar);
    function GetAbsolutePosition: int64;
    procedure SetAbsolutePosition(const Value: int64);
    procedure TranslateRegExpCharSet(var cb: TSysCharSet);
    procedure TranslateRegExpBothCases(var cb: TSysCharSet);
    function IsRecentRegExp(P: PChar; L: integer; IgnoreCase: Boolean;
  Charset: TTHCharset): boolean;
    function GetCaption: TCaption;
    procedure SetCaption(const Value: TCaption);
    procedure SetIconHandle(const Value: HICON);
    procedure SetOffsetFormat(const Value: TNumberFormat);
    function GetProperties: string;
    procedure SetProperties(const Value: string);
    function GetHighlightDifferences: boolean;
    procedure SetHighlightDifferences(const Value: boolean);
    procedure SetEditorReadOnlyView(const Value: boolean);
    procedure UpdateTitle;
    procedure EditorReadOnlyChanged(Sender: TObject);
    procedure SetShowAbsoluteOffset(const Value: boolean);
    procedure EditorQueryPublicProperty(Sender: TObject;
      const PropertyIndex: integer; var IsPublic: Boolean);
    function GetRegFileName: string;
    function GetVirtualPosition: int64;
    procedure SetVirtualPosition(const Value: int64);
    procedure GetCurrentFileRec(var rec: TFileWatchRec);
    procedure DirWatchChange(Sender: TObject);
  protected
    procedure CreateWnd; override;
    procedure DoShow; override;
    procedure WndProc(var Message: TLMessage); override;
  public
    { position and size that windows chose on the first creation (mdi
      cascade, CW_USEDEFAULT), in coordinates of the mdi client }
    DefaultBounds: TRect;
    DefaultClient: TPoint;
    HasDefaultBounds: Boolean;
    { made while the main window was minimized: windows had no room to choose
      from and made the window tiny }
    NeedsSize: Boolean;
    procedure RestoreDefaultBounds;
    procedure SizeAfterRestore;
  public
    WindowIconIndex: integer;
    // the tab of the window is pinned: it stays at the left of the window bar
    Pinned: boolean;
    // close without asking to save
    DiscardChanges: Boolean;
    // of CheckCanClose, for the macro (MacroWindowCloses)
    CloseAnswer, CloseSavedAs: string;
    { left, top, width and height of the window while it is not maximized, e.g.
      "20,20,600,400", from the corner of the area of the editor windows }
    // names the window as long as it is open, also after "Save as"; never given twice in one run
    property Number: Integer read FNumber;
    function PlaceText: string;
    { where the data come from: 'file', 'drive', 'image' (a file in sector mode),
      'process' or '' for a new window }
    function SourceKind: string;
    // the path, the device or the program
    function SourceName: string;
    // the first sector shown or the address
    function SourceStart: Int64;
    // the sectors shown or the bytes
    function SourceCount: Int64;
    function SourceSectorSize: Int64;
    // False: no such text, nothing is changed
    function SetPlaceText(const S: string): Boolean;
    // windows maximizes all editor windows or none
    function GetAllMaximized: Boolean;
    procedure SetAllMaximized(AValue: Boolean);
    function TabCaption: string;
    { the name to propose when the data are saved as a file: the one of the
      file, without one made from what the window shows }
    function ProposedFileName: string;
    function WindowIcon: TIcon;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetSearchUsingRegExp(DoRegExp: Boolean; Charset: TTHCharset = nil);
    // text in a UTF-16 view is only found where a character begins
    procedure SetSearchUnit(IsText: Boolean; Charset: TTHCharset);
    { the first place from Start on, -1: none }
    function FindFrom(const Pattern: string; Start: Int64; IgnoreCase, UseWildcard: Boolean;
      Wildcard: Char; WholeChar: Boolean = False;
      Stop: Int64 = High(Int64)): Int64;
    property DiffBits[const Index: Int64]: Boolean read GetDiffBits write
    SetDiffBits;
    property HasDiffBits: Boolean read GetHasDiffBits write SetHasDiffBits;
    // another number after every change, in no other window; 0: never compared
    property DiffVersion: Int64 read FDiffVersion;
    property CompareSize: Int64 read FCompareSize write FCompareSize;
    function GetDiff: TTHBitArray;
    procedure OpenDisk(const Info: TOpenDiskInfo; const Sector: int64);
    { reads the file, the sectors or the memory again and drops the changes; if that fails,
      the window stays as it is }
    function CanReload: Boolean;
    procedure Reload;
    { overwrites the loaded data and goes there. what changes data at a given place comes by
      here (command EditReplaceBytes, value editor) and is recorded in a macro }
    procedure ReplaceBytes(APosition: Int64; const AData: TBytes);
    procedure OpenDiskImage(const Info: TOpenDiskInfo; const Sector: int64);
    procedure OpenProcessMemory(const Info: TMyProcessMemoryInfo);

    property IsDisk: Boolean read FIsDisk write FIsDisk;
    property IsVirtual: boolean read FIsVirtual write FIsVirtual;
    property HasPreviousSector: Boolean index 0 read GetDiskBool;
    property HasNextSector: Boolean index 1 read GetDiskBool;
    property SectorsInView: Cardinal read FSectorsInView;
    property CurrentSector: int64 read FCurrentSectorOfs write SetCurrentSector;
    property LastSector: int64 read GetLastSector;
    property ReadOnlyView: boolean write SetEditorReadOnlyView;
    { nothing can be changed: "No editing", a file that windows does not let be
      written, a protected drive or memory. the title, the status bar and
      list_editors show it. not for a window without a file, which can be
      edited and saved under a name }
    function IsReadOnly: Boolean;
    procedure GotoLastPossibleSector;
    procedure NextSector;
    procedure PreviousSector;
    procedure WriteSector;
    // the sectors in the window, for a question
    function SectorText: string;
    property DiskName: string read FDiskInfo.Caption;
    function SectorSize: Integer;
    property AbsolutePosition: int64 read GetAbsolutePosition
      write SetAbsolutePosition;
    property VirtualPosition: int64 read GetVirtualPosition
      write SetVirtualPosition;
    property VMemBaseAddress: PtrUInt read GetVMemBaseAddress;
    property VMemProcess: string read GetVMemProcess;
    procedure WriteProcessMemory(const Base: PtrUInt; const bOnlySelected:
      Boolean);
    // makes sure that the bytes from AStart (absolute) are loaded, on a drive with
    // other sectors if need be. False if they cannot be shown or the user refuses
    function ShowRange(const AStart, ACount: int64): boolean;
    // as Seek of the editor, but on a drive also to a place that is not loaded
    procedure GotoPosition(const AOffset: int64; const AOrigin: integer);
    // selects a range (absolute), ACount 0: only the position
    procedure GotoRange(const AStart, ACount: int64);
    function AbsoluteOffset: int64;
    function AbsoluteSize: int64;
    function PrepareRegExp(sIn: string; IgnoreCase: Boolean; Charset: TTHCharset): string;
    function AbsoluteSelection(const AStart, ACount: int64): boolean;
    property IconHandle: HICON write SetIconHandle;
    property OffsetFormat: TNumberFormat read FOffsetFormat write
      SetOffsetFormat;
    property Properties: string read GetProperties write SetProperties;
    { the own colours of the file in each design, only those that differ from
      the colour set of the design; '' = that of the design }
  public
    ColorsLight, ColorsDark: string;
  public

    procedure DisableSyncView;
    procedure EnableSyncView(SyncTo: TfmChild; const SyncOfs: Int64);
    function IsSyncView(Check: TfmChild): boolean;
    property HighlightDifferences: boolean read GetHighlightDifferences write
      SetHighlightDifferences;
    procedure CheckSync(Force: boolean=False);
    property IsDiskImage: boolean read FIsDiskImage;
    // a drive in read-only view
    function IsDiskReadOnly: boolean;
    // there are changes, and they may be written to the drive or image
    function CanWriteSector: Boolean;
    property ShowAbsoluteOffset: boolean read FShowAbsoluteOffset write
      SetShowAbsoluteOffset;
    property RegFileName: string read GetRegFileName;
    property OnEditorKeyDown: TKeyEvent read FEditorKeyDown write FEditorKeyDown;
    property ChangeVersion: int64 read FChangeVersion write FChangeVersion;
    procedure DisableWatching;
    // watches the file (if the option says so and the folder exists)
    procedure EnableWatching;
    // saves the data under a new name (menu and mcp): title and icon follow
    procedure SaveAs(const AFileName: string);
    // saves to the own file (menu and mcp)
    procedure SaveFile;
  published
    property Caption: TCaption read GetCaption write SetCaption;
  end;

function CurrentHChild: TfmChild;
function CurrentHEditor: TTHHexEditorEx;
function HasCurrentHChild: boolean;
function HChildCount: integer;
function HChildren(const Index: integer): TfmChild;
// nil if it is closed
function WindowByNumber(ANumber: Int64): TfmChild;

// the window that a command opens or switches to; commands may call each other
function CommandWindowBegin: Integer;
procedure CommandShowsWindow(AChild: TfmChild);
// its number, 0 if there is none. AOld: the result of CommandWindowBegin
function CommandWindowEnd(AOld: Integer): Integer;

var
  DiskReadWriteProgress: TCancelProgressEvent = nil;
  GOnSectorChanging: TOnSectorChanging = nil;
  GlobalAppClosing: boolean = False;

implementation

uses uStrings, uMcpText, uRegExpHelper, uEditorDefaults, THMdiFrame, THAnsiText, uCmdCatalog, uMacro;

const
  WM_CHANGEUISTATE = $0127;
  WM_QUERYUISTATE = $0129;
  UIS_CLEAR = 2;

{$R *.lfm}

{ the editor creates the window already on loading the form. windows
  chooses position and size of the mdi child (poDefault -> CW_USEDEFAULT); but
  the lcl then sets the size from the form file. the choice of windows is
  remembered here and restored in RestoreDefaultBounds. }
procedure TfmChild.WndProc(var Message: TLMessage);
begin
  // the lcl sends this on every arrow key in the editor (show the focus
  // rings); the main window has them shown already, windows passes it on
  // anyway and the docked tool windows are painted anew each time
  if (Message.Msg = WM_CHANGEUISTATE) and (LoWord(Message.WParam) = UIS_CLEAR) and
    (Application.MainForm <> nil) and Application.MainForm.HandleAllocated and
    (Windows.SendMessage(Application.MainForm.Handle, WM_QUERYUISTATE, 0, 0) and
    HiWord(Message.WParam) = 0) then
  begin
    Message.Result := 0;
    Exit;
  end;
  inherited WndProc(Message);
end;

procedure TfmChild.CreateWnd;
var
  R, C: TRect;
begin
  inherited CreateWnd;
  if not HasDefaultBounds and (FormStyle = fsMDIChild) and Windows.GetWindowRect(Handle, R) and
    Windows.GetClientRect(Handle, C) then
  begin
    MapWindowPoints(0, GetParent(Handle), R, 2);
    DefaultBounds := R;
    DefaultClient := Point(C.Right, C.Bottom);
    HasDefaultBounds := True;
    NeedsSize := IsIconic(Application.MainFormHandle);
  end;
  if FormStyle = fsMDIChild then
  begin
    // not minimizable (BorderIcons; windows gives an mdi child the style of
    // its own): no minimize button in the caption and the tab bar
    SetWindowLong(Handle, GWL_STYLE, GetWindowLong(Handle, GWL_STYLE) and not WS_MINIMIZEBOX);
    InstallMdiFrame(Handle, BecomeCurrent);
    // windows has chosen the place. with poDefault the lcl looks for the
    // screen of the window: there is none (access violation) while the main
    // window is minimized
    Position := poDesigned;
  end;
end;

{ about the size windows gives to a new window; a maximized one stays so }
procedure TfmChild.SizeAfterRestore;
var
  P: TWindowPlacement;
  C: TRect;
begin
  if not NeedsSize or not HandleAllocated or
    not Windows.GetClientRect(GetParent(Handle), C) then
    Exit;
  NeedsSize := False;
  P := Default(TWindowPlacement);
  P.length := SizeOf(P);
  if not GetWindowPlacement(Handle, @P) then
    Exit;
  P.rcNormalPosition.Right := P.rcNormalPosition.Left + C.Right * 7 div 8;
  P.rcNormalPosition.Bottom := P.rcNormalPosition.Top + C.Bottom * 3 div 4;
  SetWindowPlacement(Handle, @P);
end;

function TfmChild.SourceKind: string;
begin
  if IsVirtual then
    Result := 'process'
  else if IsDiskImage then
    Result := 'image'
  else if IsDisk then
    Result := 'drive'
  else if Editor.HasFile then
    Result := 'file'
  else
    Result := '';
end;

function TfmChild.SourceName: string;
begin
  if IsVirtual then
    Result := FMemoryInfo.szProc
  else if IsDisk then
    Result := FDiskInfo.Device
  else if Editor.HasFile then
    Result := Editor.FileName
  else
    Result := '';
end;

function TfmChild.SourceStart: Int64;
begin
  if IsVirtual then
    Result := Int64(PtrUInt(FMemoryInfo._BaseAddress))
  else if IsDisk then
    Result := CurrentSector
  else
    Result := 0;
end;

function TfmChild.SourceCount: Int64;
begin
  if IsVirtual then
    Result := FMemoryInfo._MaxBlockSize
  else if IsDisk then
    Result := FDiskInfo.SectorsAtOnce
  else
    Result := Editor.DataSize;
end;

function TfmChild.SourceSectorSize: Int64;
begin
  if IsDisk then
    Result := FDiskInfo.BytesPerSector
  else
    Result := 0;
end;

function TfmChild.PlaceText: string;
var
  P: TWindowPlacement;
begin
  P := Default(TWindowPlacement);
  P.length := SizeOf(P);
  if not GetWindowPlacement(Handle, @P) then
    RaiseLastOSError;
  with P.rcNormalPosition do
    Result := Format('%d,%d,%d,%d', [Left, Top, Right - Left, Bottom - Top]);
end;

function TfmChild.SetPlaceText(const S: string): Boolean;
const
  MAX_PLACE = 30000;
var
  P: TWindowPlacement;
  Parts: TStringArray;
  V: array[0..3] of Integer;
  i: Integer;
begin
  Result := False;
  Parts := S.Split([',']);
  if Length(Parts) <> 4 then
    Exit;
  for i := 0 to 3 do
    if not TryStrToInt(Trim(Parts[i]), V[i]) or (Abs(V[i]) > MAX_PLACE) then
      Exit;
  if (V[2] < 1) or (V[3] < 1) then
    Exit;
  Result := True;
  // the size does not wait for a normal main window any more (SizeAfterRestore)
  NeedsSize := False;
  if not IsZoomed(Handle) then
  begin
    // SetWindowPlacement would bring it to the front
    SetWindowPos(Handle, 0, V[0], V[1], V[2], V[3], SWP_NOZORDER or SWP_NOACTIVATE);
    Exit;
  end;
  P := Default(TWindowPlacement);
  P.length := SizeOf(P);
  if not GetWindowPlacement(Handle, @P) then
    RaiseLastOSError;
  P.rcNormalPosition := Bounds(V[0], V[1], V[2], V[3]);
  SetWindowPlacement(Handle, @P);
end;

function TfmChild.GetAllMaximized: Boolean;
begin
  Result := MaximizedChild(Windows.GetParent(Handle)) <> 0;
end;

procedure TfmChild.SetAllMaximized(AValue: Boolean);
const
  MSGS: array[Boolean] of UINT = (WM_MDIRESTORE, WM_MDIMAXIMIZE);
var
  Client: HWND;
begin
  Client := Windows.GetParent(Handle);
  if AValue <> GetAllMaximized then
    SendMessage(Client, MSGS[AValue], SendMessage(Client, WM_MDIGETACTIVE, 0, 0), 0);
end;

{ until the first show the lcl lets neither moving nor resizing through
  with poDefault; so set the values via the lcl (Left/Top of the window,
  Width/Height of the client area) and switch to poDesigned. }
procedure TfmChild.RestoreDefaultBounds;
begin
  if HasDefaultBounds then
  begin
    Position := poDesigned;
    // made while the main window was minimized: the client area is empty, and
    // windows allows no window that small. next to a maximized one the lcl and
    // windows corrected each other until the lcl gave up (ELayoutException).
    // the window keeps its size until SizeAfterRestore
    if NeedsSize then
      SetBounds(DefaultBounds.Left, DefaultBounds.Top, Width, Height)
    else
      SetBounds(DefaultBounds.Left, DefaultBounds.Top, DefaultClient.X, DefaultClient.Y);
  end;
end;

var
  EditorListSection: TRTLCriticalSection;
  _FGlobalEditorChildren: TList;
  _LastNumber: Integer = 0;
  _CommandWindow: Integer = 0;
  _FGlobalCurrentChild: TfmChild = nil;


function CurrentHChild: TfmChild;
begin
  Result := _FGlobalCurrentChild;
end;

function CurrentHEditor: TTHHexEditorEx;
begin
  if Assigned(_FGlobalCurrentChild) then
    Result := _FGlobalCurrentChild.Editor
  else
    Result := nil;
end;

function CurrentBackupName(const AFileName: string): string;
begin
  Result := '';
  if HasCurrentHChild then
    Result := CurrentHEditor.BackupName(AFileName);
end;

function HasCurrentHChild: boolean;
begin
  Result := Assigned(_FGlobalCurrentChild);
end;

function HChildCount: integer;
begin
  if _FGlobalEditorChildren = nil then
    Result := 0
  else
    Result := _FGlobalEditorChildren.Count;
end;

function HChildren(const Index: integer): TfmChild;
begin
  Result := _FGlobalEditorChildren[Index];
end;

procedure TfmChild.BecomeCurrent;
var
  Old: TfmChild;
begin
  // the window is made while the form is still loaded: DoShow does it then
  if GlobalAppClosing or (_FGlobalCurrentChild = self) or not Visible or
    ([csLoading, csDestroying] * ComponentState <> []) then
    Exit;
  EnterCriticalSection(EditorListSection);
  try
    Old := _FGlobalCurrentChild;
    _FGlobalCurrentChild := self;
  finally
    LeaveCriticalSection(EditorListSection);
  end;
  if Old <> nil then
    Old.Editor.Invalidate;
  if Assigned(NotifyLink) then
    NotifyLink(lnMDIActivated, self);
end;

procedure TfmChild.DoShow;
begin
  inherited DoShow;
  if (FormStyle = fsMDIChild) and HandleAllocated and IsActiveChild(Handle) then
    BecomeCurrent;
end;

// it has got the focus
procedure TfmChild.FormActivate(Sender: TObject);
begin
  if not GlobalAppClosing then
  begin
    BecomeCurrent;
    NotifyLink(lnMDIFocused, self);
    CheckSync;
  end;
end;

procedure TfmChild.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  MacroWindowCloses(Number, Caption, CloseAnswer, CloseSavedAs);
  EnterCriticalSection(EditorListSection);
  try
    if _FGlobalCurrentChild = self then
        _FGlobalCurrentChild := nil;
  finally
    LeaveCriticalSection(EditorListSection);
  end;
  Action := caFree;
end;

procedure TfmChild.ReplaceBytes(APosition: Int64; const AData: TBytes);
var
  i, n: Integer;
  Changed: array of Boolean;
begin
  n := Length(AData);
  if n = 0 then
    Exit;
  if Editor.ReadOnlyView then
    raise Exception.Create(STR_ERR_REPLACE_READONLY);
  if (APosition < 0) or (APosition > Editor.DataSize - n) then
    raise Exception.CreateFmt(STR_ERR_REPLACE_RANGE, [n, APosition]);
  SetLength(Changed, n);
  for i := 0 to n - 1 do
    Changed[i] := Editor.Data[APosition + i] <> AData[i];
  MacroChangeBegin;
  try
    Editor.Replace(PChar(@AData[0]), APosition, n, n);
  finally
    MacroChangeEnd;
  end;
  // as typed
  if not Editor.InsertMode then
    for i := 0 to n - 1 do
      if Changed[i] then
        Editor.ByteChanged[APosition + i] := True;
  Editor.Seek(APosition, soFromBeginning);
  AddMacroWindowLine(Number, Caption, Format('!CMD.EditReplaceBytes %d, "%s"', [APosition, McpHexBytes(AData, ' ')]));
  UpdateKeyMacroPosition;
end;

procedure TfmChild.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CloseAnswer := '';
  CloseSavedAs := '';
  if Editor.Modified then
    if DiscardChanges then
      CloseAnswer := ANSWER_DISCARD
    else if not Boolean(NotifyLink(lnQueryCanClose, self)) then
      CanClose := False;
end;

function TfmChild.GetDiffBits(const Index: Int64): Boolean;
begin
  if Index >= FDiff.Size then
    Result := False
  else
    Result := FDiff[Index];
end;

var
  LastDiffVersion: Int64 = 0;

procedure TfmChild.DiffChanged;
begin
  Inc(LastDiffVersion);
  FDiffVersion := LastDiffVersion;
end;

procedure TfmChild.SetDiffBits(const Index: Int64; const Value: Boolean);
begin
  FDiff[index] := Value;
  DiffChanged;
end;

procedure TfmChild.FormCreate(Sender: TObject);
begin
  Assert(Editor is TTHCustomGrid);
  SetEditorDefaults(Editor);
  // undo, redo and the clipboard only by the (changeable) shortcuts of the
  // program, else ctrl+z/c/x/v would work in addition to changed ones
  Editor.EditShortCuts := False;
  FEditorKeyDown := nil;
  FChangeVersion := 0;
  FWatchTimer := TTimer.Create(self);
  FWatchTimer.Enabled := False;
  FWatchTimer.Interval := 1000;
  FWatchTimer.OnTimer := DirWatchChange;
  FOldReadOnlyView := False;
  FDoHilite := False;
  FSyncView := nil;
  FSyncOfs := 0;
  FSectorsInView := 0;
  FDiff := TTHBitArray.Create;
  FRegExpr := nil;
  FOffsetFormat := nfHex;
  FRecentRegExp := '';
  FCompareSize := -1;
  FIsDisk := False;
  FIsVirtual := False;
  FSearch := TByteSearch.Create;
  Editor.CreateUndoOnUndoUpdate := True;
  FShowAbsoluteOffset := False;
  Editor.OnQueryPublicProperty := EditorQueryPublicProperty;
  Editor.OnFind := EditorFindHandler;
  Editor.OnReadOnlyChanged := EditorReadOnlyChanged;
  FSearchUnit := 1;
  case FOffsetFormat of
    nfDec: Editor.RulerNumberBase := 10;
    nfOct: Editor.RulerNumberBase := 8;
  else
    Editor.RulerNumberBase := 16;
  end;
end;

procedure TfmChild.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FWatchTimer);
  FreeAndNil(FRegExpr);
  FDiff.Free;
  FSearch.Free;
  NotifyLink(lnMDIClosing, self);
end;

procedure TfmChild.SetHasDiffBits(const Value: Boolean);
begin
  if not Value then
  begin
    FDiff.Size := 0;
    DiffChanged;
    FCompareSize := Editor.DataSize;
    Editor.Invalidate;
  end;
end;

function TfmChild.GetHasDiffBits: Boolean;
begin
  Result := FDiff.Size > 0;
end;

function TfmChild.GetDiff: TTHBitArray;
begin
  Result := FDiff;
end;

procedure TfmChild.OpenDisk(const Info: TOpenDiskInfo; const Sector: int64);
begin
  OpenSectors(Info, Sector, False);
end;

procedure TfmChild.OpenDiskImage(const Info: TOpenDiskInfo; const Sector: int64);
begin
  OpenSectors(Info, Sector, True);
end;

procedure TfmChild.OpenSectors(const Info: TOpenDiskInfo; const Sector: int64;
  const Image: Boolean);
begin
  FIsDisk := True;
  FIsDiskImage := Image;
  FIsVirtual := False;
  FDiskInfo := Info;
  try
    if (Info.SectorsAtOnce < 1) or (Info.BytesPerSector < 1) then
      raise Exception.Create(STR_ERR_SECTOR_SIZE);
    CheckSector(Sector);
    FCurrentSectorOfs := Sector;
    LoadDiskSector;
    if Image then
      ShowAbsoluteOffset := True;
    ReadOnlyView := Info.ReadOnly;
  except
    try
      Editor.Modified := False;
    except
    end;
    PostMessage(Handle, WM_CLOSE, 0, 0);
    raise;
  end;
end;

function TfmChild.CanReload: Boolean;
begin
  Result := Editor.HasFile or IsDisk or IsVirtual;
end;

procedure TfmChild.Reload;
begin
  if IsDisk then
    LoadDiskSector
  else if IsVirtual then
  begin
    CheckProcess(STR_PROC_GONE_READ);
    LoadProcessMemory;
  end
  else
  begin
    Editor.LoadFromFile(Editor.FileName);
    Editor.Modified := False;
    IconHandle := GetFileIconHandle(Editor.FileName);
  end;
end;

procedure TfmChild.CheckSector(const Value: int64);
begin
  if (Value < 0) or (Value > LastSector) then
    raise Exception.CreateFmt(STR_ERR_NO_SECTOR, [Value, LastSector]);
end;

procedure TfmChild.LoadDiskSector;
var
  bInChars: Boolean;
  cr: TCursor;
  cnt, cnt1: Int64;
  iMax, iPos: int64;
  bOldRO: boolean;
  Data: Pointer;
begin
  cr := Screen_WaitCursor;
  bOldRO := Editor.ReadOnlyView;
  Data := nil;
  FLoading := True;
  try
    ReadOnlyView := False;
    with FDiskInfo do
    begin
      bInChars := Editor.InCharField;
      cnt := BytesPerSector * SectorsAtOnce;
      if not FIsDiskImage then
        iMax := ((LastSector+1) * BytesPerSector)
      else
        iMax := GetFileSize(Device);
      iPos := (FCurrentSectorOfs+FirstSector) * BytesPerSector;
      // -1: no such file, reading it tells why
      if (iMax >= 0) and ((cnt + iPos) > iMax) then
        cnt := iMax - iPos;
      CheckDataSize(cnt);
      // first read, then clear the window: an error leaves it as it is
      Data := GetMem(Max(cnt, 1));
      cnt1 := ReadDiskSectors(Data^, Device, iPos, cnt, DiskReadWriteProgress, FIsDiskImage);
      FSourceProtected := (MediumType = mmtCDRom) or not SectorsWritable(Device, FIsDiskImage);
      Editor.CreateEmptyFile(self.Caption);
      Editor.DataSize := cnt;
      Move(Data^, Editor.GetFastPointer(0, cnt)^, cnt);
      if cnt1 <> cnt then
      begin
        Editor.NoSizeChange := False;
        Editor.DataSize := cnt1;
        Editor.ResetUndo;
        Editor.NoSizeChange := True;
        // a short last read counts as a sector, the caption could show
        // "sectors 2-1/3"
        FSectorsInView := (cnt1 + BytesPerSector - 1) div BytesPerSector;
      end
      else
        FSectorsInView := cnt div BytesPerSector;
      if not FIsDiskImage then
      begin
        if SectorsInView <= 1 then
          self.Caption := Format(STR_CH_CAP_DISK_1SECT, [Caption, FCurrentSectorOfs,
            LastSector - FirstSector + 1])
        else
          self.Caption := Format(STR_CH_CAP_DISK_SECTS, [Caption, FCurrentSectorOfs,
            FCurrentSectorOfs + FSectorsInView - 1,
              LastSector - FirstSector + 1]);
      end
      else
      begin
        if SectorsInView <= 1 then
          self.Caption := Format(STR_CH_CAP_DISKIMG_1SECT, [Caption, FCurrentSectorOfs,
            LastSector - FirstSector + 1])
        else
          self.Caption := Format(STR_CH_CAP_DISKIMG_SECTS, [Caption, FCurrentSectorOfs,
            FCurrentSectorOfs + FSectorsInView - 1,
              LastSector - FirstSector + 1]);
      end;
      Editor.HasFile := False;
      Editor.ReadOnlyFile := True;
      Editor.AllowInsertMode := False;
      Editor.NoSizeChange := True;
      Editor.InCharField := bInChars;
      Editor.Modified := False;
    end;
  finally
    FreeMem(Data);
    Screen.Cursor := cr;
    Editor.ReadOnlyView := bOldRO;
    FLoading := False;
    UpdateTitle;
  end;
end;

procedure TfmChild.EditorQueryPublicProperty(Sender: TObject;
  const PropertyIndex: integer; var IsPublic: Boolean);
begin
  if IsDisk or IsVirtual then
    IsPublic := not MatchIntegers(PropertyIndex, NO_PROPS1, [], []);
  if MatchIntegers(PropertyIndex, NO_PROPS2, [THPROP_BytesPerUnit, THPROP_CaretKind], [])
    then
    IsPublic := False;
end;

function TfmChild.GetDiskBool(const Index: Integer): Boolean;
begin
  if not IsDisk then
    Result := False
  else
    case Index of
      0: Result := FCurrentSectorOfs > 0;
      1: Result := (FCurrentSectorOfs + (SectorsInView - 1)) <
        (FDiskInfo.LastSector -
          FDiskInfo.FirstSector);
    else
      Result := False;
    end;
end;

procedure TfmChild.NextSector;
begin
  with FDiskInfo do
    if IsDisk and (FCurrentSectorOfs < (FDiskInfo.LastSector -
      FDiskInfo.FirstSector)) then
      CurrentSector := CurrentSector + 1;
end;

procedure TfmChild.PreviousSector;
begin
  with FDiskInfo do
    if IsDisk and (FCurrentSectorOfs > 0) then
      CurrentSector := CurrentSector - 1;
end;

function TfmChild.GetLastSector: int64;
begin
  if not IsDisk then
    Result := -1
  else
    Result := (FDiskInfo.LastSector - FDiskInfo.FirstSector);
end;

procedure TfmChild.SetCurrentSector(const Value: int64);
var
  F: Int64;
  cr: TCursor;
  b: boolean;
begin
  CheckSector(Value);
  PermitSectors(FDiskInfo.Device, FIsDiskImage, False);
  // also with "No editing": it may have been switched on after the changes, and
  // scripts change the data all the same
  if Assigned(FOnSectorChanging) and Editor.Modified then
  begin
    b := True;
    FOnSectorChanging(self, b);
    if not b then
      Exit;
  end;
  cr := Screen_WaitCursor;
  try
    F := FCurrentSectorOfs;
    FOldCurrentSectorOfs := F;
    try
      FCurrentSectorOfs := Value;
      LoadDiskSector;
    except
      FCurrentSectorOfs := F;
      raise;
    end;
  finally
    FOldCurrentSectorOfs := -1;
    Screen.Cursor := cr;
  end;
end;

function TfmChild.IsDiskReadOnly: boolean;
begin
  Result := FIsDisk and Editor.ReadOnlyView;
end;

function TfmChild.CanWriteSector: Boolean;
begin
  Result := FIsDisk and Editor.Modified and not IsDiskReadOnly;
end;

function TfmChild.SectorText: string;
begin
  if FSectorsInView > 1 then
    Result := Format(STR_DISK_SECTORS, [FCurrentSectorOfs, FCurrentSectorOfs + FSectorsInView - 1])
  else
    Result := Format(STR_DISK_SECTOR, [FCurrentSectorOfs]);
end;

procedure TfmChild.WriteSector;
begin
  with FDiskInfo do
  begin
    // read-only view (as opened, until the user switches it off): also scripts
    // must not write
    if Editor.ReadOnlyView then
      raise Exception.Create(STR_ERR_DISK_READONLY);
    WriteDiskSectors(Editor.GetFastPointer(0,Editor.DataSize)^, Device, (FCurrentSectorOfs +
      FirstSector) * BytesPerSector, Editor.DataSize,
      DiskReadWriteProgress, FIsDiskImage);
    Editor.Modified := False;
  end;
end;

procedure TfmChild.EditorGetOffsetText(Sender: TObject;
  const Number: Int64; var OffsetText: string);
var
  CS, CO, sc: Int64;
begin
  if IsVirtual and (FOffsetFormat <> nfNone) then
  begin
    if FShowAbsoluteOffset then
    begin
      OffsetText := '['+Offset2String(FOffsetFormat,
        Int64(PtrUInt(FMemoryInfo._BaseAddress))+Number)+']';
    end
    else
      OffsetText := Offset2String(FOffsetFormat,
        Int64(PtrUInt(FMemoryInfo._BaseAddress))) + '+ '
        + Offset2String(FOffsetFormat, Number,
        Length(Offset2String(FOffsetFormat, FMemoryInfo._MaxBlockSize)))
  end
  else
  begin
    if (not IsDisk) or (FOffsetFormat = nfNone) then
    begin
      OffsetText := Offset2String(FOffsetFormat, Number);
      if Editor.VarOffset <> 0 then
        OffsetText := OffsetText + '('+Position2String(FOffsetFormat, Number+Editor.VarOffset)+')';
    end
    else
    begin
      if Editor.IsMaxOffset  then
        sc := FDiskInfo.LastSector
      else
      begin
        if FOldCurrentSectorOfs = -1 then
          sc := FCurrentSectorOfs
        else
          sc := FOldCurrentSectorOfs;
      end;
      if FShowAbsoluteOffset then
        OffsetText := '['+Offset2String(FOffsetFormat,
          sc*FDiskInfo.BytesPerSector +Number)+']'
      else
      begin
        CS := sc + (Number div FDiskInfo.BytesPerSector);
        CO := (Number mod FDiskInfo.BytesPerSector);
        OffsetText := Offset2String(FOffsetFormat, CS) + ': ' + Offset2String(
          FOffsetFormat, CO, Length(Offset2String(FOffsetFormat,
          FDiskInfo.BytesPerSector)));
      end;
    end;
  end;
end;

procedure TfmChild.OpenProcessMemory(const Info: TMyProcessMemoryInfo);
begin
  FIsVirtual := True;
  FIsDisk := False;
  FMemoryInfo := Info;
  try
    LoadProcessMemory;
    if Info.bIsUtf16 then
      Editor.Charset := csUtf16LE
    else if Editor.Charset.Wide then
      Editor.Charset := csAnsi;
  except
    PostMessage(Handle, WM_CLOSE, 0, 0);
    raise;
  end;
end;

procedure TfmChild.LoadProcessMemory;
var
  Buffer: Pointer;
  OldView: Boolean;
begin
  with FMemoryInfo do
  begin
    Buffer := GetMem(_MaxBlockSize);
    try
      if not ReadProcMemory(Buffer^, cPid, PtrUInt(_BaseAddress), _MaxBlockSize) then
        RaiseLastOSError;
      FSourceProtected := not ProtectionWritable(_Protect);
      OldView := Editor.ReadOnlyView;
      FLoading := True;
      try
        ReadOnlyView := False;
        self.Caption := Format(STR_CH_CAP_MEM, [szProc, cPid, _BaseAddress]);
        Editor.NoSizeChange := False;
        Editor.CreateEmptyFile(self.Caption);
        Editor.DataSize := _MaxBlockSize;
        Move(Buffer^, Editor.GetFastPointer(0, _MaxBlockSize)^, _MaxBlockSize);
        Editor.HasFile := False;
        Editor.ReadOnlyFile := True;
        Editor.AllowInsertMode := False;
        Editor.NoSizeChange := True;
        Editor.Modified := False;
      finally
        ReadOnlyView := OldView;
        FLoading := False;
        UpdateTitle;
      end;
    finally
      FreeMem(Buffer);
    end;
  end;
end;

// the process may have ended and its number gone to another one meanwhile
procedure TfmChild.CheckProcess(const Msg: string);
begin
  with FMemoryInfo do
    if (StartTime <> 0) and (ProcessStartTime(cPID) <> StartTime) then
      raise Exception.CreateFmt(Msg, [GetVMemProcess]);
end;

function TfmChild.GetVMemBaseAddress: PtrUInt;
begin
  if not IsVirtual then
    Result := 0
  else
    Result := PtrUInt(FMemoryInfo._BaseAddress);
end;

function TfmChild.GetVMemProcess: string;
begin
  if not IsVirtual then
    Result := ''
  else
    Result := Format('%s (%d)', [FMemoryInfo.szProc, FMemoryInfo.cPID]);
end;

procedure TfmChild.WriteProcessMemory(const Base: PtrUInt;
  const bOnlySelected: Boolean);
var
  cStart, cCount: Int64;
begin
  // as in WriteSector: also scripts must not write
  if Editor.ReadOnlyView then
    raise Exception.Create(STR_ERR_PROC_READONLY);
  CheckProcess(STR_PROC_GONE);
  with FMemoryInfo do
    if not bOnlySelected then
    begin
      if not WriteProcMemory(Editor.GetFastPointer(0, _MaxBlockSize)^, cPid, Base, _MaxBlockSize)
        then
        RaiseLastOSError;
      Editor.Modified := False;
    end
    else
    begin
      with Editor do
      begin
        cStart := Min(SelStart, SelEnd);
        cCount := Abs(SelCount);
        if not WriteProcMemory(GetFastPointer(cStart,cCount)^, cPid, Base + PtrUInt(cStart), cCount)
          then
          RaiseLastOSError;
      end;
    end;
end;

procedure TfmChild.GotoLastPossibleSector;
begin
  CurrentSector := Max(0, LastSector - FDiskInfo.SectorsAtOnce + 1);
end;

procedure TfmChild.EditorFindHandler(Sender: TObject; const Pattern: PChar;
  const PatLength: integer; const SearchFrom, SearchUntil: Int64;
  const IgnoreCase: boolean;
  const Wildcard: Char;
  var FoundPos: Int64);
var
  P: PChar;
  Bytes: string;
  Map: PByteMap;
begin
  SetString(Bytes, Pattern, PatLength);
  P := PChar(TCustomTHHexEditor(Sender).GetFastPointer(SearchFrom,
    SearchUntil - SearchFrom + 1));
  FSearchStart := PtrUInt(TCustomTHHexEditor(Sender).GetFastPointer(0,0));
  FSearchSize := TCustomTHHexEditor(Sender).DataSize;
  FSearch.OnStep := SearchProgress;
  Map := nil;
  if IgnoreCase then
    Map := @TCustomTHHexEditor(Sender).FindTableI;
  FoundPos := FSearch.Find(P, SearchUntil - SearchFrom + 1, Bytes, Map);
  if FoundPos > -1 then
    Inc(FoundPos, SearchFrom);
end;

procedure TfmChild.SearchProgress(ACurrent: PChar);
var
  i: Int64;
  b: boolean;
begin
  if Assigned(Editor.OnProgress) then
  begin
    i := PtrUInt(ACurrent) - FSearchStart;
    Editor.OnProgress(Editor, pkFind, Editor.Filename,
      Get_Percent(i, FSearchSize), b);
  end;
end;

function TfmChild.GetAbsolutePosition: int64;
begin
  if not FIsDisk then
    Result := Editor.GetCursorPos
  else
    Result := (FCurrentSectorOfs * FDiskInfo.BytesPerSector) + Editor.GetCursorPos
end;

function TfmChild.AbsoluteOffset: int64;
begin
  if not FIsDisk then
    Result := 0
  else
    Result := (FCurrentSectorOfs * FDiskInfo.BytesPerSector);
end;

function TfmChild.GetVirtualPosition: int64;
begin
  with Editor do
    Result := VarOffset + GetCursorPos;
end;

procedure TfmChild.SetVirtualPosition(const Value: int64);
begin
  GotoPosition(Value - Editor.VarOffset, soFromBeginning);
end;


function TfmChild.ShowRange(const AStart, ACount: int64): boolean;
var
  First, Last, Count: int64;

  function Loaded: boolean;
  begin
    Result := (AStart >= AbsoluteOffset) and
      (AStart + ACount <= AbsoluteOffset + Editor.DataSize);
  end;

begin
  Result := Loaded;
  if Result or (not FIsDisk) or (AStart < 0) or (ACount < 1) or
    (AStart + ACount > AbsoluteSize) then
    Exit;
  First := AStart div SectorSize;
  Last := (AStart + ACount - 1) div SectorSize;
  Count := Last - First + 1;
  if Count > FDiskInfo.SectorsAtOnce then
    Exit;
  // the range in the middle of the view, the view within the disk
  if FDiskInfo.SectorsAtOnce > 2 then
    First := First - ((FDiskInfo.SectorsAtOnce - Count + 1) div 2);
  First := Max(0, Min(First, LastSector - FDiskInfo.SectorsAtOnce + 1));
  // may ask because of changed data
  CurrentSector := First;
  Result := (CurrentSector = First) and Loaded;
end;

procedure TfmChild.SetAbsolutePosition(const Value: int64);
begin
  if not FIsDisk then
    Editor.Seek(Value, soFromBeginning)
  else if ShowRange(Value, 1) then
    Editor.Seek(Value - AbsoluteOffset, soFromBeginning)
  else if (Value < 0) or (Value >= AbsoluteSize) then
    Editor.Seek(0, soFromBeginning);
end;

procedure TfmChild.GotoPosition(const AOffset: int64; const AOrigin: integer);
var
  Pos: int64;
begin
  case AOrigin of
    soFromCurrent: Pos := Editor.GetCursorPos + AOffset;
    soFromEnd: Pos := Editor.DataSize + AOffset - 1;
  else
    Pos := AOffset;
  end;
  if FIsDisk and ((Pos < 0) or (Pos >= Editor.DataSize)) and
    (AbsoluteOffset + Pos >= 0) and (AbsoluteOffset + Pos < AbsoluteSize) then
    AbsolutePosition := AbsoluteOffset + Pos
  else
    Editor.Seek(AOffset, AOrigin);
end;

procedure TfmChild.GotoRange(const AStart, ACount: int64);
var
  Pos: int64;
begin
  if ACount < 1 then
  begin
    AbsolutePosition := AStart;
    Exit;
  end;
  if FIsDisk and (AStart >= 0) and (AStart < AbsoluteSize) and
    not ShowRange(AStart, ACount) then
  begin
    // too long for the view: from its first sector as far as it is loaded
    if AStart + ACount > AbsoluteSize then
      Exit;
    // it would fit: ShowRange has asked for the changed data, not once more
    if Editor.Modified and ((AStart + ACount - 1) div SectorSize -
      AStart div SectorSize < FDiskInfo.SectorsAtOnce) then
      Exit;
    CurrentSector := AStart div SectorSize;
    if CurrentSector <> AStart div SectorSize then
      Exit;
  end;
  Pos := AStart - AbsoluteOffset;
  Editor.SelStart := Pos;
  if FIsDisk then
    Editor.SelEnd := Min(Pos + ACount, Editor.DataSize) - 1
  else
    Editor.SelEnd := Pos + ACount - 1;
end;

function TfmChild.SectorSize: Integer;
begin
  if not FIsDisk then
    Result := 0
  else
    Result := FDiskInfo.BytesPerSector
end;

function TfmChild.AbsoluteSize: int64;
begin
  if not FIsDisk then
    Result := Editor.DataSize
  else
    Result := (LastSector + 1) * SectorSize;
end;

procedure TfmChild.EditorFindHandlerRE(Sender: TObject;
  const Pattern: PChar; const PatLength: integer; const SearchFrom,
  SearchUntil: Int64; const IgnoreCase: boolean; const Wildcard: Char;
  var FoundPos: Int64);
var
  s: string;
  Options: TRegExpOptions;
  Translate: TRegExpTranslateEvent;
  P: Pointer;
  MatchPos, MatchLen: PtrInt;
begin
  FRegExpCharsetW := ResolveCharset(Editor, FRegExpCharset);

  if not (IsRecentRegExp(Pattern, PatLength, IgnoreCase, FRegExpCharsetW) and Assigned(FRegExpr)) then
  begin
    // none is left if the new one is refused
    FreeAndNil(FRegExpr);
    SetString(s, Pattern, PatLength);
    Options := [];
    if IgnoreCase then
      if FRegExpCharsetW.Wide then
        Options := [roFoldSets] // PrepareRegExp did the rest
      else
        Options := [roIgnoreCase];
    Translate := nil;
    if FRegExpCharsetW.MultiByte then
      Include(Options, roUtf8)
    else if not FRegExpCharsetW.Wide then
      if IgnoreCase then
        Translate := TranslateRegExpBothCases
      else
        Translate := TranslateRegExpCharSet;
    FRegExpr := TByteRegExp.Create(s, Options, Translate);
  end;

  P := TCustomTHHexEditor(Sender).GetFastPointer(SearchFrom,SearchUntil - SearchFrom + 1);
  FRegExpr.DataStart := SearchFrom = 0;
  FRegExpr.DataEnd := SearchUntil >= TCustomTHHexEditor(Sender).DataSize - 1;
  FoundPos := -1;
  if FRegExpr.Find(P, SearchUntil - SearchFrom + 1, MatchPos, MatchLen) then
    FoundPos := MatchPos + SearchFrom;
  TCustomTHHexEditor(Sender).FoundLen := MatchLen;
end;

procedure TfmChild.SetSearchUsingRegExp(DoRegExp: Boolean; Charset: TTHCharset);
begin
  if DoRegExp then
  begin
    FRegExpCharset := Charset;
    Editor.SetFindTables(Editor.FindTable, Editor.FindTableI);
    Editor.OnFind := EditorFindHandlerRE;
  end
  else
  begin
    Editor.OnFind := EditorFindHandler
  end;
end;

procedure TfmChild.SetSearchUnit(IsText: Boolean; Charset: TTHCharset);
begin
  if IsText and Editor.Charset.Wide and ResolveCharset(Editor, Charset).Wide then
    FSearchUnit := Editor.BytesPerUnit
  else
    FSearchUnit := 1;
end;

function TfmChild.FindFrom(const Pattern: string; Start: Int64; IgnoreCase, UseWildcard: Boolean;
  Wildcard: Char; WholeChar: Boolean; Stop: Int64): Int64;
begin
  Stop := Min(Stop, Editor.DataSize - 1);
  repeat
    if Start > Stop then
      Exit(-1);
    if UseWildcard then
      Result := Editor.FindWithWildcard(PChar(Pattern), Length(Pattern), Start,
        Stop, IgnoreCase, Wildcard, WholeChar)
    else
      Result := Editor.Find(PChar(Pattern), Length(Pattern), Start, Stop,
        IgnoreCase);
    Start := Result + 1;
  until (Result < 0) or (Result mod FSearchUnit = 0);
end;

procedure TfmChild.TranslateRegExpCharSet(var cb: TSysCharSet);
var
  cn: TSysCharSet;
  c: Char;
  ToData, FromData: TRegExpBytes;
begin
  GetRegExpBytes(FRegExpCharsetW, ToData, FromData);
  cn := [];
  for c := #0 to #255 do
    if c in cb then
      Include(cn, ToData[c]);
  cb := cn;
end;

procedure TfmChild.TranslateRegExpBothCases(var cb: TSysCharSet);
var
  cn: TSysCharSet;
  c: Char;
begin
  TranslateRegExpCharSet(cb);
  cn := cb;
  for c in cn do
    cb := cb + [Char(FRegExpCharsetW.ByteInCase(Ord(c), False)),
      Char(FRegExpCharsetW.ByteInCase(Ord(c), True))];
end;

function TfmChild.PrepareRegExp(sIn: string; IgnoreCase: Boolean; Charset: TTHCharset): string;
begin
  Charset := ResolveCharset(Editor, Charset);
  if Charset.MultiByte then
    // TByteRegExp does it all
    Result := sIn
  else if Charset.Wide then
    Result := Utf16RegExp(UTF8Decode(sIn), Charset.BigEndian, IgnoreCase)
  else
    Result := Replace_x_Escapes(TextToRegExp(sIn, Charset), Charset)
end;

function TfmChild.AbsoluteSelection(const AStart, ACount: int64): boolean;
var
  ValS, ValE: int64;
begin
  if ACount = 0 then
  begin
    // no selection
    AbsolutePosition := AStart;
    if Editor.InCharField then
      Result := (AbsolutePosition >= (AStart - 1)) and (AbsolutePosition <=
        (AStart + 1))
    else
      Result := AbsolutePosition = AStart;
  end
  else
  begin
    // check if abs(count) fits into view
    if Abs(ACount) > Editor.DataSize then
      Result := False
    else
    begin
      // calculate the first byte to be selected
      if ACount > 0 then
      begin
        ValS := AStart;
        ValE := AStart + ACount - 1;
      end
      else
      begin
        ValE := (AStart + ACount) + 1;
        ValS := AStart;
      end;
      try
        if FIsDisk then
        begin
          if not ShowRange(Min64(ValE, ValS), Abs(ValE - ValS) + 1) then
            Exit(False);
          ValS := ValS - AbsoluteOffset;
          ValE := ValE - AbsoluteOffset;
        end;
        Editor.SelStart := ValS;
        Editor.SelEnd := ValE;
        Result := (Editor.SelStart = ValS) and (Editor.SelEnd = ValE);
      except
        Result := False;
      end;
    end;
  end;
end;

function TfmChild.IsRecentRegExp(P: PChar; L: integer; IgnoreCase: Boolean;
  Charset: TTHCharset): boolean;
var
  s: string;
begin
  SetString(s, P, l);
  s := s + #0 + IntToStr(Ord(IgnoreCase)) + #0 + IntToStr(Charset.Id);
  Result := s = FRecentRegExp;
  if not Result then
    FRecentRegExp := s;
end;

function TfmChild.GetCaption: TCaption;
begin
  Result := FCaption;
end;

procedure TfmChild.SetCaption(const Value: TCaption);
begin
  FCaption := Value;
  if csLoading in ComponentState then
    inherited Caption := FCaption
  else
    UpdateTitle;
end;

function TfmChild.IsReadOnly: Boolean;
begin
  // without a file ReadOnlyFile only says that there is nothing to save to
  Result := Editor.ReadOnlyView or (Editor.HasFile and Editor.ReadOnlyFile) or
    ((IsDisk or IsVirtual) and FSourceProtected);
end;

procedure TfmChild.UpdateTitle;
begin
  if IsReadOnly and not FLoading then
    inherited Caption := FCaption + STR_FILE_READONLY
  else
    inherited Caption := FCaption;
  NotifyLink(lnMDITitleChanged, self);
end;

procedure TfmChild.EditorReadOnlyChanged(Sender: TObject);
begin
  // loading switches it off for a moment
  if not FLoading then
    UpdateTitle;
end;

procedure TfmChild.GetCurrentFileRec(var rec: TFileWatchRec);
begin
  rec.HasFile := Editor.HasFile;
  rec.DoesExist := FileOrADSExists(Editor.FileName);
  rec.HasRec := GetFileInfo(Editor.Filename, rec.rec);
end;
procedure TfmChild.DirWatchChange(Sender: TObject);
var
  rec1: TFileWatchRec;
begin
  GetCurrentFileRec(rec1);
  if FileWatchChanged(FCurrentFileWatchRec, rec1) and
    not (csLoading in ComponentState) then
  begin
    // before the notification: a tick while its message is shown sees no change
    FCurrentFileWatchRec := rec1;
    NotifyLink(lnFileChanged, self);
  end;
end;

procedure TfmChild.SaveAs(const AFileName: string);
begin
  DisableWatching;
  try
    Editor.SaveToFile(AFileName);
  except
    // the old file is watched again (a failed save leaves it as it was)
    EnableWatching;
    raise;
  end;
  // sectors or memory: now the window of the new file, like any other one
  if FIsDisk or FIsVirtual then
  begin
    FIsDisk := False;
    FIsDiskImage := False;
    FIsVirtual := False;
    Editor.NoSizeChange := False;
    Editor.AllowInsertMode := True;
  end;
  Caption := Editor.FileName;
  IconHandle := GetFileIconHandle(Editor.FileName);
end;

procedure TfmChild.SaveFile;
begin
  DisableWatching;
  try
    Editor.Save;
  except
    EnableWatching;
    raise;
  end;
  IconHandle := GetFileIconHandle(Editor.FileName);
end;

procedure TfmChild.DisableWatching;
begin
  FWatchTimer.Enabled := False;
end;

procedure TfmChild.EnableWatching;
begin
  FWatchTimer.Enabled := False;
  // a folder that is gone (removed drive, deleted) is not watched
  if Editor.HasFile and DEF_WATCHFILECHANGES and
    DirectoryExists(Copy(Editor.FileName, 1, GetFileNameIndex(Editor.FileName) - 1)) then
  begin
    GetCurrentFileRec(FCurrentFileWatchRec);
    FWatchTimer.Enabled := True;
  end;
end;



procedure TfmChild.SetIconHandle(const Value: HICON);
begin
  Icon.Handle := Value;
  if not (csLoading in ComponentState) then
    NotifyLink(lnMDIIconChanged, self);
  EnableWatching;
end;

function WindowByNumber(ANumber: Int64): TfmChild;
var
  i: Integer;
begin
  for i := 0 to HChildCount - 1 do
    if HChildren(i).Number = ANumber then
      Exit(HChildren(i));
  Result := nil;
end;

function CommandWindowBegin: Integer;
begin
  Result := _CommandWindow;
  _CommandWindow := 0;
end;

procedure CommandShowsWindow(AChild: TfmChild);
begin
  _CommandWindow := AChild.Number;
end;

function CommandWindowEnd(AOld: Integer): Integer;
begin
  // it may have been closed again, for example after an error
  if WindowByNumber(_CommandWindow) = nil then
    _CommandWindow := 0;
  Result := _CommandWindow;
  if Result = 0 then
    _CommandWindow := AOld;
end;

constructor TfmChild.Create(AOwner: TComponent);
begin
  Inc(_LastNumber);
  FNumber := _LastNumber;
  CommandShowsWindow(Self);
  // the mdi child is activated inside inherited Create (UpdateWindowTaskBar),
  // before WindowIconIndex := -1 below; 0 would replace an icon that is not there
  WindowIconIndex := -1;
  inherited;
  FCaption := inherited Caption;
  FOnSectorChanging := GOnSectorChanging;
  FOldCurrentSectorOfs := -1;
  // not WindowIconIndex := -1 again as in delphi: in the lcl the tab got its
  // icon already inside inherited Create
  FWinIcon := nil;
  _FGlobalEditorChildren.Add(self);
end;

destructor TfmChild.Destroy;
begin
  FreeAndNil(FWinIcon);
  EnterCriticalSection(EditorListSection);
  try
    if _FGlobalCurrentChild = self then
        _FGlobalCurrentChild := nil;
  finally
    LeaveCriticalSection(EditorListSection);
  end;
  _FGlobalEditorChildren.Remove(self);
  inherited;
end;


function TfmChild.TabCaption: string;
begin
  if IsDisk or IsVirtual then
    Result := Caption
  else
    Result := Copy(Caption, GetFileNameIndex(Caption), MaxInt);
end;

function TfmChild.ProposedFileName: string;
begin
  if FIsDisk then
  begin
    if FIsDiskImage then
      Result := ExtractFileName(FDiskInfo.Caption)
    else
      Result := FDiskInfo.Caption;
    Result := Result + ' ' + SectorText;
  end
  else if FIsVirtual then
    Result := Format('%s 0x%p', [ExtractFileName(FMemoryInfo.szProc), FMemoryInfo._BaseAddress])
  else
    Result := ExtractFileName(Editor.FileName);
  if Editor.HasFile then
    Exit;
  Result := FileNameFromText(Result);
  if FIsDisk or FIsVirtual or (ExtractFileExt(Result) = '') then
    Result := Result + '.bin';
end;

function TfmChild.WindowIcon: TIcon;
begin
  FreeAndNil(FWinIcon);
  FWinIcon := TIcon.Create;
  if IsVirtual then
    GetVirtualIcon(FWinIcon)
  else if IsDisk then
    GetDiskIcon(FWinIcon)
  else
  begin
    if not Icon.Empty then
      FWinIcon.Assign(Icon)
    else
      FWinIcon.Assign(Application.Icon);
  end;
  Result := FWinIcon;
end;

procedure TfmChild.SetOffsetFormat(const Value: TNumberFormat);
begin
  if FOffsetFormat <> Value then
  begin
    FOffsetFormat := Value;
    case FOffsetFormat of
      nfDec: Editor.RulerNumberBase := 10;
      nfOct: Editor.RulerNumberBase := 8;
    else
      Editor.RulerNumberBase := 16;
    end;
    Editor.UpdateGetOffsetText;
  end;
end;

function TfmChild.GetProperties: string;
var
  sl: TStrings;
begin
  sl := TStringList.Create;
  try
    sl.Text := Editor.PropertiesAsString;
    sl.Values['OffsetIndex'] := IntToStr(Integer(FOffsetFormat));
    sl.Values['FillByte'] := IntToStr(Ord(Editor.SetDataSizeFillByte));
    sl.Values['AbsoluteOffset'] := IntToStr(Integer(ShowAbsoluteOffset));
    if DEF_FORCENOEDITING then
    begin
      sl.Values['#'+IntToStr(THPROP_InsertMode)] := BoolToStr(FOldInsertMode, True);
      sl.Values['#'+IntToStr(THPROP_ReadOnlyView)] := BoolToStr(FOldReadOnlyView, True);
    end;
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

procedure TfmChild.SetProperties(const Value: string);
var
  sl: TStringList;
  s: string;
  i, j: integer;

  function FindPropName(s: string; i:integer): integer;
  begin
    if i = -1 then
      Result := -1
    else
      Result := sl.IndexOfName('#'+IntToStr(i));
    if Result = -1
    then
      Result := sl.IndexOfName(s);
  end;

  procedure AddProp(i: integer; s: string); overload;
  begin
    sl.Values['#'+IntToStr(i)]:=s;
  end;

  procedure AddProp(i: string; s: string); overload;
  begin
    sl.Values[i]:=s;
  end;

begin
  sl := TStringList.Create;
  try
    sl.Sorted := False;
    sl.Text := Value;

    j := FindPropName('Colors.ActiveFieldBackGround', THPROP_Colors_ActiveFieldBackGround);
    if j = -1 then
    begin
      j := FindPropName('Colors.Background', THPROP_Colors_Background);
      if j = -1 then
        s := '-2147483643'
      else
        s := sl.ValueFromIndex[j];
      AddProp(THPROP_Colors_ActiveFieldBackGround,s);
    end;
    j := FindPropName('FillByte', -1);
    if j = -1 then
    begin
      s := '0';
      AddProp('FillByte',s);
    end;
    if IsDisk then
    begin
      j := FindPropName('ReadOnlyView', THPROP_ReadOnlyView);
      if j > -1 then
        sl.Delete(j);
    end;
    j := FindPropName('OffsetIndex', -1);
    try
      Editor.PropertiesAsString := sl.Text;
      j := FindPropName('FillByte', -1);
      if j > -1 then
        s := sl.ValueFromIndex[j]
      else
        s := '';
      if TryStrToInt(s, i) then
        Editor.SetDataSizeFillByte := i
      else
        Editor.SetDataSizeFillByte := 0;
      j := FindPropName('AbsoluteOffset', -1);
      if j > -1 then
      try
        ShowAbsoluteOffset := Bool(StrToIntDef(sl.Values['AbsoluteOffset'], 0));
      except
      end
    except
    end;
    if j > -1 then
    begin
      i := StrToIntDef(sl.Values['OffsetIndex'], Integer(FOffsetFormat));
      sl.Delete(j);
    end
    else
      i := -1;
    FOldReadOnlyView := Editor.ReadOnlyView;
    if DEF_FORCENOEDITING then
    begin
      FOldInsertMode := Editor.InsertMode;
      Editor.ReadOnlyView := True;
    end;
    if (j > -1) and (TNumberFormat(i) in [nfDec, nfOct, nfHex, nfNone]) then
    begin
      FOffsetFormat := TNumberFormat(i + 1);
      OffsetFormat := TNumberFormat(i);
    end;
  finally
    sl.Free;
  end;
end;

procedure TfmChild.DisableSyncView;
var
  f: TFmChild;
begin
  f := FSyncView;
  FSyncView := nil;
  Editor.FocusFrame := True;
  if F <> nil then
  try
    if F.FSyncView = self then
      F.DisableSyncView;
  except
  end;
end;

procedure TfmChild.EnableSyncView(SyncTo: TfmChild;
  const SyncOfs: Int64);
begin
  FSyncView := SyncTo;
  FSyncOfs := SyncOfs;
  Editor.FocusFrame := False;
  CheckSync;
end;

function TfmChild.IsSyncView(Check: TfmChild): boolean;
begin
  if Check = nil then
    Result := FSyncView <> nil
  else
    Result := Check = FSyncView;
end;

procedure TfmChild.CheckSync;
begin
  if (Force or Editor.Focused) and Assigned(FSyncView) then
  try
    FSyncView.Editor.SyncView(Editor, FSyncView.FSyncOfs);
  except
    FSyncView := nil;
  end;
end;

procedure TfmChild.EditorKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Shift = [ssShift]) and (Key = VK_TAB) and Assigned(FSyncView) then
  begin
    Key := 0;
    try
      PostMessage(FSyncView.Handle, UM_GETACTIVE, 0, 0);
    except
    end;
  end;
  if Assigned(FEditorKeyDown) then
    FEditorKeyDown(Sender, Key, Shift);
end;

{ an editor window is not minimized: the small title bars would lie in the
  way in the work area; the tab bar switches between the windows }
procedure TfmChild.WMSysCommand(var Msg: TWMSysCommand);
begin
  if Msg.CmdType and $FFF0 = SC_MINIMIZE then
    Msg.Result := 0
  else
    inherited;
end;

procedure TfmChild.UMGetActive(var Msg: TMessage);
begin
  if WindowState = wsMinimized then
    WindowState := wsMaximized;
  BringToFront;
  SetFocus;
  Editor.SetFocus;
  CheckSync;
end;

function TfmChild.GetHighlightDifferences: boolean;
begin
  if FDoHilite then
    if Editor.DataSize <> CompareSize then
    begin
      HasDiffbits := False;
      FDoHilite := False;
      Editor.Invalidate;
    end;
  Result := FDoHilite;
end;

procedure TfmChild.SetHighlightDifferences(const Value: boolean);
begin
  if Value <> FDoHilite then
  begin
    FDoHilite := Value;
    GetHighlightDifferences;
    Editor.Invalidate;
  end;
end;

procedure TfmChild.SetEditorReadOnlyView(const Value: boolean);
begin
  FOldReadOnlyView := Value;
  Editor.ReadOnlyView := Value;
end;

procedure TfmChild.SetShowAbsoluteOffset(const Value: boolean);
begin
  if FShowAbsoluteOffset <> Value then
  begin
    FShowAbsoluteOffset := Value;
    Editor.UpdateGetOffsetText;
  end;
end;

function TfmChild.GetRegFileName: string;
begin
  if Editor.HasFile or ((IsVirtual or IsDisk) and (Editor.DataSize > 0)) then
  begin
    if Editor.HasFile then
      Result := Editor.Filename
    else
      if IsDisk then
      begin
        if IsDiskImage then
          Result := '>DiskImage:'+FDiskInfo.Caption
        else
          Result := '>Disk:'+FDiskInfo.Caption;
      end
      else
        Result := '>Mem:'+FMemoryInfo.szProc;
  end
  else
    Result := '';
end;


initialization
  _FGlobalEditorChildren := TList.Create;
  CmdBackupName := @CurrentBackupName;
  InitializeCriticalSection(EditorListSection);

finalization
  DeleteCriticalSection(EditorListSection);
  FreeAndNil(_FGlobalEditorChildren);

end.
